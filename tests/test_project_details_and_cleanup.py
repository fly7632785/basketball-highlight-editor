from __future__ import annotations

import json
import sqlite3
from pathlib import Path

import pytest

from basketball_engine import portrait_previews, shooters
from basketball_engine.protocol import ProtocolError
from basketball_engine.service import EngineService
from basketball_engine.storage import ProjectStore


def _create_seeded_project(
    tmp_path: Path,
    service: EngineService,
    name: str,
    *,
    video_exists: bool = True,
    with_legacy_job: bool = False,
    with_shooter: bool = True,
    with_export: bool = True,
    color_transfer: str | None = "smpte2084",
    pix_fmt: str | None = "yuv420p10le",
) -> tuple[Path, ProjectStore, str, str, Path]:
    project_root = tmp_path / name
    service.handle("create_project", {"name": name, "root_path": str(project_root)})
    store = ProjectStore(project_root)
    project = store.project()
    assert project is not None

    source_video = tmp_path / f"{name}_source.mp4"
    if video_exists:
        source_video.write_bytes(b"fake-video-content-123456")

    video = store.link_video({
        "source_path": str(source_video),
        "source_size_bytes": 24,
        "source_mtime_ns": 1000,
        "source_fingerprint": "fp-abc",
        "duration_ms": 65_000,
        "width": 1920,
        "height": 1080,
        "rotation": 0,
        "fps": 60.0,
        "video_codec": "hevc",
        "audio_codec": "aac",
        "pix_fmt": pix_fmt,
        "color_transfer": color_transfer,
        "color_primaries": "bt2020" if color_transfer == "smpte2084" else "bt709",
        "color_space": "bt2020nc" if color_transfer == "smpte2084" else "bt709",
    })
    video_id = video["id"]
    roi = store.save_roi(video_id, {"x1": 600.0, "y1": 200.0, "x2": 1000.0, "y2": 500.0})

    rows = [
        {
            "id": f"c_{name}_must",
            "roi_id": roi["id"],
            "event_time_ms": 5_000,
            "default_start_ms": 2_000,
            "default_end_ms": 6_000,
            "review_start_ms": 2_000,
            "review_end_ms": 6_000,
            "detector_version": "v1:standard",
            "score": 0.95,
            "confidence": "high",
            "evidence_json": json.dumps({"tier": "must", "analysis_mode": "standard"}),
        },
        {
            "id": f"c_{name}_suspect",
            "roi_id": roi["id"],
            "event_time_ms": 15_000,
            "default_start_ms": 12_000,
            "default_end_ms": 16_000,
            "review_start_ms": 12_000,
            "review_end_ms": 16_000,
            "detector_version": "v1:standard",
            "score": 0.55,
            "confidence": "medium",
            "evidence_json": json.dumps({"tier": "suspect", "analysis_mode": "standard"}),
        },
        {
            "id": f"c_{name}_excluded",
            "roi_id": roi["id"],
            "event_time_ms": 25_000,
            "default_start_ms": 22_000,
            "default_end_ms": 26_000,
            "review_start_ms": 22_000,
            "review_end_ms": 26_000,
            "detector_version": "v1:standard",
            "score": 0.2,
            "confidence": "low",
            "evidence_json": json.dumps({
                "tier": "excluded",
                "analysis_mode": "standard",
                "rim_check": {"passed": False, "outcome": "never_near_rim"},
            }),
        },
        {
            "id": f"c_{name}_nonshot",
            "roi_id": roi["id"],
            "event_time_ms": 35_000,
            "default_start_ms": 32_000,
            "default_end_ms": 36_000,
            "review_start_ms": 32_000,
            "review_end_ms": 36_000,
            "detector_version": "v1:standard",
            "score": 0.7,
            "confidence": "medium",
            "evidence_json": json.dumps({"tier": "must", "analysis_mode": "standard"}),
        },
    ]
    store.replace_candidates(video_id, rows)

    player = store.create_player("张三")
    store.review_candidate(f"c_{name}_must", "goal")
    store.review_candidate(f"c_{name}_excluded", "excluded")
    store.set_candidate_players(f"c_{name}_must", [player["id"]])
    store.set_candidates_non_shot([f"c_{name}_nonshot"], True)

    # Seed analysis job with cache paths
    proxy_file = project_root / "artifacts" / "proxies" / f"{video_id}_k1.mp4"
    det_file = project_root / "artifacts" / "detections" / f"{video_id}_k1" / "coarse.json"
    cand_file = project_root / "artifacts" / "detections" / f"{video_id}_k1" / "candidates.json"
    refined_file = project_root / "artifacts" / "detections" / f"{video_id}_k1" / "refined.json"
    manifest_file = project_root / "artifacts" / "detections" / f"{video_id}_k1" / "manifest.json"
    review_clip = project_root / "artifacts" / "review_clips" / "clip1.mp4"
    preview_jpg = project_root / "artifacts" / "previews" / f"{video_id}_5000.jpg"
    portrait_file = project_root / "artifacts" / "portrait_previews" / "abc" / "preview.mp4"
    for f, content in (
        (proxy_file, b"p" * 1000),
        (det_file, b"d" * 400),
        (cand_file, b"c" * 300),
        (refined_file, b"r" * 200),
        (manifest_file, b"m" * 100),
        (review_clip, b"v" * 500),
        (preview_jpg, b"j" * 250),
        (portrait_file, b"t" * 600),
    ):
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_bytes(content)

    with store.connect() as db:
        db.execute(
            "INSERT OR REPLACE INTO portrait_previews VALUES (?, ?, ?, ?, ?, ?)",
            ("abc", "artifacts/portrait_previews/abc/preview.mp4", 0, 5000, 0, None),
        )

    checkpoint = {
        "mode": "standard",
        "device": "auto",
        "proxy_video": str(proxy_file),
        "coarse_detections": str(det_file),
        "coarse_candidates": str(cand_file),
        "refined_output": str(refined_file),
        "manifest": str(manifest_file),
        "candidate_count": 4,
        "stage_timings_ms": {"coarse": 1200},
        "analysis_parameters": {
            "source_path": str(source_video.resolve()),
            "source_fingerprint": "fp-abc",
            "source_rotation": 0,
            "analysis_start_ms": 0,
            "analysis_end_ms": 65_000,
        },
    }
    if not with_legacy_job:
        checkpoint["inference_device"] = "mps"
        checkpoint["accelerated"] = True

    analysis_job = store.create_job(project["id"], video_id, "analysis", checkpoint)
    with store.connect() as db:
        db.execute(
            "UPDATE jobs SET state='completed', stage='persist_candidates', progress=1.0, "
            "started_at='2026-12-23T07:00:00.000+00:00', "
            "finished_at='2026-12-23T07:04:12.000+00:00', "
            "checkpoint_json=? WHERE id=?",
            (json.dumps(checkpoint, ensure_ascii=False), analysis_job["id"]),
        )

    if with_shooter:
        shooter_crop = project_root / "artifacts" / "shooter" / "runs" / "sj1" / "crop.jpg"
        shooter_crop.parent.mkdir(parents=True, exist_ok=True)
        shooter_crop.write_bytes(b"s" * 350)
        with store.connect() as db:
            db.executescript(shooters.PROJECT_SCHEMA)
            db.execute(
                "INSERT OR REPLACE INTO shooter_settings(singleton, roster_id) VALUES(1, 'roster_1')"
            )
            db.execute(
                "INSERT OR REPLACE INTO shooter_identities(id, name, anonymous) VALUES('sh_1', '球员A', 0)"
            )
            db.execute(
                "INSERT OR REPLACE INTO shooter_auto(candidate_id, shooter_id, preview, evidence) "
                "VALUES(?, 'sh_1', 'artifacts/shooter/runs/sj1/crop.jpg', '{}')",
                (f"c_{name}_must",),
            )
        sj = store.create_job(project["id"], None, "shooter_grouping", {
            "scope": "goals_and_suspect",
            "shooter_device": "coreml",
            "shooter_providers": ["CoreMLExecutionProvider", "CPUExecutionProvider"],
        })
        with store.connect() as db:
            db.execute(
                "UPDATE jobs SET state='completed', progress=1.0, "
                "started_at='2026-12-23T07:05:00.000+00:00', "
                "finished_at='2026-12-23T07:06:30.000+00:00' WHERE id=?",
                (sj["id"],),
            )

    if with_export:
        export_file = project_root / "artifacts" / "exports" / "out.mp4"
        export_file.parent.mkdir(parents=True, exist_ok=True)
        export_file.write_bytes(b"e" * 2048)
        store.create_export({
            "project_id": project["id"],
            "output_path": str(export_file),
            "mode": "merge",
            "candidate_count": 1,
            "duration_ms": 4_000,
            "file_size_bytes": 2048,
            "metadata": {"files": ["out.mp4"]},
        })

    return project_root, store, project["id"], video_id, source_video


def test_get_project_details_inactive_project_does_not_pollute_stores(tmp_path: Path, monkeypatch):
    # Isolate rosters.db so host library is never touched.
    roster_dir = tmp_path / "rosters_home"
    roster_dir.mkdir()
    rosters_db = roster_dir / "rosters.db"
    with sqlite3.connect(rosters_db) as db:
        db.execute("CREATE TABLE rosters(id TEXT PRIMARY KEY, name TEXT NOT NULL)")
        db.execute("INSERT INTO rosters(id, name) VALUES('roster_1', '森林公园组')")
    monkeypatch.setenv("BHE_PROJECTS_ROOT", str(tmp_path / "fake_root"))
    monkeypatch.setattr(shooters, "library_dir", lambda: roster_dir)

    active_service = EngineService()
    active_root, _, _, _, _ = _create_seeded_project(tmp_path, active_service, "active_proj")

    inactive_creator = EngineService()
    inactive_root, _, _, video_id, source_video = _create_seeded_project(
        tmp_path, inactive_creator, "inactive_proj"
    )
    assert str(inactive_root.resolve()) not in active_service.stores

    details = active_service.handle("get_project_details", {"project_root": str(inactive_root)})
    # Reading inactive project MUST NOT add it to service.stores!
    assert str(inactive_root.resolve()) not in active_service.stores

    assert details["project"]["name"] == "inactive_proj"
    assert len(details["videos"]) == 1
    v = details["videos"][0]
    assert v["id"] == video_id
    assert v["source_path"] == str(source_video)
    assert v["exists"] is True
    assert v["hdr_label"] == "HDR10"
    assert v["video_codec"] == "hevc"
    assert v["fps"] == pytest.approx(60.0)

    analysis = details["analysis"]
    assert analysis["mode"] == "standard"
    assert analysis["elapsed_ms"] == 252_000
    assert analysis["device"] == "mps"
    assert analysis["accelerated"] is True

    cands = details["candidates"]
    assert cands["total"] == 4
    assert cands["must"] == 1
    assert cands["suspect"] == 1
    assert cands["excluded"] == 1
    assert cands["non_shot"] == 1
    assert cands["reviewed"] == 2  # must (goal) + nonshot? check: only nonshot status pending

    shooter = details["shooter"]
    assert shooter["group_count"] == 1
    assert shooter["pending_count"] == 1
    assert shooter["roster_name"] == "森林公园组"
    assert shooter["device"] == "coreml"
    assert shooter["providers"] == ["CoreMLExecutionProvider", "CPUExecutionProvider"]

    storage = details["storage"]
    assert storage["proxies"] == 1000
    assert storage["detections"] == 1000
    assert storage["previews"] == 750  # 500 review_clips + 250 previews
    assert storage["portrait_previews"] == 600
    assert storage["cleanable_bytes"] == 3350
    assert storage["shooter_assets"] == 350
    assert storage["exports"] == 2048
    assert storage["project_db"] > 0
    assert storage["is_busy"] is False
    assert storage["total_bytes"] == (
        storage["cleanable_bytes"] + storage["project_db"] + storage["shooter_assets"] + storage["exports"]
    )

    assert len(details["recent_exports"]) == 1
    exp = details["recent_exports"][0]
    assert exp["mode"] == "merge"
    assert exp["candidate_count"] == 1
    assert exp["output_exists"] is True
    assert exp["file_size_bytes"] == 2048
    assert exp["duration_ms"] == 4_000
    # active_root unchanged
    assert active_service.handle("get_project_details", {"project_root": str(active_root)})["project"]["name"] == "active_proj"


def test_get_project_details_legacy_and_missing_video(tmp_path: Path, monkeypatch):
    monkeypatch.setattr(shooters, "library_dir", lambda: tmp_path / "empty_lib")
    service = EngineService()
    root, store, project_id, _, _ = _create_seeded_project(
        tmp_path,
        service,
        "legacy_proj",
        video_exists=False,
        with_legacy_job=True,
        with_shooter=False,
        with_export=False,
        color_transfer="arib-std-b67",
    )

    details = service.handle("get_project_details", {"project_root": str(root)})
    assert details["videos"][0]["exists"] is False
    assert details["videos"][0]["hdr_label"] == "HLG"
    assert details["analysis"]["device"] is None
    assert details["analysis"]["accelerated"] is None
    assert details["analysis"]["elapsed_ms"] == 252_000
    assert details["shooter"]["has_run"] is False
    assert details["shooter"]["roster_name"] is None
    assert details["recent_exports"] == []
    assert details["storage"]["is_busy"] is False

    # Mark an active queued job -> is_busy becomes True
    store.create_job(project_id, None, "export")
    busy_details = service.handle("get_project_details", {"project_root": str(root)})
    assert busy_details["storage"]["is_busy"] is True


def test_relink_video_source_validates_and_preserves_analysis(tmp_path: Path, monkeypatch):
    import os
    from basketball_engine.request_control import fingerprint

    monkeypatch.setattr(shooters, "library_dir", lambda: tmp_path / "empty_lib")
    service = EngineService()
    root, store, project_id, video_id, original_source = _create_seeded_project(
        tmp_path, service, "relink_proj", video_exists=False
    )
    payload_bytes = b"real-same-video-content-0123456789"
    seed_file = tmp_path / "seed_for_fp.mp4"
    seed_file.write_bytes(payload_bytes)
    original_fp = fingerprint(seed_file)
    with store.connect() as db:
        db.execute(
            "UPDATE videos SET source_size_bytes=?, source_mtime_ns=?, source_fingerprint=? WHERE id=?",
            (len(payload_bytes), 1_700_000_000_000_000_000, original_fp, video_id),
        )

    # Rejects missing file
    with pytest.raises(ProtocolError) as missing_err:
        service.handle("relink_video_source", {
            "project_root": str(root),
            "video_id": video_id,
            "new_path": str(tmp_path / "does_not_exist.mp4"),
        })
    assert missing_err.value.code == "VIDEO_NOT_FOUND"

    # Rejects busy project
    moved = tmp_path / "moved_dir" / "relocated.mp4"
    moved.parent.mkdir()
    moved.write_bytes(payload_bytes)
    new_mtime_ns = 1_750_000_000_123_456_789
    os.utime(moved, ns=(new_mtime_ns, new_mtime_ns))
    busy_job = store.create_job(project_id, None, "analysis")
    store.update_job(busy_job["id"], state="running", stage="coarse")
    with pytest.raises(ProtocolError) as busy_err:
        service.handle("relink_video_source", {
            "project_root": str(root),
            "video_id": video_id,
            "new_path": str(moved),
        })
    assert busy_err.value.code == "PROJECT_BUSY"
    store.update_job(busy_job["id"], state="cancelled", stage="test")

    # Scenario B: Wrong video content is rejected and original DB row stays untouched
    wrong = tmp_path / "moved_dir" / "different_game.mp4"
    wrong.write_bytes(b"completely-different-video-content!!!")
    with pytest.raises(ProtocolError) as changed_err:
        service.handle("relink_video_source", {
            "project_root": str(root),
            "video_id": video_id,
            "new_path": str(wrong),
        })
    assert changed_err.value.code == "VIDEO_SOURCE_CHANGED"
    unchanged = store.video(video_id)
    assert unchanged is not None
    assert unchanged["source_path"] == str(original_source)
    assert unchanged["source_mtime_ns"] == 1_700_000_000_000_000_000

    # Scenario A: Same content copied with changed mtime succeeds and unlocks validation/preview/export
    before_cands = store.list_candidates(include_non_shot=True)
    result = service.handle("relink_video_source", {
        "project_root": str(root),
        "video_id": video_id,
        "new_path": str(moved),
    })
    assert result["video"]["source_path"] == str(moved.resolve())
    assert result["video"]["source_size_bytes"] == moved.stat().st_size
    assert result["video"]["source_mtime_ns"] == moved.stat().st_mtime_ns
    assert result["details"]["videos"][0]["exists"] is True
    assert result["details"]["videos"][0]["source_path"] == str(moved.resolve())
    after_cands = store.list_candidates(include_non_shot=True)
    assert [c["id"] for c in after_cands] == [c["id"] for c in before_cands]
    assert store.active_roi(video_id) is not None

    # Subsequent validation (used by extract_preview and export) passes without VIDEO_SOURCE_CHANGED
    relinked_video = store.video(video_id)
    assert relinked_video is not None
    validated = service._validated_original_source(relinked_video, verify_content=True)
    assert validated == moved.resolve()
    validated_fast = service._validated_original_source(relinked_video, verify_content=False)
    assert validated_fast == moved.resolve()
    # _latest_proxy_video cleanly skips stale old-path proxy and falls back to relinked source
    assert service._latest_proxy_video(store, video_id) is None

    # Legacy video without source_fingerprint also updates size & mtime cleanly
    with store.connect() as db:
        db.execute(
            "UPDATE videos SET source_fingerprint=NULL, source_size_bytes=1, source_mtime_ns=1 WHERE id=?",
            (video_id,),
        )
    moved_legacy = tmp_path / "moved_dir" / "legacy_relocated.mp4"
    moved_legacy.write_bytes(b"legacy-video-bytes-999")
    os.utime(moved_legacy, ns=(1_760_000_000_000_000_000, 1_760_000_000_000_000_000))
    legacy_res = service.handle("relink_video_source", {
        "project_root": str(root),
        "video_id": video_id,
        "new_path": str(moved_legacy),
    })
    assert legacy_res["video"]["source_path"] == str(moved_legacy.resolve())
    assert legacy_res["video"]["source_size_bytes"] == moved_legacy.stat().st_size
    assert legacy_res["video"]["source_mtime_ns"] == moved_legacy.stat().st_mtime_ns
    assert service._validated_original_source(store.video(video_id), verify_content=False) == moved_legacy.resolve()


def test_cleanup_artifacts_safe_rebuild_and_data_integrity(tmp_path: Path, monkeypatch):
    monkeypatch.setattr(shooters, "library_dir", lambda: tmp_path / "empty_lib")
    service = EngineService()
    root, store, project_id, video_id, _ = _create_seeded_project(
        tmp_path, service, "cleanup_proj"
    )
    before_candidates = store.list_candidates(include_non_shot=True)
    before_exports = store.list_exports(project_id)
    before_players = store.list_players()

    # Clean non-export caches only
    res = service.handle("cleanup_artifacts", {
        "project_root": str(root),
        "include_exports": False,
    })
    assert res["freed_bytes"] == 3350
    assert res["storage"]["cleanable_bytes"] == 0
    assert res["storage"]["shooter_assets"] == 350
    assert res["storage"]["exports"] == 2048

    # Directories still exist so future writes work without errors
    for name in ("proxies", "detections", "review_clips", "previews", "portrait_previews"):
        d = root / "artifacts" / name
        assert d.is_dir()
        assert list(d.iterdir()) == []

    # Preserved assets untouched
    assert (root / "artifacts" / "shooter" / "runs" / "sj1" / "crop.jpg").is_file()
    assert (root / "artifacts" / "exports" / "out.mp4").is_file()

    # portrait_previews SQLite table cleared
    assert portrait_previews.has_entries(store) is False
    assert portrait_previews.lookup(store, "abc") is None

    # analysis checkpoint stale cache paths cleared, metadata intact
    analysis_job = store.list_jobs(project_id, job_type="analysis")[0]
    cp = json.loads(analysis_job["checkpoint_json"])
    for key in ("proxy_video", "coarse_detections", "coarse_candidates", "refined_output", "manifest"):
        assert cp.get(key) is None
    assert cp["mode"] == "standard"
    assert cp["inference_device"] == "mps"
    assert cp["accelerated"] is True
    assert cp["candidate_count"] == 4

    # Re-open succeeds and all user data is intact
    reopened = service.handle("open_project", {"project_root": str(root)})
    assert reopened["project"]["id"] == project_id
    assert [c["id"] for c in store.list_candidates(include_non_shot=True)] == [
        c["id"] for c in before_candidates
    ]
    assert store.list_exports(project_id)[0]["id"] == before_exports[0]["id"]
    assert store.list_players()[0]["id"] == before_players[0]["id"]

    # _latest_proxy_video cleanly falls back to None (use original video)
    assert service._latest_proxy_video(store, video_id) is None

    # On-demand portrait preview rebuild works cleanly
    rebuilt_src = tmp_path / "new_preview.mp4"
    rebuilt_src.write_bytes(b"new-preview-bytes")
    saved = portrait_previews.save_rendered_preview(store, "rebuilt_key", rebuilt_src, 0, 4000, False)
    assert Path(saved["path"]).is_file()
    assert portrait_previews.lookup(store, "rebuilt_key") is not None

    # get_project_details remains accurate after cleanup & rebuild
    after = service.handle("get_project_details", {"project_root": str(root)})
    assert after["candidates"]["total"] == 4
    assert after["shooter"]["group_count"] == 1
    assert after["recent_exports"][0]["output_exists"] is True
    assert after["storage"]["portrait_previews"] == len(b"new-preview-bytes")
