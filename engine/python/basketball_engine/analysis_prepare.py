"""Durable, opt-in analysis batches and their serial preparation stages."""

import json
import shutil
import threading
from contextlib import closing

from . import portrait_previews, shooter_jobs, shooters
from .adapters.analysis import PipelineCancelled
from .diagnostics import log_diagnostic
from .protocol import ProtocolError
from .request_control import heavy_worker_lease, set_cancel_event


TYPE = "analysis_prepare"
STAGES = ("portrait_follow", "shooter_grouping")
ACTIVE = {"queued", "running"}


def options(payload):
    raw = payload.get("prepare_options", {})
    if not isinstance(raw, dict) or any(type(raw[key]) is not bool for key in STAGES if key in raw):
        raise ProtocolError("INVALID_REQUEST", "分析准备选项必须是布尔值")
    return {key: raw.get(key, False) for key in STAGES}


def start(service, store, project_id, payload, selected):
    video_id = payload.get("video_id")
    video_ids = payload.get("prepare_video_ids", [video_id])
    if (not isinstance(video_ids, list) or not video_ids or video_ids[0] != video_id
            or not all(isinstance(vid, str) and store.video(vid) for vid in video_ids)
            or len(set(video_ids)) != len(video_ids)):
        raise ProtocolError("INVALID_REQUEST", "分析准备的视频清单无效")
    parameters = {key: value for key, value in payload.items()
                  if key not in {"project_root", "video_id", "prepare_options", "prepare_video_ids"}}
    parameters["mode"] = parameters.get("mode") or store.analysis_mode()
    checkpoint = {
        "video_ids": video_ids, "video_index": 0, "parameters": parameters,
        "prepare_options": selected, "child_id": None,
        "stages": {key: {"state": "queued"} for key in STAGES if selected[key]},
    }
    lease = heavy_worker_lease(preparing=True)
    try:
        with store.connect() as db:
            db.execute("BEGIN IMMEDIATE")
            store._guard_shooter_conflict(db, "shooter_grouping")
            job = store.create_job(project_id, None, TYPE, checkpoint, connection=db)
        launch(service, store, job["id"], lease)
    except BaseException:
        lease.close()
        raise
    return {"job": snapshot(service, store, store.get_job(job["id"]))}


def launch(service, store, batch_id, lease, owner=None):
    """Called with the same admission lock used by analysis and export."""
    owner = owner if owner is not None else shooter_jobs.try_owner_lock(store, "analysis-prepare")
    if owner is None:
        raise ProtocolError("JOB_ALREADY_RUNNING", "分析准备正在运行")
    thread = threading.Thread(target=run, args=(service, store, batch_id, owner, lease),
                              name=f"analysis-prepare-{batch_id}", daemon=True)
    try:
        service._prepare_threads[batch_id] = thread
        thread.start()
    except RuntimeError:
        service._prepare_threads.pop(batch_id, None)
        owner.close()
        raise


def snapshot(service, store, job):
    thread = service._prepare_threads.get(job["id"])
    attached = thread is not None and thread.is_alive()
    checkpoint = service._decode_checkpoint(job)
    if not attached and job["state"] in ACTIVE:
        owner = shooter_jobs.try_owner_lock(store, "analysis-prepare")
        attached = owner is None
        if owner is not None:
            with closing(owner):
                if job["stage"] == "cancelling":
                    _cancel_interrupted(service, store, job["id"], checkpoint)
                    job = store.get_job(job["id"])
    child_id = checkpoint["child_id"]
    child = store.get_job(child_id) if child_id else None
    return {
        **job, "checkpoint": checkpoint,
        "child": {**child, "checkpoint": service._decode_checkpoint(child)} if child else None,
        "recoverable": job["state"] in ACTIVE and not attached,
    }


def _record(job):
    return {key: job[key] for key in ("state", "error_code", "error_message")}

NO_HOOP_MARKER = "No hoop detections found"
NO_HOOP_SKIP_MESSAGE = "已跳过：未检测到篮筐"

def _missing_hoop(record):
    return NO_HOOP_MARKER in (record.get("error_message") or "")


def _interrupted_child(service, store, checkpoint):
    child_id = checkpoint["child_id"]
    if not child_id:
        return None
    child = store.get_job(child_id)
    if child["type"] == "shooter_grouping":
        shooter_jobs.reconcile(service, store, child["project_id"])
    elif child["type"] == "portrait_follow" and child["state"] in ACTIVE:
        shutil.rmtree(portrait_previews.work_path(store, child_id), ignore_errors=True)
    return store.get_job(child_id)


def _cancelled(store, batch_id, checkpoint):
    for key, phase in checkpoint["stages"].items():
        if phase["state"] in ACTIVE:
            checkpoint["stages"][key] = {"state": "cancelled"}
    checkpoint["child_id"] = None
    store.update_job(batch_id, state="cancelled", stage="cancelled", checkpoint=checkpoint)


def _cancel_interrupted(service, store, batch_id, checkpoint):
    child = _interrupted_child(service, store, checkpoint)
    if child and child["state"] in ACTIVE:
        store.update_job(child["id"], state="cancelled", stage="cancelled")
    _cancelled(store, batch_id, checkpoint)


def cancel(service, store, batch_id):
    with service._job_lock:
        job = store.get_job(batch_id)
        if job["state"] not in ACTIVE:
            return {"job": snapshot(service, store, job)}
        checkpoint = service._decode_checkpoint(job)
        for key, phase in checkpoint["stages"].items():
            if phase["state"] == "queued":
                checkpoint["stages"][key] = {"state": "cancelled"}
        store.update_job(batch_id, stage="cancelling", checkpoint=checkpoint)
        thread = service._prepare_threads.get(batch_id)
        attached = thread is not None and thread.is_alive()
        if not attached:
            owner = shooter_jobs.try_owner_lock(store, "analysis-prepare")
            if owner is not None:
                with closing(owner):
                    _cancel_interrupted(service, store, batch_id, checkpoint)
        child_id = checkpoint["child_id"]
    if attached and child_id and store.get_job(child_id)["state"] in ACTIVE:
        service.cancel_job({"project_root": str(store.root), "job_id": child_id})
    return {"job": snapshot(service, store, store.get_job(batch_id))}


def resume(service, payload):
    store = service._require_store(payload)
    batch_id = payload.get("job_id")
    stage = payload.get("stage")
    with service._job_lock:
        service._require_idle_heavy_worker()
        job = store.get_job(batch_id)
        if not job or job["type"] != TYPE or job["stage"] == "cancelling":
            raise ProtocolError("JOB_NOT_FOUND", "没有可继续的分析准备")
        checkpoint = service._decode_checkpoint(job)
        if stage is None:
            if job["state"] not in ACTIVE:
                raise ProtocolError("INVALID_REQUEST", "分析准备已结束")
        elif (job["state"] != "failed" or stage not in checkpoint["stages"]
              or checkpoint["stages"][stage]["state"] != "failed"):
            raise ProtocolError("INVALID_REQUEST", "只能重试已失败的准备阶段")
        lease = heavy_worker_lease(preparing=True)
        owner = None
        try:
            owner = shooter_jobs.try_owner_lock(store, "analysis-prepare")
            if owner is None:
                raise ProtocolError("JOB_ALREADY_RUNNING", "分析准备正在运行")
            if stage is not None:
                checkpoint["stages"][stage] = {"state": "queued"}
                with store.connect() as db:
                    db.execute("BEGIN IMMEDIATE")
                    store.guard_preparation(db, prepare_id=batch_id)
                    store._guard_shooter_conflict(db, "shooter_grouping")
                    db.execute("""UPDATE jobs SET state='queued', stage=?, checkpoint_json=?,
                                  finished_at=NULL, error_code=NULL, error_message=NULL WHERE id=?""",
                               (stage, json.dumps(checkpoint), batch_id))
            launch(service, store, batch_id, lease, owner)
        except BaseException:
            if owner is not None:
                owner.close()
            lease.close()
            raise
        return {"job": snapshot(service, store, store.get_job(batch_id))}


def pause(service, payload):
    store = service._require_store(payload)
    with service._job_lock:
        job = store.get_job(payload.get("job_id"))
        if not job or job["type"] != TYPE or job["stage"] != "analysis":
            raise ProtocolError("INVALID_REQUEST", "当前分析准备无法暂停")
        job = store.update_job(job["id"], stage="pause_requested")
        return {"job": snapshot(service, store, job)}


def _launch_phase(service, store, batch, checkpoint, phase):
    batch_id = batch["id"]
    if phase == "analysis":
        child_payload = {
            **checkpoint["parameters"], "video_id": checkpoint["video_ids"][checkpoint["video_index"]],
            "project_root": str(store.root), "prepare_options": checkpoint["prepare_options"],
            "prepare_id": batch_id, "prepare_video_ids": checkpoint["video_ids"],
        }
        return service._launch_analysis(child_payload, prepare_id=batch_id)["job"]
    if phase == "shooter_grouping":
        owner = shooter_jobs.try_owner_lock(store)
        if owner is None:
            raise ProtocolError("JOB_ALREADY_RUNNING", "本项目正在识别投篮人")
        try:
            return shooter_jobs.start_owned(
                service,
                store,
                service._project_identity(store),
                owner,
                batch_id,
                scope=shooters.DEFAULT_SHOOTER_SCOPE,
            )["job"]
        except BaseException:
            owner.close()
            raise
    child = store.create_job(batch["project_id"], None, phase, prepare_id=batch_id)
    try:
        service._launch_project_worker(child["id"], _run_portrait, (service, store, child["id"]))
    except RuntimeError as exc:
        store.update_job(child["id"], state="failed", stage="failed", error_message=str(exc))
        raise
    return child


def run(service, store, batch_id, owner, lease):
    initial = True
    try:
        while True:
            with service._job_lock:
                batch = store.get_job(batch_id)
                checkpoint = service._decode_checkpoint(batch)
                child = _interrupted_child(service, store, checkpoint) if initial else (
                    store.get_job(checkpoint["child_id"]) if checkpoint["child_id"] else None)
                if batch["stage"] == "cancelling":
                    if child and child["state"] in ACTIVE:
                        store.update_job(child["id"], state="cancelled", stage="cancelled")
                    elif child and child["state"] == "completed" and child["type"] in STAGES:
                        checkpoint["stages"][child["type"]] = _record(child)
                    _cancelled(store, batch_id, checkpoint)
                    return
                if batch_id in service._prepare_stopping:
                    return
                if child:
                    phase = child["type"]
                    if initial and child["state"] in ACTIVE:
                        child = store.update_job(child["id"], state="cancelled", stage="interrupted")
                    checkpoint["child_id"] = None
                    if phase == "analysis":
                        if child["state"] == "completed":
                            checkpoint["video_index"] += 1
                        elif not initial:
                            record = _record(child)
                            if _missing_hoop(record):
                                checkpoint.setdefault("skipped", []).append({
                                    "video_id": checkpoint["video_ids"][checkpoint["video_index"]],
                                    "reason": "NO_HOOP",
                                    "message": NO_HOOP_SKIP_MESSAGE,
                                })
                                checkpoint["video_index"] += 1
                                store.update_job(batch_id, checkpoint=checkpoint)
                            else:
                                checkpoint["analysis_error"] = record
                                store.update_job(batch_id, stage="analysis_paused", checkpoint=checkpoint)
                                return
                    elif not initial or child["state"] == "completed":
                        checkpoint["stages"][phase] = _record(child)
                        if child["stage"] == "skipped":
                            checkpoint["stages"][phase]["state"] = "skipped"
                    else:
                        checkpoint["stages"][phase] = {"state": "queued"}
                elif initial:
                    for item in checkpoint["stages"].values():
                        if item["state"] == "running":
                            item["state"] = "queued"
                initial = False
                if (batch["stage"] == "pause_requested" and
                        checkpoint["video_index"] < len(checkpoint["video_ids"])):
                    store.update_job(batch_id, stage="analysis_paused", checkpoint=checkpoint)
                    return
                if checkpoint["video_index"] < len(checkpoint["video_ids"]):
                    phase = "analysis"
                else:
                    phase = next((key for key in STAGES
                                  if checkpoint["stages"].get(key, {}).get("state") == "queued"), None)
                    grouping = checkpoint["stages"].get("shooter_grouping")
                    if grouping and grouping["state"] == "queued" and phase == "portrait_follow":
                        grouping["total"] = sum(shooters.in_scope(candidate) for candidate in store.list_candidates())
                if phase is None:
                    failed = any(item["state"] == "failed" for item in checkpoint["stages"].values())
                    state = "failed" if failed else "completed"
                    store.update_job(batch_id, state=state, stage=state, checkpoint=checkpoint)
                    return
                checkpoint.pop("analysis_error", None)
                if phase != "analysis":
                    checkpoint["stages"][phase] = {"state": "running"}
                store.update_job(batch_id, state="running", stage=phase, checkpoint=checkpoint)
                try:
                    child = _launch_phase(service, store, batch, checkpoint, phase)
                except Exception as exc:
                    checkpoint = service._decode_checkpoint(store.get_job(batch_id))
                    checkpoint["child_id"] = None
                    code = getattr(exc, "code", "ANALYSIS_PREPARATION_FAILED")
                    if phase == "analysis":
                        checkpoint["analysis_error"] = {"error_code": code, "error_message": str(exc)}
                        store.update_job(batch_id, stage="analysis_paused", checkpoint=checkpoint)
                        return
                    checkpoint["stages"][phase] = {
                        "state": "skipped" if code == "NO_SHOOTER_CANDIDATES" else "failed",
                        "error_code": code, "error_message": str(exc),
                    }
                    store.update_job(batch_id, checkpoint=checkpoint)
                    continue
                thread = service._job_threads[child["id"]]
            while thread.is_alive():
                thread.join(0.25)
                if (store.get_job(batch_id) or {}).get("stage") == "cancelling":
                    service.cancel_job({"project_root": str(store.root), "job_id": child["id"]})
    except Exception as exc:
        log_diagnostic(f"analysis preparation interrupted batch={batch_id}: {exc}")
    finally:
        with service._job_lock:
            owner.close()
            lease.close()
            service._prepare_threads.pop(batch_id, None)
            service._prepare_stopping.discard(batch_id)


def _run_portrait(service, store, job_id):
    event = service._job_cancel_events[job_id]
    checkpoint = {"processed": 0, "total": 0}

    def progress(processed, total):
        checkpoint.update(processed=processed, total=total)
        store.update_job(job_id, state="running", stage="rendering", checkpoint=checkpoint,
                         progress=processed / max(total, 1))

    try:
        set_cancel_event(event)
        count = portrait_previews.prepare(service, store, job_id, progress, event.is_set)
        store.update_job(job_id, state="completed", stage="completed" if count else "skipped",
                         progress=1, checkpoint=checkpoint)
    except Exception as exc:
        cancelled = event.is_set() or isinstance(exc, PipelineCancelled)
        state = "cancelled" if cancelled else "failed"
        store.update_job(job_id, state=state, stage=state, checkpoint=checkpoint,
                         error_code="JOB_CANCELLED" if cancelled else getattr(exc, "code", "EXPORT_PREVIEW_FAILED"),
                         error_message=str(exc))
    finally:
        set_cancel_event(None)
        with service._job_lock:
            service._job_threads.pop(job_id, None)
            service._job_cancel_events.pop(job_id, None)
