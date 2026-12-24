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

from ..orientation import rotate_cv2_frame, safe_user_rotation
from ..protocol import ProtocolError
from .analysis import PipelineCancelled
from .portrait import PortraitTracker, SAMPLE_FPS
from ..diagnostics import log_diagnostic
from .shooter_identity import describe, extract_palette, identify, shirt_color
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


_PERSON_TRACK_LABELS = (4, 5, 6, 7, 9)
_HD_CROP_EDGE_TOL_PX = 3
_FUSE_MAX_FRAMES = 3
_FUSE_MIN_COS_ANCHOR = 0.60
_FUSE_MAX_OCC_IOU = 0.25
_FUSE_MAX_OFFSET_MS = 1000
_FUSE_MIN_STEP_MS = 150
_INMEM_FRAME_MAX_PIXELS = 2_500_000


def _iou(a, b):
    x = max(0, min(a[2], b[2]) - max(a[0], b[0]))
    y = max(0, min(a[3], b[3]) - max(a[1], b[1]))
    area = lambda r: (r[2] - r[0]) * (r[3] - r[1])
    return x * y / max(1, area(a) + area(b) - x * y)


def _extract_hoop_bbox(video=None, candidate=None):
    """Extract validated [x1, y1, x2, y2] hoop bbox from candidate or video ROI calibration."""
    raw = None
    if isinstance(candidate, dict):
        raw = candidate.get("hoop_bbox")
    if raw is None and isinstance(video, dict):
        roi = video.get("roi") or {}
        cal = roi.get("calibration")
        if cal is None and isinstance(roi.get("calibration_json"), str):
            try:
                cal = json.loads(roi["calibration_json"])
            except ValueError:
                cal = None
        if isinstance(cal, dict):
            raw = cal.get("hoop_bbox")
    if not isinstance(raw, (list, tuple)) or len(raw) != 4:
        return None
    try:
        vals = [float(v) for v in raw]
    except (TypeError, ValueError):
        return None
    if not all(math.isfinite(v) for v in vals) or vals[2] <= vals[0] or vals[3] <= vals[1]:
        return None
    return tuple(vals)


def _vertical_court_band_crop(width: int, height: int, hoop_bbox):
    """For vertical video (H > W) with known hoop, crop a 1:1 full-width court band (zero extra DEIM)."""
    if height <= width or hoop_bbox is None or width < 64:
        return None
    hoop_y2 = float(hoop_bbox[3])
    cw = width
    ch = width
    y_center = hoop_y2 + 0.14 * height
    y1 = int(np.clip(round(y_center - ch / 2.0), 0, height - ch))
    return (0, y1, cw, y1 + ch)


def _estimate_traj_origin_x(trajectory, hoop_cx: float, width: int) -> float:
    """Estimate the horizontal shooting region by back-extrapolating the earliest ball flight."""
    if not trajectory:
        return float(np.clip(hoop_cx, 0.05 * width, 0.95 * width))
    pts = sorted(trajectory, key=lambda p: p["time"])
    x0 = float(pts[0]["x"])
    if len(pts) >= 3:
        t0 = float(pts[0]["time"])
        sub = [p for p in pts[:6] if float(p["time"]) - t0 <= 0.45]
        if len(sub) >= 2 and (float(sub[-1]["time"]) - float(sub[0]["time"])) >= 0.04:
            dt = float(sub[-1]["time"]) - float(sub[0]["time"])
            vx = (float(sub[-1]["x"]) - float(sub[0]["x"])) / dt
            vx = float(np.clip(vx, -1200.0, 1200.0))
            return float(np.clip(x0 - vx * 0.55, 0.05 * width, 0.95 * width))
    return float(np.clip(x0, 0.05 * width, 0.95 * width))


def _local_hd_roi(width: int, height: int, hoop_bbox, trajectory):
    """Compute a trajectory/hoop-guided high-resolution crop window for fallback detection."""
    if width < 64 or height < 64:
        return None
    if hoop_bbox is not None:
        hoop_cx = (hoop_bbox[0] + hoop_bbox[2]) / 2.0
        hoop_y2 = float(hoop_bbox[3])
    else:
        hoop_cx = width / 2.0
        hoop_y2 = height * 0.38
    x_est = _estimate_traj_origin_x(trajectory, hoop_cx, width)
    if height > width:
        cw = ch = min(width, max(64, int(round(width * 0.68))))
        y_center = hoop_y2 + 0.13 * height
    else:
        cw = min(width, max(64, int(round(width * 0.50))))
        ch = min(height, max(64, int(round(height * 0.67))))
        # Keep crop top well above the rim so jumping shooters' hands are not clipped.
        y_center = hoop_y2 + 0.14 * height
    x1 = int(np.clip(round(x_est - cw / 2.0), 0, max(0, width - cw)))
    y1 = int(np.clip(round(y_center - ch / 2.0), 0, max(0, height - ch)))
    if cw >= width and ch >= height:
        return None
    return (x1, y1, x1 + cw, y1 + ch)


def _observations(model, frame, ms, trajectory, *, crop_box=None, filter_crop_edge=False, out_all_people=None):
    h, w = frame.shape[:2]
    if crop_box is not None:
        cx1, cy1, cx2, cy2 = crop_box
        sub = frame[cy1:cy2, cx1:cx2]
        sh, sw = sub.shape[:2]
        if sh < 16 or sw < 16:
            return []
        rgb = Image.fromarray(cv2.cvtColor(sub, cv2.COLOR_BGR2RGB)).resize((640, 640), Image.Resampling.BILINEAR)
        images = np.asarray(rgb, dtype=np.float32).transpose(2, 0, 1)[None] / 255
        labels, boxes, scores = (v[0] for v in model.run(["labels", "boxes", "scores"], {
            "images": images, "orig_target_sizes": np.array([[sw, sh]], dtype=np.int64)}))
        boxes = np.asarray(boxes, dtype=np.float32).copy()
        if boxes.size:
            boxes[:, [0, 2]] += cx1
            boxes[:, [1, 3]] += cy1
    else:
        cx1 = cy1 = 0
        cx2, cy2 = w, h
        rgb = Image.fromarray(cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)).resize((640, 640), Image.Resampling.BILINEAR)
        images = np.asarray(rgb, dtype=np.float32).transpose(2, 0, 1)[None] / 255
        labels, boxes, scores = (v[0] for v in model.run(["labels", "boxes", "scores"], {
            "images": images, "orig_target_sizes": np.array([[w, h]], dtype=np.int64)}))

    if out_all_people is not None:
        p_idx = np.flatnonzero(np.isin(labels, _PERSON_TRACK_LABELS) & (scores >= .25))
        people = []
        for i in sorted(p_idx, key=lambda i: -scores[i]):
            pbox = tuple(np.clip(np.rint(boxes[i]), [0, 0, 0, 0], [w, h, w, h]).astype(int).tolist())
            px, py, pr, pb = pbox
            if pb - py < 40 or pr - px < 13 or any(_iou(pbox, o["box"]) >= .50 for o in people):
                continue
            people.append({
                "box": pbox,
                "score": float(scores[i]),
                "crop": frame[py:pb, px:pr].copy(),
            })
        out_all_people.append({"ms": ms, "frame_w": w, "frame_h": h, "people": people})

    idx = np.flatnonzero(np.isin(labels, [6, 7]) & (scores >= .25))
    blocks = boxes[(labels == 8) & (scores >= .4)]
    balls = [((x + r) / 2, (y + b) / 2) for x, y, r, b in boxes[(labels == 1) & (scores >= .35)]]
    balls.extend((p["x"], p["y"]) for p in trajectory if abs(p["time"] * 1000 - ms) <= 65)
    kept = []
    for i in sorted(idx, key=lambda i: -scores[i]):
        box = tuple(np.clip(np.rint(boxes[i]), [0, 0, 0, 0], [w, h, w, h]).astype(int).tolist())
        x, y, r, b = box
        if b - y < 40 or r - x < 13 or any(_iou(box, o["box"]) >= .45 for o in kept):
            continue
        if filter_crop_edge and crop_box is not None:
            if x <= cx1 + _HD_CROP_EDGE_TOL_PX or r >= cx2 - _HD_CROP_EDGE_TOL_PX:
                continue
        if any(_iou(box, block) >= .50 for block in blocks):
            continue
        near = any(x - .35 * (r - x) <= bx <= r + .35 * (r - x) and y - .30 * (b - y) <= by <= y + .55 * (b - y) for bx, by in balls)
        kept.append({"ms": ms, "box": box, "score": float(scores[i]), "near": near,
                     "crop": frame[y:b, x:r].copy()})
    return kept


def _select_shooter(seen):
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


def _locate(capture, fps, candidate, model, cancel, *, user_rotation: int = 0):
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
    hoop_bbox = _extract_hoop_bbox(candidate=candidate)
    start = max(0, event / 1000 - 2.2)
    count = max(1, math.ceil((event / 1000 - start) * SAMPLE_FPS))

    seen = []
    track_frames = []
    cached_frames = []
    frame_w = frame_h = 0
    primary_crop = None
    keep_in_mem = None
    for index, frame in PortraitTracker._sample_frames(capture, start, count, fps, cancel):
        frame = rotate_cv2_frame(frame, user_rotation)
        if frame_w == 0:
            frame_h, frame_w = frame.shape[:2]
            primary_crop = _vertical_court_band_crop(frame_w, frame_h, hoop_bbox)
            keep_in_mem = (frame_w * frame_h) <= _INMEM_FRAME_MAX_PIXELS
        clock = capture.get(cv2.CAP_PROP_POS_MSEC)
        target = (start + index / SAMPLE_FPS) * 1000
        ms = round(clock if math.isfinite(clock) and abs(clock - target) < 150 else target)
        if keep_in_mem:
            cached_frames.append((ms, frame))
        seen.extend(_observations(model, frame, ms, points, crop_box=primary_crop, out_all_people=track_frames))

    best = _select_shooter(seen)
    if best is not None:
        return {**best, "_track_frames": track_frames}

    # Fallback local HD ROI pass only when primary pass missed.
    if frame_w <= 0 or frame_h <= 0:
        return None
    hd_crop = _local_hd_roi(frame_w, frame_h, hoop_bbox, points)
    if hd_crop is None or hd_crop == primary_crop:
        return None

    hd_seen = []
    hd_track_frames = []
    if cached_frames:
        for ms, frame in cached_frames:
            if cancel and cancel():
                raise PipelineCancelled("JOB_CANCELLED")
            hd_seen.extend(_observations(
                model, frame, ms, points,
                crop_box=hd_crop, filter_crop_edge=True, out_all_people=hd_track_frames,
            ))
    else:
        for index, frame in PortraitTracker._sample_frames(capture, start, count, fps, cancel):
            frame = rotate_cv2_frame(frame, user_rotation)
            clock = capture.get(cv2.CAP_PROP_POS_MSEC)
            target = (start + index / SAMPLE_FPS) * 1000
            ms = round(clock if math.isfinite(clock) and abs(clock - target) < 150 else target)
            hd_seen.extend(_observations(
                model, frame, ms, points,
                crop_box=hd_crop, filter_crop_edge=True, out_all_people=hd_track_frames,
            ))
    hd_best = _select_shooter(hd_seen)
    if hd_best is None:
        return None
    return {**hd_best, "_track_frames": hd_track_frames}


def _crop_sharpness(crop) -> float:
    if crop is None or crop.size == 0 or crop.shape[0] < 40 or crop.shape[1] < 13:
        return 0.0
    person = cv2.resize(crop, (128, 256))
    roi = cv2.cvtColor(person[25:210, 20:108], cv2.COLOR_BGR2GRAY)
    return float(cv2.Laplacian(roi, cv2.CV_64F).var())


def _portrait_quality(crop, box, score: float, max_occ_iou: float, frame_w: int, frame_h: int) -> float:
    x1, y1, x2, y2 = box
    box_w = max(1.0, float(x2 - x1))
    box_h = max(1.0, float(y2 - y1))
    sharp_n = min(1.0, math.log1p(max(0.0, _crop_sharpness(crop))) / math.log1p(400.0))
    size_n = min(1.0, box_h / 260.0)
    unocc_n = max(0.0, 1.0 - 1.5 * max_occ_iou)
    ar = box_h / box_w
    ar_n = 1.0 if 1.7 <= ar <= 3.8 else 0.7
    edge_cut = (x1 <= 2 or y1 <= 2 or x2 >= frame_w - 2 or y2 >= frame_h - 2) if (frame_w > 0 and frame_h > 0) else False
    edge_mul = 0.80 if edge_cut else 1.0
    det_mul = 0.85 + 0.15 * min(1.0, float(score))
    return (0.35 * sharp_n + 0.25 * size_n + 0.30 * unocc_n + 0.10 * ar_n) * edge_mul * det_mul


def _match_tracked_person(cur_box, people):
    if not people:
        return None
    cx0 = (cur_box[0] + cur_box[2]) / 2.0
    cy0 = (cur_box[1] + cur_box[3]) / 2.0
    pw0 = max(1.0, float(cur_box[2] - cur_box[0]))
    ph0 = max(1.0, float(cur_box[3] - cur_box[1]))
    best = None
    best_metric = -1.0
    for p in people:
        box = p["box"]
        ov = _iou(cur_box, box)
        cx1 = (box[0] + box[2]) / 2.0
        cy1 = (box[1] + box[3]) / 2.0
        ph1 = max(1.0, float(box[3] - box[1]))
        hratio = ph1 / ph0
        dist_x = abs(cx1 - cx0) / max(pw0, ph0 * 0.4)
        dist_y = abs(cy1 - cy0) / ph0
        if not (0.68 <= hratio <= 1.48):
            continue
        if ov >= 0.35 or (ov >= 0.15 and dist_x <= 0.75 and dist_y <= 0.35):
            metric = ov - 0.15 * dist_x + 0.10 * float(p.get("score", 0.5))
            if metric > best_metric:
                best_metric = metric
                best = p
    return best


def _norm_unit(arr):
    vec = np.asarray(arr, dtype=np.float32)
    norm = float(np.linalg.norm(vec))
    return (vec / norm) if (math.isfinite(norm) and norm >= 1e-8) else None


def _fuse_multiframe_portrait(encoder, best):
    """Fuse up to 3 clear, unoccluded in-window frames for the located shooter with strict anti-drift guard."""
    anchor_crop = best["crop"]
    anchor_box = tuple(best["box"])
    anchor_ms = best["ms"]
    anchor_feat = describe(encoder, anchor_crop)
    track_frames = best.get("_track_frames")
    if anchor_feat is None or not track_frames:
        return anchor_feat, anchor_crop, anchor_box, anchor_ms

    ordered = sorted(track_frames, key=lambda f: f["ms"])
    frame_w = ordered[0].get("frame_w", 0)
    frame_h = ordered[0].get("frame_h", 0)
    anchor_edge_cut = (
        anchor_box[0] <= 2 or anchor_box[1] <= 2
        or anchor_box[2] >= frame_w - 2 or anchor_box[3] >= frame_h - 2
    ) if (frame_w > 0 and frame_h > 0) else False

    def max_other_iou(box, people):
        return max((_iou(box, p["box"]) for p in people if p["box"] != box and _iou(box, p["box"]) < 0.85), default=0.0)

    # Find anchor frame occlusion
    nearest_anchor = min(ordered, key=lambda f: abs(f["ms"] - anchor_ms))
    anchor_occ = max_other_iou(anchor_box, nearest_anchor["people"]) if abs(nearest_anchor["ms"] - anchor_ms) <= 60 else 0.0
    anchor_q = _portrait_quality(anchor_crop, anchor_box, best.get("score", 0.8), anchor_occ, frame_w, frame_h)

    # Track backward and forward within +/- _FUSE_MAX_OFFSET_MS at >= _FUSE_MIN_STEP_MS intervals
    tracked = []
    for direction in (-1, 1):
        cur_box = anchor_box
        last_ms = anchor_ms
        misses = 0
        seq = [f for f in ordered if f["ms"] < anchor_ms] if direction < 0 else [f for f in ordered if f["ms"] > anchor_ms]
        if direction < 0:
            seq.reverse()
        for fr in seq:
            if abs(fr["ms"] - anchor_ms) > _FUSE_MAX_OFFSET_MS:
                break
            if abs(fr["ms"] - last_ms) < _FUSE_MIN_STEP_MS:
                continue
            m = _match_tracked_person(cur_box, fr["people"])
            if m is None:
                misses += 1
                if misses >= 2:
                    break
                continue
            misses = 0
            cur_box = m["box"]
            last_ms = fr["ms"]
            occ = max_other_iou(cur_box, fr["people"])
            if occ > _FUSE_MAX_OCC_IOU:
                continue
            edge_cut = (
                cur_box[0] <= 2 or cur_box[1] <= 2
                or cur_box[2] >= frame_w - 2 or cur_box[3] >= frame_h - 2
            ) if (frame_w > 0 and frame_h > 0) else False
            if edge_cut and not anchor_edge_cut:
                continue
            q = _portrait_quality(m["crop"], cur_box, m["score"], occ, frame_w, frame_h)
            tracked.append((q, fr["ms"], cur_box, m["crop"]))

    # Rank candidate tracked frames by visual quality, then verify appearance consistency against anchor
    tracked.sort(key=lambda entry: -entry[0])
    anchor_vec = anchor_feat[0]
    pool = [(anchor_q, True, anchor_ms, anchor_box, anchor_crop, anchor_feat)]
    for q, ms, box, crop in tracked:
        if len(pool) >= _FUSE_MAX_FRAMES + 1:
            break
        feat = describe(encoder, crop)
        if feat is None:
            continue
        if float(feat[0] @ anchor_vec) < _FUSE_MIN_COS_ANCHOR:
            continue
        pool.append((q, False, ms, box, crop, feat))

    pool.sort(key=lambda entry: -entry[0])
    chosen = pool[:_FUSE_MAX_FRAMES]
    anchor_entry = next((e for e in pool if e[1]), None)
    if anchor_entry is not None and anchor_entry not in chosen and anchor_entry[0] >= 0.75 * chosen[0][0]:
        chosen[-1] = anchor_entry

    weights = np.array([max(0.05, e[0]) for e in chosen], dtype=np.float32)
    weights /= float(weights.sum())
    fused_vec = _norm_unit(sum(w * e[5][0] for w, e in zip(weights, chosen)))
    fused_p0 = _norm_unit(np.maximum(0.0, sum(w * e[5][1][0] for w, e in zip(weights, chosen))))
    fused_p1 = _norm_unit(np.maximum(0.0, sum(w * e[5][1][1] for w, e in zip(weights, chosen))))
    if fused_vec is None or fused_p0 is None or fused_p1 is None:
        return anchor_feat, anchor_crop, anchor_box, anchor_ms

    best_entry = chosen[0]
    return (fused_vec, [fused_p0, fused_p1]), best_entry[4], best_entry[3], best_entry[2]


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
        video_info = by_video.get(vid, {})
        source = video_info.get("source_path")
        user_rotation = safe_user_rotation(video_info.get("user_rotation"))
        hoop_bbox = _extract_hoop_bbox(video=video_info)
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
                        shirt_color=shirt_color(feature[1]),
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
                        c_ctx = c if (hoop_bbox is None or "hoop_bbox" in c) else {**c, "hoop_bbox": hoop_bbox}
                        best = (
                            _locate(
                                cap, cap.get(cv2.CAP_PROP_FPS) or 30., c_ctx, detector, cancel_check,
                                user_rotation=user_rotation,
                            )
                            if user_rotation
                            else _locate(cap, cap.get(cv2.CAP_PROP_FPS) or 30., c_ctx, detector, cancel_check)
                        )
                    except (OSError, cv2.error):
                        failed.add(vid)
                    else:
                        readable += 1
                        inferred_count += 1
                        if not best:
                            row["no_portrait"] = True
                        else:
                            feature, preview_crop, preview_box, preview_ms = _fuse_multiframe_portrait(encoder, best)
                            best.pop("_track_frames", None)
                            key = hashlib.sha256(c["id"].encode()).hexdigest()
                            path = output / (key + ".jpg")
                            ok, jpg = cv2.imencode(".jpg", preview_crop)
                            if not ok:
                                raise OSError("投手预览图编码失败")
                            path.write_bytes(jpg.tobytes())
                            row.update(preview_path=str(path), bbox_xyxy=list(preview_box), digest=hashlib.sha256(jpg).digest(),
                                       frame_time_ms=preview_ms, feature=feature)
                            if row["feature"] is not None:
                                row["appearance"] = row["feature"][0].tolist()
                                row["shirt_color"] = shirt_color(row["feature"][1])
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
