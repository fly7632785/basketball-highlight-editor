"""Project-owned portrait previews, keyed by the concrete output interval."""

import hashlib
import json
import os
import shutil
import tempfile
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


def content_key(members, videos, mode, effect, model_version):
    # Selection filters only matter when they change the members of this interval.
    # The group that selected the members is not part of the key: the rendered
    # interval is fully described by the members and the export settings, so a
    # per-shooter request whose members match a plain merged unit still hits.
    # shooter_id is a selection attribute as well (it picks the group, not the
    # pixels), so it stays out too; the clips' own fields are in the key.
    fields = ("id", "event_time_ms", "review_start_ms", "review_end_ms", "rim", "manual", "trail", "tags")
    sources = ("source_fingerprint", "source_size_bytes", "source_mtime_ns", "width", "height", "rotation", "user_rotation")
    content = [VERSION, ANALYSIS_ALGORITHM_VERSION, model_version, "portrait_916", mode, effect, [
        [{key: candidate.get(key) for key in fields},
         {key: videos[candidate["video_id"]].get(key) for key in sources}]
        for candidate in members
    ]]
    return hashlib.sha256(json.dumps(content, sort_keys=True).encode("utf-8")).hexdigest()


def lookup(store, key):
    with store.connect() as db:
        row = db.execute("SELECT * FROM portrait_previews WHERE content_key=?", (key,)).fetchone()
    return _saved_file(store, key, row)


def _saved_file(store, key, row):
    expected = DIRECTORY / key / "preview.mp4"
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


def selection_key(service, store, candidates, mode, effect, candidate_id, videos=None):
    if videos is None:
        videos = {vid: store.video(vid) for vid in dict.fromkeys(c["video_id"] for c in candidates)}
    for candidate in candidates:
        candidate.setdefault("source_path", videos[candidate["video_id"]]["source_path"])
    members = next(items for items in units(candidates, mode, effect)
                   if any(item["id"] == candidate_id for item in items))
    return content_key(members, videos, mode, effect, _model_version(service)), members, videos


def save_rendered_preview(store, key, rendered_path, start_ms, end_ms, no_tracking):
    source = Path(rendered_path)
    output = store.root / DIRECTORY / key / "preview.mp4"
    output.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=".preview-", suffix=".tmp", dir=output.parent)
    os.close(fd)
    tmp_path = Path(tmp_name)
    try:
        try:
            tmp_path.unlink(missing_ok=True)
            os.link(source, tmp_path)
        except OSError:
            shutil.copy2(source, tmp_path)
        os.replace(tmp_path, output)
    except BaseException:
        try:
            tmp_path.unlink(missing_ok=True)
        except OSError:
            pass
        raise
    with store.connect() as db:
        db.execute(
            "INSERT OR REPLACE INTO portrait_previews VALUES (?, ?, ?, ?, ?, ?)",
            (
                key,
                output.relative_to(store.root).as_posix(),
                int(start_ms),
                int(end_ms),
                int(bool(no_tracking)),
                None,
            ),
        )
    return {
        "path": str(output),
        "start_ms": int(start_ms),
        "end_ms": int(end_ms),
        "no_tracking": bool(no_tracking),
    }


def lookup_selection(service, store, candidates, mode, effect, candidate_id):
    key, members, videos = selection_key(service, store, candidates, mode, effect, candidate_id)
    hit = lookup(store, key)
    if hit:
        for vid in {candidate["video_id"] for candidate in members}:
            service._validated_source(videos[vid], verify_content=False)
    return hit


def status(service, store, payload):
    """Resolve default picker previews in one read, without launching the encoder."""
    mode = payload.get("mode", "merge")
    effect = payload.get("effect", "none")
    excluded = payload.get("exclude_candidate_ids", [])
    if not isinstance(excluded, list) or not all(isinstance(item, str) for item in excluded):
        raise ProtocolError("INVALID_REQUEST", "排除片段清单无效")
    excluded = set(excluded)
    _, _, clips = service._export_candidate_snapshot(store, None, {**payload, "exclude_candidate_ids": []})
    videos = {vid: store.video(vid) for vid in dict.fromkeys(c["video_id"] for c in clips)}
    invalid = set()
    for vid, video in videos.items():
        try:
            service._validated_source(video, verify_content=False)
        except (ProtocolError, OSError):
            invalid.add(vid)
    for clip in clips:
        clip["source_path"] = videos[clip["video_id"]]["source_path"]
    with store.connect() as db:
        saved = {row["content_key"]: row for row in db.execute("SELECT * FROM portrait_previews")}
    version = _model_version(service)
    result = {}
    render_mode = "merge" if mode == "merge_by_player" else mode

    def collect(selection, only=None):
        groups = service._batch_export_units({
            "candidate_snapshot": selection, "mode": mode,
        }) if mode == "merge_by_player" else [(None, selection)]
        for name, group in groups:
            if only is not None and not any(c["id"] == only for c in group):
                continue
            for members in units(group, render_mode, effect):
                if only is not None and not any(c["id"] == only for c in members):
                    continue
                key = content_key(members, videos, render_mode, effect, version)
                if any(c["video_id"] in invalid for c in members):
                    continue
                hit = _saved_file(store, key, saved.get(key))
                for member in members:
                    cid = member["id"]
                    if only is not None and cid != only:
                        continue
                    # The picker opens group zero; retain all names for its menu.
                    info = result.setdefault(cid, {"content_key": key, "group_names": [], **(hit or {})})
                    if name is not None:
                        info["group_names"].append(name)

    collect([c for c in clips if c["id"] not in excluded])
    # An unchecked card can still be visited. Include just that card in its
    # own selection, preserving the original ordering for group zero.
    for clip in clips:
        if clip["id"] in excluded:
            collect([c for c in clips if c["id"] not in excluded or c is clip], clip["id"])
    return {"clips": result}


def prepare(service, store, job_id, progress, cancelled):
    units_spec = _prepare_units(service, store)
    if not units_spec:
        return 0
    candidates = [candidate for members, _ in units_spec for candidate in members]
    identity = service._project_identity(store)
    parent = store.root / DIRECTORY
    parent.mkdir(parents=True, exist_ok=True)
    videos = service._export_videos(store, candidates)
    service._prepare_export_candidates(candidates, videos)
    model_version = _model_version(service)
    pending = []
    for members, candidate_id in units_spec:
        key = content_key(members, videos, "merge", "none", model_version)
        if lookup(store, key) is None:
            pending.append((key, members, candidate_id))
    progress(0, len(pending))
    timing = {}
    work = work_path(store, job_id)
    work.mkdir()
    try:
        for index, (key, members, candidate_id) in enumerate(pending, 1):
            if cancelled():
                raise PipelineCancelled("JOB_CANCELLED")
            with TemporaryDirectory(dir=work) as staging:
                result = service._render_portrait_preview(
                    store, identity, members, videos, "merge", "none", candidate_id,
                    Path(staging), cancelled, preview_timing=timing,
                )
                with service._job_lock:
                    if cancelled():
                        raise PipelineCancelled("JOB_CANCELLED")
                    save_rendered_preview(
                        store,
                        key,
                        result["files"][0],
                        result["preview_start_ms"],
                        result["preview_end_ms"],
                        result["no_tracking"],
                    )
            progress(index, len(pending))
    finally:
        work.rmdir()
    return len(pending)


def _prepare_units(service, store):
    """Render the units the export picker requests with its default settings.

    The export page starts in "merge" mode with no effect, the must tier and
    no per-shooter scope, so prepare exactly that: every merged must-tier
    interval, whether or not its clips already have a shooter assignment.
    Other selections (per-shooter scope, suspect tier, effects, separate
    clips) keep rendering on demand; their members differ from these units.
    """
    try:
        _, _, candidates = service._export_candidate_snapshot(store, None, {"tiers": ["must"]})
    except ProtocolError as exc:
        if exc.code == "NO_EXPORT_CANDIDATES":
            return []
        raise
    for candidate in candidates:
        candidate["source_path"] = store.video(candidate["video_id"])["source_path"]
    return [(members, members[0]["id"]) for members in units(candidates, "merge", "none")]
