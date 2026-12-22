"""Locate a shooter in the display coordinates of an existing event's source video."""
import hashlib
import json
import math
import os
import platform
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

from ..protocol import ProtocolError
from .analysis import PipelineCancelled
from .portrait import PortraitTracker, SAMPLE_FPS
from ..diagnostics import log_diagnostic
from .shooter_identity import describe, extract_palette, identify
from .shooter_resources import MODELS, valid

DETECTOR_MODEL = "deim_m_640.onnx"
ENCODER_MODEL = "person-reidentification-retail-0270.onnx"
SUPPORTED_SHOOTER_DEVICES = ("auto", "cpu", "cuda", "dml", "coreml")
_DEVICE_TO_PROVIDER = {
    "cuda": "CUDAExecutionProvider",
    "dml": "DmlExecutionProvider",
    "coreml": "CoreMLExecutionProvider",
    "cpu": "CPUExecutionProvider",
}
# Windows onnxruntime-directml 1.24.4 corrupts DEIM outputs (0/10 vs 7/10 CPU)
# and triggers Access Violation (-1073741819) when DML and CPU sessions coexist
# in one process. Keep "dml" in SUPPORTED_SHOOTER_DEVICES only for explicit
# BHE_SHOOTER_DEVICE=dml debugging; auto must never select DML.
_AUTO_DEVICE_PRIORITY = ("cuda", "coreml", "cpu")


def _cpu_threads() -> int:
    """Pick a balanced intra-op thread count that avoids E-core contention."""
    return min(max(2, (os.cpu_count() or 4) // 2), 6)


def _coreml_auto_allowed() -> bool:
    if sys.platform != "darwin":
        return True
    return platform.machine() == "arm64"


def _requested_device() -> str:
    raw = (os.environ.get("BHE_SHOOTER_DEVICE") or "auto").strip().lower()
    if raw in SUPPORTED_SHOOTER_DEVICES:
        return raw
    log_diagnostic(f"shooter invalid BHE_SHOOTER_DEVICE={raw!r}; falling back to auto")
    return "auto"


def _provider_entry(model_name: str, device: str):
    if device == "coreml":
        if model_name == DETECTOR_MODEL:
            # Empirically validated on Apple Silicon: MLProgram triggers an uncatchable
            # MPSGraph assertion abort on deim_m_640.onnx's dynamic matmul, while
            # NeuralNetwork + CPUAndNeuralEngine runs 2.2x-3.6x faster than CPU with
            # consistent detections and zero NaNs.
            return (
                "CoreMLExecutionProvider",
                {"ModelFormat": "NeuralNetwork", "MLComputeUnits": "CPUAndNeuralEngine"},
            )
        # Static [1,3,256,128] ReID runs 1.5x faster on MLProgram + CPUAndGPU with cos=1.000000.
        return (
            "CoreMLExecutionProvider",
            {
                "ModelFormat": "MLProgram",
                "MLComputeUnits": "CPUAndGPU",
                "SpecializationStrategy": "FastPrediction",
            },
        )
    return _DEVICE_TO_PROVIDER[device]


def resolve_shooter_device(
    model_name: str,
    requested: str | None = None,
    available_providers: list[str] | tuple[str, ...] | None = None,
) -> tuple[str, list]:
    """Resolve target device and ONNX Runtime provider list for a shooter model."""
    req = (requested or _requested_device()).strip().lower()
    if req not in SUPPORTED_SHOOTER_DEVICES:
        req = "auto"
    if available_providers is None:
        try:
            import onnxruntime as ort

            available_providers = list(ort.get_available_providers())
        except Exception:
            available_providers = ["CPUExecutionProvider"]
    available = set(available_providers)

    if req == "cpu":
        return "cpu", ["CPUExecutionProvider"]
    if req != "auto":
        ep = _DEVICE_TO_PROVIDER[req]
        if ep in available:
            return req, [_provider_entry(model_name, req), "CPUExecutionProvider"]
        log_diagnostic(
            f"shooter requested device={req} ({ep}) unavailable for {model_name}; "
            f"available={sorted(available)}, falling back to cpu"
        )
        return "cpu", ["CPUExecutionProvider"]

    for candidate in _AUTO_DEVICE_PRIORITY:
        if candidate == "coreml" and not _coreml_auto_allowed():
            continue
        ep = _DEVICE_TO_PROVIDER[candidate]
        if ep in available:
            if candidate == "cpu":
                return "cpu", ["CPUExecutionProvider"]
            return candidate, [_provider_entry(model_name, candidate), "CPUExecutionProvider"]
    return "cpu", ["CPUExecutionProvider"]


def _validate_outputs(output_names, outputs) -> str | None:
    if not isinstance(outputs, (list, tuple)) or len(outputs) != len(output_names):
        return f"output_count_mismatch(expected={len(output_names)})"
    for name, value in zip(output_names, outputs):
        arr = np.asarray(value)
        if arr.size == 0:
            return f"empty_output({name})"
        if not np.all(np.isfinite(arr)):
            return f"non_finite_output({name})"
    if list(output_names) == ["reid_embedding"]:
        vec = np.asarray(outputs[0]).ravel()
        if float(np.linalg.norm(vec)) < 1e-8:
            return "zero_norm_embedding"
    elif list(output_names) == ["labels", "boxes", "scores"]:
        boxes = np.asarray(outputs[1])
        if boxes.ndim < 2 or boxes.shape[-1] != 4:
            return f"unexpected_boxes_shape({boxes.shape})"
    return None


class _SafeSession:
    """ORT InferenceSession wrapper with per-model hardware init & runtime CPU fallback."""

    def __init__(self, model_name: str, model_path: Path, requested: str | None = None,
                 cpu_threads: int | None = None):
        import onnxruntime as ort

        self.model_name = model_name
        self.model_path = Path(model_path)
        self.cpu_threads = cpu_threads if cpu_threads is not None else _cpu_threads()
        self.fallback_reason: str | None = None
        available = list(ort.get_available_providers())
        target_device, providers = resolve_shooter_device(model_name, requested, available)
        expected_ep = _DEVICE_TO_PROVIDER[target_device]

        if target_device == "cpu":
            self._session = self._build_session(ort, ["CPUExecutionProvider"])
            self.device = "cpu"
            self.provider = "CPUExecutionProvider"
            return

        try:
            sess = self._build_session(ort, providers)
            active = (sess.get_providers() or ["CPUExecutionProvider"])[0]
            if active != expected_ep:
                self.fallback_reason = f"provider_inactive(expected={expected_ep},actual={active})"
                log_diagnostic(
                    f"shooter model fallback model={self.model_name} "
                    f"from={expected_ep} to=CPUExecutionProvider reason={self.fallback_reason}"
                )
                self._session = self._build_session(ort, ["CPUExecutionProvider"])
                self.device = "cpu"
                self.provider = "CPUExecutionProvider"
            else:
                self._session = sess
                self.device = target_device
                self.provider = active
        except Exception as exc:
            self.fallback_reason = f"init_failed({type(exc).__name__}: {exc})"
            log_diagnostic(
                f"shooter model fallback model={self.model_name} "
                f"from={expected_ep} to=CPUExecutionProvider reason={self.fallback_reason}"
            )
            self._session = self._build_session(ort, ["CPUExecutionProvider"])
            self.device = "cpu"
            self.provider = "CPUExecutionProvider"

    def _build_session(self, ort, providers):
        options = ort.SessionOptions()
        options.intra_op_num_threads = self.cpu_threads
        options.log_severity_level = 3
        return ort.InferenceSession(str(self.model_path), sess_options=options, providers=providers)

    def _fallback_to_cpu(self, reason: str):
        import onnxruntime as ort

        previous = self.provider
        self.fallback_reason = reason
        log_diagnostic(
            f"shooter runtime fallback model={self.model_name} "
            f"from={previous} to=CPUExecutionProvider reason={reason}"
        )
        self._session = self._build_session(ort, ["CPUExecutionProvider"])
        self.device = "cpu"
        self.provider = "CPUExecutionProvider"

    def run(self, output_names, input_feed):
        try:
            outputs = self._session.run(output_names, input_feed)
            invalid = _validate_outputs(output_names, outputs)
            if invalid is None or self.device == "cpu":
                return outputs
            reason = f"invalid_output({invalid})"
        except Exception as exc:
            if self.device == "cpu":
                raise
            reason = f"runtime_error({type(exc).__name__}: {exc})"
        self._fallback_to_cpu(reason)
        return self._session.run(output_names, input_feed)


def _model_root() -> Path:
    return Path(os.environ.get("BHE_SHOOTER_MODEL_DIR") or Path(__file__).resolve().parents[4] / "models/shooter")


def _load_model_sessions(names):
    root = _model_root()
    try:
        import onnxruntime as ort  # noqa: F401 - verify runtime import before checking models.

        for name in names:
            if not valid(root / name, MODELS[name]):
                raise ValueError(f"Missing or incorrect model: {name}")
        requested = _requested_device()
        threads = _cpu_threads()
        loaded = [_SafeSession(name, root / name, requested=requested, cpu_threads=threads) for name in names]
        summary = " ".join(f"{s.model_name}={s.provider}({s.device})" for s in loaded)
        log_diagnostic(f"shooter sessions ready requested={requested} cpu_threads={threads} {summary}")
        return loaded
    except Exception as exc:
        log_diagnostic(
            f"shooter models unavailable dir={root} reason={exc} "
            "(source install: scripts/prepare_shooter_models.py --output models/shooter)"
        )
        raise ProtocolError("SHOOTER_MODELS_UNAVAILABLE",
                            "缺少投篮人识别组件，请重新安装完整版 BHE 后再试。",
                            {"model_dir": str(root), "reason": str(exc)}) from exc


def _default_sessions():
    return _load_model_sessions((DETECTOR_MODEL, ENCODER_MODEL))


def _sessions():
    return _default_sessions()


def _session_device_summary(detector, encoder, inferred_count=0):
    providers = {}
    devices = {}
    if detector is not None:
        providers["detector"] = getattr(detector, "provider", "CPUExecutionProvider")
        devices["detector"] = getattr(detector, "device", "cpu")
    if encoder is not None:
        providers["encoder"] = getattr(encoder, "provider", "CPUExecutionProvider")
        devices["encoder"] = getattr(encoder, "device", "cpu")
    if not devices:
        return ("cached" if inferred_count == 0 else "cpu"), providers
    primary = devices.get("detector") or devices.get("encoder") or "cpu"
    return primary, providers


def _iou(a, b):
    x = max(0, min(a[2], b[2]) - max(a[0], b[0]))
    y = max(0, min(a[3], b[3]) - max(a[1], b[1]))
    area = lambda r: (r[2] - r[0]) * (r[3] - r[1])
    return x * y / max(1, area(a) + area(b) - x * y)


def _observations(model, frame, ms, trajectory):
    h, w = frame.shape[:2]
    rgb = Image.fromarray(cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)).resize((640, 640), Image.Resampling.BILINEAR)
    images = np.asarray(rgb, dtype=np.float32).transpose(2, 0, 1)[None] / 255
    labels, boxes, scores = (v[0] for v in model.run(["labels", "boxes", "scores"], {
        "images": images, "orig_target_sizes": np.array([[w, h]], dtype=np.int64)}))
    idx = np.flatnonzero(np.isin(labels, [6, 7]) & (scores >= .25))
    blocks = boxes[(labels == 8) & (scores >= .4)]
    balls = [((x + r) / 2, (y + b) / 2) for x, y, r, b in boxes[(labels == 1) & (scores >= .35)]]
    balls.extend((p["x"], p["y"]) for p in trajectory if abs(p["time"] * 1000 - ms) <= 65)
    kept = []
    for i in sorted(idx, key=lambda i: -scores[i]):
        box = tuple(np.clip(np.rint(boxes[i]), [0, 0, 0, 0], [w, h, w, h]).astype(int).tolist())
        x, y, r, b = box
        if b-y < 40 or r-x < 13 or any(_iou(box, o["box"]) >= .45 for o in kept):
            continue
        if any(_iou(box, block) >= .50 for block in blocks):
            continue
        near = any(x-.35*(r-x) <= bx <= r+.35*(r-x) and y-.30*(b-y) <= by <= y+.55*(b-y) for bx, by in balls)
        kept.append({"ms": ms, "box": box, "score": float(scores[i]), "near": near,
                     "crop": frame[y:b, x:r].copy()})
    return kept


def _locate(capture, fps, candidate, model, cancel):
    event = candidate["event_time_ms"]
    evidence = candidate.get("evidence") or candidate.get("evidence_json") or {}
    if isinstance(evidence, str):
        try:
            evidence = json.loads(evidence)
        except ValueError:
            evidence = {}
    points = (evidence.get("overlay") or {}).get("trajectory") or []
    points = [p for p in points if isinstance(p, dict) and
              all(isinstance(p.get(k), (float, int)) for k in ("x", "y", "time"))]
    start = max(0, event / 1000 - 2.2)
    count = max(1, math.ceil((event / 1000 - start) * SAMPLE_FPS))
    seen = []
    for index, frame in PortraitTracker._sample_frames(capture, start, count, fps, cancel):
        clock = capture.get(cv2.CAP_PROP_POS_MSEC)
        target = (start + index / SAMPLE_FPS) * 1000
        ms = round(clock if math.isfinite(clock) and abs(clock - target) < 150 else target)
        seen.extend(_observations(model, frame, ms, points))
    supported = []
    for item in seen:
        peers = [p for p in seen if 20 <= abs(item["ms"] - p["ms"]) <= 220 and _iou(item["box"], p["box"]) >= .45]
        if peers and (item["near"] or any(p["near"] for p in peers)):
            strength = item["score"] + .15 * item["near"] + .10 * max(p["score"] for p in peers)
            supported.append((strength, item))
    if not supported:
        return None
    supported.sort(key=lambda entry: -entry[0])
    score, best = supported[0]
    # Avoid silently choosing between two credible actors within one action.
    for other_score, other in supported[1:]:
        if score - other_score > .12:
            break
        if _iou(best["box"], other["box"]) < .18:
            return None
    return best


def _decode_cached_vector(raw):
    if raw is None:
        return None
    if isinstance(raw, (bytes, bytearray, memoryview)):
        if len(raw) != 256 * 4:
            return None
        vec = np.frombuffer(raw, dtype="<f4").astype(np.float32, copy=True)
    else:
        vec = np.asarray(raw, dtype=np.float32).ravel()
        if vec.size != 256:
            return None
    norm = float(np.linalg.norm(vec))
    if not math.isfinite(norm) or norm < 1e-8 or not np.all(np.isfinite(vec)):
        return None
    return vec / norm


def _feature_from_cached(entry):
    if not isinstance(entry, dict):
        return None
    vec = _decode_cached_vector(entry.get("vector"))
    path_raw = entry.get("preview_path")
    if vec is None or not path_raw:
        return None
    try:
        content = Path(path_raw).read_bytes()
    except (OSError, TypeError):
        return None
    if not content:
        return None
    crop = cv2.imdecode(np.frombuffer(content, np.uint8), cv2.IMREAD_COLOR)
    palette = extract_palette(crop)
    if palette is None:
        return None
    return (vec, palette), content, hashlib.sha256(content).digest()


def group_shooters(*, videos, candidates, references, output_dir, progress, cancel_check,
                   cached=None, prototypes=None, skip_empty=None, return_meta=False):
    def check():
        if cancel_check and cancel_check():
            raise PipelineCancelled("JOB_CANCELLED")
    check()
    candidates = [r for r in candidates if r.get("source") != "manual"]
    if not candidates:
        if return_meta:
            return {
                "results": [],
                "failed_sources": [],
                "shooter_device": "cached",
                "shooter_providers": {},
                "reused_count": 0,
                "inferred_count": 0,
                "skipped_empty_count": 0,
            }
        return []
    cached = cached or {}
    prototypes = prototypes or []
    # Clips already tried with an unchanged clip range and source: no clear portrait last time.
    known_empty = {c["id"] for c in candidates if c["id"] in (skip_empty or ()) and c["id"] not in cached}
    output = Path(output_dir).resolve()
    output.mkdir(parents=True, exist_ok=True)
    by_video = {v["id"]: v for v in videos}

    # Resolve reusable cache entries up front so we only load models / open videos when needed.
    reusable = {}
    for c in candidates:
        entry = cached.get(c["id"])
        if entry is not None:
            loaded = _feature_from_cached(entry)
            if loaded is not None:
                reusable[c["id"]] = (loaded, entry)

    need_detector = any(c["id"] not in reusable and c["id"] not in known_empty for c in candidates)
    need_encoder = need_detector or bool(references)
    detector = encoder = None
    if need_detector:
        detector, encoder = _sessions()
    elif need_encoder:
        if _sessions is _default_sessions:
            (encoder,) = _load_model_sessions((ENCODER_MODEL,))
        else:
            _, encoder = _sessions()

    rows, failed = [], set()
    readable = processed = reused_count = inferred_count = skipped_empty_count = 0
    for vid in dict.fromkeys(c["video_id"] for c in candidates):
        vid_candidates = [c for c in candidates if c["video_id"] == vid]
        need_video = any(c["id"] not in reusable and c["id"] not in known_empty for c in vid_candidates)
        source = by_video.get(vid, {}).get("source_path")
        cap = cv2.VideoCapture(str(source)) if (need_video and source) else None
        try:
            for c in vid_candidates:
                check()
                row = {"candidate_id": c["id"], "video_id": vid, "event_time_ms": c["event_time_ms"]}
                if c["id"] in reusable:
                    (feature, content, digest), entry = reusable[c["id"]]
                    key = hashlib.sha256(c["id"].encode()).hexdigest()
                    path = output / (key + ".jpg")
                    path.write_bytes(content)
                    evidence = entry.get("evidence") or {}
                    row.update(
                        preview_path=str(path),
                        digest=digest,
                        feature=feature,
                        appearance=feature[0].tolist(),
                    )
                    if "bbox_xyxy" in evidence:
                        row["bbox_xyxy"] = evidence["bbox_xyxy"]
                    if "frame_time_ms" in evidence:
                        row["frame_time_ms"] = evidence["frame_time_ms"]
                    readable += 1
                    reused_count += 1
                elif c["id"] in known_empty:
                    readable += 1
                    skipped_empty_count += 1
                elif cap is None or not cap.isOpened():
                    failed.add(vid)
                else:
                    try:
                        best = _locate(cap, cap.get(cv2.CAP_PROP_FPS) or 30., c, detector, cancel_check)
                    except (OSError, cv2.error):
                        failed.add(vid)
                    else:
                        readable += 1
                        inferred_count += 1
                        if not best:
                            row["no_portrait"] = True
                        else:
                            key = hashlib.sha256(c["id"].encode()).hexdigest()
                            path = output / (key + ".jpg")
                            ok, jpg = cv2.imencode(".jpg", best["crop"])
                            if not ok:
                                raise OSError("投手预览图编码失败")
                            path.write_bytes(jpg.tobytes())
                            row.update(preview_path=str(path), bbox_xyxy=list(best["box"]), digest=hashlib.sha256(jpg).digest(),
                                       frame_time_ms=best["ms"], feature=describe(encoder, best["crop"]))
                            if row["feature"] is not None:
                                row["appearance"] = row["feature"][0].tolist()
                rows.append(row)
                processed += 1
                if progress:
                    progress(processed, len(candidates))
        finally:
            if cap is not None:
                cap.release()
    if not readable:
        raise ProtocolError("SHOOTER_SOURCES_UNAVAILABLE", "无法解码候选片段，请重新关联可读取的原视频。", {"failed_sources": sorted(failed)})
    refs = []
    for ref in references:
        check()
        try:
            content = Path(ref["path"]).read_bytes()
        except (OSError, TypeError):
            continue
        if not content:
            continue
        feature = describe(encoder, cv2.imdecode(np.frombuffer(content, np.uint8), cv2.IMREAD_COLOR))
        if feature is not None:
            refs.append(dict(ref, feature=feature, digest=hashlib.sha256(content).digest()))
    proto_refs = []
    for proto in prototypes:
        check()
        loaded = _feature_from_cached(proto)
        if loaded is not None:
            feature, _, digest = loaded
            proto_refs.append({
                "shooter_id": proto["shooter_id"],
                "candidate_id": proto.get("candidate_id"),
                "video_id": proto.get("video_id"),
                "event_time_ms": proto.get("event_time_ms"),
                "feature": feature,
                "digest": digest,
            })
    identify([r for r in rows if r.get("feature") is not None and r["video_id"] not in failed],
             refs, check, prototypes=proto_refs)
    results = [{k: v for k, v in r.items() if k not in ("feature", "digest", "event_time_ms", "video_id")} for r in rows]
    if return_meta:
        device, providers = _session_device_summary(detector, encoder, inferred_count)
        return {
            "results": results,
            "failed_sources": sorted(failed),
            "shooter_device": device,
            "shooter_providers": providers,
            "reused_count": reused_count,
            "inferred_count": inferred_count,
            "skipped_empty_count": skipped_empty_count,
        }
    return {"results": results, "failed_sources": sorted(failed)} if failed else results
