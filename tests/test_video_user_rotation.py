from __future__ import annotations

import json
import sqlite3
import subprocess
import sys
from pathlib import Path

import cv2
import numpy as np
import pytest

from basketball_highlight.orientation import (
    apply_user_rotation_to_size,
    effective_rotation_ccw,
    effective_rotation_cw,
    ffmpeg_user_rotation_filter,
    normalize_user_rotation,
    rotate_cv2_frame,
    transition_size,
)
from engine.python.basketball_engine import portrait_previews
from engine.python.basketball_engine.adapters import analysis, export, hdr
from engine.python.basketball_engine.adapters.portrait import PortraitTracker
from engine.python.basketball_engine.media_tools import resolve_media_tool
from engine.python.basketball_engine.protocol import ProtocolError
from engine.python.basketball_engine.service import EngineService
from engine.python.basketball_engine.storage import ProjectStore


def _ffmpeg_or_skip() -> tuple[str, str]:
    ffmpeg = resolve_media_tool("ffmpeg")
    ffprobe = resolve_media_tool("ffprobe")
    if not ffmpeg or not ffprobe:
        pytest.skip("需要 ffmpeg/ffprobe")
    return ffmpeg, ffprobe


def _classify_bgr(bgr) -> str:
    b, g, r = (int(v) for v in bgr)
    if r > 150 and g < 80 and b < 80:
        return "RED"
    if g > 90 and r < 80 and b < 80:
        return "GREEN"
    if b > 150 and r < 80 and g < 80:
        return "BLUE"
    if r > 150 and g > 150 and b < 80:
        return "YELLOW"
    return f"({r},{g},{b})"


def _corners(img: np.ndarray) -> tuple[str, str, str, str]:
    h, w = img.shape[:2]
    m = max(4, min(w, h) // 10)
    return (
        _classify_bgr(img[m, m]),
        _classify_bgr(img[m, w - 1 - m]),
        _classify_bgr(img[h - 1 - m, m]),
        _classify_bgr(img[h - 1 - m, w - 1 - m]),
    )


def _expected_corners_cw(total_cw_deg: int) -> tuple[str, str, str, str]:
    """Expected (TL, TR, BL, BR) for base image (TL=RED, TR=GREEN, BL=BLUE, BR=YELLOW)."""
    return {
        0: ("RED", "GREEN", "BLUE", "YELLOW"),
        90: ("BLUE", "RED", "YELLOW", "GREEN"),
        180: ("YELLOW", "BLUE", "GREEN", "RED"),
        270: ("GREEN", "YELLOW", "RED", "BLUE"),
    }[total_cw_deg % 360]


def _make_quadrant_video(
    path: Path,
    ffmpeg: str,
    *,
    width: int = 320,
    height: int = 180,
    duration: float = 2.0,
    display_rotation_ccw: int | None = None,
) -> Path:
    hw, hh = width // 2, height // 2
    vf = (
        f"color=c=red:s={hw}x{hh}:d={duration}[tl];"
        f"color=c=green:s={hw}x{hh}:d={duration}[tr];"
        f"color=c=blue:s={hw}x{hh}:d={duration}[bl];"
        f"color=c=yellow:s={hw}x{hh}:d={duration}[br];"
        "[tl][tr]hstack[top];[bl][br]hstack[bot];[top][bot]vstack[out]"
    )
    raw = path if display_rotation_ccw is None else path.with_name(f".raw_{path.name}")
    subprocess.run(
        [
            ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
            "-filter_complex", vf, "-map", "[out]",
            "-r", "10", "-c:v", "libx264", "-pix_fmt", "yuv420p", str(raw),
        ],
        check=True,
    )
    if display_rotation_ccw is None:
        return raw
    subprocess.run(
        [
            ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
            "-display_rotation:v:0", str(display_rotation_ccw),
            "-i", str(raw), "-c", "copy", str(path),
        ],
        check=True,
    )
    raw.unlink(missing_ok=True)
    return path


def _probe_first_frame(video_path: Path, ffprobe: str) -> tuple[int, int, int, np.ndarray]:
    data = json.loads(
        subprocess.check_output(
            [
                ffprobe, "-v", "error", "-select_streams", "v:0",
                "-show_entries", "stream=width,height:stream_side_data=side_data_type,rotation:stream_tags=rotate",
                "-of", "json", str(video_path),
            ],
            text=True,
        )
    )
    stream = data["streams"][0]
    rot = EngineService._display_rotation(stream)
    cap = cv2.VideoCapture(str(video_path))
    ok, frame = cap.read()
    cap.release()
    assert ok and frame is not None
    return int(stream["width"]), int(stream["height"]), rot, frame


# ---------------------------------------------------------------------------
# 1. Orientation math & pure helper unit tests
# ---------------------------------------------------------------------------


def test_orientation_math_and_validation():
    for angle in (0, 90, 180, 270):
        assert normalize_user_rotation(angle) == angle
    for bad in (-90, 45, 360, True, False, "bad", None):
        with pytest.raises(ValueError, match="INVALID_USER_ROTATION"):
            normalize_user_rotation(bad)

    assert effective_rotation_ccw(0, 90) == 270
    assert effective_rotation_cw(0, 90) == 90
    # Container 90° CW (-90 CCW) + user 90° CW = 180°
    assert effective_rotation_ccw(-90, 90) == 180
    assert effective_rotation_cw(-90, 90) == 180
    # Container 90° CCW (+90 CCW = 270° CW) + user 90° CW = 0°
    assert effective_rotation_ccw(90, 90) == 0
    assert effective_rotation_cw(90, 90) == 0
    assert effective_rotation_ccw(180, 270) == 270
    assert effective_rotation_cw(180, 270) == 90

    assert apply_user_rotation_to_size(1920, 1080, 0) == (1920, 1080)
    assert apply_user_rotation_to_size(1920, 1080, 90) == (1080, 1920)
    assert apply_user_rotation_to_size(1920, 1080, 180) == (1920, 1080)
    assert apply_user_rotation_to_size(1920, 1080, 270) == (1080, 1920)

    assert transition_size(1920, 1080, 0, 90) == (1080, 1920)
    assert transition_size(1080, 1920, 90, 180) == (1920, 1080)
    assert transition_size(1920, 1080, 0, 180) == (1920, 1080)
    assert transition_size(1080, 1920, 90, 270) == (1080, 1920)

    assert ffmpeg_user_rotation_filter(0) is None
    assert ffmpeg_user_rotation_filter(90) == "transpose=1"
    assert ffmpeg_user_rotation_filter(180) == "hflip,vflip"
    assert ffmpeg_user_rotation_filter(270) == "transpose=2"

    # Synthetic asymmetric BGR array
    img = np.zeros((40, 80, 3), dtype=np.uint8)
    img[:20, :40] = (0, 0, 255)      # TL RED
    img[:20, 40:] = (0, 200, 0)      # TR GREEN
    img[20:, :40] = (255, 0, 0)      # BL BLUE
    img[20:, 40:] = (0, 255, 255)    # BR YELLOW
    for angle in (0, 90, 180, 270):
        rotated = rotate_cv2_frame(img, angle)
        expected_shape = (80, 40) if angle % 180 == 90 else (40, 80)
        assert rotated.shape[:2] == expected_shape
        assert _corners(rotated) == _expected_corners_cw(angle)


# ---------------------------------------------------------------------------
# 2. Schema migration, storage & RPC contract tests
# ---------------------------------------------------------------------------


def test_legacy_db_auto_migrates_user_rotation_column(tmp_path: Path):
    project_root = tmp_path / "legacy"
    project_root.mkdir()
    db_path = project_root / "project.db"
    # Create minimal legacy videos table without user_rotation
    with sqlite3.connect(db_path) as conn:
        conn.executescript(
            """
            CREATE TABLE projects (
                id TEXT PRIMARY KEY, name TEXT NOT NULL, root_path TEXT NOT NULL,
                language TEXT NOT NULL DEFAULT 'zh-CN', theme_mode TEXT NOT NULL DEFAULT 'system',
                created_at TEXT NOT NULL, updated_at TEXT NOT NULL
            );
            CREATE TABLE videos (
                id TEXT PRIMARY KEY, project_id TEXT NOT NULL, source_path TEXT NOT NULL,
                source_size_bytes INTEGER NOT NULL, source_mtime_ns INTEGER NOT NULL,
                duration_ms INTEGER, width INTEGER, height INTEGER, fps REAL,
                video_codec TEXT, audio_codec TEXT, status TEXT NOT NULL DEFAULT 'linked',
                created_at TEXT NOT NULL, updated_at TEXT NOT NULL
            );
            INSERT INTO projects VALUES ('p1', 'Legacy', 'root', 'zh-CN', 'system', '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z');
            INSERT INTO videos VALUES ('v1', 'p1', '/missing.mp4', 100, 1, 5000, 1920, 1080, 30.0, 'h264', 'aac', 'linked', '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z');
            """
        )
    store = ProjectStore(project_root)
    store.initialize()
    video = store.video("v1")
    assert video is not None
    assert video["user_rotation"] == 0
    assert video["rotation"] == 0


def test_set_video_user_rotation_rpc_contract_caches_and_compatibility(tmp_path: Path):
    ffmpeg, _ = _ffmpeg_or_skip()
    source = _make_quadrant_video(tmp_path / "game.mp4", ffmpeg, width=320, height=180)
    project_root = tmp_path / "project"
    service = EngineService()
    service.handle("create_project", {"name": "旋转契约", "root_path": str(project_root)})
    linked = service.handle("link_video", {"project_root": str(project_root), "video_path": str(source)})
    video_id = linked["video"]["id"]
    store = ProjectStore(project_root)

    # Save ROI & create fake cached artifacts
    store.save_roi(video_id, {"x1": 20, "y1": 20, "x2": 180, "y2": 140})
    stale_preview = store.root / "artifacts" / "previews" / f"{video_id}_stale_1000ms.jpg"
    stale_proxy = store.root / "artifacts" / "proxies" / f"{video_id}_stale.mp4"
    stale_portrait = store.root / "artifacts" / "portrait_previews" / "abc" / "preview.mp4"
    stale_portrait.parent.mkdir(parents=True, exist_ok=True)
    for p in (stale_preview, stale_proxy, stale_portrait):
        p.write_bytes(b"stale")

    # Reject invalid rotation angles
    with pytest.raises(ProtocolError) as err:
        service.handle("set_video_user_rotation", {
            "project_root": str(project_root), "video_id": video_id, "user_rotation": 45,
        })
    assert err.value.code == "INVALID_REQUEST"

    # Rotate 90° without candidates: swaps dimensions, clears ROI & caches, keeps source_rotation=0
    res90 = service.handle("set_video_user_rotation", {
        "project_root": str(project_root), "video_id": video_id, "user_rotation": 90,
    })
    assert res90["changed"] is True
    assert res90["roi_cleared"] is True
    assert res90["candidates_cleared"] == 0
    assert res90["video"]["rotation"] == 0
    assert res90["video"]["user_rotation"] == 90
    assert (res90["video"]["width"], res90["video"]["height"]) == (180, 320)
    assert store.active_roi(video_id) is None
    assert not stale_preview.exists()
    assert not stale_proxy.exists()
    assert not stale_portrait.exists()

    # open_project must NOT falsely treat user_rotation=90 as orientation_wrong
    reopened = service.handle("open_project", {"project_root": str(project_root)})
    assert "orientation_corrected" not in reopened
    assert reopened["videos"][0]["user_rotation"] == 90
    assert (reopened["videos"][0]["width"], reopened["videos"][0]["height"]) == (180, 320)

    # get_project_details reports effective width/height + rotation + user_rotation + effective_rotation
    details = service.handle("get_project_details", {"project_root": str(project_root)})
    vdetail = details["videos"][0]
    assert (vdetail["width"], vdetail["height"]) == (180, 320)
    assert vdetail["rotation"] == 0
    assert vdetail["user_rotation"] == 90
    assert vdetail["effective_rotation"] == 270

    # relink_video_source (moved identical file) preserves user_rotation & swapped size
    moved = tmp_path / "moved_game.mp4"
    source.rename(moved)
    relinked_src = service.handle("relink_video_source", {
        "project_root": str(project_root), "video_id": video_id, "new_path": str(moved),
    })
    assert relinked_src["video"]["user_rotation"] == 90
    assert (relinked_src["video"]["width"], relinked_src["video"]["height"]) == (180, 320)

    # cleanup_artifacts preserves user_rotation
    service.handle("cleanup_artifacts", {"project_root": str(project_root)})
    assert store.video(video_id)["user_rotation"] == 90

    # Add a candidate; rotating without clear_analysis must require confirmation
    store.replace_candidates(video_id, [{
        "id": "cand-rot-1",
        "video_id": video_id,
        "event_time_ms": 1000,
        "default_start_ms": 0,
        "default_end_ms": 1500,
        "review_start_ms": 0,
        "review_end_ms": 1500,
        "detector_version": "test",
        "score": 0.9,
        "confidence": "high",
        "evidence_json": "{}",
    }])
    with pytest.raises(ProtocolError) as confirm_err:
        service.handle("set_video_user_rotation", {
            "project_root": str(project_root), "video_id": video_id, "user_rotation": 180,
        })
    assert confirm_err.value.code == "ANALYSIS_CLEAR_CONFIRMATION_REQUIRED"
    assert store.video(video_id)["user_rotation"] == 90
    assert len(store.list_candidates(video_id)) == 1

    # Confirmed rotation clears candidates and updates dimensions back to 320x180
    res180 = service.handle("set_video_user_rotation", {
        "project_root": str(project_root),
        "video_id": video_id,
        "user_rotation": 180,
        "clear_analysis": True,
    })
    assert res180["candidates_cleared"] == 1
    assert res180["video"]["user_rotation"] == 180
    assert (res180["video"]["width"], res180["video"]["height"]) == (320, 180)
    assert store.list_candidates(video_id) == []


# ---------------------------------------------------------------------------
# 3. Command builder & HDR filter ordering tests
# ---------------------------------------------------------------------------


def test_pipeline_and_export_commands_honour_user_rotation_and_hdr_order(monkeypatch):
    monkeypatch.setattr(export, "resolve_media_tool", lambda name: name)
    cmds = analysis.build_pipeline_commands(
        repo_root=Path("."),
        source_video=Path("src.mp4"),
        proxy_video=Path("proxy.mp4"),
        model_path=Path("model.pt"),
        coarse_detections=Path("c.json"),
        coarse_candidates=Path("cand.json"),
        refined_output=Path("ref.json"),
        proxy_roi=[10, 10, 100, 100],
        source_roi=[20, 20, 200, 200],
        cache_dir=Path("cache"),
        user_rotation=90,
    )
    assert "--user-rotation" in cmds[0] and cmds[0][cmds[0].index("--user-rotation") + 1] == "90"
    # scan_video reads already-rotated proxy; must NOT double-rotate
    assert "--user-rotation" not in cmds[1]
    assert "--user-rotation" in cmds[3] and cmds[3][cmds[3].index("--user-rotation") + 1] == "90"

    rim_cmd = analysis.build_rim_check_command(
        Path("."), Path("src.mp4"), Path("model.pt"), Path("in.json"), Path("out.json"),
        user_rotation=270,
    )
    assert "--user-rotation" in rim_cmd and rim_cmd[rim_cmd.index("--user-rotation") + 1] == "270"

    # HDR tonemap must precede rotation filter, which must precede portrait/scale
    clip_cmd = export.build_clip_command(
        Path("src.mp4"), 0, 1000, Path("out.mp4"), "libx264",
        frame_size=(640, 360), tonemap=True, has_audio=False, user_rotation=90,
    )
    vf = clip_cmd[clip_cmd.index("-vf") + 1]
    assert vf.index(hdr.TONEMAP_FILTER) < vf.index(",transpose=1") < vf.index(",scale=")

    # Effect command with tonemap + user_rotation + portrait
    spec = export.effect_spec(
        {
            "event_time_ms": 2000, "review_start_ms": 0, "review_end_ms": 4000,
            "width": 640, "height": 360, "fps": 15, "has_audio": False,
            "rim": {"x": 320, "y": 180, "width": 60}, "trail": [],
        },
        "replay",
    )
    effect_cmd = export.build_clip_command(
        Path("src.mp4"), 0, 4000, Path("out.mp4"), "libx264",
        effect=spec, tonemap=True, has_audio=False, user_rotation=270,
    )
    graph = effect_cmd[effect_cmd.index("-filter_complex") + 1]
    assert graph.count("transpose=2") == 2
    assert graph.index(hdr.TONEMAP_FILTER) < graph.index("transpose=2") < graph.index("crop=")

    # Portrait preview cache key changes with user_rotation
    base_video = {
        "source_fingerprint": "fp", "source_size_bytes": 100, "source_mtime_ns": 1,
        "width": 320, "height": 180, "rotation": 0, "user_rotation": 0,
    }
    rot_video = {**base_video, "width": 180, "height": 320, "user_rotation": 90}
    cand = {
        "id": "c1", "video_id": "v1", "event_time_ms": 1000,
        "review_start_ms": 0, "review_end_ms": 2000, "rim": None, "manual": True, "trail": [], "tags": [],
    }
    k0 = portrait_previews.content_key([cand], {"v1": base_video}, "merge", "none", ["m"])
    k90 = portrait_previews.content_key([cand], {"v1": rot_video}, "merge", "none", ["m"])
    assert k0 != k90


# ---------------------------------------------------------------------------
# 4. Real FFmpeg E2E tests (0/90/180/270 + container rotate + user rotate)
# ---------------------------------------------------------------------------


@pytest.mark.parametrize("user_rotation", [0, 90, 180, 270])
def test_real_ffmpeg_e2e_plain_source_all_user_rotations(tmp_path: Path, user_rotation: int):
    ffmpeg, ffprobe = _ffmpeg_or_skip()
    source = _make_quadrant_video(tmp_path / f"plain_{user_rotation}.mp4", ffmpeg, width=320, height=180, duration=2.0)
    project_root = tmp_path / f"proj_{user_rotation}"
    service = EngineService()
    service.handle("create_project", {"name": f"rot-{user_rotation}", "root_path": str(project_root)})
    linked = service.handle("link_video", {"project_root": str(project_root), "video_path": str(source)})
    video_id = linked["video"]["id"]

    if user_rotation:
        service.handle("set_video_user_rotation", {
            "project_root": str(project_root), "video_id": video_id, "user_rotation": user_rotation,
        })

    expected_w, expected_h = (180, 320) if user_rotation % 180 == 90 else (320, 180)
    expected_corners = _expected_corners_cw(user_rotation)

    # 1) extract_preview
    preview = service.handle("extract_preview", {
        "project_root": str(project_root), "video_id": video_id, "time_ms": 500,
    })
    prev_img = cv2.imread(preview["path"])
    assert prev_img is not None
    ph, pw = prev_img.shape[:2]
    assert (pw > ph) == (expected_w > expected_h)
    assert _corners(prev_img) == expected_corners

    # 2) create_proxy.py
    proxy_out = tmp_path / f"proxy_{user_rotation}.mp4"
    repo_root = Path(__file__).resolve().parents[1]
    subprocess.run(
        [
            sys.executable, str(repo_root / "scripts" / "create_proxy.py"),
            "--video", str(source), "--output", str(proxy_out),
            "--width", "320", "--height", "320", "--fps", "5",
            "--user-rotation", str(user_rotation),
        ],
        check=True,
    )
    px_w, px_h, px_rot, px_frame = _probe_first_frame(proxy_out, ffprobe)
    assert (px_w, px_h) == (expected_w, expected_h)
    assert px_rot == 0
    assert _corners(px_frame) == expected_corners

    # 3) export_goal_clips (separate + merge)
    candidates = [
        {
            "id": "c1", "source_path": str(source), "event_time_ms": 500,
            "review_start_ms": 0, "review_end_ms": 900,
            "width": expected_w, "height": expected_h, "fps": 10.0,
            "has_audio": False, "tonemap": False, "user_rotation": user_rotation,
        },
        {
            "id": "c2", "source_path": str(source), "event_time_ms": 1500,
            "review_start_ms": 1100, "review_end_ms": 1900,
            "width": expected_w, "height": expected_h, "fps": 10.0,
            "has_audio": False, "tonemap": False, "user_rotation": user_rotation,
        },
    ]
    sep = export.export_goal_clips(candidates[:1], tmp_path / f"sep_{user_rotation}", "separate")
    sw, sh, srot, sframe = _probe_first_frame(Path(sep["files"][0]), ffprobe)
    assert (sw, sh) == (expected_w, expected_h)
    assert srot == 0
    assert _corners(sframe) == expected_corners

    merged = export.export_goal_clips(candidates, tmp_path / f"mrg_{user_rotation}", "merge")
    mw, mh, mrot, mframe = _probe_first_frame(Path(merged["files"][0]), ffprobe)
    assert (mw, mh) == (expected_w, expected_h)
    assert mrot == 0
    assert _corners(mframe) == expected_corners


@pytest.mark.parametrize(
    "display_rotation_ccw,user_rotation_cw,expected_total_cw",
    [
        (-90, 90, 180),   # container rotate=90 CW + user 90° CW => 180°
        (-90, 270, 0),    # container rotate=90 CW + user 270° CW => 0°
        (90, 90, 0),      # container rotate=-90 (90 CCW) + user 90° CW => 0°
    ],
)
def test_real_ffmpeg_e2e_container_rotation_plus_user_rotation(
    tmp_path: Path,
    monkeypatch,
    display_rotation_ccw: int,
    user_rotation_cw: int,
    expected_total_cw: int,
):
    ffmpeg, ffprobe = _ffmpeg_or_skip()
    source = _make_quadrant_video(
        tmp_path / f"dm_{display_rotation_ccw}_{user_rotation_cw}.mp4",
        ffmpeg,
        width=320,
        height=180,
        duration=2.0,
        display_rotation_ccw=display_rotation_ccw,
    )
    project_root = tmp_path / f"proj_dm_{display_rotation_ccw}_{user_rotation_cw}"
    service = EngineService()
    service.handle("create_project", {"name": "组合旋转", "root_path": str(project_root)})
    linked = service.handle("link_video", {"project_root": str(project_root), "video_path": str(source)})
    video = linked["video"]
    # Container display matrix rotates 320x180 -> 180x320
    assert video["rotation"] == display_rotation_ccw
    assert (video["width"], video["height"]) == (180, 320)

    rotated = service.handle("set_video_user_rotation", {
        "project_root": str(project_root),
        "video_id": video["id"],
        "user_rotation": user_rotation_cw,
    })["video"]
    # After adding 90° or 270° user rotation on top of 90° container rotation => landscape 320x180!
    assert rotated["rotation"] == display_rotation_ccw
    assert rotated["user_rotation"] == user_rotation_cw
    assert (rotated["width"], rotated["height"]) == (320, 180)
    expected_corners = _expected_corners_cw(expected_total_cw)

    # 1) extract_preview
    preview = service.handle("extract_preview", {
        "project_root": str(project_root), "video_id": video["id"], "time_ms": 500,
    })
    prev_img = cv2.imread(preview["path"])
    assert prev_img is not None
    assert prev_img.shape[1] > prev_img.shape[0]
    assert _corners(prev_img) == expected_corners

    # 2) create_proxy.py
    proxy_out = tmp_path / f"proxy_dm_{display_rotation_ccw}_{user_rotation_cw}.mp4"
    repo_root = Path(__file__).resolve().parents[1]
    subprocess.run(
        [
            sys.executable, str(repo_root / "scripts" / "create_proxy.py"),
            "--video", str(source), "--output", str(proxy_out),
            "--width", "320", "--height", "320", "--fps", "5",
            "--user-rotation", str(user_rotation_cw),
        ],
        check=True,
    )
    pw, ph, prot, pframe = _probe_first_frame(proxy_out, ffprobe)
    assert (pw, ph) == (320, 180)
    assert prot == 0
    assert _corners(pframe) == expected_corners

    # 3) cv2 reading + rotate_cv2_frame matches ffmpeg pixel-for-pixel in orientation
    cap = cv2.VideoCapture(str(source))
    ok, raw_cv_frame = cap.read()
    cap.release()
    assert ok
    cv_rotated = rotate_cv2_frame(raw_cv_frame, user_rotation_cw)
    assert cv_rotated.shape[:2] == (180, 320)
    assert _corners(cv_rotated) == expected_corners

    # 4) merge export
    candidates = [
        {
            "id": "c1", "source_path": str(source), "event_time_ms": 500,
            "review_start_ms": 0, "review_end_ms": 900,
            "width": 320, "height": 180, "fps": 10.0,
            "has_audio": False, "tonemap": False, "user_rotation": user_rotation_cw,
        },
        {
            "id": "c2", "source_path": str(source), "event_time_ms": 1500,
            "review_start_ms": 1100, "review_end_ms": 1900,
            "width": 320, "height": 180, "fps": 10.0,
            "has_audio": False, "tonemap": False, "user_rotation": user_rotation_cw,
        },
    ]
    merged = export.export_goal_clips(
        candidates, tmp_path / f"mrg_dm_{display_rotation_ccw}_{user_rotation_cw}", "merge"
    )
    mw, mh, mrot, mframe = _probe_first_frame(Path(merged["files"][0]), ffprobe)
    assert (mw, mh) == (320, 180)
    assert mrot == 0
    assert _corners(mframe) == expected_corners

    # 5) 9:16 portrait follow export (stub YOLO boxes, run REAL PortraitTracker frame rotation + ffmpeg)
    class _EmptyBoxList:
        def __iter__(self):
            return iter(())

    class _EmptyResult:
        boxes = _EmptyBoxList()
        names = {}

    class _StubModel:
        def predict(self, frame, **kwargs):
            # Assert PortraitTracker feeds the already-rotated landscape 320x180 frame!
            assert frame.shape[:2] == (180, 320)
            assert _corners(frame) == expected_corners
            return [_EmptyResult()]

    stub_model = _StubModel()
    monkeypatch.setattr(
        "engine.python.basketball_engine.adapters.portrait._load_portrait_models",
        lambda *args, **kwargs: (stub_model, "cpu", stub_model, "cpu", None, "cpu"),
    )
    # Center-left crop (focus on left half): top-left and bottom-left quadrants stay upright!
    portrait_res = export.export_goal_clips(
        [candidates[0]],
        tmp_path / f"portrait_dm_{display_rotation_ccw}_{user_rotation_cw}",
        "separate",
        framing="portrait_916",
    )
    port_w, port_h, port_rot, port_frame = _probe_first_frame(Path(portrait_res["files"][0]), ffprobe)
    assert (port_w, port_h) == (1080, 1920)
    assert port_rot == 0
    # Center crop of the 320x180 quadrant frame spans x=[110..210], crossing the vertical center at x=160!
    # So TL/TR/BL/BR of the 1080x1920 portrait output must STILL match the 4 upright quadrants!
    assert _corners(port_frame) == expected_corners
