"""Prepare and deliver a portrait clip without creating an analysis project."""

from dataclasses import dataclass, field
from os import fdopen
from pathlib import Path
from tempfile import TemporaryDirectory, mkstemp
from threading import Event, Lock, Thread
from uuid import uuid4

from .analysis import PipelineCancelled
from .export import build_clip_command, export_temp_directory, publish_unique_output, run_whole_video_encode, safe_file_stem, video_codecs
from .hdr import color_plan
from .portrait import PortraitTracker
from ..diagnostics import log_diagnostic
from ..protocol import ProtocolError


@dataclass
class _Conversion:
    id: str = field(default_factory=lambda: uuid4().hex)
    cancelled: Event = field(default_factory=Event)
    state: str = "running"
    stage: str = "inspect"
    progress: float = 0.
    error_code: str | None = None
    temporary: TemporaryDirectory | None = None
    preview: Path | None = None
    preferred_name: str = ""
    no_tracking: bool = False
    output: Path | None = None
    discard: bool = False

    def snapshot(self):
        result = {"id": self.id, "state": self.state, "stage": self.stage, "progress": self.progress}
        if self.error_code:
            result["error_code"] = self.error_code
        if self.preview:
            result.update(preview_path=str(self.preview), no_tracking=self.no_tracking)
        if self.output:
            result["output_path"] = str(self.output)
        return result


class StandalonePortrait:
    def __init__(self, inspect_video, model_path):
        self._inspect_video = inspect_video
        self._model_path = model_path
        self._lock = Lock()
        self._job = None
        self._thread = None

    def _current(self, payload):
        job = self._job
        if job is None or job.discard or job.id != payload.get("job_id"):
            raise ProtocolError("PORTRAIT_NOT_FOUND", "横屏转竖屏任务不存在")
        return job

    def _drop(self, job):
        self._job = None
        if job.temporary:
            job.temporary.cleanup()

    def _launch(self, job, operation, error_code, lease=None):
        job.cancelled.clear()
        job.state, job.error_code = "running", None

        def run():
            try:
                self._run(job, operation, error_code)
            finally:
                if lease is not None:
                    lease.close()

        self._thread = Thread(
            target=run,
            name=f"portrait-{job.id}", daemon=True,
        )
        self._thread.start()
        return job.snapshot()

    def _run(self, job, operation, error_code):
        try:
            operation()
        except Exception as error:
            with self._lock:
                if job.cancelled.is_set() or isinstance(error, PipelineCancelled):
                    job.state = "cancelled"
                else:
                    job.state = "failed"
                    job.error_code = error.code if isinstance(error, ProtocolError) else error_code
                log_diagnostic(f"portrait job={job.id} {job.state}: {error}")
        finally:
            with self._lock:
                if self._job is job:
                    if job.discard:
                        self._drop(job)
                    elif job.preview is None and job.temporary:
                        job.temporary.cleanup()
                        job.temporary = None

    def start(self, payload, *, lease=None):
        raw = payload.get("video_path")
        if not isinstance(raw, str) or not raw.strip():
            raise ProtocolError("INVALID_REQUEST", "缺少 video_path")
        temp_dir = export_temp_directory(payload.get("temp_dir"))
        with self._lock:
            if self._job:
                if self._job.state == "running":
                    raise ProtocolError("PORTRAIT_BUSY", "横屏转竖屏正在运行")
                self._drop(self._job)
            self._job = job = _Conversion()
            return self._launch(job, lambda: self._render(job, raw, temp_dir), "PORTRAIT_PREPARE_FAILED", lease)

    def status(self, payload):
        with self._lock:
            return self._current(payload).snapshot()

    def cancel(self, payload):
        with self._lock:
            job = self._current(payload)
            running = job.state == "running"
            if running:
                job.cancelled.set()
            return {"cancel_requested": running}

    def close(self, payload):
        with self._lock:
            job = self._job
            if job and job.id == payload.get("job_id"):
                self._discard(job)
        return {}

    def _discard(self, job):
        if job.state == "running":
            job.discard = True
            job.cancelled.set()
        else:
            self._drop(job)

    def shutdown(self, timeout):
        with self._lock:
            if self._job:
                self._discard(self._job)
            thread = self._thread
        if thread:
            thread.join(timeout)

    @staticmethod
    def _check(job):
        if job.cancelled.is_set():
            raise PipelineCancelled("JOB_CANCELLED")

    def _progress(self, job, stage, fraction):
        with self._lock:
            job.stage, job.progress = stage, fraction

    def _render(self, job, raw, temp_dir):
        self._check(job)
        source = Path(raw).expanduser().resolve()
        if not source.is_file():
            raise ProtocolError("VIDEO_NOT_FOUND", "原视频不存在")
        original = source.stat()
        info = self._inspect_video({"video_path": str(source)})
        self._check(job)
        width, height = info["width"], info["height"]
        pixel_aspect = info["pixel_aspect_ratio"]
        display_width = width * pixel_aspect
        if display_width <= height:
            raise ProtocolError("PORTRAIT_LANDSCAPE_REQUIRED", "请选择横屏视频")
        duration_ms = info.get("video_duration_ms") or info["duration_ms"]
        if duration_ms <= 0:
            raise ProtocolError("VIDEO_OPEN_FAILED", "视频时长无效")
        if temp_dir is not None:
            temp_dir = export_temp_directory(str(temp_dir))
        job.temporary = TemporaryDirectory(prefix="bhe-portrait-", dir=temp_dir)

        self._progress(job, "portrait_tracking", 0.)
        tracker = PortraitTracker(self._model_path())
        candidate = {"source_path": str(source), "review_start_ms": 0,
                     "review_end_ms": duration_ms, "manual": True, "whole_source": True,
                     "pixel_aspect_ratio": pixel_aspect}
        portrait = tracker.track(
            candidate,
            job.cancelled.is_set, lambda stage, value: self._progress(job, stage, value),
        )
        self._check(job)
        self._progress(job, "encoding", 0.)
        directory = Path(job.temporary.name)
        preview = directory / "preview.mp4"
        filter_file = directory / "portrait.filter"
        tonemap, _ = color_plan(info)
        has_audio = info["audio_codec"] not in {None, "unknown", "apac"}

        def command(codec):
            args = build_clip_command(
                source, 0, duration_ms, preview, codec,
                tonemap=tonemap, has_audio=has_audio, portrait=portrait, whole_source=True,
            )
            index = args.index("-vf")
            # A full clip can exceed the OS command-line limit (especially on Windows).
            filter_file.write_text(args[index + 1], encoding="utf-8")
            args[index:index + 2] = ["-filter_script:v", str(filter_file)]
            return args

        try:
            run_whole_video_encode(source, command, preview, video_codecs(), cancel_check=job.cancelled.is_set)
        finally:
            filter_file.unlink(missing_ok=True)
        current = source.stat()
        identity = lambda stat: (stat.st_dev, stat.st_ino, stat.st_size, stat.st_mtime_ns)
        if identity(current) != identity(original):
            raise ProtocolError("VIDEO_SOURCE_CHANGED", "读取期间原视频发生变化")
        with self._lock:
            self._check(job)
            job.preview = preview
            job.preferred_name = f"{safe_file_stem(source.stem) or 'portrait'}-9x16.mp4"
            job.no_tracking = "ball" not in tracker.last_composition["sources"]
            job.state, job.progress = "ready", 1.

    def save(self, payload, *, lease=None):
        raw = payload.get("output_directory")
        if not isinstance(raw, str) or not raw.strip():
            raise ProtocolError("INVALID_REQUEST", "缺少 output_directory")
        with self._lock:
            job = self._current(payload)
            if job.state == "running":
                raise ProtocolError("PORTRAIT_BUSY", "横屏转竖屏正在运行")
            if not job.preview:
                raise ProtocolError("PORTRAIT_NOT_READY", "竖屏预览尚未完成")
            job.stage, job.progress, job.output = "saving", 0., None
            return self._launch(job, lambda: self._save(job, raw), "PORTRAIT_SAVE_FAILED", lease)

    def _save(self, job, raw):
        self._check(job)
        directory = Path(raw).expanduser().resolve()
        fd, path = mkstemp(prefix=".bhe-portrait-", suffix=".part", dir=directory)
        staged = Path(path)
        try:
            with fdopen(fd, "wb") as target, job.preview.open("rb") as source:
                while chunk := source.read(1024 * 1024):
                    self._check(job)
                    target.write(chunk)
            with self._lock:
                self._check(job)
                job.output = publish_unique_output(staged, directory / job.preferred_name)
                job.state, job.progress = "completed", 1.
        finally:
            staged.unlink(missing_ok=True)
