"""导出永远不能覆盖原视频：保存名不写扩展名、或经过符号链接时，补全后的最终路径也要检查。"""

import hashlib
import os
import shutil
import subprocess
from pathlib import Path
from unittest.mock import Mock

import pytest

from engine.python.basketball_engine.adapters import export
from engine.python.basketball_engine.media_tools import resolve_media_tool
from engine.python.basketball_engine.protocol import ProtocolError
from engine.python.basketball_engine.service import EngineService
from engine.python.basketball_engine.storage import ProjectStore


def _ffmpeg_or_skip() -> str:
    ffmpeg = resolve_media_tool("ffmpeg")
    if not shutil.which(ffmpeg):
        pytest.skip("需要 ffmpeg")
    return ffmpeg


@pytest.mark.parametrize(("registered", "requested"), [
    ("HIGHLIGHTS.MP4", "highlights.mp4"),
    ("café.mp4", "cafe\u0301.mp4"),
    ("MÉDIA/HIGHLIGHTS.MP4", "me\u0301dia/highlights.mp4"),
    ("registered.mp4", "unrelated.mp4"),
])
def test_offline_source_path_uses_destination_filesystem(tmp_path, registered, requested):
    source = tmp_path / registered
    target = tmp_path / requested
    source.parent.mkdir(parents=True, exist_ok=True)
    source.write_bytes(b"original")
    same_name = target.exists() and target.samefile(source)
    if source.parent == tmp_path:
        held = source.rename(tmp_path / "held")
    else:
        held = source.parent.rename(tmp_path / "held") / source.name

    if same_name:
        with pytest.raises(ProtocolError) as error:
            EngineService._check_export_target(target, (source,))
        assert error.value.code == "EXPORT_SOURCE_CONFLICT"
        assert error.value.details["source_path"] == str(source.resolve())
    else:
        EngineService._check_export_target(target, (source,))

    assert held.read_bytes() == b"original"
    assert not source.exists()
    assert not target.exists()
    assert not list(tmp_path.glob(".bhe-export-probe-*"))


@pytest.mark.parametrize("alias_kind", ["path", "hard_link", "missing_path"])
def test_merge_protects_linked_source_outside_snapshot(tmp_path, alias_kind):
    source = tmp_path / "unselected.mp4"
    subprocess.run([
        _ffmpeg_or_skip(), "-v", "error", "-f", "lavfi", "-i", "testsrc2=s=160x120:r=10:d=1",
        "-c:v", "mpeg4", str(source),
    ], check=True)
    kept = tmp_path / "kept.mp4"
    shutil.copyfile(source, kept)
    before = hashlib.sha256(source.read_bytes()).digest()
    output = source
    if alias_kind == "hard_link":
        output = tmp_path / "alias.mp4"
        os.link(source, output)
    service = EngineService()
    project = tmp_path / "project"
    service.create_project({"name": "source protection", "root_path": str(project)})
    store = ProjectStore(project)
    store.link_video(service.inspect_video({"video_path": str(source)}))
    video = store.link_video(service.inspect_video({"video_path": str(kept)}))
    if alias_kind == "missing_path":
        source.rename(tmp_path / "temporarily-missing.mp4")
    try:
        with pytest.raises(ProtocolError) as error:
            service._execute_export({
                "project_root": str(project), "mode": "merge", "output_path": str(output),
                "output_dir": str(tmp_path / "exports"),
                "candidate_snapshot": [{"id": "kept", "video_id": video["id"],
                                        "event_time_ms": 500, "review_start_ms": 0, "review_end_ms": 700}],
            })
        assert error.value.code == "EXPORT_SOURCE_CONFLICT"
        preserved = tmp_path / "temporarily-missing.mp4" if alias_kind == "missing_path" else source
        assert hashlib.sha256(preserved.read_bytes()).digest() == before
        assert not (tmp_path / "exports").exists()
    finally:
        service.shutdown()


@pytest.mark.parametrize(
    ("case", "blocked"),
    [
        ("no_extension", True),  # 保存成 game，补全后是 game.mp4，正是原片
        ("link_to_source", True),  # alias.mp4 -> game.mp4
        ("link_to_extensionless_file", False),  # alias.mp4 -> game，补全不能把它变成 game.mp4
    ],
)
def test_export_never_overwrites_the_source_video(tmp_path: Path, monkeypatch, case: str, blocked: bool):
    ffmpeg = _ffmpeg_or_skip()
    source = tmp_path / "game.mp4"
    subprocess.run(
        [ffmpeg, "-v", "error", "-y", "-f", "lavfi", "-i", "testsrc=size=160x120:rate=10",
         "-t", "2", "-c:v", "mpeg4", "-pix_fmt", "yuv420p", str(source)],
        check=True,
    )
    if case == "no_extension":
        output = tmp_path / "game"
    else:
        output = tmp_path / "alias.mp4"
        target = source if case == "link_to_source" else tmp_path / "game"
        if case == "link_to_extensionless_file":
            target.write_bytes(b"unrelated")
        output.symlink_to(target)
    original = source.read_bytes()

    service = EngineService()
    project = tmp_path / "project"
    service.create_project({"name": case, "root_path": str(project)})
    info = service.inspect_video({"video_path": str(source)})
    video = ProjectStore(project).link_video({
        **info,
        "source_path": str(source),
        "source_size_bytes": source.stat().st_size,
        "source_mtime_ns": source.stat().st_mtime_ns,
        "source_fingerprint": service._source_fingerprint(source),
    })
    launches = []
    real_run = export.run_atomic_ffmpeg

    def record(*args, **kwargs):
        launches.append(args[1])
        return real_run(*args, **kwargs)

    monkeypatch.setattr(export, "video_codecs", lambda: ["mpeg4"])
    monkeypatch.setattr(export, "run_atomic_ffmpeg", record)
    request = {
        "project_root": str(project),
        "video_id": video["id"],
        "mode": "merge",
        "output_dir": str(tmp_path / "exports"),
        "output_path": str(output),
        "candidate_snapshot": [
            {"id": "c1", "video_id": video["id"], "event_time_ms": 500, "review_start_ms": 0, "review_end_ms": 700},
        ],
    }
    try:
        if blocked:
            with pytest.raises(ProtocolError) as error:
                service._execute_export(request)
            assert error.value.code == "EXPORT_SOURCE_CONFLICT"
            assert launches == []
        else:
            service._execute_export(request)
            assert output.is_file() and not output.is_symlink()
    finally:
        service.shutdown()

    assert source.read_bytes() == original


def test_windows_first_merge_save_ignores_unused_backup_and_manifest(tmp_path, monkeypatch):
    ffmpeg = _ffmpeg_or_skip()
    windows = Mock(wraps=export.os)
    windows.name = "nt"
    monkeypatch.setattr(export, "os", windows)
    monkeypatch.setattr(export, "video_codecs", lambda: ["mpeg4"])
    commands = []
    run_atomic = export.run_atomic_ffmpeg

    def record(command, output_path, **kwargs):
        commands.append(command)
        return run_atomic(command, output_path, **kwargs)

    monkeypatch.setattr(export, "run_atomic_ffmpeg", record)
    # At 211 units, the staged output is 259 and both unused paths are 260.
    prefix_units = len(str(tmp_path).encode("utf-16-le")) // 2
    output = tmp_path / ("d" * (211 - prefix_units - 1)) / "a.mp4"
    service = EngineService()
    project = tmp_path / "project"
    service.create_project({"name": "first merge save", "root_path": str(project)})
    store = ProjectStore(project)
    candidates = []
    try:
        for index, ratio in enumerate(("1/1", "4/3")):
            source = tmp_path / f"source{index}.mp4"
            subprocess.run(
                [ffmpeg, "-v", "error", "-f", "lavfi", "-i", "testsrc2=s=160x120:r=25:d=1",
                 "-vf", f"setsar={ratio}", "-c:v", "mpeg4", str(source)],
                check=True,
            )
            video = store.link_video({**service.inspect_video({"video_path": str(source)}),
                                      "source_path": str(source)})
            candidates.append({"id": f"c{index}", "video_id": video["id"], "event_time_ms": 500,
                               "review_start_ms": 0, "review_end_ms": 1000})
        request = {"project_root": str(project), "video_id": candidates[0]["video_id"], "mode": "merge",
                   "output_path": str(output), "candidate_snapshot": candidates}
        assert service._execute_export(request)["files"] == [str(output)]
        original = output.read_bytes()
        assert original and len(commands) == 3
        assert "-filter_complex" in commands[-1]

        with pytest.raises(ProtocolError, match="保存路径太长") as failure:
            service._execute_export(request)
        assert failure.value.code == "EXPORT_PATH_INVALID"
        assert any(".bhe-backup_" in item for item in failure.value.details["violations"])
        assert len(commands) == 3
        assert output.read_bytes() == original
    finally:
        service.shutdown()
