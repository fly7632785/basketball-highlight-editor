"""Short-lived request admission and cooperative cancellation for slow I/O."""
from __future__ import annotations

import hashlib
import os
import sqlite3
import tempfile
import threading
from pathlib import Path

from .protocol import ProtocolError

_local = threading.local()


def heavy_worker_lease(*, preparing=False):
    # Ordinary jobs retain their existing admission rules. Preparation takes an
    # exclusive lease across engine processes until the last worker has exited.
    path = Path(tempfile.gettempdir()) / "bhe-heavy-worker.sqlite"
    db = sqlite3.connect(path, timeout=0, check_same_thread=False)
    try:
        db.execute("BEGIN EXCLUSIVE" if preparing else "BEGIN")
        if not preparing:
            db.execute("SELECT name FROM sqlite_master").fetchall()
    except sqlite3.Error as exc:
        db.close()
        if exc.sqlite_errorcode & 0xFF == sqlite3.SQLITE_BUSY:
            raise ProtocolError("JOB_ALREADY_RUNNING", "有其他分析或导出正在跑，请等它结束再试") from exc
        raise
    return db


def set_cancel_event(event: threading.Event | None) -> None:
    _local.cancel_event = event


def set_commit_callback(callback) -> None:
    _local.commit_callback = callback


def begin_commit() -> None:
    callback = getattr(_local, 'commit_callback', None)
    if callback is not None:
        callback()
    else:
        check_cancelled()


def request_cancelled() -> bool:
    event = getattr(_local, 'cancel_event', None)
    return event is not None and event.is_set()


def check_cancelled() -> None:
    if request_cancelled():
        raise ProtocolError('REQUEST_CANCELLED', '请求已取消')


def fingerprint(path: str | Path) -> str:
    source = Path(path)
    digest = hashlib.sha256()
    with source.open('rb') as stream:
        before = os.fstat(stream.fileno())
        while True:
            check_cancelled()
            chunk = stream.read(1024 * 1024)
            if not chunk:
                break
            digest.update(chunk)
        check_cancelled()
        after = os.fstat(stream.fileno())
    current = source.stat()
    fields = lambda s: (s.st_dev, s.st_ino, s.st_size, s.st_mtime_ns)
    if fields(before) != fields(after) or fields(after) != fields(current):
        raise ProtocolError('VIDEO_SOURCE_CHANGED', '读取期间原视频发生变化，请重试')
    return f'{after.st_size}:{digest.hexdigest()}'
