"""Associate portrait detections before choosing the ball for a shot."""
from __future__ import annotations

import math
from bisect import bisect_left
from collections import defaultdict
from dataclasses import dataclass

MAX_TRACK_GAP_MS = 2000
GAME_BALL_GAP_MS = 3000
EVENT_WINDOW_MS = 650
CROSSING_WINDOW_MS = 450
RIM_GUARD_LEAD_MS = 1500
RIM_GUARD_TRAIL_MS = 2000


@dataclass(frozen=True)
class Ball:
    x: float
    y: float
    width: float
    height: float
    confidence: float

    @classmethod
    def from_box(cls, box, confidence=0.):
        left, top, right, bottom = box
        return cls((left + right) / 2, (top + bottom) / 2, right - left, bottom - top, confidence)

    @property
    def box(self):
        return [self.x - self.width / 2, self.y - self.height / 2,
                self.x + self.width / 2, self.y + self.height / 2]


@dataclass(frozen=True)
class TrackPoint:
    time: int
    ball: Ball


@dataclass(frozen=True)
class Shot:
    time: int | None
    rim: Ball | None
    track: list[TrackPoint]
    crossings: list[float]


def _unique_balls(balls):
    kept = []
    for ball in sorted(balls, key=lambda b: (-b.confidence, b.x, b.y)):
        # Full-frame and rim crops may report the same physical observation.
        if any(math.hypot(ball.x - other.x, ball.y - other.y)
               <= .5 * min(ball.width, ball.height, other.width, other.height) for other in kept):
            continue
        kept.append(ball)
    return kept


def game_ball_path(frames, width, crop, period):
    """Join the strongest moving-ball detections offline across short gaps."""
    radius = .006 * width
    # Bound the static-ball vote to the local 10 seconds on long videos.
    window = 10000 // period
    times = [time for time, _ in frames]
    cells = defaultdict(list)
    for time, balls in frames:
        for ball in _unique_balls(balls):
            cells[int(ball.x // radius), int(ball.y // radius)].append(TrackPoint(time, ball))

    moving = []
    for (col, row), points in cells.items():
        neighbours = [cells.get((col + dx, row + dy), ())
                      for dx in (-1, 0, 1) for dy in (-1, 0, 1)]
        for point in points:
            time, ball = point.time, point.ball
            start = max(times[0], min(time - window // 2 * period, times[-1] - (window - 1) * period))
            end = min(times[-1] + period, start + window * period)
            threshold = max(3, math.ceil(.35 * (end - start) / period))
            support = set()
            stationary = set()
            for nearby in neighbours:
                first = bisect_left(nearby, start, key=lambda p: p.time)
                for other in nearby[first:bisect_left(nearby, end, lo=first, key=lambda p: p.time)]:
                    distance = math.hypot(ball.x - other.ball.x, ball.y - other.ball.y)
                    if distance < radius:
                        support.add(other.time)
                    # Brief, nearly pixel-stable clutter can take over a gap
                    # even when it is missing for most of the clip.
                    if distance < radius / 3 and abs(time - other.time) <= 1000:
                        stationary.add(other.time)
                if len(support) >= threshold or len(stationary) >= 12:
                    break
            else:
                moving.append(point)

    moving.sort(key=lambda p: (p.time, p.ball.x, p.ball.y, p.ball.confidence))
    starts = [0] + [i for i in range(1, len(moving))
                    if moving[i].time - moving[i - 1].time > GAME_BALL_GAP_MS]
    path = [None] * len(frames)
    for left, right in zip(starts, starts[1:] + [len(moving)]):
        nodes = moving[left:right]
        if len(nodes) < 2:
            continue
        scores = [1 + .5 * p.ball.confidence for p in nodes]
        previous = [-1] * len(nodes)
        for i, point in enumerate(nodes):
            reward = scores[i]
            for j in range(i - 1, -1, -1):
                other = nodes[j]
                gap = (point.time - other.time) // period
                if gap * period > GAME_BALL_GAP_MS:
                    break
                if gap == 0:
                    continue
                distance = math.hypot(point.ball.x - other.ball.x, point.ball.y - other.ball.y)
                relative = distance / (crop * (.12 + .25 * gap))
                score = scores[j] + reward - relative**2 - .15 * (gap - 1)
                if relative <= 1 and score > scores[i]:
                    scores[i], previous[i] = score, j
        track = []
        i = max(range(len(nodes)), key=scores.__getitem__)
        while i >= 0:
            track.append(nodes[i])
            i = previous[i]
        if (max(p.ball.x for p in track) - min(p.ball.x for p in track) >= radius
                or max(p.ball.y for p in track) - min(p.ball.y for p in track) >= radius):
            for point in track:
                path[point.time // period] = point.ball
    return path


def _tracks(frames, crop):
    active, tracks = [], []
    for time, boxes in frames:
        balls = _unique_balls(boxes)
        active = [track_id for track_id in active if time - tracks[track_id][-1].time <= MAX_TRACK_GAP_MS]
        matches = []
        for track_id in active:
            track = tracks[track_id]
            last = track[-1]
            elapsed = time - last.time
            x, y = last.ball.x, last.ball.y
            if len(track) > 1 and elapsed <= 400:
                earlier = track[-2]
                fraction = min(elapsed, 200) / (last.time - earlier.time)
                x += (last.ball.x - earlier.ball.x) * fraction
                y += (last.ball.y - earlier.ball.y) * fraction
            radius = crop * min(.36, .10 + 2.4 * elapsed / 1000)
            for index, ball in enumerate(balls):
                distance = min(math.hypot(ball.x - x, ball.y - y),
                               math.hypot(ball.x - last.ball.x, ball.y - last.ball.y) + .06 * crop)
                if distance <= radius:
                    matches.append((distance + elapsed * crop * .00004, track_id, index))
        assigned_tracks, assigned_balls = set(), set()
        for _, track_id, index in sorted(matches):
            if track_id in assigned_tracks or index in assigned_balls:
                continue
            tracks[track_id].append(TrackPoint(time, balls[index]))
            assigned_tracks.add(track_id)
            assigned_balls.add(index)
        for index, ball in enumerate(balls):
            if index not in assigned_balls:
                active.append(len(tracks))
                tracks.append([TrackPoint(time, ball)])
    return [track for track in tracks if len(track) >= 2]


def _plane(rim):
    return rim.y - .2 * rim.height


def _crossings(track, rim):
    plane = _plane(rim)
    for i, (left, right) in enumerate(zip(track, track[1:])):
        dy = right.ball.y - left.ball.y
        gap = right.time - left.time
        if gap > CROSSING_WINDOW_MS or not left.ball.y < plane <= right.ball.y:
            continue
        fraction = (plane - left.ball.y) / dy
        x = left.ball.x + fraction * (right.ball.x - left.ball.x)
        if abs(x - rim.x) > .75 * rim.width:
            continue
        time = left.time + fraction * gap
        if not any(abs(point.ball.x - rim.x) <= rim.width and point.ball.y <= plane - .15 * rim.height
                   for point in reversed(track[max(0, i - 4):i + 1])
                   if time - point.time <= CROSSING_WINDOW_MS):
            continue
        if any(abs(point.ball.x - rim.x) <= rim.width and point.ball.y >= plane + .35 * rim.height
               for point in track[i + 1:i + 6] if point.time - time <= CROSSING_WINDOW_MS):
            yield time


def _event_rims(rims, hint):
    if hint is None:
        return rims
    matches = [rim for rim in rims if math.hypot(rim.x - hint.x, _plane(rim) - _plane(hint))
               <= max(rim.width, hint.width)]
    return matches or [hint]


def _manual_track(tracks):
    observations = sorted((point.time, track_id, point)
                          for track_id, track in enumerate(tracks) for point in track)
    selected = []
    active = None
    for time, track_id, point in observations:
        if not selected or track_id == active or time - selected[-1].time > MAX_TRACK_GAP_MS:
            selected.append(point)
            active = track_id
    return selected


def _baseline_track(frames, width):
    selected = []
    for time, balls in frames:
        if not balls:
            continue
        previous = selected[-1].ball.x if selected else None

        def score(ball):
            distance = abs(ball.x - previous) if previous is not None else 0
            return ball.confidence - .25 * distance / width, ball.x, ball.box

        selected.append(TrackPoint(time, max(balls, key=score)))
    return selected


def _contested_rim(frames, rims, time, crop):
    start, end = time - RIM_GUARD_LEAD_MS, time + RIM_GUARD_TRAIL_MS
    for rim in rims:
        plane = _plane(rim)
        near = 2 * rim.width
        distant = max(near, (crop - rim.width) / 2)
        support = 0
        for at, balls in frames:
            if not start <= at <= end:
                continue
            if (any(abs(ball.x - rim.x) <= near and abs(ball.y - plane) <= 2 * rim.height
                    for ball in balls) and any(abs(ball.x - rim.x) > distant for ball in balls)):
                support += 1
                if support == 2:
                    return rim
    return None


def select_shots(frames, rims, crop, events, width, local_balls=None):
    track_frames = ([(time, local + full) for (time, full), local in zip(frames, local_balls)]
                    if local_balls is not None else frames)
    tracks = _tracks(track_frames, crop)
    baseline = None
    shots = []
    for time, hint in events or [(None, None)]:
        candidates = _event_rims(rims, hint)
        best_crossing = None
        best_point = None
        for rim in candidates:
            plane = _plane(rim)
            for track in tracks:
                crossings = list(_crossings(track, rim))
                if time is None and crossings:
                    score = (-len(crossings), crossings[0])
                    if best_crossing is None or score < best_crossing[0]:
                        best_crossing = score, Shot(time, rim, track, crossings)
                if time is None:
                    continue
                for crossing in crossings:
                    score = (abs(crossing - time), -len(track))
                    if best_crossing is None or score < best_crossing[0]:
                        best_crossing = score, Shot(time, rim, track, [crossing])
                for point in track:
                    delta = abs(point.time - time)
                    dx, dy = abs(point.ball.x - rim.x), abs(point.ball.y - plane)
                    if delta <= EVENT_WINDOW_MS and dx <= 2 * rim.width and dy <= 2 * rim.height:
                        score = (math.hypot(dx / rim.width, dy / rim.height) + delta / EVENT_WINDOW_MS,
                                 -len(track))
                        if best_point is None or score < best_point[0]:
                            best_point = score, Shot(time, rim, track, [])
        # A verified crossing can recover a shot whose timestamp is off.
        crossing_in_window = best_crossing and (time is None or best_crossing[0][0] <= EVENT_WINDOW_MS)
        choice = best_crossing if crossing_in_window else best_point or best_crossing
        if choice:
            shots.append(choice[1])
        else:
            rim = rims[0] if rims else hint
            if time is None:
                track = _manual_track(tracks)
            elif contested := _contested_rim(track_frames, candidates, time, crop):
                # Conflicting balls are visible at the basket. Keep the crop
                # on that side through the shot, even if the ball disappears.
                rim = contested
                room = (crop - rim.width) / 2
                guarded = [(at, [ball for ball in balls if abs(ball.x - rim.x) <= room]
                            if time - RIM_GUARD_LEAD_MS <= at <= time + RIM_GUARD_TRAIL_MS else balls)
                           for at, balls in frames]
                track = _baseline_track(guarded, width)
            else:
                # Event metadata can drift. Use the original full-frame
                # selection when the detections do not support the event.
                if baseline is None:
                    baseline = _baseline_track(frames, width)
                track = baseline
            shots.append(Shot(time, rim, track, []))
    return shots
