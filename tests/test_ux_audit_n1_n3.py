"""Targeted tests for second-round UX audit items N1 and N3."""
from __future__ import annotations

import json
from pathlib import Path

import pytest

from basketball_engine import shooters
from basketball_engine.protocol import ProtocolError
from basketball_engine.service import EngineService
from basketball_engine.storage import ProjectStore


@pytest.fixture(autouse=True)
def _isolate_shooter_library(tmp_path: Path, monkeypatch):
    monkeypatch.setenv("BHE_PROJECTS_ROOT", str(tmp_path / "library"))


def _seed_shooter_project(tmp_path: Path):
    service = EngineService()
    project_root = tmp_path / "proj-n1"
    service.handle("create_project", {"name": "N1 测试", "root_path": str(project_root)})
    store = ProjectStore(project_root)

    video_file = tmp_path / "game.mp4"
    video_file.write_bytes(b"synthetic-video-n1")
    video = store.link_video({
        "source_path": str(video_file),
        "source_size_bytes": video_file.stat().st_size,
        "source_mtime_ns": video_file.stat().st_mtime_ns,
        "duration_ms": 60_000,
        "width": 1920,
        "height": 1080,
        "rotation": 0,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })
    with store.connect() as db:
        for cid, event_ms in (("c1", 10_000), ("c2", 25_000)):
            db.execute(
                """
                INSERT INTO candidates(
                    id, video_id, event_time_ms, default_start_ms, default_end_ms,
                    review_start_ms, review_end_ms, detector_version, evidence_json,
                    created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, 'test', '{}', 'a', 'a')
                """,
                (cid, video["id"], event_ms, event_ms - 3000, event_ms + 1000, event_ms - 3000, event_ms + 1000),
            )
            db.execute(
                "INSERT INTO candidate_reviews(candidate_id, status, updated_at) VALUES (?, 'goal', 'a')",
                (cid,),
            )

    # Create one anonymous shooter ("球员 3") and one named shooter ("Alex")
    created_anon = service.handle(
        "edit_shooters",
        {
            "project_root": str(project_root),
            "op": "create_group",
            "name": "球员 3",
            "candidate_ids": ["c1"],
        },
    )
    anon_id = created_anon["created_group_id"]
    with store.connect() as db:
        db.execute("UPDATE shooter_identities SET anonymous=1 WHERE id=?", (anon_id,))

    created_named = service.handle(
        "edit_shooters",
        {
            "project_root": str(project_root),
            "op": "create_group",
            "name": "Alex",
            "candidate_ids": ["c2"],
        },
    )
    named_id = created_named["created_group_id"]
    return service, store, project_root, video["id"], anon_id, named_id


def test_n1_shooter_export_uses_display_names_and_keeps_backward_compatibility(tmp_path: Path):
    service, store, project_root, video_id, anon_id, named_id = _seed_shooter_project(tmp_path)

    # 1. With English display name mapping ("Black 1"): player_name, export_tags, and manifest all use "Black 1".
    preview_en = service.handle(
        "preview_shooter_export",
        {
            "project_root": str(project_root),
            "player_display_names": {anon_id: "Black 1"},
        },
    )
    by_sid = {row["shooter_id"]: row for row in preview_en["candidates"]}
    assert by_sid[anon_id]["player_name"] == "Black 1"
    assert by_sid[anon_id]["export_tags"] == [{"id": anon_id, "name": "Black 1"}]
    assert by_sid[named_id]["player_name"] == "Alex"
    assert by_sid[named_id]["export_tags"] == [{"id": named_id, "name": "Alex"}]

    manifest = EngineService._shooter_manifest(preview_en["candidates"])
    manifest_names = {item["id"]: item["name"] for item in manifest["shooters"]}
    assert manifest_names == {anon_id: "Black 1", named_id: "Alex"}

    # 2. With Chinese color name ("黑衣 1"): aligns with sidebar label instead of "球员 3".
    rows_zh = shooters.export_candidates(
        store,
        video_id,
        tiers=["must"],
        player_ids=None,
        display_names={anon_id: "黑衣 1"},
    )
    by_sid_zh = {row["shooter_id"]: row for row in rows_zh}
    assert by_sid_zh[anon_id]["player_name"] == "黑衣 1"
    assert by_sid_zh[anon_id]["export_tags"] == [{"id": anon_id, "name": "黑衣 1"}]

    # 3. Without display_names: falls back cleanly to stored name ("球员 3").
    rows_fallback = shooters.export_candidates(
        store,
        video_id,
        tiers=["must"],
        player_ids=None,
    )
    by_sid_fb = {row["shooter_id"]: row for row in rows_fallback}
    assert by_sid_fb[anon_id]["player_name"] == "球员 3"

    # 4. Invalid display_names payload is rejected cleanly.
    with pytest.raises(ProtocolError) as bad_exc:
        service.handle(
            "preview_shooter_export",
            {
                "project_root": str(project_root),
                "player_display_names": {anon_id: 123},
            },
        )
    assert bad_exc.value.code == "INVALID_REQUEST"


def test_n1_merge_by_player_output_filename_uses_display_name(tmp_path: Path, monkeypatch):
    service, store, project_root, video_id, anon_id, named_id = _seed_shooter_project(tmp_path)
    out_dir = tmp_path / "exports"
    out_dir.mkdir()

    _, _, snapshot = EngineService._export_candidate_snapshot(
        store,
        video_id,
        {
            "player_scope": "shooter",
            "player_display_names": {anon_id: "Black 1"},
        },
    )
    video_row = store.video(video_id)
    assert video_row is not None
    videos = {video_id: video_row}
    for row in snapshot:
        row["source_path"] = video_row["source_path"]

    def fake_export_goal_clips(candidates, work_root, mode, output_path, **kwargs):
        target = Path(output_path)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(b"mp4-bytes")
        return {
            "files": [str(target)],
            "clip_files": [],
            "duration_ms": 4000,
            "processing_ms": 10,
            "merged_overlap_count": 0,
        }

    monkeypatch.setattr("basketball_engine.service.export_goal_clips", fake_export_goal_clips)
    result = service._export_merged_per_player(
        store,
        snapshot,
        out_dir,
        [Path(video_row["source_path"])],
    )
    stems = sorted(Path(p).stem for p in result["files"])
    assert stems == ["Alex", "Black 1"]
    assert not any("球员" in s for s in stems)


def test_n3_duplicate_roster_name_returns_roster_name_conflict_code(tmp_path: Path):
    service = EngineService()
    project_root = tmp_path / "proj-n3"
    service.handle("create_project", {"name": "N3 测试", "root_path": str(project_root)})

    r1 = service.handle(
        "edit_shooters",
        {"project_root": str(project_root), "op": "create_roster", "name": "周三球局"},
    )["roster_id"]
    service.handle(
        "edit_shooters",
        {"project_root": str(project_root), "op": "create_roster", "name": "周五球局"},
    )

    with pytest.raises(ProtocolError) as dup_create:
        service.handle(
            "edit_shooters",
            {"project_root": str(project_root), "op": "create_roster", "name": " 周三球局 "},
        )
    assert dup_create.value.code == "ROSTER_NAME_CONFLICT"

    with pytest.raises(ProtocolError) as dup_rename:
        service.handle(
            "edit_shooters",
            {
                "project_root": str(project_root),
                "op": "rename_roster",
                "roster_id": r1,
                "name": "周五球局",
            },
        )
    assert dup_rename.value.code == "ROSTER_NAME_CONFLICT"

    with pytest.raises(ProtocolError) as empty_create:
        service.handle(
            "edit_shooters",
            {"project_root": str(project_root), "op": "create_roster", "name": "   "},
        )
    assert empty_create.value.code == "INVALID_REQUEST"
