from create_proxy import progress_from_ffmpeg_line, proxy_attempts


def test_progress_from_ffmpeg_line_converts_microseconds():
    assert progress_from_ffmpeg_line("out_time_us=5000000", 20.0) == 0.25


def test_progress_from_ffmpeg_line_ignores_unrelated_or_unknown_duration():
    assert progress_from_ffmpeg_line("frame=10", 20.0) is None
    assert progress_from_ffmpeg_line("out_time_us=5000000", None) is None


def test_proxy_attempts_keep_mac_unchanged():
    assert proxy_attempts("auto", "auto", "Darwin") == [
        ("h264_videotoolbox", "videotoolbox"), ("libx264", "none"), ("mpeg4", "none"),
    ]


def test_proxy_attempts_decode_on_the_gpu_on_windows_then_fall_back_to_software():
    assert proxy_attempts("auto", "auto", "Windows") == [
        ("libx264", "d3d11va"), ("mpeg4", "d3d11va"), ("mpeg4", "none"),
    ]


def test_proxy_attempts_respect_explicit_choices():
    assert proxy_attempts("libx264", "none", "Windows") == [("libx264", "none")]
    assert proxy_attempts("auto", "auto", "Linux") == [("libx264", "none"), ("mpeg4", "none")]


def _args(**overrides):
    from argparse import Namespace
    base = dict(video="in.mp4", output="out.mp4", width=960, height=720, fps=5,
                duration=None, start_time=0.0, codec="auto", hwaccel="auto")
    base.update(overrides)
    return Namespace(**base)


def test_tonemap_filter_targets_sdr_and_declares_hlg_input():
    from create_proxy import tonemap_filter
    chain = tonemap_filter("arib-std-b67", "bt2020", "bt2020nc")
    assert "tin=arib-std-b67" in chain and "pin=bt2020" in chain and "min=bt2020nc" in chain
    assert "tonemap=tonemap=hable" in chain
    assert chain.rstrip().endswith("format=yuv420p")


def test_tonemap_filter_falls_back_to_hlg_properties_for_unknown_input():
    from create_proxy import tonemap_filter
    chain = tonemap_filter(None, None, None)
    assert "tin=arib-std-b67" in chain and "pin=bt2020" in chain


def test_build_proxy_command_prepends_tonemap_and_tags_bt709():
    from create_proxy import build_proxy_command, tonemap_filter
    tonemap = tonemap_filter("arib-std-b67", "bt2020", "bt2020nc")
    command = build_proxy_command("ffmpeg", "in.mp4", "out.mp4", _args(), "libx264", "none", tonemap)
    vf = command[command.index("-vf") + 1]
    assert vf.startswith(tonemap + ",")
    assert vf.endswith("fps=5")
    assert command[command.index("-color_trc") + 1] == "bt709"


def test_build_proxy_command_unchanged_without_tonemap():
    from create_proxy import build_proxy_command
    command = build_proxy_command("ffmpeg", "in.mp4", "out.mp4", _args(), "libx264", "none")
    vf = command[command.index("-vf") + 1]
    assert vf.startswith("scale=960:720:")
    assert "-color_trc" not in command
