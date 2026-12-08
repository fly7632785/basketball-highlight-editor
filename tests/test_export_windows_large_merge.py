"""Synthetic Windows large-export acceptance; run with pytest on either platform."""
import os
import subprocess
from fractions import Fraction
from pathlib import Path
from unittest.mock import Mock

import pytest

from engine.python.basketball_engine.adapters import export
from tests.test_export_adapter import _ffmpeg_or_skip


def _windows_units(argv):
    return len(subprocess.list2cmdline(argv).encode("utf-16-le")) // 2 + 1


@pytest.fixture(scope="module")
def synthetic_merge_sources(tmp_path_factory):
    ffmpeg, _ = _ffmpeg_or_skip()
    folder = tmp_path_factory.mktemp("synthetic-sources")
    encoders = subprocess.check_output([ffmpeg, "-hide_banner", "-encoders"], text=True)
    codec = next(name for name in ("libx264", "libopenh264", "mpeg4") if name in encoders)
    sources = []
    for i in range(14):
        path = folder / f"source-{i:02}.mp4"
        rate = 44100 if i % 2 else 48000
        has_audio = i % 4 != 0
        color = f"0x{(16 + 16 * i):02x}40a0"
        audio = ["-f", "lavfi", "-i", f"sine=frequency={400 + i * 30}:sample_rate={rate}:duration=12",
                 "-c:a", "aac", "-ac", "2"] if has_audio else []
        subprocess.run([
            ffmpeg, "-v", "error", "-f", "lavfi", "-i", f"color={color}:size=96x64:rate=12:duration=12",
            *audio, "-vf", "setsar=4/3", "-c:v", codec, str(path),
        ], check=True)
        sources.append((path, has_audio))
    return ffmpeg, codec, sources


@pytest.mark.parametrize("effect", ["none", "approach"])
def test_large_windows_merge(tmp_path, monkeypatch, synthetic_merge_sources, effect):
    ffmpeg, codec, sources = synthetic_merge_sources
    output_dir = tmp_path / ("临时 片段 🏀 " + "x" * max(0, 100 - len(str(tmp_path))))
    work_dir = tmp_path / ("工作 Temp 🏀 " + "x" * max(0, 100 - len(str(tmp_path))))
    output_dir.mkdir()
    work_dir.mkdir()
    candidates = []
    for i in range(152):
        source, has_audio = sources[i % 14]
        start_ms = (i // 14) * 1000
        candidates.append(dict(
            source_path=str(source), review_start_ms=start_ms, review_end_ms=start_ms + 500,
            event_time_ms=start_ms + 250, width=96, height=64, fps=12, has_audio=has_audio,
            manual=i % 2 == 1,
        ))

    submitted = []
    attempted = []
    popen = subprocess.Popen
    run_atomic = export.run_atomic_ffmpeg

    def guarded_popen(argv, **kwargs):
        if "-copyts" in argv and str(argv[0]) == ffmpeg:
            submitted.append(argv.copy())
            if os.name != "nt" and _windows_units(argv) > 32_767:
                raise OSError(206, "The filename or extension is too long")
        return popen(argv, **kwargs)

    def trace(command, output_path, **kwargs):
        if "-copyts" in command:
            attempted.append(command.copy())
        return run_atomic(command, output_path, **kwargs)

    windows = Mock(wraps=os)
    windows.name = "nt"
    monkeypatch.setattr(export, "os", windows)
    monkeypatch.setattr(export, "video_codecs", lambda: [codec])
    monkeypatch.setattr(export, "run_atomic_ffmpeg", trace)
    monkeypatch.setattr(subprocess, "Popen", guarded_popen)

    result = export.export_goal_clips(candidates, output_dir, "merge", effect=effect, temp_dir=work_dir)
    assert len(result["clip_files"]) == 152
    assert len(result["files"]) == 1
    expected_branch = "-safe" if effect == "none" else "-itsoffset"
    assert expected_branch in attempted[0]
    assert attempted[0].count("-i") >= 152
    assert all(_windows_units(argv) <= 32_767 for argv in submitted)
    assert submitted[-1].count("-i") == 1
    assert submitted[-1][submitted[-1].index("-c:v") + 1] == "copy"
    assert any("pcm_s24le" in argv for argv in submitted[:-1])
    assert all(Path(path).parent == work_dir for path in result["clip_files"])
    batch_paths = [Path(argv[-1]) for argv in submitted[:-1]]
    assert batch_paths and all(path.is_relative_to(work_dir) for path in batch_paths)
    assert not list(work_dir.glob("bhe-merge-*"))

    actual_path = Path(result["files"][0])
    assert actual_path.parent == output_dir
    actual = export._probe_merge_clip(actual_path)
    expected_pts = []
    elapsed = Fraction(0)
    for path in result["clip_files"]:
        clip = export._probe_merge_clip(Path(path))
        expected_pts.extend(elapsed + pts - clip.pts[0] for pts in clip.pts)
        elapsed += clip.duration
    assert len(actual.pts) == len(expected_pts) == 912
    assert max(abs(a - b) for a, b in zip(actual.pts, expected_pts)) <= Fraction(1, 60000)
    assert abs(actual.end - elapsed) <= Fraction(1, 60000)
    assert result["duration_ms"] == round(elapsed * 1000)
    assert Fraction(actual.audio["start_time"]) == 0
    assert abs(Fraction(actual.audio["duration"]) - elapsed) <= Fraction(1024, 48000)
    assert actual.audio["channel_layout"] == "stereo"

    # Each source has a unique luma. Check the frame at each clip's start to detect reordered batches.
    luma = subprocess.check_output([
        ffmpeg, "-v", "error", "-i", str(actual_path), "-an", "-vf", "crop=16:16,scale=1:1,format=gray",
        "-fps_mode", "passthrough", "-f", "rawvideo", "-",
    ])
    assert len(luma) == 912
    source_levels = [luma[i * 6] for i in range(14)]
    assert all(right > left for left, right in zip(source_levels, source_levels[1:]))
    assert all(abs(luma[i * 6] - source_levels[i % 14]) <= 4 for i in range(152))
    # Decode the output once and check both sides of the central batch seam.
    pcm = subprocess.check_output([
        ffmpeg, "-v", "error", "-i", str(actual_path), "-map", "0:a:0", "-ac", "1",
        "-c:a", "pcm_s16le", "-f", "s16le", "-",
    ])

    def peak_at(time):
        start = round(time * 48000) * 2
        samples = pcm[start:start + 960]
        assert len(samples) == 960
        return max(abs(int.from_bytes(samples[i:i + 2], "little", signed=True)) for i in range(0, len(samples), 2))

    for index in (75, 76, 77, 78):
        middle = expected_pts[index * 6] + Fraction(1, 4)
        if candidates[index]["has_audio"]:
            assert peak_at(middle) > 500
        else:
            assert peak_at(middle) < 30
    seam = expected_pts[76 * 6]
    assert peak_at(seam - Fraction(1, 20)) > 500
    assert peak_at(seam + Fraction(1, 20)) > 500


@pytest.mark.parametrize("cancel", [False, True])
def test_large_merge_batch_cleanup(tmp_path, monkeypatch, cancel):
    import tempfile

    source = tmp_path / "input.mp4"
    target = tmp_path / "existing.mp4"
    target.write_bytes(b"previous")
    fmt = {"width": 96, "height": 64, "time_base": "1/60000", "sample_aspect_ratio": "1:1"}
    clip = export.MergeClip(source, fmt, (Fraction(0),), Fraction(1), None, True)
    monkeypatch.setattr(export, "_probe_merge_clip", lambda path, **_: export.replace(clip, path=path))
    monkeypatch.setattr(tempfile, "tempdir", str(tmp_path))
    scratch = []

    def run(command, path, **kwargs):
        if path == target:
            raise export._WindowsCommandTooLong()
        scratch.append(path.parent)
        path.write_bytes(b"staged")
        if len(scratch) == 2:
            if cancel:
                raise export.PipelineCancelled("JOB_CANCELLED")
            raise OSError("batch failed")

    monkeypatch.setattr(export, "run_atomic_ffmpeg", run)
    expected = export.PipelineCancelled if cancel else OSError
    with pytest.raises(expected, match="JOB_CANCELLED" if cancel else "batch failed"):
        export._merge_encoded_clips([source] * 4, target, ["libx264"], False, None, None)
    assert len(scratch) == 2
    assert not scratch[0].exists()
    assert target.read_bytes() == b"previous"
