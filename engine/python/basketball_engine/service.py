from __future__ import annotations

import json
import hashlib
import math
import os
import sqlite3
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import traceback
from collections.abc import Collection
from concurrent.futures import ThreadPoolExecutor, as_completed
from contextlib import ExitStack, closing
from datetime import datetime, timezone
from pathlib import Path
from stat import FILE_ATTRIBUTE_REPARSE_POINT, S_ISLNK, S_ISREG
from typing import Any, Dict

from . import __version__, ANALYSIS_ALGORITHM_VERSION
from .adapters.analysis import (
    apply_rim_checks,
    build_pipeline_commands,
    build_rim_check_command,
    candidate_to_row,
    dedupe_trajectory_matches,
    trajectory_crossing,
    flatten_coarse_matches,
    flatten_refined_matches,
    PipelineCancelled,
    rim_check_inputs,
    run_pipeline,
    scale_roi_to_proxy,
    terminate_process,
)
from .adapters.export import (
    EFFECTS,
    available_output_path,
    clip_file_name,
    ensure_writable_directory,
    export_goal_clips,
    export_temp_directory,
    merge_overlapping_candidates,
    normalize_output_path,
    publish_unique_output,
    safe_file_stem,
    trajectory_points,
    validate_output_file,
    validate_windows_export_paths,
)
from .adapters.hdr import color_plan, hdr_filter_available, HDR_UNKNOWN, TONEMAP_FILTER
from .adapters.runtime_preflight import DetectorPreflight, runtime_error
from .adapters.standalone_portrait import StandalonePortrait
from basketball_highlight.runtime_errors import is_runtime_failure
from .orientation import (
    apply_user_rotation_to_size,
    ffmpeg_user_rotation_filter,
    normalize_user_rotation,
    safe_user_rotation,
    swaps_dimensions,
)
from .protocol import ProtocolError
from .request_control import fingerprint, check_cancelled, request_cancelled, begin_commit, set_cancel_event, heavy_worker_lease
from .tiers import filter_candidates
from .storage import ProjectStore, new_id
from . import analysis_prepare, portrait_previews, shooters, shooter_jobs
from .media_tools import resolve_media_tool
from .diagnostics import folder_summary, log_diagnostic, video_summary
from basketball_highlight.rim_check import RIM_CHECK_VERSION
from basketball_highlight.rim_experiments import load_config as load_rim_experiments
from basketball_highlight.tracking import link_ball_detections




# 源片色彩元数据列：入库与补齐用，不影响分析指纹与失效判定。
_COLOR_COLUMNS = ("pix_fmt", "color_transfer", "color_primaries", "color_space")

if sys.platform == "win32":
    from ctypes import WinDLL, WinError, get_last_error
    from ctypes.wintypes import DWORD, LPCWSTR

    _get_file_attributes = WinDLL("kernel32", use_last_error=True).GetFileAttributesW
    _get_file_attributes.argtypes = (LPCWSTR,)
    _get_file_attributes.restype = DWORD

    def _windows_file_attributes(path: Path) -> int:
        attributes = _get_file_attributes(os.fspath(path))
        if attributes == 0xFFFFFFFF:
            raise WinError(get_last_error())
        return attributes
else:
    _windows_file_attributes = None


def _component_redirects(path: Path) -> bool:
    # Inspect the reparse point itself, even for tags that lstat follows.
    # Use lstat for the anchor because Win32 cannot query a bare UNC share this way.
    if _windows_file_attributes is not None and path != path.parent:
        return bool(_windows_file_attributes(path) & FILE_ATTRIBUTE_REPARSE_POINT)
    info = path.lstat()
    return S_ISLNK(info.st_mode) or bool(
        getattr(info, "st_file_attributes", 0) & FILE_ATTRIBUTE_REPARSE_POINT
    )


def _path_redirects(path: Path) -> bool:
    if not path.is_absolute():
        return True
    return any(_component_redirects(component) for component in (*reversed(path.parents), path))


def _check_project_delete_path(path: Path) -> None:
    try:
        if not _path_redirects(path):
            return
    except FileNotFoundError as exc:
        raise ProtocolError("PROJECT_NOT_FOUND", f"项目不存在: {path}") from exc
    except OSError:
        pass  # If the original path cannot be verified, deletion must stay disabled.
    raise ProtocolError(
        "PROJECT_PATH_REDIRECTED",
        "项目位置经过快捷方式，无法直接删除。请到原文件夹打开后再删。",
    )


class EngineService:
    _MIN_PROCESSING_SPACE_BYTES = 512 * 1024 * 1024

    def __init__(self) -> None:
        self.stores: dict[str, ProjectStore] = {}
        self._job_threads: dict[str, threading.Thread] = {}
        self._prepare_threads: dict[str, threading.Thread] = {}
        self._prepare_stopping: set[str] = set()
        self._job_cancel_events: dict[str, threading.Event] = {}
        self._job_processes: dict[str, set[subprocess.Popen]] = {}
        self._export_projects: dict[str, str] = {}
        self._store_lock = threading.Lock()
        self._job_lock = threading.Lock()
        self._detector_preflight = DetectorPreflight()
        self._portrait = StandalonePortrait(
            lambda payload: self.inspect_video(payload),
            lambda: self._default_model_path(Path(__file__).resolve().parents[3]),
        )

    def shutdown(self, timeout: float = 5.0) -> None:
        self._portrait.shutdown(timeout)
        with self._job_lock:
            self._prepare_stopping.update(self._prepare_threads)
            prepare_threads = list(self._prepare_threads.values())
            thread_items = list(self._job_threads.items())
            cancel_events = list(self._job_cancel_events.values())
            processes = [
                process
                for job_processes in self._job_processes.values()
                for process in job_processes
            ]
        for event in cancel_events:
            event.set()
        for process in processes:
            terminate_process(process)
        deadline = time.monotonic() + max(0.0, timeout)
        for _, thread in thread_items:
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                break
            thread.join(remaining)
        for thread in prepare_threads:
            thread.join(max(0, deadline - time.monotonic()))
        unfinished = {
            job_id
            for job_id, thread in thread_items
            if thread.is_alive()
        }
        if unfinished:
            with self._store_lock:
                stores = list(self.stores.values())
            for store in stores:
                for job_id in unfinished:
                    job = store.get_job(job_id)
                    if job and job.get("state") in {"queued", "running"}:
                        if job["type"] == "shooter_grouping":
                            store.update_job(job_id, stage="cancelling")
                            continue
                        store.update_job(
                            job_id,
                            state="cancelled",
                            stage="engine_shutdown",
                            error_code="JOB_CANCELLED",
                            error_message="应用关闭，任务已取消",
                        )

    def _handlers(self) -> dict[str, Any]:
        return {
            "hello": self.hello,
            "create_project": self.create_project,
            "update_project_settings": self.update_project_settings,
            "get_analysis_mode": self.get_analysis_mode,
            "set_analysis_mode": self.set_analysis_mode,
            "get_workflow_draft": self.get_workflow_draft,
            "save_workflow_draft": self.save_workflow_draft,
            "clear_workflow_draft": self.clear_workflow_draft,
            "open_project": self.open_project,
            "delete_project": self.delete_project,
            "list_recent_projects": self.list_recent_projects,
            "inspect_video": self.inspect_video,
            "start_portrait": lambda payload: self._start_standalone_portrait(self._portrait.start, payload),
            "portrait_status": self._portrait.status,
            "cancel_portrait": self._portrait.cancel,
            "save_portrait": lambda payload: self._start_standalone_portrait(self._portrait.save, payload),
            "close_portrait": self._portrait.close,
            "link_video": self.link_video,
            "relink_video": self.relink_video,
            "relink_video_source": self.relink_video_source,
            "set_video_user_rotation": self.set_video_user_rotation,
            "reorder_videos": self.reorder_videos,
            "set_analysis_queue": self.set_analysis_queue,
            "extract_preview": self.extract_preview,
            "suggest_roi": self.suggest_roi,
            "save_roi": self.save_roi,
            "set_analysis_range": self.set_analysis_range,
            "start_analysis": self.start_analysis,
            "resume_analysis_prepare": self.resume_analysis_prepare,
            "pause_analysis_prepare": lambda payload: analysis_prepare.pause(self, payload),
            "start_shooter_grouping": self.start_shooter_grouping,
            "list_shooters": self.list_shooters,
            "edit_shooters": self.edit_shooters,
            "preview_shooter_export": self.preview_shooter_export,
            "cancel_job": self.cancel_job,
            "get_job": self.get_job,
            "get_active_jobs": self.get_active_jobs,
            "get_latest_job": self.get_latest_job,
            "retry_analysis": self.retry_analysis,
            "retry_export": self.retry_export,
            "resume_export": self.resume_export,
            "list_candidates": self.list_candidates,
            "create_manual_candidate": self.create_manual_candidate,
            "list_players": self.list_players,
            "create_player": self.create_player,
            "delete_player": self.delete_player,
            "set_tier_rule_version": self.set_tier_rule_version,
            "set_candidate_players": self.set_candidate_players,
            "set_candidates_players": self.set_candidates_players,
            "add_candidate_player": self.add_candidate_player,
            "remove_candidate_player": self.remove_candidate_player,
            "add_candidates_player": self.add_candidates_player,
            "remove_candidates_player": self.remove_candidates_player,
            "set_candidate_player": self.set_candidate_player,
            "set_candidates_player": self.set_candidates_player,
            "set_candidates_non_shot": self.set_candidates_non_shot,
            "set_candidates_shot_points": self.set_candidates_shot_points,
            "start_review": self.start_review,
            "review_candidate": self.review_candidate,
            "list_review_history": self.list_review_history,
            "update_clip_range": self.update_clip_range,
            "update_clip_ranges": self.update_clip_ranges,
            "start_export": self.start_export,
            "preview_export_clip": self.preview_export_clip,
            "portrait_preview_status": self.portrait_preview_status,
            "list_exports": self.list_exports,
            "get_statistics": self.get_statistics,
            "get_project_details": self.get_project_details,
            "set_telemetry_consent": self.set_telemetry_consent,
            "cleanup_artifacts": self.cleanup_artifacts,
        }

    def handle(self, command: str, payload: Dict[str, Any]) -> Dict[str, Any]:
        handler = self._handlers().get(command)
        if not handler:
            raise ProtocolError("INVALID_REQUEST", f"不支持的 command: {command}")
        return handler(payload)

    def _start_standalone_portrait(self, operation, payload):
        lease = heavy_worker_lease()
        try:
            return operation(payload, lease=lease)
        except BaseException:
            lease.close()
            raise

    def hello(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        return {
            "engine_version": __version__,
            "protocol_version": "1.0",
            "capabilities": list(self._handlers()),
            "analysis_runtime": ANALYSIS_ALGORITHM_VERSION,
        }

    def _store(self, payload: Dict[str, Any]) -> ProjectStore:
        root_path = payload.get("project_root") or payload.get("root_path")
        if not isinstance(root_path, str) or not root_path.strip():
            raise ProtocolError("INVALID_REQUEST", "缺少 project_root")
        key = str(Path(root_path).expanduser().resolve())
        with self._store_lock:
            store = self.stores.get(key)
            if store is None:
                store = ProjectStore(key)
                self.stores[key] = store
        store.initialize()
        return store

    def _existing_store(self, payload: Dict[str, Any]) -> tuple[ProjectStore, Dict[str, Any]]:
        root_path = payload.get("project_root") or payload.get("root_path")
        if not isinstance(root_path, str) or not root_path.strip():
            raise ProtocolError("INVALID_REQUEST", "缺少 project_root")
        root = Path(root_path).expanduser().resolve()
        if not root.is_dir() or not (root / "project.db").is_file():
            raise ProtocolError("PROJECT_NOT_FOUND", f"项目不存在: {root}")
        store = ProjectStore(root)
        try:
            context = store.context()
        except (OSError, sqlite3.Error, ValueError) as exc:
            log_diagnostic(f"invalid project database at {root}: {exc}")
            raise ProtocolError("PROJECT_INVALID", "项目文件已损坏，无法打开") from exc
        with self._store_lock:
            self.stores[str(store.root)] = store
        return store, context

    def _require_store(self, payload: Dict[str, Any]) -> ProjectStore:
        return self._existing_store(payload)[0]

    def create_project(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        name = payload.get("name")
        root_path = payload.get("root_path")
        if not isinstance(name, str) or not name.strip():
            raise ProtocolError("INVALID_REQUEST", "缺少项目名称")
        if not isinstance(root_path, str) or not root_path.strip():
            raise ProtocolError("INVALID_REQUEST", "缺少 root_path")
        try:
            store = self._store({"project_root": root_path})
        except OSError as exc:
            log_diagnostic(f"create_project failed: {exc} | {folder_summary(Path(root_path))}")
            raise
        if store.project():
            raise ProtocolError("INVALID_REQUEST", "项目数据库已经存在")
        project = store.create_project(payload.get("project_id") or new_id("project"), name.strip(), payload.get("language", "zh-CN"))
        return {"project": project, "database_path": str(store.db_path)}

    def open_project(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        store, context = self._existing_store(payload)
        with self._job_lock:
            shooter_jobs.reconcile(self, store, context["project"]["id"])
        store._color_backfilled = False
        corrected = self._correct_video_orientations(store)
        if corrected or store._color_backfilled:
            # 返回的 context 是补色/修正前读的，重读一次才能带上新字段。
            context = store.context()
        if corrected:
            context["orientation_corrected"] = corrected
        preparation = store.list_jobs(context["project"]["id"], job_type=analysis_prepare.TYPE, descending=True)
        if preparation:
            with self._job_lock:
                context["analysis_prepare"] = analysis_prepare.snapshot(self, store, store.get_job(preparation[0]["id"]))
        begin_commit()
        return context

    def _correct_video_orientations(self, store: ProjectStore) -> list[str]:
        """Fix stored sizes that were read before display rotation was honoured.

        relink_video also drops the video's ROI and candidates, because they were
        drawn on the wrongly oriented frame.
        """
        corrected = []
        identity = self._project_identity(store)
        for video in store.list_videos():
            source = Path(video["source_path"])
            if not source.is_file():
                continue
            try:
                probed = self.inspect_video({"video_path": str(source)})
            except (ProtocolError, OSError):
                continue
            if video.get("pix_fmt") is None and video.get("color_transfer") is None:
                # 旧库没存过色彩字段（HDR 色调映射修复前写入）：补齐元数据，
                # 让重开项目后播放器仍能判定 HDR。色彩标签不影响分析指纹，
                # 也不改变本地 video dict 的行序（后面的方向核对仍以原行为准）。
                self._check_project_identity(store, identity)
                store.set_video_color(
                    video["id"],
                    probed.get("pix_fmt"),
                    probed.get("color_transfer"),
                    probed.get("color_primaries"),
                    probed.get("color_space"),
                )
                store._color_backfilled = True
            user_rotation = safe_user_rotation(video.get("user_rotation"))
            expected_width, expected_height = apply_user_rotation_to_size(
                probed["width"],
                probed["height"],
                user_rotation,
            )
            # 只修正横竖互换的记录（旧版本存的是编码尺寸），其它差异不动。
            # 宽高相等的视频（1:1）互换后还是一样，不能算方向错，否则每次打开项目
            # 都会重跑 relink，指纹为空的老库还会被清掉篮筐和候选。
            orientation_wrong = (
                video.get("width") != video.get("height")
                and (video.get("width"), video.get("height")) == (
                    expected_height,
                    expected_width,
                )
            )
            # 尺寸已经对、只是没存过旋转角（加 rotation 列之前写入的项目）：
            # 只补字段，不动 ROI 和候选，否则用户已有的标注会被清掉。
            # 尺寸既不是互换也存错的记录不去碰，那种情况补个角度只会误导。
            size_matches = (video.get("width"), video.get("height")) == (
                expected_width,
                expected_height,
            )
            missing_rotation = (
                size_matches
                and not video.get("rotation")
                and bool(probed.get("rotation"))
            )
            if not orientation_wrong and not missing_rotation:
                continue
            source_fingerprint = video.get("source_fingerprint")
            if orientation_wrong and not source_fingerprint:
                source_fingerprint = self._source_fingerprint(source)
            self._check_project_identity(store, identity)
            current = store.video(video["id"])
            if current is None or (
                current != video
                # set_video_color 只补色彩字段；除色彩列外任何差异都是并发修改。
                and {k: v for k, v in current.items() if k not in _COLOR_COLUMNS}
                != {k: v for k, v in video.items() if k not in _COLOR_COLUMNS}
            ):
                raise ProtocolError("PROJECT_CHANGED", "视频已被修改，请重试")
            begin_commit()
            if orientation_wrong:
                store.relink_video(video["id"], {
                    **probed,
                    "source_fingerprint": source_fingerprint,
                })
            else:
                store.set_video_rotation(video["id"], probed["rotation"])
            corrected.append(video["id"])
        return corrected

    def delete_project(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        raw_root = payload.get("project_root") or payload.get("root_path")
        if not isinstance(raw_root, str) or not raw_root.strip():
            raise ProtocolError("INVALID_REQUEST", "缺少 project_root")
        candidate = Path(raw_root).expanduser().absolute()
        _check_project_delete_path(candidate)
        root = candidate.resolve()
        if root == root.parent or not root.is_dir() or not (root / "project.db").is_file():
            raise ProtocolError("PROJECT_NOT_FOUND", f"项目不存在: {root}")

        store, context = self._existing_store({"project_root": str(root)})
        project = context.get("project")
        project_id = project.get("id") if isinstance(project, dict) else None
        if not isinstance(project_id, str) or not project_id:
            log_diagnostic(f"invalid project database (missing id) at {root}")
            raise ProtocolError("PROJECT_INVALID", "项目文件已损坏，无法打开")

        for raw_source_path in store.video_source_paths():
            source_path = Path(raw_source_path).expanduser()
            if not source_path.is_absolute():
                source_path = root / source_path
            source_path = source_path.resolve()
            try:
                source_path.relative_to(root)
            except ValueError:
                continue
            raise ProtocolError(
                "PROJECT_SOURCE_INSIDE_PROJECT",
                "原始视频位于项目目录内，已拒绝删除项目以保护原始视频",
                {"source_path": str(source_path)},
            )

        with self._job_lock:
            shooter_jobs.reconcile(self, store, project_id)
            active_jobs = store.list_jobs(
                project_id=project_id,
                states=("queued", "running"),
            )
            if active_jobs:
                raise ProtocolError(
                    "PROJECT_BUSY",
                    "项目仍有任务运行，请先取消任务后再删除",
                    {"job_ids": [job["id"] for job in active_jobs]},
                )

        try:
            self._reject_nested_projects(root)
            _check_project_delete_path(candidate)
            if root != candidate:
                _check_project_delete_path(root)
            shutil.rmtree(root)
        except OSError as exc:
            raise ProtocolError("PROJECT_DELETE_FAILED", f"项目删除失败: {exc}") from exc

        with self._store_lock:
            self.stores.pop(str(root), None)
        return {
            "deleted": True,
            "project_root": str(root),
            "project_id": project_id,
        }

    @staticmethod
    def _reject_nested_projects(root: Path) -> None:
        # Match rmtree's boundaries: never descend into symlinks or junctions.
        pending = [str(root)]
        while pending:
            directory = pending.pop()
            with os.scandir(directory) as entries:
                for entry in entries:
                    if entry.is_dir(follow_symlinks=False):
                        if os.name != "nt" or not (
                            entry.stat(follow_symlinks=False).st_file_attributes & FILE_ATTRIBUTE_REPARSE_POINT
                        ):
                            pending.append(entry.path)
                    elif (directory != str(root) and os.path.normcase(entry.name) == "project.db"
                          and entry.is_file()):
                        raise ProtocolError(
                            "PROJECT_HAS_NESTED_PROJECTS",
                            "该项目文件夹内还有其他项目，已取消删除以保护其中的数据。",
                        )

    def update_project_settings(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        store = self._require_store(payload)
        project = store.project()
        if not project:
            raise ProtocolError("PROJECT_INVALID", "项目尚未初始化")
        try:
            updated = store.update_project_settings(
                project["id"],
                name=payload.get("name"),
                theme_mode=payload.get("theme_mode"),
            )
        except (LookupError, ValueError) as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        return {"project": updated}

    def get_analysis_mode(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        try:
            mode = self._require_store(payload).analysis_mode()
        except (LookupError, ValueError) as exc:
            raise ProtocolError("PROJECT_INVALID", str(exc)) from exc
        return {"mode": mode}

    def set_analysis_mode(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        mode = payload.get("mode")
        if mode not in {"fast", "standard"}:
            raise ProtocolError("ANALYSIS_MODE_INVALID", "分析模式必须是 fast 或 standard")
        try:
            saved = self._require_store(payload).set_analysis_mode(mode)
        except (LookupError, ValueError) as exc:
            raise ProtocolError("ANALYSIS_MODE_INVALID", str(exc)) from exc
        return {"mode": saved}

    def get_workflow_draft(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        try:
            draft = self._require_store(payload).workflow_draft()
        except (LookupError, ValueError) as exc:
            raise ProtocolError("WORKFLOW_DRAFT_INVALID", str(exc)) from exc
        return {"draft": draft}

    def save_workflow_draft(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        draft = payload.get("draft")
        if not isinstance(draft, dict):
            raise ProtocolError("WORKFLOW_DRAFT_INVALID", "配置草稿必须是对象")
        try:
            saved = self._require_store(payload).save_workflow_draft(draft)
        except (LookupError, ValueError) as exc:
            raise ProtocolError("WORKFLOW_DRAFT_INVALID", str(exc)) from exc
        return {"draft": saved}

    def clear_workflow_draft(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        try:
            self._require_store(payload).clear_workflow_draft()
        except (LookupError, ValueError) as exc:
            raise ProtocolError("WORKFLOW_DRAFT_INVALID", str(exc)) from exc
        return {"cleared": True}

    def list_recent_projects(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        roots = payload.get("roots")
        if not isinstance(roots, list) or not roots:
            raise ProtocolError("INVALID_REQUEST", "roots 必须是非空目录列表")
        if len(roots) > 16:
            raise ProtocolError("INVALID_REQUEST", "roots 数量不能超过 16")
        try:
            limit = int(payload.get("limit", 20))
        except (TypeError, ValueError) as exc:
            raise ProtocolError("INVALID_REQUEST", "limit 必须是整数") from exc
        if limit <= 0 or limit > 100:
            raise ProtocolError("INVALID_REQUEST", "limit 必须在 1 到 100 之间")

        scanned_roots: list[str] = []
        project_paths: dict[Path, tuple[Path, bool]] = {}
        for raw_root in roots:
            if not isinstance(raw_root, str) or not raw_root.strip():
                raise ProtocolError("INVALID_REQUEST", "roots 中的目录必须是非空字符串")
            root = Path(raw_root).expanduser().absolute()
            try:
                root_redirected = _path_redirects(root)
            except OSError:
                root_redirected = True
            try:
                scanned_roots.append(str(root.resolve()))
            except (OSError, RuntimeError):
                scanned_roots.append(str(root))
                continue
            if not root.is_dir():
                continue
            candidates = [root] if (root / "project.db").is_file() else []
            candidates.extend(
                child
                for child in root.iterdir()
                if child.is_dir() and (child / "project.db").is_file()
            )
            for candidate in candidates:
                try:
                    redirected = root_redirected or (
                        candidate != root and _component_redirects(candidate)
                    )
                except OSError:
                    redirected = True
                try:
                    resolved = candidate.resolve()
                except (OSError, RuntimeError):
                    continue
                previous = project_paths.get(resolved)
                if previous is None or (previous[1] and not redirected):
                    project_paths[resolved] = (candidate, redirected)

        projects = []
        for project_root, (origin, redirected) in project_paths.items():
            try:
                store = ProjectStore(project_root)
                context, preview_candidates = store.recent_context()
                modified_at = datetime.fromtimestamp(
                    store.db_path.stat().st_mtime,
                    tz=timezone.utc,
                ).isoformat(timespec="milliseconds")
            except (OSError, sqlite3.Error, ValueError):
                continue
            projects.append({
                **context,
                "project_root": str(origin),
                "canonical_project_root": str(project_root),
                "project_path_redirected": redirected,
                "last_modified_at": modified_at,
                "cover_path": self._project_cover(store, context.get("video"), preview_candidates),
            })
        projects.sort(key=lambda item: item["last_modified_at"], reverse=True)
        return {"projects": projects[:limit], "scanned_roots": scanned_roots}

    @classmethod
    def _project_cover(cls, store: ProjectStore, video: Dict[str, Any] | None,
                       candidates: list[Dict[str, Any]]) -> str | None:
        """Pick an already extracted frame; listing projects never runs ffmpeg."""
        if not video:
            return None
        rows = sorted((row for row in candidates if row["video_id"] == video["id"]),
                      key=lambda row: int(row["event_time_ms"]))
        for row in rows:
            if row.get("selection_status") == "excluded":
                continue
            path = cls._preview_path(store, video, int(row["event_time_ms"]))
            if path.is_file() and path.stat().st_size > 0:
                return str(path)
        preview_dir = store.root / "artifacts" / "previews"
        if not preview_dir.is_dir():
            return None
        frames = sorted(
            frame for frame in preview_dir.glob(f"{video['id']}_*.jpg")
            if frame.stat().st_size > 0
        )
        return str(frames[0]) if frames else None

    def inspect_video(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        raw_path = payload.get("video_path")
        if not isinstance(raw_path, str) or not raw_path.strip():
            raise ProtocolError("INVALID_REQUEST", "缺少 video_path")
        path = Path(raw_path).expanduser().resolve()
        if not path.is_file():
            raise ProtocolError("VIDEO_NOT_FOUND", f"视频不存在: {path}")
        ffprobe = resolve_media_tool("ffprobe")
        command = [
            ffprobe,
            "-v",
            "error",
            "-show_entries",
            "format=duration,size,start_time:format_tags=creation_time:"
            "stream=index,codec_type,codec_name,width,height,duration,start_time,r_frame_rate,pix_fmt,"
            "sample_aspect_ratio,color_transfer,color_primaries,color_space:"
            "stream_side_data=side_data_type,rotation,dv_profile,dv_bl_signal_compatibility_id:stream_disposition=attached_pic:"
            "stream_tags=rotate",
            "-of",
            "json",
            str(path),
        ]
        try:
            completed = subprocess.run(
                command,
                check=True,
                capture_output=True,
                stdin=subprocess.DEVNULL,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=30,
            )
            probe = json.loads(completed.stdout)
        except subprocess.CalledProcessError as exc:
            stderr = (exc.stderr or "").strip()
            detail = f"ffprobe={ffprobe}, exit={exc.returncode}"
            if stderr:
                detail += f": {stderr[-500:]}"
            log_diagnostic(f"video probe failed ({detail})")
            raise ProtocolError("VIDEO_OPEN_FAILED", "无法读取这个视频，请确认文件没损坏") from exc
        except (OSError, subprocess.TimeoutExpired, json.JSONDecodeError) as exc:
            log_diagnostic(f"video probe failed (ffprobe={ffprobe}): {exc}")
            raise ProtocolError(
                "VIDEO_OPEN_FAILED",
                "无法读取这个视频，请确认文件没损坏",
            ) from exc
        if not isinstance(probe, dict):
            raise ProtocolError("VIDEO_OPEN_FAILED", "视频元数据格式无效")
        streams = probe.get("streams")
        if not isinstance(streams, list):
            raise ProtocolError("VIDEO_OPEN_FAILED", "视频流信息无效")
        video_streams = [
            item for item in streams if isinstance(item, dict) and item.get("codec_type") == "video"
        ]
        # 封面图（attached_pic）是静态图片，不能拿它的尺寸描述正片；只有封面时才退回使用它。
        footage_streams = [
            item for item in video_streams if not (item.get("disposition") or {}).get("attached_pic")
        ]
        video_stream = next(iter(footage_streams or video_streams), None)
        audio_stream = next(
            (item for item in streams if isinstance(item, dict) and item.get("codec_type") == "audio"),
            None,
        )
        if not video_stream:
            raise ProtocolError("VIDEO_FORMAT_UNSUPPORTED", "文件中没有视频流")
        try:
            width = int(video_stream.get("width"))
            height = int(video_stream.get("height"))
        except (TypeError, ValueError):
            raise ProtocolError("VIDEO_DIMENSION_INVALID", "视频分辨率无效")
        if width <= 0 or height <= 0:
            raise ProtocolError("VIDEO_DIMENSION_INVALID", "视频分辨率无效")
        # 编码方向和显示方向可能不同（手机、运动相机、屏幕录制常见），
        # 存显示方向的尺寸，才和播放器、代理视频、篮筐坐标一致。
        rotation = self._display_rotation(video_stream)
        pixel_aspect = self._parse_ratio(str(video_stream.get("sample_aspect_ratio")).replace(":", "/")) or 1.
        if rotation % 180 == 90:
            width, height = height, width
            pixel_aspect = 1 / pixel_aspect
        fps = self._parse_ratio(video_stream.get("r_frame_rate"))
        format_data = probe.get("format")
        if not isinstance(format_data, dict):
            raise ProtocolError("VIDEO_OPEN_FAILED", "视频格式信息无效")
        format_start = float(format_data.get("start_time", 0))
        video_start = float(video_stream.get("start_time", format_start))
        try:
            duration = float(format_data.get("duration"))
        except (TypeError, ValueError):
            raise ProtocolError("VIDEO_OPEN_FAILED", "视频时长无效")
        if not math.isfinite(duration) or duration <= 0:
            raise ProtocolError("VIDEO_OPEN_FAILED", "视频时长无效")
        duration_ms = round(duration * 1000)
        try:
            video_duration = float(video_stream.get("duration"))
        except (TypeError, ValueError):
            video_duration = 0.
        video_duration_ms = round(video_duration * 1000) if math.isfinite(video_duration) and video_duration > 0 else None
        disk = shutil.disk_usage(path.parent)
        estimated_processing_space = max(
            self._MIN_PROCESSING_SPACE_BYTES,
            round(path.stat().st_size * 0.20),
        )
        info = {
            "source_path": str(path),
            "source_exists": True,
            "source_status": "linked",
            "file_name": path.name,
            "source_size_bytes": path.stat().st_size,
            "source_mtime_ns": path.stat().st_mtime_ns,
            "duration_ms": duration_ms,
            "video_duration_ms": video_duration_ms,
            "video_start_ms": max(0, round((video_start - format_start) * 1000)),
            "width": width,
            "height": height,
            "pixel_aspect_ratio": pixel_aspect,
            # 播放器不会自动应用 MP4 的旋转矩阵（Windows 软渲染路径尤其如此），
            # 前端据此自己转画面。宽高已是显示方向，这里是逆时针的旋转角度。
            "rotation": rotation,
            "fps": fps,
            "pix_fmt": video_stream.get("pix_fmt"),
            "color_transfer": video_stream.get("color_transfer"),
            "color_primaries": video_stream.get("color_primaries"),
            "color_space": video_stream.get("color_space"),
            "side_data_list": video_stream.get("side_data_list") or [],
            "video_codec": video_stream.get("codec_name"),
            "audio_codec": audio_stream.get("codec_name") if audio_stream else None,
            "recorded_at": (format_data.get("tags") or {}).get("creation_time"),
            "available_disk_bytes": disk.free,
            "estimated_processing_space_bytes": estimated_processing_space,
            "disk_space_sufficient": disk.free >= estimated_processing_space,
        }
        log_diagnostic(
            f"inspect {path.name} {video_summary(info)} "
            f"{f'rotation={rotation}deg ' if rotation else ''}"
            f"free_disk={disk.free / 1024 ** 3:.1f}GB"
        )
        return info

    @staticmethod
    def _display_rotation(stream: Dict[str, Any]) -> int:
        """Display rotation in degrees counterclockwise, ffmpeg's display matrix convention.

        The old ``rotate`` tag counts clockwise, so it is negated to match.
        """
        candidates = [
            (item.get("rotation"), 1)
            for item in stream.get("side_data_list") or []
            if isinstance(item, dict)
        ]
        candidates.append(((stream.get("tags") or {}).get("rotate"), -1))
        for value, sign in candidates:
            if value is None:
                continue
            try:
                return sign * int(round(float(value)))
            except (TypeError, ValueError, OverflowError):
                continue
        return 0

    def _ensure_disk_space(self, workspace: Path, source: Path) -> None:
        if not source.is_file():
            return
        disk = shutil.disk_usage(workspace)
        required = max(
            self._MIN_PROCESSING_SPACE_BYTES,
            round(source.stat().st_size * 0.20),
        )
        if disk.free < required:
            raise ProtocolError(
                "DISK_SPACE_LOW",
                "可用磁盘空间不足，请清理缓存后重试",
                {
                    "available_bytes": disk.free,
                    "required_bytes": required,
                    "workspace": str(workspace),
                },
            )

    def _latest_proxy_video(
        self, store: ProjectStore, video_id: str
    ) -> tuple[Path, int, int] | None:
        """最近一次分析留下的代理文件及其覆盖的原片时间段（毫秒）。"""
        project = store.project()
        video = store.video(video_id)
        if not project or not video:
            return None
        jobs = store.list_jobs(
            project_id=project["id"],
            job_type="analysis",
            states=("completed",),
            video_id=video_id,
        )
        source_path = str(Path(video["source_path"]).resolve())
        video_size = video.get("source_size_bytes")
        video_mtime = video.get("source_mtime_ns")
        for job in reversed(jobs):
            checkpoint = self._decode_checkpoint(job)
            parameters = checkpoint.get("analysis_parameters")
            if not isinstance(parameters, dict):
                parameters = {}
            recorded_fingerprint = parameters.get("source_fingerprint")
            video_user_rotation = safe_user_rotation(video.get("user_rotation"))
            if recorded_fingerprint:
                # 新任务按指纹和方向核对；视频记录没有指纹时不能证明来源一致。
                trusted = (
                    bool(video.get("source_fingerprint"))
                    and recorded_fingerprint == video.get("source_fingerprint")
                    and parameters.get("source_rotation") == int(video.get("rotation") or 0)
                    and safe_user_rotation(parameters.get("user_rotation")) == video_user_rotation
                )
            else:
                # 0.1.13 及更早的任务没存指纹：用路径 + 尺寸 + mtime 证明源没被换过
                # （口径同 _validated_original_source 判「源未变」，当前文件与视频记录
                # 已由 _validated_source 核对）。少了任何一项就不复用。
                trusted = (
                    video_user_rotation == 0
                    and parameters.get("source_size_bytes") is not None
                    and parameters.get("source_mtime_ns") is not None
                    and video_size is not None
                    and video_mtime is not None
                    and parameters.get("source_size_bytes") == video_size
                    and parameters.get("source_mtime_ns") == video_mtime
                )
            if parameters.get("source_path") != source_path or not trusted:
                continue
            candidate = checkpoint.get("proxy_video")
            if not isinstance(candidate, str) or not candidate:
                continue
            path = Path(candidate).expanduser()
            if not path.is_file() or path.stat().st_size <= 0:
                continue
            try:
                start_ms = int(parameters["analysis_start_ms"])
                end_ms = int(parameters["analysis_end_ms"])
                if (start_ms != int(video.get("analysis_start_ms") or 0)
                    or end_ms != int(video.get("analysis_end_ms") or video.get("duration_ms") or 0)):
                    continue
            except (KeyError, TypeError, ValueError):
                continue
            if end_ms > start_ms:
                return path.resolve(), start_ms, end_ms
        return None

    @staticmethod
    def _source_fingerprint(path: Path) -> str:
        return fingerprint(path)

    @classmethod
    def _validated_original_source(cls, video: Dict[str, Any], verify_content: bool = True) -> Path:
        source = Path(video["source_path"])
        if not source.is_file():
            raise ProtocolError("VIDEO_NOT_FOUND", f"原始视频不存在: {source}")
        stat = source.stat()
        stored_size = video.get("source_size_bytes")
        stored_mtime = video.get("source_mtime_ns")
        stored_fingerprint = video.get("source_fingerprint")
        metadata_changed = (
            stored_size is not None
            and stored_mtime is not None
            and (
                int(stored_size) != stat.st_size
                or int(stored_mtime) != stat.st_mtime_ns
            )
        )
        content_changed = False
        metadata_matches = stored_size is not None and stored_mtime is not None and not metadata_changed
        if (verify_content or not metadata_matches) and isinstance(stored_fingerprint, str) and stored_fingerprint:
            try:
                content_changed = stored_fingerprint != cls._source_fingerprint(source)
            except OSError:
                content_changed = True
        if metadata_changed or content_changed:
            raise ProtocolError(
                "VIDEO_SOURCE_CHANGED",
                "原视频内容已变化，请重新导入视频并校准篮筐区域",
            )
        return source

    _validated_source = _validated_original_source

    def _ensure_detector_ready(self, model_path, device, cancel_check=None, process_callback=None):
        return self._detector_preflight.ensure(
            Path(__file__).resolve().parents[3], model_path, device,
            cancel_check=cancel_check, process_callback=process_callback,
        )

    def suggest_roi(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        """Find a stable hoop in a short full-frame scan and suggest a ball ROI."""
        store = self._require_store(payload)
        video_id = payload.get("video_id")
        video = store.video(video_id) if isinstance(video_id, str) else None
        if not video:
            raise ProtocolError("VIDEO_NOT_FOUND", "自动 ROI 任务缺少有效视频")
        source = self._validated_source(video)

        repo_root = Path(__file__).resolve().parents[3]
        model_path = Path(
            payload.get("model_path")
            or self._default_model_path(repo_root)
        ).expanduser().resolve()
        if not model_path.is_file():
            raise ProtocolError("MODEL_LOAD_FAILED", f"模型不存在: {model_path}")

        try:
            sample_fps = float(payload.get("sample_fps", 1.0))
            duration = min(float(payload.get("duration", 20.0)), 20.0)
            max_samples = min(int(payload.get("max_samples", 12)), 12)
            confidence = float(payload.get("confidence", 0.05))
            start_ms = max(0.0, float(payload.get("start_ms", 0.0)))
        except (TypeError, ValueError) as exc:
            raise ProtocolError("INVALID_REQUEST", "自动 ROI 参数格式无效") from exc
        if (
            not math.isfinite(sample_fps)
            or sample_fps <= 0
            or not math.isfinite(duration)
            or duration <= 0
            or max_samples <= 0
            or not math.isfinite(confidence)
            or confidence <= 0
            or confidence >= 1
            or not math.isfinite(start_ms)
        ):
            raise ProtocolError("INVALID_REQUEST", "自动 ROI 参数必须在有效范围内")

        device = str(payload.get("device") or "auto").strip().lower()
        self._ensure_detector_ready(model_path, device)
        output = store.root / "artifacts" / "detections" / f"roi_suggestion_{video_id}.json"
        script = repo_root / "scripts" / "detect_auto_roi.py"
        user_rotation = safe_user_rotation(video.get("user_rotation"))
        command = [
            sys.executable,
            str(script),
            "--video",
            str(source),
            "--model",
            str(model_path),
            "--start",
            str(start_ms / 1000.0),
            "--output",
            str(output),
            "--sample-fps",
            str(sample_fps),
            "--duration",
            str(duration),
            "--max-samples",
            str(max_samples),
            "--conf",
            str(confidence),
            "--device",
            str(payload.get("device") or "auto").strip().lower(),
            *(["--user-rotation", str(user_rotation)] if user_rotation else []),
        ]
        check_cancelled()
        try:
            subprocess.run(
                command,
                check=True,
                capture_output=True,
                stdin=subprocess.DEVNULL,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=120,
            )
            result = json.loads(output.read_text(encoding="utf-8"))
        except (
            OSError,
            subprocess.CalledProcessError,
            subprocess.TimeoutExpired,
            json.JSONDecodeError,
        ) as exc:
            details = f"{exc}\n{getattr(exc, 'stderr', '') or ''}"
            if is_runtime_failure(details):
                self._detector_preflight.invalidate()
                raise runtime_error(details) from exc
            raise ProtocolError("ROI_DETECTION_FAILED", f"自动 ROI 检测失败: {exc}") from exc

        if not result.get("success") or not isinstance(result.get("roi"), dict):
            raise ProtocolError(
                "ROI_NOT_FOUND",
                result.get("message") or "未自动定位到篮筐，请手动框选检测区域",
                {"suggestion": result},
            )
        roi = result["roi"]
        calibration = {
            "source": result.get("source", "auto_hoop_model"),
            "confidence": result.get("confidence"),
            "stability": result.get("stability"),
            "samples": result.get("samples"),
            "hoop_bbox": result.get("hoop_bbox"),
        }
        duration_ms = video.get("duration_ms")
        duration_limit = int(duration_ms) if duration_ms is not None else 1000
        begin_commit()
        return {
            "roi": roi,
            "calibration": calibration,
            "suggestion": result,
            "preview_time_ms": max(
                0,
                min(
                    int(result.get("preview_time_ms", 1000)),
                    duration_limit,
                ),
            ),
        }

    @staticmethod
    def _default_model_path(repo_root: Path) -> Path:
        tracked = repo_root / "models" / "bball_model.pt"
        if tracked.is_file():
            return tracked
        return repo_root / "third_party" / "basketball-shot-detection" / "bball_model.pt"

    @staticmethod
    def _parse_ratio(value: Any) -> float | None:
        if not isinstance(value, str) or "/" not in value:
            return None
        numerator, denominator = value.split("/", 1)
        try:
            ratio = float(numerator) / float(denominator)
        except (ValueError, ZeroDivisionError):
            return None
        return ratio if math.isfinite(ratio) and ratio > 0 else None

    def _project_identity(self, store: ProjectStore) -> tuple:
        try:
            stat = store.db_path.stat()
            project = store.project()
        except (OSError, sqlite3.Error) as exc:
            raise ProtocolError("PROJECT_NOT_FOUND", "项目已被删除或替换") from exc
        if not project:
            raise ProtocolError("PROJECT_INVALID", "项目尚未初始化")
        return stat.st_dev, stat.st_ino, project["id"]

    def _check_project_identity(self, store: ProjectStore, identity: tuple) -> None:
        check_cancelled()
        if self._project_identity(store) != identity:
            raise ProtocolError("PROJECT_CHANGED", "项目已被删除或替换")

    @staticmethod
    def _source_identity(path: Path) -> tuple:
        try:
            stat = path.stat()
        except OSError as exc:
            raise ProtocolError("VIDEO_SOURCE_CHANGED", "原视频不存在或读取期间发生变化") from exc
        return stat.st_dev, stat.st_ino, stat.st_size, stat.st_mtime_ns

    @staticmethod
    def _source_path(payload: Dict[str, Any]) -> Path:
        raw = payload.get("video_path")
        if not isinstance(raw, str) or not raw.strip():
            raise ProtocolError("INVALID_REQUEST", "缺少 video_path")
        path = Path(raw).expanduser().absolute()
        if not path.is_file():
            raise ProtocolError("VIDEO_NOT_FOUND", f"视频不存在: {path}")
        return path

    def _check_source_identity(self, path: Path, identity: tuple) -> None:
        check_cancelled()
        if self._source_identity(path) != identity:
            raise ProtocolError("VIDEO_SOURCE_CHANGED", "读取期间原视频发生变化，请重试")

    def link_video(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        store = self._require_store(payload)
        identity = self._project_identity(store)
        source = self._source_path(payload)
        source_identity = self._source_identity(source)
        metadata = self.inspect_video(payload)
        self._check_source_identity(source, source_identity)
        metadata["source_fingerprint"] = self._source_fingerprint(Path(metadata["source_path"]))
        self._check_source_identity(source, source_identity)
        source_stat = Path(metadata["source_path"]).stat()
        if (source_stat.st_size, source_stat.st_mtime_ns) != (metadata["source_size_bytes"], metadata["source_mtime_ns"]):
            raise ProtocolError("VIDEO_SOURCE_CHANGED", "读取期间原视频发生变化，请重试")
        self._check_project_identity(store, identity)
        # Duplicate sources are not added twice on retry.
        for video in store.list_videos():
            if Path(video["source_path"]).resolve() == Path(metadata["source_path"]).resolve():
                if video.get("source_fingerprint") != metadata["source_fingerprint"]:
                    raise ProtocolError("VIDEO_SOURCE_CHANGED", "原视频已变化，请重新定位视频")
                self._check_source_identity(source, source_identity)
                begin_commit()
                return {"video": video}
        # 外部进程仍可能在最终检查之后（包括提交期间或之后）替换原文件。
        self._check_source_identity(source, source_identity)
        begin_commit()
        return {"video": store.link_video(metadata)}

    def reorder_videos(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        video_ids = payload.get("video_ids")
        if not isinstance(video_ids, list) or not all(isinstance(item, str) for item in video_ids):
            raise ProtocolError("INVALID_REQUEST", "video_ids 必须是字符串列表")
        try:
            videos = self._require_store(payload).reorder_videos(video_ids)
        except ValueError as exc:
            raise ProtocolError("INVALID_REQUEST", "video_ids 必须包含项目里的全部视频") from exc
        return {"videos": videos}

    def set_analysis_queue(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        video_ids = payload.get("video_ids")
        if not isinstance(video_ids, list) or not all(isinstance(item, str) for item in video_ids):
            raise ProtocolError("INVALID_REQUEST", "video_ids 必须是字符串列表")
        try:
            before_seconds = float(payload.get("before_seconds", 3))
            after_seconds = float(payload.get("after_seconds", 1))
        except (TypeError, ValueError) as exc:
            raise ProtocolError("INVALID_REQUEST", "片段前后秒数格式无效") from exc
        if not (math.isfinite(before_seconds) and before_seconds >= 0 and math.isfinite(after_seconds) and after_seconds > 0):
            raise ProtocolError("INVALID_REQUEST", "片段前后秒数必须在有效范围内")
        try:
            queue = self._require_store(payload).set_analysis_queue(video_ids, before_seconds, after_seconds)
        except (LookupError, ValueError) as exc:
            raise ProtocolError("INVALID_REQUEST", "排队的视频必须属于当前项目且不重复") from exc
        return {"analysis_queue": queue}

    def relink_video(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        raw_path = payload.get("video_path")
        video_id = payload.get("video_id")
        if not isinstance(video_id, str) or not video_id:
            raise ProtocolError("INVALID_REQUEST", "缺少 video_id")
        if not isinstance(raw_path, str) or not raw_path.strip():
            raise ProtocolError("INVALID_REQUEST", "缺少 video_path")
        store = self._require_store(payload)
        if not store.video(video_id):
            raise ProtocolError("VIDEO_NOT_FOUND", "视频不存在")
        project = store.project()
        if not project:
            raise ProtocolError("PROJECT_INVALID", "项目尚未初始化")
        identity = self._project_identity(store)
        previous_video = store.video(video_id)
        with self._job_lock:
            shooter_jobs.reconcile(self, store, project["id"])
            shooter_jobs.guard_relink(store, project["id"])
            active = store.list_jobs(
                project_id=project["id"],
                states=("queued", "running"),
                video_id=video_id,
            )
            if active:
                raise ProtocolError(
                    "PROJECT_BUSY",
                    "视频仍有分析或导出任务运行，请先取消任务后再重新关联",
                    {"job_ids": [job["id"] for job in active]},
                )
        source = self._source_path(payload)
        source_identity = self._source_identity(source)
        metadata = self.inspect_video({"video_path": raw_path})
        self._check_source_identity(source, source_identity)
        metadata["source_fingerprint"] = self._source_fingerprint(Path(metadata["source_path"]))
        self._check_source_identity(source, source_identity)
        source_stat = Path(metadata["source_path"]).stat()
        if (source_stat.st_size, source_stat.st_mtime_ns) != (metadata["source_size_bytes"], metadata["source_mtime_ns"]):
            raise ProtocolError("VIDEO_SOURCE_CHANGED", "读取期间原视频发生变化，请重试")
        with self._job_lock:
            shooter_jobs.guard_relink(store, project["id"])
            self._check_project_identity(store, identity)
            if store.video(video_id) != previous_video:
                raise ProtocolError("PROJECT_CHANGED", "视频已被修改，请重试")
            self._check_source_identity(source, source_identity)
            begin_commit()
            try:
                video = store.relink_video(video_id, metadata)
            except (LookupError, ValueError) as exc:
                raise ProtocolError("VIDEO_NOT_FOUND", str(exc)) from exc
        return {"video": video}

    def relink_video_source(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        video_id = payload.get("video_id")
        new_path = payload.get("new_path")
        if not isinstance(video_id, str) or not video_id:
            raise ProtocolError("INVALID_REQUEST", "缺少 video_id")
        if not isinstance(new_path, str) or not new_path.strip():
            raise ProtocolError("INVALID_REQUEST", "缺少 new_path")
        resolved = Path(new_path).expanduser().resolve()
        if not os.path.isfile(resolved):
            raise ProtocolError("VIDEO_NOT_FOUND", f"视频不存在: {resolved}")
        store = self._require_store(payload)
        previous_video = store.video(video_id)
        if not previous_video:
            raise ProtocolError("VIDEO_NOT_FOUND", "视频不存在")
        project = store.project()
        if not project:
            raise ProtocolError("PROJECT_INVALID", "项目尚未初始化")

        def _guard_busy() -> None:
            if str(store.root) in self._export_projects:
                raise ProtocolError(
                    "PROJECT_BUSY",
                    "项目仍有任务运行，请先取消任务后再重新定位原视频",
                )
            shooter_jobs.reconcile(self, store, project["id"])
            shooter_jobs.guard_relink(store, project["id"])
            active = store.list_jobs(
                project_id=project["id"],
                states=("queued", "running"),
            )
            if active:
                raise ProtocolError(
                    "PROJECT_BUSY",
                    "项目仍有任务运行，请先取消任务后再重新定位原视频",
                    {"job_ids": [job["id"] for job in active]},
                )

        with self._job_lock:
            _guard_busy()

        source_identity = self._source_identity(resolved)
        stored_fingerprint = previous_video.get("source_fingerprint")
        next_fingerprint: str | None = None
        if isinstance(stored_fingerprint, str) and stored_fingerprint:
            next_fingerprint = self._source_fingerprint(resolved)
            self._check_source_identity(resolved, source_identity)
            if next_fingerprint != stored_fingerprint:
                raise ProtocolError(
                    "VIDEO_SOURCE_CHANGED",
                    "所选文件与原视频内容不一致，请重新选择原视频文件；如需更换为新视频，请新建项目",
                )

        with self._job_lock:
            _guard_busy()
            if store.video(video_id) != previous_video:
                raise ProtocolError("PROJECT_CHANGED", "视频已被修改，请重试")
            self._check_source_identity(resolved, source_identity)
            begin_commit()
            try:
                video = store.relink_video_source(
                    video_id,
                    str(resolved),
                    source_size_bytes=source_identity[2],
                    source_mtime_ns=source_identity[3],
                    source_fingerprint=next_fingerprint,
                )
            except FileNotFoundError as exc:
                raise ProtocolError("VIDEO_NOT_FOUND", f"视频不存在: {resolved}") from exc
            except ValueError as exc:
                if str(exc) == "VIDEO_SOURCE_CHANGED":
                    raise ProtocolError(
                        "VIDEO_SOURCE_CHANGED",
                        "所选文件与原视频内容不一致，请重新选择原视频文件；如需更换为新视频，请新建项目",
                    ) from exc
                raise ProtocolError("VIDEO_NOT_FOUND", str(exc)) from exc
            except LookupError as exc:
                raise ProtocolError("VIDEO_NOT_FOUND", str(exc)) from exc
        details = self.get_project_details({"project_root": str(store.root)})
        return {"video": video, "details": details}

    def set_video_user_rotation(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        video_id = payload.get("video_id")
        if not isinstance(video_id, str) or not video_id:
            raise ProtocolError("INVALID_REQUEST", "缺少 video_id")
        if "user_rotation" not in payload:
            raise ProtocolError("INVALID_REQUEST", "缺少 user_rotation")
        try:
            user_rotation = normalize_user_rotation(payload.get("user_rotation"))
        except ValueError as exc:
            raise ProtocolError("INVALID_REQUEST", "旋转角度仅支持 0、90、180、270") from exc
        clear_analysis = payload.get("clear_analysis", False)
        if not isinstance(clear_analysis, bool):
            raise ProtocolError("INVALID_REQUEST", "clear_analysis 必须是布尔值")
        store = self._require_store(payload)
        project = store.project()
        if not project:
            raise ProtocolError("PROJECT_INVALID", "项目尚未初始化")
        with self._job_lock:
            if str(store.root) in self._export_projects:
                raise ProtocolError(
                    "PROJECT_BUSY",
                    "项目仍有任务运行，请先取消任务后再旋转视频",
                )
            shooter_jobs.reconcile(self, store, project["id"])
            active = store.list_jobs(
                project_id=project["id"],
                states=("queued", "running"),
            )
            if active:
                raise ProtocolError(
                    "PROJECT_BUSY",
                    "项目仍有任务运行，请先取消任务后再旋转视频",
                    {"job_ids": [job["id"] for job in active]},
                )
            try:
                result = store.set_video_user_rotation(
                    video_id,
                    user_rotation,
                    clear_analysis=clear_analysis,
                )
            except LookupError as exc:
                raise ProtocolError("VIDEO_NOT_FOUND", "视频不存在") from exc
            except ValueError as exc:
                if str(exc) == "ANALYSIS_CLEAR_CONFIRMATION_REQUIRED":
                    raise ProtocolError(
                        "ANALYSIS_CLEAR_CONFIRMATION_REQUIRED",
                        "旋转视频将清空当前视频的分析结果，请确认后继续",
                    ) from exc
                raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
            cache = getattr(self, "_proxy_probe_cache", None)
            if isinstance(cache, dict):
                cache.clear()
        return {**result, "statistics": store.statistics()}

    def _preview_frame_vf(
        self,
        source: Path,
        scale: str = "scale=640:-2",
        *,
        user_rotation: int = 0,
    ) -> str:
        """抽帧用的 -vf：HDR 源片先做与导出一致的 SDR 色调映射，再应用手动旋转，最后缩放。

        判定复用 color_plan（PQ/HLG+10bit+BT.2020 且 ffmpeg 有 zscale/tonemap）；
        不满足条件时不映射，保持原行为。代理视频是 SDR 且已带手动旋转，不走这里。
        """
        rotate = ffmpeg_user_rotation_filter(user_rotation)
        tonemap = False
        try:
            info = self.inspect_video({"video_path": str(source)})
            tonemap, warning = color_plan(info)
            if warning:
                log_diagnostic(f"preview color warning: {warning}")
        except (ProtocolError, OSError) as exc:
            log_diagnostic(f"preview HDR probe failed: {exc}")
        if tonemap:
            log_diagnostic(f"preview tonemap enabled: {source.name}")
        return ",".join(
            part for part in (TONEMAP_FILTER if tonemap else None, rotate, scale) if part
        )

    def _cached_proxy_probe(self, proxy_path) -> Dict[str, Any]:
        """审核页批量取预览时，每个时间点都会为校验几何而 ffprobe 同一个代理
        文件；大项目里同一代理会被探测上百次。按 (路径, 大小, mtime_ns) 缓存
        探测结果，代理被重写时键自然失效。只在 heavy 单线程上被调用。"""
        cache_key = None
        try:
            stat = Path(proxy_path).stat()
            cache_key = (str(proxy_path), stat.st_size, stat.st_mtime_ns)
        except OSError:
            pass
        cache = getattr(self, "_proxy_probe_cache", None)
        if cache is None:
            cache = self._proxy_probe_cache = {}
        if cache_key is not None and cache_key in cache:
            return cache[cache_key]
        info = self.inspect_video({"video_path": str(proxy_path)})
        if cache_key is not None:
            if len(cache) >= 16:
                cache.pop(next(iter(cache)))
            cache[cache_key] = info
        return info

    def extract_preview(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        store = self._require_store(payload)
        identity = self._project_identity(store)
        video_id = payload.get("video_id")
        video = store.video(video_id) if isinstance(video_id, str) else None
        if not video:
            raise ProtocolError("VIDEO_NOT_FOUND", "预览任务缺少有效视频")
        # Preview can trust matching file metadata; analysis and export verify content.
        source = self._validated_source(video, verify_content=False)
        try:
            duration_ms = video.get("duration_ms")
            duration_limit = int(duration_ms) if duration_ms is not None else 1000
            time_ms = max(0, min(int(payload.get("time_ms", 1000)), duration_limit))
        except (TypeError, ValueError) as exc:
            raise ProtocolError("INVALID_REQUEST", "预览时间格式无效") from exc
        shooter_cover = payload.get("shooter_cover") is True
        output = payload.get("output_path")
        output_path = self._preview_path(store, video, time_ms)
        if shooter_cover:
            output_path = output_path.parent / "shooters" / output_path.name
        if isinstance(output, str) and output.strip():
            output_path = Path(output).expanduser()
        if not output_path.is_absolute():
            output_path = store.root / output_path
        output_path = output_path.resolve()
        if output_path.is_file() and output_path.stat().st_size > 0:
            begin_commit()
            return {"path": str(output_path), "time_ms": time_ms}
        self._check_project_identity(store, identity)
        output_path.parent.mkdir(parents=True, exist_ok=True)
        temporary_path = output_path.with_name(
            f".{output_path.stem}.{os.getpid()}.tmp{output_path.suffix}"
        )
        # 分析留下的代理文件小很多，覆盖到的时间点优先用它取帧（16GB 原片每张约 47 秒）；
        # 代理保持原片宽高比，帧率只有 3–5 帧，预览帧最多偏差一个采样间隔。
        frame_input, frame_time_ms = source, time_ms
        proxy_tonemap = False
        proxy = None if shooter_cover else self._latest_proxy_video(store, video["id"])
        if proxy is not None and proxy[1] <= time_ms < proxy[2] - 1000:
            try:
                info = self._cached_proxy_probe(proxy[0])
                pw, ph = int(info.get("width") or 0), int(info.get("height") or 0)
                vw, vh = int(video.get("width") or 0), int(video.get("height") or 0)
                duration = int(info.get("duration_ms") or 0)
                if (pw <= 0 or ph <= 0 or vw <= 0 or vh <= 0
                    or abs(pw / ph - vw / vh) > 0.02
                    or abs(duration - (proxy[2] - proxy[1])) > 600
                    or int(info.get("rotation") or 0) != 0):
                    raise ValueError("proxy geometry or duration invalid")
                frame_input, frame_time_ms = proxy[0], time_ms - proxy[1]
                # 新代理在生成时已转成 SDR；旧代理可能仍带 HDR 标记（HLG/PQ），
                # 按其自身色彩信息决定是否映射，避免预览发白。
                proxy_tonemap, _ = color_plan(info)
            except (ProtocolError, OSError, ValueError, TypeError):
                check_cancelled()
        user_rotation = safe_user_rotation(video.get("user_rotation"))
        def extract(frame: Path, offset: int) -> None:
            # 源片可能显 HDR（PQ/HLG），抽帧时与导出同条件映射到 SDR。
            rot_kwargs = {"user_rotation": user_rotation} if user_rotation else {}
            if shooter_cover:
                vf = self._preview_frame_vf(
                    frame, "scale='min(iw,1920)':-2", **rot_kwargs
                )
            elif frame == source:
                vf = self._preview_frame_vf(frame, **rot_kwargs)
            elif proxy_tonemap:
                vf = f"{TONEMAP_FILTER},scale=640:-2"
            else:
                vf = "scale=640:-2"
            command = [
                resolve_media_tool("ffmpeg"), "-y", "-hide_banner", "-loglevel", "error",
                "-ss", f"{offset / 1000:.3f}", "-i", str(frame),
                "-frames:v", "1", "-vf", vf, "-q:v", "2" if shooter_cover else "3", str(temporary_path),
            ]
            # NAS/共享文件夹上的 4K HEVC 首帧 seek 可能远慢于本地文件,
            # 20 秒不够;放宽到 60 秒,避免网络视频预览误报失败。
            check_cancelled()
            options = dict(stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                           stderr=subprocess.PIPE, text=True, encoding="utf-8", errors="replace")
            if os.name == "nt":
                options["creationflags"] = subprocess.CREATE_NEW_PROCESS_GROUP | subprocess.CREATE_NO_WINDOW
            else:
                options["start_new_session"] = True
            process = subprocess.Popen(command, **options)
            started = time.monotonic()
            try:
                while True:
                    check_cancelled()
                    remaining = 60 - (time.monotonic() - started)
                    if remaining <= 0:
                        raise subprocess.TimeoutExpired(command, 60)
                    try:
                        stdout, stderr = process.communicate(timeout=min(0.1, remaining))
                        break
                    except subprocess.TimeoutExpired:
                        continue
                check_cancelled()
                if process.returncode:
                    raise subprocess.CalledProcessError(process.returncode, command, stdout, stderr)
            finally:
                if process.poll() is None:
                    terminate_process(process)
                process.communicate()
            if not temporary_path.is_file() or temporary_path.stat().st_size == 0:
                raise OSError("预览帧未生成")
        try:
            try:
                extract(frame_input, frame_time_ms)
            except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired):
                temporary_path.unlink(missing_ok=True)
                check_cancelled()
                if frame_input == source:
                    raise
                self._check_project_identity(store, identity)
                extract(source, time_ms)
            self._check_project_identity(store, identity)
            begin_commit()
            temporary_path.replace(output_path)
        except ProtocolError:
            temporary_path.unlink(missing_ok=True)
            raise
        except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired) as exc:
            temporary_path.unlink(missing_ok=True)
            raise ProtocolError("VIDEO_OPEN_FAILED", f"无法提取预览帧: {exc}") from exc
        if not output_path.is_file():
            raise ProtocolError("VIDEO_OPEN_FAILED", "预览帧未生成")
        return {"path": str(output_path), "time_ms": time_ms}

    @staticmethod
    def _preview_path(
        store: ProjectStore,
        video: Dict[str, Any],
        time_ms: int,
    ) -> Path:
        fingerprint = hashlib.sha256(
            (
                f"{video.get('source_size_bytes')}:{video.get('source_mtime_ns')}:"
                f"{video.get('source_path')}:{video.get('source_fingerprint')}:"
                f"{video.get('rotation')}:{safe_user_rotation(video.get('user_rotation'))}:"
                f"{video.get('analysis_start_ms')}:{video.get('analysis_end_ms')}"
            ).encode("utf-8")
        ).hexdigest()[:12]
        return (
            store.root
            / "artifacts"
            / "previews"
            / f"{video['id']}_{fingerprint}_{max(0, int(time_ms))}ms.jpg"
        )

    def _prepare_candidate_previews(
        self,
        *,
        store: ProjectStore,
        source: Path,
        video: Dict[str, Any],
        video_id: str,
        rows: list[Dict[str, Any]],
        job_id: str,
        cancel_event: threading.Event | None,
    ) -> Dict[str, int]:
        preview_dir = store.root / "artifacts" / "previews"
        preview_dir.mkdir(parents=True, exist_ok=True)
        generated = 0
        reused = 0
        failed = 0
        total = max(1, len(rows))

        def prepare_one(index: int, row: Dict[str, Any]) -> str:
            if cancel_event and cancel_event.is_set():
                raise PipelineCancelled("JOB_CANCELLED")
            time_ms = max(0, int(row["event_time_ms"]))
            output_path = self._preview_path(store, video, time_ms)
            if output_path.is_file() and output_path.stat().st_size > 0:
                return "reused"
            temporary_path = output_path.with_name(
                f".{output_path.stem}.{job_id}.{index}.tmp{output_path.suffix}"
            )
            # 分析结束后对原片抽候选封面：HDR 源与导出同条件映射到 SDR，避免过曝。
            cand_rot = safe_user_rotation(video.get("user_rotation"))
            vf = (
                self._preview_frame_vf(source, user_rotation=cand_rot)
                if cand_rot
                else self._preview_frame_vf(source)
            )
            command = [
                resolve_media_tool("ffmpeg"), "-y", "-hide_banner", "-loglevel", "error",
                "-ss", f"{time_ms / 1000:.3f}", "-i", str(source),
                "-frames:v", "1", "-vf", vf, "-q:v", "3",
                str(temporary_path),
            ]
            popen_kwargs: Dict[str, Any] = {
                # 不继承 stdin,保护宿主 JSONL 管道(见 analysis.run_pipeline)。
                "stdin": subprocess.DEVNULL,
                "stdout": subprocess.PIPE,
                "stderr": subprocess.PIPE,
                "text": True,
            }
            if os.name == "nt":
                popen_kwargs["creationflags"] = subprocess.CREATE_NEW_PROCESS_GROUP
            else:
                popen_kwargs["start_new_session"] = True
            process = subprocess.Popen(command, **popen_kwargs)
            self._set_job_process(job_id, process)
            try:
                while True:
                    try:
                        _, stderr = process.communicate(timeout=0.1)
                        break
                    except subprocess.TimeoutExpired:
                        if cancel_event and cancel_event.is_set():
                            terminate_process(process)
                            process.communicate()
                            raise PipelineCancelled("JOB_CANCELLED")
                if (
                    process.returncode == 0
                    and temporary_path.is_file()
                    and temporary_path.stat().st_size > 0
                ):
                    temporary_path.replace(output_path)
                    return "generated"
                if stderr:
                    print(
                        f"candidate preview failed at {time_ms}ms: {stderr[-500:]}",
                        file=sys.stderr,
                    )
                return "failed"
            finally:
                temporary_path.unlink(missing_ok=True)
                self._clear_job_process(job_id, process)

        with ThreadPoolExecutor(
            max_workers=min(2, max(1, len(rows))),
            thread_name_prefix=f"preview-{job_id}",
        ) as executor:
            futures = [
                executor.submit(prepare_one, index, row)
                for index, row in enumerate(rows)
            ]
            try:
                for future in as_completed(futures):
                    result = future.result()
                    if result == "generated":
                        generated += 1
                    elif result == "reused":
                        reused += 1
                    else:
                        failed += 1
                    completed = generated + reused + failed
                    store.update_job(
                        job_id,
                        state="running",
                        stage="prepare_review_previews",
                        progress=0.96 + 0.035 * (completed / total),
                    )
            except PipelineCancelled:
                if cancel_event:
                    cancel_event.set()
                for future in futures:
                    future.cancel()
                raise
        return {"generated": generated, "reused": reused, "failed": failed}

    def save_roi(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        required = ("video_id", "x1", "y1", "x2", "y2")
        missing = [key for key in required if key not in payload]
        if missing:
            raise ProtocolError("INVALID_REQUEST", f"缺少字段: {', '.join(missing)}")
        try:
            roi = self._require_store(payload).save_roi(payload["video_id"], payload)
        except (KeyError, LookupError, ValueError) as exc:
            raise ProtocolError("ROI_INVALID", str(exc)) from exc
        return {"roi": roi}

    def set_analysis_range(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        video_id = payload.get("video_id")
        if not isinstance(video_id, str) or not video_id:
            raise ProtocolError("VIDEO_NOT_FOUND", "缺少有效 video_id")
        try:
            start_ms = int(payload["start_ms"])
            end_ms = int(payload["end_ms"])
            video = self._require_store(payload).set_analysis_range(video_id, start_ms, end_ms)
        except (KeyError, TypeError, ValueError) as exc:
            raise ProtocolError("ANALYSIS_RANGE_INVALID", "分析范围无效") from exc
        except LookupError as exc:
            raise ProtocolError("VIDEO_NOT_FOUND", "视频不存在") from exc
        return {"video": video}

    def _create_analysis_job(self, payload: Dict[str, Any], *, prepare_id=None) -> Dict[str, Any]:
        store = self._require_store(payload)
        project = store.project()
        if not project:
            raise ProtocolError("INVALID_REQUEST", "项目尚未初始化")
        video_id = payload.get("video_id")
        if not isinstance(video_id, str) or not store.video(video_id):
            raise ProtocolError("VIDEO_NOT_FOUND", "分析任务缺少有效视频")
        if not store.active_roi(video_id):
            raise ProtocolError("ROI_INVALID", "请先框好篮筐再开始分析")
        mode = payload.get("mode") or store.analysis_mode()
        if mode not in {"fast", "standard"}:
            raise ProtocolError("ANALYSIS_MODE_INVALID", "分析模式必须是 fast 或 standard")
        video = store.video(video_id)
        if video:
            source_for_space = Path(video["source_path"])
            self._ensure_disk_space(store.root, source_for_space)
        try:
            sample_fps = float(payload.get("sample_fps", 10))
            window_seconds = float(payload.get("window_seconds", 2.5))
            before_seconds = float(payload.get("before_seconds", 3))
            after_seconds = float(payload.get("after_seconds", 1))
        except (TypeError, ValueError) as exc:
            raise ProtocolError("INVALID_REQUEST", "分析参数格式无效") from exc
        if (
            not math.isfinite(sample_fps) or sample_fps <= 0
            or not math.isfinite(window_seconds) or window_seconds <= 0
            or not math.isfinite(before_seconds) or before_seconds < 0
            or not math.isfinite(after_seconds) or after_seconds <= 0
        ):
            raise ProtocolError("INVALID_REQUEST", "分析参数必须在有效范围内")
        # auto 由各脚本按 cuda > dml > coreml > mps > cpu 解析;显式指定时不可用会降级到 cpu。
        # coreml 是 macOS Apple Silicon 上的 ONNX Runtime Metal 后端,只在装了 onnxruntime
        # 且存在静态模型时生效,否则自动回落到 mps/cpu。
        device = str(payload.get("device") or "auto").strip().lower()
        if device not in {"auto", "cpu", "cuda", "mps", "dml", "coreml"}:
            raise ProtocolError("INVALID_REQUEST", "推理设备必须是 auto/cpu/cuda/mps/dml/coreml")
        analysis_start_ms = int(video.get("analysis_start_ms") or 0)
        analysis_end_ms = int(video.get("analysis_end_ms") or video.get("duration_ms") or 0)
        if analysis_end_ms <= analysis_start_ms:
            raise ProtocolError("ANALYSIS_RANGE_INVALID", "分析范围无效")
        checkpoint = {
            "mode": mode,
            "device": device,
            "sample_fps": sample_fps,
            "window_seconds": window_seconds,
            "before_seconds": before_seconds,
            "after_seconds": after_seconds,
            "analysis_start_ms": analysis_start_ms,
            "analysis_end_ms": analysis_end_ms,
            "algorithm_version": ANALYSIS_ALGORITHM_VERSION,
        }
        if prepare_id is not None:
            checkpoint.update({key: payload[key] for key in ("prepare_id", "prepare_options", "prepare_video_ids")})
        store.set_analysis_mode(mode)
        return {"job": store.create_job(project["id"], video_id, "analysis", checkpoint, prepare_id=prepare_id)}

    def _require_idle_heavy_worker(self):
        if self._prepare_threads or any(t.is_alive() for t in self._job_threads.values()):
            raise ProtocolError("JOB_ALREADY_RUNNING", "有其他分析或导出正在跑，请等它结束再试")

    def _unfinished_heavy_jobs(
        self,
        store: ProjectStore,
        project_id: str,
    ) -> list[Dict[str, Any]]:
        with store.connect() as db:
            store.guard_preparation(db)
        self._reconcile_export_jobs(store, project_id)
        shooter_jobs.reconcile(self, store, project_id)
        active = store.list_jobs(project_id=project_id, states=("queued", "running"))
        for job in active:
            if job["type"] == "shooter_grouping":
                raise ProtocolError("JOB_ALREADY_RUNNING", "本项目正在识别投篮人", {"job_ids": [job["id"]]})
        return [job for job in active if job["type"] in {"analysis", "export"}]

    def start_shooter_grouping(self, payload):
        return shooter_jobs.start(self, payload)

    def list_shooters(self, payload):
        store = self._require_store(payload)
        with shooters.session(store) as db:
            return shooters.snapshot(store, db)

    def edit_shooters(self, payload):
        return shooters.edit(self._require_store(payload), payload)

    def preview_shooter_export(self, payload):
        store = self._require_store(payload)
        try:
            _, _, rows = self._export_candidate_snapshot(
                store, payload.get("video_id"), {**payload, "player_scope": "shooter"})
        except ProtocolError as exc:
            if exc.code != "NO_EXPORT_CANDIDATES":
                raise
            rows = []
        return {"candidates": rows, "candidate_count": len(rows)}

    def start_analysis(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        selected = analysis_prepare.options(payload)
        with self._job_lock:
            self._require_idle_heavy_worker()
            store = self._require_store(payload)
            project = store.project()
            if project:
                active = self._unfinished_heavy_jobs(store, project["id"])
                if active:
                    raise ProtocolError(
                        "JOB_RECOVERY_REQUIRED",
                        "项目存在未完成的分析或导出任务，请先恢复、重试或取消该任务",
                        {"job_ids": [item["id"] for item in active]},
                    )
            if project and any(selected.values()):
                return analysis_prepare.start(self, store, project["id"], payload, selected)
            return self._launch_analysis(payload)

    def _launch_project_worker(self, job_id, worker, args, *, lease=None):
        def run():
            try:
                worker(*args)
            finally:
                if lease is not None:
                    lease.close()

        thread = threading.Thread(target=run, name=job_id, daemon=True)
        self._job_threads[job_id] = thread
        self._job_cancel_events[job_id] = threading.Event()
        try:
            thread.start()
        except RuntimeError:
            self._job_threads.pop(job_id, None)
            self._job_cancel_events.pop(job_id, None)
            raise

    def _launch_analysis(self, payload, *, prepare_id=None):
        lease = heavy_worker_lease() if prepare_id is None else None
        worker_payload = dict(payload)
        if prepare_id is None:
            for key in ("prepare_id", "prepare_options", "prepare_video_ids"):
                worker_payload.pop(key, None)
        try:
            result = self._create_analysis_job(payload, prepare_id=prepare_id)
            job_id = result["job"]["id"]
            try:
                self._launch_project_worker(job_id, self._run_analysis, (worker_payload, job_id), lease=lease)
            except RuntimeError as exc:
                self._require_store(payload).update_job(
                    job_id, state="failed", stage="analysis",
                    error_code="ANALYSIS_FAILED", error_message=str(exc),
                )
                raise ProtocolError("ANALYSIS_FAILED", "无法启动分析任务") from exc
        except BaseException:
            if lease is not None:
                lease.close()
            raise
        return result

    def resume_analysis_prepare(self, payload):
        return analysis_prepare.resume(self, payload)

    def retry_analysis(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        store = self._require_store(payload)
        job_id = payload.get("job_id")
        if not isinstance(job_id, str) or not job_id:
            raise ProtocolError("INVALID_REQUEST", "缺少 job_id")
        previous = store.get_job(job_id)
        parent_id = self._decode_checkpoint(previous or {}).get("prepare_id")
        parent = store.get_job(parent_id) if parent_id else None
        if parent and parent["state"] in analysis_prepare.ACTIVE:
            return self.resume_analysis_prepare({"project_root": str(store.root), "job_id": parent_id})
        with self._job_lock:
            with store.connect() as db:
                store.guard_preparation(db)
            thread = self._job_threads.get(job_id)
            if thread and thread.is_alive():
                raise ProtocolError("JOB_ALREADY_RUNNING", "该分析任务仍在运行")
            job = store.get_job(job_id)
            if not job or job.get("type") != "analysis" or job.get("state") not in {
                "queued", "running", "failed", "cancelled",
            }:
                raise ProtocolError("JOB_NOT_FOUND", "没有可重试的分析任务")
            previous_checkpoint = self._decode_checkpoint(job)
            store.update_job(
                job_id,
                state="cancelled",
                stage="replaced_for_retry",
                error_code="JOB_RETRIED",
                error_message="用户发起重试，旧任务已结束",
                allow_terminal_transition=True,
            )
        retry_payload = dict(payload)
        retry_payload.pop("job_id", None)
        if parent:
            preparation = self._decode_checkpoint(parent)
            retry_payload.update(
                video_id=job["video_id"],
                prepare_options=preparation["prepare_options"],
                prepare_video_ids=preparation["video_ids"][preparation["video_index"]:],
            )
        for key in (
            "mode", "device",
            "sample_fps", "window_seconds", "before_seconds", "after_seconds",
            "proxy_width", "proxy_height", "proxy_fps", "coarse_scale",
            "refine_scale", "conf", "model_path",
        ):
            if key in retry_payload:
                continue
            if key in previous_checkpoint:
                retry_payload[key] = previous_checkpoint[key]
                continue
            parameters = previous_checkpoint.get("analysis_parameters", {})
            if isinstance(parameters, dict) and key in parameters:
                retry_payload[key] = parameters[key]
        return self.start_analysis(retry_payload)

    def retry_export(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        store = self._require_store(payload)
        with store.connect() as db:
            store.guard_preparation(db)
        with closing(heavy_worker_lease()):
            return self._retry_export(store, payload)

    def _retry_export(self, store, payload):
        job_id = payload.get("job_id")
        if not isinstance(job_id, str) or not job_id:
            raise ProtocolError("INVALID_REQUEST", "缺少 job_id")
        with self._job_lock:
            with store.connect() as db:
                store.guard_preparation(db)
            thread = self._job_threads.get(job_id)
            if thread and thread.is_alive():
                raise ProtocolError("JOB_ALREADY_RUNNING", "该导出任务仍在运行")
            job = store.get_job(job_id)
            if not job or job.get("type") != "export":
                raise ProtocolError("JOB_NOT_FOUND", "导出任务不存在")
            job = self._reconcile_export_job(store, job)
            if job.get("state") not in {"failed", "cancelled", "running", "queued"}:
                raise ProtocolError("INVALID_REQUEST", "当前导出任务不可重试")
            checkpoint = self._decode_checkpoint(job)
            if checkpoint.get("recovery", {}).get("outputs"):
                raise ProtocolError("INVALID_REQUEST", "请继续原导出任务，或明确开始一次新导出")
            # The picker submits an exclusions list even when every clip was kept.
            if "exclude_candidate_ids" in checkpoint:
                if not checkpoint.get("candidate_snapshot"):
                    raise ProtocolError("EXPORT_SNAPSHOT_MISSING", "上次导出记录已过期，请重新导出")
                self._check_export_available(store, job["project_id"], replacing_job_id=job_id)
                if "recovery" in checkpoint:
                    checkpoint["recovery"] = self._initial_export_recovery(checkpoint)
                self._end_interrupted_export_for_retry(store, job)
                return {"job": self._launch_export(store, job["project_id"], job["video_id"], checkpoint)}
        retry_payload = {
            "project_root": str(store.root),
            "video_id": job.get("video_id"),
            "mode": checkpoint.get("mode", "separate"),
        }
        if checkpoint.get("output_dir") is not None:
            retry_payload["output_dir"] = checkpoint["output_dir"]
        if checkpoint.get("output_path") is not None:
            retry_payload["output_path"] = checkpoint["output_path"]
        for key in (
            "player_ids",
            "player_scope",
            "player_display_names",
            "include_unassigned",
            "include_non_shot",
            "effect",
            "framing",
            "tiers",
            "tags",
            "tier_rule_version",
        ):
            if key in checkpoint:
                retry_payload[key] = checkpoint[key]
        previous_temp = checkpoint.get("temp_dir") if retry_payload["mode"] != "separate" else None
        if (temp_dir := export_temp_directory(payload.get("temp_dir", previous_temp))) is not None:
            retry_payload["temp_dir"] = str(temp_dir)
        if "recovery" in checkpoint:
            retry_payload["resumable"] = True
        # Check what start_export would reject before ending the old job, so a
        # failed retry leaves the interrupted job retryable.
        video_id = retry_payload["video_id"]
        if not store.project() or (video_id is not None and not store.video(video_id)):
            raise ProtocolError("VIDEO_NOT_FOUND", "导出任务缺少有效视频")
        self._export_candidate_snapshot(store, video_id, retry_payload)
        self._end_interrupted_export_for_retry(store, job)
        return self.start_export(retry_payload)

    @staticmethod
    def _end_interrupted_export_for_retry(store, job):
        if job.get("state") in {"running", "queued"}:
            store.update_job(
                job["id"],
                state="cancelled",
                stage="replaced_for_retry",
                error_code="JOB_RETRIED",
                error_message="用户发起重试，旧任务已结束",
                allow_terminal_transition=True,
            )

    @staticmethod
    def _refined_fallback_overlay(
        match: Dict[str, Any],
        fallback: Dict[str, Any],
    ) -> Dict[str, Any] | None:
        """用精化阶段已扫出的高清轨迹(source 坐标)为兜底候选合成 overlay。

        精化验证失败只是"轨迹串联不出穿框",窗口内的高清球检测依然
        有效;轨迹与 rim 都已是源视频坐标,无需缩放。
        """
        traj = fallback.get("trajectory") or []
        rim = fallback.get("rim") or {}
        if len(traj) < 3 or "rim_y" not in rim or "center_x" not in rim:
            return None
        rim_y = float(rim["rim_y"])
        crossing = trajectory_crossing(traj, rim_y, float(match["time"]))
        return {
            "rim": {
                "center_x": round(float(rim.get("center_x", 0.0)), 1),
                "rim_y": round(rim_y, 1),
                "width": round(float(rim.get("width", 0.0)), 1),
                "height": round(float(rim.get("height", 0.0)) * 0.45, 1),
            },
            "trajectory": traj,
            "crossing": crossing,
            "source": "refined_fallback",
        }

    @staticmethod
    def _coarse_overlay(
        match: Dict[str, Any],
        rim: Dict[str, Any],
        factor: float,
        records: list | None = None,
    ) -> Dict[str, Any] | None:
        """为粗扫兜底候选合成最小可视化 overlay。

        粗扫没有 refine 轨迹,但保留了构成穿框的两次检测(above/below)
        和粗扫 rim 估计;按 proxy->source 比例缩放后供审核页画出
        篮筐框、轨迹与推定穿框点(黄色,valid=False)。轨迹优先取
        穿越前后 ±1.5s 的真实球检测(多点),否则退化为起止两点。
        """
        above = match.get("above")
        below = match.get("below")
        if not isinstance(above, dict) or not isinstance(below, dict):
            return None
        required_point_fields = ("time", "x", "y")
        if any(
            field not in point
            for point in (above, below)
            for field in required_point_fields
        ):
            return None

        def scaled(point: Dict[str, Any]) -> Dict[str, float]:
            return {
                "time": round(float(point.get("time", 0.0) or 0.0), 3),
                "x": round(float(point.get("x", 0.0) or 0.0) * factor, 1),
                "y": round(float(point.get("y", 0.0) or 0.0) * factor, 1),
            }

        rim_width = float(rim.get("width", 0.0) or 0.0) * factor
        rim_height = float(rim.get("height", 0.0) or 0.0) * factor
        rim_center_x = float(rim.get("center_x", 0.0) or 0.0) * factor
        rim_raw_y = float(rim.get("rim_y", 0.0) or 0.0) * factor
        # 与 refine 的 hoop_box_plane 校正一致:YOLO 篮筐框中心偏下,
        # 取框上部为筐口平面。
        plane_y = rim_raw_y - rim_height * 0.28

        event_time = float(match.get("time", 0.0) or 0.0)
        # 从构成候选的 above 真检测双向关联。每帧只取真正最近点，
        # 且门限按筐宽归一化，避免检测顺序和视频尺度改变轨迹。
        chain = link_ball_detections(
            records or [],
            anchor=above,
            rim_width=float(rim.get("width", 0.0) or 0.0),
            start_time=event_time - 1.5,
            end_time=event_time + 1.5,
        )
        trajectory = [
            {
                "time": round(point["time"], 3),
                "x": round(point["x"] * factor, 1),
                "y": round(point["y"] * factor, 1),
            }
            for point in chain
        ]
        if len(trajectory) < 3:
            a = scaled(above)
            b = scaled(below)
            trajectory = [a, b]

        crossing = None
        above_point = scaled(above)
        below_point = scaled(below)
        span = below_point["y"] - above_point["y"]
        if abs(span) > 1e-6 and above_point["y"] <= plane_y <= below_point["y"]:
            t = (plane_y - above_point["y"]) / span
            crossing = {
                "x": round(
                    above_point["x"] + (below_point["x"] - above_point["x"]) * t, 1
                ),
                "y": round(plane_y, 1),
                "time": round(
                    above_point["time"]
                    + (below_point["time"] - above_point["time"]) * t,
                    3,
                ),
                "valid": False,
            }
        return {
            "rim": {
                "center_x": round(rim_center_x, 1),
                "rim_y": round(plane_y, 1),
                "width": round(rim_width, 1),
                "height": round(rim_height * 0.45, 1),
            },
            "trajectory": trajectory,
            "crossing": crossing,
            "source": "coarse_crossing",
        }

    def _run_analysis(self, payload: Dict[str, Any], job_id: str) -> None:
        store = self._require_store(payload)
        analysis_started = time.perf_counter()
        preparation = {key: payload[key] for key in ("prepare_id", "prepare_options", "prepare_video_ids")
                       if key in payload}
        checkpoint: Dict[str, Any] = dict(preparation)

        def checkpoint_with_elapsed() -> Dict[str, Any]:
            return {
                **checkpoint,
                "total_elapsed_ms": round(
                    (time.perf_counter() - analysis_started) * 1000
                ),
            }

        label = f"analysis job={job_id}"
        last_stage = {"name": "validate_input"}

        def elapsed() -> str:
            return f"{time.perf_counter() - analysis_started:.1f}s"

        def log_end(state: str, code: str, message: str) -> None:
            log_diagnostic(
                f"{label} {state} stage={last_stage['name']} elapsed={elapsed()} "
                f"code={code}: {message}"
            )

        try:
            video_id = payload["video_id"]
            video = store.video(video_id)
            roi = store.active_roi(video_id)
            if not video or not roi:
                raise ProtocolError("VIDEO_NOT_FOUND", "分析任务数据已失效")
            # Analysis and review currently share the linked source video.
            # Keep this explicit: the review/export path must never fall back
            # to an analysis proxy unless a future working-video field is
            # added to the persisted video contract.
            source_video = self._validated_source(video)
            repo_root = Path(__file__).resolve().parents[3]
            model_path = Path(payload.get("model_path") or self._default_model_path(repo_root)).expanduser().resolve()
            if not model_path.is_file():
                raise ProtocolError("MODEL_LOAD_FAILED", f"模型不存在: {model_path}")
            mode = payload.get("mode", "standard")
            if mode not in {"fast", "standard"}:
                raise ProtocolError("ANALYSIS_MODE_INVALID", "分析模式必须是 fast 或 standard")
            # 推理设备只影响速度,不改变产物契约,因此不进 analysis_key
            # (否则换设备会重建代理、白跑一遍缓存)。实际后端由各脚本回写日志。
            device = str(payload.get("device") or "auto").strip().lower()
            if mode == "fast":
                proxy_width = 640
                proxy_height = 480
                proxy_fps = 3.0
            else:
                proxy_width = int(payload.get("proxy_width", 960))
                proxy_height = int(payload.get("proxy_height", 720))
                # 10fps:5fps 下一次出手常只留单侧检测点,配不成筐上/下对,
                # 小球/远景/集锦视频大量漏检;翻倍采样实测把候选从 2 提到 5。
                proxy_fps = float(payload.get("proxy_fps", 10))
            source_width = int(video.get("width") or 0)
            source_height = int(video.get("height") or 0)
            if source_width <= 0 or source_height <= 0:
                raise ProtocolError("VIDEO_DIMENSION_INVALID", "视频分辨率无效")
            proxy_fit_scale = min(
                proxy_width / source_width,
                proxy_height / source_height,
            )
            proxy_scale = 1.0 / proxy_fit_scale
            source_roi = [roi[key] for key in ("x1", "y1", "x2", "y2")]
            calibration = roi.get("calibration") if isinstance(roi.get("calibration"), dict) else {}
            raw_net_roi = calibration.get("net_roi") if isinstance(calibration, dict) else None
            net_roi = None
            if isinstance(raw_net_roi, dict):
                try:
                    net_roi = [float(raw_net_roi[key]) for key in ("x1", "y1", "x2", "y2")]
                except (KeyError, TypeError, ValueError):
                    net_roi = None
            proxy_roi = scale_roi_to_proxy(
                roi,
                source_width,
                proxy_width,
                source_height=source_height,
                proxy_height=proxy_height,
            )
            user_rotation = safe_user_rotation(video.get("user_rotation"))
            analysis_parameters = {
                "algorithm_version": ANALYSIS_ALGORITHM_VERSION,
                "mode": mode,
                "source_path": str(source_video),
                "source_size_bytes": video.get("source_size_bytes"),
                "source_mtime_ns": video.get("source_mtime_ns"),
                "source_fingerprint": video.get("source_fingerprint"),
                "source_rotation": int(video.get("rotation") or 0),
                "user_rotation": user_rotation,
                "model_path": str(model_path),
                "model_mtime_ns": model_path.stat().st_mtime_ns,
                "roi": source_roi,
                "net_roi": net_roi,
                "proxy_width": proxy_width,
                "proxy_height": proxy_height,
                "proxy_fps": proxy_fps,
                "window_seconds": float(payload.get("window_seconds", 2.5)),
                "coarse_scale": int(payload.get("coarse_scale", 4)),
                "sample_fps": float(payload.get("sample_fps", 10)),
                "refine_scale": int(payload.get("refine_scale", 2)),
                "conf": float(payload.get("conf", 0.10)),
                "before_seconds": float(payload.get("before_seconds", 3)),
                "after_seconds": float(payload.get("after_seconds", 1)),
                "analysis_start_ms": int(video.get("analysis_start_ms") or 0),
                "analysis_end_ms": int(video.get("analysis_end_ms") or video.get("duration_ms") or 0),
            }
            # 排障用的旧放大倍数换了预处理，不能复用正常模式跑完的阶段；正常分析的键不变。
            if os.environ.get("BHE_CROP_SCALE_COMPAT") == "1":
                analysis_parameters["crop_scale_compat"] = True
            analysis_key = hashlib.sha256(
                json.dumps(analysis_parameters, ensure_ascii=False, sort_keys=True).encode("utf-8")
            ).hexdigest()[:16]
            log_diagnostic(
                f"{label} start mode={mode} device={device} video={video_id} {video_summary(video)} "
                f"range={analysis_parameters['analysis_start_ms']}-{analysis_parameters['analysis_end_ms']}ms "
                f"roi_source={calibration.get('source', 'manual')} net_roi={net_roi is not None} "
                f"proxy={proxy_width}x{proxy_height}@{proxy_fps:g}fps"
            )
            cancel_event = self._job_cancel_events.get(job_id)
            last_stage["name"] = "engine_preflight"
            store.update_job(job_id, state="running", stage="engine_preflight", progress=0.01)
            log_diagnostic(f"{label} stage=engine_preflight progress=0.01 elapsed={elapsed()}")
            preflight_started = time.perf_counter()
            self._ensure_detector_ready(
                model_path, device,
                cancel_check=cancel_event.is_set if cancel_event else None,
                process_callback=lambda process: self._set_job_process(job_id, process),
            )
            preflight_ms = round((time.perf_counter() - preflight_started) * 1000)
            artifact_root = store.root / "artifacts"
            run_root = artifact_root / "detections" / f"{video_id}_{analysis_key}"
            proxy_video = artifact_root / "proxies" / f"{video_id}_{analysis_key}.mp4"
            coarse_detections = run_root / "coarse.json"
            coarse_candidates = run_root / "candidates.json"
            refined_output = run_root / "refined.json"
            manifest_path = run_root / "manifest.json"
            cache_dir = run_root / "cache"
            commands = build_pipeline_commands(
                repo_root=repo_root,
                source_video=source_video,
                proxy_video=proxy_video,
                model_path=model_path,
                coarse_detections=coarse_detections,
                coarse_candidates=coarse_candidates,
                refined_output=refined_output,
                proxy_roi=proxy_roi,
                source_roi=source_roi,
                cache_dir=cache_dir,
                proxy_width=proxy_width,
                proxy_height=proxy_height,
                proxy_fps=proxy_fps,
                coarse_scale=int(payload.get("coarse_scale", 4)),
                proxy_scale=proxy_scale,
                refine_sample_fps=float(payload.get("sample_fps", 10)),
                refine_scale=int(payload.get("refine_scale", 2)),
                conf=float(payload.get("conf", 0.10)),
                window_seconds=float(payload.get("window_seconds", 2.5)),
                analysis_start_ms=int(video.get("analysis_start_ms") or 0),
                analysis_end_ms=int(video.get("analysis_end_ms") or video.get("duration_ms") or 0),
                net_roi=net_roi,
                include_refinement=mode == "standard",
                device=device,
                user_rotation=user_rotation,
            )

            checkpoint = {
                **preparation,
                "mode": mode,
                "analysis_key": analysis_key,
                "analysis_parameters": analysis_parameters,
                "proxy_video": str(proxy_video),
                "coarse_detections": str(coarse_detections),
                "coarse_candidates": str(coarse_candidates),
                "refined_output": str(refined_output),
                "manifest": str(manifest_path),
            }

            def on_stage(stage: str, progress: float) -> None:
                if stage != last_stage["name"]:
                    last_stage["name"] = stage
                    log_diagnostic(f"{label} stage={stage} progress={progress:.2f} elapsed={elapsed()}")
                store.update_job(
                    job_id,
                    state="running",
                    stage=stage,
                    progress=progress,
                    checkpoint=checkpoint,
                )

            def on_output(stage: str, line: str) -> None:
                if line.startswith("device="):
                    log_diagnostic(f"{label} {stage} {line}")

            store.update_job(
                job_id,
                state="running",
                stage="engine_preflight",
                progress=0.01,
                checkpoint=checkpoint,
            )
            cancel_event = self._job_cancel_events.get(job_id)
            pipeline = run_pipeline(
                commands,
                refined_output if mode == "standard" else coarse_candidates,
                on_stage,
                cancel_check=cancel_event.is_set if cancel_event else None,
                process_callback=lambda process: self._set_job_process(job_id, process),
                output_callback=on_output,
                manifest_path=manifest_path,
                stage_outputs=(
                    [proxy_video, coarse_detections, coarse_candidates]
                    if mode == "fast"
                    else [proxy_video, coarse_detections, coarse_candidates, refined_output]
                ),
                manifest_version=ANALYSIS_ALGORITHM_VERSION,
                # 标准分析之后还有篮筐逐帧复核(0.80-0.95)。
                stage_ranges=(
                    ((0.01, 0.12), (0.12, 0.38), (0.38, 0.40), (0.40, 0.80))
                    if mode == "standard"
                    else None
                ),
            )
            if cancel_event and cancel_event.is_set():
                raise PipelineCancelled("JOB_CANCELLED")
            matches = (
                flatten_refined_matches(pipeline["refined"])
                if mode == "standard"
                else flatten_coarse_matches(pipeline["refined"])
            )
            if mode == "standard":
                # 高召回兜底:refine 轨迹验证失败(移动机位下易发生)的
                # 粗扫穿框不丢弃,以粗扫证据保留为待审核候选,交给用户
                # 确认/排除。±2s 内已有 refined 结果的不再重复保留。
                try:
                    coarse_data = json.loads(
                        Path(coarse_candidates).read_text(encoding="utf-8")
                    )
                    coarse_matches = flatten_coarse_matches(coarse_data)
                except (OSError, ValueError):
                    coarse_matches = []
                refined_times = [float(match["time"]) for match in matches]
                coarse_rim = coarse_data.get("rim") if isinstance(coarse_data, dict) else None
                if not isinstance(coarse_rim, dict):
                    coarse_rim = {}
                # 粗扫坐标是代理视频像素,合成 overlay 时缩放到源视频。
                proxy_factor = proxy_scale if proxy_scale > 0 else 1.0
                # 粗扫检测记录:为兜底候选的轨迹带上穿越前后的真实
                # 检测点(而非只有起止两点),配合平滑渲染呈现弧线。
                coarse_records = []
                try:
                    scan_data = json.loads(
                        Path(coarse_detections).read_text(encoding="utf-8")
                    )
                    coarse_records = scan_data.get("records", [])
                except (OSError, ValueError):
                    coarse_records = []
                # 精化验证失败但已扫出的高清轨迹(source 坐标),
                # 供兜底候选直接使用,优于粗扫稀疏轨迹。
                refined_fallbacks: list[dict] = []
                pipeline_refined = pipeline.get("refined") or {}
                if isinstance(pipeline_refined, dict):
                    for result in pipeline_refined.get("results", []):
                        if not isinstance(result, dict):
                            continue
                        traj = result.get("fallback_trajectory")
                        coarse_entry = result.get("coarse") or {}
                        if (
                            isinstance(traj, list)
                            and len(traj) >= 3
                            and isinstance(coarse_entry, dict)
                            and "time" in coarse_entry
                        ):
                            refined_fallbacks.append(
                                {
                                    "time": float(coarse_entry["time"]),
                                    "trajectory": traj,
                                    "rim": result.get("rim_local") or {},
                                }
                            )
                for extra in coarse_matches:
                    extra_time = float(extra["time"])
                    if any(
                        abs(extra_time - refined_time) <= 2.0
                        for refined_time in refined_times
                    ):
                        continue
                    # 优先使用精化阶段已扫出的高清轨迹;不可用时退回
                    # 粗扫记录的速度门限串联轨迹。
                    overlay = None
                    for fallback in sorted(refined_fallbacks, key=lambda item: abs(item["time"] - extra_time)):
                        if abs(fallback["time"] - extra_time) <= 1.0:
                            overlay = self._refined_fallback_overlay(
                                extra, fallback,
                            )
                            break
                    if overlay is None:
                        overlay = self._coarse_overlay(
                            extra,
                            extra.get("rim")
                            if isinstance(extra.get("rim"), dict)
                            else coarse_rim,
                            proxy_factor,
                            records=coarse_records,
                        )
                    if overlay is not None:
                        extra["overlay"] = overlay
                    matches.append(extra)
                matches = dedupe_trajectory_matches(matches)
                self._verify_rim_crossings(
                    repo_root=repo_root,
                    source_video=source_video,
                    model_path=model_path,
                    run_root=run_root,
                    matches=matches,
                    on_stage=on_stage,
                    cancel_event=cancel_event,
                    job_id=job_id,
                    pipeline=pipeline,
                    device=device,
                    user_rotation=user_rotation,
                )
            detection_counts = self._detection_counts(coarse_detections)
            inference_device = self._inference_device(
                coarse_detections,
                refined_output,
            )
            rows = [
                candidate_to_row(
                    match,
                    video_id=video_id,
                    roi_id=roi["id"],
                    duration_ms=int(video.get("duration_ms") or 0),
                    before_seconds=float(payload.get("before_seconds", 3)),
                    after_seconds=float(payload.get("after_seconds", 1)),
                    detector_version=f"{ANALYSIS_ALGORITHM_VERSION}:{mode}",
                    analysis_source=(
                        "coarse"
                        if mode == "fast" or match.get("coarse_crossing")
                        else "refined"
                    ),
                )
                for match in matches
            ]
            if not rows and detection_counts.get("ball", 0) == 0:
                raise ProtocolError(
                    "NO_BALL_DETECTIONS",
                    "分析完了但没检测到篮球，请把橙框拉大些或检查画面",
                    {"detection_counts": detection_counts},
                )
            store.update_job(
                job_id,
                state="running",
                stage="prepare_review_previews",
                progress=0.96,
            )
            eager_preview_rows = rows[:12]
            preview_started = time.perf_counter()
            preview_counts = self._prepare_candidate_previews(
                store=store,
                source=source_video,
                video=video,
                video_id=video_id,
                rows=eager_preview_rows,
                job_id=job_id,
                cancel_event=cancel_event,
            )
            stage_timings_ms = dict(pipeline.get("stage_timings_ms", {}))
            stage_timings_ms["engine_preflight"] = preflight_ms
            stage_timings_ms["prepare_review_previews"] = round(
                (time.perf_counter() - preview_started) * 1000
            )
            preview_counts["deferred"] = len(rows) - len(eager_preview_rows)
            def abort_if_cancelled() -> None:
                if cancel_event and cancel_event.is_set():
                    raise PipelineCancelled("JOB_CANCELLED")

            abort_if_cancelled()
            persist_started = time.perf_counter()
            # 取消检查放进写库事务、提交之前：要么候选和审核继承一起生效，要么整个回滚，
            # 不会留下「新候选已写入却报已取消」的半截状态。
            store.replace_candidates(video_id, rows, before_commit=abort_if_cancelled)
            stage_timings_ms["persist_candidates"] = round(
                (time.perf_counter() - persist_started) * 1000
            )
            checkpoint = {
                **checkpoint,
                "candidate_count": len(rows),
                "detection_counts": detection_counts,
                "inference_device": inference_device,
                "accelerated": (
                    inference_device in {"cuda", "mps", "dml", "coreml"}
                    if inference_device
                    else None
                ),
                "preview_counts": preview_counts,
                "logs": pipeline["logs"],
                "cache_hits": pipeline.get("cache_hits", 0),
                "stage_timings_ms": stage_timings_ms,
                "total_elapsed_ms": round(
                    (time.perf_counter() - analysis_started) * 1000
                ),
            }
            store.update_job(job_id, state="completed", stage="persist_candidates", progress=1.0, checkpoint=checkpoint)
            proxy_info: Dict[str, Any] = {}
            try:
                proxy_info = json.loads(Path(f"{proxy_video}.json").read_text(encoding="utf-8"))
            except (OSError, ValueError):
                pass
            timings = " ".join(
                f"{stage}={value / 1000:.1f}s" for stage, value in stage_timings_ms.items()
            )
            log_diagnostic(
                f"{label} completed elapsed={elapsed()} candidates={len(rows)} "
                f"inference={inference_device} "
                f"detections={json.dumps(detection_counts, ensure_ascii=False)} "
                f"cache_hits={pipeline.get('cache_hits', 0)} "
                f"proxy_codec={proxy_info.get('codec')} hwaccel={proxy_info.get('hwaccel')} "
                f"timings: {timings}"
            )
        except PipelineCancelled:
            log_end("cancelled", "JOB_CANCELLED", "任务已取消")
            store.update_job(
                job_id,
                state="cancelled",
                stage="analysis",
                error_code="JOB_CANCELLED",
                error_message="任务已取消",
                checkpoint=checkpoint_with_elapsed(),
            )
        except ProtocolError as exc:
            if exc.code == "ENGINE_RUNTIME_UNAVAILABLE":
                self._detector_preflight.invalidate()
            log_end("failed", exc.code, exc.message)
            store.update_job(
                job_id,
                state="failed",
                stage="analysis",
                error_code=exc.code,
                error_message=exc.message,
                checkpoint=checkpoint_with_elapsed(),
            )
        except Exception as exc:
            log_end("failed", "ANALYSIS_FAILED", traceback.format_exc(limit=-4))
            store.update_job(
                job_id,
                state="failed",
                stage="analysis",
                error_code="ANALYSIS_FAILED",
                error_message=str(exc),
                checkpoint=checkpoint_with_elapsed(),
            )
        finally:
            with self._job_lock:
                self._job_threads.pop(job_id, None)
                self._job_cancel_events.pop(job_id, None)
                self._job_processes.pop(job_id, None)

    def _verify_rim_crossings(
        self,
        *,
        repo_root: Path,
        source_video: Path,
        model_path: Path,
        run_root: Path,
        matches: list[Dict[str, Any]],
        on_stage,
        cancel_event: threading.Event | None,
        job_id: str,
        pipeline: Dict[str, Any],
        device: str = "auto",
        user_rotation: int = 0,
    ) -> None:
        """Re-check every final candidate frame by frame around the rim.

        The per-frame detections are cached by candidate time and rim, so a
        re-analysis only re-runs the detector when the candidates change.
        """
        if not matches:
            return
        config = load_rim_experiments()
        pipeline["rim_experiments"] = {"config": config.to_dict(), "config_hash": config.config_hash}
        started = time.perf_counter()
        inputs = rim_check_inputs(matches)
        user_rotation = safe_user_rotation(user_rotation)
        key = hashlib.sha256(
            json.dumps(
                {"version": RIM_CHECK_VERSION, "candidates": inputs,
                 **({"user_rotation": user_rotation} if user_rotation else {}),
                 # Historical caches did not record source fps. Acquire it
                 # once before enabling time-based fragment stitching.
                 **({"source_fps_required": True}
                    if config.track_mode == "fable_stitch" else {})},
                sort_keys=True,
            ).encode("utf-8")
        ).hexdigest()[:16]
        input_path = run_root / f"rim_check_{key}.input.json"
        output_path = run_root / f"rim_check_{key}.json"
        try:
            output = json.loads(output_path.read_text(encoding="utf-8"))
            cached_results = output.get("results", []) if isinstance(output, dict) else []
            # Early experiment outputs accidentally replaced raw frames with a
            # verdict's frame count. Such caches cannot be safely rejudged.
            missing_raw = any(
                isinstance(result, dict) and result.get("status") != "skipped"
                and "frames" in result and not isinstance(result["frames"], list)
                for result in cached_results
            ) if isinstance(cached_results, list) else False
            if missing_raw:
                pipeline["logs"].append("verify_rim_crossing: cached raw frames missing; regenerating")
                output = None
            else:
                pipeline["cache_hits"] = pipeline.get("cache_hits", 0) + 1
        except (OSError, ValueError):
            output = None
        if output is None:
            run_root.mkdir(parents=True, exist_ok=True)
            input_path.write_text(
                json.dumps({"candidates": inputs}, ensure_ascii=False),
                encoding="utf-8",
            )
            try:
                checked = run_pipeline(
                    [build_rim_check_command(
                        repo_root, source_video, model_path, input_path, output_path,
                        device=device, experiment_config=config, user_rotation=user_rotation,
                    )],
                    output_path,
                    on_stage,
                    cancel_check=cancel_event.is_set if cancel_event else None,
                    process_callback=lambda process: self._set_job_process(job_id, process),
                    stage_names=("verify_rim_crossing",),
                    stage_ranges=((0.80, 0.95),),
                )
                output = checked["refined"]
                pipeline["logs"].extend(checked["logs"])
            except PipelineCancelled:
                raise
            except Exception as exc:
                if isinstance(exc, ProtocolError) and exc.code == "ENGINE_RUNTIME_UNAVAILABLE":
                    self._detector_preflight.invalidate()
                    log_diagnostic(f"analysis job={job_id} verify_rim_crossing: {exc.message}")
                # 复核失败不能丢掉整次分析:候选保持人工审核。
                pipeline["logs"].append(f"verify_rim_crossing: {exc}")
                output = None
        apply_rim_checks(matches, inputs, output, config=config)
        pipeline.setdefault("stage_timings_ms", {})["verify_rim_crossing"] = round(
            (time.perf_counter() - started) * 1000
        )

    def _set_job_process(self, job_id: str, process: subprocess.Popen | None) -> None:
        with self._job_lock:
            if process is None:
                self._job_processes.pop(job_id, None)
            else:
                self._job_processes.setdefault(job_id, set()).add(process)

    def _clear_job_process(
        self,
        job_id: str,
        process: subprocess.Popen | None,
    ) -> None:
        with self._job_lock:
            if process is None:
                self._job_processes.pop(job_id, None)
                return
            processes = self._job_processes.get(job_id)
            if not processes:
                return
            processes.discard(process)
            if not processes:
                self._job_processes.pop(job_id, None)

    @staticmethod
    def _detection_counts(path: Path) -> dict[str, int]:
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            return {}
        counts: dict[str, int] = {}
        for record in data.get("records", []):
            for detection in record.get("detections", []):
                name = str(detection.get("name", "unknown")).lower()
                counts[name] = counts.get(name, 0) + 1
        return counts

    @staticmethod
    def _inference_device(*paths: Any) -> str | None:
        """从阶段产物里读实际使用的推理后端。

        推理脚本会把 ``--device auto`` 解析后的真实后端写进输出 JSON 的
        ``device`` 字段（回落 CPU 时也是 ``cpu``）。引擎据此记录这次分析
        到底用没用上 GPU，供 UI 展示；读不到就返回 None，不猜。
        """
        found: list[str] = []
        for path in paths:
            if not path:
                continue
            try:
                data = json.loads(Path(path).read_text(encoding="utf-8"))
            except (OSError, ValueError):
                continue
            device = str(data.get("device") or "").strip().lower()
            if device:
                found.append(device)
        if not found:
            return None
        # 任何一段回落 CPU 都按 CPU 报，避免把部分加速说成全程加速。
        return "cpu" if "cpu" in found else found[0]

    def cancel_job(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        store = self._require_store(payload)
        job_id = payload.get("job_id")
        if not isinstance(job_id, str) or not job_id:
            raise ProtocolError("INVALID_REQUEST", "缺少 job_id")
        job = store.get_job(job_id)
        if not job:
            raise ProtocolError("JOB_NOT_FOUND", "任务不存在")
        if job["type"] == analysis_prepare.TYPE:
            return analysis_prepare.cancel(self, store, job_id)
        if job["state"] in {"completed", "failed", "cancelled"}:
            return {"job": job}
        with self._job_lock:
            job = store.get_job(job_id) or job
            if job["state"] in {"completed", "failed", "cancelled"}:
                return {"job": job}
            cancel_event = self._job_cancel_events.get(job_id)
            if job["type"] == "shooter_grouping":
                shooter_jobs.reconcile(self, store, job["project_id"])
                job = store.update_job(job_id, stage="cancelling")
                if cancel_event:
                    cancel_event.set()
                return {"job": job}
            processes = set(self._job_processes.get(job_id, set()))
            if cancel_event:
                cancel_event.set()
            should_persist = not cancel_event and not processes
        # Do not hold _job_lock while waiting for the process group. The
        # worker needs the same lock to clear its process handle in finally.
        for process in processes:
            terminate_process(process)
        if cancel_event or processes:
            job = store.update_job(
                job_id,
                state=job["state"],
                stage="cancelling",
            )
        elif should_persist:
            job = store.update_job(
                job_id,
                state="cancelled",
                stage="cancelled",
                error_code="JOB_CANCELLED",
                error_message="任务已取消",
            )
        return {"job": store.get_job(job_id) or job}

    def get_job(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        store = self._require_store(payload)
        job = store.get_job(payload.get("job_id", ""))
        if not job:
            raise ProtocolError("JOB_NOT_FOUND", "任务不存在")
        if job["type"] == analysis_prepare.TYPE:
            with self._job_lock:
                return {"job": analysis_prepare.snapshot(self, store, store.get_job(job["id"]))}
        if job["type"] == "shooter_grouping" and job["state"] in {"queued", "running"}:
            with self._job_lock:
                shooter_jobs.reconcile(self, store, job["project_id"])
                job = store.get_job(job["id"])
        if job["type"] == "shooter_grouping":
            job = {**job, "checkpoint": self._decode_checkpoint(job)}
        return {"job": job}

    @staticmethod
    def _decode_checkpoint(job: Dict[str, Any]) -> Dict[str, Any]:
        raw_checkpoint = job.get("checkpoint_json")
        if not raw_checkpoint:
            return {}
        try:
            checkpoint = json.loads(raw_checkpoint)
        except (TypeError, json.JSONDecodeError):
            return {"_raw": raw_checkpoint}
        return checkpoint if isinstance(checkpoint, dict) else {"value": checkpoint}

    def get_active_jobs(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        store, context = self._existing_store(payload)
        project = context.get("project")
        if not project:
            raise ProtocolError("PROJECT_INVALID", "项目尚未初始化")

        video_id = payload.get("video_id")
        if video_id is not None:
            if not isinstance(video_id, str) or not video_id:
                raise ProtocolError("INVALID_REQUEST", "video_id 必须是非空字符串")
            if not store.video(video_id):
                raise ProtocolError("VIDEO_NOT_FOUND", "视频不存在")

        job_type = payload.get("job_type", "analysis")
        if job_type not in {"analysis", "export", "shooter_grouping", analysis_prepare.TYPE}:
            raise ProtocolError("INVALID_REQUEST", "不支持的任务类型")

        with self._job_lock:
            if job_type == "export":
                self._reconcile_export_jobs(store, project["id"])
            if job_type == "shooter_grouping":
                shooter_jobs.reconcile(self, store, project["id"])
            jobs = store.list_jobs(
                project_id=project["id"],
                job_type=job_type,
                states=("queued", "running"),
                video_id=video_id,
            )
            if job_type == analysis_prepare.TYPE:
                active = [analysis_prepare.snapshot(self, store, job) for job in jobs]
                return {"jobs": active, "count": len(active)}
            live_job_ids = {
                job_id
                for job_id, thread in self._job_threads.items()
                if thread.is_alive()
            }

        active_jobs: list[Dict[str, Any]] = []
        for job in jobs:
            if job["id"] in live_job_ids or job_type == "shooter_grouping":
                runtime_state = "running"
                recovery_state = "worker_attached" if job["id"] in live_job_ids else "external_worker"
                recoverable = False
            elif job["state"] == "running":
                runtime_state = "stale"
                recovery_state = "stale_recoverable"
                recoverable = True
            else:
                runtime_state = "queued"
                recovery_state = "queued_recoverable"
                recoverable = True
            active_jobs.append(
                {
                    **job,
                    "checkpoint": self._decode_checkpoint(job),
                    "runtime_state": runtime_state,
                    "recovery_state": recovery_state,
                    "recoverable": recoverable,
                }
            )
        return {"jobs": active_jobs, "count": len(active_jobs)}

    def get_latest_job(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        store, context = self._existing_store(payload)
        project = context.get("project")
        if not project:
            raise ProtocolError("PROJECT_INVALID", "项目尚未初始化")

        video_id = payload.get("video_id")
        if video_id is not None:
            if not isinstance(video_id, str) or not video_id:
                raise ProtocolError("INVALID_REQUEST", "video_id 必须是非空字符串")
            if not store.video(video_id):
                raise ProtocolError("VIDEO_NOT_FOUND", "视频不存在")

        job_type = payload.get("job_type", "analysis")
        if job_type not in {"analysis", "export", "shooter_grouping", analysis_prepare.TYPE}:
            raise ProtocolError("INVALID_REQUEST", "不支持的任务类型")
        if job_type == "shooter_grouping":
            with self._job_lock:
                shooter_jobs.reconcile(self, store, project["id"])

        jobs = store.list_jobs(
            project_id=project["id"],
            job_type=job_type,
            video_id=video_id,
            descending=True,
        )
        if not jobs:
            return {"job": None}
        job = jobs[0]
        if job_type == analysis_prepare.TYPE:
            with self._job_lock:
                return {"job": analysis_prepare.snapshot(self, store, store.get_job(job["id"]))}
        return {"job": {**job, "checkpoint": self._decode_checkpoint(job)}}

    def list_candidates(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        store, context = self._existing_store(payload)
        video_id = payload.get("video_id")
        try:
            tiers = payload.get("tiers")
            # 审核页拉全量时带上已标「非投篮」的片段，方便恢复；按档位筛选时一律排除。
            include_non_shot = bool(payload.get("include_non_shot", tiers is None))
            candidates = filter_candidates(
                store.list_candidates(video_id, include_non_shot=include_non_shot),
                tiers,
                payload.get("tags"),
            )
        except ValueError as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        videos = {item["id"]: item for item in store.list_videos()}
        # 不传 video_id 时按整个项目查询候选。单段项目仍只有一个可播放视频，
        # 审核端需要它作为候选预览的源；多段项目由调用方按当前段选择源视频。
        if isinstance(video_id, str):
            video = store.video(video_id)
        else:
            video = next(iter(videos.values())) if len(videos) == 1 else None
        segments = {video_id: index for index, video_id in enumerate(videos, 1)} if len(videos) > 1 else {}
        for candidate in candidates:
            candidate_video = videos.get(candidate["video_id"])
            if not candidate_video:
                continue
            if segments:
                candidate["segment"] = segments[candidate["video_id"]]
            preview_path = self._preview_path(
                store,
                candidate_video,
                int(candidate.get("event_time_ms") or 0),
            )
            if preview_path.is_file() and preview_path.stat().st_size > 0:
                candidate["preview_path"] = str(preview_path)
        review_video_path = (
            str(Path(video["source_path"]).resolve())
            if context.get("project") and video
            else None
        )
        return {
            "candidates": candidates,
            "tier_rule_version": (store.project() or {}).get("tier_rule_version"),
            "review_video_path": review_video_path,
            "players": store.list_players(),
        }

    def create_manual_candidate(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        video_id = payload.get("video_id")
        if not isinstance(video_id, str) or not video_id:
            raise ProtocolError("INVALID_REQUEST", "缺少 video_id")
        try:
            start_ms = int(payload["start_ms"])
            end_ms = int(payload["end_ms"])
            event_time_ms = payload.get("event_time_ms")
            event_time_ms = None if event_time_ms is None else int(event_time_ms)
            candidate = self._require_store(payload).create_manual_candidate(
                video_id,
                start_ms,
                end_ms,
                event_time_ms,
            )
        except KeyError as exc:
            raise ProtocolError("INVALID_REQUEST", f"缺少字段: {exc.args[0]}") from exc
        except (TypeError, ValueError, LookupError) as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        return {"candidate": candidate}

    def list_players(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        return {"players": self._require_store(payload).list_players()}

    def create_player(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        name = payload.get("name")
        if not isinstance(name, str):
            raise ProtocolError("INVALID_REQUEST", "缺少球员名称")
        try:
            player = self._require_store(payload).create_player(name)
        except ValueError as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        return {"player": player}

    def delete_player(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        player_id = payload.get("player_id")
        if not isinstance(player_id, str) or not player_id:
            raise ProtocolError("INVALID_REQUEST", "缺少 player_id")
        try:
            self._require_store(payload).delete_player(player_id)
        except (ValueError, LookupError) as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        return {"deleted": True}

    def set_tier_rule_version(self, payload):
        try:
            version = self._require_store(payload).set_tier_rule_version(payload.get("tier_rule_version"))
        except ValueError as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        return {"tier_rule_version":version}

    def _change_tags(self, payload, operation, single):
        ids = [payload.get("candidate_id")] if single else payload.get("candidate_ids")
        players = payload.get("player_ids") if operation == "set" else [payload.get("player_id")]
        try:
            count = self._require_store(payload).set_candidates_players(ids, players, operation)
        except (ValueError, LookupError) as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        return {"updated":count}

    def set_candidate_players(self, payload):
        return self._change_tags(payload, "set", True)

    def set_candidates_players(self, payload):
        return self._change_tags(payload, "set", False)

    def add_candidate_player(self, payload):
        return self._change_tags(payload, "add", True)

    def remove_candidate_player(self, payload):
        return self._change_tags(payload, "remove", True)

    def add_candidates_player(self, payload):
        return self._change_tags(payload, "add", False)

    def remove_candidates_player(self, payload):
        return self._change_tags(payload, "remove", False)

    def set_candidate_player(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        candidate_id = payload.get("candidate_id")
        if not isinstance(candidate_id, str) or not candidate_id:
            raise ProtocolError("INVALID_REQUEST", "缺少 candidate_id")
        player_id = payload.get("player_id")
        if player_id is not None and (not isinstance(player_id, str) or not player_id):
            raise ProtocolError("INVALID_REQUEST", "player_id 必须是字符串或 null")
        try:
            self._require_store(payload).set_candidate_player(candidate_id, player_id)
        except (ValueError, LookupError) as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        return {"updated": True}

    def set_candidates_player(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        candidate_ids = payload.get("candidate_ids")
        if not isinstance(candidate_ids, list) or not all(isinstance(item, str) and item for item in candidate_ids):
            raise ProtocolError("INVALID_REQUEST", "candidate_ids 必须是非空字符串列表")
        player_id = payload.get("player_id")
        if player_id is not None and (not isinstance(player_id, str) or not player_id):
            raise ProtocolError("INVALID_REQUEST", "player_id 必须是字符串或 null")
        try:
            count = self._require_store(payload).set_candidates_player(candidate_ids, player_id)
        except (ValueError, LookupError) as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        return {"updated": count}

    def set_candidates_non_shot(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        try:
            return self._require_store(payload).set_candidates_non_shot(
                payload.get("candidate_ids"), payload.get("non_shot")
            )
        except (ValueError, LookupError) as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc

    def set_candidates_shot_points(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        candidate_ids = payload.get("candidate_ids")
        if candidate_ids is None and "candidate_id" in payload:
            candidate_ids = [payload["candidate_id"]]
        if "shot_points" not in payload:
            raise ProtocolError("INVALID_REQUEST", "缺少字段: shot_points")
        try:
            return self._require_store(payload).set_candidates_shot_points(
                candidate_ids, payload["shot_points"]
            )
        except (ValueError, LookupError) as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc

    def start_review(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        try:
            started_at = self._require_store(payload).start_review(
                payload["candidate_id"],
                payload.get("review_started_at"),
            )
        except KeyError as exc:
            raise ProtocolError("INVALID_REQUEST", f"缺少字段: {exc.args[0]}") from exc
        except (ValueError, LookupError) as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        return {"review_started_at": started_at}

    def review_candidate(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        try:
            self._require_store(payload).review_candidate(
                payload["candidate_id"],
                payload["status"],
                payload.get("note"),
                payload.get("reason"),
                payload.get("review_started_at"),
            )
        except KeyError as exc:
            raise ProtocolError("INVALID_REQUEST", f"缺少字段: {exc.args[0]}") from exc
        except (ValueError, LookupError) as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        return {"updated": True}

    def list_review_history(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        try:
            history = self._require_store(payload).list_review_history(payload["candidate_id"])
        except KeyError as exc:
            raise ProtocolError("INVALID_REQUEST", f"缺少字段: {exc.args[0]}") from exc
        return {"history": history}

    def update_clip_range(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        try:
            self._require_store(payload).update_clip_range(payload["candidate_id"], int(payload["start_ms"]), int(payload["end_ms"]))
        except KeyError as exc:
            raise ProtocolError("INVALID_REQUEST", f"缺少字段: {exc.args[0]}") from exc
        except (ValueError, LookupError) as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        return {"updated": True}

    def update_clip_ranges(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        try:
            candidate_ids = payload["candidate_ids"]
            if not isinstance(candidate_ids, list):
                raise ValueError("INVALID_CANDIDATE_IDS")
            result = self._require_store(payload).update_clip_ranges(
                [str(item) for item in candidate_ids],
                int(payload["before_ms"]),
                int(payload["after_ms"]),
                bool(payload.get("overwrite_manual", False)),
            )
        except KeyError as exc:
            raise ProtocolError("INVALID_REQUEST", f"缺少字段: {exc.args[0]}") from exc
        except (TypeError, ValueError, LookupError) as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        return result

    @staticmethod
    def _linked_export_sources(store: ProjectStore) -> tuple[Path, ...]:
        return tuple(Path(video["source_path"]).resolve() for video in store.list_videos())

    @staticmethod
    def _offline_export_source(target: Path, sources: Collection[Path]) -> Path | None:
        # Probe beneath the destination's closest existing directory, including
        # any missing parent components in the comparison. The volume compares
        # the names itself, without occupying the requested destination.
        for depth, directory in enumerate(target.parents):
            if directory.is_dir():
                break
        else:
            return None
        matches = []
        for source in sources:
            if len(source.parents) <= depth:
                continue
            ancestor = source.parents[depth]
            try:
                same_directory = directory.samefile(ancestor)
            except OSError:
                continue
            if same_directory and not source.exists():
                matches.append((source, source.relative_to(ancestor)))
        if not matches:
            return None

        with tempfile.TemporaryDirectory(prefix=".bhe-export-probe-", dir=directory) as probe:
            root = Path(probe)
            marker = root / target.relative_to(directory)
            marker.parent.mkdir(parents=True, exist_ok=True)
            marker.touch(exist_ok=False)
            for source, name in matches:
                if (root / name).is_file():
                    return source
        return None

    @staticmethod
    def _check_export_target(target: Path, sources: Collection[Path]) -> None:
        resolved = target.resolve()
        spelling = str(resolved)
        original = next((source for source in sources if str(source) == spelling), None)
        if original is None:
            try:
                target_stat = resolved.stat()
            except FileNotFoundError:
                try:
                    original = EngineService._offline_export_source(resolved, sources)
                except OSError as exc:
                    raise ProtocolError("EXPORT_PATH_INVALID", str(exc)) from exc
            except OSError:
                return
            else:
                for source in sources:
                    try:
                        same_file = os.path.samestat(target_stat, source.stat())
                    except OSError:
                        continue
                    if same_file:
                        original = source
                        break
        if original is not None:
            raise ProtocolError(
                "EXPORT_SOURCE_CONFLICT", "导出目标不能覆盖原始视频",
                {"source_path": str(original)},
            )

    def _execute_export(
        self,
        payload: Dict[str, Any],
        progress_callback=None,
        cancel_check=None,
        process_callback=None,
        job_id=None,
        project_identity=None,
        job_checkpoint=None,
        output_index=None,
        publish_output=None,
        prepared_videos=None,
    ) -> Dict[str, Any]:
        store = self._require_store(payload)
        project = store.project()
        video_id = payload.get("video_id")
        if not project:
            raise ProtocolError("VIDEO_NOT_FOUND", "导出任务缺少有效视频")
        raw_snapshot = payload.get("candidate_snapshot")
        if not isinstance(raw_snapshot, list):
            raise ProtocolError("EXPORT_SNAPSHOT_MISSING", "上次导出记录已过期，请重新导出")
        candidates = [
            {"video_id": video_id, **candidate}
            for candidate in raw_snapshot
            if isinstance(candidate, dict)
        ]
        if not candidates:
            raise ProtocolError("NO_EXPORT_CANDIDATES", "没有可导出的候选片段")
        if progress_callback:
            progress_callback("validate_source", 0.01)
        use_work_directory = payload.get("temp_dir") is not None
        scratch = payload.get("_export_scratch")
        videos = self._export_videos(
            store, candidates, payload.get("source_snapshot"), prepared_videos,
            check_project_space=not use_work_directory,
        )
        source_unverified = any(not video.get("source_fingerprint") for video in videos.values())
        color_warnings = self._prepare_export_candidates(candidates, videos)
        framing = payload.get("framing", "original")
        if framing not in {"original", "portrait_916", "portrait_blur"}:
            raise ProtocolError("INVALID_REQUEST", "画面格式无效")
        mode = payload.get("mode", "separate")
        effect = payload.get("effect", "none")
        if effect not in EFFECTS:
            raise ProtocolError("INVALID_REQUEST", "effect 必须是 none、approach 或 replay")
        raw_output = payload.get("output_dir")
        output_dir = Path(raw_output).expanduser() if isinstance(raw_output, str) and raw_output.strip() else (
            store.root / "artifacts" / "exports" / f"export_{int(time.time())}"
        )
        if not output_dir.is_absolute():
            output_dir = store.root / output_dir
        output_dir = output_dir.resolve()
        output_path = payload.get("output_path")
        linked_sources = self._linked_export_sources(store)

        def check_target(target):
            self._check_export_target(target, linked_sources)

        merged_output = None
        if isinstance(output_path, str) and output_path.strip():
            merged_output = Path(output_path).expanduser()
            if not merged_output.is_absolute():
                merged_output = store.root / merged_output
            # 先补全扩展名再比较：保存成 "game" 时最终写的是 "game.mp4"，可能正是原视频。
            # 待写路径不换成解析后的路径：alias.mp4 -> game 解析后再补全会变成 game.mp4。
            merged_output = normalize_output_path(merged_output)
            check_target(merged_output)
        staged_output = None
        backup_path = None
        if merged_output is not None and mode == "merge":
            staged_output = merged_output.with_name(f".bhe-{new_id('stage')}.mp4")
            backup_path = merged_output.with_name(f".bhe-{new_id('backup')}{merged_output.suffix}")
            paths = [merged_output, staged_output]
            if publish_output is None and os.path.lexists(merged_output):
                paths.append(backup_path)
            validate_windows_export_paths(paths)
        # 导出前自检：路径写错、目录没权限、漏写扩展名，都在编码开始前说清楚，
        # 不要让用户等编码跑起来再从 FFmpeg 的 muxer 报错里猜（issue #8）。
        try:
            if scratch is None or mode != "merge" or merged_output is None:
                ensure_writable_directory(output_dir)
            if merged_output is not None:
                merged_output = validate_output_file(merged_output)
        except OSError as exc:
            raise ProtocolError("EXPORT_PATH_INVALID", str(exc)) from exc
        final_output = merged_output
        if staged_output is not None:
            merged_output = staged_output
        if scratch is not None:
            for video in videos.values():
                self._ensure_disk_space(scratch, video["source"])
        try:
            if mode == "merge_by_player":
                result = self._export_merged_per_player(
                    store,
                    candidates,
                    output_dir,
                    linked_sources,
                    progress_callback=progress_callback,
                    cancel_check=cancel_check,
                    process_callback=process_callback,
                    effect=effect,
                    **({"framing": framing} if framing != "original" else {}),
                    **({"temp_dir": scratch} if scratch is not None else {}),
                )
            else:
                result = export_goal_clips(
                    candidates,
                    output_dir,
                    mode,
                    merged_output,
                    progress_callback=progress_callback,
                    cancel_check=cancel_check,
                    process_callback=process_callback,
                    effect=effect,
                    check_output_path=check_target,
                    **({"framing": framing} if framing != "original" else {}),
                    **({"temp_dir": scratch} if scratch is not None else {}),
                    **({"clip_number": output_index + 1, "target_size": payload["target_size"]}
                       if output_index is not None and mode == "separate" else {}),
                )
        except (OSError, ValueError, subprocess.CalledProcessError) as exc:
            raise ProtocolError("EXPORT_FAILED", f"导出失败: {exc}") from exc
        try:
            if cancel_check and cancel_check():
                for path in {
                    *result.get("files", []),
                    *result.get("clip_files", []),
                }:
                    Path(path).unlink(missing_ok=True)
                raise PipelineCancelled("JOB_CANCELLED")
            try:
                if progress_callback:
                    progress_callback("verify_source", 0.99)
                for video in videos.values():
                    if prepared_videos is None:
                        self._validated_source(video)
                    self._check_source_identity(video["source"], video["identity"])
                if project_identity is not None:
                    self._check_project_identity(store, project_identity)
            except (ProtocolError, PipelineCancelled):
                for path in {
                    *result.get("files", []),
                    *result.get("clip_files", []),
                }:
                    Path(path).unlink(missing_ok=True)
                raise
            file_size = sum(Path(path).stat().st_size for path in result["files"] if Path(path).is_file())
            export_path = result["files"][0] if len(result["files"]) == 1 else str(output_dir)
            exported_info: Dict[str, Any] = {}
            if result["files"]:
                try:
                    exported_info = self.inspect_video({"video_path": result["files"][0]})
                except ProtocolError:
                    exported_info = {}
            export_values = {
                "project_id": project["id"],
                "video_id": video_id,
                "output_path": export_path,
                "mode": mode,
                "candidate_count": len(candidates),
                "duration_ms": result["duration_ms"],
                "file_size_bytes": file_size,
                "width": exported_info.get("width"),
                "height": exported_info.get("height"),
                "video_codec": exported_info.get("video_codec"),
                "audio_codec": exported_info.get("audio_codec"),
                "processing_ms": result["processing_ms"],
                "export_ms": result["processing_ms"],
                "algorithm_version": ANALYSIS_ALGORITHM_VERSION,
                "metadata": {
                    "files": result["files"],
                    "clip_files": [] if scratch is not None else result["clip_files"],
                    "merged_overlap_count": result["merged_overlap_count"],
                    **self._shooter_manifest(candidates),
                    **({"color_warnings": sorted(color_warnings)} if color_warnings else {}),
                    **({"source_unverified": True} if source_unverified else {}),
                },
            }
            def publish():
                backup = None
                published = False
                try:
                    if final_output is not None and merged_output != final_output and mode == "merge":
                        check_target(final_output)
                        if publish_output is None:
                            if final_output.exists() or final_output.is_symlink():
                                final_output.replace(backup_path)
                                backup = backup_path
                        merged_output.replace(final_output)
                        published = True
                        export_values["output_path"] = str(final_output)
                        export_values["metadata"]["files"] = [str(final_output)]
                    if publish_output is not None:
                        export = publish_output(export_values)
                    else:
                        export = (store.create_export(export_values) if job_id is None else
                                  store.complete_export_job(export_values, job_id, job_checkpoint or {}))
                except Exception:
                    if published:
                        final_output.unlink(missing_ok=True)
                    if backup is not None:
                        backup.replace(final_output)
                    raise
                if backup is not None:
                    try:
                        backup.unlink(missing_ok=True)
                    except OSError as exc:
                        log_diagnostic(f"export backup cleanup failed: {exc}")
                if published:
                    result["files"] = [str(final_output)]
                return export

            try:
                if job_id is None:
                    export = publish()
                else:
                    with self._job_lock:
                        if cancel_check and cancel_check():
                            raise PipelineCancelled("JOB_CANCELLED")
                        self._check_project_identity(store, project_identity)
                        for video in videos.values():
                            self._check_source_identity(video["source"], video["identity"])
                        export = publish()
            except Exception:
                for path in {*result.get("files", []), *result.get("clip_files", [])}:
                    Path(path).unlink(missing_ok=True)
                raise
            return {"export": export, "files": result["files"]}
        except Exception:
            for path in {*result.get("files", []), *result.get("clip_files", [])}:
                Path(path).unlink(missing_ok=True)
            raise

    def _export_merged_per_player(
        self,
        store: ProjectStore,
        candidates: list[Dict[str, Any]],
        output_dir: Path,
        sources: Collection[Path],
        progress_callback=None,
        cancel_check=None,
        process_callback=None,
        effect: str = "none",
        framing: str = "original",
        temp_dir: Path | None = None,
    ) -> Dict[str, Any]:
        """每个标签各合成一个视频，文件名用标签名。"""
        groups = self._export_player_groups(candidates)
        work_root = store.root / "artifacts" / "exports" / f"by_player_{int(time.time() * 1000)}"
        output_dir.mkdir(parents=True, exist_ok=True)
        files: list[str] = []
        clip_files: list[str] = []
        duration_ms = 0
        processing_ms = 0
        merged_overlap_count = 0
        sizes = [len(merge_overlapping_candidates(group)) if effect == "none" else len(group) for group in groups.values()]
        done = 0

        def check_target(target):
            self._check_export_target(target, sources)

        try:
            for index, (name, group) in enumerate(groups.items()):
                if "shooter_id" in group[0]:
                    name = group[0]["player_name"]
                preferred = output_dir / f"{safe_file_stem(name) or '未标记'}.mp4"
                merged = available_output_path(preferred)
                check_target(merged)

                def on_progress(stage: str, fraction: float, offset: int = done, size: int = sizes[index]) -> None:
                    if progress_callback:
                        progress_callback(stage, (offset + fraction * size) / sum(sizes))

                with tempfile.TemporaryDirectory(prefix=".bhe-export-", dir=output_dir) as staging:
                    result = export_goal_clips(
                        group,
                        work_root / str(index),
                        "merge",
                        Path(staging) / "group.mp4",
                        progress_callback=on_progress,
                        cancel_check=cancel_check,
                        process_callback=process_callback,
                        effect=effect,
                        check_output_path=check_target,
                        **({"framing": framing} if framing != "original" else {}),
                        **({"temp_dir": temp_dir} if temp_dir is not None else {}),
                    )
                    files.extend(
                        str(publish_unique_output(Path(file), preferred, before_publish=check_target))
                        for file in result["files"]
                    )
                clip_files.extend(result["clip_files"])
                duration_ms += result["duration_ms"]
                processing_ms += result["processing_ms"]
                merged_overlap_count += result["merged_overlap_count"]
                done += sizes[index]
        except Exception:
            for path in files:
                Path(path).unlink(missing_ok=True)
            shutil.rmtree(work_root, ignore_errors=True)
            raise
        return {
            "files": files,
            "clip_files": clip_files,
            "duration_ms": duration_ms,
            "merged_overlap_count": merged_overlap_count,
            "processing_ms": processing_ms,
        }

    @staticmethod
    def _shooter_manifest(candidates):
        if not candidates or "shooter_id" not in candidates[0]:
            return {}
        groups = EngineService._export_player_groups(candidates)
        return {"player_scope": "shooter", "shooters": [
            {"id": sid, "name": members[0]["player_name"], "candidate_ids": [c["id"] for c in members]}
            for sid, members in groups.items()
        ]}

    @staticmethod
    def _export_player_groups(candidates):
        groups = {}
        for candidate in candidates:
            if "shooter_id" in candidate:
                groups.setdefault(candidate["shooter_id"], []).append(candidate)
                continue
            tags = candidate.get("export_tags", candidate.get("tags"))
            names = list(dict.fromkeys(tag["name"] for tag in tags)) if tags is not None else [str(candidate.get("player_name") or "")]
            for name in names or [""]:
                groups.setdefault(name, []).append(candidate)
        return groups

    def _prepare_export_candidates(self, candidates, videos):
        color_warnings = set()
        for video in videos.values():
            if "tonemap" not in video:
                try:
                    source_info = self.inspect_video({"video_path": str(video["source"])})
                    video["tonemap"], video["color_warning"] = color_plan(source_info)
                    video["video_start_ms"] = source_info.get("video_start_ms", 0)
                    video["pixel_aspect_ratio"] = source_info.get("pixel_aspect_ratio", 1.)
                except (ProtocolError, OSError) as exc:
                    video["tonemap"], video["color_warning"] = False, HDR_UNKNOWN
                    log_diagnostic(f"export HDR probe failed: {exc}")
                if video["color_warning"]:
                    log_diagnostic(f"export color warning: {video['color_warning']}")
            warning = video["color_warning"]
            if warning:
                color_warnings.add(warning)
        for candidate in candidates:
            video = videos[candidate["video_id"]]
            user_rotation = safe_user_rotation(video.get("user_rotation"))
            pixel_aspect = video.get("pixel_aspect_ratio", 1.)
            if swaps_dimensions(user_rotation) and pixel_aspect:
                pixel_aspect = 1. / pixel_aspect
            candidate["source_path"] = str(video["source"])
            candidate["width"] = video.get("width")
            candidate["height"] = video.get("height")
            candidate["fps"] = video.get("fps")
            candidate["has_audio"] = bool(video.get("audio_codec"))
            candidate["tonemap"] = video.get("tonemap", False)
            candidate["video_start_ms"] = video.get("video_start_ms", 0)
            candidate["pixel_aspect_ratio"] = pixel_aspect
            candidate["user_rotation"] = user_rotation
        return color_warnings

    def _export_videos(
        self,
        store: ProjectStore,
        candidates: list[Dict[str, Any]],
        source_snapshot=None,
        prepared=None,
        *,
        check_project_space=True,
        preview=False,
    ) -> Dict[str, Dict[str, Any]]:
        videos: Dict[str, Dict[str, Any]] = {}
        for video_id in dict.fromkeys(candidate.get("video_id") for candidate in candidates):
            if prepared is not None and video_id in prepared:
                video = prepared[video_id]
                self._check_source_identity(video["source"], video["identity"])
                videos[video_id] = video
                continue
            video = store.video(video_id) if isinstance(video_id, str) else None
            if not video:
                raise ProtocolError("VIDEO_NOT_FOUND", "导出任务缺少有效视频")
            if source_snapshot is not None:
                frozen = source_snapshot[video_id]
                fields = ("source_path", "source_size_bytes", "source_mtime_ns")
                if frozen["source_fingerprint"]:
                    fields = ("source_fingerprint",)
                if any(video[key] != frozen[key] for key in fields) or (
                    "user_rotation" in frozen
                    and safe_user_rotation(video.get("user_rotation")) != safe_user_rotation(frozen.get("user_rotation"))
                ):
                    raise ProtocolError("VIDEO_SOURCE_CHANGED", "原导出任务的视频已变化")
            source = Path(video["source_path"])
            identity = self._source_identity(source) if source.is_file() else None
            source = self._validated_source(video, verify_content=False) if preview else self._validated_source(video)
            self._check_source_identity(source, identity)
            if check_project_space and not preview:
                self._ensure_disk_space(store.root, source)
            videos[video_id] = {**video, "source": source, "identity": identity}
            if prepared is not None:
                prepared[video_id] = videos[video_id]
        return videos

    @staticmethod
    def _candidate_trail(candidate: Dict[str, Any]) -> list[list[float]]:
        if str(candidate.get("detector_version") or "").startswith("manual"):
            return []
        return trajectory_points(candidate.get("evidence_json"), int(candidate["event_time_ms"]))

    @staticmethod
    def _candidate_rim(store: ProjectStore, candidate: Dict[str, Any]) -> Dict[str, float] | None:
        """慢放特写的篮筐位置：优先用这个进球当时跟踪到的篮筐，没有就用项目里设的篮筐框。"""
        if str(candidate.get("detector_version") or "").startswith("manual"):
            return None
        try:
            overlay_rim = (json.loads(candidate.get("evidence_json") or "{}").get("overlay") or {}).get("rim")
        except (TypeError, ValueError):
            overlay_rim = None
        if isinstance(overlay_rim, dict) and overlay_rim.get("width"):
            return {
                "x": float(overlay_rim["center_x"]),
                "y": float(overlay_rim["rim_y"]),
                "width": float(overlay_rim["width"]),
            }
        roi = store.active_roi(candidate["video_id"])
        hoop = ((roi or {}).get("calibration") or {}).get("hoop_bbox")
        if isinstance(hoop, list) and len(hoop) == 4:
            x1, y1, x2, _ = (float(value) for value in hoop)
            return {"x": (x1 + x2) / 2, "y": y1, "width": x2 - x1}
        return None

    @staticmethod
    def _export_candidate_snapshot(
        store: ProjectStore,
        video_id: str,
        payload: Dict[str, Any],
    ) -> tuple[list[str] | None, bool, list[Dict[str, Any]]]:
        requested_player_ids = payload.get("player_ids")
        if requested_player_ids is not None and (
            not isinstance(requested_player_ids, list)
            or not all(isinstance(item, str) and item for item in requested_player_ids)
        ):
            raise ProtocolError("INVALID_REQUEST", "player_ids 必须是字符串列表")
        include_unassigned = payload.get("include_unassigned", True) is True
        selected_players = {item for item in requested_player_ids or []}
        scope = payload.get("player_scope")
        if scope not in (None, "shooter"):
            raise ProtocolError("INVALID_REQUEST", "导出范围无效")
        player_display_names = payload.get("player_display_names")
        if player_display_names is not None and (
            not isinstance(player_display_names, dict)
            or not all(
                isinstance(key, str) and key and isinstance(value, str)
                for key, value in player_display_names.items()
            )
        ):
            raise ProtocolError("INVALID_REQUEST", "player_display_names 必须是字符串映射")
        video_ids = [video["id"] for video in store.list_videos()]
        segments = {item: index for index, item in enumerate(video_ids, 1)} if len(video_ids) > 1 else {}
        try:
            if scope == "shooter":
                include_unassigned = False
                candidates = shooters.export_candidates(
                    store,
                    video_id,
                    payload.get("tiers"),
                    requested_player_ids,
                    payload.get("tags"),
                    include_non_shot=payload.get("include_non_shot") is True,
                    display_names=player_display_names,
                )
            else:
                candidates = filter_candidates(store.list_candidates(video_id), payload.get("tiers"), payload.get("tags"))
        except ValueError as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        if "tiers" not in payload:
            candidates = [
                c for c in candidates
                if c.get("is_non_shot") or (c["review_status"] != "excluded" and c["tier_reason"] != "never_near_rim")
            ]
        if scope != "shooter" and "tags" not in payload and requested_player_ids is not None:
            candidates = [c for c in candidates if selected_players.intersection(t["id"] for t in c["tags"])
                          or (include_unassigned and not c["tags"])]
        exclusions = payload.get("exclude_candidate_ids", [])
        if not isinstance(exclusions, list) or not all(isinstance(item, str) and item for item in exclusions):
            raise ProtocolError("INVALID_REQUEST", "exclude_candidate_ids 必须是字符串列表")
        excluded = set(exclusions)
        candidates = [candidate for candidate in candidates if candidate["id"] not in excluded]
        requested_tags = payload.get("tags") if "tags" in payload else requested_player_ids
        rule_version = (store.project() or {})["tier_rule_version"]
        candidate_snapshot = [
            {
                "id": candidate["id"],
                "video_id": candidate["video_id"],
                **({"segment": segments[candidate["video_id"]]} if segments else {}),
                "event_time_ms": int(candidate["event_time_ms"]),
                "review_start_ms": int(candidate["review_start_ms"]),
                "review_end_ms": int(candidate["review_end_ms"]),
                "player_name": candidate.get("player_name"),
                "tags": candidate["tags"],
                **({"shooter_id": candidate["shooter_id"]} if scope == "shooter" else {}),
                "export_tags": candidate["export_tags"] if scope == "shooter" else [
                    t for t in candidate["tags"] if requested_tags is None or t["id"] in requested_tags],
                "tier": candidate["tier"],
                "tier_reason": candidate["tier_reason"],
                "tier_source": candidate["tier_source"],
                "tier_rule_version": rule_version,
                "rim": EngineService._candidate_rim(store, candidate),
                "manual": str(candidate.get("detector_version") or "").startswith("manual"),
                "trail": EngineService._candidate_trail(candidate),
            }
            for candidate in candidates
        ]
        if not candidate_snapshot:
            raise ProtocolError("NO_EXPORT_CANDIDATES", "没有可导出的候选片段")
        return requested_player_ids, include_unassigned, candidate_snapshot

    def portrait_preview_status(self, payload):
        if (payload.get("mode", "merge") not in {"merge", "separate", "merge_by_player"}
                or payload.get("effect", "none") not in EFFECTS):
            raise ProtocolError("INVALID_REQUEST", "导出预览参数无效")
        return portrait_previews.status(self, self._require_store(payload), payload)

    def preview_export_clip(self, payload):
        store = self._require_store(payload)
        with self._job_lock:
            if self._prepare_threads:
                raise ProtocolError("ANALYSIS_PREPARATION_PENDING", "请先完成或取消分析准备")
            with store.connect() as db:
                store.guard_preparation(db)
        with closing(heavy_worker_lease()):
            return self._preview_export_clip(store, payload)

    def _preview_export_clip(self, store, payload):
        """Render just the output interval containing the selected candidate."""
        mode = payload.get("mode", "merge")
        effect = payload.get("effect", "none")
        candidate_id = payload.get("candidate_id")
        raw_directory = payload.get("preview_directory")
        if (mode not in {"merge", "separate", "merge_by_player"} or effect not in EFFECTS
                or not isinstance(candidate_id, str) or not candidate_id
                or not isinstance(raw_directory, str) or not Path(raw_directory).is_absolute()):
            raise ProtocolError("INVALID_REQUEST", "导出预览参数无效")
        output = Path(raw_directory) / "preview.mp4"
        identity = self._project_identity(store)
        _, _, candidates = self._export_candidate_snapshot(store, None, payload)
        group_names = []
        if mode == "merge_by_player":
            groups = [group for group in self._batch_export_units({
                "candidate_snapshot": candidates, "mode": mode,
            }) if any(item["id"] == candidate_id for item in group[1])]
            group_names = [name for name, _ in groups]
            group_index = payload.get("group_index", 0)
            if type(group_index) is not int or not 0 <= group_index < len(groups):
                raise ProtocolError("NO_EXPORT_CANDIDATES", "没有可预览的片段")
            candidates = groups[group_index][1]
            mode = "merge"
        if mode == "separate":
            candidates = [item for item in candidates if item["id"] == candidate_id]
        if not any(item["id"] == candidate_id for item in candidates):
            raise ProtocolError("NO_EXPORT_CANDIDATES", "没有可预览的片段")
        skip_saved = payload.get("skip_saved") is True
        try:
            key, _, _ = portrait_previews.selection_key(
                service=self, store=store, candidates=candidates,
                mode=mode, effect=effect, candidate_id=candidate_id,
            )
            if not skip_saved and portrait_previews.has_entries(store):
                cached = portrait_previews.lookup_selection(
                    service=self, store=store, candidates=candidates,
                    mode=mode, effect=effect, candidate_id=candidate_id,
                )
                if cached is not None:
                    return {**cached, "group_names": group_names, "saved": True}
            videos = self._export_videos(store, candidates, preview=True)
            self._prepare_export_candidates(candidates, videos)
            with tempfile.TemporaryDirectory(prefix=".bhe-preview-", dir=output.parent.parent) as staging:
                result = self._render_portrait_preview(store, identity, candidates, videos,
                    mode, effect, candidate_id, Path(staging), request_cancelled)
                begin_commit()
                if not skip_saved:
                    try:
                        saved_record = portrait_previews.save_rendered_preview(
                            store,
                            key,
                            result["files"][0],
                            result["preview_start_ms"],
                            result["preview_end_ms"],
                            result["no_tracking"],
                        )
                    except (OSError, sqlite3.Error) as exc:
                        log_diagnostic(f"portrait preview persist failed, falling back to temp: {exc}")
                    else:
                        return {**saved_record, "group_names": group_names, "saved": True}
                Path(result["files"][0]).replace(output)
        except PipelineCancelled:
            check_cancelled()
            raise
        except (OSError, ValueError, subprocess.SubprocessError) as exc:
            raise ProtocolError("EXPORT_PREVIEW_FAILED", "无法准备导出预览") from exc
        return {
            "path": str(output), "start_ms": result["preview_start_ms"],
            "end_ms": result["preview_end_ms"], "no_tracking": result["no_tracking"],
            "group_names": group_names, "saved": False,
        }

    def _render_portrait_preview(self, store, identity, candidates, videos, mode, effect,
                                 candidate_id, staging, cancelled, *, preview_timing=None):
        result = export_goal_clips(
            candidates, staging, mode, effect=effect, framing="portrait_916",
            cancel_check=cancelled, preview_candidate_id=candidate_id,
            **({"preview_timing": preview_timing} if preview_timing is not None else {}),
        )
        for video in videos.values():
            self._check_source_identity(video["source"], video["identity"])
        self._check_project_identity(store, identity)
        return result

    def _check_export_available(self, store, project_id, *, replacing_job_id=None):
        # Called under _job_lock for both fresh starts and retries of confirmed snapshots.
        self._require_idle_heavy_worker()
        active = [
            item for item in self._unfinished_heavy_jobs(store, project_id)
            if item["id"] != replacing_job_id
        ]
        if active:
            raise ProtocolError(
                "JOB_RECOVERY_REQUIRED",
                "项目存在未完成的分析或导出任务，请先恢复、重试或取消该任务",
                {"job_ids": [item["id"] for item in active]},
            )

    def start_export(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        if payload.get("player_scope") == "shooter" and "mode" not in payload:
            payload = {**payload, "mode": "merge_by_player"}
        if payload.get("framing", "original") not in {"original", "portrait_916", "portrait_blur"}:
            raise ProtocolError("INVALID_REQUEST", "画面格式无效")
        if payload.get("effect", "none") not in EFFECTS:
            raise ProtocolError("INVALID_REQUEST", "effect 必须是 none、approach 或 replay")
        if payload.get("mode", "separate") not in {"separate", "merge", "merge_by_player"}:
            raise ProtocolError("INVALID_REQUEST", "导出方式无效")
        temp_dir = export_temp_directory(payload.get("temp_dir"))
        store = self._require_store(payload)
        project = store.project()
        video_id = payload.get("video_id")
        if not project or (video_id is not None and not (isinstance(video_id, str) and store.video(video_id))):
            raise ProtocolError("VIDEO_NOT_FOUND", "导出任务缺少有效视频")
        if payload.get("tier_rule_version", project["tier_rule_version"]) != project["tier_rule_version"]:
            raise ProtocolError("TIER_RULE_VERSION_CHANGED", "片段列表已更新，请重新确认导出范围")
        with self._job_lock:
            self._check_export_available(store, project["id"])
            requested_player_ids, include_unassigned, candidate_snapshot = (
                self._export_candidate_snapshot(store, video_id, payload)
            )
            selected_players = set(requested_player_ids or [])
            checkpoint = {
                "mode": payload.get("mode", "separate"),
                "output_dir": payload.get("output_dir"),
                "output_path": payload.get("output_path"),
                **({"temp_dir": str(temp_dir)} if temp_dir is not None else {}),
                "player_ids": sorted(selected_players) if requested_player_ids is not None else None,
                "include_unassigned": include_unassigned,
                **({"player_scope": "shooter"} if payload.get("player_scope") == "shooter" else {}),
                **(
                    {"player_display_names": payload["player_display_names"]}
                    if payload.get("player_display_names")
                    else {}
                ),
                **({"include_non_shot": True} if payload.get("include_non_shot") is True else {}),
                "effect": payload.get("effect", "none"),
                **({"tiers":payload["tiers"]} if "tiers" in payload else {}),
                **({"tags":payload["tags"]} if "tags" in payload else {}),
                **({"exclude_candidate_ids": payload["exclude_candidate_ids"]} if "exclude_candidate_ids" in payload else {}),
                "tier_rule_version": project["tier_rule_version"],
                "framing": payload.get("framing", "original"),
                "candidate_snapshot": candidate_snapshot,
                "candidate_count": len(candidate_snapshot),
            }
            resumable = payload.get("resumable") is True and checkpoint["mode"] != "merge"
            if resumable or "exclude_candidate_ids" in checkpoint:
                source_ids = dict.fromkeys(candidate["video_id"] for candidate in candidate_snapshot)
                fields = ("source_fingerprint", "source_path", "source_size_bytes", "source_mtime_ns", "width", "height", "user_rotation")
                checkpoint["source_snapshot"] = {
                    key: {field: video[field] for field in fields}
                    for key in source_ids if (video := store.video(key)) is not None
                }
            if resumable:
                checkpoint["recovery"] = self._initial_export_recovery(checkpoint)
            job = self._launch_export(store, project["id"], video_id, checkpoint)
        return {"job": job}

    def _initial_export_recovery(self, checkpoint):
        return {
            "revision": 0, "outputs": {}, "skipped": [], "failed_index": None,
            "planned": len(self._batch_export_units(checkpoint)),
        }

    def _launch_export(self, store, project_id, video_id, checkpoint, job_id=None):
        # Called under _job_lock. The worker starts reading only after persistence.
        ready, aborted = threading.Event(), threading.Event()
        project_identity = self._project_identity(store)
        lease = heavy_worker_lease()
        started = False

        def run_after_commit(worker_payload, worker_id):
            ready.wait()
            if not aborted.is_set():
                self._run_export(worker_payload, worker_id)

        def start_worker(worker_id):
            nonlocal started
            worker_payload = {
                **checkpoint,
                "project_root": str(store.root),
                "video_id": video_id,
                "_project_identity": project_identity,
            }
            self._export_projects[str(store.root)] = worker_id
            self._launch_project_worker(worker_id, run_after_commit, (worker_payload, worker_id), lease=lease)
            started = True

        try:
            if job_id is None:
                with store.connect() as connection:
                    job = store.create_job(project_id, video_id, "export", checkpoint, connection=connection)
                    job_id = job["id"]
                    start_worker(job_id)
            else:
                start_worker(job_id)
                store.save_export_checkpoint(job_id, checkpoint, self._batch_export_values(checkpoint, job_id), state="queued")
                job = store.get_job(job_id)
        except Exception as exc:
            aborted.set()
            self._job_threads.pop(job_id, None)
            self._job_cancel_events.pop(job_id, None)
            if self._export_projects.get(str(store.root)) == job_id:
                self._export_projects.pop(str(store.root), None)
            if isinstance(exc, ProtocolError):
                raise
            raise ProtocolError("EXPORT_FAILED", "无法启动导出任务") from exc
        finally:
            if not started:
                lease.close()
            ready.set()
        return job

    def resume_export(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        store = self._require_store(payload)
        job_id = payload.get("job_id")
        if not isinstance(job_id, str) or not job_id:
            raise ProtocolError("INVALID_REQUEST", "缺少 job_id")
        with self._job_lock:
            with store.connect() as db:
                store.guard_preparation(db)
            job = store.get_job(job_id)
            if not job or job["type"] != "export":
                raise ProtocolError("JOB_NOT_FOUND", "导出任务不存在")
            job = self._reconcile_export_job(store, job)
            checkpoint = self._decode_checkpoint(job)
            recovery = checkpoint.get("recovery", {})
            if not recovery.get("outputs"):
                raise ProtocolError("INVALID_REQUEST", "没有可继续的部分导出")
            revision = payload.get("revision")
            if type(revision) is not int:
                raise ProtocolError("INVALID_REQUEST", "缺少导出任务版本")
            if revision < recovery["revision"]:
                return {"job": job}  # A replay of an action already applied.
            if revision != recovery["revision"] or job["state"] == "completed":
                raise ProtocolError("INVALID_REQUEST", "导出任务已更新")
            self._require_idle_heavy_worker()
            if any(item["id"] != job_id for item in self._unfinished_heavy_jobs(store, job["project_id"])):
                raise ProtocolError("JOB_RECOVERY_REQUIRED", "项目存在其他未完成任务")
            previous_temp = checkpoint.get("temp_dir") if checkpoint.get("mode") != "separate" else None
            temp_dir = export_temp_directory(payload.get("temp_dir", previous_temp))
            if temp_dir is not None:
                checkpoint["temp_dir"] = str(temp_dir)
            elif checkpoint.get("mode") == "separate":
                checkpoint.pop("temp_dir", None)
            if payload.get("skip") is True:
                failed = recovery["failed_index"]
                if job["state"] != "failed" or failed is None:
                    raise ProtocolError("INVALID_REQUEST", "当前没有可跳过的失败项")
                recovery["skipped"].append(failed)
            recovery["revision"] += 1
            recovery["failed_index"] = None
            job = self._launch_export(store, job["project_id"], job["video_id"], checkpoint, job_id)
        return {"job": job}

    def _batch_export_units(self, checkpoint):
        candidates = checkpoint["candidate_snapshot"]
        if checkpoint["mode"] == "separate":
            return [(None, [candidate]) for candidate in candidates]
        return [(members[0]["player_name"] if "shooter_id" in members[0] else key, members)
                for key, members in self._export_player_groups(candidates).items()]

    @staticmethod
    def _merge_shooter_manifests(outputs):
        merged = {}
        for output in outputs:
            for group in output["metadata"].get("shooters", []):
                sid = group["id"]
                entry = merged.setdefault(
                    sid,
                    {"id": sid, "name": group["name"], "candidate_ids": []},
                )
                seen = set(entry["candidate_ids"])
                for cid in group.get("candidate_ids", []):
                    if cid not in seen:
                        entry["candidate_ids"].append(cid)
                        seen.add(cid)
        return list(merged.values())

    def _batch_export_values(self, checkpoint, job_id):
        recovery = checkpoint["recovery"]
        planned = recovery["planned"]
        outputs = [recovery["outputs"][str(index)] for index in range(planned)
                   if str(index) in recovery["outputs"]]
        if not outputs:
            return None
        files = [file for output in outputs for file in output["metadata"]["files"]]
        skipped = len(recovery["skipped"])
        failed = recovery["failed_index"]
        metadata = {
            "files": files,
            "clip_files": [file for output in outputs for file in output["metadata"]["clip_files"]],
            "merged_overlap_count": sum(output["metadata"]["merged_overlap_count"] for output in outputs),
            "color_warnings": sorted({warning for output in outputs for warning in output["metadata"].get("color_warnings", [])}),
            "task_id": job_id,
            "revision": recovery["revision"],
            "succeeded": len(outputs),
            "failed": int(failed is not None),
            **({"failed_number": failed + 1, "failed_label": recovery.get("failed_label")}
               if failed is not None else {}),
            "skipped": skipped,
            "remaining": planned - len(outputs) - skipped,
            **({"player_scope": "shooter", "shooters": self._merge_shooter_manifests(outputs)}
               if checkpoint.get("player_scope") == "shooter" else {}),
            **({"source_unverified": True} if any(o["metadata"].get("source_unverified") for o in outputs) else {}),
        }
        return {
            **outputs[0], "id": job_id,
            "output_path": files[0] if len(files) == 1 else checkpoint["output_dir"],
            "mode": checkpoint["mode"], "candidate_count": checkpoint["candidate_count"],
            **{key: sum(output[key] for output in outputs)
               for key in ("duration_ms", "file_size_bytes", "processing_ms", "export_ms")},
            "metadata": metadata,
        }

    def _reconcile_export_jobs(self, store, project_id):
        for job in store.list_jobs(project_id=project_id, job_type="export",
                                   states=("queued", "running", "failed")):
            self._reconcile_export_job(store, job)

    def _reconcile_export_job(self, store, job):
        # Call under _job_lock. A living worker owns its checkpoint.
        if job["id"] in self._job_threads or job["state"] == "completed":
            return job
        checkpoint = self._decode_checkpoint(job)
        recovery = checkpoint.get("recovery")
        if not recovery:
            return job
        intent = recovery.get("pending_output")
        staging = None
        if intent:
            staging = Path(intent["staged"])
            dest = Path(intent["values"]["output_path"])
            destination_dir = Path(checkpoint["output_dir"])
            if (dest.parent != destination_dir or staging.parent.parent != destination_dir
                    or not staging.parent.name.startswith(".bhe-export-")):
                return job
            try:
                delivered_stat = dest.stat(follow_symlinks=False)
                try:
                    staged_stat = staging.stat(follow_symlinks=False)
                except FileNotFoundError:
                    staged_stat = None
            except FileNotFoundError:
                return job
            except OSError as error:
                # The user may move or replace an export directory while the
                # engine is stopped. Keep this job available for retry or cancel.
                log_diagnostic(f"export job={job['id']} recovery path unavailable: {error}")
                return job
            if (not S_ISREG(delivered_stat.st_mode)
                    or [delivered_stat.st_size, delivered_stat.st_mtime_ns] != intent["signature"]
                    or (staged_stat is not None
                        and not os.path.samestat(staged_stat, delivered_stat))):
                return job
            # The validated stage was atomically moved to this exact name.
            recovery["outputs"][str(intent["index"])] = intent["values"]
            recovery["failed_index"] = None
            del recovery["pending_output"]
        values = self._batch_export_values(checkpoint, job["id"])
        completed = values is not None and values["metadata"]["remaining"] == 0
        if intent or (completed and job["state"] in {"queued", "running"}):
            store.save_export_checkpoint(job["id"], checkpoint, values,
                                         state="completed" if completed else job["state"])
            if staging is not None:
                try:
                    staging.unlink(missing_ok=True)
                except OSError as error:
                    log_diagnostic(f"export job={job['id']} recovery stage cleanup failed: {error}")
                self._remove_export_stage(staging.parent)
            return store.get_job(job["id"])
        return job

    @staticmethod
    def _remove_export_stage(directory):
        try:
            directory.rmdir()
        except OSError:
            # The destination and ledger are already durable. Leave scratch
            # files alone if the filesystem cannot remove them now.
            pass

    def _run_export_batch(self, store, job_id, checkpoint, payload, on_progress, cancel_check, process_callback):
        recovery = checkpoint["recovery"]
        units = self._batch_export_units(checkpoint)
        raw_dir = checkpoint["output_dir"]
        output_dir = Path(raw_dir).expanduser() if isinstance(raw_dir, str) and raw_dir.strip() else (
            store.root / "artifacts" / "exports" / job_id
        )
        output_dir = (store.root / output_dir).resolve()
        checkpoint["output_dir"] = str(output_dir)
        first = checkpoint["source_snapshot"][checkpoint["candidate_snapshot"][0]["video_id"]]
        target_size = first["width"], first["height"]
        prepared = {}
        delivered_paths = {
            Path(file) for output in recovery["outputs"].values() for file in output["metadata"]["files"]
        }
        linked_sources = self._linked_export_sources(store)
        failed_index = failed_label = None
        try:
            output_dir.mkdir(parents=True, exist_ok=True)
            for index, (name, candidates) in enumerate(units):
                if str(index) in recovery["outputs"] or index in recovery["skipped"]:
                    continue
                failed_index = index
                failed_label = name
                on_progress("validate_source", index / len(units))
                filename = (
                    clip_file_name(index + 1, candidates[0]) if name is None
                    else f"{safe_file_stem(name) or '未标记'}.mp4"
                )
                preferred = output_dir / filename
                self._check_export_target(
                    available_output_path(preferred, reserved=delivered_paths), linked_sources,
                )
                stage = Path(tempfile.mkdtemp(prefix=".bhe-export-", dir=output_dir))
                if name is None:
                    unit_dir, output_path, mode = stage, None, "separate"
                elif payload.get("_export_scratch") is not None:
                    unit_dir, output_path, mode = output_dir, str(stage / "group.mp4"), "merge"
                else:
                    work = store.root / "artifacts" / "exports" / f"{job_id}_groups" / f"group_{index + 1}"
                    unit_dir = work / new_id("attempt")
                    output_path, mode = str(stage / "group.mp4"), "merge"

                def publish(values):
                    source = Path(values["output_path"])
                    stat = source.stat()

                    def record_intent(target):
                        self._check_export_target(target, linked_sources)
                        delivered = {
                            **values, "output_path": str(target),
                            "metadata": {
                                **values["metadata"], "files": [str(target)],
                                "clip_files": [str(target) if path == str(source) else path
                                               for path in values["metadata"]["clip_files"]],
                            },
                        }
                        recovery["pending_output"] = {
                            "index": index, "staged": str(source), "values": delivered,
                            "signature": [stat.st_size, stat.st_mtime_ns],
                        }
                        store.save_export_checkpoint(job_id, checkpoint)

                    try:
                        target = publish_unique_output(source, preferred, reserved=delivered_paths,
                                                       before_publish=record_intent)
                    except Exception:
                        recovery.pop("pending_output", None)
                        raise
                    intent = recovery.pop("pending_output")
                    recovery["outputs"][str(index)] = intent["values"]
                    try:
                        export = self._batch_export_values(checkpoint, job_id)
                        if export["metadata"]["remaining"] == 0:
                            store.save_export_checkpoint(job_id, checkpoint, export, state="completed")
                        else:
                            store.save_export_checkpoint(job_id, checkpoint, export)
                    except Exception:
                        del recovery["outputs"][str(index)]
                        recovery["pending_output"] = intent
                        raise
                    delivered_paths.add(target)
                    return export

                try:
                    self._execute_export(
                        {**payload, "candidate_snapshot": candidates, "mode": mode, "target_size": target_size,
                         "output_dir": str(unit_dir), "output_path": output_path},
                        progress_callback=lambda stage, fraction: on_progress(stage, (index + fraction) / len(units)),
                        cancel_check=cancel_check, process_callback=process_callback,
                        job_id=job_id, project_identity=payload["_project_identity"],
                        output_index=index, publish_output=publish, prepared_videos=prepared,
                    )
                finally:
                    self._remove_export_stage(stage)
                failed_index = None
            with self._job_lock:
                if self._project_identity(store) != payload["_project_identity"]:
                    raise ProtocolError("PROJECT_CHANGED", "项目已被删除或替换")
                if store.get_job(job_id)["state"] != "completed":
                    store.save_export_checkpoint(job_id, checkpoint, self._batch_export_values(checkpoint, job_id), state="completed")
        except Exception as exc:
            cancelled = isinstance(exc, PipelineCancelled) or (isinstance(exc, ProtocolError) and exc.code == "REQUEST_CANCELLED")
            state = "cancelled" if cancelled else "failed"
            code = "JOB_CANCELLED" if cancelled else (exc.code if isinstance(exc, ProtocolError) else "EXPORT_FAILED")
            message = "任务已取消" if cancelled else (exc.message if isinstance(exc, ProtocolError) else str(exc))
            with self._job_lock:
                if self._project_identity(store) != payload["_project_identity"]:
                    raise ProtocolError("PROJECT_CHANGED", "项目已被删除或替换")
                recovery["failed_index"] = None if cancelled else failed_index
                recovery["failed_label"] = None if cancelled else failed_label
                store.save_export_checkpoint(job_id, checkpoint, self._batch_export_values(checkpoint, job_id),
                                             state=state, error_code=code, error_message=message)
            log_diagnostic(f"export job={job_id} {state} code={code}: {message}")

    def _run_export(self, payload: Dict[str, Any], job_id: str) -> None:
        store = ProjectStore(payload["project_root"])
        cancel_event = self._job_cancel_events.get(job_id)
        set_cancel_event(cancel_event)
        initial_checkpoint = {}
        project_identity = payload.get("_project_identity")
        export_started = time.perf_counter()
        cleanup = ExitStack()
        label = f"export job={job_id}"
        last_stage = {"name": "validate_source"}

        def log_end(state: str, code: str, message: str) -> None:
            log_diagnostic(
                f"{label} {state} stage={last_stage['name']} "
                f"elapsed={time.perf_counter() - export_started:.1f}s code={code}: {message}"
            )

        def on_progress(stage: str, progress: float) -> None:
            if cancel_event and cancel_event.is_set():
                raise PipelineCancelled("JOB_CANCELLED")
            if stage != last_stage["name"]:
                last_stage["name"] = stage
                log_diagnostic(
                    f"{label} stage={stage} progress={progress:.2f} "
                    f"elapsed={time.perf_counter() - export_started:.1f}s"
                )
            self._check_project_identity(store, payload["_project_identity"])
            store.update_job(
                job_id,
                state="running",
                stage=stage,
                progress=max(0.01, min(0.99, float(progress))),
            )

        try:
            if project_identity is None:
                project_identity = self._project_identity(store)
                payload = {**payload, "_project_identity": project_identity}
            snapshot = payload.get("candidate_snapshot") or []
            log_diagnostic(
                f"{label} start mode={payload.get('mode')} clips={len(snapshot)} "
                f"videos={len({item.get('video_id') for item in snapshot if isinstance(item, dict)})}"
            )
            self._check_project_identity(store, payload["_project_identity"])
            initial_checkpoint = self._decode_checkpoint(store.get_job(job_id) or {})
            store.update_job(job_id, state="running", stage="validate_source", progress=0.0)
            if payload.get("temp_dir") is not None:
                temp_dir = export_temp_directory(payload["temp_dir"])
                if payload.get("mode") != "separate":
                    log_diagnostic(f"{label} temp_dir={temp_dir}")
                    scratch = cleanup.enter_context(tempfile.TemporaryDirectory(
                        prefix="bhe-export-", dir=temp_dir, ignore_cleanup_errors=True,
                    ))
                    payload = {**payload, "_export_scratch": Path(scratch)}
            if "recovery" in initial_checkpoint:
                self._run_export_batch(
                    store, job_id, initial_checkpoint, payload, on_progress,
                    cancel_event.is_set if cancel_event else None,
                    lambda process: self._set_job_process(job_id, process),
                )
                return
            result = self._execute_export(
                payload,
                progress_callback=on_progress,
                cancel_check=cancel_event.is_set if cancel_event else None,
                process_callback=lambda process: self._set_job_process(job_id, process),
                job_id=job_id,
                project_identity=payload["_project_identity"],
                job_checkpoint=initial_checkpoint,
            )
            if (store.get_job(job_id) or {}).get("state") != "completed":
                if cancel_event and cancel_event.is_set():
                    raise PipelineCancelled("JOB_CANCELLED")
                store.update_job(
                job_id,
                state="completed",
                stage="persist_export",
                progress=1.0,
                checkpoint={
                    **initial_checkpoint,
                    "export": result.get("export"),
                    "files": result.get("files", []),
                },
            )
            export = result.get("export") or {}
            log_diagnostic(
                f"{label} completed elapsed={time.perf_counter() - export_started:.1f}s "
                f"files={len(result.get('files', []))} "
                f"output={export.get('width')}x{export.get('height')} {export.get('video_codec')} "
                f"duration={(export.get('duration_ms') or 0) / 1000:.1f}s "
                f"size={(export.get('file_size_bytes') or 0) / 1024 / 1024:.0f}MB"
            )
        except (PipelineCancelled, ProtocolError, Exception) as exc:
            cancelled = isinstance(exc, PipelineCancelled) or (isinstance(exc, ProtocolError) and exc.code == "REQUEST_CANCELLED")
            code = "JOB_CANCELLED" if cancelled else (exc.code if isinstance(exc, ProtocolError) else "EXPORT_FAILED")
            message = "任务已取消" if cancelled else (exc.message if isinstance(exc, ProtocolError) else str(exc))
            detail = message if cancelled or isinstance(exc, ProtocolError) else traceback.format_exc(limit=-4)
            log_end("cancelled" if cancelled else "failed", code, detail)
            try:
                if project_identity is not None and self._project_identity(store) == project_identity:
                    store.update_job(job_id, state="cancelled" if cancelled else "failed", stage="export", error_code=code, error_message=message)
            except (ProtocolError, OSError, sqlite3.Error, ValueError):
                log_diagnostic(f"{label} could not persist terminal state in original project")
        finally:
            cleanup.close()
            set_cancel_event(None)
            with self._job_lock:
                self._job_threads.pop(job_id, None)
                self._job_cancel_events.pop(job_id, None)
                if self._export_projects.get(str(store.root)) == job_id:
                    self._export_projects.pop(str(store.root), None)

    def get_statistics(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        return {"statistics": self._require_store(payload).statistics()}

    def get_project_details(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        root_path = payload.get("project_root") or payload.get("root_path")
        if not isinstance(root_path, str) or not root_path.strip():
            with self._store_lock:
                if len(self.stores) == 1:
                    root_path = next(iter(self.stores))
                else:
                    raise ProtocolError("INVALID_REQUEST", "缺少 project_root")
        root = Path(root_path).expanduser().resolve()
        if not root.is_dir() or not (root / "project.db").is_file():
            raise ProtocolError("PROJECT_NOT_FOUND", f"项目不存在: {root}")
        with self._job_lock:
            is_busy = str(root) in self._export_projects
        store = ProjectStore(root)
        rosters_db = shooters.library_dir() / "rosters.db"
        try:
            return store.project_details(
                is_busy_override=is_busy,
                rosters_db_path=rosters_db,
            )
        except (OSError, sqlite3.Error, ValueError) as exc:
            log_diagnostic(f"get_project_details failed at {root}: {exc}")
            raise ProtocolError("PROJECT_INVALID", "项目文件已损坏，无法读取") from exc

    def list_exports(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        store = self._require_store(payload)
        project = store.project()
        if not project:
            raise ProtocolError("PROJECT_INVALID", "项目尚未初始化")
        try:
            limit = int(payload.get("limit", 20))
        except (TypeError, ValueError) as exc:
            raise ProtocolError("INVALID_REQUEST", "limit 必须是整数") from exc
        try:
            with self._job_lock:
                self._reconcile_export_jobs(store, project["id"])
                exports = store.list_exports(project["id"], limit, include_pending=payload.get("include_pending") is True)
        except ValueError as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        return {"exports": exports}

    def set_telemetry_consent(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        try:
            self._require_store(payload).set_telemetry_consent(payload["status"])
        except KeyError as exc:
            raise ProtocolError("INVALID_REQUEST", f"缺少字段: {exc.args[0]}") from exc
        except ValueError as exc:
            raise ProtocolError("INVALID_REQUEST", str(exc)) from exc
        return {"updated": True}

    def cleanup_artifacts(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        store = self._require_store(payload)
        project = store.project()
        if not project:
            raise ProtocolError("PROJECT_INVALID", "项目尚未初始化")
        with self._job_lock:
            if str(store.root) in self._export_projects:
                raise ProtocolError(
                    "PROJECT_BUSY",
                    "项目仍有任务运行，请先取消任务后再清理缓存",
                )
            shooter_jobs.reconcile(self, store, project["id"])
            active_jobs = store.list_jobs(
                project_id=project["id"],
                states=("queued", "running"),
            )
            if active_jobs:
                raise ProtocolError(
                    "PROJECT_BUSY",
                    "项目仍有任务运行，请先取消任务后再清理缓存",
                    {"job_ids": [job["id"] for job in active_jobs]},
                )
        return store.cleanup_artifacts(bool(payload.get("include_exports", False)))
