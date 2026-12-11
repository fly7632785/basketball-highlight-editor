"""Exercise the Windows command budget while running a real FFmpeg encode."""

import math
import os
from pathlib import Path
import subprocess
from unittest.mock import Mock

import pytest

from engine.python.basketball_engine.adapters import export
from engine.python.basketball_engine.adapters.portrait import PortraitTracker, portrait_filter, SAMPLE_FPS
from tests.test_export_slow_motion import _clip, _probe, _tools_or_skip


@pytest.mark.parametrize(
    "mode,effect,samples,launch_fails",
    [
        pytest.param("separate", "approach", 40, False, id="short-approach"),
        pytest.param("separate", "approach", 310, False, id="long-approach"),
        pytest.param("merge", "approach", 310, False, id="merge-long-approach"),
        pytest.param("separate", "replay", 315, False, id="long-replay"),
        pytest.param("separate", "none", 590, False, id="long-plain"),
        pytest.param("separate", "replay", 315, True, id="long-replay-launch-failure"),
    ],
)
def test_windows_portrait_filter_budget(tmp_path, monkeypatch, mode, effect, samples, launch_fails):
    ffmpeg, ffprobe = _tools_or_skip()
    source = tmp_path / "court.mp4"
    duration = samples / SAMPLE_FPS
    subprocess.run([
        ffmpeg, "-v", "error", "-f", "lavfi", "-i", "testsrc2=size=320x240:rate=10",
        "-f", "lavfi", "-i", "sine=frequency=440:sample_rate=48000",
        "-t", str(duration), "-c:v", "mpeg4", "-c:a", "aac", str(source),
    ], check=True)
    candidate = _clip(
        source, start_ms=0, end_ms=round(duration * 1000), event_ms=2000,
        trail=[[160, 100], [190, 110]],
    )
    candidate["fps"] = 10
    graph = portrait_filter([160 + 80 * math.sin(i / 18) for i in range(samples)], 320, 240)
    spec = export.effect_spec(candidate, effect)
    option = "-filter_complex" if spec else "-vf"
    expected = export.build_clip_command(
        source, 0, candidate["review_end_ms"], tmp_path / "reference.mp4", "mpeg4",
        effect=spec, uniform_audio=effect != "none", portrait=graph, merge=mode == "merge",
    )
    filter_text = expected[expected.index(option) + 1]
    needs_file = samples > 40
    assert (len(filter_text) > 32767) is needs_file
    monkeypatch.setattr(PortraitTracker, "__init__", lambda self, model: None)
    monkeypatch.setattr(PortraitTracker, "track", lambda self, *args: graph)
    monkeypatch.setattr(export, "video_codecs", lambda: ["mpeg4"])
    windows = Mock(wraps=os)
    windows.name = "nt"
    monkeypatch.setattr(export, "os", windows)
    popen = subprocess.Popen
    submitted = []
    scripts = []
    output = tmp_path / "验收 clips"
    output.mkdir()

    def trace(argv, **kwargs):
        if str(argv[0]) == ffmpeg and str(source) in argv:
            length = len(subprocess.list2cmdline(argv).encode("utf-16-le")) // 2 + 1
            assert length <= 32767
            submitted.append(length)
            if needs_file:
                assert option not in argv
                script = Path(argv[argv.index("-/" + option[1:]) + 1])
                assert script.read_bytes() == filter_text.encode("utf-8")
                scripts.append(script)
            else:
                assert argv[argv.index(option) + 1] == filter_text
            if launch_fails:
                raise OSError("synthetic encoder launch failure")
        return popen(argv, **kwargs)

    monkeypatch.setattr(subprocess, "Popen", trace)
    if launch_fails:
        with pytest.raises(OSError, match="synthetic encoder launch failure"):
            export.export_goal_clips([candidate], output, mode, effect=effect, framing="portrait_916")
        assert not list(output.iterdir())
    else:
        result = export.export_goal_clips(
            [candidate], output, mode, effect=effect, framing="portrait_916", temp_dir=tmp_path / "work",
        )
        (filename,) = result["files"]
        if mode == "merge":
            assert Path(filename) == output / "highlights.mp4"
        else:
            assert result["files"] == result["clip_files"]
        assert list(output.iterdir()) == [Path(filename)]
        metadata = _probe(ffprobe, Path(filename))
        video = next(s for s in metadata["streams"] if s["codec_type"] == "video")
        audio = next(s for s in metadata["streams"] if s["codec_type"] == "audio")
        assert (video["width"], video["height"], audio["sample_rate"]) == (1080, 1920, "48000")
        assert float(metadata["format"]["duration"]) == pytest.approx(
            export.output_duration_ms(candidate, spec) / 1000, abs=0.25,
        )
    assert len(submitted) == 1
    assert len(scripts) == int(needs_file) and all(not script.exists() for script in scripts)
