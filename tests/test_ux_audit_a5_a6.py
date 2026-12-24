"""Targeted tests for UX audit items A5 and A6."""
from __future__ import annotations

import hashlib
import json
import sqlite3
from pathlib import Path

import pytest

from engine.python.basketball_engine.protocol import ProtocolError
from engine.python.basketball_engine.service import EngineService
from engine.python.basketball_engine.storage import ProjectStore


def _evidence_for_must() -> str:
    return json.dumps({
        "analysis_mode": "standard",
        "rim_check": {
            "status": "made",
            "reason": "made",
            "confidence": 0.95,
            "experiment": {
                "net_calibration": {"scope": "analysis_run_baseline_made"},
            },
        },
        "tier_calibration": {"ready": True},
    })


def _evidence_for_suspect() -> str:
    return json.dumps({
        "analysis_mode": "standard",
        "rim_check": {"status": "uncertain", "reason": "low_confidence", "confidence": 0.4},
    })


def _evidence_for_excluded() -> str:
    return json.dumps({
        "analysis_mode": "standard",
        "rim_check": {"status": "rejected", "reason": "rebound", "confidence": 0.8},
    })


def _inventory(root: Path) -> dict[str, tuple[int, str]]:
    return {
        str(p.relative_to(root)): (p.stat().st_mtime_ns, hashlib.sha256(p.read_bytes()).hexdigest())
        for p in root.rglob("*")
        if p.is_file()
    }


def test_a6_recent_context_must_count_matches_project_details_and_list_candidates(tmp_path: Path):
    projects_root = tmp_path / "projects"
    project_root = projects_root / "game-a6"
    video_file = tmp_path / "game.mp4"
    video_file.write_bytes(b"synthetic-video-bytes")

    service = EngineService()
    service.handle("create_project", {"name": "周六球局", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(video_file),
        "source_size_bytes": video_file.stat().st_size,
        "source_mtime_ns": video_file.stat().st_mtime_ns,
        "duration_ms": 600_000,
        "width": 1920,
        "height": 1080,
        "rotation": 0,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })

    # Create candidates covering all tiers before user review + one manual goal + one non-shot:
    # - c_must_auto: algorithm must (pending review) -> counts in must_count
    # - c_must_manual: user reviewed goal -> counts in must_count
    # - c_suspect_1, c_suspect_2: algorithm suspect (pending review) -> must NOT count in must_count
    # - c_excluded_auto: algorithm rejected (pending review) -> must NOT count in must_count
    # - c_non_shot: marked non-shot -> hidden from counts
    with store.connect() as con:
        rows = [
            ("c_must_auto", 10_000, _evidence_for_must(), None, None),
            ("c_must_manual", 20_000, _evidence_for_suspect(), "goal", None),
            ("c_suspect_1", 30_000, _evidence_for_suspect(), "pending", None),
            ("c_suspect_2", 40_000, _evidence_for_suspect(), "pending", None),
            ("c_excluded_auto", 50_000, _evidence_for_excluded(), "excluded", None),
            ("c_non_shot", 60_000, _evidence_for_must(), "goal", "2026-12-23T00:00:00Z"),
        ]
        for cid, event_ms, evidence, status, non_shot_at in rows:
            con.execute(
                """
                INSERT INTO candidates(
                    id, video_id, event_time_ms, default_start_ms, default_end_ms,
                    review_start_ms, review_end_ms, detector_version, evidence_json,
                    created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, 'test', ?, 'a', 'a')
                """,
                (cid, video["id"], event_ms, event_ms - 3000, event_ms + 1000, event_ms - 3000, event_ms + 1000, evidence),
            )
            if status is not None or non_shot_at is not None:
                con.execute(
                    """
                    INSERT INTO candidate_reviews(candidate_id, status, reason, non_shot_at, updated_at)
                    VALUES (?, ?, NULL, ?, 'a')
                    """,
                    (cid, status or "pending", non_shot_at),
                )

    listed = store.list_candidates()
    listed_must = sum(1 for row in listed if row["tier"] == "must")
    details = store.project_details()

    before = _inventory(project_root)
    service = EngineService()
    recent_items = service.handle("list_recent_projects", {"roots": [str(projects_root)]})["projects"]
    assert len(recent_items) == 1
    stats = recent_items[0]["statistics"]

    # Read-only guarantee: listing recent projects never touches project.db
    assert _inventory(project_root) == before

    # Exact parity across recent_context, project_details, and list_candidates:
    # c_must_auto (pending) + c_must_manual (goal) = 2; c_suspect_1/2 are excluded from must_count.
    assert listed_must == details["candidates"]["must"]
    assert stats["must_count"] == listed_must
    # Pending suspects must NOT be counted as must_count even though included_count includes them for RPC compat.
    assert stats["must_count"] < stats["included_count"]
    assert stats["candidate_count"] == 5
    assert stats["goal_count"] == 1


def test_a5_relink_video_source_mismatch_message_drops_nonexistent_relink_feature(tmp_path: Path):
    project_root = tmp_path / "project-a5"
    original = tmp_path / "original.mp4"
    other = tmp_path / "other.mp4"
    original.write_bytes(b"original-video-content-0001")
    other.write_bytes(b"completely-different-video-content-9999")

    service = EngineService()
    service.handle("create_project", {"name": "A5 测试", "root_path": str(project_root)})
    store = ProjectStore(project_root)
    video = store.link_video({
        "source_path": str(original),
        "source_size_bytes": original.stat().st_size,
        "source_mtime_ns": original.stat().st_mtime_ns,
        "duration_ms": 60_000,
        "width": 1920,
        "height": 1080,
        "rotation": 0,
        "fps": 30.0,
        "video_codec": "h264",
        "audio_codec": "aac",
    })

    with pytest.raises(ProtocolError) as exc_info:
        service.handle(
            "relink_video_source",
            {
                "project_root": str(project_root),
                "video_id": video["id"],
                "new_path": str(other),
            },
        )

    assert exc_info.value.code == "VIDEO_SOURCE_CHANGED"
    assert "重新关联功能" not in exc_info.value.message
    assert "新建项目" in exc_info.value.message
