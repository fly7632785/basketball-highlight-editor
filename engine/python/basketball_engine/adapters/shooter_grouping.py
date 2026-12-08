"""Locate a shooter in the display coordinates of an existing event's source video."""
import hashlib
import json
import math
import os
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

from ..protocol import ProtocolError
from .analysis import PipelineCancelled
from .portrait import PortraitTracker, SAMPLE_FPS
from .shooter_identity import describe, identify
from .shooter_resources import MODELS, valid


def _sessions():
    root = Path(os.environ.get("BHE_SHOOTER_MODEL_DIR") or Path(__file__).resolve().parents[4] / "models/shooter")
    try:
        import onnxruntime as ort

        for name, spec in MODELS.items():
            if not valid(root / name, spec):
                raise ValueError(f"Missing or incorrect model: {name}")
        config = ort.SessionOptions()
        config.intra_op_num_threads = 3
        config.log_severity_level = 3
        return [ort.InferenceSession(str(root / name), config, providers=["CPUExecutionProvider"])
                for name in ("deim_m_640.onnx", "person-reidentification-retail-0270.onnx")]
    except Exception as exc:
        raise ProtocolError("SHOOTER_MODELS_UNAVAILABLE",
                            "投手模型未安装或无法读取。请重新安装含投手模型的桌面运行时；源码安装可运行 scripts/prepare_shooter_models.py --output models/shooter。",
                            {"model_dir": str(root), "reason": str(exc)}) from exc


def _iou(a, b):
    x = max(0, min(a[2], b[2]) - max(a[0], b[0]))
    y = max(0, min(a[3], b[3]) - max(a[1], b[1]))
    area = lambda r: (r[2] - r[0]) * (r[3] - r[1])
    return x * y / max(1, area(a) + area(b) - x * y)


def _detections(model, frame):
    h, w = frame.shape[:2]
    rgb = Image.fromarray(cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)).resize((640, 640), Image.Resampling.BILINEAR)
    images = np.asarray(rgb, dtype=np.float32).transpose(2, 0, 1)[None] / 255
    return tuple(v[0] for v in model.run(["labels", "boxes", "scores"], {
        "images": images, "orig_target_sizes": np.array([[w, h]], dtype=np.int64)}))


def _multiple_people(box, actors, blocks):
    # Reuse the locator's cutoffs for duplicate action boxes. Partial overlap
    # with a distinct shooter or blocker can contaminate the appearance crop.
    return (any(.20 <= _iou(box, actor) < .45 for actor in actors)
            or any(.20 <= _iou(box, block) < .50 for block in blocks))


def _observations(model, frame, ms, trajectory):
    h, w = frame.shape[:2]
    labels, boxes, scores = _detections(model, frame)
    idx = np.flatnonzero(np.isin(labels, [6, 7]) & (scores >= .25))
    blocks = boxes[(labels == 8) & (scores >= .4)]
    # Nearby players can be detected without a shooting or blocking action.
    other_actors = boxes[np.isin(labels, [4, 5]) & (scores >= .36)]
    actors = np.clip(np.rint(np.concatenate([boxes[idx], other_actors])), [0, 0, 0, 0], [w, h, w, h])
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
                     "crop": frame[y:b, x:r].copy(), "multiple_people": _multiple_people(box, actors, blocks)})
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


def group_shooters(*, videos, candidates, references, output_dir, progress, cancel_check):
    def check():
        if cancel_check and cancel_check():
            raise PipelineCancelled("JOB_CANCELLED")
    check()
    candidates = [r for r in candidates if r.get("source") != "manual"]
    if not candidates:
        return []
    detector, encoder = _sessions()
    output = Path(output_dir).resolve()
    output.mkdir(parents=True, exist_ok=True)
    by_video = {v["id"]: v for v in videos}
    rows, failed = [], set()
    readable = processed = 0
    for vid in dict.fromkeys(c["video_id"] for c in candidates):
        source = by_video.get(vid, {}).get("source_path")
        cap = cv2.VideoCapture(str(source)) if source else None
        try:
            for c in (c for c in candidates if c["video_id"] == vid):
                check()
                row = {"candidate_id": c["id"], "video_id": vid, "event_time_ms": c["event_time_ms"]}
                if cap is None or not cap.isOpened():
                    failed.add(vid)
                else:
                    try:
                        best = _locate(cap, cap.get(cv2.CAP_PROP_FPS) or 30., c, detector, cancel_check)
                    except (OSError, cv2.error):
                        failed.add(vid)
                    else:
                        readable += 1
                        if best:
                            key = hashlib.sha256(c["id"].encode()).hexdigest()
                            path = output / (key + ".jpg")
                            ok, jpg = cv2.imencode(".jpg", best["crop"])
                            if not ok:
                                raise OSError("投手预览图编码失败")
                            path.write_bytes(jpg.tobytes())
                            row.update(preview_path=str(path), bbox_xyxy=list(best["box"]), digest=hashlib.sha256(jpg).digest(),
                                       frame_time_ms=best["ms"], feature=describe(encoder, best["crop"]))
                            if best.get("multiple_people"):
                                row["multiple_people"] = True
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
    identify([r for r in rows if r.get("feature") is not None and not r.get("multiple_people")
              and r["video_id"] not in failed], refs, check)
    results = [{k: v for k, v in r.items() if k not in ("feature", "digest", "event_time_ms", "video_id")} for r in rows]
    return {"results": results, "failed_sources": sorted(failed)} if failed else results
