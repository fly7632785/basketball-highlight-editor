"""Optional export-only ball tracking; original-aspect exports never load a model."""
from __future__ import annotations

import math
import os
import threading
from functools import lru_cache
from bisect import bisect_right
from itertools import count as count_indices
from pathlib import Path

from .analysis import PipelineCancelled
from .portrait_tracks import Ball, game_ball_path, select_shots
from ..orientation import apply_user_rotation_to_size, rotate_cv2_frame, safe_user_rotation

SAMPLE_FPS = 10
MAX_SPEED = 1.2  # crop widths / second
MAX_ACCELERATION = 2.4  # crop widths / second squared
RIM_GUARD_LEAD_MS = 1200
RIM_GUARD_TRAIL_MS = 1000
PEOPLE_STRIDE = 2  # 5 Hz person detections


def _safe_path(centers, values, half, width, speed_limit, acceleration_limit, margin,
               hoop_bounds=None, *, keep_partial=False):
    """Project the offline path onto framing and pan constraints, when feasible.

    Disjoint pairs/triples can be projected together. Boundaries are clipped:
    a ball at the source edge cannot physically occupy the central safe zone.
    """
    import numpy as np

    lower = np.full(len(centers), half)
    upper = np.full(len(centers), width - half)
    for i, x in enumerate(values):
        if x is not None:
            lower[i] = np.clip(x - margin * 2 * half, half, width - half)
            upper[i] = np.clip(x + margin * 2 * half, half, width - half)
    if hoop_bounds is not None:
        guarded, minimum, maximum = hoop_bounds
        lower[guarded], upper[guarded] = minimum, maximum
    path = centers.copy()
    speed_limit = np.broadcast_to(speed_limit, (max(0, len(path) - 1),))
    acceleration_limit = np.broadcast_to(acceleration_limit, (max(0, len(path) - 2),))
    pairs = [np.arange(phase, len(path) - 1, 2) for phase in range(2)]
    triples = [np.arange(phase, len(path) - 2, 3) for phase in range(3)]
    # A distant track can need several passes to move the guard correction
    # through neighbouring samples without introducing a sharp pan.
    for _ in range(4000 if hoop_bounds is not None else 400):
        path = np.clip(path, lower, upper)
        for i in pairs:
            delta = path[i + 1] - path[i]
            change = (delta - np.clip(delta, -speed_limit[i], speed_limit[i])) / 2
            path[i] += change
            path[i + 1] -= change
        for i in triples:
            delta = path[i] - 2 * path[i + 1] + path[i + 2]
            change = (delta - np.clip(delta, -acceleration_limit[i], acceleration_limit[i])) / 6
            path[i] -= change
            path[i + 1] += 2 * change
            path[i + 2] -= change
        tolerance = 1e-5
        if (np.all(path >= lower - tolerance) and np.all(path <= upper + tolerance) and
                np.all(np.abs(np.diff(path)) <= speed_limit + tolerance) and
                np.all(np.abs(np.diff(path, n=2)) <= acceleration_limit + tolerance)):
            return np.clip(path, half, width - half)
    # The unconstrained-ball pass has a feasible solution. Its last projection
    # gives a better starting point for the final bounds correction.
    return np.clip(path, half, width - half) if keep_partial else None


def _crop_size(width: int, height: int) -> tuple[int, int]:
    crop_height = min(height, int(width * 16 / 9)) // 2 * 2
    return int(crop_height * 9 / 16) // 2 * 2, crop_height


def _square_pixel_size(width: int, height: int, pixel_aspect: float) -> tuple[int, int] | None:
    if pixel_aspect == 1:
        return None
    # Match tracking and encoding coordinates without unbounded expansion.
    display_width = width * pixel_aspect
    scale = min(1., max(width, height, 1920) / display_width)
    return (max(2, 2 * round(display_width * scale / 2)),
            max(2, 2 * round(height * scale / 2)))


def portrait_filter(centers: list[float], width: int, height: int, *, relative_time=False) -> str:
    crop_width, crop_height = _crop_size(width, height)
    if crop_width < 2 or crop_height < 2 or not centers:
        raise ValueError("INVALID_PORTRAIT_DIMENSIONS")
    xs = [min(width - crop_width, max(0, x - crop_width / 2)) for x in centers]
    timestamp = "(t-ld(0))" if relative_time else "t"
    # Branch on time so FFmpeg evaluates one interpolation per frame and the
    # expression parser only descends logarithmically in the number of samples.
    def interpolate(start, end):
        if start + 1 == end:
            left, right = xs[start], xs[end]
            if abs(right - left) <= .0001:
                return f"{left:.4f}"
            return f"{left:.4f}+({right - left:.4f})*clip(({timestamp}-{start/SAMPLE_FPS:.3f})*{SAMPLE_FPS},0,1)"
        middle = (start + end) // 2
        left = interpolate(start, middle)
        right = interpolate(middle, end)
        return left if left == right else f"if(lt({timestamp},{middle/SAMPLE_FPS:.3f}),{left},{right})"

    expression = interpolate(0, len(xs) - 1) if len(xs) > 1 else f"{xs[0]:.4f}"
    if relative_time:
        # The pan starts at the first video frame even when audio starts earlier.
        expression = f"st(0,if(eq(n,0),t,ld(0)));{expression}"
    return f"crop={crop_width}:{crop_height}:x='{expression}':y=(ih-oh)/2,scale=1080:1920,setsar=1"


def plausible_ball(box, width):
    """Reject stretched floor logos and boxes too large to be a distant ball."""
    w, h = box[2] - box[0], box[3] - box[1]
    return (all(math.isfinite(v) for v in box) and w > 0 and h > 0
            and .6 <= w / h <= 1.6 and max(w, h) <= .08 * width)


def _center(box):
    return (box[0] + box[2]) / 2, (box[1] + box[3]) / 2


def _hoop_candidates(frames, width, crop_width):
    """Group rim detections and count distinct supporting samples."""
    from statistics import median

    groups = []
    for i, boxes in enumerate(frames):
        for box in boxes:
            x1, y1, x2, y2 = box
            w, h = x2 - x1, y2 - y1
            if not (all(map(math.isfinite, box)) and h > 0 and .75 <= w/h <= 6
                    and 0 <= x1 < x2 <= width and .008 * width <= w <= min(.12 * width, crop_width)):
                continue
            center = _center(box)
            distance, index = min(((math.dist(center, anchor), j)
                                   for j, (anchor, _) in enumerate(groups)), default=(math.inf, -1))
            if distance <= min(.035 * width, max(.016 * width, w)):
                groups[index][1].setdefault(i, box)
            else:
                groups.append((center, {i: box}))

    candidates = []
    for _, samples in groups:
        if len(samples) < max(3, math.ceil(.025 * len(frames))):
            continue
        box = [median(b[k] for b in samples.values()) for k in range(4)]
        jitter = median(math.dist(_center(b), _center(box)) for b in samples.values())
        support = len(samples) / (1 + jitter / (box[2] - box[0]))
        candidates.append((support, box))
    return sorted(candidates, reverse=True)


def _rim_regions(candidates, width, height):
    """Bound the extra inference to up to three persistent hoop neighbourhoods."""
    boxes = [box for _,box in candidates[:3]]
    regions = []
    for box in boxes:
        x,y = _center(box)
        radius = max(.085*width, 2.75*(box[2]-box[0]))
        a,b = max(0,int(x-radius)), max(0,int(y-radius))
        c,d = min(width,math.ceil(x+radius)), min(height,math.ceil(y+radius))
        if (c-a)*(d-b) > .28*width*height:
            continue
        for j, (l,t,r,z) in enumerate(regions):
            if a < r and c > l and b < z and d > t:
                regions[j] = (min(a,l),min(b,t),max(c,r),max(d,z))
                break
        else:
            regions.append((a,b,c,d))
    return regions


def _crowd_observations(people, rim, width, height):
    """Find a court-side group center from boxes and short-term motion."""
    centers = []
    previous = []
    for boxes in people:
        if boxes is None:  # person model runs on alternate samples
            centers.append(None)
            continue
        players = []
        for x1, y1, x2, y2 in boxes:
            if not (0 < x2-x1 <= .35 * width and .035 * height <= y2-y1 <= .72 * height):
                continue
            if y2 < (rim[3] if rim else height * .45):
                continue
            players.append(((x1+x2)/2, y2))
        weighted = []
        for x, y in players:
            distance = math.dist((x, y), (_center(rim)[0], rim[3])) if rim else 0.
            movement = min((math.dist((x, y), other) for other in previous), default=0.)
            # Distant non-matching boxes do not create phantom fast players.
            movement = min(1., movement / (.035 * width)) if movement <= .09 * width else 0.
            weight = (1. + movement) / (1. + (distance / (.27 * width)) ** 2)
            weighted.append((x, weight))
        centers.append(sum(x*w for x,w in weighted) / sum(w for _,w in weighted)
                       if len(weighted) >= 2 else None)
        previous = players
    return centers


def _supported_positions(values, max_gap):
    """Interpolate nearby evidence only; long gaps need another target."""
    import numpy as np

    known = np.flatnonzero([x is not None for x in values])
    if not len(known):
        return [None] * len(values)
    indices = np.arange(len(values))
    left = known[np.maximum(0, np.searchsorted(known, indices, side="right") - 1)]
    right = known[np.minimum(len(known)-1, np.searchsorted(known, indices))]
    nearby = np.minimum(abs(indices-left), abs(right-indices)) <= max_gap
    # Across a long gap, briefly hold each endpoint instead of chasing a phantom.
    interpolated = np.interp(indices, known, [values[i] for i in known])
    nearest = np.where(abs(indices-left) <= abs(right-indices), left, right)
    return [float(x) if ok and r-l <= 2*max_gap else values[j] if ok else None
            for x,ok,l,r,j in zip(interpolated,nearby,left,right,nearest)]


def _solve_banded(diagonal, adjacent, second, rhs):
    """Solve the positive definite system with two off-diagonals on each side."""
    pivots = diagonal.tolist()
    adjacent = adjacent.tolist()
    result = rhs.tolist()
    # Eliminate only the next two rows; dense solving would grow with the cube
    # of the sample count on a whole-video standalone export.
    for i in range(len(pivots) - 2):
        near = adjacent[i] / pivots[i]
        far = second / pivots[i]
        pivots[i + 1] -= near * adjacent[i]
        pivots[i + 2] -= far * second
        adjacent[i + 1] -= near * second
        result[i + 1] -= near * result[i]
        result[i + 2] -= far * result[i]
    if adjacent:
        factor = adjacent[-1] / pivots[-2]
        pivots[-1] -= factor * adjacent[-1]
        result[-1] -= factor * result[-2]
    result[-1] /= pivots[-1]
    if adjacent:
        result[-2] = (result[-2] - adjacent[-1] * result[-1]) / pivots[-2]
    for i in range(len(pivots) - 3, -1, -1):
        result[i] = (result[i] - adjacent[i] * result[i + 1] - second * result[i + 2]) / pivots[i]
    return result


def _smooth_targets(targets, weights, lower, upper, crop_width, anchor):
    """Fit all samples with a 12% dead zone and penalties on speed and acceleration."""
    import numpy as np

    known = np.flatnonzero(weights)
    if not len(known):
        return np.full(len(targets), anchor)
    path = np.interp(np.arange(len(targets)), known, targets[known])
    if np.all(path == path[0]):
        return np.clip(path, lower, upper)

    # Diagonals of .3 * D1.T @ D1 + 60 * D2.T @ D2, with D1 and D2 the
    # first and second difference operators. Store only the nonzero bands.
    alpha, beta = .3, 60.
    diagonal = weights + 1e-9
    diagonal[:-1] += alpha
    diagonal[1:] += alpha
    diagonal[:-2] += beta
    diagonal[1:-1] += 4 * beta
    diagonal[2:] += beta
    adjacent = np.full(len(targets) - 1, -alpha)
    adjacent[:-1] -= 2 * beta
    adjacent[1:] -= 2 * beta
    pinned = np.zeros(len(targets))
    pin_targets = np.zeros(len(targets))
    dead = .12 * crop_width
    for _ in range(60):
        goal = np.clip(path, targets - dead, targets + dead)
        updated = np.asarray(_solve_banded(diagonal + pinned, adjacent, beta,
                                           weights * goal + pinned * pin_targets))
        low, high = updated < lower - .5, updated > upper + .5
        settled = np.max(np.abs(updated - path)) < .05
        path = updated
        if settled and not (low | high).any():
            break
        pinned[low | high] = 1e5
        pin_targets[low], pin_targets[high] = lower[low], upper[high]
    return np.clip(path, lower, upper)


def _pan_path(targets, weights, ball, width, crop_width, anchor, hoop_bounds):
    import numpy as np

    half = crop_width / 2
    lower = np.full(len(ball), half)
    upper = np.full(len(ball), width - half)
    for i, x in enumerate(ball):
        if x is not None:
            lower[i] = np.clip(x - .38 * crop_width, half, width - half)
            upper[i] = np.clip(x + .38 * crop_width, half, width - half)
    if hoop_bounds is not None:
        guarded, minimum, maximum = hoop_bounds
        lower[guarded], upper[guarded] = minimum, maximum
    path = _smooth_targets(targets, weights, lower, upper, crop_width, anchor)
    speed = MAX_SPEED * crop_width / SAMPLE_FPS
    acceleration = MAX_ACCELERATION * crop_width / SAMPLE_FPS**2
    solved = _safe_path(path, ball, half, width, speed, acceleration, .45, hoop_bounds)
    if solved is not None:
        return solved
    # A fast pass can conflict with the pan limits. Keep the shot rim bounds
    # and aim as close to the ball as motion allows.
    return _safe_path(path, [None] * len(ball), half, width, speed, acceleration, .5,
                      hoop_bounds, keep_partial=True)


def compose_portrait(balls, hoops, width, height, goal_seconds, *, people=None, local_balls=None,
                     ball_candidates=None, event_rims=None, relative_time=False):
    """Follow the game ball and constrain framing around verified or marked shots."""
    import numpy as np

    crop_width, crop_height = _crop_size(width, height)
    if crop_width < 2 or crop_height < 2:
        raise ValueError("INVALID_PORTRAIT_DIMENSIONS")
    goals = [goal_seconds] if isinstance(goal_seconds, (float, int)) else goal_seconds
    period = 1000 // SAMPLE_FPS
    if ball_candidates is None:
        ball_candidates = [[Ball.from_box(b)] if b is not None and plausible_ball(b, width) else []
                           for b in balls]
    hints = event_rims or {}
    events = [(round(goal * 1000), hints.get(round(goal * 1000))) for goal in sorted(set(goals))]
    rims = [Ball.from_box(box) for _, box in _hoop_candidates(hoops, width, crop_width)]
    frames = [(i * period, options) for i, options in enumerate(ball_candidates or [[]])]
    shots = select_shots(frames, rims, min(width, height * 9 / 16), events, width, local_balls)
    switches = [(a.time + b.time) / 2 for a, b in zip(shots, shots[1:])]
    shot_index = np.asarray([bisect_right(switches, time) for time, _ in frames])
    rim_boxes = [shot.rim.box if shot.rim is not None else None for shot in shots]
    rim = rim_boxes[0]

    path = game_ball_path(frames, width, crop_width, period)
    observed = np.asarray([ball is not None for ball in path])
    count = len(path)
    ball_x = [ball.x if ball is not None else None for ball in path]
    crowds = (_supported_positions(_crowd_observations(people, rim, width, height), 3)
              if people is not None and len(people) == count else [None] * count)
    indices = np.arange(count)
    seen = np.r_[0, np.cumsum(observed)]
    nearby = seen[np.minimum(count, indices + SAMPLE_FPS + 1)] > seen[np.maximum(0, indices - SAMPLE_FPS)]
    weights = np.zeros(count)
    targets = np.zeros(count)
    sources = []
    for i, (x, crowd) in enumerate(zip(ball_x, crowds)):
        active_rim = shots[shot_index[i]].rim
        if x is not None:
            targets[i], weights[i], source = x, 1., "ball"
        elif nearby[i]:
            source = "gap"
        elif crowd is not None:
            targets[i], weights[i], source = crowd, .03, "crowd"
        else:
            if active_rim is not None:
                targets[i], weights[i] = active_rim.x, .03
            source = "hoop"
        sources.append(source)

    half = crop_width / 2
    anchor = min(width - half, max(half, _center(rim)[0] if rim else width / 2))
    guarded = np.zeros(count, dtype=bool)
    lower, upper = np.full(count, half), np.full(count, width - half)
    crossings = set()
    for i, (shot, box) in enumerate(zip(shots, rim_boxes)):
        if box is None:
            continue
        rim_width = box[2] - box[0]
        margin = max(0., min(crop_width * .06, (crop_width - rim_width) / 2))
        times = [round(t / period) for t in shot.crossings]
        crossings.update(times)
        if shot.time is not None:
            times.append(shot.time / period)
        for t in times:
            window = ((indices >= math.floor(t - RIM_GUARD_LEAD_MS / period))
                      & (indices <= math.ceil(t + RIM_GUARD_TRAIL_MS / period)) & (shot_index == i))
            guarded |= window
            lower[window] = min(width - half, max(half, box[2] - half + margin))
            upper[window] = np.clip(box[0] + half - margin, lower[window], width - half)
    hoop_bounds = (guarded, lower[guarded], upper[guarded]) if np.any(guarded) else None
    centers = _pan_path(targets, weights, ball_x, width, crop_width, anchor, hoop_bounds).tolist()
    return {"mode": "crop", "filter": portrait_filter(centers, width, height, relative_time=relative_time),
            "crop_width": crop_width, "crop_height": crop_height, "crop_y": (height - crop_height) / 2,
            "centers": centers, "rim": rim, "tracking_coverage": float(observed.mean()),
            "sources": sources, "crossings": [i / SAMPLE_FPS for i in sorted(crossings)],
            "guarded": guarded.tolist()}


_model_lock = threading.Lock()


@lru_cache(maxsize=1)
def _load_portrait_models(model_path, person_path):
    from basketball_highlight.inference import load_detector, select_device, current_device

    select_device("auto", model_path)
    model = load_detector(model_path)
    device = current_device()
    full_model, full_device = model, device
    if device == "coreml":
        # The static CoreML detector only accepts 640; full-frame uses 1280.
        full_model = load_detector(model_path, select_device("mps", model_path))
        full_device = current_device()
    person_model = load_detector(person_path, device) if person_path else None
    return model, device, full_model, full_device, person_model, current_device()


def _predict(model, frame, **options):
    # Preview and export workers may overlap. YOLO mutates predictor settings.
    with _model_lock:
        return model.predict(frame, **options)


class PortraitTracker:
    def __init__(self, model_path: Path):
        configured = os.environ.get("BHE_PORTRAIT_PERSON_MODEL")
        person_path = Path(configured).expanduser() if configured else model_path.parent / "local" / "yolo11n.pt"
        with _model_lock:
            (self.model, self.device, self.full_frame_model, self.full_frame_device,
             self.person_model, self.person_device) = _load_portrait_models(
                model_path, person_path if person_path.is_file() else None,
            )

    @staticmethod
    def _sample_frames(capture, start, count, fps, cancel_check):
        import cv2

        capture.set(cv2.CAP_PROP_POS_MSEC, start * 1000)
        frame_index = 0
        frame = None
        timestamp = None
        whole_source = count is None
        for index in count_indices() if whole_source else range(count):
            if cancel_check and cancel_check():
                raise PipelineCancelled("JOB_CANCELLED")
            target_time = start + index / SAMPLE_FPS
            if timestamp is not None:
                # Read along the source PTS (presentation timestamp). A
                # constant index step drifts when the source varies its FPS.
                grabbed = False
                while timestamp + min(.02, .5 / fps) < target_time:
                    if cancel_check and cancel_check():
                        raise PipelineCancelled("JOB_CANCELLED")
                    if not capture.grab():
                        # A project selection can continue into an audio-only tail.
                        if whole_source:
                            return
                        if target_time - timestamp <= .15:
                            break
                        return
                    grabbed = True
                    frame_index += 1
                    current = capture.get(cv2.CAP_PROP_POS_MSEC) / 1000
                    if not math.isfinite(current) or current <= timestamp:
                        timestamp = None
                        break
                    timestamp = current
                if grabbed:
                    ok, decoded = capture.retrieve()
                    if ok:
                        frame = decoded
                    elif timestamp is None or target_time - timestamp > .15:
                        raise OSError("竖屏跟球源视频读取失败")
            else:
                target_frame = math.floor(index * fps / SAMPLE_FPS)
                while frame_index < target_frame:
                    if cancel_check and cancel_check():
                        raise PipelineCancelled("JOB_CANCELLED")
                    if not capture.grab():
                        return
                    frame_index += 1
                # Low frame rates and backends without usable PTS keep
                # frame-index sampling, reusing frames when necessary.
                if frame_index <= target_frame:
                    ok, frame = capture.read()
                    frame_index += 1
                    if not ok:
                        if index > 0:
                            return
                        raise OSError("竖屏跟球源视频读取失败")
                if index == 0 and fps >= SAMPLE_FPS:
                    current = capture.get(cv2.CAP_PROP_POS_MSEC) / 1000
                    if math.isfinite(current) and (whole_source or abs(current - start) <= .25):
                        timestamp = current
                        if whole_source:
                            start = current
            yield index, frame

    def track(self, candidate: dict, cancel_check=None, progress_callback=None) -> str:
        import cv2

        capture = cv2.VideoCapture(str(candidate["source_path"]))
        try:
            if not capture.isOpened():
                raise OSError("竖屏跟球无法读取源视频")
            user_rotation = safe_user_rotation(candidate.get("user_rotation"))
            width = int(capture.get(cv2.CAP_PROP_FRAME_WIDTH))
            height = int(capture.get(cv2.CAP_PROP_FRAME_HEIGHT))
            width, height = apply_user_rotation_to_size(width, height, user_rotation)
            fps = capture.get(cv2.CAP_PROP_FPS)
            if width <= 0 or height <= 0 or fps <= 0:
                raise ValueError("INVALID_PORTRAIT_DIMENSIONS")
            video_start_ms = candidate.get("video_start_ms", 0)
            clip_start_ms = max(candidate["review_start_ms"], video_start_ms)
            start = (clip_start_ms - video_start_ms) / 1000
            duration = (candidate["review_end_ms"] - clip_start_ms) / 1000
            if duration <= 0:
                raise OSError("竖屏跟球选区没有视频画面")
            count = max(1, math.ceil(duration * SAMPLE_FPS))
            whole_source = candidate.get("whole_source", False)
            sample_count = None if whole_source else count
            square_size = _square_pixel_size(width, height, candidate.get("pixel_aspect_ratio", 1.))
            x_scale = y_scale = 1.
            if square_size:
                x_scale, y_scale = square_size[0] / width, square_size[1] / height
                width, height = square_size

            def samples():
                for index, frame in self._sample_frames(capture, start, sample_count, fps, cancel_check):
                    rotated = rotate_cv2_frame(frame, user_rotation)
                    yield index, cv2.resize(rotated, square_size) if square_size else rotated

            ball_frames, hoop_frames, people = [], [], []
            full_frame_model, full_frame_device = (
                (self.full_frame_model, self.full_frame_device) if self.device == "coreml"
                else (self.model, self.device)
            )
            person_model = getattr(self, "person_model", None)
            for index, frame in samples():
                result = _predict(full_frame_model, frame, device=full_frame_device, conf=.15, imgsz=1280,
                                                  rect=False, verbose=False)[0]
                balls = []
                hoops = []
                for box in result.boxes:
                    name = result.names[int(box.cls[0])]
                    xyxy = box.xyxy[0].tolist()
                    if name in {"ball", "basketball"} and plausible_ball(xyxy, width):
                        balls.append(Ball.from_box(xyxy, float(box.conf[0])))
                    elif name in {"hoop", "rim"}:
                        hoops.append(xyxy)
                hoop_frames.append(hoops)
                ball_frames.append(balls)
                persons = None
                if person_model is not None and index % PEOPLE_STRIDE == 0:
                    detected = _predict(person_model, frame, device=self.person_device, conf=.25, imgsz=640,
                                                    rect=False, classes=[0], verbose=False)[0]
                    persons = [box.xyxy[0].tolist() for box in detected.boxes
                               if detected.names[int(box.cls[0])] == "person"]
                people.append(persons)
                if progress_callback:
                    progress_callback("portrait_tracking", .5 * min(1., (index + 1) / count))
            crop_width, _ = _crop_size(width,height)
            regions = _rim_regions(_hoop_candidates(hoop_frames,width,crop_width), width, height)
            local_balls = None
            if regions:
                local_balls = [[] for _ in ball_frames]
                for index, frame in samples():
                    local_hoops = []
                    for x1,y1,x2,y2 in regions:
                        result = _predict(self.model, frame[y1:y2,x1:x2], device=self.device, conf=.35,
                                                    imgsz=640, rect=False, verbose=False)[0]
                        for box in result.boxes:
                            name = result.names[int(box.cls[0])]
                            a,b,c,d = box.xyxy[0].tolist()
                            bounds = [a+x1,b+y1,c+x1,d+y1]
                            if name in {"hoop", "rim"}:
                                local_hoops.append(bounds)
                            elif name in {"ball", "basketball"} and plausible_ball(bounds,width):
                                local_balls[index].append(Ball.from_box(bounds, float(box.conf[0])))
                    hoop_frames[index] = local_hoops + hoop_frames[index]
                    if progress_callback:
                        progress_callback("portrait_tracking", .5 + .5 * (index + 1) / len(ball_frames))
            elif progress_callback:
                progress_callback("portrait_tracking", 1.)
            if cancel_check and cancel_check():
                raise PipelineCancelled("JOB_CANCELLED")
            single_event = None if candidate.get("manual") else candidate.get("event_time_ms")
            events = candidate.get("portrait_events_ms", [single_event])
            stored_rims = candidate.get("portrait_event_rims", {single_event: candidate.get("rim")})
            goals, rims = [], {}
            for event in events:
                if event is None or not clip_start_ms <= event <= candidate["review_end_ms"]:
                    continue
                relative = event - clip_start_ms
                goals.append(relative / 1000)
                if stored := stored_rims.get(event):
                    rim_width = float(stored["width"])
                    rim_height = float(stored.get("height", rim_width * .6))
                    rims[relative] = Ball(float(stored["x"]) * x_scale,
                                          (float(stored["y"]) + .2 * rim_height) * y_scale,
                                          rim_width * x_scale, rim_height * y_scale, 0.)
            self.last_composition = compose_portrait(
                [], hoop_frames, width, height, goals, people=people, local_balls=local_balls,
                ball_candidates=ball_frames, event_rims=rims,
                relative_time=whole_source or clip_start_ms > candidate["review_start_ms"],
            )
            portrait = self.last_composition["filter"]
            return f"scale={width}:{height},setsar=1,{portrait}" if square_size else portrait
        finally:
            capture.release()
