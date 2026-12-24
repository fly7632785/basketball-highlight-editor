"""Single source of truth for video orientation math across analysis, preview, and export.

Sign conventions:
- ``source_rotation`` (persisted as ``videos.rotation``): degrees **counterclockwise**,
  matching FFprobe's Display Matrix convention (e.g. ``-90`` means display 90° clockwise).
- ``user_rotation`` (persisted as ``videos.user_rotation``): degrees **clockwise** in
  ``{0, 90, 180, 270}`` chosen manually by the user on top of container display orientation.
- ``effective_rotation``: degrees **counterclockwise** in ``{0, 90, 180, 270}`` combining
  ``source_rotation`` and ``user_rotation``.
- Both FFmpeg (default autorotate ON) and OpenCV ``VideoCapture`` (default
  ``CAP_PROP_ORIENTATION_AUTO=1``) already apply container ``source_rotation`` before
  exposing decoded frames, so filter / frame rotation helpers apply ``user_rotation`` only.
"""
from __future__ import annotations

from typing import Any

VALID_USER_ROTATIONS = (0, 90, 180, 270)


def normalize_user_rotation(value: Any) -> int:
    """Validate a user-supplied manual rotation angle in clockwise degrees."""
    if isinstance(value, bool):
        raise ValueError("INVALID_USER_ROTATION")
    try:
        angle = int(value)
    except (TypeError, ValueError) as exc:
        raise ValueError("INVALID_USER_ROTATION") from exc
    if angle not in VALID_USER_ROTATIONS:
        raise ValueError("INVALID_USER_ROTATION")
    return angle


def safe_user_rotation(value: Any) -> int:
    """Read a persisted user rotation angle, falling back to 0 for missing/legacy values."""
    if isinstance(value, bool) or value is None:
        return 0
    try:
        angle = int(value)
    except (TypeError, ValueError):
        return 0
    return angle if angle in VALID_USER_ROTATIONS else 0


def effective_rotation_ccw(source_rotation_ccw: int = 0, user_rotation_cw: int = 0) -> int:
    """Compose container rotation (CCW) and manual user rotation (CW) into CCW degrees."""
    source = int(source_rotation_ccw or 0)
    user = safe_user_rotation(user_rotation_cw)
    return (source - user) % 360


def effective_rotation_cw(source_rotation_ccw: int = 0, user_rotation_cw: int = 0) -> int:
    """Compose container rotation (CCW) and manual user rotation (CW) into CW degrees."""
    source = int(source_rotation_ccw or 0)
    user = safe_user_rotation(user_rotation_cw)
    return (-source + user) % 360


def swaps_dimensions(rotation_deg: int) -> bool:
    """Return True when a quarter-turn rotation swaps width and height."""
    return int(rotation_deg or 0) % 180 == 90


def apply_user_rotation_to_size(
    width: int | None,
    height: int | None,
    user_rotation_cw: int,
) -> tuple[int | None, int | None]:
    """Return effective display (width, height) from container-display (width, height)."""
    if width is None or height is None:
        return width, height
    if swaps_dimensions(safe_user_rotation(user_rotation_cw)):
        return int(height), int(width)
    return int(width), int(height)


def transition_size(
    width: int | None,
    height: int | None,
    old_user_rotation_cw: int,
    new_user_rotation_cw: int,
) -> tuple[int | None, int | None]:
    """Update stored display (width, height) when user_rotation changes."""
    if width is None or height is None:
        return width, height
    old_swap = swaps_dimensions(safe_user_rotation(old_user_rotation_cw))
    new_swap = swaps_dimensions(safe_user_rotation(new_user_rotation_cw))
    if old_swap != new_swap:
        return int(height), int(width)
    return int(width), int(height)


def ffmpeg_user_rotation_filter(user_rotation_cw: int) -> str | None:
    """Return FFmpeg video filter applying manual clockwise rotation after autorotate."""
    angle = safe_user_rotation(user_rotation_cw)
    if angle == 90:
        return "transpose=1"
    if angle == 180:
        return "hflip,vflip"
    if angle == 270:
        return "transpose=2"
    return None


def rotate_cv2_frame(frame: Any, user_rotation_cw: int) -> Any:
    """Rotate a decoded OpenCV frame by ``user_rotation_cw`` clockwise degrees."""
    angle = safe_user_rotation(user_rotation_cw)
    if angle == 0 or frame is None:
        return frame
    import cv2

    if angle == 90:
        return cv2.rotate(frame, cv2.ROTATE_90_CLOCKWISE)
    if angle == 180:
        return cv2.rotate(frame, cv2.ROTATE_180)
    if angle == 270:
        return cv2.rotate(frame, cv2.ROTATE_90_COUNTERCLOCKWISE)
    return frame
