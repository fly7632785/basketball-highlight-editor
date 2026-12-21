from pathlib import Path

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


def test_single_reference_requires_cluster_centroid_claim():
    # One-shot single clip is not auto-claimed from a single reference (avoids 1-to-1 false claims).
    q = row("shot")
    ref1 = ref("other-shot", "a", video_id="v", event_time_ms=1000)
    identify([q], [ref1], lambda: None)
    assert "shooter_id" not in q

    # A multi-clip cluster whose centroid strongly matches (>=0.80, margin>=0.15) is second-pass claimed.
    c1 = row("shot1", 2, video_id="v", event_time_ms=10_000)
    c2 = row("shot2", 6, video_id="v", event_time_ms=20_000)
    rival_ref = ref("rival-shot", "b", 85, video_id="v", event_time_ms=2000)
    identify([c1, c2], [ref1, rival_ref], lambda: None)
    assert c1["shooter_id"] == "a" and c2["shooter_id"] == "a"
    assert "group_key" not in c1 and "group_key" not in c2

    # Identical digest cannot self-claim.
    dup1 = row("dup1", 0, video_id="v", event_time_ms=10_000, digest=ref1["digest"])
    dup2 = row("dup2", 2, video_id="v", event_time_ms=20_000, digest=ref1["digest"])
    identify([dup1, dup2], [ref1], lambda: None)
    assert "shooter_id" not in dup1 and "shooter_id" not in dup2


def test_soft_hsv_penalty_preserves_lighting_shift_but_rejects_different_clothes():
    from engine.python.basketball_engine.adapters.shooter_identity import affinity

    same_lit = (np.array([1.0, 0.0]), [np.array([1.0, 0.0]), np.array([1.0, 0.0])])
    # Slight backlight shift below 0.64 on upper garment (dot=0.55) previously hard-vetoed to -1.0.
    backlight = (np.array([0.99, 0.141]), [np.array([0.55, 0.835]), np.array([0.85, 0.527])])
    backlight = (backlight[0] / np.linalg.norm(backlight[0]), backlight[1])
    score_soft = affinity(same_lit, backlight)
    assert score_soft > 0.90

    # Completely different upper and lower clothing still incurs a heavy continuous penalty (<0.60).
    diff_clothes = (np.array([1.0, 0.0]), [np.array([0.0, 1.0]), np.array([0.0, 1.0])])
    assert affinity(same_lit, diff_clothes) < 0.60


def test_two_stage_centroid_merge_and_group_suggestions():
    from engine.python.basketball_engine.adapters.shooter_identity import suggest_group_merges

    # Two 2-clip fragments of the same player (centroids cos ~0.77, cross avg ~0.62) merge cleanly.
    frag = [
        row("a1", 0, video_id="v", event_time_ms=10_000),
        row("a2", 5, video_id="v", event_time_ms=20_000),
        row("b1", 40, video_id="v", event_time_ms=30_000),
        row("b2", 44, video_id="v", event_time_ms=40_000),
        row("x1", 150, video_id="v", event_time_ms=50_000),
        row("x2", 154, video_id="v", event_time_ms=60_000),
    ]
    identify(frag, [], lambda: None)
    assert frag[0]["group_key"] == frag[1]["group_key"] == frag[2]["group_key"] == frag[3]["group_key"]
    assert frag[4]["group_key"] == frag[5]["group_key"] != frag[0]["group_key"]

    # Medium-confidence anonymous groups emit fixed-schema group_suggestions sorted by score descending.
    v = lambda deg: np.array([np.cos(np.deg2rad(deg)), np.sin(np.deg2rad(deg))], dtype=np.float32)
    suggestions = suggest_group_merges(
        anon_groups={
            "anon_high": {"vectors": [v(40), v(44)], "clip_count": 3},
            "anon_mid": {"vectors": [v(50), v(54)], "clip_count": 2},
            "anon_low": {"vectors": [v(120), v(122)], "clip_count": 2},
        },
        named_prototypes={
            "p_alex": {"name": "Alex", "vectors": [v(0)]},
            "p_ben": {"name": "Ben", "vectors": [v(180)]},
        },
    )
    assert [s["source_group_id"] for s in suggestions] == ["anon_high", "anon_mid"]
    assert set(suggestions[0].keys()) == {
        "source_group_id", "target_shooter_id", "target_name", "score", "margin", "clip_count",
    }
    assert suggestions[0]["target_shooter_id"] == "p_alex"
    assert suggestions[0]["target_name"] == "Alex"
    assert suggestions[0]["clip_count"] == 3
    assert 0.55 <= suggestions[0]["score"] < 0.80
    assert suggestions[0]["score"] > suggestions[1]["score"]


def test_device_resolution_priority_and_safe_session_fallback(tmp_path, monkeypatch):
    # Priority: CUDA > CoreML (arm64) > CPU; auto must never select DML.
    dev, prov = vision.resolve_shooter_device(
        vision.DETECTOR_MODEL, "auto", ["CPUExecutionProvider", "CoreMLExecutionProvider", "DmlExecutionProvider", "CUDAExecutionProvider"],
    )
    assert dev == "cuda" and prov[0] == "CUDAExecutionProvider"

    # When only DML and CPU are available, auto falls back to CPU for both models.
    for model_name in (vision.DETECTOR_MODEL, vision.ENCODER_MODEL):
        dev, prov = vision.resolve_shooter_device(
            model_name, "auto", ["DmlExecutionProvider", "CPUExecutionProvider"],
        )
        assert dev == "cpu" and prov == ["CPUExecutionProvider"]

    monkeypatch.setattr(vision, "_coreml_auto_allowed", lambda: True)
    dev, prov = vision.resolve_shooter_device(
        vision.DETECTOR_MODEL, "auto", ["CPUExecutionProvider", "CoreMLExecutionProvider", "DmlExecutionProvider"],
    )
    assert dev == "coreml" and isinstance(prov[0], tuple)
    assert prov[0][0] == "CoreMLExecutionProvider" and prov[0][1]["ModelFormat"] == "NeuralNetwork"

    dev_r, prov_r = vision.resolve_shooter_device(
        vision.ENCODER_MODEL, "auto", ["CPUExecutionProvider", "CoreMLExecutionProvider"],
    )
    assert dev_r == "coreml" and isinstance(prov_r[0], tuple)
    assert prov_r[0][1]["ModelFormat"] == "MLProgram"

    # Explicit DML override remains available for debugging via arg or env var.
    dev_d, prov_d = vision.resolve_shooter_device(
        vision.DETECTOR_MODEL, "dml", ["DmlExecutionProvider", "CPUExecutionProvider"],
    )
    assert dev_d == "dml" and prov_d == ["DmlExecutionProvider", "CPUExecutionProvider"]
    monkeypatch.setenv("BHE_SHOOTER_DEVICE", "dml")
    dev_env, prov_env = vision.resolve_shooter_device(
        vision.ENCODER_MODEL, None, ["DmlExecutionProvider", "CPUExecutionProvider"],
    )
    assert dev_env == "dml" and prov_env == ["DmlExecutionProvider", "CPUExecutionProvider"]
    monkeypatch.delenv("BHE_SHOOTER_DEVICE", raising=False)

    # Explicit CPU override
    dev_c, prov_c = vision.resolve_shooter_device(
        vision.DETECTOR_MODEL, "cpu", ["CUDAExecutionProvider", "CPUExecutionProvider"],
    )
    assert dev_c == "cpu" and prov_c == ["CPUExecutionProvider"]

    # Runtime NaN / exception fallback to CPU in _SafeSession
    import onnxruntime as ort

    class FakeSession:
        def __init__(self, path, sess_options=None, providers=None):
            self._providers = ["DmlExecutionProvider"] if providers and providers[0] == "DmlExecutionProvider" else ["CPUExecutionProvider"]

        def get_providers(self):
            return list(self._providers)

        def run(self, output_names, input_feed):
            if self._providers[0] == "DmlExecutionProvider":
                return [np.array([[np.nan] * 256], dtype=np.float32)]
            return [np.ones((1, 256), dtype=np.float32)]

    monkeypatch.setattr(ort, "get_available_providers", lambda: ["DmlExecutionProvider", "CPUExecutionProvider"])
    monkeypatch.setattr(ort, "InferenceSession", FakeSession)
    safe_auto = vision._SafeSession(vision.DETECTOR_MODEL, tmp_path / "dummy.onnx", requested="auto", cpu_threads=4)
    assert safe_auto.device == "cpu" and safe_auto.provider == "CPUExecutionProvider"

    safe = vision._SafeSession(vision.ENCODER_MODEL, tmp_path / "dummy.onnx", requested="dml", cpu_threads=4)
    assert safe.device == "dml" and safe.provider == "DmlExecutionProvider"
    out = safe.run(["reid_embedding"], {"data": np.zeros((1, 3, 256, 128), dtype=np.float32)})
    assert safe.device == "cpu" and safe.provider == "CPUExecutionProvider"
    assert safe.fallback_reason and "non_finite" in safe.fallback_reason
    assert np.all(np.isfinite(out[0]))


def test_incremental_cache_reuse_skips_detector_and_encoder(tmp_path, monkeypatch):
    # Create a valid preview image and cached 256-dim unit vector
    cached_img = tmp_path / "prev.jpg"
    crop = np.full((80, 40, 3), 120, dtype=np.uint8)
    ok, jpg = cv2.imencode(".jpg", crop)
    assert ok
    cached_img.write_bytes(jpg.tobytes())
    vec = np.zeros(256, dtype=np.float32)
    vec[0] = 1.0

    called_sessions = {"count": 0}
    def fail_if_called():
        called_sessions["count"] += 1
        raise AssertionError("should not load ONNX sessions when 100% cached and no refs")

    monkeypatch.setattr(vision, "_sessions", fail_if_called)
    out_dir = tmp_path / "run_out"
    meta = vision.group_shooters(
        videos=[{"id": "v1", "source_path": "unused.mp4"}],
        candidates=[{"id": "c1", "video_id": "v1", "event_time_ms": 5000}],
        references=[],
        output_dir=out_dir,
        progress=None,
        cancel_check=None,
        cached={"c1": {"preview_path": str(cached_img), "vector": vec.tobytes(), "evidence": {"bbox_xyxy": [1, 2, 3, 4], "frame_time_ms": 4800}}},
        return_meta=True,
    )
    assert called_sessions["count"] == 0
    assert meta["shooter_device"] == "cached"
    assert meta["reused_count"] == 1 and meta["inferred_count"] == 0
    (item,) = meta["results"]
    assert item["candidate_id"] == "c1"
    assert item["bbox_xyxy"] == [1, 2, 3, 4] and item["frame_time_ms"] == 4800
    assert Path(item["preview_path"]).is_relative_to(out_dir)
    assert len(item["appearance"]) == 256 and item["appearance"][0] == pytest.approx(1.0)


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
    with pytest.raises(ProtocolError, match="缺少投篮人识别组件") as e:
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
