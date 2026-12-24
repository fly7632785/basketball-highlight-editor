"""Engine re-export of shared orientation helpers."""
from __future__ import annotations

import sys
from pathlib import Path

_RUNTIME_ROOT = Path(__file__).resolve().parents[3]
_SRC_PATH = _RUNTIME_ROOT / "src"
if _SRC_PATH.is_dir() and str(_SRC_PATH) not in sys.path:
    sys.path.insert(0, str(_SRC_PATH))

from basketball_highlight.orientation import (  # noqa: E402, F401
    VALID_USER_ROTATIONS,
    apply_user_rotation_to_size,
    effective_rotation_ccw,
    effective_rotation_cw,
    ffmpeg_user_rotation_filter,
    normalize_user_rotation,
    rotate_cv2_frame,
    safe_user_rotation,
    swaps_dimensions,
    transition_size,
)
