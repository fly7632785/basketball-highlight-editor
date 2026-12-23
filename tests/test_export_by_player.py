import json
import shutil
import subprocess
from pathlib import Path

import pytest

from engine.python.basketball_engine.media_tools import resolve_media_tool
from engine.python.basketball_engine.protocol import ProtocolError
from engine.python.basketball_engine.service import EngineService
from engine.python.basketball_engine import shooters
from engine.python.basketball_engine.storage import ProjectStore


def _tools_or_skip() -> tuple[str, str]:
    ffmpeg, ffprobe = resolve_media_tool("ffmpeg"), resolve_media_tool("ffprobe")
    if not shutil.which(ffmpeg) or not shutil.which(ffprobe):
        pytest.skip("需要 ffmpeg/ffprobe")
    return ffmpeg, ffprobe


def _duration(ffprobe: str, path: Path) -> float:
    out = subprocess.run(
        [ffprobe, "-v", "error", "-show_entries", "format=duration", "-of", "json", str(path)],
        check=True, capture_output=True, text=True,
    ).stdout
    return float(json.loads(out)["format"]["duration"])


def _candidate(video_id: str, event_ms: int) -> dict:
    return {
        "id": f"c{event_ms}",
        "video_id": video_id,
        "event_time_ms": event_ms,
        "default_start_ms": event_ms - 500,
        "default_end_ms": event_ms + 500,
        "review_start_ms": event_ms - 500,
        "review_end_ms": event_ms + 500,
        "detector_version": "test",
        "score": 0.8,
        "confidence": "review",
        "evidence_json": "{}",
    }


@pytest.fixture()
def tagged_project(tmp_path: Path, monkeypatch):
    ffmpeg, ffprobe = _tools_or_skip()
    source = tmp_path / "game.mp4"
    subprocess.run(
        [
            ffmpeg, "-v", "error", "-y",
            "-f", "lavfi", "-i", "testsrc=size=320x240:rate=30",
            "-f", "lavfi", "-i", "sine=frequency=440",
            "-t", "8", "-c:v", "mpeg4", "-c:a", "aac", str(source),
        ],
        check=True,
    )
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "按标签", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(source),
        "source_size_bytes": source.stat().st_size,
        "source_mtime_ns": source.stat().st_mtime_ns,
        "duration_ms": 8000,
        "width": 320,
        "height": 240,
        "fps": 30.0,
        "video_codec": "mpeg4",
        "audio_codec": "aac",
    })
    store.replace_candidates(video["id"], [_candidate(video["id"], ms) for ms in (1000, 3000, 5000, 7000)])
    zhang = service.handle("create_player", {"project_root": str(project_root), "name": "张三"})["player"]["id"]
    li = service.handle("create_player", {"project_root": str(project_root), "name": "李四/队长"})["player"]["id"]
    store.set_candidate_player("c1000", zhang)
    store.set_candidate_player("c5000", zhang)
    store.set_candidate_player("c3000", li)
    monkeypatch.setattr(service, "_validated_source", lambda video: Path(video["source_path"]))
    monkeypatch.setattr(service, "_ensure_disk_space", lambda *_: None)
    return service, store, project_root, ffprobe, (zhang, li)


def test_each_selected_tag_becomes_its_own_merged_video(tmp_path: Path, tagged_project):
    service, store, project_root, ffprobe, (zhang, li) = tagged_project
    _, _, snapshot = service._export_candidate_snapshot(
        store, None, {"player_ids": [zhang, li], "include_unassigned": False},
    )
    out = tmp_path / "out"

    result = service._execute_export({
        "project_root": str(project_root),
        "mode": "merge_by_player",
        "candidate_snapshot": snapshot,
        "output_dir": str(out),
    })

    assert sorted(path.name for path in out.iterdir()) == ["张三.mp4", "李四_队长.mp4"]
    assert _duration(ffprobe, out / "张三.mp4") == pytest.approx(2.0, abs=0.3)
    assert _duration(ffprobe, out / "李四_队长.mp4") == pytest.approx(1.0, abs=0.3)
    assert result["export"]["mode"] == "merge_by_player"
    assert result["export"]["candidate_count"] == 3


def test_untagged_clips_get_their_own_video_only_when_included(tmp_path: Path, tagged_project):
    service, store, project_root, _, (zhang, _) = tagged_project
    _, _, snapshot = service._export_candidate_snapshot(
        store, None, {"player_ids": [zhang], "include_unassigned": True},
    )
    out = tmp_path / "out"

    service._execute_export({
        "project_root": str(project_root),
        "mode": "merge_by_player",
        "candidate_snapshot": snapshot,
        "output_dir": str(out),
    })

    assert sorted(path.name for path in out.iterdir()) == ["张三.mp4", "未标记.mp4"]


def test_skip_failed_group_keeps_delivered_path_reserved(tmp_path, tagged_project, monkeypatch):
    from engine.python.basketball_engine import service as module
    from tests.test_export_job_validation import wait_job

    service, store, project_root, ffprobe, _ = tagged_project
    collision = store.create_player("张三/")["id"]
    store.set_candidate_player("c7000", collision)
    encode = module.export_goal_clips
    attempted = []

    def fail_second(candidates, *args, **kwargs):
        attempted.append(candidates[0]["id"])
        if candidates[0]["id"] == "c3000":
            raise OSError("group failed")
        return encode(candidates, *args, **kwargs)

    monkeypatch.setattr(module, "export_goal_clips", fail_second)
    payload = {"project_root": str(project_root), "mode": "merge_by_player",
               "output_dir": str(tmp_path / "out"), "resumable": True}
    try:
        job_id = service.handle("start_export", payload)["job"]["id"]
        assert wait_job(store, job_id, timeout=30)["state"] == "failed"
        partial, = store.list_exports(store.project()["id"])
        first = Path(partial["output_path"])
        assert first.name == "张三.mp4"
        first.unlink()
        recovery = {"project_root": str(project_root), "job_id": job_id, "revision": 0, "skip": True}
        service.handle("resume_export", recovery)
        assert wait_job(store, job_id, timeout=30)["state"] == "completed"
        service.handle("resume_export", recovery)
        final, = store.list_exports(store.project()["id"])
        assert final["id"] == partial["id"]
        metadata = final["metadata"]
        assert (metadata["succeeded"], metadata["failed"], metadata["skipped"]) == (2, 0, 1)
        assert metadata["files"][0] == str(first)
        assert not first.exists()
        assert Path(metadata["files"][1]).name == "张三_2.mp4"
        assert _duration(ffprobe, Path(metadata["files"][1])) == pytest.approx(1, abs=.3)
        assert attempted == ["c1000", "c3000", "c7000"]
    finally:
        service.shutdown()


def test_overlap_is_merged_within_each_player_only(tmp_path, tagged_project):
    service, store, project_root, ffprobe, (zhang, li) = tagged_project
    store.update_clip_range('c1000', 0, 3000)
    store.update_clip_range('c5000', 2000, 5000)
    store.update_clip_range('c3000', 1000, 4000)
    _, _, snapshot = service._export_candidate_snapshot(
        store, None, {'player_ids': [zhang, li], 'include_unassigned': False},
    )
    result = service._execute_export({
        'project_root': str(project_root), 'mode': 'merge_by_player',
        'candidate_snapshot': snapshot, 'output_dir': str(tmp_path / 'out'),
    })
    assert result['export']['duration_ms'] == 8000
    assert _duration(ffprobe, tmp_path / 'out' / '张三.mp4') == pytest.approx(5, abs=0.15)
    assert _duration(ffprobe, tmp_path / 'out' / '李四_队长.mp4') == pytest.approx(3, abs=0.15)
    assert result['export']['metadata']['merged_overlap_count'] == 1
    assert store.list_exports(store.project()['id'])[0]['metadata']['merged_overlap_count'] == 1


@pytest.mark.parametrize('cancel', [False, True])
def test_per_player_failure_cleans_completed_groups(tmp_path, tagged_project, cancel):
    from engine.python.basketball_engine.adapters.analysis import PipelineCancelled

    service, store, _, _, _ = tagged_project
    source = store.list_videos()[0]['source_path']
    clips = [
        {'source_path': source, 'player_name': 'A', 'event_time_ms': 1000,
         'review_start_ms': 0, 'review_end_ms': 2000},
        {'source_path': source if cancel else str(tmp_path / 'missing.mp4'),
         'player_name': 'B', 'event_time_ms': 1000,
         'review_start_ms': 0, 'review_end_ms': 2000},
    ]
    cancelled = False

    def progress(stage, fraction):
        nonlocal cancelled
        if stage == 'merge_clips':
            cancelled = True

    out = tmp_path / 'out'
    with pytest.raises(PipelineCancelled if cancel else ProtocolError) as error:
        service._export_merged_per_player(
            store, clips, out, {Path(source)}, progress_callback=progress,
            cancel_check=(lambda: cancelled) if cancel else None,
        )
    if not cancel:
        assert error.value.code == 'EXPORT_FAILED'
        assert '无法合并' in error.value.message
    assert not list(out.glob('*.mp4'))
    assert not list((store.root / 'artifacts' / 'exports').rglob('*.*'))


def test_unavailable_hdr_warning_is_persisted_for_completed_export(tmp_path, tagged_project, monkeypatch):
    from engine.python.basketball_engine import service as service_module
    from engine.python.basketball_engine.adapters.hdr import HDR_UNAVAILABLE
    service, store, project_root, _, _ = tagged_project
    monkeypatch.setattr(service_module, 'color_plan', lambda info: (False, HDR_UNAVAILABLE))
    _, _, snapshot = service._export_candidate_snapshot(store, None, {})
    result = service._execute_export({
        'project_root': str(project_root), 'mode': 'separate',
        'candidate_snapshot': snapshot[:1], 'output_dir': str(tmp_path / 'out'),
    })
    assert Path(result['files'][0]).is_file()
    history = store.list_exports(store.project()['id'])
    assert history[0]['metadata']['color_warnings'] == [HDR_UNAVAILABLE]

@pytest.mark.parametrize("mode", ["merge", "separate", "merge_by_player"])
def test_shooter_export_modes_allow_explicit_excluded_without_non_shots(
    mode: str, tagged_project, monkeypatch, tmp_path: Path,
):
    service, store, project_root, _, _ = tagged_project
    monkeypatch.setenv("BHE_PROJECTS_ROOT", str(tmp_path / "library"))
    roster = service.handle(
        "edit_shooters",
        {"project_root": str(project_root), "op": "select_roster", "roster_name": "Wednesday", "members": ["Alex", "Ben"]},
    )["rosters"][0]
    zhang = roster["members"][0]["id"]
    store.review_candidate("c1000", "goal")
    store.review_candidate("c3000", "goal")
    store.set_candidates_non_shot(["c3000"], True)
    store.review_candidate("c5000", "excluded")
    service.handle(
        "edit_shooters",
        {
            "project_root": str(project_root),
            "op": "assign",
            "candidate_ids": ["c1000", "c3000", "c5000"],
            "shooter_id": zhang,
        },
    )
    payload = {
        "mode": mode,
        "player_scope": "shooter",
        "player_ids": [zhang],
        "tiers": ["must", "excluded"],
    }
    _, _, snapshot = service._export_candidate_snapshot(store, None, payload)
    assert [item["id"] for item in snapshot] == ["c1000", "c5000"]

    _, _, default_snapshot = service._export_candidate_snapshot(
        store,
        None,
        {"mode": mode, "player_scope": "shooter", "player_ids": [zhang]},
    )
    assert [item["id"] for item in default_snapshot] == ["c1000"]
    assert shooters.eligible(
        {"tier": "excluded", "review_status": "excluded", "tier_reason": "never_near_rim"},
        allow_excluded=True,
    ) is False


@pytest.mark.parametrize("mode", ["merge", "separate", "merge_by_player"])
def test_shooter_export_includes_assigned_non_shots_only_when_requested(
    mode: str, tagged_project, monkeypatch, tmp_path: Path,
):
    service, store, project_root, _, _ = tagged_project
    monkeypatch.setenv("BHE_PROJECTS_ROOT", str(tmp_path / "library"))
    roster = service.handle(
        "edit_shooters",
        {"project_root": str(project_root), "op": "select_roster", "roster_name": "Wednesday", "members": ["Alex", "Ben"]},
    )["rosters"][0]
    zhang = roster["members"][0]["id"]
    store.review_candidate("c1000", "goal")
    store.review_candidate("c3000", "goal")
    store.set_candidates_non_shot(["c3000"], True)
    service.handle(
        "edit_shooters",
        {
            "project_root": str(project_root),
            "op": "assign",
            "candidate_ids": ["c1000", "c3000"],
            "shooter_id": zhang,
        },
    )
    base = {"mode": mode, "player_scope": "shooter", "player_ids": [zhang], "tiers": ["must"]}
    _, _, default_snapshot = service._export_candidate_snapshot(store, None, base)
    assert [item["id"] for item in default_snapshot] == ["c1000"]

    _, _, with_non_shot = service._export_candidate_snapshot(
        store, None, {**base, "include_non_shot": True}
    )
    assert [item["id"] for item in with_non_shot] == ["c1000", "c3000"]

    preview = service.handle("preview_shooter_export", {"project_root": str(project_root), **base})
    assert [item["id"] for item in preview["candidates"]] == ["c1000"]
    preview_all = service.handle(
        "preview_shooter_export",
        {"project_root": str(project_root), **base, "include_non_shot": True},
    )
    assert preview_all["candidate_count"] == 2
    assert [item["id"] for item in preview_all["candidates"]] == ["c1000", "c3000"]

    # Manual assignment is visible on non-shot clips, while automatic consumers still skip them.
    snapshot = service.handle("list_shooters", {"project_root": str(project_root)})
    group = next(group for group in snapshot["groups"] if group["id"] == zhang)
    assert set(group["candidate_ids"]) == {"c1000", "c3000"}
    assert all(c["id"] != "c3000" for c in store.list_candidates())
    assert shooters.eligible(
        {
            "tier": "must",
            "review_status": "goal",
            "tier_reason": "r2_net_motion",
            "is_non_shot": True,
        }
    ) is False


def test_batch_export_values_dedupes_shooter_manifest_entries():
    from engine.python.basketball_engine.service import EngineService

    checkpoint = {
        "mode": "separate",
        "output_dir": "/synthetic/out",
        "candidate_count": 3,
        "player_scope": "shooter",
        "recovery": {
            "planned": 3,
            "revision": 1,
            "skipped": [],
            "failed_index": None,
            "outputs": {
                "0": {
                    "duration_ms": 1000,
                    "file_size_bytes": 100,
                    "processing_ms": 10,
                    "export_ms": 10,
                    "metadata": {
                        "files": ["/synthetic/out/a1.mp4"],
                        "clip_files": ["/synthetic/out/a1.mp4"],
                        "merged_overlap_count": 0,
                        "shooters": [{"id": "s1", "name": "Alex", "candidate_ids": ["c1"]}],
                    },
                },
                "1": {
                    "duration_ms": 1000,
                    "file_size_bytes": 100,
                    "processing_ms": 10,
                    "export_ms": 10,
                    "metadata": {
                        "files": ["/synthetic/out/a2.mp4"],
                        "clip_files": ["/synthetic/out/a2.mp4"],
                        "merged_overlap_count": 0,
                        "shooters": [{"id": "s1", "name": "Alex", "candidate_ids": ["c2", "c1"]}],
                    },
                },
                "2": {
                    "duration_ms": 1000,
                    "file_size_bytes": 100,
                    "processing_ms": 10,
                    "export_ms": 10,
                    "metadata": {
                        "files": ["/synthetic/out/b1.mp4"],
                        "clip_files": ["/synthetic/out/b1.mp4"],
                        "merged_overlap_count": 0,
                        "shooters": [{"id": "s2", "name": "Ben", "candidate_ids": ["c3"]}],
                    },
                },
            },
        },
    }
    values = EngineService()._batch_export_values(checkpoint, "job-1")
    assert values["metadata"]["shooters"] == [
        {"id": "s1", "name": "Alex", "candidate_ids": ["c1", "c2"]},
        {"id": "s2", "name": "Ben", "candidate_ids": ["c3"]},
    ]
