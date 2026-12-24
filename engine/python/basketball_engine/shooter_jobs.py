"""Run offline shooter grouping without holding project or review locks during inference."""

import json
import re
import shutil
import sqlite3
import struct
import time
from contextlib import closing
from pathlib import Path

from . import shooters
from .adapters.analysis import PipelineCancelled
from .diagnostics import log_diagnostic
from .protocol import ProtocolError
from .request_control import heavy_worker_lease, set_cancel_event
from .storage import new_id, now_iso


def run_adapter(**kwargs):
    from .adapters.shooter_grouping import group_shooters

    return group_shooters(**kwargs)


def try_owner_lock(store, name="shooter"):
    # A separate SQLite writer lock works across processes on both Windows and
    # macOS. Process exit releases it even after a hard kill. Project edits
    # continue to use project.db throughout inference.
    db = sqlite3.connect(store.root / f".{name}-owner.sqlite", timeout=0, check_same_thread=False)
    try:
        db.execute("BEGIN IMMEDIATE")
    except sqlite3.Error as exc:
        db.close()
        if exc.sqlite_errorcode & 0xFF == sqlite3.SQLITE_BUSY:
            return None
        raise
    return db


def reconcile(service, store, pid):
    args = {"project_id": pid, "job_type": "shooter_grouping", "states": ("queued", "running")}
    if not any(job["id"] not in service._job_threads for job in store.list_jobs(**args)):
        return
    owner = try_owner_lock(store)
    if owner is None:
        return
    with closing(owner):
        # The previous owner may have finished between our first query and
        # acquiring the lock. Its committed previews must survive that race.
        for job in store.list_jobs(**args):
            cancelled = job["stage"] == "cancelling"
            store.update_job(
                job["id"],
                state="cancelled" if cancelled else "failed",
                stage="cancelled" if cancelled else "interrupted",
                error_code="JOB_CANCELLED" if cancelled else "SHOOTER_INTERRUPTED",
                error_message="识别已取消" if cancelled else "上次识别已中断，可以重新识别",
            )
            if re.fullmatch(r"job_[0-9a-f]{32}", job["id"]):
                shutil.rmtree(store.root / "artifacts/shooter/runs" / job["id"], ignore_errors=True)


def guard_relink(store, project_id):
    jobs = store.list_jobs(project_id=project_id, job_type="shooter_grouping", states=("running", "queued"))
    if jobs:
        raise ProtocolError(
            "PROJECT_BUSY", "请先取消投篮人识别再重新关联视频", {"job_ids": [job["id"] for job in jobs]}
        )


def pinned_previews(store, db):
    pinned = set()
    rows = db.execute("""SELECT a.candidate_id,a.preview FROM shooter_auto a
                       JOIN shooter_manual m ON m.candidate_id=a.candidate_id WHERE a.preview IS NOT NULL""")
    for cid, preview in rows.fetchall():
        path = shooters.shot_image_path(store, preview)
        if path is not None and path.is_file():
            pinned.add(cid)
        else:
            db.execute("UPDATE shooter_auto SET preview=NULL WHERE candidate_id=?", (cid,))
    return pinned


def _collect_cached_and_prototypes(store, db, candidates, preserved):
    people = shooters.identities(db)
    candidate_ids = {c["id"] for c in candidates}
    candidate_meta = {
        r["id"]: (r["video_id"], r["event_time_ms"])
        for r in db.execute("SELECT id, video_id, event_time_ms FROM candidates")
    }
    cached = {}
    prototypes = []
    for row in shooters.effective_rows(db):
        cid = row["candidate_id"]
        vector = row["vector"]
        if not row["preview"] or vector is None or len(vector) != 256 * 4:
            continue
        path = shooters.shot_image_path(store, row["preview"])
        if path is None or not path.is_file():
            continue
        try:
            evidence = json.loads(row["evidence"] or "{}")
        except ValueError:
            evidence = {}
        if cid in candidate_ids and cid not in preserved:
            cached[cid] = {
                "preview_path": str(path),
                "vector": bytes(vector),
                "evidence": evidence,
            }
        sid = row["shooter_id"]
        if (
            row["source"] == "manual"
            and sid in people
            and not people[sid]["anonymous"]
            and not row["rejected"]
        ):
            vid, event_ms = candidate_meta.get(cid, (None, None))
            prototypes.append({
                "shooter_id": sid,
                "candidate_id": cid,
                "video_id": vid,
                "event_time_ms": event_ms,
                "preview_path": str(path),
                "vector": bytes(vector),
            })
    return cached, prototypes


def start(service, payload):
    store = service._require_store(payload)
    scope = shooters.normalize_scope(payload.get("scope"))
    force_full = payload.get("force_full", False)
    if not isinstance(force_full, bool):
        raise ProtocolError("INVALID_REQUEST", "force_full 必须是布尔值")
    with service._job_lock:
        identity = service._project_identity(store)
        service._require_idle_heavy_worker()
        if service._unfinished_heavy_jobs(store, identity[-1]):
            raise ProtocolError("JOB_RECOVERY_REQUIRED", "请先恢复或取消未完成的任务")
        lease = heavy_worker_lease()
        owner = None
        try:
            owner = try_owner_lock(store)
            if owner is None:
                raise ProtocolError("JOB_ALREADY_RUNNING", "本项目正在识别投篮人")
            return start_owned(service, store, identity, owner, lease=lease, scope=scope, force_full=force_full)
        except BaseException:
            if owner is not None:
                owner.close()
            lease.close()
            raise


def start_owned(service, store, identity, owner, prepare_id=None, *, lease=None,
                scope=shooters.DEFAULT_SHOOTER_SCOPE, force_full=False):
    scope = shooters.normalize_scope(scope)
    effective_scope = scope
    with shooters.session(store) as db:
        candidates = [c for c in store.list_candidates(connection=db) if shooters.in_scope(c, effective_scope)]
        if not candidates and scope in {"goals", "goals_and_suspect"}:
            fallback = [
                c for c in store.list_candidates(connection=db) if shooters.in_scope(c, "all_eligible")
            ]
            if fallback:
                effective_scope = "all_eligible"
                candidates = fallback
        if not candidates:
            raise ProtocolError("NO_SHOOTER_CANDIDATES", "没有可识别的候选片段")
        preserved = pinned_previews(store, db) | {
            row["candidate_id"]
            for row in shooters.effective_rows(db)
            if row["source"] == "manual" and not row["shooter_id"]
        }
        for candidate in candidates:
            if candidate["id"] in preserved:
                candidate["source"] = "manual"
        cached, prototypes = _collect_cached_and_prototypes(store, db, candidates, preserved)
        skip_empty = set()
        if force_full:
            cached = {}
        else:
            skip_empty = shooters.known_empty_ids(
                db,
                [c for c in candidates if c["id"] not in preserved and c["id"] not in cached],
                [dict(r) for r in db.execute("SELECT id, source_fingerprint FROM videos")],
            )
        refs = shooters.references(db)
        rid = shooters.settings(db)["roster_id"]
        active_videos = {c["video_id"] for c in candidates}
        videos = [
            dict(r)
            for r in db.execute("SELECT * FROM videos ORDER BY sort_index")
            if r["id"] in active_videos
        ]
        for video in videos:
            roi = db.execute(
                "SELECT * FROM rois WHERE video_id=? AND is_active=1", (video["id"],)
            ).fetchone()
            video["roi"] = dict(roi) if roi else None
            if roi:
                video["roi"]["calibration"] = json.loads(roi["calibration_json"])
        job = store.create_job(
            identity[-1],
            None,
            "shooter_grouping",
            {"processed": 0, "total": len(candidates), "scope": effective_scope},
            connection=db,
            prepare_id=prepare_id,
        )
    jid = job["id"]
    try:
        service._launch_project_worker(
            jid,
            run,
            (service, store, identity, jid, videos, candidates, rid, refs, owner, effective_scope, cached,
             prototypes, skip_empty),
            lease=lease,
        )
    except RuntimeError as exc:
        store.update_job(
            jid, state="failed", stage="failed", error_code="SHOOTER_FAILED", error_message=str(exc)
        )
        raise ProtocolError("SHOOTER_FAILED", "无法启动识别任务") from exc
    return {"job": {**job, "type": "shooter_grouping"}}


def run(service, store, identity, jid, videos, candidates, rid, refs, owner,
        scope=shooters.DEFAULT_SHOOTER_SCOPE, cached=None, prototypes=None, skip_empty=None):
    cached = cached or {}
    skip_empty = skip_empty or set()
    prototypes = prototypes or []
    event = service._job_cancel_events[jid]
    directory = store.root / "artifacts/shooter/runs" / jid
    checkpoint = {
        "processed": 0,
        "total": len(candidates),
        "scope": scope,
        "failed_sources": [],
        "dropped_count": 0,
        "reused_count": 0,
        "inferred_count": 0,
        "skipped_empty_count": 0,
    }

    next_poll = 0.0

    def cancelled():
        nonlocal next_poll
        now = time.monotonic()
        if not event.is_set() and now >= next_poll:
            next_poll = now + 0.25
            if (store.get_job(jid) or {}).get("stage") == "cancelling":
                event.set()
        return event.is_set()

    def progress(done, total):
        if cancelled():
            raise PipelineCancelled("JOB_CANCELLED")
        service._check_project_identity(store, identity)
        checkpoint["processed"] = min(checkpoint["total"], done)
        store.update_job(
            jid,
            state="running",
            stage="recognizing",
            progress=min(0.99, done / max(total, 1)),
            checkpoint=checkpoint,
        )

    try:
        set_cancel_event(event)
        directory.mkdir(parents=True)
        progress(0, len(candidates))
        sources = {}
        for video in videos:
            try:
                path = service._validated_original_source(video)
                sources[video["id"]] = (path, service._source_identity(path))
            except (ProtocolError, OSError):
                checkpoint["failed_sources"].append(video["id"])
        valid = [v for v in videos if v["id"] in sources]
        if not valid:
            raise ProtocolError("SHOOTER_ALL_SOURCES_FAILED", "所有原视频均不可读取或已变化")
        items = [c for c in candidates if c["video_id"] in sources]
        results = run_adapter(
            videos=valid,
            candidates=items,
            references=refs,
            output_dir=directory,
            progress=progress,
            cancel_check=cancelled,
            cached=cached,
            prototypes=prototypes,
            skip_empty=skip_empty,
            return_meta=True,
        )
        failed_sources = set(checkpoint["failed_sources"])
        if isinstance(results, dict):
            failed_sources.update(results.get("failed_sources") or [])
            for key in ("shooter_device", "shooter_providers", "reused_count", "inferred_count",
                        "skipped_empty_count"):
                if key in results:
                    checkpoint[key] = results[key]
            results = results["results"]
        for vid, (path, old) in sources.items():
            try:
                service._check_source_identity(path, old)
            except ProtocolError:
                failed_sources.add(vid)
        checkpoint["failed_sources"] = sorted(failed_sources)
        if len(checkpoint["failed_sources"]) == len(videos):
            raise ProtocolError("SHOOTER_ALL_SOURCES_FAILED", "所有原视频均已变化")
        with service._job_lock:
            if cancelled():
                raise PipelineCancelled("JOB_CANCELLED")
            service._check_project_identity(store, identity)
            with shooters.session(store) as db:
                stale = publish(store, db, jid, videos, items, rid, refs, results, checkpoint, directory,
                                prototypes=prototypes)
        log_diagnostic(
            f"shooter_grouping completed job={jid} scope={scope} total={len(items)} "
            f"reused={checkpoint.get('reused_count', 0)} inferred={checkpoint.get('inferred_count', 0)} "
            f"skipped_empty={checkpoint.get('skipped_empty_count', 0)} "
            f"shooter_device={checkpoint.get('shooter_device', 'unknown')}"
        )
        for path in stale:
            if path.parent == directory.parent and path != directory:
                shutil.rmtree(path, ignore_errors=True)
    except Exception as exc:  # noqa: BLE001 - every worker exit must leave a recoverable job.
        shutil.rmtree(directory, ignore_errors=True)
        with service._job_lock:
            if service._project_identity(store) == identity:
                was_cancelled = (
                    event.is_set()
                    or isinstance(exc, PipelineCancelled)
                    or (store.get_job(jid) or {}).get("stage") == "cancelling"
                )
                state = "cancelled" if was_cancelled else "failed"
                code = "JOB_CANCELLED" if was_cancelled else getattr(exc, "code", "SHOOTER_FAILED")
                if isinstance(exc, ProtocolError) and "failed_sources" in exc.details:
                    checkpoint["failed_sources"] = exc.details["failed_sources"]
                store.update_job(
                    jid,
                    state=state,
                    stage=state,
                    error_code=code,
                    error_message="识别已取消" if was_cancelled else str(exc),
                    checkpoint=checkpoint,
                )
    finally:
        set_cancel_event(None)
        with service._job_lock:
            service._job_threads.pop(jid, None)
            service._job_cancel_events.pop(jid, None)
            owner.close()


def publish(store, db, jid, videos, items, rid, refs, results, checkpoint, directory, *, prototypes=None):
    prototypes = prototypes or []
    current_videos = {r["id"]: r for r in db.execute("SELECT * FROM videos")}
    fields = (
        "source_fingerprint",
        "source_path",
        "source_size_bytes",
        "source_mtime_ns",
        "width",
        "height",
        "rotation",
        "user_rotation",
    )
    usable = {
        v["id"]
        for v in videos
        if v["id"] in current_videos
        and v["id"] not in checkpoint["failed_sources"]
        and all(current_videos[v["id"]][key] == v[key] for key in fields)
    }
    original = {c["id"]: c for c in items}
    current = {
        c["id"]: c
        for c in store.list_candidates(connection=db)
        if shooters.eligible(c, include_likely_miss=True)
    }
    roster_known = {r["shooter_id"] for r in refs}
    proto_known = {p["shooter_id"] for p in prototypes}
    known = roster_known | proto_known
    roster_unchanged = shooters.settings(db)["roster_id"] == rid and shooters.references(db) == refs
    old_dirs = preview_directories(store, db)
    previous_groups = {}
    for row in db.execute("SELECT shooter_id,candidate_id FROM shooter_auto WHERE shooter_id LIKE 'anon_%'"):
        previous_groups.setdefault(row["shooter_id"], set()).add(row["candidate_id"])
    previous_ids = {frozenset(cids): sid for sid, cids in previous_groups.items()}
    preserved_flags = {
        row["candidate_id"]: (row["confirmed"], row["rejected"])
        for row in db.execute("SELECT candidate_id, confirmed, rejected FROM shooter_appearance")
    }
    # Keep the reviewed image and original machine decision under a manual
    # override, including overrides applied while inference was in progress.
    pinned = pinned_previews(store, db)
    db.execute("""DELETE FROM shooter_auto WHERE preview IS NULL OR candidate_id NOT IN (
               SELECT candidate_id FROM shooter_manual)""")
    clusters, pending, seen = {}, [], set()
    video_rows = {v["id"]: v for v in videos}
    for result in results:
        cid = result["candidate_id"]
        if cid in pinned:
            continue
        old, live = original.get(cid), current.get(cid)
        if (
            not old
            or not live
            or live["video_id"] not in usable
            or any(old[k] != live[k] for k in ("video_id", "roi_id", "event_time_ms", "created_at"))
        ):
            checkpoint["dropped_count"] += 1
            continue
        if cid in seen:
            raise ValueError("识别返回了重复候选")
        seen.add(cid)
        sid, key = result.get("shooter_id"), result.get("group_key")
        if sid is not None and sid not in known:
            raise ValueError("识别返回了名单外身份")
        if not roster_unchanged and sid and sid in roster_known and sid not in proto_known:
            sid = None
        if not sid and key is not None:
            clusters.setdefault(key, []).append(cid)
        preview = result.get("preview_path")
        if preview:
            db.execute("DELETE FROM shooter_empty WHERE candidate_id=?", (cid,))
        elif result.get("no_portrait"):
            shooters.record_empty(db, old, video_rows[old["video_id"]])
        if preview:
            path = Path(preview).resolve()
            if not path.is_relative_to(directory) or not path.is_file():
                raise ValueError("识别返回了无效的出手图")
            preview = path.relative_to(store.root).as_posix()
        evidence = {
            k: result[k]
            for k in ("bbox_xyxy", "frame_time_ms", "reason", "shirt_color")
            if k in result
        }
        evidence["extract_version"] = shooters.SHOOTER_EXTRACT_VERSION
        pending.append((cid, sid, key, preview, json.dumps(evidence), result.get("appearance")))
    by_key = {}
    count = db.execute("SELECT COUNT(*) FROM shooter_identities WHERE id LIKE 'anon_%'").fetchone()[0]
    for key, members in clusters.items():
        if len(members) < 2:
            continue
        # Only reuse groups still attached to these events. Reanalysis and
        # relinking discard auto rows even when a detector regenerates the same IDs.
        sid = previous_ids.get(frozenset(members))
        if sid is None:
            sid = new_id("anon")
            count += 1
            shooters.remember_identity(db, sid, f"球员 {count}", True)
        by_key[key] = sid
    people = shooters.identities(db)
    for cid, sid, key, preview, evidence, appearance in pending:
        if sid:
            shooters.remember_identity(db, sid, people[sid]["name"])
        db.execute(
            "INSERT INTO shooter_auto VALUES(?,?,?,?)", (cid, sid or by_key.get(key), preview, evidence)
        )
        if preview and appearance is not None:
            confirmed, rejected = preserved_flags.get(cid, (0, 0))
            db.execute(
                "INSERT INTO shooter_appearance(candidate_id,vector,confirmed,rejected) VALUES(?,?,?,?)",
                (cid, struct.pack("<256f", *appearance), confirmed, rejected),
            )
    checkpoint["processed"] = checkpoint["total"]
    updated = db.execute(
        """UPDATE jobs SET state='completed',stage='published',progress=1,
                            checkpoint_json=?,finished_at=?,updated_at=?
                            WHERE id=? AND state IN ('queued','running') AND stage IS NOT 'cancelling'""",
        (json.dumps(checkpoint), now_iso(), now_iso(), jid),
    )
    if updated.rowcount != 1:
        raise PipelineCancelled("JOB_CANCELLED")
    return old_dirs - preview_directories(store, db)


def preview_directories(store, db):
    return {
        path.parent
        for row in db.execute("SELECT DISTINCT preview FROM shooter_auto WHERE preview IS NOT NULL")
        if (path := shooters.shot_image_path(store, row[0])) is not None
    }
