import json
import os
import subprocess
import sys
import time
import threading
from pathlib import Path

import pytest
import refine_dynamic_candidates

from engine.python.basketball_engine.service import (
    ANALYSIS_ALGORITHM_VERSION,
    EngineService,
)
from engine.python.basketball_engine.storage import ProjectStore
from engine.python.basketball_engine.protocol import ProtocolError, parse_request


@pytest.mark.parametrize("x", [0.0, 0.9])
@pytest.mark.parametrize("coarse_crossing", [False, True])
def test_short_rim_track_with_observed_rebound_or_side_exit_stays_excluded(
    tmp_path, x, coarse_crossing
):
    from engine.python.basketball_engine.adapters import analysis as adapter
    from basketball_highlight.rim_check import assess_rim_crossing
    from tests.test_rim_check import RIM, ball

    frames = [[ball(x, y)] for y in [-0.05, 0.2, 0.5, 0.85, 1.1, 0.7, 0.3, 0.7, 1.2]]
    raw = assess_rim_crossing(frames, RIM)
    assert raw["rebound"] is True and raw["entry"] is False
    assert raw["track_points"] == 9 and raw["track_span"] == 1.25
    matches = [{"time": 10.0, "coarse_crossing": coarse_crossing, "score": 0.9, "confidence": "high"}]
    adapter.apply_rim_checks(matches, [{"time": 10.0, "rim": RIM}], {"results": [{"frames": frames}]})
    service, store, video, model = _analysis_fixture(tmp_path)
    store.replace_candidates(video["id"], [])
    row = adapter.candidate_to_row(
        matches[0], video["id"], store.active_roi(video["id"])["id"], 20000, 3, 1, "probe"
    )
    store.replace_candidates(video["id"], [row])
    persisted = store.list_candidates(video["id"])[0]
    assert persisted["review_status"] == "excluded"
    assert persisted["selection_status"] == "excluded"
    assert persisted["tier"] == "excluded"
    assert persisted["tier_reason"] == "seen_miss"  # Observed rebound survives without a refined source.
    assert matches[0]["rim_check"]["reason"] == ("exit_off_center" if x else "rebound")


def test_inspect_video_rejects_non_object_ffprobe_output(tmp_path: Path, monkeypatch):
    source = tmp_path / "invalid-metadata.mp4"
    source.write_bytes(b"video")
    monkeypatch.setattr(
        "engine.python.basketball_engine.service.subprocess.run",
        lambda *args, **kwargs: type("Completed", (), {"stdout": "[]"})(),
    )

    with pytest.raises(ProtocolError) as error:
        EngineService().inspect_video({"video_path": str(source)})

    assert error.value.code == "VIDEO_OPEN_FAILED"


def test_inspect_video_rejects_invalid_ffprobe_duration(tmp_path: Path, monkeypatch):
    source = tmp_path / "invalid-duration.mp4"
    source.write_bytes(b"video")
    monkeypatch.setattr(
        "engine.python.basketball_engine.service.subprocess.run",
        lambda *args, **kwargs: type(
            "Completed", (), {
                "stdout": json.dumps({
                    "format": {"duration": "not-a-number"},
                    "streams": [{"codec_type": "video", "width": 960, "height": 720}],
                }),
            },
        )(),
    )

    with pytest.raises(ProtocolError) as error:
        EngineService().inspect_video({"video_path": str(source)})

    assert error.value.code == "VIDEO_OPEN_FAILED"


def test_inspect_video_uses_runtime_ffprobe_and_surfaces_stderr(tmp_path: Path, monkeypatch, capsys):
    source = tmp_path / "broken.mp4"
    source.write_bytes(b"video")
    ffprobe = tmp_path / "runtime" / "bin" / "ffprobe"
    ffprobe.parent.mkdir(parents=True)
    ffprobe.write_bytes(b"binary")
    ffprobe.chmod(0o755)
    calls = []

    def fake_run(command, **_kwargs):
        calls.append(command)
        raise subprocess.CalledProcessError(
            8,
            command,
            stderr="Unrecognized option 'show_entries'.",
        )

    monkeypatch.setattr(
        "engine.python.basketball_engine.service.resolve_media_tool",
        lambda name: str(ffprobe) if name == "ffprobe" else name,
    )
    monkeypatch.setattr(
        "engine.python.basketball_engine.service.subprocess.run",
        fake_run,
    )

    with pytest.raises(ProtocolError) as error:
        EngineService().inspect_video({"video_path": str(source)})

    assert calls[0][0] == str(ffprobe)
    assert error.value.code == "VIDEO_OPEN_FAILED"
    assert "无法读取这个视频" in error.value.message
    captured = capsys.readouterr().err
    assert "exit=8" in captured
    assert "Unrecognized option" in captured


def test_create_project_and_statistics(tmp_path: Path):
    service = EngineService()
    result = service.handle("create_project", {"name": "测试项目", "root_path": str(tmp_path / "project")})
    assert result["project"]["name"] == "测试项目"

    stats = service.handle("get_statistics", {"project_root": str(tmp_path / "project")})
    assert stats["statistics"]["candidate_count"] == 0
    assert stats["statistics"]["goal_count"] == 0


def test_analysis_range_is_persisted_and_invalidates_candidates(tmp_path: Path):
    store = ProjectStore(tmp_path / "project")
    store.initialize()
    store.create_project("project-1", "范围测试")
    video = store.link_video({
        "id": "video-1",
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 60_000,
        "width": 1280,
        "height": 720,
    })
    store.replace_candidates(video["id"], [{
        "id": "candidate-1", "video_id": video["id"], "event_time_ms": 10_000,
        "default_start_ms": 4_000, "default_end_ms": 13_000,
        "review_start_ms": 4_000, "review_end_ms": 13_000,
        "detector_version": "test", "evidence_json": "{}",
    }])
    updated = store.set_analysis_range(video["id"], 5_000, 50_000)
    assert updated["analysis_start_ms"] == 5_000
    assert updated["analysis_end_ms"] == 50_000
    assert len(store.list_candidates(video["id"])) == 1


def test_update_clip_ranges_preserves_manual_ranges_unless_overwritten(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "批量时长", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
    })
    store.replace_candidates(video["id"], [
        {"id": "auto", "video_id": video["id"], "event_time_ms": 10_000,
         "default_start_ms": 4_000, "default_end_ms": 13_000,
         "review_start_ms": 4_000, "review_end_ms": 13_000,
         "detector_version": "test", "evidence_json": "{}"},
        {"id": "manual", "video_id": video["id"], "event_time_ms": 10_000,
         "default_start_ms": 4_000, "default_end_ms": 13_000,
         "review_start_ms": 8_000, "review_end_ms": 12_000,
         "detector_version": "test", "evidence_json": "{}"},
    ])
    payload = {"project_root": str(project_root), "candidate_ids": ["auto", "manual"],
               "before_ms": 6_000, "after_ms": 3_000}
    result = service.handle("update_clip_ranges", payload)
    assert result == {"updated": 1, "skipped_manual": 1, "skipped_invalid": 0, "total": 2}
    rows = {row["id"]: row for row in store.list_candidates(video["id"])}
    assert (rows["auto"]["review_start_ms"], rows["auto"]["review_end_ms"]) == (4_000, 13_000)
    assert (rows["manual"]["review_start_ms"], rows["manual"]["review_end_ms"]) == (8_000, 12_000)
    result = service.handle("update_clip_ranges", {**payload, "overwrite_manual": True})
    assert result == {"updated": 2, "skipped_manual": 0, "skipped_invalid": 0, "total": 2}
    rows = {row["id"]: row for row in store.list_candidates(video["id"])}
    assert (rows["manual"]["review_start_ms"], rows["manual"]["review_end_ms"]) == (4_000, 13_000)


def test_update_clip_ranges_skips_clips_that_cannot_fit(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "批量时长边界", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
    })
    store.replace_candidates(video["id"], [
        {"id": "normal", "video_id": video["id"], "event_time_ms": 10_000,
         "default_start_ms": 4_000, "default_end_ms": 13_000,
         "review_start_ms": 4_000, "review_end_ms": 13_000,
         "detector_version": "test", "evidence_json": "{}"},
        {"id": "at-end", "video_id": video["id"], "event_time_ms": 20_000,
         "default_start_ms": 17_000, "default_end_ms": 20_000,
         "review_start_ms": 17_000, "review_end_ms": 20_000,
         "detector_version": "test", "evidence_json": "{}"},
    ])
    result = service.handle("update_clip_ranges", {
        "project_root": str(project_root),
        "candidate_ids": ["normal", "at-end"],
        "before_ms": 0,
        "after_ms": 3_000,
    })
    assert result == {"updated": 1, "skipped_manual": 0, "skipped_invalid": 1, "total": 2}
    rows = {row["id"]: row for row in store.list_candidates(video["id"])}
    assert (rows["normal"]["review_start_ms"], rows["normal"]["review_end_ms"]) == (10_000, 13_000)
    assert (rows["at-end"]["review_start_ms"], rows["at-end"]["review_end_ms"]) == (17_000, 20_000)


def test_delete_project_removes_project_files_but_not_source_video(tmp_path: Path):
    project_root = tmp_path / "project"
    source = tmp_path / "source.mp4"
    source.write_bytes(b"source")
    service = EngineService()
    created = service.handle(
        "create_project",
        {"name": "待删除项目", "root_path": str(project_root)},
    )

    deleted = service.handle("delete_project", {"project_root": str(project_root)})

    assert deleted == {
        "deleted": True,
        "project_root": str(project_root.resolve()),
        "project_id": created["project"]["id"],
    }
    assert not project_root.exists()
    assert source.read_bytes() == b"source"


def test_stale_read_does_not_recreate_deleted_project(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle(
        "create_project",
        {"name": "待删除项目", "root_path": str(project_root)},
    )
    service.handle("delete_project", {"project_root": str(project_root)})

    with pytest.raises(ProtocolError) as error:
        service.handle("get_statistics", {"project_root": str(project_root)})

    assert error.value.code == "PROJECT_NOT_FOUND"
    assert not project_root.exists()


def test_delete_project_preserves_nested_project_and_manual_candidate(tmp_path: Path):
    service = EngineService()
    outer = tmp_path / "outer"
    inner = outer / "Projects" / "inner"
    source = tmp_path / "synthetic.mp4"
    source.write_bytes(b"synthetic")
    for root in [outer, inner]:
        service.handle("create_project", {"name": root.name, "root_path": str(root)})
    video = ProjectStore(inner).link_video({
        "source_path": str(source), "source_size_bytes": source.stat().st_size,
        "source_mtime_ns": source.stat().st_mtime_ns, "duration_ms": 2000,
        "width": 64, "height": 64,
    })
    args = {"project_root": str(inner), "video_id": video["id"]}
    clip = service.handle("create_manual_candidate", {**args, "start_ms": 100, "end_ms": 800})["candidate"]

    with pytest.raises(ProtocolError) as error:
        service.handle("delete_project", {"project_root": str(outer)})
    assert error.value.code == "PROJECT_HAS_NESTED_PROJECTS"
    for root in [outer, inner]:
        assert service.handle("open_project", {"project_root": str(root)})["project"]["name"] == root.name
    saved, = service.handle("list_candidates", args)["candidates"]
    assert (saved["id"], saved["review_start_ms"], saved["review_end_ms"]) == (clip["id"], 100, 800)
    assert source.read_bytes() == b"synthetic"


def test_delete_project_rejects_source_video_inside_project(tmp_path: Path):
    project_root = tmp_path / "project"
    source = project_root / "source.mp4"
    service = EngineService()
    service.handle(
        "create_project",
        {"name": "保护原视频", "root_path": str(project_root)},
    )
    source.write_bytes(b"source")
    store = ProjectStore(project_root)
    project = store.project()
    assert project is not None
    store.link_video(
        {
            "source_path": str(source),
            "source_size_bytes": source.stat().st_size,
            "source_mtime_ns": source.stat().st_mtime_ns,
            "duration_ms": 1_000,
            "width": 960,
            "height": 720,
            "fps": 30.0,
            "video_codec": "h264",
            "audio_codec": "aac",
        }
    )

    with pytest.raises(ProtocolError) as error:
        service.handle("delete_project", {"project_root": str(project_root)})

    assert error.value.code == "PROJECT_SOURCE_INSIDE_PROJECT"
    assert project_root.is_dir()
    assert source.read_bytes() == b"source"


def test_delete_project_resolves_relative_source_against_project_root(tmp_path: Path):
    project_root = tmp_path / "project"
    source = project_root / "source.mp4"
    service = EngineService()
    service.handle(
        "create_project",
        {"name": "相对路径保护", "root_path": str(project_root)},
    )
    source.write_bytes(b"source")
    store = ProjectStore(project_root)
    store.link_video({
        "source_path": "source.mp4",
        "source_size_bytes": source.stat().st_size,
        "source_mtime_ns": source.stat().st_mtime_ns,
        "duration_ms": 1_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })

    with pytest.raises(ProtocolError) as error:
        service.handle("delete_project", {"project_root": str(project_root)})

    assert error.value.code == "PROJECT_SOURCE_INSIDE_PROJECT"
    assert source.exists()


def test_delete_project_rejects_database_active_job_without_live_thread(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "陈旧任务保护", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    project = store.project()
    assert project is not None
    job = store.create_job(project["id"], None, "analysis")
    store.update_job(job["id"], state="running", stage="refine")

    with pytest.raises(ProtocolError) as error:
        service.handle("delete_project", {"project_root": str(project_root)})

    assert error.value.code == "PROJECT_BUSY"
    assert project_root.exists()


def test_delete_project_rejects_live_job(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "运行中项目", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    project = store.project()
    assert project is not None
    job = store.create_job(project["id"], None, "analysis")
    release = threading.Event()
    worker = threading.Thread(target=release.wait, args=(2,), daemon=True)
    worker.start()
    service._job_threads[job["id"]] = worker

    with pytest.raises(ProtocolError) as error:
        service.handle("delete_project", {"project_root": str(project_root)})

    assert error.value.code == "PROJECT_BUSY"
    assert project_root.exists()
    release.set()
    worker.join(timeout=1)


def test_cleanup_artifacts_rejects_live_job_and_preserves_files(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "清理保护", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    project = store.project()
    assert project is not None
    artifact = project_root / "artifacts" / "review_clips" / "candidate.mp4"
    artifact.parent.mkdir(parents=True, exist_ok=True)
    artifact.write_bytes(b"clip")
    job = store.create_job(project["id"], None, "analysis")
    store.update_job(job["id"], state="running", stage="refine")
    release = threading.Event()
    worker = threading.Thread(target=release.wait, args=(2,), daemon=True)
    worker.start()
    service._job_threads[job["id"]] = worker

    with pytest.raises(ProtocolError) as error:
        service.handle("cleanup_artifacts", {"project_root": str(project_root)})

    assert error.value.code == "PROJECT_BUSY"
    assert artifact.read_bytes() == b"clip"
    release.set()
    worker.join(timeout=1)


def test_cleanup_artifacts_removes_requested_artifacts_when_idle(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "清理空闲", "root_path": str(project_root)})
    review_clip = project_root / "artifacts" / "review_clips" / "candidate.mp4"
    export = project_root / "artifacts" / "exports" / "highlights.mp4"
    review_clip.parent.mkdir(parents=True, exist_ok=True)
    export.parent.mkdir(parents=True, exist_ok=True)
    review_clip.write_bytes(b"clip")
    export.write_bytes(b"export")

    result = service.handle(
        "cleanup_artifacts",
        {"project_root": str(project_root), "include_exports": True},
    )

    assert result["removed"]
    assert not review_clip.exists()
    assert not export.exists()


def test_list_exports_returns_recent_export_metrics(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "导出记录", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    project = store.project()
    assert project is not None
    export = store.create_export({
        "project_id": project["id"],
        "output_path": str(tmp_path / "highlights.mp4"),
        "mode": "merge",
        "candidate_count": 3,
        "duration_ms": 27_000,
        "processing_ms": 1_200,
        "metadata": {"files": ["highlights.mp4"]},
    })

    result = service.handle("list_exports", {
        "project_root": str(project_root),
        "limit": 5,
    })

    assert result["exports"][0]["id"] == export["id"]
    assert result["exports"][0]["candidate_count"] == 3
    assert result["exports"][0]["metadata"] == {"files": ["highlights.mp4"]}


# 保存名不写扩展名时导出会补成 .mp4，补完后正好是原视频，同样要拦下。
@pytest.mark.parametrize("output_name", ["source.mp4", "source"])
def test_export_rejects_overwriting_source_video(tmp_path: Path, output_name: str):
    project_root = tmp_path / "project"
    source = tmp_path / "source.mp4"
    source.write_bytes(b"source")
    service = EngineService()
    service.handle("create_project", {"name": "禁止覆盖", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(source),
        "source_size_bytes": source.stat().st_size,
        "source_mtime_ns": source.stat().st_mtime_ns,
        "duration_ms": 1_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    store.replace_candidates(video["id"], [{
        "id": "candidate-1", "video_id": video["id"], "event_time_ms": 500,
        "default_start_ms": 0, "default_end_ms": 900,
        "review_start_ms": 0, "review_end_ms": 900,
        "detector_version": "test", "score": 0.9, "confidence": "high",
        "evidence_json": "{}",
    }])

    started = service.handle(
        "start_export",
        {
            "project_root": str(project_root),
            "video_id": video["id"],
            "mode": "merge",
            "output_path": str(tmp_path / output_name),
        },
    )
    service._job_threads[started["job"]["id"]].join(timeout=2)
    job = store.get_job(started["job"]["id"])

    assert job is not None
    assert job["state"] == "failed"
    assert job["error_code"] == "EXPORT_SOURCE_CONFLICT"
    assert source.read_bytes() == b"source"


def test_start_analysis_rejects_existing_stale_job(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "避免重复", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    store.save_roi(video["id"], {"x1": 10, "y1": 20, "x2": 100, "y2": 120})
    job = service._create_analysis_job({
        "project_root": str(project_root),
        "video_id": video["id"],
    })["job"]
    store.update_job(job["id"], state="running", stage="coarse_scan")

    with pytest.raises(ProtocolError) as error:
        service.handle("start_analysis", {
            "project_root": str(project_root),
            "video_id": video["id"],
        })

    assert error.value.code == "JOB_RECOVERY_REQUIRED"


def test_create_analysis_job_accepts_coreml_and_rejects_unknown_device(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "推理设备", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    store.save_roi(video["id"], {"x1": 10, "y1": 20, "x2": 100, "y2": 120})

    # 漏了白名单这一步,引擎会把 device=coreml 直接判成 INVALID_REQUEST。
    job = service._create_analysis_job({
        "project_root": str(project_root),
        "video_id": video["id"],
        "device": "coreml",
    })["job"]
    stored = store.get_job(job["id"])
    assert stored is not None
    assert json.loads(stored["checkpoint_json"])["device"] == "coreml"

    with pytest.raises(ProtocolError) as error:
        service._create_analysis_job({
            "project_root": str(project_root),
            "video_id": video["id"],
            "device": "tpu",
        })

    assert error.value.code == "INVALID_REQUEST"


def test_start_export_rejects_existing_stale_export_job(tmp_path: Path):
    project_root = tmp_path / "project"
    source = tmp_path / "source.mp4"
    source.write_bytes(b"source")
    service = EngineService()
    service.handle("create_project", {"name": "避免重复导出", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    project = store.project()
    assert project is not None
    video = store.link_video({
        "source_path": str(source),
        "source_size_bytes": source.stat().st_size,
        "source_mtime_ns": source.stat().st_mtime_ns,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    job = store.create_job(project["id"], video["id"], "export")
    store.update_job(job["id"], state="running", stage="encode")

    with pytest.raises(ProtocolError) as error:
        service.handle(
            "start_export",
            {"project_root": str(project_root), "video_id": video["id"]},
        )

    assert error.value.code == "JOB_RECOVERY_REQUIRED"


def test_retry_analysis_rejects_export_job(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "任务类型", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    project = store.project()
    assert project is not None
    job = store.create_job(project["id"], None, "export")
    store.update_job(job["id"], state="failed", stage="export")

    with pytest.raises(ProtocolError) as error:
        service.handle(
            "retry_analysis",
            {"project_root": str(project_root), "job_id": job["id"]},
        )

    assert error.value.code == "JOB_NOT_FOUND"


def test_retry_analysis_accepts_failed_job(tmp_path: Path, monkeypatch):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "失败后重试", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    store.save_roi(video["id"], {"x1": 10, "y1": 20, "x2": 100, "y2": 120})
    job = service._create_analysis_job({
        "project_root": str(project_root),
        "video_id": video["id"],
        "sample_fps": 10,
    })["job"]
    store.update_job(
        job["id"],
        state="failed",
        stage="coarse_scan",
        error_code="ANALYSIS_FAILED",
        error_message="模拟失败",
    )
    started_payload = {}

    def fake_start_analysis(payload):
        started_payload.update(payload)
        return {"job": {"id": "retry-job", "state": "queued"}}

    monkeypatch.setattr(service, "start_analysis", fake_start_analysis)

    result = service.handle("retry_analysis", {
        "project_root": str(project_root),
        "video_id": video["id"],
        "job_id": job["id"],
    })

    assert result["job"]["id"] == "retry-job"
    assert started_payload["sample_fps"] == 10
    replaced = store.get_job(job["id"])
    assert replaced["state"] == "cancelled"
    assert replaced["error_code"] == "JOB_RETRIED"


def test_jsonl_hello(tmp_path: Path):
    root = Path(__file__).resolve().parents[1]
    command = [sys.executable, "-m", "basketball_engine"]
    environment = {"PYTHONPATH": str(root / "engine/python")}
    process = subprocess.run(
        command,
        input=json.dumps(
            {
                "protocol_version": "1.0",
                "type": "request",
                "request_id": "hello-1",
                "command": "hello",
                "payload": {},
            }
        )
        + "\n",
        text=True,
        capture_output=True,
        env={**environment},
        check=True,
    )
    output = json.loads(process.stdout)
    assert output["ok"] is True
    assert output["request_id"] == "hello-1"
    assert "create_project" in output["payload"]["capabilities"]
    assert "open_project" in output["payload"]["capabilities"]
    assert "list_recent_projects" in output["payload"]["capabilities"]
    assert "get_active_jobs" in output["payload"]["capabilities"]


def test_hello_capabilities_match_registered_handlers():
    service = EngineService()
    capabilities = set(service.hello({})["capabilities"])
    assert capabilities == set(service._handlers())


def test_get_active_jobs_exposes_checkpoint_and_stale_recovery_state(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "可恢复项目", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    store.save_roi(video["id"], {"x1": 10, "y1": 20, "x2": 100, "y2": 120})
    job = service._create_analysis_job({
        "project_root": str(project_root),
        "video_id": video["id"],
        "sample_fps": 8,
    })["job"]
    store.update_job(
        job["id"],
        state="running",
        stage="coarse_scan",
        progress=0.42,
        checkpoint={"proxy_video": "artifacts/proxies/proxy.mp4", "frame": 123},
    )

    recovered = EngineService().handle("get_active_jobs", {
        "project_root": str(project_root),
        "video_id": video["id"],
    })

    assert recovered["count"] == 1
    active = recovered["jobs"][0]
    assert active["id"] == job["id"]
    assert active["state"] == "running"
    assert active["stage"] == "coarse_scan"
    assert active["progress"] == pytest.approx(0.42)
    assert active["checkpoint"]["frame"] == 123
    assert active["runtime_state"] == "stale"
    assert active["recovery_state"] == "stale_recoverable"
    assert active["recoverable"] is True
    assert store.get_job(job["id"])["state"] == "running"


def test_get_latest_job_returns_terminal_checkpoint_for_reopened_project(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "已完成项目", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    store.save_roi(video["id"], {"x1": 10, "y1": 20, "x2": 100, "y2": 120})
    job = service._create_analysis_job({
        "project_root": str(project_root),
        "video_id": video["id"],
        "mode": "fast",
    })["job"]
    store.update_job(
        job["id"],
        state="completed",
        stage="persist_candidates",
        progress=1.0,
        checkpoint={"mode": "fast", "total_elapsed_ms": 1234},
    )

    latest = EngineService().handle("get_latest_job", {
        "project_root": str(project_root),
        "video_id": video["id"],
    })

    assert latest["job"]["id"] == job["id"]
    assert latest["job"]["state"] == "completed"
    assert latest["job"]["checkpoint"]["mode"] == "fast"


def test_get_latest_job_uses_a_stable_tiebreaker_for_equal_created_at(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "排序项目", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    project = store.project()
    assert project is not None
    first = store.create_job(project["id"], None, "analysis", {"marker": "first"})
    second = store.create_job(project["id"], None, "analysis", {"marker": "second"})

    with store.connect() as connection:
        connection.execute(
            "UPDATE jobs SET created_at = ?, updated_at = ? WHERE id IN (?, ?)",
            ("2026-08-13T00:00:00.000+00:00", "2026-08-13T00:00:00.000+00:00", first["id"], second["id"]),
        )

    latest = service.handle("get_latest_job", {"project_root": str(project_root)})

    assert latest["job"]["id"] == max(first["id"], second["id"])


def test_candidate_previews_use_at_most_two_ffmpeg_processes(
    tmp_path: Path,
    monkeypatch,
):
    service, store, video, _ = _analysis_fixture(tmp_path)
    project = store.project()
    assert project is not None
    job = store.create_job(project["id"], video["id"], "analysis")
    rows = [
        {"event_time_ms": 1_000},
        {"event_time_ms": 2_000},
        {"event_time_ms": 3_000},
    ]
    active = 0
    maximum = 0
    lock = threading.Lock()

    class FakeProcess:
        def __init__(self, command, **_kwargs):
            nonlocal active, maximum
            self.returncode = 0
            self._released = False
            Path(command[-1]).parent.mkdir(parents=True, exist_ok=True)
            Path(command[-1]).write_bytes(b"frame")
            with lock:
                active += 1
                maximum = max(maximum, active)

        def communicate(self, timeout=None):
            nonlocal active
            if not self._released:
                time.sleep(0.03)
                self._released = True
                with lock:
                    active -= 1
            return "", ""

    monkeypatch.setattr("engine.python.basketball_engine.service.subprocess.Popen", FakeProcess)
    # L127：抽帧前会先 inspect 源片判 HDR；fake 环境没有真 ffprobe，
    # 让 run 直接报错，_preview_frame_vf 应回退到纯缩放（不映射）。
    monkeypatch.setattr(
        "engine.python.basketball_engine.service.subprocess.run",
        lambda *a, **k: (_ for _ in ()).throw(subprocess.CalledProcessError(1, "ffprobe")),
    )

    counts = service._prepare_candidate_previews(
        store=store,
        source=tmp_path / "source.mp4",
        video=video,
        video_id=video["id"],
        rows=rows,
        job_id=job["id"],
        cancel_event=threading.Event(),
    )

    assert counts == {"generated": 3, "reused": 0, "failed": 0}
    assert maximum == 2


def test_get_active_jobs_does_not_start_duplicate_work_and_marks_live_worker(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "运行中项目", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    store.save_roi(video["id"], {"x1": 10, "y1": 20, "x2": 100, "y2": 120})
    job = service._create_analysis_job({
        "project_root": str(project_root),
        "video_id": video["id"],
    })["job"]
    release = threading.Event()
    worker = threading.Thread(target=release.wait, args=(2,), daemon=True)
    worker.start()
    service._job_threads[job["id"]] = worker

    active = service.handle("get_active_jobs", {"project_root": str(project_root)})

    assert active["count"] == 1
    assert active["jobs"][0]["runtime_state"] == "running"
    assert active["jobs"][0]["recovery_state"] == "worker_attached"
    assert active["jobs"][0]["recoverable"] is False
    assert len(service._job_threads) == 1
    release.set()
    worker.join(timeout=1)


def test_open_project_returns_persisted_context(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    created = service.handle(
        "create_project",
        {"name": "可恢复项目", "root_path": str(project_root)},
    )
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    roi = store.save_roi(video["id"], {"x1": 10, "y1": 20, "x2": 100, "y2": 120})
    store.replace_candidates(video["id"], [{
        "id": "persisted-candidate",
        "video_id": video["id"],
        "roi_id": roi["id"],
        "event_time_ms": 1000,
        "default_start_ms": 0,
        "default_end_ms": 4000,
        "review_start_ms": 0,
        "review_end_ms": 4000,
        "detector_version": "test",
        "score": 0.9,
        "confidence": "high",
        "evidence_json": "{}",
    }])
    store.review_candidate("persisted-candidate", "goal", "确认")

    reopened = EngineService().handle(
        "open_project", {"project_root": str(project_root)}
    )

    assert reopened["database_path"] == str(project_root / "project.db")
    assert reopened["project"]["id"] == created["project"]["id"]
    assert reopened["video"]["id"] == video["id"]
    assert reopened["roi"]["id"] == roi["id"]
    assert reopened["statistics"]["candidate_count"] == 1
    assert reopened["statistics"]["goal_count"] == 1


def test_open_project_marks_missing_source_without_losing_project_data(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "失效视频", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "moved.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })

    reopened = service.handle("open_project", {"project_root": str(project_root)})

    assert reopened["video"]["id"] == video["id"]
    assert reopened["video"]["source_exists"] is False
    assert reopened["video"]["source_status"] == "missing"


def test_relink_video_updates_media_reference_and_keeps_video_id(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "重新定位", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "old.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    replacement = tmp_path / "replacement.mp4"
    replacement.write_bytes(b"fixture")
    service.inspect_video = lambda payload: {
        "source_path": str(replacement.resolve()),
        "source_size_bytes": replacement.stat().st_size,
        "source_mtime_ns": replacement.stat().st_mtime_ns,
        "duration_ms": 30_000,
        "width": 1920,
        "height": 1080,
        "fps": 60.0,
        "video_codec": "hevc",
        "audio_codec": "aac",
    }

    result = service.handle("relink_video", {
        "project_root": str(project_root),
        "video_id": video["id"],
        "video_path": str(replacement),
    })

    assert result["video"]["id"] == video["id"]
    assert result["video"]["source_path"] == str(replacement.resolve())
    assert result["video"]["duration_ms"] == 30_000
    assert result["video"]["source_exists"] is True


def test_relink_video_invalidates_analysis_when_content_changes_with_same_media_metadata(tmp_path: Path):
    project_root = tmp_path / "project"
    old_source = tmp_path / "old.mp4"
    new_source = tmp_path / "new.mp4"
    old_source.write_bytes(b"old-content")
    new_source.write_bytes(b"new-content")
    service = EngineService()
    service.handle("create_project", {"name": "同规格换内容", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(old_source),
        "source_size_bytes": old_source.stat().st_size,
        "source_mtime_ns": old_source.stat().st_mtime_ns,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    roi = store.save_roi(video["id"], {"x1": 100, "y1": 100, "x2": 300, "y2": 300})
    store.replace_candidates(video["id"], [{
        "id": "candidate-same-shape",
        "video_id": video["id"],
        "roi_id": roi["id"],
        "event_time_ms": 10_000,
        "default_start_ms": 4_000,
        "default_end_ms": 13_000,
        "review_start_ms": 4_000,
        "review_end_ms": 13_000,
        "detector_version": "test",
        "score": 0.8,
        "confidence": "review",
        "evidence_json": "{}",
    }])
    service.inspect_video = lambda payload: {
        "source_path": str(new_source.resolve()),
        "source_size_bytes": old_source.stat().st_size,
        "source_mtime_ns": new_source.stat().st_mtime_ns,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    }

    result = service.handle("relink_video", {
        "project_root": str(project_root),
        "video_id": video["id"],
        "video_path": str(new_source),
    })

    assert result["video"]["analysis_invalidated"] is True
    assert store.list_candidates(video["id"]) == []
    assert store.active_roi(video["id"]) is None


def test_relink_video_invalidates_analysis_when_media_fingerprint_changes(tmp_path: Path):
    project_root = tmp_path / "project"
    old_source = tmp_path / "old.mp4"
    new_source = tmp_path / "new.mp4"
    old_source.write_bytes(b"old")
    new_source.write_bytes(b"new-media")
    service = EngineService()
    service.handle("create_project", {"name": "换视频清理分析", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(old_source),
        "source_size_bytes": old_source.stat().st_size,
        "source_mtime_ns": old_source.stat().st_mtime_ns,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    roi = store.save_roi(video["id"], {"x1": 100, "y1": 100, "x2": 300, "y2": 300})
    store.replace_candidates(video["id"], [{
        "id": "candidate-1",
        "video_id": video["id"],
        "roi_id": roi["id"],
        "event_time_ms": 10_000,
        "default_start_ms": 4_000,
        "default_end_ms": 13_000,
        "review_start_ms": 4_000,
        "review_end_ms": 13_000,
        "detector_version": "test",
        "score": 0.8,
        "confidence": "review",
        "evidence_json": "{}",
    }])
    service.inspect_video = lambda payload: {
        "source_path": str(new_source.resolve()),
        "source_size_bytes": new_source.stat().st_size,
        "source_mtime_ns": new_source.stat().st_mtime_ns,
        "duration_ms": 30_000,
        "width": 1920,
        "height": 1080,
        "fps": 60.0,
        "video_codec": "hevc",
        "audio_codec": "aac",
    }

    result = service.handle("relink_video", {
        "project_root": str(project_root),
        "video_id": video["id"],
        "video_path": str(new_source),
    })

    assert result["video"]["analysis_invalidated"] is True
    assert store.list_candidates(video["id"]) == []
    assert store.active_roi(video["id"]) is None


def test_statistics_includes_export_totals(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "导出统计", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    project = store.project()
    assert project is not None
    store.create_export({
        "project_id": project["id"],
        "output_path": str(tmp_path / "highlights.mp4"),
        "mode": "merge",
        "candidate_count": 2,
        "duration_ms": 12_000,
        "file_size_bytes": 9876,
    })

    statistics = service.handle("get_statistics", {"project_root": str(project_root)})["statistics"]

    assert statistics["export_count"] == 1
    assert statistics["export_duration_ms"] == 12_000
    assert statistics["export_file_size_bytes"] == 9876


def test_start_export_runs_as_recoverable_job(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "异步导出", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    source = tmp_path / "source.mp4"
    source.write_bytes(b"fixture")
    video = store.link_video({
        "source_path": str(source),
        "source_size_bytes": source.stat().st_size,
        "source_mtime_ns": source.stat().st_mtime_ns,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    store.replace_candidates(video["id"], [{
        "id": "candidate-1", "video_id": video["id"], "event_time_ms": 1_000,
        "default_start_ms": 0, "default_end_ms": 4_000,
        "review_start_ms": 0, "review_end_ms": 4_000,
        "detector_version": "test", "score": 0.8, "confidence": "review",
        "evidence_json": "{}",
    }])
    service._execute_export = lambda payload, **_kwargs: {
        "export": {"id": "export-1"},
        "files": ["/tmp/highlights.mp4"],
    }

    started = service.handle("start_export", {
        "project_root": str(project_root),
        "video_id": video["id"],
        "mode": "merge",
    })
    job_id = started["job"]["id"]
    deadline = time.time() + 2
    while time.time() < deadline:
        job = store.get_job(job_id)
        if job and job["state"] in {"completed", "failed", "cancelled"}:
            break
        time.sleep(0.02)

    job = store.get_job(job_id)
    assert job is not None
    assert job["state"] == "completed"
    assert job["progress"] == pytest.approx(1.0)


def test_completed_export_keeps_retry_parameters_in_checkpoint(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "导出参数", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    source = tmp_path / "source.mp4"
    source.write_bytes(b"fixture")
    video = store.link_video({
        "source_path": str(source),
        "source_size_bytes": source.stat().st_size,
        "source_mtime_ns": source.stat().st_mtime_ns,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    store.replace_candidates(video["id"], [{
        "id": "candidate-1", "video_id": video["id"], "event_time_ms": 1_000,
        "default_start_ms": 0, "default_end_ms": 4_000,
        "review_start_ms": 0, "review_end_ms": 4_000,
        "detector_version": "test", "evidence_json": "{}",
    }])
    player = store.create_player("#1")
    store.set_candidate_player("candidate-1", player["id"])
    service._execute_export = lambda payload, **_kwargs: {
        "export": {"id": "export-1"},
        "files": ["/tmp/highlights.mp4"],
    }

    started = service.handle("start_export", {
        "project_root": str(project_root),
        "video_id": video["id"],
        "mode": "merge",
        "output_path": str(tmp_path / "highlights.mp4"),
        "player_ids": [player["id"]],
        "include_unassigned": False,
    })
    job_id = started["job"]["id"]
    service._job_threads[job_id].join(timeout=2)

    checkpoint = json.loads(store.get_job(job_id)["checkpoint_json"])
    assert checkpoint["mode"] == "merge"
    assert checkpoint["output_path"] == str(tmp_path / "highlights.mp4")
    assert checkpoint["player_ids"] == [player["id"]]
    assert checkpoint["include_unassigned"] is False
    assert checkpoint["export"] == {"id": "export-1"}
    assert checkpoint["files"] == ["/tmp/highlights.mp4"]


def test_list_candidates_returns_original_video_even_when_proxy_exists(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "代理审核", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    proxy = project_root / "artifacts" / "proxies" / "review.mp4"
    proxy.write_bytes(b"proxy")
    project = store.project()
    assert project is not None
    job = store.create_job(project["id"], video["id"], "analysis")
    store.update_job(
        job["id"],
        state="completed",
        stage="persist_candidates",
        progress=1.0,
        checkpoint={"proxy_video": str(proxy)},
    )

    result = service.handle(
        "list_candidates",
        {"project_root": str(project_root), "video_id": video["id"]},
    )

    assert result["candidates"] == []
    assert result["review_video_path"] == str(Path(video["source_path"]).resolve())


def test_open_project_rejects_missing_project_without_creating_files(tmp_path: Path):
    project_root = tmp_path / "missing-project"
    with pytest.raises(ProtocolError) as error:
        EngineService().handle("open_project", {"project_root": str(project_root)})

    assert error.value.code == "PROJECT_NOT_FOUND"
    assert not project_root.exists()


def test_list_recent_projects_scans_only_explicit_root_children(tmp_path: Path):
    projects_root = tmp_path / "projects"
    first_root = projects_root / "first"
    second_root = projects_root / "second"
    nested_root = projects_root / "nested" / "hidden"
    outside_root = tmp_path / "outside"
    service = EngineService()
    service.handle("create_project", {"name": "项目一", "root_path": str(first_root)})
    service.handle("create_project", {"name": "项目二", "root_path": str(second_root)})
    service.handle("create_project", {"name": "嵌套项目", "root_path": str(nested_root)})
    service.handle("create_project", {"name": "外部项目", "root_path": str(outside_root)})

    result = service.handle(
        "list_recent_projects",
        {"roots": [str(projects_root)], "limit": 10},
    )

    roots = {item["project_root"] for item in result["projects"]}
    assert roots == {str(first_root.resolve()), str(second_root.resolve())}
    assert str(nested_root.resolve()) not in roots
    assert str(outside_root.resolve()) not in roots
    assert result["scanned_roots"] == [str(projects_root.resolve())]


def test_list_recent_projects_uses_an_existing_frame_as_cover(tmp_path: Path):
    projects_root = tmp_path / "projects"
    project_root = projects_root / "game"
    service = EngineService()
    service.handle("create_project", {"name": "封面", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
    })
    store.replace_candidates(video["id"], [
        {"id": f"c{index}", "video_id": video["id"], "event_time_ms": time_ms,
         "default_start_ms": time_ms - 1_000, "default_end_ms": time_ms + 1_000,
         "review_start_ms": time_ms - 1_000, "review_end_ms": time_ms + 1_000,
         "detector_version": "test", "evidence_json": "{}"}
        for index, time_ms in enumerate([4_000, 9_000])
    ])
    store.review_candidate("c0", "excluded")

    def cover() -> str | None:
        result = service.handle("list_recent_projects", {"roots": [str(projects_root)]})
        return result["projects"][0]["cover_path"]

    assert cover() is None
    calibration = EngineService._preview_path(store, video, 1_000)
    calibration.parent.mkdir(parents=True, exist_ok=True)
    calibration.write_bytes(b"jpg")
    assert cover() == str(calibration)
    excluded_frame = EngineService._preview_path(store, video, 4_000)
    excluded_frame.write_bytes(b"jpg")
    kept_frame = EngineService._preview_path(store, video, 9_000)
    kept_frame.write_bytes(b"jpg")
    assert cover() == str(kept_frame)


def test_list_recent_projects_requires_explicit_roots():
    with pytest.raises(ProtocolError) as error:
        EngineService().handle("list_recent_projects", {})

    assert error.value.code == "INVALID_REQUEST"


def test_roi_is_required_before_analysis(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "测试项目", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video(
        {
            "source_path": str(tmp_path / "source.mp4"),
            "source_size_bytes": 1,
            "source_mtime_ns": 1,
            "duration_ms": 1000,
            "width": 960,
            "height": 720,
            "fps": 30.0,
            "video_codec": "h264",
            "audio_codec": "aac",
        }
    )
    payload = {"project_root": str(project_root), "video_id": video["id"]}
    try:
        service._create_analysis_job(payload)
    except ProtocolError as exc:
        assert exc.code == "ROI_INVALID"
        assert "框好篮筐" in str(exc)
    else:
        raise AssertionError("analysis must require ROI")
    service.handle("save_roi", {**payload, "x1": 10, "y1": 20, "x2": 100, "y2": 120})
    job = service._create_analysis_job(payload)["job"]
    assert job["state"] == "queued"


def test_create_analysis_job_persists_custom_clip_window(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "片段时长", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video(
        {
            "source_path": str(tmp_path / "source.mp4"),
            "source_size_bytes": 1,
            "source_mtime_ns": 1,
            "duration_ms": 20_000,
            "width": 960,
            "height": 720,
            "fps": 30.0,
            "video_codec": "h264",
            "audio_codec": "aac",
        }
    )
    store.save_roi(video["id"], {"x1": 10, "y1": 20, "x2": 100, "y2": 120})

    job = service._create_analysis_job(
        {
            "project_root": str(project_root),
            "video_id": video["id"],
            "before_seconds": 5,
            "after_seconds": 4,
        }
    )["job"]

    checkpoint = json.loads(store.get_job(job["id"])["checkpoint_json"])
    assert checkpoint["before_seconds"] == 5
    assert checkpoint["after_seconds"] == 4


def test_extract_preview_generates_frame_and_reuses_cached_frame(tmp_path: Path, monkeypatch):
    source = tmp_path / "source.mp4"
    subprocess.run(
        [
            "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
            "-f", "lavfi", "-i", "testsrc=size=320x240:rate=10",
            "-t", "1", "-pix_fmt", "yuv420p", str(source),
        ],
        check=True,
    )
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "测试项目", "root_path": str(project_root)})
    video = service.handle(
        "link_video", {"project_root": str(project_root), "video_path": str(source)}
    )["video"]

    result = service.handle(
        "extract_preview",
        {"project_root": str(project_root), "video_id": video["id"], "time_ms": 200},
    )

    assert result["time_ms"] == 200
    assert Path(result["path"]).is_file()

    def fail_if_called(*args, **kwargs):
        raise AssertionError("cached preview should not invoke ffmpeg")

    monkeypatch.setattr("basketball_engine.service.subprocess.Popen", fail_if_called)
    cached = service.handle(
        "extract_preview",
        {"project_root": str(project_root), "video_id": video["id"], "time_ms": 200},
    )
    assert cached == result


@pytest.mark.parametrize("change", ["none", "mtime", "size"])
def test_preview_source_validation_uses_matching_metadata(tmp_path: Path, monkeypatch, change):
    source = tmp_path / "source.mp4"
    subprocess.run([
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-f", "lavfi",
        "-i", "testsrc=size=320x240:rate=10", "-t", "1", "-pix_fmt", "yuv420p", str(source),
    ], check=True)
    root = tmp_path / "project"
    service = EngineService()
    service.create_project({"name": "预览", "root_path": str(root)})
    video = service.link_video({"project_root": str(root), "video_path": str(source)})["video"]
    if change == "mtime":
        stat = source.stat()
        os.utime(source, ns=(stat.st_atime_ns, stat.st_mtime_ns + 1_000_000))
    elif change == "size":
        with source.open("ab") as stream:
            stream.write(b"changed")
    calls = []
    original = EngineService._source_fingerprint
    def fingerprint_spy(path):
        calls.append(path)
        return original(path)
    monkeypatch.setattr(EngineService, "_source_fingerprint", staticmethod(fingerprint_spy))
    output = root / "cached.jpg"
    output.write_bytes(b"cached")
    payload = {"project_root": str(root), "video_id": video["id"], "output_path": str(output)}
    if change in {"mtime", "size"}:
        with pytest.raises(ProtocolError) as error:
            service.extract_preview(payload)
        assert error.value.code == "VIDEO_SOURCE_CHANGED"
    else:
        assert service.extract_preview(payload)["path"] == str(output)
    assert len(calls) == (0 if change == "none" else 1)


def test_export_still_checks_content_when_metadata_matches(tmp_path: Path):
    source = tmp_path / "source.mp4"
    subprocess.run([
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-f", "lavfi",
        "-i", "testsrc=size=320x240:rate=10", "-t", "1", "-pix_fmt", "yuv420p", str(source),
    ], check=True)
    root = tmp_path / "project"
    service = EngineService()
    service.create_project({"name": "导出", "root_path": str(root)})
    video = service.link_video({"project_root": str(root), "video_path": str(source)})["video"]
    stat = source.stat()
    content = bytearray(source.read_bytes())
    content[-1] ^= 1
    source.write_bytes(content)
    os.utime(source, ns=(stat.st_atime_ns, stat.st_mtime_ns))
    with pytest.raises(ProtocolError) as error:
        service._export_videos(service._require_store({"project_root": str(root)}), [{"video_id": video["id"]}])
    assert error.value.code == "VIDEO_SOURCE_CHANGED"


def _preview_commands(monkeypatch):
    commands = []
    real_popen = subprocess.Popen

    def spy(command, *args, **kwargs):
        commands.append(command)
        return real_popen(command, *args, **kwargs)

    monkeypatch.setattr("basketball_engine.service.subprocess.Popen", spy)
    return commands


def _project_with_proxy(tmp_path: Path, start_ms: int, end_ms: int, source_size="320x240"):
    source = tmp_path / "source.mp4"
    proxy = tmp_path / "proxy.mp4"
    for path, size, rate in ((source, source_size, 10), (proxy, "160x120", 3)):
        subprocess.run(
            [
                "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
                "-f", "lavfi", "-i", f"testsrc=size={size}:rate={rate}",
                "-t", "8" if path == source else str((end_ms - start_ms) / 1000), "-pix_fmt", "yuv420p", str(path),
            ],
            check=True,
        )
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "测试项目", "root_path": str(project_root)})
    video = service.handle(
        "link_video", {"project_root": str(project_root), "video_path": str(source)}
    )["video"]
    store = ProjectStore(project_root)
    store.set_analysis_range(video["id"], start_ms, end_ms)
    video = store.video(video["id"])
    job = store.create_job(store.project()["id"], video["id"], "analysis")
    store.update_job(job["id"], state="running", stage="refine")
    store.update_job(
        job["id"],
        state="completed",
        stage="done",
        checkpoint={
            "proxy_video": str(proxy),
            "analysis_parameters": {
                "source_path": str(source.resolve()),
                "source_fingerprint": video["source_fingerprint"],
                "source_rotation": int(video.get("rotation") or 0),
                "analysis_start_ms": start_ms,
                "analysis_end_ms": end_ms,
            },
        },
    )
    return service, project_root, video, source, proxy


@pytest.mark.parametrize(("source_size", "expected"), [("320x240", "320"), ("2048x256", "1920")])
def test_grouping_cover_uses_original_width_and_separate_cache(tmp_path, monkeypatch, source_size, expected):
    service, root, video, source, _ = _project_with_proxy(tmp_path, 1000, 7000, source_size)
    payload = {"project_root": str(root), "video_id": video["id"], "time_ms": 3000}
    review = service.handle("extract_preview", payload)["path"]
    commands = _preview_commands(monkeypatch)
    cover = service.handle("extract_preview", {**payload, "shooter_cover": True})["path"]
    assert cover != review
    encode = next(cmd for cmd in commands if "-q:v" in cmd)
    assert encode[encode.index("-i") + 1] == str(source)
    assert encode[encode.index("-q:v") + 1] == "2"
    width = subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "stream=width",
                                     "-of", "csv=p=0", cover], text=True).strip()
    assert width == expected


def test_extract_preview_uses_proxy_inside_analysis_window(tmp_path: Path, monkeypatch):
    service, project_root, video, source, proxy = _project_with_proxy(tmp_path, 1000, 7000)
    commands = _preview_commands(monkeypatch)

    result = service.handle(
        "extract_preview",
        {"project_root": str(project_root), "video_id": video["id"], "time_ms": 3000},
    )

    frame = Path(result["path"])
    assert frame.is_file()
    command = commands[-1]
    assert str(proxy.resolve()) in command and str(source) not in command
    assert command[command.index("-ss") + 1] == "2.000"  # 3000ms - 起点 1000ms
    probe = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "stream=width,height",
         "-of", "csv=p=0", str(frame)],
        check=True, capture_output=True, text=True,
    ).stdout.strip()
    assert probe == "640,480"  # 与原片 4:3 宽高比一致


def test_extract_preview_falls_back_to_source_outside_proxy_window(
    tmp_path: Path, monkeypatch
):
    service, project_root, video, source, proxy = _project_with_proxy(tmp_path, 1000, 7000)
    commands = _preview_commands(monkeypatch)

    for time_ms, expected in ((500, source), (6500, source)):
        service.handle(
            "extract_preview",
            {"project_root": str(project_root), "video_id": video["id"], "time_ms": time_ms},
        )
        command = commands[-1]
        assert str(expected) in command and str(proxy.resolve()) not in command


def test_persist_candidates_creates_pending_reviews(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "测试项目", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    roi = store.save_roi(video["id"], {"x1": 10, "y1": 20, "x2": 100, "y2": 120})
    row = {
        "id": "candidate-1",
        "video_id": video["id"],
        "roi_id": roi["id"],
        "event_time_ms": 1000,
        "default_start_ms": 0,
        "default_end_ms": 4000,
        "review_start_ms": 0,
        "review_end_ms": 4000,
        "detector_version": "test",
        "score": 0.8,
        "confidence": "review",
        "evidence_json": "{}",
    }
    store.replace_candidates(video["id"], [row])
    candidates = store.list_candidates(video["id"])
    assert candidates[0]["id"] == "candidate-1"
    assert candidates[0]["review_status"] == "pending"


def test_create_manual_candidate_is_suspect_and_survives_reanalysis(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "手动片段", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 60_000,
        "width": 960,
        "height": 720,
    })

    created = service.handle("create_manual_candidate", {
        "project_root": str(project_root),
        "video_id": video["id"],
        "start_ms": 12_000,
        "end_ms": 21_000,
        "event_time_ms": 16_000,
    })["candidate"]

    assert created["detector_version"] == "manual-v1"
    assert created["confidence"] == "manual"
    assert created["selection_status"] == "pending"

    store.replace_candidates(video["id"], [{
        "id": "detected-1",
        "video_id": video["id"],
        "event_time_ms": 30_000,
        "default_start_ms": 24_000,
        "default_end_ms": 33_000,
        "review_start_ms": 24_000,
        "review_end_ms": 33_000,
        "detector_version": "test",
        "confidence": "review",
        "evidence_json": "{}",
    }])

    candidates = store.list_candidates(video["id"])
    assert {candidate["id"] for candidate in candidates} == {
        created["id"],
        "detected-1",
    }


def test_list_candidates_exposes_default_pending_selection(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "默认保留", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    store.replace_candidates(video["id"], [{
        "id": "included-candidate",
        "video_id": video["id"],
        "event_time_ms": 1000,
        "default_start_ms": 0,
        "default_end_ms": 4000,
        "review_start_ms": 0,
        "review_end_ms": 4000,
        "detector_version": "test",
        "score": 0.9,
        "confidence": "high",
        "evidence_json": "{}",
    }])

    candidate = store.list_candidates(video["id"])[0]

    assert candidate["selection_status"] == "pending"


def test_review_candidate_persists_reason_for_excluded_candidate(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "审核原因", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    row = {
        "id": "candidate-reason",
        "video_id": video["id"],
        "event_time_ms": 1000,
        "default_start_ms": 0,
        "default_end_ms": 4000,
        "review_start_ms": 0,
        "review_end_ms": 4000,
        "detector_version": "test",
        "score": 0.4,
        "confidence": "review",
        "evidence_json": "{}",
    }
    store.replace_candidates(video["id"], [row])

    service.handle("review_candidate", {
        "project_root": str(project_root),
        "candidate_id": row["id"],
        "status": "excluded",
        "reason": "rebound",
        "note": "篮板反弹",
    })

    candidate = store.list_candidates(video["id"])[0]
    assert candidate["review_status"] == "excluded"
    assert candidate["review_reason"] == "rebound"
    assert candidate["note"] == "篮板反弹"


def test_review_candidate_rejects_unknown_reason(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "审核原因校验", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    row = {
        "id": "candidate-invalid-reason",
        "video_id": video["id"],
        "event_time_ms": 1000,
        "default_start_ms": 0,
        "default_end_ms": 4000,
        "review_start_ms": 0,
        "review_end_ms": 4000,
        "detector_version": "test",
        "score": 0.4,
        "confidence": "review",
        "evidence_json": "{}",
    }
    store.replace_candidates(video["id"], [row])

    with pytest.raises(ProtocolError) as error:
        service.handle("review_candidate", {
            "project_root": str(project_root),
            "candidate_id": row["id"],
            "status": "excluded",
            "reason": "not-a-review-reason",
        })

    assert error.value.code == "INVALID_REQUEST"


def test_list_review_history_returns_all_review_actions(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "审核历史", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    row = {
        "id": "candidate-history",
        "video_id": video["id"],
        "event_time_ms": 1000,
        "default_start_ms": 0,
        "default_end_ms": 4000,
        "review_start_ms": 0,
        "review_end_ms": 4000,
        "detector_version": "test",
        "score": 0.4,
        "confidence": "review",
        "evidence_json": "{}",
    }
    store.replace_candidates(video["id"], [row])
    review_payload = {
        "project_root": str(project_root),
        "candidate_id": row["id"],
    }
    service.handle("review_candidate", {
        **review_payload,
        "status": "deferred",
        "reason": "uncertain",
    })
    service.handle("review_candidate", {
        **review_payload,
        "status": "excluded",
        "reason": "rebound",
    })

    result = service.handle("list_review_history", review_payload)

    assert [item["status"] for item in result["history"]] == ["deferred", "excluded"]
    assert result["history"][0]["reason"] == "uncertain"


def test_start_analysis_records_model_failure_without_blocking_request(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "测试项目", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    source = tmp_path / "source.mp4"
    source.write_bytes(b"fixture")
    video = store.link_video({
        "source_path": str(source),
        "source_size_bytes": source.stat().st_size,
        "source_mtime_ns": source.stat().st_mtime_ns,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    store.save_roi(video["id"], {"x1": 10, "y1": 20, "x2": 100, "y2": 120})
    payload = {
        "project_root": str(project_root),
        "video_id": video["id"],
        "model_path": str(tmp_path / "missing.pt"),
    }
    job = service.handle("start_analysis", payload)["job"]
    for _ in range(20):
        current = service.handle("get_job", {"project_root": str(project_root), "job_id": job["id"]})["job"]
        if current["state"] == "failed":
            break
        time.sleep(0.02)
    assert current["state"] == "failed"
    assert current["error_code"] == "MODEL_LOAD_FAILED"


def test_start_analysis_rejects_second_heavy_job(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "测试项目", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    store.save_roi(video["id"], {"x1": 10, "y1": 20, "x2": 100, "y2": 120})
    model = tmp_path / "model.pt"
    model.write_bytes(b"test")
    started = threading.Event()
    release = threading.Event()

    def blocked_run(_payload, _job_id):
        started.set()
        release.wait(timeout=2)

    service._run_analysis = blocked_run
    payload = {
        "project_root": str(project_root),
        "video_id": video["id"],
        "model_path": str(model),
    }
    service.handle("start_analysis", payload)
    assert started.wait(timeout=1)
    with pytest.raises(ProtocolError, match="有其他分析或导出正在跑"):
        service.handle("start_analysis", payload)
    release.set()
    for thread in list(service._job_threads.values()):
        thread.join(timeout=1)


def test_cancel_job_persists_cancelled_state(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "测试项目", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    store.save_roi(video["id"], {"x1": 10, "y1": 20, "x2": 100, "y2": 120})
    job = service._create_analysis_job({
        "project_root": str(project_root), "video_id": video["id"],
    })["job"]
    cancelled = service.handle("cancel_job", {
        "project_root": str(project_root), "job_id": job["id"],
    })["job"]
    assert cancelled["state"] == "cancelled"
    assert cancelled["error_code"] == "JOB_CANCELLED"


def test_terminal_job_state_cannot_be_overwritten_by_late_progress(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "终态保护", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    project = store.project()
    assert project is not None
    job = store.create_job(project["id"], None, "analysis")
    store.update_job(job["id"], state="completed", stage="persist_candidates", progress=1.0)

    late = store.update_job(job["id"], state="running", stage="coarse_scan", progress=0.4)

    assert late["state"] == "completed"
    assert late["stage"] == "persist_candidates"
    assert late["progress"] == 1.0


def test_cancel_live_job_reports_cancelling_until_worker_stops(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "测试项目", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    project = store.project()
    assert project is not None
    job = store.create_job(project["id"], None, "analysis")
    service._job_cancel_events[job["id"]] = threading.Event()

    cancelling = service.handle("cancel_job", {
        "project_root": str(project_root), "job_id": job["id"],
    })["job"]

    assert cancelling["state"] == "queued"
    assert cancelling["stage"] == "cancelling"
    assert service._job_cancel_events[job["id"]].is_set()


def test_unexpected_analysis_error_is_persisted_as_failed(tmp_path: Path, monkeypatch):
    project_root = tmp_path / "project"
    service = EngineService()
    monkeypatch.setattr(service, "_ensure_detector_ready", lambda *args, **kwargs: None)
    service.handle("create_project", {"name": "测试项目", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    source = tmp_path / "source.mp4"
    source.write_bytes(b"fixture")
    video = store.link_video({
        "source_path": str(source),
        "source_size_bytes": source.stat().st_size,
        "source_mtime_ns": source.stat().st_mtime_ns,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    store.save_roi(video["id"], {"x1": 10, "y1": 20, "x2": 100, "y2": 120})
    model = tmp_path / "model.pt"
    model.write_bytes(b"test")

    def fail_pipeline(*_args, **_kwargs):
        raise RuntimeError("unexpected pipeline failure")

    monkeypatch.setattr("engine.python.basketball_engine.service.run_pipeline", fail_pipeline)
    payload = {
        "project_root": str(project_root),
        "video_id": video["id"],
        "model_path": str(model),
    }
    job = service.handle("start_analysis", payload)["job"]
    for _ in range(50):
        current = service.handle("get_job", {"project_root": str(project_root), "job_id": job["id"]})["job"]
        if current["state"] == "failed":
            break
        time.sleep(0.02)
    assert current["state"] == "failed"
    assert current["error_code"] == "ANALYSIS_FAILED"
    assert "unexpected pipeline failure" in current["error_message"]


def _analysis_fixture(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service._ensure_detector_ready = lambda *args, **kwargs: None
    service.handle("create_project", {"name": "分析闭环", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    source = tmp_path / "source.mp4"
    source.write_bytes(b"fixture")
    video = store.link_video({
        "source_path": str(source),
        "source_size_bytes": source.stat().st_size,
        "source_mtime_ns": source.stat().st_mtime_ns,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    roi = store.save_roi(video["id"], {"x1": 10, "y1": 20, "x2": 100, "y2": 120})
    old = {
        "id": "old-analysis-candidate",
        "video_id": video["id"],
        "roi_id": roi["id"],
        "event_time_ms": 1_000,
        "default_start_ms": 0,
        "default_end_ms": 4_000,
        "review_start_ms": 0,
        "review_end_ms": 4_000,
        "detector_version": "test",
        "evidence_json": "{}",
    }
    store.replace_candidates(video["id"], [old])
    store.review_candidate(old["id"], "goal", "已确认")
    model = tmp_path / "model.pt"
    model.write_bytes(b"model")
    return service, store, video, model


def test_fast_analysis_uses_coarse_candidates_and_persists_timing_checkpoint(
    tmp_path: Path,
    monkeypatch,
):
    service, store, video, model = _analysis_fixture(tmp_path)
    captured = {}

    def fake_build(**kwargs):
        captured.update(kwargs)
        return [["fake", "proxy"], ["fake", "scan"], ["fake", "candidates"]]

    def fake_run(commands, refined_output, *_args, **kwargs):
        assert len(commands) == 3
        assert len(kwargs["stage_outputs"]) == 3
        Path(captured["coarse_detections"]).parent.mkdir(parents=True, exist_ok=True)
        Path(captured["coarse_detections"]).write_text(
            json.dumps({"records": [{"detections": [{"name": "ball"}]}]}),
            encoding="utf-8",
        )
        Path(refined_output).write_text(
            json.dumps({"candidates": [{"time": 1.5, "score": 0.8}]}),
            encoding="utf-8",
        )
        return {
            "refined": {"candidates": [{"time": 1.5, "score": 0.8}]},
            "logs": [],
            "cache_hits": 2,
            "stage_timings_ms": {"prepare_proxy": 11, "coarse_scan": 22, "generate_candidates": 3},
        }

    monkeypatch.setattr("engine.python.basketball_engine.service.build_pipeline_commands", fake_build)
    monkeypatch.setattr("engine.python.basketball_engine.service.run_pipeline", fake_run)
    monkeypatch.setattr(
        service,
        "_prepare_candidate_previews",
        lambda **_: {"generated": 1, "reused": 0, "failed": 0},
    )
    job = service._create_analysis_job({
        "project_root": str(store.root),
        "video_id": video["id"],
        "model_path": str(model),
        "mode": "fast",
    })["job"]

    service._run_analysis(
        {
            "project_root": str(store.root),
            "video_id": video["id"],
            "model_path": str(model),
            "mode": "fast",
        },
        job["id"],
    )

    finished = store.get_job(job["id"])
    assert finished is not None
    assert finished["state"] == "completed"
    checkpoint = json.loads(finished["checkpoint_json"])
    assert checkpoint["mode"] == "fast"
    assert checkpoint["analysis_parameters"]["proxy_width"] == 640
    assert checkpoint["analysis_parameters"]["proxy_height"] == 480
    assert checkpoint["analysis_parameters"]["proxy_fps"] == 3.0
    assert checkpoint["cache_hits"] == 2
    assert checkpoint["total_elapsed_ms"] >= 0
    assert "prepare_review_previews" in checkpoint["stage_timings_ms"]
    assert "persist_candidates" in checkpoint["stage_timings_ms"]
    candidate = store.list_candidates(video["id"])[0]
    assert json.loads(candidate["evidence_json"])["analysis_source"] == "coarse"
    assert candidate["review_status"] == "goal"
    assert candidate["note"] == "已确认"


def test_analysis_failure_keeps_previous_candidates_and_records_elapsed_time(
    tmp_path: Path,
    monkeypatch,
):
    service, store, video, model = _analysis_fixture(tmp_path)

    def fail_pipeline(*_args, **_kwargs):
        raise RuntimeError("pipeline failed")

    monkeypatch.setattr("engine.python.basketball_engine.service.run_pipeline", fail_pipeline)
    job = service._create_analysis_job({
        "project_root": str(store.root),
        "video_id": video["id"],
        "model_path": str(model),
        "mode": "fast",
    })["job"]
    service._run_analysis(
        {
            "project_root": str(store.root),
            "video_id": video["id"],
            "model_path": str(model),
            "mode": "fast",
        },
        job["id"],
    )

    finished = store.get_job(job["id"])
    assert finished is not None
    assert finished["state"] == "failed"
    assert "pipeline failed" in finished["error_message"]
    checkpoint = json.loads(finished["checkpoint_json"])
    assert checkpoint["total_elapsed_ms"] >= 0
    candidates = store.list_candidates(video["id"])
    assert [candidate["id"] for candidate in candidates] == ["old-analysis-candidate"]
    assert candidates[0]["review_status"] == "goal"


def test_analysis_cancel_keeps_previous_candidates(tmp_path: Path, monkeypatch):
    service, store, video, model = _analysis_fixture(tmp_path)
    captured = {}

    def fake_build(**kwargs):
        captured.update(kwargs)
        return [["fake", "proxy"], ["fake", "scan"], ["fake", "candidates"]]

    def fake_run(_commands, refined_output, *_args, **kwargs):
        Path(captured["coarse_detections"]).parent.mkdir(parents=True, exist_ok=True)
        Path(captured["coarse_detections"]).write_text(
            json.dumps({"records": [{"detections": [{"name": "ball"}]}]}),
            encoding="utf-8",
        )
        Path(refined_output).write_text(
            json.dumps({"candidates": [{"time": 2.0, "score": 0.8}]}),
            encoding="utf-8",
        )
        return {"refined": {"candidates": [{"time": 2.0, "score": 0.8}]}, "logs": [], "stage_timings_ms": {}}

    monkeypatch.setattr("engine.python.basketball_engine.service.build_pipeline_commands", fake_build)
    monkeypatch.setattr("engine.python.basketball_engine.service.run_pipeline", fake_run)
    job = service._create_analysis_job({
        "project_root": str(store.root),
        "video_id": video["id"],
        "model_path": str(model),
        "mode": "fast",
    })["job"]
    cancel_event = threading.Event()
    service._job_cancel_events[job["id"]] = cancel_event
    monkeypatch.setattr(
        service,
        "_prepare_candidate_previews",
        lambda **_: (cancel_event.set() or {"generated": 0, "reused": 0, "failed": 0}),
    )

    service._run_analysis(
        {
            "project_root": str(store.root),
            "video_id": video["id"],
            "model_path": str(model),
            "mode": "fast",
        },
        job["id"],
    )

    finished = store.get_job(job["id"])
    assert finished is not None
    assert finished["state"] == "cancelled"
    candidates = store.list_candidates(video["id"])
    assert [candidate["id"] for candidate in candidates] == ["old-analysis-candidate"]


def test_engine_rejects_invalid_roi(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "测试项目", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    with pytest.raises(ProtocolError, match="ROI"):
        service.handle("save_roi", {
            "project_root": str(project_root), "video_id": video["id"],
            "x1": 100, "y1": 20, "x2": 10, "y2": 120,
        })


def test_engine_rejects_roi_that_only_contains_the_rim(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "检测区域校验", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })

    with pytest.raises(ProtocolError, match="ROI_TOO_SMALL"):
        service.handle("save_roi", {
            "project_root": str(project_root),
            "video_id": video["id"],
            "x1": 480,
            "y1": 315,
            "x2": 500,
            "y2": 335,
        })


def test_protocol_rejects_non_string_request_id():
    with pytest.raises(ProtocolError, match="request_id"):
        parse_request(json.dumps({
            "protocol_version": "1.0",
            "type": "request",
            "request_id": 123,
            "command": "hello",
            "payload": {},
        }))


def test_replace_candidates_preserves_existing_review_for_stable_id(tmp_path: Path):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "测试项目", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    row = {
        "id": "candidate-stable", "video_id": video["id"], "event_time_ms": 1000,
        "default_start_ms": 0, "default_end_ms": 4000,
        "review_start_ms": 0, "review_end_ms": 4000,
        "detector_version": "test", "score": 0.8, "confidence": "review",
        "evidence_json": "{}",
    }
    store.replace_candidates(video["id"], [row])
    store.review_candidate(row["id"], "goal", "确认")
    store.replace_candidates(video["id"], [row])
    candidate = store.list_candidates(video["id"])[0]
    assert candidate["review_status"] == "goal"
    assert candidate["note"] == "确认"


def test_analysis_mode_defaults_to_standard_and_is_persisted_per_project(tmp_path: Path):
    store = ProjectStore(tmp_path / "project")
    store.initialize()
    store.create_project("project-1", "模式测试")

    assert store.analysis_mode() == "standard"
    store.set_analysis_mode("fast")
    assert store.analysis_mode() == "fast"
    assert store.context()["analysis_mode"] == "fast"


def test_replace_candidates_inherits_review_from_nearby_event_and_shifts_manual_range(tmp_path: Path):
    store = ProjectStore(tmp_path / "project")
    store.initialize()
    store.create_project("project-1", "继承测试")
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 30_000,
        "width": 960,
        "height": 720,
    })
    old = {
        "id": "old-candidate", "video_id": video["id"], "roi_id": None,
        "event_time_ms": 10_000, "default_start_ms": 4_000,
        "default_end_ms": 13_000, "review_start_ms": 3_000,
        "review_end_ms": 14_000, "detector_version": "test",
        "evidence_json": "{}",
    }
    store.replace_candidates(video["id"], [old])
    store.review_candidate(old["id"], "goal", "手动确认", "made")
    store.set_candidate_player(old["id"], "player-1") if False else None

    previous_review = store.list_candidates(video["id"])[0]
    new = {
        **old,
        "id": "new-candidate",
        "event_time_ms": 11_000,
        "default_start_ms": 5_000,
        "default_end_ms": 14_000,
        "review_start_ms": 5_000,
        "review_end_ms": 14_000,
    }
    store.replace_candidates(video["id"], [new])
    candidate = store.list_candidates(video["id"])[0]

    assert candidate["review_status"] == "goal"
    assert candidate["review_reason"] == "made"
    assert candidate["note"] == "手动确认"
    assert candidate["review_start_ms"] == 4_000
    assert candidate["review_end_ms"] == 15_000
    assert candidate["reviewed_at"] == previous_review["reviewed_at"]
    assert candidate["review_duration_ms"] == previous_review["review_duration_ms"]


def test_replace_candidates_clamps_inherited_manual_range_to_video_duration(tmp_path: Path):
    store = ProjectStore(tmp_path / "project")
    store.initialize()
    store.create_project("project-1", "边界继承测试")
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 10_000,
        "width": 960,
        "height": 720,
    })
    old = {
        "id": "old-boundary", "video_id": video["id"], "roi_id": None,
        "event_time_ms": 8_500, "default_start_ms": 6_000,
        "default_end_ms": 9_500, "review_start_ms": 8_000,
        "review_end_ms": 9_900, "detector_version": "test",
        "evidence_json": "{}",
    }
    store.replace_candidates(video["id"], [old])
    store.review_candidate(old["id"], "goal")

    new = {
        **old,
        "id": "new-boundary",
        "event_time_ms": 9_500,
        "default_start_ms": 7_000,
        "default_end_ms": 10_000,
        "review_start_ms": 7_000,
        "review_end_ms": 10_000,
    }
    store.replace_candidates(video["id"], [new])
    candidate = store.list_candidates(video["id"])[0]

    assert candidate["review_status"] == "goal"
    assert candidate["review_start_ms"] == 9_000
    assert candidate["review_end_ms"] == 10_000


def test_replace_candidates_does_not_reuse_exact_match_review_for_nearby_candidate(tmp_path: Path):
    store = ProjectStore(tmp_path / "project")
    store.initialize()
    store.create_project("project-1", "继承唯一性测试")
    video = store.link_video({
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
    })
    old = {
        "id": "exact-old", "video_id": video["id"], "roi_id": None,
        "event_time_ms": 5_000, "default_start_ms": 4_000,
        "default_end_ms": 6_000, "review_start_ms": 4_000,
        "review_end_ms": 6_000, "detector_version": "test",
        "evidence_json": "{}",
    }
    store.replace_candidates(video["id"], [old])
    store.review_candidate(old["id"], "goal")

    exact = {**old}
    nearby = {
        **old,
        "id": "nearby-new",
        "event_time_ms": 5_500,
    }
    store.replace_candidates(video["id"], [exact, nearby])
    candidates = {item["id"]: item for item in store.list_candidates(video["id"])}

    assert candidates["exact-old"]["review_status"] == "goal"
    assert candidates["nearby-new"]["review_status"] == "pending"


def test_list_candidates_returns_original_video_for_review(tmp_path: Path):
    project_root = tmp_path / "project"
    source = tmp_path / "source.mp4"
    subprocess.run(
        [
            "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
            "-f", "lavfi", "-i", "testsrc=size=320x240:rate=10",
            "-t", "1", "-pix_fmt", "yuv420p", str(source),
        ],
        check=True,
    )
    service = EngineService()
    service.handle("create_project", {"name": "原视频审核", "root_path": str(project_root)})
    video = service.handle("link_video", {
        "project_root": str(project_root), "video_path": str(source),
    })["video"]

    result = service.handle("list_candidates", {
        "project_root": str(project_root), "video_id": video["id"],
    })

    assert result["review_video_path"] == str(source.resolve())


def test_list_candidates_without_video_id_uses_single_project_video(tmp_path: Path):
    project_root = tmp_path / "project"
    source = tmp_path / "source.mp4"
    service = EngineService()
    service.handle("create_project", {"name": "单段审核源", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    store.link_video({
        "source_path": str(source),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 960,
        "height": 720,
    })

    result = service.handle("list_candidates", {"project_root": str(project_root)})

    assert result["review_video_path"] == str(source.resolve())


def test_list_candidates_without_video_id_omits_review_source_for_multi_video(
    tmp_path: Path,
):
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "多段审核源", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    for index in range(2):
        store.link_video({
            "source_path": str(tmp_path / f"source-{index}.mp4"),
            "source_size_bytes": 1,
            "source_mtime_ns": 1,
            "duration_ms": 20_000,
            "width": 960,
            "height": 720,
        })

    result = service.handle("list_candidates", {"project_root": str(project_root)})

    assert result["review_video_path"] is None


def test_start_export_uses_only_goal_reviews(tmp_path: Path):
    source = tmp_path / "source.mp4"
    subprocess.run(
        [
            "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
            "-f", "lavfi", "-i", "testsrc=size=320x240:rate=10",
            "-t", "2", "-pix_fmt", "yuv420p", str(source),
        ],
        check=True,
    )
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "测试项目", "root_path": str(project_root)})
    video = service.handle("link_video", {"project_root": str(project_root), "video_path": str(source)})["video"]
    store = ProjectStore(project_root)
    rows = [
        {
            "id": "goal-1", "video_id": video["id"], "event_time_ms": 1000,
            "default_start_ms": 0, "default_end_ms": 1500,
            "review_start_ms": 0, "review_end_ms": 1500,
            "detector_version": "test", "score": 0.9, "confidence": "high",
            "evidence_json": "{}",
        },
        {
            "id": "excluded-1", "video_id": video["id"], "event_time_ms": 1700,
            "default_start_ms": 1000, "default_end_ms": 2000,
            "review_start_ms": 1000, "review_end_ms": 2000,
            "detector_version": "test", "score": 0.3, "confidence": "review",
            "evidence_json": "{}",
        },
    ]
    store.replace_candidates(video["id"], rows)
    service.handle("review_candidate", {"project_root": str(project_root), "candidate_id": "goal-1", "status": "goal"})
    service.handle("review_candidate", {"project_root": str(project_root), "candidate_id": "excluded-1", "status": "excluded"})

    started = service.handle("start_export", {
        "project_root": str(project_root),
        "video_id": video["id"],
        "mode": "separate",
        "output_dir": str(tmp_path / "exports"),
    })
    service._job_threads[started["job"]["id"]].join(timeout=10)
    job = store.get_job(started["job"]["id"])
    project = store.project()
    exports = store.list_exports(project["id"]) if project else []

    assert job is not None
    assert job["state"] == "completed"
    assert exports[0]["candidate_count"] == 1
    assert len(exports[0]["metadata"]["files"]) == 1
    assert Path(exports[0]["metadata"]["files"][0]).is_file()


def test_start_export_includes_unreviewed_candidates_by_default(tmp_path: Path):
    source = tmp_path / "source.mp4"
    subprocess.run(
        [
            "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
            "-f", "lavfi", "-i", "testsrc=size=320x240:rate=10",
            "-t", "2", "-pix_fmt", "yuv420p", str(source),
        ],
        check=True,
    )
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "默认采纳", "root_path": str(project_root)})
    video = service.handle("link_video", {"project_root": str(project_root), "video_path": str(source)})["video"]
    store = ProjectStore(project_root)
    rows = [
        {
            "id": "included-1", "video_id": video["id"], "event_time_ms": 500,
            "default_start_ms": 0, "default_end_ms": 900,
            "review_start_ms": 0, "review_end_ms": 900,
            "detector_version": "test", "score": 0.9, "confidence": "high",
            "evidence_json": "{}",
        },
        {
            "id": "excluded-1", "video_id": video["id"], "event_time_ms": 1200,
            "default_start_ms": 700, "default_end_ms": 1800,
            "review_start_ms": 700, "review_end_ms": 1800,
            "detector_version": "test", "score": 0.3, "confidence": "review",
            "evidence_json": "{}",
        },
    ]
    store.replace_candidates(video["id"], rows)
    service.handle("review_candidate", {
        "project_root": str(project_root),
        "candidate_id": "excluded-1",
        "status": "excluded",
    })

    started = service.handle("start_export", {
        "project_root": str(project_root),
        "video_id": video["id"],
        "mode": "separate",
        "output_dir": str(tmp_path / "exports"),
    })
    service._job_threads[started["job"]["id"]].join(timeout=10)
    job = store.get_job(started["job"]["id"])
    project = store.project()
    exports = store.list_exports(project["id"]) if project else []

    assert job is not None
    assert job["state"] == "completed"
    assert exports[0]["candidate_count"] == 1
    assert Path(exports[0]["metadata"]["files"][0]).is_file()


def test_coarse_overlay_uses_nearest_ball_independent_of_detection_order():
    match = {
        "time": 10.0,
        "above": {"time": 9.9, "x": 100.0, "y": 50.0},
        "below": {"time": 10.2, "x": 115.0, "y": 100.0},
    }
    rim = {"center_x": 110.0, "rim_y": 80.0, "width": 40.0, "height": 20.0}
    records = [
        {
            "time": 10.0,
            "detections": [
                {"name": "ball", "center": [190.0, 55.0]},
                {"name": "ball", "center": [105.0, 55.0]},
            ],
        },
        {
            "time": 10.1,
            "detections": [{"name": "ball", "center": [110.0, 75.0]}],
        },
    ]

    far_first = EngineService._coarse_overlay(match, rim, 1.0, records)
    records[0]["detections"].reverse()
    near_first = EngineService._coarse_overlay(match, rim, 1.0, records)

    assert far_first["trajectory"] == near_first["trajectory"]
    assert far_first["trajectory"][1]["x"] == 105.0


def test_rim_check_policy_has_a_new_consistent_algorithm_version():
    assert ANALYSIS_ALGORITHM_VERSION == "python-v2.20-rim-crossing-event-dedupe"
    assert refine_dynamic_candidates.ALGORITHM_VERSION == ANALYSIS_ALGORITHM_VERSION


def test_coarse_overlay_rejects_incomplete_crossing_points():
    overlay = EngineService._coarse_overlay(
        {
            "time": 10.0,
            "above": {"time": 9.9, "y": 50.0},
            "below": {"time": 10.2, "x": 115.0, "y": 100.0},
        },
        {"center_x": 110.0, "rim_y": 80.0, "width": 40.0, "height": 20.0},
        1.0,
        [],
    )

    assert overlay is None


def _standard_rim_check_fakes(captured, rim_calls):
    from .test_rim_check import RIM, fall

    def fake_build(**kwargs):
        captured.update(kwargs)
        return [["fake", "proxy"], ["fake", "scan"], ["fake", "candidates"], ["fake", "refine"]]

    def fake_run(commands, refined_output, *_args, **kwargs):
        if kwargs.get("stage_names") == ("verify_rim_crossing",):
            rim_calls.append(commands[0])
            command = commands[0]
            inputs = json.loads(
                Path(command[command.index("--candidates") + 1]).read_text(encoding="utf-8")
            )["candidates"]
            # 5s: passes outside the rim; 10s: hidden by the net.
            frames = {5.0: fall(x_start=1.2, x_end=0.9), 10.0: fall(hidden={6, 7})}
            output = {"results": [
                {"status": "made", "frames": frames[item["time"]]} for item in inputs
            ]}
            Path(refined_output).write_text(json.dumps(output), encoding="utf-8")
            return {"refined": output, "logs": ["rim check"], "stage_timings_ms": {}}
        assert kwargs["stage_ranges"][-1] == (0.40, 0.80)
        Path(captured["coarse_detections"]).parent.mkdir(parents=True, exist_ok=True)
        Path(captured["coarse_detections"]).write_text(
            json.dumps({"records": [{"detections": [{"name": "ball"}]}]}),
            encoding="utf-8",
        )
        Path(captured["coarse_candidates"]).write_text(json.dumps({"candidates": []}), encoding="utf-8")
        refined = {"results": [{"refined": [
            {"time": time_s, "score": 0.8, "verdict": "ambiguous", "overlay": {"rim": RIM}}
            for time_s in (5.0, 10.0)
        ]}]}
        Path(refined_output).write_text(json.dumps(refined), encoding="utf-8")
        return {"refined": refined, "logs": [], "cache_hits": 0, "stage_timings_ms": {}}

    return fake_build, fake_run


def _run_standard_analysis(service, store, video, model):
    payload = {
        "project_root": str(store.root),
        "video_id": video["id"],
        "model_path": str(model),
        "mode": "standard",
    }
    job = service._create_analysis_job(payload)["job"]
    service._run_analysis(payload, job["id"])
    finished = store.get_job(job["id"])
    assert finished["state"] == "completed", finished["error_message"]
    return (
        json.loads(finished["checkpoint_json"]),
        {candidate["event_time_ms"]: candidate for candidate in store.list_candidates(video["id"])},
    )


def test_below_only_rim_evidence_keeps_coarse_candidate_low_and_pending(tmp_path, monkeypatch):
    from .test_rim_check import RIM, fall

    service, store, video, model = _analysis_fixture(tmp_path)

    def run(commands, output, *_args, **kwargs):
        if kwargs.get("stage_names") == ("verify_rim_crossing",):
            command = commands[0]
            inputs = json.loads(Path(command[command.index("--candidates") + 1]).read_text())["candidates"]
            frames = {
                5.0: fall(x_start=1.2, x_end=.9),
                10.0: fall(hidden={6, 7}),
                # L386's 19.05s failure shape: only a falling track below the rim.
                19.05: fall()[8:],
            }
            result = {"results": [{"frames": frames[item["time"]]} for item in inputs]}
        else:
            scan = Path(commands[1][commands[1].index("--output") + 1])
            coarse = Path(commands[2][commands[2].index("--output") + 1])
            scan.parent.mkdir(parents=True, exist_ok=True)
            scan.write_text(json.dumps({"records": []}), encoding="utf-8")
            coarse.write_text(json.dumps({"rim": RIM, "candidates": [{
                "time": 19.05, "rim": RIM,
                "above": {"time": 18.9, "x": 500, "y": 280, "confidence": .99},
                "below": {"time": 19.2, "x": 500, "y": 350, "confidence": .99},
            }]}), encoding="utf-8")
            result = {"results": [{"refined": [
                {"time": t, "score": .9, "confidence": "high", "overlay": {"rim": RIM}}
                for t in (5.0, 10.0)
            ]}]}
        Path(output).write_text(json.dumps(result), encoding="utf-8")
        return {"refined": result, "logs": [], "stage_timings_ms": {}}

    monkeypatch.setattr("engine.python.basketball_engine.service.run_pipeline", run)
    monkeypatch.setattr(service, "_prepare_candidate_previews", lambda **_: {"generated": 0})
    _, candidates = _run_standard_analysis(service, store, video, model)

    unknown = candidates[19050]
    evidence = json.loads(unknown["evidence_json"])
    assert unknown["confidence"] == "low" and unknown["score"] == 0
    assert unknown["review_status"] == "pending" and unknown["selection_status"] == "pending"
    assert evidence["confidence_reason"] == "rim_check_insufficient_evidence"
    assert evidence["rim_check"]["reason"] == "no_crossing"
    assert evidence["rim_check"]["ball_approached"] is False
    assert candidates[5000]["review_status"] == "excluded"
    assert candidates[5000]["review_reason"] == "auto_rim_check"
    assert candidates[10000]["confidence"] == "high"

    # Reanalysis must not undo a human exclusion just because evidence is uncertain.
    store.review_candidate(unknown["id"], "excluded", reason="rim_out")
    _, candidates = _run_standard_analysis(service, store, video, model)
    assert candidates[19050]["review_status"] == "excluded"
    assert candidates[19050]["review_reason"] == "rim_out"


@pytest.mark.parametrize("confirmed", [False, True])
def test_rim_band_seed_fallback_requires_confirmation_for_high_confidence(
    tmp_path: Path, monkeypatch, confirmed,
):
    import generate_candidates

    service, store, video, model = _analysis_fixture(tmp_path)

    def detection(name, x, y, confidence):
        return {
            "name": name, "center": [x, y], "confidence": confidence,
            "xyxy": [x - 10, y - 5, x + 10, y + 5],
        }

    # A high-confidence single sighting and a real, separate crossing.
    records = [
        {"time": t, "detections": [
            detection("hoop", 50, 70, .9), detection("ball", 50, y, conf),
        ]}
        for t, y, conf in [(7.0, 50, .99), (14.0, 40, .8), (14.5, 100, .8)]
    ]

    def run(commands, refined_output, *_args, **_kwargs):
        # Exercise the real standard-mode flag and candidate generator,
        # rather than injecting an already-normalized seed into the store.
        command = commands[2]
        assert "--rim-band-seeds" in command
        detections = Path(commands[1][commands[1].index("--output") + 1])
        detections.parent.mkdir(parents=True, exist_ok=True)
        detections.write_text(json.dumps({
            "video": str(tmp_path / "source.mp4"), "model": str(model),
            "records": records,
        }), encoding="utf-8")
        with monkeypatch.context() as args:
            args.setattr(sys, "argv", command[1:])
            generate_candidates.main(generate_candidates.parse_args())
        coarse = json.loads(Path(command[command.index("--output") + 1]).read_text())
        assert len(coarse["candidates"]) == 2
        assert sum(item.get("seed") == "rim_band_sighting"
                   for item in coarse["candidates"]) == 1
        refined = {"results": [{"refined": ([{
            "time": 7.0, "score": .95, "confidence": "high", "verdict": "made",
        }] if confirmed else [])}]}
        Path(refined_output).write_text(json.dumps(refined), encoding="utf-8")
        return {"refined": refined, "logs": [], "stage_timings_ms": {}}

    monkeypatch.setattr("engine.python.basketball_engine.service.run_pipeline", run)
    monkeypatch.setattr(service, "_verify_rim_crossings", lambda **_: None)
    monkeypatch.setattr(service, "_prepare_candidate_previews", lambda **_: {"generated": 0})

    _, candidates = _run_standard_analysis(service, store, video, model)

    assert len(candidates) == 2
    seed = candidates[7000]
    evidence = json.loads(seed["evidence_json"])
    if confirmed:
        assert seed["confidence"] == "high"
        assert seed["score"] == .95
        assert "fallback_reason" not in evidence
    else:
        assert seed["confidence"] == "low"
        assert seed["score"] == 0.0
        assert evidence["fallback_reason"] == "unconfirmed_rim_band_sighting"
        assert evidence["coarse_detection_confidence"] == .99
    assert seed["review_status"] == "pending"
    assert seed["selection_status"] == "pending"
    crossing = next(item for time_ms, item in candidates.items() if time_ms != 7000)
    assert crossing["confidence"] == "high"
    assert crossing["score"] == .8
    assert "fallback_reason" not in json.loads(crossing["evidence_json"])


def test_separate_below_then_above_seeds_reach_rim_review_independently(tmp_path, monkeypatch):
    import generate_candidates
    from .test_rim_check import ball

    service, store, video, model = _analysis_fixture(tmp_path)
    records = [{"time": t, "detections": [
        {"name": "hoop", "center": [500, 300], "confidence": .9, "xyxy": [475, 290, 525, 310]},
        {"name": "ball", "center": [x, y], "confidence": confidence, "xyxy": [x-5, y-5, x+5, y+5]},
    ]} for t, x, y, confidence in [(19.2, 500, 325, .7), (20.0, 530, 270, .9)]]

    def run(commands, output, *_args, **kwargs):
        if kwargs.get("stage_names") == ("verify_rim_crossing",):
            command = commands[0]
            inputs = json.loads(Path(command[command.index("--candidates")+1]).read_text())["candidates"]
            assert [item["time"] for item in inputs] == [19.2, 20.0]
            result = {"results": [{"frames": [
                [ball(0.0 if item["time"] == 19.2 else 1.2, y, rim=item["rim"])]
                for y in ([.5, .75, 1.0, 1.25] if item["time"] == 19.2
                          else [-1.5 + step * .25 for step in range(16)])
            ]} for item in inputs]}
        else:
            command = commands[2]
            detections = Path(commands[1][commands[1].index("--output")+1])
            detections.parent.mkdir(parents=True, exist_ok=True)
            detections.write_text(json.dumps({"video": "source.mp4", "model": str(model), "records": records}))
            with monkeypatch.context() as args:
                args.setattr(sys, "argv", command[1:])
                generate_candidates.main(generate_candidates.parse_args())
            coarse = json.loads(Path(command[command.index("--output")+1]).read_text())
            result = {"results": [{
                "coarse": candidate, "refined": [],
                "rim_local": {"center_x": 500, "rim_y": 300, "width": 50, "height": 20},
                "fallback_trajectory": [{"time": candidate["time"] + dt, "x": 500, "y": 325 + dt*30}
                                        for dt in (0, .1, .2)],
            } for candidate in coarse["candidates"]]}
        Path(output).write_text(json.dumps(result))
        return {"refined": result, "logs": [], "stage_timings_ms": {}}

    monkeypatch.setattr("engine.python.basketball_engine.service.run_pipeline", run)
    monkeypatch.setattr(service, "_prepare_candidate_previews", lambda **_: {"generated": 0})
    _, candidates = _run_standard_analysis(service, store, video, model)
    assert set(candidates) == {19200, 20000}
    assert candidates[19200]["review_status"] == "pending"
    assert candidates[19200]["confidence"] == "low" and candidates[19200]["score"] == 0
    assert candidates[20000]["review_status"] == "excluded"
    for time_ms in (19200, 20000):
        evidence = json.loads(candidates[time_ms]["evidence_json"])
        assert evidence["overlay"]["trajectory"][0]["time"] == time_ms / 1000


def test_standard_analysis_auto_excludes_candidates_that_fail_the_rim_check(
    tmp_path: Path,
    monkeypatch,
):
    service, store, video, model = _analysis_fixture(tmp_path)
    captured, rim_calls = {}, []
    fake_build, fake_run = _standard_rim_check_fakes(captured, rim_calls)
    monkeypatch.setattr("engine.python.basketball_engine.service.build_pipeline_commands", fake_build)
    monkeypatch.setattr("engine.python.basketball_engine.service.run_pipeline", fake_run)
    monkeypatch.setattr(service, "_prepare_candidate_previews", lambda **_: {"generated": 0})

    checkpoint, candidates = _run_standard_analysis(service, store, video, model)

    outside, make = candidates[5_000], candidates[10_000]
    assert outside["review_status"] == "excluded"
    assert outside["review_reason"] == "auto_rim_check"
    assert json.loads(outside["evidence_json"])["rim_check"]["reason"] == "off_center"
    assert make["review_status"] == "pending"
    assert json.loads(make["evidence_json"])["rim_check"]["status"] == "made"
    assert "verify_rim_crossing" in checkpoint["stage_timings_ms"]
    assert len(rim_calls) == 1


def test_reanalysis_reuses_rim_check_and_keeps_human_reviews(tmp_path: Path, monkeypatch):
    service, store, video, model = _analysis_fixture(tmp_path)
    captured, rim_calls = {}, []
    fake_build, fake_run = _standard_rim_check_fakes(captured, rim_calls)
    monkeypatch.setattr("engine.python.basketball_engine.service.build_pipeline_commands", fake_build)
    monkeypatch.setattr("engine.python.basketball_engine.service.run_pipeline", fake_run)
    monkeypatch.setattr(service, "_prepare_candidate_previews", lambda **_: {"generated": 0})
    _, candidates = _run_standard_analysis(service, store, video, model)
    # The user restores the auto-excluded clip and rejects the other one.
    store.review_candidate(candidates[5_000]["id"], "goal")
    store.review_candidate(candidates[10_000]["id"], "excluded", reason="rim_out")

    checkpoint, candidates = _run_standard_analysis(service, store, video, model)

    assert len(rim_calls) == 1
    assert candidates[5_000]["review_status"] == "goal"
    assert candidates[5_000]["review_reason"] is None
    assert candidates[10_000]["review_status"] == "excluded"
    assert candidates[10_000]["review_reason"] == "rim_out"


def test_failed_rim_check_keeps_candidates_for_manual_review(tmp_path: Path, monkeypatch):
    service, store, video, model = _analysis_fixture(tmp_path)
    captured, rim_calls = {}, []
    fake_build, fake_run = _standard_rim_check_fakes(captured, rim_calls)

    def failing_run(commands, refined_output, *args, **kwargs):
        if kwargs.get("stage_names") == ("verify_rim_crossing",):
            raise RuntimeError("verify_rim_crossing.py 执行失败")
        return fake_run(commands, refined_output, *args, **kwargs)

    monkeypatch.setattr("engine.python.basketball_engine.service.build_pipeline_commands", fake_build)
    monkeypatch.setattr("engine.python.basketball_engine.service.run_pipeline", failing_run)
    monkeypatch.setattr(service, "_prepare_candidate_previews", lambda **_: {"generated": 0})

    checkpoint, candidates = _run_standard_analysis(service, store, video, model)

    assert {candidate["review_status"] for candidate in candidates.values()} == {"pending"}
    assert json.loads(candidates[5_000]["evidence_json"])["rim_check"]["reason"] == "check_failed"
    assert any("verify_rim_crossing" in line for line in checkpoint["logs"])


def test_replace_candidates_refreshes_untouched_auto_exclusions(tmp_path: Path):
    store = ProjectStore(tmp_path / "project")
    store.initialize()
    store.create_project("project-1", "自动复核")
    video = store.link_video({
        "id": "video-1",
        "source_path": str(tmp_path / "source.mp4"),
        "source_size_bytes": 1,
        "source_mtime_ns": 1,
        "duration_ms": 20_000,
        "width": 1280,
        "height": 720,
    })
    row = {
        "id": "auto-candidate", "video_id": video["id"], "roi_id": None,
        "event_time_ms": 5_000, "default_start_ms": 0, "default_end_ms": 8_000,
        "review_start_ms": 0, "review_end_ms": 8_000, "detector_version": "test",
        "evidence_json": "{}",
        "auto_review_status": "excluded", "auto_review_reason": "auto_rim_check",
    }
    store.replace_candidates(video["id"], [row])
    assert store.list_candidates(video["id"])[0]["review_status"] == "excluded"
    # Editing the note keeps the automatic reason valid.
    store.review_candidate(row["id"], "excluded", note="看过", reason="auto_rim_check")

    store.replace_candidates(video["id"], [{**row, "auto_review_status": None, "auto_review_reason": None}])

    candidate = store.list_candidates(video["id"])[0]
    assert candidate["review_status"] == "pending"
    assert candidate["review_reason"] is None
    assert candidate["note"] == "看过"


def test_inference_device_reads_actual_backend_from_stage_outputs(tmp_path: Path):
    """checkpoint 要记录脚本实际用的后端，而不是请求里的 auto。"""
    coarse = tmp_path / "coarse.json"
    coarse.write_text(json.dumps({"device": "DML", "records": []}), encoding="utf-8")
    refined = tmp_path / "refined.json"
    refined.write_text(json.dumps({"device": "dml", "results": []}), encoding="utf-8")

    assert EngineService._inference_device(coarse, refined) == "dml"


def test_inference_device_reports_cpu_when_any_stage_fell_back(tmp_path: Path):
    coarse = tmp_path / "coarse.json"
    coarse.write_text(json.dumps({"device": "dml"}), encoding="utf-8")
    refined = tmp_path / "refined.json"
    refined.write_text(json.dumps({"device": "cpu"}), encoding="utf-8")

    assert EngineService._inference_device(coarse, refined) == "cpu"


def test_inference_device_ignores_missing_or_unreadable_outputs(tmp_path: Path):
    malformed = tmp_path / "bad.json"
    malformed.write_text("{not json", encoding="utf-8")

    # fast 模式没有 refined.json，坏文件也不能让分析收尾失败。
    assert EngineService._inference_device(tmp_path / "missing.json", malformed, None) is None


def test_inference_device_reads_actual_backend_from_stage_outputs(tmp_path: Path):
    """checkpoint 要记录脚本实际用的后端，而不是请求里的 auto。"""
    coarse = tmp_path / "coarse.json"
    coarse.write_text(json.dumps({"device": "DML", "records": []}), encoding="utf-8")
    refined = tmp_path / "refined.json"
    refined.write_text(json.dumps({"device": "dml", "results": []}), encoding="utf-8")

    assert EngineService._inference_device(coarse, refined) == "dml"


def test_inference_device_reports_cpu_when_any_stage_fell_back(tmp_path: Path):
    coarse = tmp_path / "coarse.json"
    coarse.write_text(json.dumps({"device": "dml"}), encoding="utf-8")
    refined = tmp_path / "refined.json"
    refined.write_text(json.dumps({"device": "cpu"}), encoding="utf-8")

    assert EngineService._inference_device(coarse, refined) == "cpu"


def test_inference_device_ignores_missing_or_unreadable_outputs(tmp_path: Path):
    malformed = tmp_path / "bad.json"
    malformed.write_text("{not json", encoding="utf-8")

    # fast 模式没有 refined.json，坏文件也不能让分析收尾失败。
    assert EngineService._inference_device(tmp_path / "missing.json", malformed, None) is None


def test_the_crop_scale_compat_switch_gets_its_own_analysis_stages(tmp_path: Path, monkeypatch):
    service, store, video, model = _analysis_fixture(tmp_path)
    captured, rim_calls = {}, []
    fake_build, fake_run = _standard_rim_check_fakes(captured, rim_calls)
    monkeypatch.setattr("engine.python.basketball_engine.service.build_pipeline_commands", fake_build)
    monkeypatch.setattr("engine.python.basketball_engine.service.run_pipeline", fake_run)
    monkeypatch.setattr(service, "_prepare_candidate_previews", lambda **_: {"generated": 0})

    def stage_dir():
        _run_standard_analysis(service, store, video, model)
        return Path(captured["coarse_detections"]).parent

    normal = stage_dir()
    assert stage_dir() == normal
    monkeypatch.setenv("BHE_CROP_SCALE_COMPAT", "1")
    assert stage_dir() != normal


def test_proxy_rejected_after_relink_same_path_and_legacy_metadata(tmp_path):
    service, root, video, source, proxy = _project_with_proxy(tmp_path, 1000, 7000)
    store = ProjectStore(root)
    assert service._latest_proxy_video(store, video['id']) is not None
    before = service._preview_path(store, video, 3000)
    source.write_bytes(source.read_bytes() + b'changed')
    service.relink_video({'project_root': str(root), 'video_id': video['id'], 'video_path': str(source)})
    updated = store.video(video['id'])
    assert service._latest_proxy_video(store, video['id']) is None
    assert service._preview_path(store, updated, 3000) != before
    job = store.create_job(store.project()['id'], video['id'], 'analysis')
    store.update_job(job['id'], state='completed', checkpoint={'proxy_video': str(proxy), 'analysis_parameters': {'analysis_start_ms': 1000, 'analysis_end_ms': 7000}})
    assert service._latest_proxy_video(store, video['id']) is None


@pytest.mark.parametrize('damage', ['garbage', 'wrong_size', 'wrong_duration'])
def test_invalid_proxy_falls_back_to_original(tmp_path, monkeypatch, damage):
    service, root, video, source, proxy = _project_with_proxy(tmp_path, 1000, 7000)
    if damage == 'garbage':
        proxy.write_bytes(b'nonempty garbage')
    else:
        size, duration = ('160x160', '6') if damage == 'wrong_size' else ('160x120', '2')
        subprocess.run(['ffmpeg','-y','-v','error','-f','lavfi','-i',f'testsrc=size={size}:rate=3',
                        '-t',duration,'-pix_fmt','yuv420p',str(proxy)],check=True)
    commands = _preview_commands(monkeypatch)
    result = service.extract_preview({'project_root':str(root), 'video_id':video['id'], 'time_ms':3000})
    assert Path(result['path']).stat().st_size > 0
    assert str(source) in commands[-1]


def test_proxy_extract_without_frame_retries_source(tmp_path, monkeypatch):
    service, root, video, source, proxy = _project_with_proxy(tmp_path, 1000, 7000)
    real_popen = subprocess.Popen
    def run(command, *args, **kwargs):
        if str(proxy.resolve()) in command and '-frames:v' in command:
            return real_popen([sys.executable, '-c', 'pass'], *args, **kwargs)
        return real_popen(command, *args, **kwargs)
    monkeypatch.setattr('basketball_engine.service.subprocess.Popen', run)
    result = service.extract_preview({'project_root':str(root), 'video_id':video['id'], 'time_ms':3000})
    assert Path(result['path']).stat().st_size > 0


def _stub_analysis_pipeline(monkeypatch, service):
    refined = {"candidates": [{"time": 1.5, "score": 0.8}]}

    def fake_build(**_kwargs):
        return [["fake", "proxy"], ["fake", "scan"], ["fake", "candidates"]]

    def fake_run(_commands, refined_output, *_args, **_kwargs):
        Path(refined_output).parent.mkdir(parents=True, exist_ok=True)
        Path(refined_output).write_text(json.dumps(refined), encoding="utf-8")
        return {"refined": refined, "logs": [], "cache_hits": 0, "stage_timings_ms": {}}

    monkeypatch.setattr("engine.python.basketball_engine.service.build_pipeline_commands", fake_build)
    monkeypatch.setattr("engine.python.basketball_engine.service.run_pipeline", fake_run)
    monkeypatch.setattr(
        service, "_prepare_candidate_previews", lambda **_: {"generated": 1, "reused": 0, "failed": 0}
    )


def test_cancel_during_persist_is_honoured_instead_of_completing(tmp_path: Path, monkeypatch):
    """收尾写库那一下点取消：不能再落成 completed，否则界面说「分析完成」并接着跑下一段。"""
    service, store, video, model = _analysis_fixture(tmp_path)
    _stub_analysis_pipeline(monkeypatch, service)
    entered, release = threading.Event(), threading.Event()
    original = ProjectStore.replace_candidates

    def slow_replace(self, video_id, rows, **kwargs):
        entered.set()
        assert release.wait(5)
        return original(self, video_id, rows, **kwargs)

    monkeypatch.setattr(ProjectStore, "replace_candidates", slow_replace)
    payload = {
        "project_root": str(store.root),
        "video_id": video["id"],
        "model_path": str(model),
        "mode": "fast",
    }
    ids_before = [row["id"] for row in store.list_candidates(video["id"])]
    job = service.handle("start_analysis", payload)["job"]
    worker = service._job_threads[job["id"]]
    try:
        assert entered.wait(5)
        cancelled = service.handle(
            "cancel_job", {"project_root": str(store.root), "job_id": job["id"]}
        )["job"]
        assert cancelled["stage"] == "cancelling"
    finally:
        release.set()
        worker.join(10)
    assert not worker.is_alive()
    finished = store.get_job(job["id"])
    assert finished["state"] == "cancelled"
    assert finished["error_code"] == "JOB_CANCELLED"
    # 候选写入与取消决定同一个提交点：取消了就整个回滚，不留新候选、也不替换掉旧审核记录。
    assert [row["id"] for row in store.list_candidates(video["id"])] == ids_before


def test_progress_write_keeps_the_cancelling_stage(tmp_path: Path):
    """取消后还在跑的进度写入不能把 cancelling 盖回普通阶段。"""
    _service, store, video, _model = _analysis_fixture(tmp_path)
    job = store.create_job(store.project()["id"], video["id"], "analysis")
    store.update_job(job["id"], state="running", stage="cancelling")
    updated = store.update_job(
        job["id"], state="running", stage="prepare_review_previews", progress=0.9
    )
    assert updated["stage"] == "cancelling"
    assert updated["progress"] == pytest.approx(0.9)


def _demote_analysis_checkpoints_to_legacy(store, video_id):
    """把已有分析任务的参数降级成 0.1.13 的格式：没有指纹，只有路径/尺寸/时间。"""
    project = store.project()
    jobs = store.list_jobs(
        project_id=project["id"], job_type="analysis", states=("completed",), video_id=video_id,
    )
    video = store.video(video_id)
    assert jobs
    for job in jobs:
        checkpoint = json.loads(job["checkpoint_json"])
        parameters = checkpoint["analysis_parameters"]
        parameters.pop("source_fingerprint", None)
        parameters.pop("source_rotation", None)
        parameters["source_size_bytes"] = video["source_size_bytes"]
        parameters["source_mtime_ns"] = video["source_mtime_ns"]
        with store.connect() as connection:
            connection.execute(
                "UPDATE jobs SET checkpoint_json = ? WHERE id = ?",
                (json.dumps(checkpoint), job["id"]),
            )


def test_legacy_proxy_is_reused_when_the_source_is_unchanged(tmp_path, monkeypatch):
    service, root, video, source, proxy = _project_with_proxy(tmp_path, 1000, 7000)
    store = ProjectStore(root)
    _demote_analysis_checkpoints_to_legacy(store, video["id"])

    assert service._latest_proxy_video(store, video["id"]) is not None
    commands = _preview_commands(monkeypatch)
    result = service.extract_preview({
        "project_root": str(root), "video_id": video["id"], "time_ms": 3000,
    })

    assert Path(result["path"]).stat().st_size > 0
    assert str(Path(proxy).resolve()) in commands[-1]


def test_legacy_proxy_is_not_reused_after_the_source_is_replaced_in_place(tmp_path, monkeypatch):
    service, root, video, source, proxy = _project_with_proxy(tmp_path, 1000, 7000)
    store = ProjectStore(root)
    _demote_analysis_checkpoints_to_legacy(store, video["id"])
    source.write_bytes(source.read_bytes() + b"changed")
    service.handle("relink_video", {
        "project_root": str(root), "video_id": video["id"], "video_path": str(source),
    })

    assert service._latest_proxy_video(store, video["id"]) is None
    commands = _preview_commands(monkeypatch)
    result = service.extract_preview({
        "project_root": str(root), "video_id": video["id"], "time_ms": 3000,
    })

    assert Path(result["path"]).stat().st_size > 0
    assert str(Path(source).resolve()) in commands[-1]


def test_legacy_proxy_without_recorded_size_or_mtime_is_not_reused(tmp_path):
    """老任务连尺寸/时间都没记下来时无法证明源没被换过，只能回原片。"""
    service, root, video, _source, _proxy = _project_with_proxy(tmp_path, 1000, 7000)
    store = ProjectStore(root)
    _demote_analysis_checkpoints_to_legacy(store, video["id"])
    project = store.project()
    jobs = store.list_jobs(
        project_id=project["id"], job_type="analysis", states=("completed",), video_id=video["id"],
    )
    for job in jobs:
        checkpoint = json.loads(job["checkpoint_json"])
        checkpoint["analysis_parameters"].pop("source_size_bytes", None)
        checkpoint["analysis_parameters"].pop("source_mtime_ns", None)
        with store.connect() as connection:
            connection.execute(
                "UPDATE jobs SET checkpoint_json = ? WHERE id = ?",
                (json.dumps(checkpoint), job["id"]),
            )

    assert service._latest_proxy_video(store, video["id"]) is None


def test_one_continuous_ball_track_is_not_split_into_two_fallbacks(tmp_path,monkeypatch):
    import copy
    import generate_candidates as gen
    import refine_dynamic_candidates as refine
    from engine.python.basketball_engine import service as sm
    service,store,video,model=_analysis_fixture(tmp_path)
    store.save_roi(video['id'],{'x1':0,'y1':0,'x2':960,'y2':720})
    store.replace_candidates(video['id'],[])
    # One continuously rising ball, no cut or second ball. Later descent is unobserved.
    records=[{'time':round(10.+i*.1,1),'detections':[
      {'name':'hoop','center':[500.,300.],'confidence':.9,'xyxy':[475.,290.,525.,310.]},
      {'name':'ball','center':[500.,325.-10*i],'confidence':.7+.025*i,'xyxy':[495.,320.-10*i,505.,330.-10*i]}
    ]}for i in range(8)]
    monkeypatch.setattr(refine,'load_yolo_model',lambda _:object())
    monkeypatch.setattr(refine,'select_device',lambda _:'cpu')
    monkeypatch.setattr(refine,'load_scan_window',lambda:lambda *a,**k:copy.deepcopy(records))
    captured=[]
    def run(commands,output,*args,**kwargs):
        if kwargs.get('stage_names')==('verify_rim_crossing',):
            command=commands[0];items=json.loads(Path(command[command.index('--candidates')+1]).read_text())['candidates']
            result={'results':[{'frames':[[copy.deepcopy(r['detections'][1])]for r in records]}for item in items]}
        else:
            scan=Path(commands[1][commands[1].index('--output')+1]);scan.parent.mkdir(parents=True,exist_ok=True)
            scan.write_text(json.dumps({'video':video['source_path'],'model':str(model),'records':records}))
            with monkeypatch.context()as p:
                p.setattr(sys,'argv',commands[2][1:]);gen.main(gen.parse_args())
                p.setattr(sys,'argv',commands[3][1:]);refine.main(refine.parse_args())
            result=json.loads(Path(output).read_text());captured.extend(result['results'])
            assert all(not item['refined'] for item in captured)
        Path(output).write_text(json.dumps(result));return {'refined':result,'logs':[],'stage_timings_ms':{}}
    monkeypatch.setattr(sm,'run_pipeline',run)
    monkeypatch.setattr(service,'_prepare_candidate_previews',lambda **k:{'generated':0})
    payload={'project_root':str(store.root),'video_id':video['id'],'model_path':str(model),'mode':'standard'}
    job=service._create_analysis_job(payload)['job'];service._run_analysis(payload,job['id'])
    final=store.get_job(job['id']);assert final['state']=='completed',final
    rows=store.list_candidates(video['id']);active=[r for r in rows if r['selection_status']!='excluded']
    trajectories=[item['fallback_trajectory']for item in captured]
    print(json.dumps({'times_ms':[r['event_time_ms']for r in rows],'active':len(active),'statuses':[r['review_status']for r in rows],'confidence':[r['confidence']for r in rows],'fallback_trajectories':trajectories}))
    assert len(trajectories)==2 and trajectories[0]==trajectories[1]
    assert rows[0]['event_time_ms']==10200
    assert len(active)==1,'One continuous ball track was retained twice as overlapping low fallback candidates'


def test_two_crossings_in_one_fallback_track_are_preserved(tmp_path, monkeypatch):
    import copy
    import generate_candidates as gen
    import refine_dynamic_candidates as refine
    from engine.python.basketball_engine import service as sm
    (service, store, video, model) = _analysis_fixture(tmp_path)
    store.save_roi(video['id'], {'x1': 0, 'y1': 0, 'x2': 960, 'y2': 720})
    store.replace_candidates(video['id'], [])

    def record(t, y, conf):
        return {'time': t, 'detections': [{'name': 'hoop', 'center': [500.0, 300.0], 'confidence': 0.9, 'xyxy': [475.0, 290.0, 525.0, 310.0]}, {'name': 'ball', 'center': [500.0, y], 'confidence': conf, 'xyxy': [495.0, y - 5, 505.0, y + 5]}]}
    coarse_records = [record(10.2, 340.0, 0.7), record(12.2, 280.0, 0.9)]
    records = [record(t, y, 0.09) for (t, y) in [(9.9, 280.0), (10.0, 300.0), (10.1, 320.0), (10.2, 340.0), (10.7, 370.0), (11.2, 340.0), (11.7, 310.0), (12.2, 280.0), (12.3, 300.0), (12.4, 320.0)]]
    assert [b['time'] for (a, b) in zip(records, records[1:]) if a['detections'][1]['center'][1] < 300 <= b['detections'][1]['center'][1]] == [10.0, 12.3]
    monkeypatch.setattr(refine, 'load_yolo_model', lambda _: object())
    monkeypatch.setattr(refine, 'select_device', lambda _: 'cpu')
    monkeypatch.setattr(refine, 'load_scan_window', lambda : lambda *a, **k: copy.deepcopy(records))
    captured = []

    def run(commands, output, *args, **kwargs):
        if kwargs.get('stage_names') == ('verify_rim_crossing',):
            command = commands[0]
            items = json.loads(Path(command[command.index('--candidates') + 1]).read_text())['candidates']
            result = {'results': [{'frames': []} for item in items]}
        else:
            scan = Path(commands[1][commands[1].index('--output') + 1])
            scan.parent.mkdir(parents=True, exist_ok=True)
            scan.write_text(json.dumps({'video': video['source_path'], 'model': str(model), 'records': coarse_records}))
            with monkeypatch.context() as p:
                p.setattr(sys, 'argv', commands[2][1:])
                gen.main(gen.parse_args())
                p.setattr(sys, 'argv', commands[3][1:])
                refine.main(refine.parse_args())
            result = json.loads(Path(output).read_text())
            captured.extend(result['results'])
            assert all((not item['refined'] for item in captured))
        Path(output).write_text(json.dumps(result))
        return {'refined': result, 'logs': [], 'stage_timings_ms': {}}
    monkeypatch.setattr(sm, 'run_pipeline', run)
    monkeypatch.setattr(service, '_prepare_candidate_previews', lambda **k: {'generated': 0})
    payload = {'project_root': str(store.root), 'video_id': video['id'], 'model_path': str(model), 'mode': 'standard', 'conf': 0.08}
    job = service._create_analysis_job(payload)['job']
    service._run_analysis(payload, job['id'])
    final = store.get_job(job['id'])
    assert final['state'] == 'completed', final
    rows = store.list_candidates(video['id'])
    active = [r for r in rows if r['selection_status'] != 'excluded']
    trajectories = [item['fallback_trajectory'] for item in captured]
    print(json.dumps({'policy': 'current', 'times_ms': [r['event_time_ms'] for r in rows], 'active': len(active), 'statuses': [r['review_status'] for r in rows], 'confidence': [r['confidence'] for r in rows], 'fallback_trajectories': trajectories}))
    if len(trajectories) == 2:
        assert trajectories[0] == trajectories[1]
    assert len(active) == 2, 'Two distinct downward crossings lost one review candidate'
    # Existing hoop-box plane calibration is 300 - 20 * .28 = 294.4px.
    assert [json.loads(row["evidence_json"])["overlay"]["crossing"]["time"] for row in rows] == [9.972, 12.272]
