import hashlib
import shutil
import subprocess
import threading
import time
from pathlib import Path

import pytest

from basketball_engine.adapters.analysis import PipelineCancelled
from basketball_engine.adapters.portrait import PortraitTracker, portrait_filter
from basketball_engine.adapters.standalone_portrait import StandalonePortrait
from basketball_engine.service import EngineService


@pytest.fixture
def engine():
    service = EngineService()
    yield service
    service.shutdown()


def _media(path, size):
    if not shutil.which("ffmpeg") or not shutil.which("ffprobe"):
        pytest.skip("ffmpeg and ffprobe are required")
    subprocess.run(
        ["ffmpeg", "-v", "error", "-f", "lavfi", "-i", f"color=blue:s={size}:r=10:d=1.2",
         "-f", "lavfi", "-i", "anullsrc=r=48000", "-shortest", "-c:v", "mpeg4",
         "-c:a", "aac", str(path)],
        check=True,
    )
    return path


def _finished(engine, job_id):
    deadline = time.monotonic() + 15
    while time.monotonic() < deadline:
        job = engine.handle("portrait_status", {"job_id": job_id})
        if job["state"] != "running":
            return job
        time.sleep(.02)
    pytest.fail("portrait conversion did not finish")


def test_portrait_preview_is_the_export_and_never_overwrites(engine, tmp_path, monkeypatch):
    source = _media(tmp_path / "clip.mp4", "320x180")
    digest = hashlib.sha256(source.read_bytes()).hexdigest()
    mtime = source.stat().st_mtime_ns
    monkeypatch.setattr(PortraitTracker, "__init__", lambda self, model: None)

    def track(self, candidate, cancelled, progress):
        assert candidate["review_start_ms"] == 0 and candidate["manual"]
        assert "event_time_ms" not in candidate and "rim" not in candidate
        assert candidate["review_end_ms"] == 1200
        self.last_composition = {"sources": ["hoop", "ball"]}
        return portrait_filter([110, 160, 210], 320, 180)

    monkeypatch.setattr(PortraitTracker, "track", track)
    job_id = engine.handle("start_portrait", {"video_path": str(source)})["id"]
    ready = _finished(engine, job_id)
    preview = Path(ready["preview_path"])
    assert ready["state"] == "ready" and not ready["no_tracking"]
    info = engine.inspect_video({"video_path": str(preview)})
    assert (info["width"], info["height"], info["audio_codec"]) == (1080, 1920, "aac")
    assert info["duration_ms"] == pytest.approx(1200, abs=100)
    assert not list(tmp_path.glob("*.db"))

    preferred = tmp_path / "clip-9x16.mp4"
    preferred.write_bytes(b"existing")
    args = {"job_id": job_id, "output_directory": str(tmp_path / "missing")}
    engine.handle("save_portrait", args)
    failed = _finished(engine, job_id)
    assert failed["state"] == "failed" and failed["error_code"] == "PORTRAIT_SAVE_FAILED"
    assert failed["preview_path"] == str(preview)
    args["output_directory"] = str(tmp_path)
    saving = threading.Event()
    resume = threading.Event()
    check = StandalonePortrait._check

    def pause_before_publish(job):
        if job.stage == "saving" and list(tmp_path.glob(".bhe-portrait-*.part")):
            saving.set()
            assert resume.wait(5)
        check(job)

    with monkeypatch.context() as patch:
        patch.setattr(StandalonePortrait, "_check", staticmethod(pause_before_publish))
        engine.handle("save_portrait", args)
        try:
            assert saving.wait(5)
            assert engine.handle("cancel_portrait", {"job_id": job_id})["cancel_requested"]
        finally:
            resume.set()
        cancelled = _finished(engine, job_id)
        assert cancelled["state"] == "cancelled" and cancelled["preview_path"] == str(preview)
        assert not (tmp_path / "clip-9x16_2.mp4").exists()
    engine.handle("save_portrait", args)
    delivered = _finished(engine, job_id)
    exported = tmp_path / "clip-9x16_2.mp4"
    assert delivered["state"] == "completed" and delivered["output_path"] == str(exported)
    assert preferred.read_bytes() == b"existing"
    assert exported.read_bytes() == preview.read_bytes()
    assert not list(tmp_path.glob(".bhe-portrait-*"))
    assert hashlib.sha256(source.read_bytes()).hexdigest() == digest
    assert source.stat().st_mtime_ns == mtime
    engine.handle("close_portrait", {"job_id": job_id})
    assert not preview.exists()


@pytest.mark.parametrize("size", ["180x320", "180x180"])
def test_reject_non_landscape_before_tracking(engine, tmp_path, monkeypatch, size):
    source = _media(tmp_path / "clip.mp4", size)
    monkeypatch.setattr(PortraitTracker, "__init__", lambda *_: pytest.fail("detector loaded"))
    job_id = engine.handle("start_portrait", {"video_path": str(source)})["id"]
    assert _finished(engine, job_id) == {
        "id": job_id, "state": "failed", "stage": "inspect",
        "progress": 0., "error_code": "PORTRAIT_LANDSCAPE_REQUIRED",
    }


def test_reject_display_portrait_even_when_encoded_landscape(engine, tmp_path, monkeypatch):
    source = _media(tmp_path / "landscape.mp4", "320x180")
    rotated = tmp_path / "rotated.mp4"
    subprocess.run(
        ["ffmpeg", "-v", "error", "-display_rotation:v:0", "90",
         "-i", str(source), "-c", "copy", str(rotated)],
        check=True,
    )
    monkeypatch.setattr(PortraitTracker, "__init__", lambda *_: pytest.fail("detector loaded"))
    job_id = engine.handle("start_portrait", {"video_path": str(rotated)})["id"]
    assert _finished(engine, job_id)["error_code"] == "PORTRAIT_LANDSCAPE_REQUIRED"


def test_cancel_tracking_and_retry_with_no_ball(engine, tmp_path, monkeypatch):
    source = _media(tmp_path / "clip.mp4", "320x180")
    monkeypatch.setattr(PortraitTracker, "__init__", lambda self, model: None)

    def wait_for_cancel(self, candidate, cancelled, progress):
        deadline = time.monotonic() + 10
        while not cancelled() and time.monotonic() < deadline:
            time.sleep(.01)
        if cancelled():
            raise PipelineCancelled()
        pytest.fail("cancellation was not delivered")

    monkeypatch.setattr(PortraitTracker, "track", wait_for_cancel)
    job_id = engine.handle("start_portrait", {"video_path": str(source)})["id"]
    assert engine.handle("cancel_portrait", {"job_id": job_id})["cancel_requested"]
    cancelled = _finished(engine, job_id)
    assert cancelled["state"] == "cancelled" and "preview_path" not in cancelled

    def static(self, candidate, cancelled, progress):
        self.last_composition = {"sources": ["hoop"]}
        return portrait_filter([160], 320, 180)

    monkeypatch.setattr(PortraitTracker, "track", static)
    job_id = engine.handle("start_portrait", {"video_path": str(source)})["id"]
    ready = _finished(engine, job_id)
    assert ready["state"] == "ready" and ready["no_tracking"]
