import cv2
import numpy as np
import pytest

from engine.python.basketball_engine.adapters import shooter_grouping as vision
from engine.python.basketball_engine.adapters.shooter_identity import identify
from engine.python.basketball_engine.protocol import ProtocolError


def feature(degrees=0, palette=(1, 0)):
    rad = np.deg2rad(degrees)
    return np.array([np.cos(rad), np.sin(rad)]), [np.array(palette)] * 2, [], None


def row(key, degrees=0, **extra):
    return dict(candidate_id=key, feature=feature(degrees), **extra)


def ref(key, who, degrees=0, **extra):
    return row(key, degrees, shooter_id=who, digest=extra.pop("digest", key), **extra)


def test_unknowns_and_complete_link():
    # Adjacent angles can match; the two extremes fail the threshold.
    data = [row("a"), row("b", 35), row("c", 70)]
    different_appearance = row("other", 180)
    different_clothes = dict(candidate_id="veto", feature=feature(0, (0, 1)))
    data += [different_appearance, different_clothes]
    identify(data, [], lambda: None)
    keys = [r.get("group_key") for r in data]
    assert all(k is None for k in keys)
    pair = [row("a"), row("b", 14)]
    identify(pair, [], lambda: None)
    assert pair[0]["group_key"] == pair[1]["group_key"]
    assert keys[0] is None or keys[2] is None
    assert keys[3:] == [None, None]


def test_real_independent_references_and_close_rival():
    args = {"video_id": "v", "event_time_ms": 20_000}
    query = row("shot", **args)
    refs = [ref("early", "a", video_id="v", event_time_ms=3000),
            ref("later", "a", video_id="v", event_time_ms=9000)]
    identify([query], refs, lambda: None)
    assert query.pop("shooter_id") == "a"
    identify([query], refs + [ref("b-shot", "b", 12)], lambda: None)
    assert "shooter_id" not in query
    for weak in ([refs[0]], [refs[0], dict(refs[1], digest="early")],
                 [refs[0], dict(refs[1], event_time_ms=4500)], [refs[0], dict(refs[1], candidate_id="shot")]):
        identify([query], weak, lambda: None)
        assert "shooter_id" not in query


def test_single_reference_requires_geometry(monkeypatch):
    from engine.python.basketball_engine.adapters import shooter_identity as ident
    q = row("shot")
    ref1 = ref("other-shot", "a")
    identify([q], [ref1], lambda: None)
    assert "shooter_id" not in q
    monkeypatch.setattr(ident, "garment_agrees", lambda a, b: True)
    identify([q], [ref1], lambda: None)
    assert q.pop("shooter_id") == "a"
    q["digest"] = ref1["digest"]
    identify([q], [ref1], lambda: None)
    assert "shooter_id" not in q


def test_distinct_time_and_no_manual_overwrite(tmp_path, monkeypatch):
    q = row("shot", video_id="v", event_time_ms=12_000)
    near = row("neighbor", video_id="v", event_time_ms=13_000)
    identify([q, near], [], lambda: None)
    assert "group_key" not in q and "group_key" not in near
    monkeypatch.setenv("BHE_SHOOTER_MODEL_DIR", str(tmp_path))
    kwargs = dict(videos=[], candidates=[{"id": "shot", "source": "manual"}],
                  references=[], output_dir=tmp_path, progress=None, cancel_check=lambda: False)
    assert vision.group_shooters(**kwargs) == []
    kwargs["candidates"] = [{"id": "shot", "video_id": "lost", "event_time_ms": 1000}]
    with pytest.raises(ProtocolError, match="prepare_shooter_models") as e:
        vision.group_shooters(**kwargs)
    assert e.value.code == "SHOOTER_MODELS_UNAVAILABLE"
    monkeypatch.setattr(vision, "_sessions", lambda: (None, None))
    with pytest.raises(ProtocolError, match="原视频"):
        vision.group_shooters(**kwargs)
    with pytest.raises(vision.PipelineCancelled):
        vision.group_shooters(**dict(kwargs, cancel_check=lambda: True))


def test_detector_coordinates_class_mapping_and_block_veto():
    class Detector:
        def run(self, outputs, feed):
            assert feed["orig_target_sizes"].tolist() == [[320, 180]]
            assert feed["images"].shape == (1, 3, 640, 640)
            np.testing.assert_allclose(feed["images"][0, :, 0, 0], [1, 0, 0])
            return (np.array([[6, 6, 7, 8, 1]]),
                    np.array([[[10, 30, 60, 130], [11, 31, 60, 130], [80, 30, 150, 130],
                               [80, 30, 150, 130], [25, 22, 35, 32]]]), np.array([[.9, .8, .8, .9, .8]]))
    frame = np.zeros((180, 320, 3), np.uint8)
    frame[..., 2] = 255
    (best,) = vision._observations(Detector(), frame, 500, [])
    assert best["box"] == (10, 30, 60, 130) and best["near"]
    assert best["crop"].shape == (100, 50, 3)


def test_partial_source_and_real_crop(tmp_path, monkeypatch):
    monkeypatch.setattr(vision, "_sessions", lambda: (None, None))
    class Capture:
        def isOpened(self):
            return True
        def get(self, _):
            return 30
        def release(self):
            pass
    monkeypatch.setattr(cv2, "VideoCapture", lambda p: Capture())
    monkeypatch.setattr(vision, "_locate", lambda *args: {
        "box": (10, 2, 30, 52), "ms": 800, "crop": np.full((50, 20, 3), 100, np.uint8)})
    monkeypatch.setattr(vision, "describe", lambda *args: None)
    events = []
    value = vision.group_shooters(videos=[{"id": "v1", "source_path": "ok"}],
        candidates=[{"id": "../outside", "video_id": "v1", "event_time_ms": 1350},
                    {"id": "lost", "video_id": "missing", "event_time_ms": 400}],
        references=[], output_dir=tmp_path, progress=lambda *args: events.append(args), cancel_check=None)
    assert value["failed_sources"] == ["missing"]
    item, lost = value["results"]
    assert item["bbox_xyxy"] == [10, 2, 30, 52] and item["frame_time_ms"] == 800
    assert cv2.imread(item["preview_path"]).shape == (50, 20, 3)
    assert str(tmp_path) in item["preview_path"] and ".." not in item["preview_path"]
    assert lost == {"candidate_id": "lost"} and events == [(1, 2), (2, 2)]


@pytest.mark.parametrize("other_class", [4, 8])
def test_overlapping_player_crop_can_be_grouped(tmp_path, monkeypatch, other_class):
    class Detector:
        def run(self, _outputs, _feed):
            return (np.array([[6, 6, other_class]]),
                    np.array([[[10, 30, 60, 130], [11, 31, 60, 130], [36, 35, 85, 135]]]),
                    np.array([[.9, .8, .9]]))

    (best,) = vision._observations(Detector(), np.zeros((180, 320, 3), np.uint8), 500, [])

    class Capture:
        def isOpened(self):
            return True

        def get(self, _):
            return 30

        def release(self):
            pass

    monkeypatch.setattr(cv2, "VideoCapture", lambda _: Capture())
    monkeypatch.setattr(vision, "_sessions", lambda: (None, None))
    def locate(_cap, _fps, candidate, _detector, _cancel):
        if candidate["id"] == "shot":
            return best
        return {**best, "crop": np.full_like(best["crop"], 150)}

    monkeypatch.setattr(vision, "_locate", locate)
    monkeypatch.setattr(vision, "describe", lambda *_: feature())
    first, second = vision.group_shooters(
        videos=[{"id": "v", "source_path": "test"}],
        candidates=[{"id": "shot", "video_id": "v", "event_time_ms": 1500},
                    {"id": "later", "video_id": "v", "event_time_ms": 6000}],
        references=[], output_dir=tmp_path, progress=None, cancel_check=None,
    )
    assert first["group_key"] == second["group_key"]
    assert all(cv2.imread(row["preview_path"]) is not None and "appearance" in row
               for row in (first, second))


def test_reciprocal_unambiguous_pair_and_competing_candidate():
    # A reliable isolated pair just below the original seed threshold.
    data = [row("a"), row("b", 46)]
    identify(data, [], lambda: None)
    assert data[0]["group_key"] == data[1]["group_key"]
    # The middle appearance has two indistinguishable, incompatible explanations.
    data = [row("a"), row("b", 46), row("c", 92)]
    identify(data, [], lambda: None)
    assert all("group_key" not in item for item in data)


def test_two_independent_members_can_recover_a_singleton_without_chaining(monkeypatch):
    from engine.python.basketball_engine.adapters import shooter_identity as ident

    pairs = {("a", "b"): .88, ("a", "c"): .68, ("b", "c"): .685,
             ("b", "d"): .61, ("c", "d"): .60}
    monkeypatch.setattr(ident, "affinity", lambda a, b: pairs.get(tuple(sorted((a, b))), -1.))
    def run(keys):
        rows = [dict(candidate_id=key, feature=key) for key in keys]
        identify(rows, [], lambda: None)
        return {r["candidate_id"]: r.get("group_key") for r in rows}

    result = run("abcd")
    assert result == run("dcba")
    assert result["a"] == result["b"] == result["c"] and result["c"] is not None
    assert result["d"] is None
    # A separate strong explanation for the singleton vetoes the weak group match.
    pairs["c", "e"] = .67
    assert run("abce")["c"] is None


def test_recovered_shots_cannot_bridge_incompatible_members(monkeypatch):
    from engine.python.basketball_engine.adapters import shooter_identity as ident

    # Both proposals have the same strong seed. They contradict one another.
    similarities = {("a", "b"): .90, ("a", "c"): .67, ("b", "c"): .67,
                    ("a", "d"): .64, ("b", "d"): .64}
    monkeypatch.setattr(ident, "affinity", lambda a, b: similarities.get(tuple(sorted((a, b))), -1.))
    rows = [dict(candidate_id=key, feature=key) for key in "dcba"]
    identify(rows, [], lambda: None)
    missing, first, second, third = rows
    assert "group_key" not in missing
    assert first["group_key"] == second["group_key"] == third["group_key"]
