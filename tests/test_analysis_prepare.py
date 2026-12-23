import threading
from pathlib import Path

import pytest

from engine.python.basketball_engine import shooter_jobs, shooters
from engine.python.basketball_engine.protocol import ProtocolError
from engine.python.basketball_engine.service import EngineService
from tests.test_export_by_player import tagged_project  # noqa: F401 - pytest fixture
from tests.test_export_job_validation import wait_job


@pytest.fixture
def scenario(tagged_project, monkeypatch):
    service, store, root, _, _ = tagged_project
    video = store.list_videos()[0]
    store.save_roi(video["id"], {"x1": 100, "x2": 180, "y1": 60, "y2": 170})
    store.review_candidate("c1000", "goal")
    store.review_candidate("c3000", "goal")
    store.review_candidate("c7000", "excluded")
    calls = []

    def analyze(payload, job_id):
        calls.append(("analysis", payload["video_id"]))
        try:
            store.update_job(job_id, state="completed", stage="persist_candidates")
        finally:
            with service._job_lock:
                service._job_cancel_events.pop(job_id)
                service._job_threads.pop(job_id)

    def render(store, identity, candidates, videos, mode, effect, candidate_id, output, cancel, **kwargs):
        assert mode == "merge" and effect == "none"
        candidate = next(clip for clip in candidates if clip["id"] == candidate_id)
        calls.append(("portrait", candidate_id))
        path = output / "preview.mp4"
        path.write_bytes(candidate_id.encode())
        return {"files": [path], "preview_start_ms": candidate["review_start_ms"],
                "preview_end_ms": candidate["review_end_ms"], "no_tracking": False}

    def group(**kwargs):
        items = kwargs["candidates"]
        calls.append(("grouping", {item["id"] for item in items}))
        assert len(service._job_threads) == 1
        kwargs["progress"](len(items), len(items))
        return []

    monkeypatch.setattr(service, "_run_analysis", analyze)
    monkeypatch.setattr(service, "_render_portrait_preview", render, raising=False)
    monkeypatch.setattr(service, "_validated_source", service._validated_original_source)
    monkeypatch.setattr(shooter_jobs, "run_adapter", group)

    def call(command, **payload):
        return service.handle(command, {"project_root": str(root), **payload})

    yield service, store, call, video, calls
    service.shutdown()


def _final(service, store, call, job_id):
    wait_job(store, job_id, timeout=10)
    worker = getattr(service, "_prepare_threads", {}).get(job_id)
    if worker:
        worker.join(5)
        assert not worker.is_alive()
    return call("get_job", job_id=job_id)["job"]


@pytest.mark.parametrize("portrait,group", [(False, False), (True, False), (False, True), (True, True)],
                         ids=["both-off", "portrait-only", "grouping-only", "both-on"])
def test_analysis_prepare_switches(scenario, tmp_path, portrait, group):
    service, store, call, video, calls = scenario
    options = {"portrait_follow": portrait, "shooter_grouping": group}
    job = call("start_analysis", video_id=video["id"], prepare_options=options)["job"]
    final = _final(service, store, call, job["id"])
    assert final["state"] == "completed"
    assert calls == [
        ("analysis", video["id"]),
        *([("portrait", "c1000"), ("portrait", "c3000")] if portrait else []),
        *([("grouping", {"c1000", "c3000", "c5000"})] if group else []),
    ]
    if not portrait and not group:
        assert final["type"] == "analysis"
        assert "analysis_prepare" not in call("open_project")
        return
    assert final["checkpoint"]["prepare_options"] == options
    assert all(item["state"] == "completed" for item in final["checkpoint"]["stages"].values())
    if portrait:
        directory = tmp_path / "foreground"
        directory.mkdir()
        payload = {"candidate_id": "c1000", "mode": "merge", "tiers": ["must"],
                   "preview_directory": str(directory)}
        cached = call("preview_export_clip", **payload)
        assert Path(cached["path"]).is_relative_to(store.root / "artifacts/portrait_previews")
        assert Path(cached["path"]).read_bytes() == b"c1000"
        assert cached["saved"] is True
        assert not list(directory.iterdir())
        store.update_clip_range("c1000", 400, 1600)
        changed = call("preview_export_clip", **payload)
        assert changed["saved"] is True
        assert Path(changed["path"]).is_relative_to(store.root / "artifacts/portrait_previews")
        assert changed["path"] != cached["path"]
        assert not list(directory.iterdir())
        untouched = call("preview_export_clip", **{**payload, "candidate_id": "c3000"})
        assert Path(untouched["path"]).is_relative_to(store.root / "artifacts/portrait_previews")


def test_preparation_cancelling_holds_export_until_worker_stops(scenario, monkeypatch, tmp_path):
    service, store, call, video, calls = scenario
    entered, allow_exit = threading.Event(), threading.Event()
    render = service._render_portrait_preview

    def block_second(*args, **kwargs):
        if args[6] == "c3000":
            entered.set()
            assert allow_exit.wait(6)
        return render(*args, **kwargs)

    monkeypatch.setattr(service, "_render_portrait_preview", block_second)
    job = call("start_analysis", video_id=video["id"],
               prepare_options={"portrait_follow": True, "shooter_grouping": True})["job"]
    try:
        assert entered.wait(6)
        cancel = call("cancel_job", job_id=job["id"])["job"]
        assert cancel["stage"] == "cancelling" and cancel["state"] == "running"
        other_engine = EngineService()
        for request in ("start_export", "preview_export_clip"):
            with pytest.raises(ProtocolError) as error:
                other_engine.handle(request, {"project_root": str(store.root), "output_dir": str(tmp_path)})
            assert error.value.code == "ANALYSIS_PREPARATION_PENDING"
        with pytest.raises(ProtocolError) as error:
            other_engine.handle("start_portrait", {"video_path": video["source_path"]})
        assert error.value.code == "JOB_ALREADY_RUNNING"
    finally:
        allow_exit.set()
    final = _final(service, store, call, job["id"])
    assert final["state"] == "cancelled"
    assert [phase for phase, _ in calls] == ["analysis", "portrait", "portrait"]
    assert final["checkpoint"]["stages"]["shooter_grouping"]["state"] == "cancelled"
    assert len(list((store.root / "artifacts/portrait_previews").glob("*/preview.mp4"))) == 1
    assert not list((store.root / "artifacts/portrait_previews").glob(".working-*"))
    with store.connect() as db:
        store.guard_preparation(db)


def test_batch_runs_after_last_success_and_retries_only_the_failed_stage(scenario, monkeypatch):
    service, store, call, first, calls = scenario
    path = Path(first["source_path"])
    second_path = path.with_name("second.mp4")
    second_path.write_bytes(path.read_bytes())
    second = store.link_video({**first, "id": None, "source_path": str(second_path),
                               "source_mtime_ns": second_path.stat().st_mtime_ns})
    store.save_roi(second["id"], {"x1": 100, "x2": 180, "y1": 60, "y2": 170})
    analyze = service._run_analysis
    render = service._render_portrait_preview
    failed_video, failed_preview = set(), set()

    def fail_analysis_once(payload, job_id):
        if payload["video_id"] != second["id"] or failed_video:
            return analyze(payload, job_id)
        failed_video.add(payload["video_id"])
        with service._job_lock:
            store.update_job(job_id, state="failed", stage="analysis", error_code="ANALYSIS_FAILED")
            service._job_cancel_events.pop(job_id)
            service._job_threads.pop(job_id)

    def fail_preview_once(*args, **kwargs):
        if args[6] == "c3000" and not failed_preview:
            failed_preview.add(args[6])
            raise OSError("render error")
        return render(*args, **kwargs)

    monkeypatch.setattr(service, "_run_analysis", fail_analysis_once)
    monkeypatch.setattr(service, "_render_portrait_preview", fail_preview_once)
    job = call("start_analysis", video_id=first["id"], prepare_video_ids=[first["id"], second["id"]],
               prepare_options={"portrait_follow": True, "shooter_grouping": True})["job"]
    wait_job(store, job["id"], "analysis_paused", timeout=8)
    thread = service._prepare_threads.get(job["id"])
    if thread:
        thread.join(5)
    reopened = EngineService().open_project({"project_root": str(store.root)})["analysis_prepare"]
    assert reopened["recoverable"] and reopened["checkpoint"]["video_index"] == 1
    assert calls == [("analysis", first["id"])]
    call("resume_analysis_prepare", job_id=job["id"])
    final = _final(service, store, call, job["id"])
    assert final["state"] == "failed"
    assert final["checkpoint"]["stages"]["portrait_follow"]["error_code"] == "EXPORT_PREVIEW_FAILED"
    assert final["checkpoint"]["stages"]["shooter_grouping"]["state"] == "completed"
    assert calls == [("analysis", first["id"]), ("analysis", second["id"]),
                     ("portrait", "c1000"), ("grouping", {"c1000", "c3000", "c5000"})]
    call("resume_analysis_prepare", job_id=job["id"], stage="portrait_follow")
    final = _final(service, store, call, job["id"])
    assert final["state"] == "completed"
    assert calls[-1] == ("portrait", "c3000") and len(calls) == 5


def test_missing_hoop_video_is_skipped_and_batch_continues(scenario, monkeypatch):
    service, store, call, first, calls = scenario
    path = Path(first["source_path"])
    second_path = path.with_name("second.mp4")
    second_path.write_bytes(path.read_bytes())
    second = store.link_video({**first, "id": None, "source_path": str(second_path),
                               "source_mtime_ns": second_path.stat().st_mtime_ns})
    store.save_roi(second["id"], {"x1": 100, "x2": 180, "y1": 60, "y2": 170})
    analyze = service._run_analysis

    def fail_no_hoop(payload, job_id):
        if payload["video_id"] != second["id"]:
            return analyze(payload, job_id)
        calls.append(("analysis", payload["video_id"]))
        with service._job_lock:
            store.update_job(
                job_id, state="failed", stage="analysis", error_code="ANALYSIS_FAILED",
                error_message="generate_candidates.py 执行失败: ValueError: "
                              "No hoop detections found; check the ROI or provide a manual rim calibration.",
            )
            service._job_cancel_events.pop(job_id)
            service._job_threads.pop(job_id)

    monkeypatch.setattr(service, "_run_analysis", fail_no_hoop)
    job = call("start_analysis", video_id=first["id"], prepare_video_ids=[first["id"], second["id"]],
               prepare_options={"portrait_follow": True, "shooter_grouping": False})["job"]
    final = _final(service, store, call, job["id"])
    assert final["state"] == "completed", final
    prepared = EngineService().open_project({"project_root": str(store.root)})["analysis_prepare"]
    checkpoint = prepared["checkpoint"]
    assert checkpoint["video_index"] == 2
    assert [item["video_id"] for item in checkpoint["skipped"]] == [second["id"]]
    assert checkpoint["skipped"][0]["reason"] == "NO_HOOP"
    assert [entry for entry in calls if entry[0] == "analysis"] == [
        ("analysis", first["id"]), ("analysis", second["id"])]


def test_prepared_previews_back_the_default_picker_with_owned_clips(scenario, monkeypatch, tmp_path):
    """P2-2/P2-3: the default export request must hit the prepared files.

    The export page starts with merge / no effect / must tier / no per-shooter
    scope. A project that already has shooter assignments must still prepare
    every must-tier interval (owned or not) under exactly those settings.
    """
    service, store, call, video, calls = scenario
    # Only one of the two must-tier clips is assigned to a shooter.
    with shooters.session(store) as db:
        db.execute("INSERT INTO shooter_identities VALUES ('p1','张三',0)")
        db.execute("INSERT INTO shooter_manual VALUES (?,?,0)", ("c1000", "p1"))
    renders = []
    render = service._render_portrait_preview

    def record(*args, **kwargs):
        renders.append(args[6])
        return render(*args, **kwargs)

    monkeypatch.setattr(service, "_render_portrait_preview", record)
    job = call("start_analysis", video_id=video["id"],
               prepare_options={"portrait_follow": True, "shooter_grouping": True})["job"]
    _final(service, store, call, job["id"])
    # Unowned c3000 is prepared too; suspect c5000 is outside the default tier.
    assert sorted(renders) == ["c1000", "c3000"]
    directory = tmp_path / "foreground"
    directory.mkdir()
    default = {"mode": "merge", "effect": "none", "tiers": ["must"],
               "preview_directory": str(directory)}
    owned = call("preview_export_clip", **{**default, "candidate_id": "c1000"})
    assert Path(owned["path"]).is_relative_to(store.root / "artifacts/portrait_previews")
    assert Path(owned["path"]).read_bytes() == b"c1000"
    assert not list(directory.iterdir())
    unowned = call("preview_export_clip", **{**default, "candidate_id": "c3000"})
    assert Path(unowned["path"]).is_relative_to(store.root / "artifacts/portrait_previews")
    assert Path(unowned["path"]).read_bytes() == b"c3000"
    # Turning on the per-shooter scope selects the same members for 张三, and the
    # group is not part of the content key, so the prepared file is reused.
    grouped = call("preview_export_clip", **{**default, "candidate_id": "c1000",
                                             "mode": "merge_by_player",
                                             "player_scope": "shooter"})
    assert Path(grouped["path"]).is_relative_to(store.root / "artifacts/portrait_previews")
    assert grouped["group_names"] == ["张三"]
    # A suspect clip is outside the default tier, renders on demand, and persists for reuse.
    suspect = call("preview_export_clip", **{**default, "candidate_id": "c5000",
                                             "tiers": ["must", "suspect"]})
    assert "c5000" in renders
    assert suspect["saved"] is True
    assert Path(suspect["path"]).is_relative_to(store.root / "artifacts/portrait_previews")
    assert Path(suspect["path"]).read_bytes() == b"c5000"


def test_preview_status_reopens_merged_units_without_rendering(scenario, monkeypatch, tmp_path):
    service, store, call, video, calls = scenario
    store.update_clip_range("c1000", 0, 3000)
    store.update_clip_range("c3000", 2000, 4000)
    job = call("start_analysis", video_id=video["id"], prepare_options={"portrait_follow": True})["job"]
    assert _final(service, store, call, job["id"])["state"] == "completed"
    assert [kind for kind, _ in calls] == ["analysis", "portrait"]
    reopened = EngineService()
    reopened.open_project({"project_root": str(store.root)})
    monkeypatch.setattr(reopened, "_render_portrait_preview", lambda *a: pytest.fail("status rendered"))

    def status(**options):
        return reopened.handle("portrait_preview_status", {
            "project_root": str(store.root), "mode": "merge", "effect": "none",
            "tiers": ["must"], **options,
        })["clips"]

    try:
        ready = status()
        assert set(ready) == {"c1000", "c3000"}
        assert ready["c1000"]["path"] == ready["c3000"]["path"]
        assert ready["c1000"]["content_key"] == ready["c3000"]["content_key"]
        subset = status(exclude_candidate_ids=["c3000"])
        assert "path" not in subset["c1000"]
        assert subset["c3000"] == ready["c3000"]
        assert all("path" not in item for item in status(effect="replay").values())
        assert all("path" not in item for item in status(mode="merge_by_player").values())
        assert "path" not in status(tiers=["must", "suspect"])["c5000"]
        store.update_clip_range("c3000", 2300, 4000)
        assert all("path" not in item for item in status().values())
        store.update_clip_range("c3000", 2000, 4000)
        saved = Path(ready["c1000"]["path"])
        assert status() == ready
        directory = tmp_path / "retry"
        directory.mkdir()
        retry = call("preview_export_clip", candidate_id="c1000", tiers=["must"],
                     preview_directory=str(directory), skip_saved=True)
        assert Path(retry["path"]) == directory / "preview.mp4"
        assert status() == ready
        saved.rename(tmp_path / "missing.mp4")
        assert all("path" not in item for item in status().values())
        saved.touch()
        assert all("path" not in item for item in status().values())
    finally:
        reopened.shutdown()


def test_manual_preview_persists_across_reopen_and_respects_range_and_effect(scenario, monkeypatch, tmp_path):
    from engine.python.basketball_engine import portrait_previews
    from engine.python.basketball_engine.storage import ProjectStore

    service, store, call, _, _ = scenario
    renders = []

    def render_any(store_arg, identity, candidates, videos, mode, effect, candidate_id, output, cancel, **kwargs):
        candidate = next(clip for clip in candidates if clip["id"] == candidate_id)
        renders.append((candidate_id, mode, effect, candidate["review_start_ms"], candidate["review_end_ms"]))
        path = output / "preview.mp4"
        path.write_bytes(f"{candidate_id}:{mode}:{effect}:{candidate['review_start_ms']}".encode())
        return {
            "files": [path],
            "preview_start_ms": candidate["review_start_ms"],
            "preview_end_ms": candidate["review_end_ms"],
            "no_tracking": False,
        }

    monkeypatch.setattr(service, "_render_portrait_preview", render_any)
    directory = tmp_path / "manual"
    directory.mkdir()
    base = {"candidate_id": "c1000", "mode": "merge", "effect": "none", "tiers": ["must"],
            "preview_directory": str(directory)}
    first = call("preview_export_clip", **base)
    saved_path = Path(first["path"])
    assert first["saved"] is True
    assert saved_path.is_relative_to(store.root / portrait_previews.DIRECTORY)
    assert saved_path.is_file() and saved_path.read_bytes().startswith(b"c1000:merge:none:")
    assert not list(directory.iterdir())
    with store.connect() as db:
        rows = db.execute("SELECT content_key, path, start_ms, end_ms, no_tracking FROM portrait_previews").fetchall()
    assert len(rows) == 1
    assert rows[0]["path"] == saved_path.relative_to(store.root).as_posix()

    # Fresh EngineService + ProjectStore simulates leaving export page or restarting app.
    reopened = EngineService()
    reopened.open_project({"project_root": str(store.root)})
    monkeypatch.setattr(reopened, "_validated_source", reopened._validated_original_source)
    monkeypatch.setattr(reopened, "_render_portrait_preview", lambda *a, **kw: pytest.fail("should not re-render"))
    try:
        fresh_store = ProjectStore(store.root)
        assert portrait_previews.has_entries(fresh_store)
        status = reopened.handle("portrait_preview_status", {
            "project_root": str(store.root), "mode": "merge", "effect": "none", "tiers": ["must"],
        })["clips"]
        assert status["c1000"]["path"] == str(saved_path)
        assert "path" not in status["c3000"]

        # Switching effect changes content_key and does not mis-hit the none-effect preview.
        replay_status = reopened.handle("portrait_preview_status", {
            "project_root": str(store.root), "mode": "merge", "effect": "replay", "tiers": ["must"],
        })["clips"]
        assert "path" not in replay_status["c1000"]
        assert replay_status["c1000"]["content_key"] != status["c1000"]["content_key"]

        # Editing trim range changes content_key and does not mis-hit the stale preview.
        fresh_store.update_clip_range("c1000", 450, 1650)
        edited_status = reopened.handle("portrait_preview_status", {
            "project_root": str(store.root), "mode": "merge", "effect": "none", "tiers": ["must"],
        })["clips"]
        assert "path" not in edited_status["c1000"]
        assert edited_status["c1000"]["content_key"] != status["c1000"]["content_key"]
    finally:
        reopened.shutdown()

    # Rendering with effect=replay also persists under its own distinct key.
    replay = call("preview_export_clip", **{**base, "effect": "replay"})
    assert replay["saved"] is True
    assert Path(replay["path"]).is_relative_to(store.root / portrait_previews.DIRECTORY)
    assert replay["path"] != first["path"]
    assert len(renders) == 2

    # cleanup_artifacts clears both persisted files and SQLite rows.
    call("cleanup_artifacts")
    assert not list((store.root / portrait_previews.DIRECTORY).glob("*/preview.mp4"))
    assert not portrait_previews.has_entries(store)


def test_manual_preview_cancel_and_readonly_fallback(scenario, monkeypatch, tmp_path):
    from engine.python.basketball_engine import portrait_previews
    from engine.python.basketball_engine.request_control import set_cancel_event

    service, store, call, _, _ = scenario
    directory = tmp_path / "cancel_fallback"
    directory.mkdir()
    payload = {"candidate_id": "c1000", "mode": "merge", "effect": "none", "tiers": ["must"],
               "preview_directory": str(directory)}

    # Cancellation during render leaves no partial file and no portrait_previews row.
    cancel_event = threading.Event()

    def render_then_cancel(store_arg, identity, candidates, videos, mode, effect, candidate_id, output, cancel, **kwargs):
        path = output / "preview.mp4"
        path.write_bytes(b"partial")
        cancel_event.set()
        return {"files": [path], "preview_start_ms": 500, "preview_end_ms": 1500, "no_tracking": False}

    monkeypatch.setattr(service, "_render_portrait_preview", render_then_cancel)
    set_cancel_event(cancel_event)
    try:
        with pytest.raises(ProtocolError) as err:
            call("preview_export_clip", **payload)
        assert err.value.code == "REQUEST_CANCELLED"
    finally:
        set_cancel_event(None)
    assert not list((store.root / portrait_previews.DIRECTORY).glob("*/preview.mp4"))
    assert not list((store.root / portrait_previews.DIRECTORY).glob("*/*.tmp"))
    assert not portrait_previews.has_entries(store)

    # Read-only / IO persistence failure gracefully falls back to temp preview_directory with saved=False.
    def render_ok(store_arg, identity, candidates, videos, mode, effect, candidate_id, output, cancel, **kwargs):
        path = output / "preview.mp4"
        path.write_bytes(b"fallback-bytes")
        return {"files": [path], "preview_start_ms": 500, "preview_end_ms": 1500, "no_tracking": False}

    monkeypatch.setattr(service, "_render_portrait_preview", render_ok)
    monkeypatch.setattr(
        portrait_previews,
        "save_rendered_preview",
        lambda *a, **kw: (_ for _ in ()).throw(PermissionError("read-only project")),
    )
    fallback = call("preview_export_clip", **payload)
    assert fallback["saved"] is False
    assert Path(fallback["path"]) == directory / "preview.mp4"
    assert Path(fallback["path"]).read_bytes() == b"fallback-bytes"
    assert not portrait_previews.has_entries(store)
