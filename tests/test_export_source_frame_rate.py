import json
import subprocess
from fractions import Fraction
from pathlib import Path

import pytest

from engine.python.basketball_engine.adapters import export
from engine.python.basketball_engine.protocol import ProtocolError
from tests.test_export_adapter import _ffmpeg_or_skip
from tests.test_export_overlap import candidate
from tests.test_export_seam_timing import _packet_pts


def _source(tmp_path, name, rate, selection=None):
    ffmpeg, _ = _ffmpeg_or_skip()
    path = tmp_path / name
    subprocess.run([
        ffmpeg, '-v', 'error', '-f', 'lavfi', '-i', f'testsrc2=s=160x120:r={rate}:d=2',
        *(['-vf', f'select={selection}', '-fps_mode', 'vfr'] if selection else []),
        '-c:v', 'libx264', '-bf', '0', '-video_track_timescale', '90000', str(path),
    ], check=True)
    return path


def _record_rates(monkeypatch):
    commands = []
    run = export.run_atomic_ffmpeg

    def record(command, destination, **kwargs):
        commands.append(command)
        if '-r' in command:
            assert Fraction(command[command.index('-r') + 1]) < 1000, command
        return run(command, destination, **kwargs)

    monkeypatch.setattr(export, 'run_atomic_ffmpeg', record)
    return commands


@pytest.mark.parametrize('saved_fps', [30, 90000, None])
def test_saved_or_guessed_clock_does_not_set_merge_rate(tmp_path, monkeypatch, saved_fps):
    first = _source(tmp_path, 'first.mp4', '30')
    high = _source(tmp_path, 'high.mp4', '60000/1001')
    real_probe = export._run_export_probe

    def clock_guess(command, *args, **kwargs):
        result = real_probe(command, *args, **kwargs)
        fields = command[command.index('-show_entries') + 1]
        if command[-1] == str(first) and 'r_frame_rate' in fields:
            if command[command.index('-of') + 1] == 'json':
                data = json.loads(result)
                data['streams'][0]['r_frame_rate'] = '90000/1'
                return json.dumps(data)
            return '90000/1\n'
        return result

    if saved_fps != 90000:
        monkeypatch.setattr(export, '_run_export_probe', clock_guess)
    commands = _record_rates(monkeypatch)
    outcome = export.export_goal_clips([
        candidate(first, 100, 1100, fps=saved_fps, has_audio=False),
        candidate(high, 100, 1100, fps=60000 / 1001, has_audio=False),
    ], tmp_path / 'out', 'merge')
    assert commands[0][commands[0].index('-r') + 1] == '60000/1001'
    assert '-r' not in commands[1]
    assert len(_packet_pts(outcome['files'][0])) == 120


def test_broken_clock_is_rejected_before_encoding_any_clip(tmp_path, monkeypatch, capsys):
    ffmpeg, _ = _ffmpeg_or_skip()
    good = _source(tmp_path, 'good.mp4', '30')
    bad = tmp_path / 'broken-camera.mp4'
    subprocess.run([
        ffmpeg, '-v', 'error', '-i', str(good), '-map', '0:v', '-c', 'copy',
        '-bsf:v', 'setts=ts=N:duration=1', '-video_track_timescale', '90000', str(bad),
    ], check=True)
    commands = _record_rates(monkeypatch)
    with pytest.raises(ProtocolError) as error:
        export.export_goal_clips([
            candidate(good, 0, 1000, fps=30, has_audio=False),
            candidate(bad, 0, 20, fps=90000, has_audio=False),
        ], tmp_path / 'out', 'merge')
    assert error.value.code == 'EXPORT_FAILED'
    assert '该时间段画面异常，无法合并' in error.value.message
    assert '重导原视频' in error.value.message
    captured = capsys.readouterr().err
    assert 'broken-camera.mp4' in captured
    assert '[0, 20]' in captured
    assert commands == []


def test_merge_preserves_variable_intervals_and_real_high_rate(tmp_path, monkeypatch):
    variable = _source(tmp_path, 'variable.mp4', '30', "'not(between(n,9,15))'")
    high = _source(tmp_path, 'high.mp4', '120')
    commands = _record_rates(monkeypatch)
    outcome = export.export_goal_clips([
        candidate(variable, 0, 2000, fps=30, has_audio=False),
        candidate(high, 0, 2000, fps=120, has_audio=False),
    ], tmp_path / 'out', 'merge')
    assert all('-r' not in command for command in commands)
    assert _packet_pts(outcome['clip_files'][0]) == _packet_pts(variable)
    assert len(_packet_pts(outcome['clip_files'][1])) == 240
    assert len(_packet_pts(outcome['files'][0])) == 53 + 240


def test_only_selected_cadence_can_set_the_target(tmp_path, monkeypatch):
    variable = _source(tmp_path, 'variable.mp4', '120', "'gte(n,120)+not(mod(n,4))'")
    normal = _source(tmp_path, 'normal.mp4', '60')
    commands = _record_rates(monkeypatch)
    outcome = export.export_goal_clips([
        candidate(variable, 0, 1000, fps=120, has_audio=False),
        candidate(normal, 0, 1000, fps=60, has_audio=False),
    ], tmp_path / 'out', 'merge')
    assert commands[0][commands[0].index('-r') + 1] == '60/1'
    assert '-r' not in commands[1]
    assert [len(_packet_pts(path)) for path in outcome['clip_files']] == [60, 60]


def test_merge_accepts_avi_with_decode_timestamps_only(tmp_path):
    ffmpeg, ffprobe = _ffmpeg_or_skip()
    avi = tmp_path / 'b-frames.avi'
    subprocess.run([
        ffmpeg, '-v', 'error', '-f', 'lavfi', '-i', 'testsrc2=s=160x120:r=30:d=3',
        '-c:v', 'libx264', '-bf', '3', str(avi),
    ], check=True)
    packets = json.loads(subprocess.check_output([
        ffprobe, '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'packet=pts,dts',
        '-of', 'json', str(avi),
    ]))['packets']
    assert len(packets) == 90 and all('dts' in packet and 'pts' not in packet for packet in packets)
    high = _source(tmp_path, 'high.mp4', '60000/1001')
    outcome = export.export_goal_clips([
        candidate(avi, 500, 1500, fps=30, has_audio=False),
        candidate(high, 0, 1000, fps=60000 / 1001, has_audio=False),
    ], tmp_path / 'out', 'merge')
    clip = export._probe_merge_clip(Path(outcome['files'][0]))
    assert len(clip.pts) == 120 and clip.pts[60] == Fraction(1001, 1000)
    assert clip.duration == Fraction(1001, 500)


def test_merge_keeps_variable_rate_tail_at_the_selected_boundary(tmp_path):
    variable = _source(tmp_path, 'variable.mp4', '30', "'not(eq(mod(n,5),1)+eq(mod(n,5),2))'")
    high = _source(tmp_path, 'high.mp4', '60000/1001')
    end = Fraction(7, 5)
    outcome = export.export_goal_clips([
        candidate(variable, 0, int(end * 1000), fps=30, has_audio=False),
        candidate(high, 0, 1000, fps=60000 / 1001, has_audio=False),
    ], tmp_path / 'out', 'merge')
    source_pts = [pts for pts in _packet_pts(variable) if pts < end]
    output_pts = _packet_pts(outcome['files'][0])
    assert output_pts[:len(source_pts)] == source_pts
    assert output_pts[len(source_pts)] == end
    assert len(output_pts) == len(source_pts) + 60
