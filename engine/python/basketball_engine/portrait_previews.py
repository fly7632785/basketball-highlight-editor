"""Project-owned portrait previews, keyed by the concrete output interval."""

import hashlib
import json
import os
from functools import lru_cache
from pathlib import Path
from tempfile import TemporaryDirectory

from . import ANALYSIS_ALGORITHM_VERSION
from .adapters.analysis import PipelineCancelled
from .adapters.export import overlapping_candidate_groups
from .protocol import ProtocolError
from .request_control import fingerprint


VERSION = 1
DIRECTORY = Path("artifacts/portrait_previews")


def work_path(store, job_id):
    return store.root / DIRECTORY / f".working-{job_id}"


@lru_cache(maxsize=12)
def _model_fingerprint(path, stat_signature):
    return fingerprint(path)


def _model_version(service):
    model = service._default_model_path(Path(__file__).resolve().parents[3])
    person = os.environ.get("BHE_PORTRAIT_PERSON_MODEL")
    models = (model, model.with_suffix(".onnx"), model.with_suffix(".static.onnx"),
              Path(person).expanduser() if person else model.parent / "local/yolo11n.pt")
    return [_model_fingerprint(path, service._source_identity(path)) if path.is_file() else None
            for path in models]


def units(candidates, mode, effect):
    if mode == "merge" and effect == "none":
        return [[candidate for _, candidate in group] for group in overlapping_candidate_groups(candidates)]
    return [[candidate] for candidate in candidates]


def content_key(members, videos, mode, effect, group, model_version):
    # Selection filters only matter when they change the members of this interval.
    fields = ("id", "event_time_ms", "review_start_ms", "review_end_ms", "rim", "manual", "trail", "tags", "shooter_id")
    sources = ("source_fingerprint", "source_size_bytes", "source_mtime_ns", "width", "height", "rotation")
    content = [VERSION, ANALYSIS_ALGORITHM_VERSION, model_version, "portrait_916", mode, effect, group, [
        [{key: candidate.get(key) for key in fields},
         {key: videos[candidate["video_id"]].get(key) for key in sources}]
        for candidate in members
    ]]
    return hashlib.sha256(json.dumps(content, sort_keys=True).encode("utf-8")).hexdigest()


def lookup(store, key):
    expected = DIRECTORY / key / "preview.mp4"
    with store.connect() as db:
        row = db.execute("SELECT * FROM portrait_previews WHERE content_key=?", (key,)).fetchone()
    if not row or row["path"] != expected.as_posix():
        return None
    path = store.root / expected
    if not path.is_file() or path.stat().st_size <= 0:
        return None
    return {"path": str(path), "start_ms": row["start_ms"], "end_ms": row["end_ms"],
            "no_tracking": bool(row["no_tracking"])}


def has_entries(store):
    with store.connect() as db:
        return db.execute("SELECT 1 FROM portrait_previews LIMIT 1").fetchone() is not None


def lookup_selection(service, store, candidates, mode, effect, group, candidate_id):
    videos = {vid: store.video(vid) for vid in dict.fromkeys(c["video_id"] for c in candidates)}
    for candidate in candidates:
        candidate["source_path"] = videos[candidate["video_id"]]["source_path"]
    members = next(items for items in units(candidates, mode, effect)
                   if any(item["id"] == candidate_id for item in items))
    key = content_key(members, videos, mode, effect, group, _model_version(service))
    hit = lookup(store, key)
    if hit:
        for vid in {candidate["video_id"] for candidate in members}:
            service._validated_source(videos[vid], verify_content=False)
    return hit


def prepare(service, store, job_id, progress, cancelled):
    try:
        _, _, candidates = service._export_candidate_snapshot(store, None, {"tiers": ["must"]})
    except ProtocolError as exc:
        if exc.code == "NO_EXPORT_CANDIDATES":
            return 0
        raise
    identity = service._project_identity(store)
    parent = store.root / DIRECTORY
    parent.mkdir(parents=True, exist_ok=True)
    videos = service._export_videos(store, candidates)
    service._prepare_export_candidates(candidates, videos)
    model_version = _model_version(service)
    pending = []
    for members in units(candidates, "merge", "none"):
        key = content_key(members, videos, "merge", "none", None, model_version)
        if lookup(store, key) is None:
            pending.append((key, members[0]["id"]))
    progress(0, len(pending))
    timing = {}
    work = work_path(store, job_id)
    work.mkdir()
    try:
        for index, (key, candidate_id) in enumerate(pending, 1):
            if cancelled():
                raise PipelineCancelled("JOB_CANCELLED")
            with TemporaryDirectory(dir=work) as staging:
                result = service._render_portrait_preview(
                    store, identity, candidates, videos, "merge", "none", candidate_id,
                    Path(staging), cancelled, preview_timing=timing,
                )
                output = parent / key / "preview.mp4"
                with service._job_lock:
                    if cancelled():
                        raise PipelineCancelled("JOB_CANCELLED")
                    output.parent.mkdir(exist_ok=True)
                    Path(result["files"][0]).replace(output)
                    with store.connect() as db:
                        db.execute("INSERT OR REPLACE INTO portrait_previews VALUES (?, ?, ?, ?, ?, ?)", (
                            key, output.relative_to(store.root).as_posix(), result["preview_start_ms"],
                            result["preview_end_ms"], int(result["no_tracking"]), None,
                        ))
            progress(index, len(pending))
    finally:
        work.rmdir()
    return len(pending)
