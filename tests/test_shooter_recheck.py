import pytest

from engine.python.basketball_engine.protocol import ProtocolError
from tests.test_export_job_validation import setup_export


@pytest.fixture
def game(tmp_path, monkeypatch):
    monkeypatch.setenv("BHE_PROJECTS_ROOT", str(tmp_path))
    engine, store, _, payload = setup_export(tmp_path)

    def call(method, **kw):
        return engine.handle(method, {"project_root": payload["project_root"], **kw})

    (old,) = store.list_candidates()
    state = call("edit_shooters", op="assign", candidate_ids=[old["id"]], name="Alex")
    sid = state["groups"][0]["id"]
    yield call, store, old, sid
    engine.shutdown()


def test_recheck_exposes_previous_identity_without_exporting_it(game):
    call, store, old, sid = game
    moved = dict(old, id="regenerated", event_time_ms=old["event_time_ms"] + 60)
    store.replace_candidates(old["video_id"], [moved])
    state = call("list_shooters")
    assert not state["groups"] and not state["rosters"]
    (assignment,) = state["assignments"]
    assert assignment["needs_recheck"] and assignment["shooter_id"] is None
    assert (assignment["previous_shooter_id"], assignment["previous_shooter_name"]) == (sid, "Alex")
    assert call("preview_shooter_export")["candidate_count"] == 0
    state = call("edit_shooters", op="assign", candidate_ids=["regenerated"], shooter_id=sid)
    assert state["groups"][0]["id"] == sid and not state["assignments"][0]["needs_recheck"]
    assert call("preview_shooter_export", player_ids=[sid])["candidate_count"] == 1
    assert call("edit_shooters", op="undo")["assignments"] == [assignment]
    assert call("preview_shooter_export")["candidate_count"] == 0
    typed = call("edit_shooters", op="assign", candidate_ids=["regenerated"], name="Alex")
    assert typed["groups"][0]["id"] == sid


def test_restore_orphan_explicitly_preserves_identity_and_undo(game):
    call, store, old, sid = game
    store.replace_candidates(old["video_id"], [])
    (orphan,) = call("list_shooters")["orphans"]
    assert orphan["previous_shooter_name"] == "Alex" and orphan["shooter_id"] == sid
    store.replace_candidates(old["video_id"], [dict(old, id="replacement")])
    request = {"op": "restore_orphan", "orphan_id": orphan["id"], "candidate_id": "replacement"}
    second = store.link_video({**store.video(old["video_id"]), "id": "second_video"})
    store.replace_candidates(second["id"], [{**old, "id": "other_clip", "video_id": second["id"]}])
    with pytest.raises(ProtocolError):
        call("edit_shooters", **{**request, "candidate_id": "other_clip"})
    call("edit_shooters", op="assign", candidate_ids=["replacement"], shooter_id=None)
    with pytest.raises(ProtocolError):
        call("edit_shooters", **request)
    call("edit_shooters", op="undo")
    call("review_candidate", candidate_id="replacement", status="excluded")
    with pytest.raises(ProtocolError):
        call("edit_shooters", **request)
    call("review_candidate", candidate_id="replacement", status="goal")
    state = call("edit_shooters", **request)
    assert not state["orphans"] and state["groups"][0]["id"] == sid
    assert call("preview_shooter_export", player_ids=[sid])["candidate_count"] == 1
    state = call("edit_shooters", op="undo")
    assert state["orphans"] == [orphan] and state["assignments"][0]["shooter_id"] is None
    assert call("preview_shooter_export")["candidate_count"] == 0
