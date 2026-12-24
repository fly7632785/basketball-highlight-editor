from __future__ import annotations

import sys
import json
import os
import subprocess
import threading
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, Iterable, Sequence
from uuid import uuid5, NAMESPACE_URL

from ..diagnostics import log_diagnostic, log_failed_command

# The desktop runtime puts the engine and the shared analysis package in
# sibling directories under the bundled runtime root.
_RUNTIME_ROOT = Path(__file__).resolve().parents[4]
_SRC_PATH = _RUNTIME_ROOT / "src"
if _SRC_PATH.is_dir() and str(_SRC_PATH) not in sys.path:
    sys.path.insert(0, str(_SRC_PATH))

from basketball_highlight.runtime_errors import is_runtime_failure
from basketball_highlight.review_reason import suggest_review_reasons
from basketball_highlight.rim_check import (
    AUTO_REVIEW_REASON,
    skipped_result,
)
from basketball_highlight.ranking import dedupe_candidates
from basketball_highlight.rim_experiments import judge_candidates, load_config


class PipelineCancelled(Exception):
    pass


def terminate_process(process: subprocess.Popen) -> None:
    """Stop a pipeline step and its child process group."""
    if process.poll() is not None:
        return
    try:
        if os.name == "nt":
            subprocess.run(
                ["taskkill", "/PID", str(process.pid), "/T", "/F"],
                check=False,
                capture_output=True,
            )
        else:
            os.killpg(process.pid, 15)
    except (OSError, ProcessLookupError):
        try:
            process.terminate()
        except OSError:
            return
    try:
        process.wait(timeout=2)
    except subprocess.TimeoutExpired:
        try:
            if os.name == "nt":
                subprocess.run(
                    ["taskkill", "/PID", str(process.pid), "/T", "/F"],
                    check=False,
                    capture_output=True,
                )
            else:
                os.killpg(process.pid, 9)
        except (OSError, ProcessLookupError):
            process.kill()
        process.wait(timeout=2)


def scale_roi_to_proxy(
    roi: Dict[str, Any],
    source_width: int,
    proxy_width: int,
    *,
    source_height: int | None = None,
    proxy_height: int | None = None,
) -> list[int]:
    if source_width <= 0 or proxy_width <= 0:
        raise ValueError("VIDEO_DIMENSION_INVALID")
    if (source_height is None) != (proxy_height is None):
        raise ValueError("VIDEO_DIMENSION_INVALID")
    if source_height is not None and proxy_height is not None:
        if source_height <= 0 or proxy_height <= 0:
            raise ValueError("VIDEO_DIMENSION_INVALID")
        ratio = min(proxy_width / source_width, proxy_height / source_height)
    else:
        ratio = proxy_width / source_width
    return [
        round(float(roi[key]) * ratio)
        for key in ("x1", "y1", "x2", "y2")
    ]


def flatten_refined_matches(data: Dict[str, Any], dedupe_seconds: float = 2.0) -> list[Dict[str, Any]]:
    matches = [
        dict(match)
        for result in data.get("results", [])
        for match in result.get("refined", [])
        if (
            isinstance(match, dict)
            and "time" in match
            and match.get("verdict") != "missed"
        )
    ]
    return dedupe_candidates(matches, dedupe_seconds)


def flatten_coarse_matches(data: Dict[str, Any], dedupe_seconds: float = 2.0) -> list[Dict[str, Any]]:
    """Normalize coarse candidates for the fast path.

    Coarse candidates already use source-video timestamps (``scan_video``
    applies the analysis-range offset), so the fast path only needs the same
    conservative de-duplication used by the refined path. Preserve the two
    detections that formed the crossing so the review screen can explain that
    this is a coarse result instead of displaying ``pending`` with no evidence.
    """
    matches = []
    for candidate in data.get("candidates", []):
        if not isinstance(candidate, dict) or "time" not in candidate:
            continue
        normalized = dict(candidate)
        above = normalized.get("above") if isinstance(normalized.get("above"), dict) else {}
        below = normalized.get("below") if isinstance(normalized.get("below"), dict) else {}
        confidences = [
            float(value)
            for value in (above.get("confidence"), below.get("confidence"))
            if isinstance(value, (int, float))
        ]
        if confidences:
            score = round(sum(confidences) / len(confidences), 3)
            normalized["coarse_detection_confidence"] = score
            normalized["score"] = normalized.get("score") or score
            raw_confidence = normalized.get("confidence")
            if raw_confidence is None or str(raw_confidence).lower() == "pending":
                normalized["confidence"] = (
                    "high" if score >= 0.65 else "medium" if score >= 0.4 else "low"
                )
        if confidences:
            normalized["coarse_crossing"] = True
        if normalized.get("seed") == "rim_band_sighting":
            # A confident ball sighting is not a confirmed crossing. Keep
            # the original detection confidence as evidence, not a goal score.
            normalized["confidence"] = "low"
            normalized["score"] = 0.0
            normalized["fallback_reason"] = "unconfirmed_rim_band_sighting"
        matches.append(normalized)
    # The generator already separates weak sightings by observation order.
    # A time-only second merge would erase adjacent below/above seed events
    # before each can receive its own dense rim review.
    seeds = [match for match in matches if match.get("seed") == "rim_band_sighting"]
    crossings = [match for match in matches if match.get("seed") != "rim_band_sighting"]
    return sorted(dedupe_candidates(crossings, dedupe_seconds) + seeds, key=lambda match: float(match["time"]))


def trajectory_crossing(trajectory, rim_y, event_time, *, downward_only=True):
    """Select the rim-plane crossing nearest this candidate, not the first."""
    crossings = []
    for a, b in zip(trajectory, trajectory[1:]):
        span = float(b["y"]) - float(a["y"])
        crosses = (
            float(a["y"]) <= rim_y <= float(b["y"])
            if downward_only else min(float(a["y"]), float(b["y"])) <= rim_y <= max(float(a["y"]), float(b["y"]))
        )
        if abs(span) > 1e-6 and crosses:
            ratio = (rim_y - float(a["y"])) / span
            crossings.append({
                "x": round(float(a["x"]) + ratio * (float(b["x"]) - float(a["x"])), 1),
                "y": round(rim_y, 1),
                "time": round(float(a["time"]) + ratio * (float(b["time"]) - float(a["time"])), 3),
                "valid": False,
            })
    return min(crossings, key=lambda crossing: abs(crossing["time"] - event_time), default=None)


def dedupe_trajectory_matches(matches: list[Dict[str, Any]]) -> list[Dict[str, Any]]:
    """Merge the same rim-plane event, never an entire multi-shot track."""
    deduped = []
    events = {}
    for match in sorted(matches, key=lambda item: float(item["time"])):
        overlay = match.get("overlay") or {}
        trajectory = overlay.get("trajectory") or []
        crossing = overlay.get("crossing") or {}
        rim_y = (overlay.get("rim") or {}).get("rim_y")
        if not crossing and rim_y is not None:
            # A rising fallback can identify one observation event without
            # claiming a downward crossing or a made basket.
            crossing = trajectory_crossing(
                trajectory, float(rim_y), float(match["time"]), downward_only=False,
            ) or {}
        key = tuple(crossing.get(field) for field in ("time", "x", "y"))
        if all(value is not None for value in key):
            prior = events.get(key)
            if prior is not None:
                if len(trajectory) > len((prior.get("overlay") or {}).get("trajectory") or []):
                    prior["overlay"] = overlay
                continue
        kept = dict(match)
        deduped.append(kept)
        if all(value is not None for value in key):
            events[key] = kept
    return deduped


def candidate_to_row(
    match: Dict[str, Any],
    video_id: str,
    roi_id: str,
    duration_ms: int,
    before_seconds: float,
    after_seconds: float,
    detector_version: str,
    analysis_source: str | None = None,
) -> Dict[str, Any]:
    event_time_ms = round(float(match["time"]) * 1000)
    start_ms = max(0, event_time_ms - round(before_seconds * 1000))
    end_ms = min(duration_ms, event_time_ms + round(after_seconds * 1000))
    timestamp = datetime.now(timezone.utc).isoformat(timespec="milliseconds")
    evidence = dict(match)
    if analysis_source:
        evidence["analysis_source"] = analysis_source
    evidence["review_reason_suggestion"] = suggest_review_reasons(match)
    rim_check = match.get("rim_check") if isinstance(match.get("rim_check"), dict) else {}
    rejected = rim_check.get("status") == "rejected"
    return {
        "auto_review_status": "excluded" if rejected else None,
        "auto_review_reason": AUTO_REVIEW_REASON if rejected else None,
        "id": f"candidate_{uuid5(NAMESPACE_URL, f'{video_id}:{roi_id}:{detector_version}:{event_time_ms}').hex}",
        "video_id": video_id,
        "roi_id": roi_id,
        "group_id": None,
        "event_time_ms": event_time_ms,
        "default_start_ms": start_ms,
        "default_end_ms": end_ms,
        "review_start_ms": start_ms,
        "review_end_ms": end_ms,
        "detector_version": detector_version,
        "score": match.get("score"),
        "confidence": match.get("confidence", "pending"),
        "evidence_json": json.dumps(evidence, ensure_ascii=False),
        "created_at": timestamp,
        "updated_at": timestamp,
    }


def rim_check_inputs(matches: list[Dict[str, Any]]) -> list[Dict[str, Any]]:
    """Time and source-coordinate rim for every final candidate."""
    inputs = []
    for match in matches:
        overlay = match.get("overlay") if isinstance(match.get("overlay"), dict) else {}
        rim = overlay.get("rim") if isinstance(overlay.get("rim"), dict) else None
        if rim is not None:
            try:
                rim = {key: float(rim[key]) for key in ("center_x", "rim_y", "width", "height")}
            except (KeyError, TypeError, ValueError):
                rim = None
        inputs.append({"time": round(float(match["time"]), 4), "rim": rim})
    return inputs


def apply_rim_checks(
    matches: list[Dict[str, Any]],
    inputs: list[Dict[str, Any]],
    output: Dict[str, Any] | None,
    config=None,
) -> None:
    """Judge every candidate from the per-frame detections of the rim check.

    The verdict is recomputed here instead of trusting the script's own
    result, so threshold changes apply to cached detections.
    """
    config = config or load_config()
    results = output.get("results") if isinstance(output, dict) else None
    if not isinstance(results, list) or len(results) != len(matches):
        results = [skipped_result("check_failed") for _ in matches]
    checks = judge_candidates(inputs, results,
        refined=[not match.get("coarse_crossing") for match in matches],
        config=config, fps=output.get("fps") if isinstance(output, dict) else None)
    for match, check in zip(matches, checks):
        match["rim_check"] = check
        if check.get("status") == "unsure":
            match["confidence"] = "low"
            match["score"] = 0.0
            match["confidence_reason"] = "rim_check_insufficient_evidence"


def build_rim_check_command(
    repo_root: Path,
    source_video: Path,
    model_path: Path,
    candidates_path: Path,
    output_path: Path,
    batch: int = 16,
    device: str = "auto",
    experiment_config=None,
    user_rotation: int = 0,
) -> list[str]:
    command = [
        sys.executable, _script(repo_root, "verify_rim_crossing.py"),
        "--video", str(source_video), "--model", str(model_path),
        "--candidates", str(candidates_path), "--output", str(output_path),
        "--batch", str(batch), "--device", device,
    ]
    if user_rotation:
        command.extend(["--user-rotation", str(int(user_rotation))])
    if experiment_config is not None:
        command.extend(["--experiment-config", json.dumps(experiment_config.to_dict(), sort_keys=True)])
    return command


def _script(repo_root: Path, name: str) -> str:
    return str((repo_root / "scripts" / name).resolve())


def build_pipeline_commands(
    repo_root: Path,
    source_video: Path,
    proxy_video: Path,
    model_path: Path,
    coarse_detections: Path,
    coarse_candidates: Path,
    refined_output: Path,
    proxy_roi: Iterable[int],
    source_roi: Iterable[int],
    cache_dir: Path,
    proxy_width: int = 960,
    proxy_height: int = 720,
    proxy_fps: float = 10.0,
    proxy_scale: float = 1.0,
    coarse_scale: int = 4,
    refine_sample_fps: float = 10.0,
    refine_scale: int = 2,
    batch: int = 8,
    conf: float = 0.10,
    window_seconds: float = 2.5,
    analysis_start_ms: int = 0,
    analysis_end_ms: int | None = None,
    net_roi: Iterable[float] | None = None,
    include_refinement: bool = True,
    device: str = "auto",
    user_rotation: int = 0,
) -> list[list[str]]:
    proxy_roi_args = [str(round(float(value))) for value in proxy_roi]
    source_roi_args = [str(round(float(value))) for value in source_roi]
    net_roi_args = [str(round(float(value))) for value in net_roi] if net_roi else []
    user_rotation_args = ["--user-rotation", str(int(user_rotation))] if user_rotation else []
    analysis_start_seconds = max(0.0, analysis_start_ms / 1000.0)
    analysis_duration_seconds = (
        None if analysis_end_ms is None else max(0.0, (analysis_end_ms - analysis_start_ms) / 1000.0)
    )
    proxy_range_args = ["--start-time", str(analysis_start_seconds)]
    if analysis_duration_seconds is not None:
        proxy_range_args += ["--duration", str(analysis_duration_seconds)]
    commands = [
        [
            sys.executable, _script(repo_root, "create_proxy.py"),
            "--video", str(source_video), "--output", str(proxy_video),
            "--width", str(proxy_width), "--height", str(proxy_height),
            "--fps", str(proxy_fps),
            *proxy_range_args,
            *user_rotation_args,
        ],
        [
            sys.executable, _script(repo_root, "scan_video.py"),
            "--video", str(proxy_video), "--model", str(model_path),
            "--roi", *proxy_roi_args, "--sample-fps", str(proxy_fps),
            "--scale", str(coarse_scale), "--batch", str(batch),
            "--conf", str(conf), "--cache-dir", str(cache_dir / "coarse"),
            "--time-offset", str(analysis_start_seconds),
            "--device", device,
            "--output", str(coarse_detections),
        ],
        [
            sys.executable, _script(repo_root, "generate_candidates.py"),
            "--detections", str(coarse_detections), "--output", str(coarse_candidates),
            # 弱种子候选(筐带单次目击)只应交给 refine 密扫裁决;
            # 快速模式粗扫直出、没有精化兜底,不发种子,行为不变。
            *(["--rim-band-seeds"] if include_refinement else []),
        ],
    ]
    if include_refinement:
        commands.append([
            sys.executable, _script(repo_root, "refine_dynamic_candidates.py"),
            "--video", str(source_video), "--model", str(model_path),
            "--coarse", str(coarse_candidates), "--roi", *source_roi_args,
            "--proxy-scale", str(proxy_scale), "--sample-fps", str(refine_sample_fps),
            "--window", str(window_seconds),
            "--scale", str(refine_scale), "--conf", str(conf),
            "--batch", str(batch), "--cache-dir", str(cache_dir / "refine"),
            "--device", device,
            *user_rotation_args,
            *( ["--net-roi", *net_roi_args] if net_roi_args else [] ),
            "--output", str(refined_output),
        ])
    return commands


def run_pipeline(
    commands: list[list[str]],
    refined_output: Path,
    stage_callback=None,
    output_callback=None,
    cancel_check=None,
    process_callback=None,
    manifest_path: Path | None = None,
    stage_outputs: Iterable[Path | None] | None = None,
    manifest_version: str | int = 1,
    stage_names: Sequence[str] | None = None,
    stage_ranges: Sequence[tuple[float, float]] | None = None,
) -> Dict[str, Any]:
    stages = tuple(stage_names or (
        "prepare_proxy", "coarse_scan", "generate_candidates", "refine_candidates",
    ))
    if stage_ranges is not None:
        if len(stage_ranges) != len(commands):
            raise ValueError("PIPELINE_STAGE_RANGES_INVALID")
        stage_ranges = tuple(stage_ranges)
    elif len(commands) == 4:
        stage_ranges = (
            (0.01, 0.14),
            (0.14, 0.44),
            (0.44, 0.46),
            (0.46, 0.95),
        )
    else:
        stage_width = 0.94 / max(1, len(commands))
        stage_ranges = tuple(
            (0.01 + index * stage_width, 0.01 + (index + 1) * stage_width)
            for index in range(len(commands))
        )
    logs: list[str] = []
    cache_hits = 0
    stage_timings_ms: dict[str, int] = {}
    outputs = list(stage_outputs or [None] * len(commands))
    if len(outputs) != len(commands):
        raise ValueError("PIPELINE_STAGE_OUTPUTS_INVALID")

    manifest: Dict[str, Any] = {"version": manifest_version, "stages": {}}
    if manifest_path and manifest_path.is_file():
        try:
            loaded = json.loads(manifest_path.read_text(encoding="utf-8"))
            if (
                isinstance(loaded, dict)
                and loaded.get("version") == manifest_version
                and isinstance(loaded.get("stages"), dict)
            ):
                manifest.update(loaded)
        except (OSError, json.JSONDecodeError):
            # A truncated manifest must not make an otherwise recoverable run
            # fail. The next completed stage will replace it atomically.
            pass

    def save_manifest() -> None:
        if not manifest_path:
            return
        manifest_path.parent.mkdir(parents=True, exist_ok=True)
        temporary = manifest_path.with_name(f".{manifest_path.name}.tmp")
        temporary.write_text(
            json.dumps(manifest, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        temporary.replace(manifest_path)

    def artifact_valid(path: Path | None) -> bool:
        if path is None:
            return True
        if not path.is_file() or path.stat().st_size <= 0:
            return False
        if path.suffix.lower() != ".json":
            return True
        try:
            json.loads(path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            return False
        return True

    for index, command in enumerate(commands):
        if cancel_check and cancel_check():
            raise PipelineCancelled("JOB_CANCELLED")
        stage = stages[index] if index < len(stages) else f"stage_{index + 1}"
        stage_started = time.perf_counter()
        output = outputs[index]
        previous = manifest.get("stages", {}).get(stage, {})
        if (
            isinstance(previous, dict)
            and previous.get("state") == "completed"
            and artifact_valid(output)
        ):
            cache_hits += 1
            stage_timings_ms[stage] = round((time.perf_counter() - stage_started) * 1000)
            logs.append(f"{stage}: reused {output}")
            if stage_callback:
                stage_callback(stage, stage_ranges[index][1])
            continue
        if stage_callback:
            stage_callback(stage, stage_ranges[index][0])
        manifest.setdefault("stages", {})[stage] = {
            "state": "running",
            "started_at": datetime.now(timezone.utc).isoformat(timespec="milliseconds"),
            "output": str(output) if output else None,
        }
        save_manifest()
        popen_kwargs = {
            # 子进程绝不能继承引擎的 stdin:那是 Flutter 宿主的 JSONL
            # 请求管道,ffmpeg/脚本抢读会吞掉请求字节甚至导致引擎退出。
            "stdin": subprocess.DEVNULL,
            "stdout": subprocess.PIPE,
            "stderr": subprocess.PIPE,
            "text": True,
            "encoding": "utf-8",
            "errors": "replace",
        }
        if os.name == "nt":
            popen_kwargs["creationflags"] = subprocess.CREATE_NEW_PROCESS_GROUP
        else:
            popen_kwargs["start_new_session"] = True
        process = None
        fallback = None
        try:
            for attempt in range(2):
                if cancel_check and cancel_check():
                    raise PipelineCancelled("JOB_CANCELLED")
                try:
                    process = subprocess.Popen(command, **popen_kwargs)
                except (OSError, ValueError):
                    log_failed_command(f"pipeline command failed stage={stage}", command)
                    raise
                if process_callback:
                    process_callback(process)
                stdout_lines: list[str] = []
                stderr_lines: list[str] = []

                def read_stream(stream, lines: list[str]) -> None:
                    for line in iter(stream.readline, ""):
                        lines.append(line)
                        stripped = line.strip()
                        if stripped.startswith("progress=") and stage_callback:
                            try:
                                local_progress = float(stripped.split("=", 1)[1])
                            except ValueError:
                                local_progress = None
                            if local_progress is not None:
                                start_progress, end_progress = stage_ranges[index]
                                global_progress = start_progress + (
                                    end_progress - start_progress
                                ) * max(0.0, min(1.0, local_progress))
                                stage_callback(stage, max(0.01, global_progress))
                        if output_callback:
                            output_callback(stage, stripped)
                    stream.close()

                stdout_reader = threading.Thread(
                    target=read_stream,
                    args=(process.stdout, stdout_lines),
                    name=f"pipeline-stdout-{index}",
                    daemon=True,
                )
                stderr_reader = threading.Thread(
                    target=read_stream,
                    args=(process.stderr, stderr_lines),
                    name=f"pipeline-stderr-{index}",
                    daemon=True,
                )
                stdout_reader.start()
                stderr_reader.start()
                while process.poll() is None:
                    if cancel_check and cancel_check():
                        terminate_process(process)
                        stdout_reader.join(timeout=3)
                        stderr_reader.join(timeout=3)
                        raise PipelineCancelled("JOB_CANCELLED")
                    time.sleep(0.05)
                process.wait()
                stdout_reader.join(timeout=3)
                stderr_reader.join(timeout=3)
                stdout = "".join(stdout_lines)
                stderr = "".join(stderr_lines)
                if cancel_check and cancel_check():
                    raise PipelineCancelled("JOB_CANCELLED")
                if process.returncode != 0:
                    log_failed_command(f"pipeline command failed stage={stage}", command, process.returncode)
                    # POSIX reports signals as negative codes. Windows reports
                    # access violations and illegal instructions as NTSTATUS values.
                    if (
                        attempt == 0
                        and (process.returncode < 0 or process.returncode in {0xC0000005, 0xC000001D})
                        and len(command) > 1
                        and Path(command[1]).name in {"scan_video.py", "refine_dynamic_candidates.py"}
                        and "--device" in command
                    ):
                        device_index = command.index("--device") + 1
                        if device_index < len(command) and command[device_index] != "cpu":
                            diagnostic = f"{stage}: native exit={process.returncode}; retrying CPU once: {(stderr or stdout).strip()[-1200:]}"
                            logs.append(diagnostic)
                            log_diagnostic(diagnostic)
                            if output_callback:
                                output_callback(stage, diagnostic)
                            fallback = {"exit": process.returncode, "device": command[device_index], "diagnostic": diagnostic}
                            manifest["stages"][stage]["cpu_fallback"] = fallback
                            save_manifest()
                            command = list(command)
                            command[device_index] = "cpu"
                            if "--cache-dir" in command:
                                cache_index = command.index("--cache-dir")
                                del command[cache_index:cache_index + 2]
                            if output is not None:
                                output.unlink(missing_ok=True)
                            continue
                    details = (stderr or stdout or "").strip()
                    if is_runtime_failure(details):
                        from .runtime_preflight import runtime_error

                        raise runtime_error(details)
                    if len(details) > 1200:
                        details = details[-1200:]
                        # 从整行开始：硬切会让第一行只剩半个词，界面只显示第一行。
                        if "\n" in details:
                            details = details.split("\n", 1)[1]
                    script_name = (
                        Path(command[1]).name
                        if len(command) > 1 and command[1].endswith(".py")
                        else "pipeline step"
                    )
                    message = f"{script_name} 执行失败"
                    lines = [line.strip() for line in details.splitlines() if line.strip()]
                    if lines:
                        # 第一行放最后一行输出（异常通常在回溯的末尾），完整输出跟在后面。
                        message = f"{message}: {lines[-1][:300]}"
                        if len(lines) > 1:
                            message = f"{message}\n{details}"
                    raise RuntimeError(message)
                break
            completed_stdout = stdout or ""
            completed_stderr = stderr or ""
            if not artifact_valid(output):
                raise RuntimeError(f"{stage} 未生成有效产物")
            manifest.setdefault("stages", {})[stage] = {
                "state": "completed",
                "finished_at": datetime.now(timezone.utc).isoformat(timespec="milliseconds"),
                "output": str(output) if output else None,
            }
            if fallback:
                manifest["stages"][stage]["cpu_fallback"] = fallback
                log_diagnostic(f"{stage}: CPU fallback succeeded")
                logs.append(f"{stage}: CPU fallback succeeded")
            save_manifest()
        except PipelineCancelled:
            manifest.setdefault("stages", {})[stage] = {
                "state": "cancelled",
                "finished_at": datetime.now(timezone.utc).isoformat(timespec="milliseconds"),
                "output": str(output) if output else None,
            }
            if fallback:
                manifest["stages"][stage]["cpu_fallback"] = fallback
            save_manifest()
            raise
        except Exception as exc:
            manifest.setdefault("stages", {})[stage] = {
                "state": "failed",
                "finished_at": datetime.now(timezone.utc).isoformat(timespec="milliseconds"),
                "output": str(output) if output else None,
                "error": str(exc),
            }
            if fallback:
                manifest["stages"][stage]["cpu_fallback"] = fallback
            save_manifest()
            raise
        finally:
            if process_callback:
                process_callback(None)
        if completed_stdout:
            logs.append(completed_stdout[-4000:])
        if completed_stderr:
            logs.append(completed_stderr[-4000:])
        stage_timings_ms[stage] = round((time.perf_counter() - stage_started) * 1000)
    if cancel_check and cancel_check():
        raise PipelineCancelled("JOB_CANCELLED")
    if stage_callback:
        stage_callback("persist_candidates", stage_ranges[-1][1] if stage_ranges else 0.95)
    return {
        "refined": json.loads(refined_output.read_text(encoding="utf-8")),
        "logs": logs,
        "manifest": manifest,
        "cache_hits": cache_hits,
        "stage_timings_ms": stage_timings_ms,
    }
