import multiprocessing
import os
from pathlib import Path
import subprocess
import threading
import time

import pytest

from engine.python.basketball_engine import service as module
from engine.python.basketball_engine.adapters import export as adapter
from engine.python.basketball_engine.adapters.analysis import PipelineCancelled
from engine.python.basketball_engine.adapters.export import clip_file_name
from engine.python.basketball_engine.protocol import ProtocolError
from engine.python.basketball_engine.service import EngineService
from engine.python.basketball_engine.storage import ProjectStore
from tests.test_export_job_validation import setup_export


def wait_job(store, job_id, *, timeout=4):
    until = time.monotonic() + timeout
    while time.monotonic() < until:
        job = store.get_job(job_id)
        if job["state"] in {"completed", "failed", "cancelled"}:
            return job
        time.sleep(.01)
    raise AssertionError(store.get_job(job_id))


def two_clips(service, store, payload):
    video_id = payload["video_id"]
    first = store.list_candidates(video_id)[0]
    store.replace_candidates(video_id, [first, {
        **first, "id": "c2", "event_time_ms": 1500,
        "review_start_ms": 1000, "review_end_ms": 2000,
    }])
    return {**payload, "mode": "separate", "output_path": None, "resumable": True}


def child_crash(payload, crash_point):
    original = ProjectStore.save_export_checkpoint

    def checkpoint(store, job_id, snapshot, values=None, **kwargs):
        state = kwargs.get("state")
        outputs = snapshot["recovery"]["outputs"]
        delivered = values is not None
        if (crash_point == "first_before_checkpoint" and delivered and len(outputs) == 1
                or crash_point == "second_before_checkpoint" and delivered and len(outputs) == 2):
            os._exit(73)
        if crash_point == "terminal_after_checkpoint" and state == "completed":
            # Simulate the legacy ledger shape with all files and no terminal state.
            original(store, job_id, snapshot, values)
            os._exit(73)
        return original(store, job_id, snapshot, values, **kwargs)

    ProjectStore.save_export_checkpoint = checkpoint
    service = EngineService()
    service.handle("start_export", payload)
    threading.Event().wait(30)
    os._exit(74)


def real_export_project(tmp_path, frame_size=64):
    service, store, source, payload = setup_export(tmp_path)
    # Link a real movie so a child uses the production encoder and publication.
    movie = source.with_name("real.mp4")
    generated = subprocess.run([
        "ffmpeg", "-v", "error", "-f", "lavfi", "-i", f"color=blue:s={frame_size}x{frame_size}:r=20",
        "-t", "2", "-c:v", "mpeg4", str(movie),
    ], check=True)
    stat = movie.stat()
    video = store.link_video({
        "source_path": str(movie), "source_size_bytes": stat.st_size, "source_mtime_ns": stat.st_mtime_ns,
        "duration_ms": 2000, "width": frame_size, "height": frame_size, "fps": 20, "video_codec": "mpeg4",
    })
    original = store.list_candidates(payload["video_id"])[0]
    store.replace_candidates(video["id"], [{**original, "id": "c-real", "video_id": video["id"]}])
    payload = two_clips(service, store, {**payload, "video_id": video["id"]})
    assert generated.returncode == 0
    return service, store, payload


@pytest.mark.parametrize("crash_point", ["first_before_checkpoint", "second_before_checkpoint", "terminal_after_checkpoint"])
def test_restart_uses_delivered_files_and_unblocks(crash_point, tmp_path):
    service, store, payload = real_export_project(tmp_path)
    child = multiprocessing.get_context("spawn").Process(target=child_crash, args=(payload, crash_point))
    child.start()
    child.join(34)
    assert child.exitcode == 73, child.exitcode
    print(f"{crash_point}: child={child.exitcode}")
    initial_disk = {file.name: file.read_bytes() for file in Path(payload["output_dir"]).glob("*.mp4")}
    assert len(initial_disk) == (1 if crash_point == "first_before_checkpoint" else 2)
    recovering = EngineService()
    try:
        [active] = store.list_jobs(project_id=store.project()["id"], job_type="export")
        history, = recovering.list_exports(payload)["exports"]
        assert history["id"] == active["id"]
        assert len(history["metadata"]["files"]) == len(initial_disk)
        jobs = recovering.get_active_jobs({**payload, "job_type": "export"})["jobs"]
        if len(initial_disk) == 1:
            assert jobs[0]["recoverable"]
            store.replace_candidates(payload["video_id"], [])
            assert recovering.resume_export({**payload, "job_id": active["id"], "revision": 0})["job"]["id"] == active["id"]
            assert wait_job(store, active["id"], timeout=30)["state"] == "completed"
        else:
            assert jobs == []
            assert store.get_job(active["id"])["state"] == "completed"
        final, = store.list_exports(store.project()["id"])
        final_disk = {file.name: file.read_bytes() for file in Path(payload["output_dir"]).glob("*.mp4")}
        assert len(final_disk) == 2
        assert all(final_disk[name] == data for name, data in initial_disk.items())
        assert {Path(file).name for file in final["metadata"]["files"]} == set(final_disk)
        if crash_point == "terminal_after_checkpoint":
            next_job = recovering.start_export({**payload, "output_dir": str(tmp_path / "next")})["job"]
            assert wait_job(store, next_job["id"], timeout=30)["state"] == "completed"
    finally:
        recovering.shutdown()


@pytest.mark.parametrize("action", ["cancel", "resume"])
def test_broken_destination_is_isolated_to_one_export(tmp_path, monkeypatch, action):
    service, store, payload = real_export_project(tmp_path, frame_size=128)
    healthy = {**payload, "output_dir": str(tmp_path / "healthy")}
    first_job = service.start_export(healthy)["job"]["id"]
    assert wait_job(store, first_job, timeout=30)["state"] == "completed"
    service.shutdown()
    child = multiprocessing.get_context("spawn").Process(
        target=child_crash, args=(payload, "first_before_checkpoint"),
    )
    child.start()
    child.join(34)
    assert child.exitcode == 73
    destination = Path(payload["output_dir"])
    moved = destination.rename(tmp_path / "moved")
    published, = moved.glob("*.mp4")
    original = published.read_bytes()
    destination.write_text("directory replaced with a file", encoding="utf-8")
    analysis = {**payload, "mode": "fast"}
    store.save_roi(payload["video_id"], {"x1": 8, "y1": 8, "x2": 112, "y2": 112})
    reopened = EngineService()
    try:
        [historic] = reopened.list_exports(payload)["exports"]
        assert historic["id"] == first_job
        [job] = reopened.get_active_jobs({**payload, "job_type": "export"})["jobs"]
        assert job["recoverable"]
        for call, request in [(reopened.start_export, healthy), (reopened.start_analysis, analysis)]:
            with pytest.raises(ProtocolError) as error:
                call(request)
            assert error.value.code == "JOB_RECOVERY_REQUIRED"

        recovery = {**payload, "job_id": job["id"], "revision": 0}
        if action == "resume":
            destination.unlink()
            moved.rename(destination)
            assert reopened.resume_export(recovery)["job"]["id"] == job["id"]
            assert wait_job(store, job["id"], timeout=30)["state"] == "completed"
            assert (destination / published.name).read_bytes() == original
            reopened.shutdown()
        else:
            assert reopened.cancel_job(recovery)["job"]["state"] == "cancelled"
            assert published.read_bytes() == original

        next_job = reopened.start_export(healthy)["job"]["id"]
        assert wait_job(store, next_job, timeout=30)["state"] == "completed"
        reopened.shutdown()
        # Exercise admission and durable job creation without launching the detector.
        monkeypatch.setattr(reopened, "_run_analysis", lambda _, job_id:
                            store.update_job(job_id, state="completed"))
        analysis_job = reopened.start_analysis(analysis)["job"]["id"]
        assert wait_job(store, analysis_job, timeout=30)["state"] == "completed"
    finally:
        reopened.shutdown()


def test_cancel_reply_does_not_revive_terminal_job(tmp_path, monkeypatch):
    service, store, _, payload = setup_export(tmp_path)
    payload = two_clips(service, store, payload)
    monkeypatch.setattr(service, "inspect_video", lambda _: {})
    encoding, stop, finished = threading.Event(), threading.Event(), threading.Event()
    process = object()

    def encode(candidates, directory, mode, output_path, **kwargs):
        candidate = candidates[0]
        if candidate["id"] == "c2":
            kwargs["process_callback"](process)
            encoding.set()
            assert stop.wait(5) and kwargs["cancel_check"]()
            kwargs["process_callback"](None)
            raise PipelineCancelled("JOB_CANCELLED")
        path = directory / clip_file_name(kwargs["clip_number"], candidate)
        directory.mkdir(parents=True, exist_ok=True)
        path.write_bytes(b"delivered")
        return {"files": [str(path)], "clip_files": [str(path)], "duration_ms": 1000,
                "processing_ms": 1, "merged_overlap_count": 0}

    def terminate(value):
        assert value is process
        stop.set()
        assert finished.wait(5)

    original = service._run_export

    def run(payload, job_id):
        try:
            original(payload, job_id)
        finally:
            finished.set()

    monkeypatch.setattr(service, "_run_export", run)
    monkeypatch.setattr(module, "export_goal_clips", encode)
    monkeypatch.setattr(module, "terminate_process", terminate)
    job_id = service.start_export(payload)["job"]["id"]
    assert encoding.wait(5)
    reply = service.cancel_job({**payload, "job_id": job_id})["job"]
    saved, = store.list_exports(store.project()["id"])
    assert len(saved["metadata"]["files"]) == 1
    print(f"cancel reply={reply['state']}/{reply['stage']} worker_done={finished.is_set()}")
    assert reply["state"] == "cancelled"


@pytest.mark.parametrize("mode,resumable", [
    ("separate", True), ("merge_by_player", True),
    ("separate", False), ("merge_by_player", False), ("merge", False),
])
def test_shared_destination_does_not_overwrite_other_project(tmp_path, monkeypatch, mode, resumable):
    output_dir = tmp_path / "shared"
    projects = []
    for color in ("blue", "red"):
        service = EngineService()
        root = tmp_path / color
        source = tmp_path / f"{color}.mp4"
        subprocess.run([
            "ffmpeg", "-v", "error", "-f", "lavfi", "-i", f"color={color}:s=64x64:r=20",
            "-t", "1", "-c:v", "mpeg4", str(source),
        ], check=True)
        service.create_project({"root_path": str(root), "name": color})
        store = ProjectStore(root)
        stat = source.stat()
        video = store.link_video({
            "source_path": str(source), "source_size_bytes": stat.st_size,
            "source_mtime_ns": stat.st_mtime_ns, "duration_ms": 1000,
            "width": 64, "height": 64, "fps": 20, "video_codec": "mpeg4",
        })
        store.replace_candidates(video["id"], [{
            "id": "goal", "video_id": video["id"], "event_time_ms": 500,
            "default_start_ms": 0, "default_end_ms": 1000, "review_start_ms": 0,
            "review_end_ms": 1000, "detector_version": "test", "score": .8,
            "confidence": "review", "evidence_json": "{}",
        }])
        player = store.create_player("Alice")["id"]
        store.set_candidate_player("goal", player)
        projects.append((service, store, {
            "project_root": str(root), "video_id": video["id"], "mode": mode,
            "output_dir": str(output_dir), "resumable": resumable,
        }))

    first_ready, release_first = threading.Event(), threading.Event()
    replace = Path.replace

    def interleave(self, target):
        if (Path(target).parent == output_dir and not Path(target).name.startswith(".")
                and (mode != "merge" or Path(target).name == "highlights.mp4") and not first_ready.is_set()):
            first_ready.set()
            assert release_first.wait(20)
        return replace(self, target)

    if hasattr(adapter, "rename_without_overwrite"):
        rename = adapter.rename_without_overwrite

        def interleave_publish(source, target):
            if (target.parent == output_dir and
                    (mode != "merge" or target.name == "highlights.mp4") and not first_ready.is_set()):
                first_ready.set()
                assert release_first.wait(20)
            return rename(source, target)

        monkeypatch.setattr(adapter, "rename_without_overwrite", interleave_publish)
    else:
        monkeypatch.setattr(Path, "replace", interleave)
    one, one_store, one_payload = projects[0]
    two, two_store, two_payload = projects[1]
    try:
        first = one.start_export(one_payload)["job"]["id"]
        assert first_ready.wait(20)
        second = two.start_export(two_payload)["job"]["id"]
        assert wait_job(two_store, second, timeout=18)["state"] == "completed"
        two_history, = two_store.list_exports(two_store.project()["id"])
        other = Path(two_history["output_path"])
        other_delivered = other.read_bytes()
        release_first.set()
        assert wait_job(one_store, first, timeout=18)["state"] == "completed"
        one_history = one_store.list_exports(one_store.project()["id"])
        preserved = other.read_bytes() == other_delivered
        print(f"{mode}: first={len(one_history)} second={other.name} red_bytes_preserved={preserved}")
        assert preserved
        assert Path(one_history[0]["output_path"]) != other
    finally:
        release_first.set()
        one.shutdown()
        two.shutdown()


def test_pending_history_is_still_offered_after_five_new_exports(tmp_path, monkeypatch):
    service, store, _, payload = setup_export(tmp_path)
    payload = two_clips(service, store, payload)
    monkeypatch.setattr(service, "inspect_video", lambda _: {})

    def encode(candidates, directory, mode, output_path, **kwargs):
        candidate = candidates[0]
        if candidate["id"] == "c2":
            raise OSError("disk full")
        target = directory / clip_file_name(kwargs["clip_number"], candidate)
        directory.mkdir(parents=True, exist_ok=True)
        target.write_bytes(b"delivered")
        return {"files": [str(target)], "clip_files": [str(target)], "duration_ms": 1000,
                "processing_ms": 1, "merged_overlap_count": 0}

    monkeypatch.setattr(module, "export_goal_clips", encode)
    try:
        partial = service.start_export(payload)["job"]["id"]
        assert wait_job(store, partial)["state"] == "failed"
        first = store.list_candidates(payload["video_id"])[0]
        store.replace_candidates(payload["video_id"], [first])
        for index in range(5):
            done = service.start_export({**payload, "output_dir": str(tmp_path / f"new{index}")})["job"]["id"]
            assert wait_job(store, done)["state"] == "completed"
        all_history = store.list_exports(store.project()["id"], limit=6)
        page_history = service.list_exports({**payload, "limit": 5, "include_pending": True})["exports"]
        assert all_history[-1]["id"] == partial and all_history[-1]["metadata"]["remaining"] == 1
        print(f"pending_id={partial} page_contains_pending={any(item['id'] == partial for item in page_history)}")
        assert any(item["id"] == partial for item in page_history)
    finally:
        service.shutdown()
