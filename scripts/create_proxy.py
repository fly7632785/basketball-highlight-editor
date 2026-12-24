import argparse
import json
import os
import platform
import shutil
import subprocess
from uuid import uuid4
from pathlib import Path


def progress_from_ffmpeg_line(line, duration_seconds):
    if not duration_seconds or duration_seconds <= 0:
        return None
    key, separator, raw_value = line.strip().partition("=")
    if not separator or key not in {"out_time_us", "out_time_ms"}:
        return None
    try:
        elapsed_seconds = float(raw_value) / 1_000_000
    except ValueError:
        return None
    return max(0.0, min(1.0, elapsed_seconds / duration_seconds))


def probe_duration(ffprobe, video):
    result = subprocess.run(
        [
            ffprobe,
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "default=noprint_wrappers=1:nokey=1",
            str(video),
        ],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=15,
    )
    return float(result.stdout.strip())


def resolve_media_tool(name):
    """Prefer the media binary shipped beside the packaged runtime.

    Windows release builds start the engine from a bundled Python runtime.
    Relying only on PATH can therefore select a missing or unrelated system
    binary even though runtime/bin contains the required executable.
    """
    candidates = []
    runtime_root = os.environ.get("BHE_RUNTIME_ROOT")
    if runtime_root:
        candidates.append(Path(runtime_root) / "bin" / name)
    # Packaged layout: <runtime>/scripts/create_proxy.py.
    candidates.append(Path(__file__).resolve().parents[1] / "bin" / name)
    for candidate in candidates:
        if candidate.is_file():
            return str(candidate)
        if platform.system() == "Windows" and candidate.suffix.lower() != ".exe":
            windows_candidate = candidate.with_suffix(".exe")
            if windows_candidate.is_file():
                return str(windows_candidate)
    return shutil.which(name) or shutil.which(f"{name}.exe")


HDR_TRANSFERS = {"arib-std-b67", "smpte2084"}


def probe_color(ffprobe, video):
    """Return the first video stream's colour description, or {} on failure."""
    try:
        result = subprocess.run(
            [
                ffprobe, "-v", "error", "-select_streams", "v:0",
                "-show_entries", "stream=color_transfer,color_primaries,color_space",
                "-of", "json", str(video),
            ],
            check=True, capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=15,
        )
        streams = json.loads(result.stdout or "{}").get("streams") or [{}]
        stream = streams[0] or {}
        return {
            "color_transfer": stream.get("color_transfer"),
            "color_primaries": stream.get("color_primaries"),
            "color_space": stream.get("color_space"),
        }
    except (OSError, ValueError, subprocess.CalledProcessError, subprocess.TimeoutExpired):
        return {}


def has_filter(ffmpeg, name):
    try:
        result = subprocess.run(
            [ffmpeg, "-hide_banner", "-filters"],
            check=False, capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=15,
        )
    except (OSError, subprocess.TimeoutExpired):
        return False
    return f" {name} " in (result.stdout or "")


def tonemap_filter(transfer, primaries, matrix):
    """HLG/PQ -> SDR (bt709) chain so analysis frames are not blown out.

    The analysis proxy is 8-bit SDR; feeding it raw HLG/PQ pixel values makes
    the detector see an overexposed frame. zscale needs explicit input
    properties here because the proxy pipeline may drop the source tags.
    """
    tin = transfer if transfer in HDR_TRANSFERS else "arib-std-b67"
    pin = primaries or "bt2020"
    min_ = matrix or "bt2020nc"
    return (
        f"zscale=tin={tin}:min={min_}:pin={pin}:t=linear:npl=100,"
        "format=gbrpf32le,zscale=p=bt709,tonemap=tonemap=hable:desat=0,"
        "zscale=t=bt709:m=bt709:r=tv,format=yuv420p"
    )


def parse_args():
    parser = argparse.ArgumentParser(description="Create a low-cost CFR proxy for coarse video scanning.")
    parser.add_argument("--video", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--width", type=int, default=960)
    parser.add_argument("--height", type=int, default=720)
    parser.add_argument("--fps", type=float, default=5)
    parser.add_argument("--duration", type=float,
                        help="Optional duration limit, useful for short benchmarks.")
    parser.add_argument("--start-time", type=float, default=0.0,
                        help="Source timestamp where the proxy range begins.")
    parser.add_argument("--user-rotation", type=int, choices=(0, 90, 180, 270), default=0,
                        help="Manual clockwise rotation in degrees applied after container autorotate.")
    parser.add_argument("--codec", choices=("auto", "libx264", "h264_videotoolbox"), default="auto")
    parser.add_argument("--hwaccel", choices=("auto", "none", "videotoolbox", "d3d11va"), default="auto")
    return parser.parse_args()


def proxy_attempts(codec, hwaccel, system):
    """Encoder and decoder pairs to try in order."""
    auto_codec = codec == "auto"
    if auto_codec:
        codec = "h264_videotoolbox" if system == "Darwin" else "libx264"
    if hwaccel == "auto":
        hwaccel = {"Darwin": "videotoolbox", "Windows": "d3d11va"}.get(system, "none")
    attempts = [(codec, hwaccel)]
    if not auto_codec:
        return attempts
    if codec != "libx264":
        attempts.append(("libx264", "none"))
    # Windows 发布包随附的 FFmpeg 可能是 LGPL 构建(BtbN 等),不含
    # GPL 的 libx264。追加 mpeg4(MPEG-4 Part 2)作为最终回退——
    # 它内置于所有 FFmpeg 构建且无需外部库;画质略低但代理视频
    # 仅用于分析,不影响最终导出质量。Windows 上先带着显卡解码试,
    # 显卡解码不可用时再纯软件。
    if hwaccel == "d3d11va":
        attempts.append(("mpeg4", hwaccel))
    attempts.append(("mpeg4", "none"))
    return attempts


_ROTATION_FILTERS = {
    90: "transpose=1",
    180: "hflip,vflip",
    270: "transpose=2",
}


def build_proxy_command(
    ffmpeg, video, output, args, codec, hwaccel, tonemap=None,
):
    command = [ffmpeg, "-y", "-progress", "pipe:1", "-nostats"]
    if hwaccel != "none":
        command += ["-hwaccel", hwaccel]
    if args.start_time > 0:
        command += ["-ss", str(args.start_time)]
    command += ["-i", str(video)]
    if args.duration is not None:
        command += ["-t", str(args.duration)]
    rotate = _ROTATION_FILTERS.get(int(getattr(args, "user_rotation", 0) or 0))
    scale = (
        f"scale={args.width}:{args.height}:"
        f"force_original_aspect_ratio=decrease:flags=lanczos,fps={args.fps}"
    )
    video_filter = ",".join(part for part in (tonemap, rotate, scale) if part)
    command += [
        "-vf", video_filter,
        "-an", "-map_metadata", "-1", "-fps_mode", "cfr",
        "-c:v", codec,
    ]
    if tonemap:
        command += ["-color_primaries", "bt709", "-color_trc", "bt709", "-colorspace", "bt709"]
    if codec == "libx264":
        command += ["-preset", "veryfast", "-crf", "28"]
    else:
        command += ["-b:v", "2M"]
    command.append(str(output))
    return command


def run_proxy_command(command, source_duration):
    process = subprocess.Popen(command, stdout=subprocess.PIPE, text=True, encoding="utf-8", errors="replace")
    assert process.stdout is not None
    for line in process.stdout:
        progress = progress_from_ffmpeg_line(line, source_duration)
        if progress is not None:
            print(f"progress={progress:.4f}", flush=True)
    return process.wait()


def main(args):
    video = Path(args.video).resolve()
    output = Path(args.output).resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    ffmpeg = resolve_media_tool("ffmpeg")
    if not ffmpeg:
        raise RuntimeError("ffmpeg is required to create a proxy video")
    ffprobe = resolve_media_tool("ffprobe")
    source_duration = args.duration
    if source_duration is None and ffprobe:
        try:
            source_duration = probe_duration(ffprobe, video)
        except (
            OSError,
            ValueError,
            subprocess.CalledProcessError,
            subprocess.TimeoutExpired,
        ):
            source_duration = None

    temporary = output.with_name(f".{output.stem}.{uuid4().hex}.part{output.suffix}")
    temporary_metadata = output.with_suffix(output.suffix + f".{uuid4().hex}.part")
    try:
        color = probe_color(ffprobe, video) if ffprobe else {}
        tonemap = None
        if color.get("color_transfer") in HDR_TRANSFERS and has_filter(ffmpeg, "zscale"):
            tonemap = tonemap_filter(
                color.get("color_transfer"),
                color.get("color_primaries"),
                color.get("color_space"),
            )
        attempts = proxy_attempts(args.codec, args.hwaccel, platform.system())
        if tonemap:
            # GPU frames cannot feed the CPU zscale chain; decode on the CPU.
            attempts = list(dict.fromkeys((codec, "none") for codec, _ in attempts))
        last_command = None
        for attempt_codec, attempt_hwaccel in attempts:
            temporary.unlink(missing_ok=True)
            last_command = build_proxy_command(
                ffmpeg, video, temporary, args, attempt_codec, attempt_hwaccel, tonemap,
            )
            returncode = run_proxy_command(last_command, source_duration)
            if returncode == 0:
                codec = attempt_codec
                hwaccel = attempt_hwaccel
                break
        else:
            raise subprocess.CalledProcessError(returncode, last_command)
        print("progress=1.0", flush=True)
        if not temporary.is_file() or temporary.stat().st_size <= 0:
            raise RuntimeError(f"代理视频未生成: {output}")
        temporary.replace(output)

        metadata = {
            "source_video": str(video),
            "source_size_bytes": video.stat().st_size,
            "source_mtime_ns": video.stat().st_mtime_ns,
            "proxy_video": str(output),
            "width": args.width,
            "height": args.height,
            "preserve_aspect_ratio": True,
            "fps": args.fps,
            "duration": args.duration,
            "start_time": args.start_time,
            "user_rotation": int(getattr(args, "user_rotation", 0) or 0),
            "codec": codec,
            "hwaccel": hwaccel,
            "tonemap": "hable" if tonemap else None,
            "source_color_transfer": color.get("color_transfer"),
            "source_color_primaries": color.get("color_primaries"),
            "timestamp_policy": "CFR proxy; source timestamps remain authoritative for final cuts",
        }
        temporary_metadata.write_text(
            json.dumps(metadata, ensure_ascii=False, indent=2), encoding="utf-8",
        )
        temporary_metadata.replace(output.with_suffix(output.suffix + ".json"))
    finally:
        temporary.unlink(missing_ok=True)
        temporary_metadata.unlink(missing_ok=True)
    print(json.dumps(metadata, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main(parse_args())
