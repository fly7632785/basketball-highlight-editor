import hashlib
import json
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


def _timed_media(path, video, audio_seconds, video_filter="null"):
    if not shutil.which("ffmpeg") or not shutil.which("ffprobe"):
        pytest.skip("ffmpeg and ffprobe are required")
    subprocess.run(
        ["ffmpeg", "-v", "error", "-f", "lavfi", "-i", video,
         "-f", "lavfi", "-i", f"sine=d={audio_seconds}", "-vf", video_filter,
         "-c:v", "mpeg4", "-c:a", "aac", str(path)],
        check=True,
    )
    return path


def _packet_span(path, stream):
    data = json.loads(subprocess.check_output(
        ["ffprobe", "-v", "error", "-select_streams", stream, "-show_entries",
         "packet=pts_time,duration_time", "-of", "json", str(path)]
    ))["packets"]
    return (
        min(float(packet["pts_time"]) for packet in data),
        max(float(packet["pts_time"]) + float(packet.get("duration_time", 0)) for packet in data),
        len(data),
    )


@pytest.fixture
def no_detections(monkeypatch):
    from types import SimpleNamespace

    def init(self, model):
        self.device = "cpu"
        self.model = SimpleNamespace(predict=lambda *args, **kwargs: [SimpleNamespace(boxes=[])])

    monkeypatch.setattr(PortraitTracker, "__init__", init)


def _portrait_preview(engine, source):
    job_id = engine.handle("start_portrait", {"video_path": str(source)})["id"]
    job = _finished(engine, job_id)
    assert job["state"] == "ready", job
    return Path(job["preview_path"])


def _project_portrait_export(engine, source, start_ms, end_ms):
    scope = {"project_root": str(source.parent / "project")}
    engine.handle("create_project", {"root_path": scope["project_root"], "name": "Portrait export"})
    scope["video_id"] = engine.handle("link_video", {**scope, "video_path": str(source)})["video"]["id"]
    engine.handle("create_manual_candidate", {
        **scope, "start_ms": start_ms, "end_ms": end_ms, "event_time_ms": (start_ms + end_ms) // 2,
    })
    job = engine.handle("start_export", {
        **scope, "mode": "separate", "framing": "portrait_916", "resumable": True,
        "output_dir": str(source.parent / "export"),
    })["job"]
    deadline = time.monotonic() + 15
    while job["state"] in {"queued", "running"} and time.monotonic() < deadline:
        time.sleep(.02)
        job = engine.handle("get_job", {**scope, "job_id": job["id"]})["job"]
    assert job["state"] == "completed", job
    export, = engine.handle("list_exports", scope)["exports"]
    output, = export["metadata"]["files"]
    return Path(output)


def test_portrait_keeps_leading_audio_and_both_tracks_on_one_timeline(engine, tmp_path, no_detections):
    source = _timed_media(
        tmp_path / "audio-lead.mp4", "color=blue:s=320x180:r=30:d=2", 3, "setpts=PTS+1/TB"
    )
    output = _portrait_preview(engine, source)
    for stream in ("v:0", "a:0"):
        expected = _packet_span(source, stream)
        actual = _packet_span(output, stream)
        assert actual[:2] == pytest.approx(expected[:2], abs=.04)
        assert actual[2] == expected[2]


@pytest.mark.parametrize("start_ms", [0, 500])
def test_project_portrait_keeps_leading_audio_within_the_selection(engine, tmp_path, no_detections, start_ms):
    source = _timed_media(
        tmp_path / "audio-lead.mp4", "color=blue:s=320x180:r=30:d=2", 3, "setpts=PTS+1/TB"
    )
    output = _project_portrait_export(engine, source, start_ms, 2000)
    video_start, video_end, video_packets = _packet_span(output, "v:0")
    audio_start, audio_end, _ = _packet_span(output, "a:0")
    assert video_packets == 30
    assert video_start == pytest.approx(1 - start_ms / 1000, abs=.01)
    assert video_end == pytest.approx(2 - start_ms / 1000, abs=.01)
    assert audio_start == pytest.approx(0, abs=.025)
    assert audio_end == pytest.approx(video_end, abs=.025)


@pytest.mark.parametrize("project", [False, True], ids=["standalone", "project"])
def test_portrait_mkv_tracks_video_to_eof_and_preserves_audio_tail(engine, tmp_path, no_detections, project):
    source = _timed_media(tmp_path / "landscape-audio-tail.mkv", "color=blue:s=320x180:r=30:d=2", 4)
    if project:
        end_ms = engine.inspect_video({"video_path": str(source)})["duration_ms"]
        output = _project_portrait_export(engine, source, 0, end_ms)
    else:
        output = _portrait_preview(engine, source)
    for stream in ("v:0", "a:0"):
        expected = _packet_span(source, stream)
        actual = _packet_span(output, stream)
        assert actual[:2] == pytest.approx(expected[:2], abs=.04)
        assert abs(actual[2] - expected[2]) <= 1
    assert _packet_span(output, "a:0")[1] - _packet_span(output, "v:0")[1] > 1.9


def test_portrait_rejects_display_portrait_with_wide_encoding(engine, tmp_path, no_detections):
    source = _timed_media(tmp_path / "display-portrait.mp4", "color=blue:s=320x180:r=30:d=1", 1, "setsar=1/4")
    job_id = engine.handle("start_portrait", {"video_path": str(source)})["id"]
    assert _finished(engine, job_id).get("error_code") == "PORTRAIT_LANDSCAPE_REQUIRED"


@pytest.mark.parametrize("project", [False, True], ids=["standalone", "project"])
def test_portrait_accepts_display_landscape_and_preserves_object_shape(engine, tmp_path, no_detections, project):
    import cv2

    source = _timed_media(
        tmp_path / "display-landscape.mp4", "color=black:s=180x320:r=30:d=1", 1,
        "drawbox=x=84:y=136:w=12:h=48:color=white:t=fill,setsar=4/1",
    )
    output = _project_portrait_export(engine, source, 0, 1000) if project else _portrait_preview(engine, source)
    capture = cv2.VideoCapture(str(output))
    try:
        ok, frame = capture.read()
    finally:
        capture.release()
    assert ok and frame.shape[:2] == (1920, 1080)
    _, _, width, height = cv2.boundingRect((frame[:, :, 0] > 128).astype("uint8"))
    assert width / height == pytest.approx(1, abs=.05)


@pytest.mark.parametrize("cadence", ["constant", "variable", "reordered"])
def test_portrait_preserves_the_last_video_frame_duration(
    engine, tmp_path, no_detections, monkeypatch, cadence,
):
    if not shutil.which("ffmpeg") or not shutil.which("ffprobe"):
        pytest.skip("ffmpeg and ffprobe are required")

    source = tmp_path / "source.mp4"
    encode = [
        "ffmpeg", "-v", "error", "-f", "lavfi", "-i", "testsrc2=s=320x180:r=30:d=4",
        "-c:v", "libx264", "-bf", "3" if cadence == "reordered" else "0",
    ]
    if cadence == "variable":
        staged = tmp_path / "staged.mp4"
        subprocess.run(
            [*encode, "-vf", r"select=lt(n\,30)+not(mod(n\,15))", "-fps_mode", "vfr", str(staged)],
            check=True,
        )
        subprocess.run(
            ["ffmpeg", "-v", "error", "-i", str(staged), "-c", "copy", "-bsf:v",
             r"setts=duration=if(eq(N\,35)\,0.5/TB\,DURATION)", str(source)],
            check=True,
        )
    elif cadence == "reordered":
        subprocess.run(
            [*encode, "-vf", r"select=lt(n\,30)+not(mod(n\,3))", "-fps_mode", "vfr", str(source)],
            check=True,
        )
        # Exercise the software encoder as well as a source with decode-order B-frames.
        monkeypatch.setattr("basketball_engine.adapters.standalone_portrait.video_codecs", lambda: ["libx264"])
    else:
        subprocess.run([*encode, str(source)], check=True)

    def probe(path):
        info = json.loads(subprocess.check_output(
            ["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
             "packet=pts_time,duration_time:format=duration", "-of", "json", str(path)]
        ))
        packets = [
            (float(packet["pts_time"]), float(packet.get("duration_time", 0)))
            for packet in info["packets"]
        ]
        return packets, float(info["format"]["duration"])

    input_packets, _ = probe(source)
    if cadence == "reordered":
        assert input_packets != sorted(input_packets)
    expected = sorted(input_packets)
    assert expected[-1][1] > (.03 if cadence == "constant" else .05)
    output_packets, duration = probe(_portrait_preview(engine, source))
    actual = sorted(output_packets)
    assert [pts for pts, _ in actual] == pytest.approx([pts for pts, _ in expected], abs=.0001)
    assert actual[-1][1] == pytest.approx(expected[-1][1], abs=.0001)
    assert duration == pytest.approx(sum(expected[-1]), abs=.001)
