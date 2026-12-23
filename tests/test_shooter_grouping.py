import json
import multiprocessing
import threading
import time
from pathlib import Path

import pytest

from engine.python.basketball_engine.protocol import ProtocolError
from engine.python.basketball_engine.service import EngineService
from tests.test_export_by_player import _duration
from tests.test_export_job_validation import wait_job

pytest_plugins = ("tests.test_export_by_player",)


@pytest.fixture
def project(tagged_project, tmp_path, monkeypatch):
    monkeypatch.setenv("BHE_PROJECTS_ROOT", str(tmp_path / "library"))
    service, store, root, ffprobe, _ = tagged_project

    def call(command, **payload):
        return service.handle(command, {"project_root": str(root), **payload})

    yield call, service, store, ffprobe
    service.shutdown()


def pick_roster(call):
    state = call("edit_shooters", op="select_roster", roster_name="Wednesday", members=["Alex", "Ben"])
    (roster,) = state["rosters"]
    return [member["id"] for member in roster["members"]]


def test_old_project_and_real_export(project, tmp_path):
    call, _, store, ffprobe = project
    before = store.list_candidates()
    assert all(a["shooter_id"] is None for a in call("list_shooters")["assignments"])
    alex, ben = pick_roster(call)
    call("edit_shooters", op="assign", shooter_id=alex, candidate_ids=["c1000", "c5000"])
    call("edit_shooters", op="assign", shooter_id=ben, candidate_ids=["c3000"])
    assert store.list_candidates() == before
    call("edit_shooters", op="assign", shooter_id=None, candidate_ids=["c1000"])
    payload = {"mode": "merge_by_player", "player_scope": "shooter", "output_dir": str(tmp_path / "out")}
    preview = call("preview_shooter_export", **payload)
    assert [row["id"] for row in preview["candidates"]] == ["c3000", "c5000"]
    assert not call("edit_shooters", op="undo")["can_undo"]
    job = call("start_export", **payload, resumable=True)["job"]
    assert wait_job(store, job["id"], timeout=30)["state"] == "completed"
    assert _duration(ffprobe, tmp_path / "out/Alex.mp4") == pytest.approx(2, abs=0.3)
    assert _duration(ffprobe, tmp_path / "out/Ben.mp4") == pytest.approx(1, abs=0.3)
    call("edit_shooters", op="rename", shooter_id=alex, name="Captain")
    (saved,) = store.list_exports(store.project()["id"])
    assert saved["metadata"]["shooters"] == [
        {"id": alex, "name": "Alex", "candidate_ids": ["c1000", "c5000"]},
        {"id": ben, "name": "Ben", "candidate_ids": ["c3000"]},
    ]


def owners(state):
    return {a["candidate_id"]: (a["shooter_id"], a["source"]) for a in state["assignments"]}


def test_created_groups_persist_only_in_the_current_game(project, tmp_path):
    call, service, _, _ = project
    pick_roster(call)
    roster = call("list_shooters")["rosters"]
    other_root = tmp_path / "other"
    service.handle("create_project", {"name": "other", "root_path": str(other_root)})
    other_payload = {"project_root": str(other_root)}
    other_before = service.handle("list_shooters", other_payload)
    empty = call("edit_shooters", op="create_group", name="Alex", candidate_ids=[])["groups"][0]
    assert empty["candidate_ids"] == []
    assert empty["id"] not in [m["id"] for m in roster[0]["members"]]
    state = call("edit_shooters", op="create_group", name="New group 2", candidate_ids=["c1000", "c3000"])
    filled = state["groups"][-1]
    assert filled["name"] == "New group 2"
    assert set(filled["candidate_ids"]) == {"c1000", "c3000"}
    assert state["rosters"] == roster
    assert service.handle("list_shooters", other_payload) == other_before
    assert call("list_shooters")["groups"] == [empty, filled]
    restored = call("edit_shooters", op="undo")
    assert restored["groups"] == [empty]
    assert owners(restored)["c1000"][0] is None
    assert call("edit_shooters", op="remove_group", shooter_id=empty["id"])["groups"] == []
    assert call("edit_shooters", op="undo")["groups"] == [empty]


def test_copied_project_shot_paths(project, tmp_path):
    call, _, store, _ = project
    call("list_shooters")
    relative = Path("artifacts/shooter/runs/job_copy/c1000.jpg")
    image = store.root / relative
    image.parent.mkdir(parents=True)
    image.write_bytes(b"original shot")
    with store.connect() as db:
        db.executemany(
            "INSERT INTO shooter_auto(candidate_id, preview, evidence) VALUES (?, ?, ?)",
            [
                ("c1000", str(relative).replace("/", "\\"), json.dumps({"multiple_people": True})),
                ("c3000", "artifacts/shooter/runs/job_copy/missing.jpg", None),
                ("c5000", None, None),
            ],
        )
    rows = {a["candidate_id"]: a for a in call("list_shooters")["assignments"]}
    assert rows["c1000"]["preview_path"] == str(image)
    assert "preview_missing" not in rows["c1000"]
    assert rows["c3000"]["preview_path"] is None and rows["c3000"]["preview_missing"]
    assert rows["c5000"]["preview_path"] is None and "preview_missing" not in rows["c5000"]

    alex, _ = pick_roster(call)
    saved = call("edit_shooters", op="assign", shooter_id=alex, candidate_ids=["c1000"],
                 reference_candidate_id="c1000")
    member = saved["rosters"][0]["members"][0]
    assert Path(member["reference_path"]).read_bytes() == image.read_bytes()

    elsewhere = tmp_path / "elsewhere.jpg"
    elsewhere.write_bytes(b"outside the project")
    with store.connect() as db:
        db.execute("UPDATE shooter_auto SET preview=? WHERE candidate_id='c1000'", (str(elsewhere),))
    row = next(a for a in call("list_shooters")["assignments"] if a["candidate_id"] == "c1000")
    assert row["preview_path"] is None and row["preview_missing"]


def fake_adapter(**kwargs):
    """Exercise the engine-adapter boundary without depending on a detector."""
    result = []
    for index, c in enumerate(kwargs["candidates"], 1):
        kwargs["progress"](index, len(kwargs["candidates"]))
        image = kwargs["output_dir"] / (c["id"] + ".jpg")
        image.write_bytes(b"fixture crop " + c["id"].encode())
        if c["id"] == "c1000" and kwargs["references"]:
            identity = {"shooter_id": kwargs["references"][0]["shooter_id"]}
        elif c["id"] in ("c1000", "c3000", "c5000"):
            identity = {"group_key": "cluster"}
        else:
            identity = {}
        result.append({"candidate_id": c["id"], "preview_path": str(image), **identity})
    return result


def group(call, store, *, scope="all_eligible"):
    job = call("start_shooter_grouping", scope=scope)["job"]
    final = wait_job(store, job["id"])
    assert final["state"] == "completed", final
    return call("list_shooters")


@pytest.mark.parametrize("legacy_overlap", [False, True])
def test_feedback_uses_confirmed_crops_and_preserves_manual_assignments(project, monkeypatch, legacy_overlap):
    from engine.python.basketball_engine import shooter_jobs

    call, _, store, _ = project
    alex, ben = pick_roster(call)

    def adapter(**kwargs):
        results = fake_adapter(**kwargs)
        for row in results:
            if row["candidate_id"] in ("c1000", "c3000", "c5000"):
                row.pop("group_key", None)
                row["appearance"] = [1.] + [0.] * 255
        return results

    def assignment(state, cid):
        return next(a for a in state["assignments"] if a["candidate_id"] == cid)

    monkeypatch.setattr(shooter_jobs, "run_adapter", adapter)
    initial = group(call, store)
    if legacy_overlap:
        with store.connect() as db:
            db.execute("UPDATE shooter_auto SET evidence=? WHERE candidate_id IN ('c1000', 'c5000')",
                       (json.dumps({"multiple_people": True}),))
    assert assignment(initial, "c5000").get("suggestions", []) == []
    confirmed = call("edit_shooters", op="assign", shooter_id=alex, candidate_ids=["c1000"])
    proposed = assignment(confirmed, "c5000")
    assert [p["name"] for p in proposed["suggestions"]] == ["Alex"]
    assert proposed["suggestions"][0]["similarity"] == pytest.approx(1.)
    assert proposed["shooter_id"] is None and "appearance" not in proposed
    assert assignment(confirmed, "c3000").get("suggestions", []) == []
    rejected = call("edit_shooters", op="reject_reference", candidate_id="c1000", rejected=True)
    assert assignment(rejected, "c1000")["reference_rejected"]
    assert assignment(rejected, "c5000").get("suggestions", []) == []
    restored = call("edit_shooters", op="undo")
    assert assignment(restored, "c5000")["suggestions"] == proposed["suggestions"]
    manual = call("edit_shooters", op="assign", shooter_id=ben, candidate_ids=["c5000"])
    assert assignment(manual, "c5000")["shooter_id"] == ben
    assert assignment(manual, "c5000").get("suggestions", []) == []


def _group_in_other_process(root, messages, release):
    from engine.python.basketball_engine import shooter_jobs

    service = EngineService()

    def adapter(**kwargs):
        kwargs["progress"](1, len(kwargs["candidates"]))
        messages.send("recognizing")
        while not release.is_file():
            time.sleep(0.02)
            if kwargs["cancel_check"]():
                break
        return []

    shooter_jobs.run_adapter = adapter
    try:
        job = service.start_shooter_grouping({"project_root": root, "scope": "all_eligible"})["job"]
        messages.send(job["id"])
        messages.recv()
    finally:
        release.touch()
        service.shutdown()


@pytest.mark.parametrize("stop", ["complete", "cancel", "kill"])
def test_second_engine_preserves_live_owner_and_recovers_after_exit(project, monkeypatch, stop):
    from engine.python.basketball_engine import shooter_jobs

    call, _, store, _ = project
    context = multiprocessing.get_context("spawn")
    pipe, child = context.Pipe()
    release = store.root / "finish-test-inference"
    owner = context.Process(target=_group_in_other_process, args=(str(store.root), child, release))
    owner.start()
    child.close()
    try:
        assert pipe.poll(15)
        messages = [pipe.recv()]
        assert pipe.poll(15)
        messages.append(pipe.recv())
        (jid,) = [value for value in messages if value != "recognizing"]
        for _ in range(2):
            call("open_project")
            assert call("get_job", job_id=jid)["job"]["state"] == "running"
        (active,) = call("get_active_jobs", job_type="shooter_grouping")["jobs"]
        assert active["id"] == jid and not active["recoverable"]
        run_dir = store.root / "artifacts/shooter/runs" / jid
        assert run_dir.is_dir()
        for command in ("start_export", "start_shooter_grouping"):
            with pytest.raises(ProtocolError) as busy:
                call(command)
            assert busy.value.code == "JOB_ALREADY_RUNNING"
        # A submitter that passed its earlier preflight must also lose at commit.
        with pytest.raises(ProtocolError, match="重型任务"):
            store.create_job(active["project_id"], None, "export")
        if stop == "kill":
            owner.kill()
            owner.join(10)
            assert (
                call("get_latest_job", job_type="shooter_grouping")["job"]["error_code"]
                == "SHOOTER_INTERRUPTED"
            )
            assert not run_dir.exists()
        elif stop == "cancel":
            call("cancel_job", job_id=jid)
            assert wait_job(store, jid)["state"] == "cancelled"
        else:
            release.touch()
            assert wait_job(store, jid)["state"] == "completed"
            call("open_project")
            assert run_dir.is_dir()
    finally:
        release.touch()
        if owner.is_alive():
            pipe.send("exit")
        owner.join(10)
        if owner.is_alive():
            owner.kill()
            owner.join()
        pipe.close()
    monkeypatch.setattr(shooter_jobs, "run_adapter", fake_adapter)
    group(call, store)


def test_two_projects_reuse_only_consented_references(project, monkeypatch, tmp_path):
    from engine.python.basketball_engine import shooter_jobs
    from engine.python.basketball_engine.storage import ProjectStore

    call, service, store, _ = project
    monkeypatch.setattr(shooter_jobs, "run_adapter", fake_adapter)
    alex, ben = pick_roster(call)
    initial = group(call, store)
    (anonymous,) = initial["groups"]
    assert anonymous["anonymous"] and len(anonymous["candidate_ids"]) == 3
    assert call("preview_shooter_export", player_ids=[anonymous["id"]])["candidate_count"] == 3
    linked = call("edit_shooters", op="assign", group_id=anonymous["id"], shooter_id=alex)
    assert linked["rosters"][0]["members"][0]["reference_path"] is None
    for cid in ("c1000", "c3000"):
        linked = call("edit_shooters", op="save_reference", candidate_id=cid)
    assert Path(linked["rosters"][0]["members"][0]["reference_path"]).is_file()
    second_root = tmp_path / "second"
    service.handle("create_project", {"name": "second", "root_path": str(second_root)})
    second = ProjectStore(second_root)
    second_video = second.link_video(store.list_videos()[0])
    second.replace_candidates(second_video["id"], store.list_candidates())

    def other(cmd, **kw):
        return service.handle(cmd, {"project_root": str(second_root), **kw})

    assert other("list_shooters")["roster_id"] is None
    other("edit_shooters", op="select_roster", roster_id=linked["roster_id"])
    assert other("list_shooters")["roster_id"] == linked["roster_id"]
    named = group(other, second)
    assert owners(named)["c1000"] == (alex, "auto")
    assert other("preview_shooter_export", player_ids=[alex])["candidate_count"] == 1
    call("review_candidate", candidate_id="c5000", status="excluded")
    before = call("edit_shooters", op="rename", shooter_id=alex, name="Captain")
    assert any(m["id"] == alex and m["name"] == "Captain" for m in before["rosters"][0]["members"])
    assert owners(before)["c5000"][0] == alex
    other_before = other("list_shooters")
    removed = call("edit_shooters", op="remove_group", shooter_id=alex)
    assert all(g["id"] != alex for g in removed["groups"])
    assert all(owner is None for owner, _ in owners(removed).values())
    assert owners(call("list_shooters")) == owners(removed)
    assert removed["rosters"] == before["rosters"]
    assert other("list_shooters") == other_before
    restored = call("edit_shooters", op="undo")
    assert restored["assignments"] == before["assignments"]
    assert restored["groups"] == before["groups"]
    call("edit_shooters", op="assign", candidate_ids=["c3000"], shooter_id=ben)
    # Withdrawing one source retains the independent one.
    assert owners(group(other, second))["c1000"] == (alex, "auto")
    call("edit_shooters", op="assign", candidate_ids=["c1000"], shooter_id=None)
    assert owners(group(other, second))["c1000"][0] != alex
    restored = call("edit_shooters", op="undo")
    assert owners(restored)["c1000"] == (alex, "manual")
    assert owners(group(other, second))["c1000"] == (alex, "auto")
    other("edit_shooters", op="rename", shooter_id=alex, name="Renamed")
    assert call("preview_shooter_export", player_ids=[alex])["candidates"][0]["player_name"] == "Renamed"
    assert owners(group(call, store))["c3000"] == (ben, "manual")
    # Relaunch with the same on-disk project and fresh service.
    reopened = EngineService().handle("list_shooters", {"project_root": str(store.root)})
    assert owners(reopened) == owners(call("list_shooters"))


def test_cancel_failure_and_concurrent_manual_edits(project, monkeypatch):
    from engine.python.basketball_engine import shooter_jobs

    call, _, store, _ = project
    alex, _ = pick_roster(call)
    monkeypatch.setattr(shooter_jobs, "run_adapter", fake_adapter)
    before = group(call, store)
    entered, release = threading.Event(), threading.Event()

    def paused(**kwargs):
        entered.set()
        assert release.wait(5)
        return fake_adapter(**kwargs)

    monkeypatch.setattr(shooter_jobs, "run_adapter", paused)
    jid = call("start_shooter_grouping", scope="all_eligible")["job"]["id"]
    try:
        assert entered.wait(4)
        assert call("get_active_jobs", job_type="shooter_grouping")["jobs"][0]["id"] == jid
        with pytest.raises(ProtocolError) as busy:
            call("start_shooter_grouping", scope="all_eligible")
        assert busy.value.code == "JOB_ALREADY_RUNNING"
        call("edit_shooters", op="assign", candidate_ids=["c1000"], shooter_id=alex)
        call("review_candidate", candidate_id="c3000", status="excluded")
        call("cancel_job", job_id=jid)
    finally:
        release.set()
    assert wait_job(store, jid)["state"] == "cancelled"
    assert (
        call("list_shooters")["assignments"][0]["preview_path"] == before["assignments"][0]["preview_path"]
    )

    def unavailable(**kwargs):
        raise ProtocolError("SHOOTER_MODEL_UNAVAILABLE", "offline model missing")

    monkeypatch.setattr(shooter_jobs, "run_adapter", unavailable)
    failed = wait_job(store, call("start_shooter_grouping", scope="all_eligible")["job"]["id"])
    assert (failed["state"], failed["error_code"]) == ("failed", "SHOOTER_MODEL_UNAVAILABLE")
    video = store.list_videos()[0]
    source = Path(video["source_path"])
    offline = source.with_suffix(".offline")
    source.rename(offline)
    try:
        failed = wait_job(store, call("start_shooter_grouping", scope="all_eligible")["job"]["id"])
        assert failed["error_code"] == "SHOOTER_ALL_SOURCES_FAILED"
        assert json.loads(failed["checkpoint_json"])["failed_sources"] == [video["id"]]
    finally:
        offline.rename(source)
    monkeypatch.setattr(shooter_jobs, "run_adapter", fake_adapter)
    assert owners(group(call, store))["c1000"] == (alex, "manual")
    assert "c3000" not in [r["id"] for r in call("preview_shooter_export", tiers=["excluded"])["candidates"]]
    store.create_job(store.project()["id"], None, "shooter_grouping")
    stale = call("get_latest_job", job_type="shooter_grouping")["job"]
    assert stale["error_code"] == "SHOOTER_INTERRUPTED"


def test_rotation_reanalysis_relink_do_not_reuse_stale_people(project, monkeypatch, tmp_path):
    from engine.python.basketball_engine import shooter_jobs

    call, _, store, _ = project
    alex, _ = pick_roster(call)
    monkeypatch.setattr(shooter_jobs, "run_adapter", fake_adapter)
    group(call, store)
    call(
        "edit_shooters",
        op="assign",
        candidate_ids=["c1000", "c3000"],
        shooter_id=alex,
        reference_candidate_id="c1000",
    )
    video = store.list_videos()[0]
    store.set_video_rotation(video["id"], 90)
    assert owners(call("list_shooters"))["c5000"] == (None, "unknown")
    assert owners(call("list_shooters"))["c1000"] == (alex, "manual")
    rows = store.list_candidates()
    shifted = {**rows[0], "id": "shifted", "event_time_ms": 1050}
    store.replace_candidates(video["id"], [shifted, rows[1]])
    state = call("list_shooters")
    assert owners(state)["c3000"] == (alex, "manual")
    assert state["assignments"][0]["needs_recheck"]
    assert call("preview_shooter_export")["candidate_count"] == 1
    assert not state["rosters"][0]["members"][0]["reference_path"]
    other = tmp_path / "new_source"
    other.write_bytes(b"other footage")
    store.relink_video(video["id"], {**video, "source_path": str(other), "source_fingerprint": "changed"})
    state = call("list_shooters")
    assert not state["assignments"] and len(state["orphans"]) == 2


@pytest.mark.parametrize("resume", [False, True])
def test_export_retry_uses_current_decisions_resume_uses_frozen_list(project, tmp_path, monkeypatch, resume):
    from engine.python.basketball_engine import service as service_module

    call, _, store, ffprobe = project
    alex, ben = pick_roster(call)
    call("edit_shooters", op="assign", candidate_ids=["c1000"], shooter_id=alex)
    call("edit_shooters", op="assign", candidate_ids=["c3000"], shooter_id=ben)
    real_encode = service_module.export_goal_clips
    attempts = []

    def fail(candidates, *args, **kwargs):
        attempts.append(candidates[0]["id"])
        if (resume and len(attempts) == 2) or (not resume and len(attempts) == 1):
            raise OSError("test interrupted encoding")
        return real_encode(candidates, *args, **kwargs)

    monkeypatch.setattr(service_module, "export_goal_clips", fail)
    out = tmp_path / "recovery"
    jid = call("start_export", player_scope="shooter", resumable=True, output_dir=str(out))["job"]["id"]
    failed = wait_job(store, jid, timeout=30)
    assert failed["state"] == "failed"
    frozen = json.loads(failed["checkpoint_json"])["candidate_snapshot"]
    call("edit_shooters", op="assign", candidate_ids=["c3000"], shooter_id=alex)
    call("edit_shooters", op="rename", shooter_id=alex, name="Captain")
    if resume:
        assert call("resume_export", job_id=jid, revision=0)["job"]["id"] == jid
    else:
        jid = call("retry_export", job_id=jid)["job"]["id"]
    final = wait_job(store, jid, timeout=30)
    assert final["state"] == "completed", final
    active = json.loads(final["checkpoint_json"])["candidate_snapshot"]
    if resume:
        assert active == frozen and sorted(p.name for p in out.glob("*.mp4")) == ["Alex.mp4", "Ben.mp4"]
    else:
        assert {r["shooter_id"] for r in active} == {alex}
        assert _duration(ffprobe, out / "Captain.mp4") == pytest.approx(2, abs=0.3)


def test_publication_rollback_keeps_old_previews_and_job_retryable(project, monkeypatch):
    from engine.python.basketball_engine import shooter_jobs

    call, _, store, _ = project
    monkeypatch.setattr(shooter_jobs, "run_adapter", fake_adapter)
    original = group(call, store)
    first = original["assignments"][0]
    with store.connect() as db:
        db.execute("""CREATE TRIGGER reject_publication BEFORE UPDATE ON jobs
                   WHEN NEW.type='shooter_grouping' AND NEW.state='completed'
                   BEGIN SELECT RAISE(ABORT,'test failed publication'); END""")
    failed = wait_job(store, call("start_shooter_grouping", scope="all_eligible")["job"]["id"])
    assert failed["state"] == "failed"
    assert call("list_shooters") == original
    assert Path(first["preview_path"]).is_file()
    assert not (store.root / "artifacts/shooter/runs" / failed["id"]).exists()
    with store.connect() as db:
        db.execute("DROP TRIGGER reject_publication")
    call("edit_shooters", op="assign", candidate_ids=[first["candidate_id"]], shooter_id=None)
    current = group(call, store)
    assert current["assignments"][0]["preview_path"] == first["preview_path"]
    assert current["assignments"][0]["shooter_id"] is None
    assert owners(call("edit_shooters", op="undo"))[first["candidate_id"]] == (first["shooter_id"], "auto")

def test_shooter_intersection_retry_and_frozen_resume(project, tmp_path, monkeypatch):
    from engine.python.basketball_engine import service as module

    call, _, store, ffprobe = project
    alex, ben = pick_roster(call)
    tag = store.create_player("Corner")["id"]
    for cid in ("c1000", "c3000", "c5000", "c7000"):
        store.set_candidate_players(cid, [tag])
        store.review_candidate(cid, "goal")
    call("edit_shooters", op="assign", shooter_id=alex, candidate_ids=["c1000", "c5000"])
    call("edit_shooters", op="assign", shooter_id=ben, candidate_ids=["c3000"])
    store.set_candidate_players("c5000", [])
    scope = dict(player_scope="shooter", mode="merge_by_player", player_ids=[alex, ben], tiers=["must"], tags=[tag])

    def ids(**overrides):
        return [c["id"] for c in call("preview_shooter_export", **{**scope, **overrides})["candidates"]]

    assert ids() == ["c1000", "c3000"]
    assert ids(player_ids=[ben]) == ["c3000"]
    assert ids(tags=None) == ["c1000", "c3000", "c5000"]
    assert not ids(tags=[]) and not ids(tiers=[]) and not ids(player_ids=[])
    assert not ids(tiers=["suspect"])

    encode = module.export_goal_clips
    failing = {"c1000", "c3000"}

    def fail_once(rows, *args, **kwargs):
        if rows[0]["id"] in failing:
            failing.remove(rows[0]["id"])
            raise OSError("interrupted output")
        return encode(rows, *args, **kwargs)

    monkeypatch.setattr(module, "export_goal_clips", fail_once)
    first = call("start_export", **scope, output_dir=str(tmp_path / "out"), resumable=True)["job"]["id"]
    assert wait_job(store, first, timeout=30)["state"] == "failed"
    store.set_candidate_players("c1000", [])
    store.set_candidate_players("c3000", [])
    with pytest.raises(ProtocolError) as empty:
        call("retry_export", job_id=first)
    assert empty.value.code == "NO_EXPORT_CANDIDATES"
    for cid in ("c1000", "c3000"):
        store.set_candidate_players(cid, [tag])
    retry = call("retry_export", job_id=first)["job"]["id"]
    assert wait_job(store, retry, timeout=30)["state"] == "failed"
    checkpoint = json.loads(store.get_job(retry)["checkpoint_json"])
    for field, value in scope.items():
        if isinstance(value, list):
            assert sorted(checkpoint[field]) == sorted(value)
        else:
            assert checkpoint[field] == value
    store.set_candidate_players("c3000", [])
    store.set_candidate_players("c5000", [tag])
    call("resume_export", job_id=retry, revision=0)
    assert wait_job(store, retry, timeout=30)["state"] == "completed"
    result, = store.list_exports(store.project()["id"])
    assert {g["name"]: g["candidate_ids"] for g in result["metadata"]["shooters"]} == {
        "Alex": ["c1000"], "Ben": ["c3000"],
    }
    for name in ("Alex", "Ben"):
        assert _duration(ffprobe, tmp_path / "out" / f"{name}.mp4") == pytest.approx(1, abs=.3)


def test_remember_group_saves_only_selected_photos_and_preserves_manual_owners(project, tmp_path):
    from engine.python.basketball_engine.storage import ProjectStore

    call, service, store, _ = project
    alex, _ = pick_roster(call)
    call("edit_shooters", op="assign", shooter_id=alex, candidate_ids=["c5000"])
    previews = []
    for cid in ("c1000", "c3000"):
        image = store.root / "artifacts" / "shooter" / "runs" / "job" / f"{cid}.jpg"
        image.parent.mkdir(parents=True, exist_ok=True)
        image.write_bytes(f"clear shot {cid}".encode())
        previews.append((cid, str(image)))
    with store.connect() as db:
        db.executemany(
            "INSERT INTO shooter_auto(candidate_id,preview) VALUES (?,?)", previews
        )
    group = call("edit_shooters", op="create_group", name="Game friend", candidate_ids=["c1000", "c3000"])
    sid = group["created_group_id"]
    saved = call(
        "edit_shooters", op="remember_group", shooter_id=sid, name="Jordan",
        reference_candidate_ids=["c1000", "c3000"],
    )
    member = next(m for m in saved["rosters"][0]["members"] if m["id"] == sid)
    assert member["reference_count"] == 2
    assert len(member["references"]) == 2
    assert next(a for a in saved["assignments"] if a["candidate_id"] == "c5000")["shooter_id"] == alex
    assert next(a for a in saved["assignments"] if a["candidate_id"] == "c5000")["source"] == "manual"

    second_root = tmp_path / "second-roster-project"
    service.handle("create_project", {"name": "second roster", "root_path": str(second_root)})
    other = service.handle("list_shooters", {"project_root": str(second_root)})
    assert other["roster_id"] is None
    other_member = next(m for m in other["rosters"][0]["members"] if m["id"] == sid)
    assert other_member["reference_count"] == 2

    deleted = call(
        "edit_shooters", op="delete_reference", shooter_id=sid,
        project_id=member["references"][0]["project_id"],
        candidate_id=member["references"][0]["candidate_id"],
    )
    assert next(m for m in deleted["rosters"][0]["members"] if m["id"] == sid)["reference_count"] == 1
    remaining = service.handle("list_shooters", {"project_root": str(second_root)})
    assert next(m for m in remaining["rosters"][0]["members"] if m["id"] == sid)["reference_count"] == 1


def test_remember_group_does_not_merge_a_duplicate_name(project):
    call, _, store, _ = project
    pick_roster(call)
    image = store.root / "artifacts" / "shooter" / "runs" / "job" / "c1000.jpg"
    image.parent.mkdir(parents=True, exist_ok=True)
    image.write_bytes(b"clear shot")
    with store.connect() as db:
        db.execute("INSERT INTO shooter_auto(candidate_id,preview) VALUES (?,?)", ("c1000", str(image)))
    group = call("edit_shooters", op="create_group", name="Unknown friend", candidate_ids=["c1000"])
    with pytest.raises(ProtocolError, match="该名单已有同名球友"):
        call(
            "edit_shooters", op="remember_group", shooter_id=group["created_group_id"],
            name="Alex", reference_candidate_ids=["c1000"],
        )
    state = call("list_shooters")
    alex = next(m for m in state["rosters"][0]["members"] if m["name"] == "Alex")
    assert alex["id"] != group["created_group_id"]
    assert alex["reference_count"] == 0


def test_create_roster_imports_named_current_groups_and_rejects_duplicates(project):
    call, _, store, _ = project
    created = call("edit_shooters", op="create_group", name="Alex", candidate_ids=[])
    unnamed = call("edit_shooters", op="create_group", name="Sam", candidate_ids=[])
    with store.connect() as db:
        db.execute("UPDATE shooter_identities SET anonymous=1 WHERE id=?", (unnamed["created_group_id"],))
    state = call("edit_shooters", op="create_roster", name="Wednesday", from_current_named=True)
    roster = next(row for row in state["rosters"] if row["id"] == state["roster_id"])
    assert roster["name"] == "Wednesday"
    assert [person["name"] for person in roster["members"]] == ["Alex"]
    assert created["groups"][0]["id"] in {p["id"] for p in roster["members"]}
    assert unnamed["created_group_id"] not in {p["id"] for p in roster["members"]}
    with pytest.raises(ProtocolError, match="同名名单"):
        call("edit_shooters", op="create_roster", name=" Wednesday ")
    with pytest.raises(ProtocolError, match="名称不能为空"):
        call("edit_shooters", op="create_roster", name="  ")


def test_shooter_grouping_scope_defaults_to_goals_and_filters_low_evidence(project, monkeypatch):
    from engine.python.basketball_engine import shooter_jobs

    call, _, store, _ = project
    # Make c1000 a user-marked goal, c3000 a normal suspect (score=0.8),
    # c5000 a low-evidence suspect (score=0, rim_check.status='unsure'), c7000 excluded.
    with store.connect() as db:
        db.execute(
            "UPDATE candidates SET score=0.0, evidence_json=? WHERE id='c5000'",
            (json.dumps({"rim_check": {"status": "unsure", "reason": "no_crossing"}}),),
        )
    store.review_candidate("c1000", "goal")
    store.review_candidate("c7000", "excluded")

    seen_batches = []
    def spy_adapter(**kwargs):
        seen_batches.append([c["id"] for c in kwargs["candidates"]])
        return fake_adapter(**kwargs)

    monkeypatch.setattr(shooter_jobs, "run_adapter", spy_adapter)

    # Default scope="goals_and_suspect": c1000 (goal) + c3000 (non-low-evidence suspect); skips c5000 & c7000
    job_default = call("start_shooter_grouping")["job"]
    final_default = wait_job(store, job_default["id"])
    assert final_default["state"] == "completed"
    assert json.loads(final_default["checkpoint_json"])["scope"] == "goals_and_suspect"
    assert seen_batches[-1] == ["c1000", "c3000"]

    # Explicit scope="goals": only tier == 'must' (c1000)
    job_goals = call("start_shooter_grouping", scope="goals")["job"]
    assert wait_job(store, job_goals["id"])["state"] == "completed"
    assert seen_batches[-1] == ["c1000"]

    # scope="all_eligible": c1000 + c3000 + c5000 (skips excluded c7000)
    job_all = call("start_shooter_grouping", scope="all_eligible")["job"]
    assert wait_job(store, job_all["id"])["state"] == "completed"
    assert seen_batches[-1] == ["c1000", "c3000", "c5000"]

    # Invalid scope rejected
    with pytest.raises(ProtocolError) as err:
        call("start_shooter_grouping", scope="invalid_scope")
    assert err.value.code == "INVALID_REQUEST"


def test_incremental_cache_reuse_across_runs_and_group_suggestions_snapshot(project, monkeypatch):
    import cv2
    import numpy as np
    from engine.python.basketball_engine.adapters import shooter_grouping as vision

    call, _, store, _ = project
    alex, ben = pick_roster(call)
    store.review_candidate("c1000", "goal")
    store.review_candidate("c5000", "goal")

    crop = np.full((80, 40, 3), 120, dtype=np.uint8)
    vec_alex = np.zeros(256, dtype=np.float32)
    vec_alex[0] = 1.0
    vec_near = np.zeros(256, dtype=np.float32)
    vec_near[0], vec_near[1] = 0.68, float(np.sqrt(1 - 0.68 ** 2))
    vec_far = np.zeros(256, dtype=np.float32)
    vec_far[2] = 1.0

    located_ids = []
    class FakeCap:
        def isOpened(self):
            return True
        def get(self, _):
            return 30.0
        def release(self):
            pass

    monkeypatch.setattr(vision, "_sessions", lambda: (None, None))
    monkeypatch.setattr(cv2, "VideoCapture", lambda _: FakeCap())

    def fake_locate(_cap, _fps, candidate, _det, _cancel):
        located_ids.append(candidate["id"])
        return {"box": (10, 10, 50, 90), "ms": candidate["event_time_ms"], "crop": crop}

    # c1000 & c5000 are 4000ms apart (>3000ms independent) and share vec_near -> 2-clip anon group.
    # c7000 has vec_alex (cos=0.68 to vec_near); c3000 has vec_far (cos=0.0 to vec_alex).
    vecs = {"c1000": vec_near, "c5000": vec_near, "c7000": vec_alex, "c3000": vec_far}
    def fake_describe(_enc, img):
        cid = located_ids[-1]
        return vecs[cid], vision.extract_palette(img)

    monkeypatch.setattr(vision, "_locate", fake_locate)
    monkeypatch.setattr(vision, "describe", fake_describe)

    # First run on 2 goals: runs inference on both c1000 and c5000
    job1 = call("start_shooter_grouping", scope="goals")["job"]
    final1 = wait_job(store, job1["id"])
    assert final1["state"] == "completed", final1
    cp1 = json.loads(final1["checkpoint_json"])
    assert cp1["inferred_count"] == 2 and cp1["reused_count"] == 0
    assert located_ids == ["c1000", "c5000"]

    # User marks c7000 as a new goal and re-runs -> c1000 and c5000 hit cache, only c7000 runs inference!
    store.review_candidate("c7000", "goal")
    job2 = call("start_shooter_grouping", scope="goals")["job"]
    final2 = wait_job(store, job2["id"])
    assert final2["state"] == "completed", final2
    cp2 = json.loads(final2["checkpoint_json"])
    assert cp2["reused_count"] == 2 and cp2["inferred_count"] == 1
    assert located_ids == ["c1000", "c5000", "c7000"]

    # Assign c7000 to Alex (named) and verify list_shooters emits group_suggestions for the 2-clip anon group -> Alex!
    state = call("edit_shooters", op="assign", shooter_id=alex, candidate_ids=["c7000"])
    anon_groups = [g for g in state["groups"] if g["anonymous"]]
    assert len(anon_groups) == 1
    assert len(state["group_suggestions"]) == 1
    gs = state["group_suggestions"][0]
    assert gs["source_group_id"] == anon_groups[0]["id"]
    assert gs["target_shooter_id"] == alex
    assert gs["target_name"] == "Alex"
    assert gs["score"] == pytest.approx(0.68, abs=1e-3)
    assert gs["clip_count"] == 2

    # Unassigned clip with vector < 0.55 gets no noisy suggestion
    store.review_candidate("c3000", "goal")
    job3 = call("start_shooter_grouping", scope="goals")["job"]
    assert wait_job(store, job3["id"])["state"] == "completed"
    state3 = call("list_shooters")
    c3000 = next(a for a in state3["assignments"] if a["candidate_id"] == "c3000")
    assert c3000.get("suggestions", []) == []


def _stub_vision(monkeypatch, vecs, empty=()):
    """Fake detector/encoder: candidates in `empty` have no clear portrait."""
    import cv2
    import numpy as np
    from engine.python.basketball_engine.adapters import shooter_grouping as vision

    crop = np.full((80, 40, 3), 120, dtype=np.uint8)
    located = []

    class FakeCap:
        def isOpened(self):
            return True

        def get(self, _):
            return 30.0

        def release(self):
            pass

    monkeypatch.setattr(vision, "_sessions", lambda: (None, None))
    monkeypatch.setattr(cv2, "VideoCapture", lambda _: FakeCap())

    def fake_locate(_cap, _fps, candidate, _det, _cancel):
        located.append(candidate["id"])
        if candidate["id"] in empty:
            return None
        return {"box": (10, 10, 50, 90), "ms": candidate["event_time_ms"], "crop": crop}

    monkeypatch.setattr(vision, "_locate", fake_locate)
    monkeypatch.setattr(vision, "describe", lambda _e, img: (vecs[located[-1]], vision.extract_palette(img)))
    return located


def _jersey_vision(monkeypatch, crops, vecs, empty=()):
    """Like _stub_vision but each candidate is located on a given jersey crop."""
    import cv2
    from engine.python.basketball_engine.adapters import shooter_grouping as vision

    located = []

    class FakeCap:
        def isOpened(self):
            return True

        def get(self, _):
            return 30.0

        def release(self):
            pass

    monkeypatch.setattr(vision, "_sessions", lambda: (None, None))
    monkeypatch.setattr(cv2, "VideoCapture", lambda _: FakeCap())

    def fake_locate(_cap, _fps, candidate, _det, _cancel):
        located.append(candidate["id"])
        if candidate["id"] in empty:
            return None
        return {"box": (10, 10, 50, 90), "ms": candidate["event_time_ms"],
                "crop": crops[candidate["id"]]}

    monkeypatch.setattr(vision, "_locate", fake_locate)
    monkeypatch.setattr(
        vision, "describe", lambda _e, img: (vecs[located[-1]], vision.extract_palette(img))
    )
    return located


def _vec(*pairs):
    import numpy as np

    vector = np.zeros(256, dtype=np.float32)
    for index, value in pairs:
        vector[index] = value
    return vector / np.linalg.norm(vector)


def _checkpoint(call, store, **payload):
    job = call("start_shooter_grouping", **payload)["job"]
    final = wait_job(store, job["id"])
    assert final["state"] == "completed", final
    return json.loads(final["checkpoint_json"])


def test_clips_without_a_clear_portrait_are_skipped_until_range_source_or_force_changes(project, monkeypatch):
    call, _, store, _ = project
    for cid in ("c1000", "c3000"):
        store.review_candidate(cid, "goal")
    located = _stub_vision(monkeypatch, {"c3000": _vec((0, 1))}, empty={"c1000"})

    first = _checkpoint(call, store, scope="goals")
    assert (first["inferred_count"], first["reused_count"], first["skipped_empty_count"]) == (2, 0, 0)
    assert sorted(located) == ["c1000", "c3000"]

    del located[:]
    again = _checkpoint(call, store, scope="goals")
    assert (again["inferred_count"], again["reused_count"], again["skipped_empty_count"]) == (0, 1, 1)
    assert located == []
    assert next(a for a in call("list_shooters")["assignments"] if a["candidate_id"] == "c1000")["preview_path"] is None

    with store.connect() as db:
        db.execute("UPDATE candidates SET review_end_ms=review_end_ms+500 WHERE id='c1000'")
    adjusted = _checkpoint(call, store, scope="goals")
    assert adjusted["skipped_empty_count"] == 0 and adjusted["inferred_count"] == 1
    assert located == ["c1000"]
    assert _checkpoint(call, store, scope="goals")["skipped_empty_count"] == 1

    # The record was made against another source file / an older extraction version.
    for column, value in (("source_fingerprint", "previous-source"), ("extract_version", 0)):
        with store.connect() as db:
            db.execute(f"UPDATE shooter_empty SET {column}=?", (value,))
        del located[:]
        changed = _checkpoint(call, store, scope="goals")
        assert changed["skipped_empty_count"] == 0 and located == ["c1000"], column

    del located[:]
    forced = _checkpoint(call, store, scope="goals", force_full=True)
    assert forced["skipped_empty_count"] == 0 and forced["reused_count"] == 0
    assert sorted(located) == ["c1000", "c3000"]
    with pytest.raises(ProtocolError) as err:
        call("start_shooter_grouping", force_full="yes")
    assert err.value.code == "INVALID_REQUEST"


def test_shirt_color_names_the_upper_garment_bins():
    import numpy as np
    from engine.python.basketball_engine.adapters.shooter_identity import (
        extract_palette,
        shirt_color,
    )

    def bins(index):
        values = np.zeros(16)
        values[index] = 1.0
        return [values, values.copy()]

    assert {index: shirt_color(bins(index)) for index in (0, 1, 2, 4, 8, 10)} == {
        0: "red", 1: "orange", 2: "yellow", 4: "green", 8: "blue", 10: "purple",
    }
    # Bins 12-15 are the low-saturation greys, dark to bright.
    assert {index: shirt_color(bins(index)) for index in (12, 13, 14, 15)} == {
        12: "black", 13: "gray", 14: "gray", 15: "white",
    }
    assert shirt_color(None) is None
    assert shirt_color([]) is None
    assert shirt_color([np.zeros(7)]) is None
    assert shirt_color([np.full(16, np.nan)]) is None
    # Two strong colours, or a weak lead, stay unnamed.
    mixed = np.zeros(16)
    mixed[0], mixed[8] = np.sqrt(.45), np.sqrt(.45)
    assert shirt_color([mixed, mixed]) is None
    weak = np.zeros(16)
    weak[0], weak[8] = np.sqrt(.30), np.sqrt(.25)
    assert shirt_color([weak, weak]) is None

    for bgr, name in (
        ((0, 0, 255), "red"),
        ((0, 0, 0), "black"),
        ((255, 255, 255), "white"),
        ((255, 0, 0), "blue"),
    ):
        crop = np.full((80, 40, 3), bgr, dtype=np.uint8)
        assert shirt_color(extract_palette(crop)) == name, bgr


def test_grouping_records_jersey_color_for_new_and_cached_clips(project, monkeypatch):
    import numpy as np

    call, _, store, _ = project
    for cid in ("c1000", "c5000"):
        store.review_candidate(cid, "goal")
    red = np.full((80, 40, 3), (0, 0, 200), dtype=np.uint8)
    located = _jersey_vision(
        monkeypatch,
        {"c1000": red, "c5000": red},
        {"c1000": _vec((0, 1)), "c5000": _vec((0, 1))},
    )
    first = _checkpoint(call, store, scope="goals")
    assert (first["inferred_count"], first["reused_count"]) == (2, 0)
    assert located == ["c1000", "c5000"]
    state = call("list_shooters")
    shots = {a["candidate_id"]: a for a in state["assignments"]}
    assert (shots["c1000"]["shirt_color"], shots["c5000"]["shirt_color"]) == ("red", "red")
    (anon,) = [g for g in state["groups"] if g["anonymous"]]
    assert anon["shirt_color"] == "red"

    # Reused clips recompute the colour from their stored shot image.
    del located[:]
    again = _checkpoint(call, store, scope="goals")
    assert (again["inferred_count"], again["reused_count"]) == (0, 2)
    assert located == []
    shots = {a["candidate_id"]: a for a in call("list_shooters")["assignments"]}
    assert (shots["c1000"]["shirt_color"], shots["c5000"]["shirt_color"]) == ("red", "red")


def test_unnamed_group_is_named_by_its_clips_majority_jersey_color(project, monkeypatch):
    from engine.python.basketball_engine import shooter_jobs

    call, _, store, _ = project

    def adapter(**kwargs):
        results = fake_adapter(**kwargs)
        colors = {"c1000": "red", "c3000": "blue", "c5000": "red", "c7000": "red"}
        for row in results:
            row.pop("group_key", None)
            row["group_key"] = "one-shirt"
            row["shirt_color"] = colors[row["candidate_id"]]
        return results

    monkeypatch.setattr(shooter_jobs, "run_adapter", adapter)
    state = group(call, store)
    (anon,) = [g for g in state["groups"] if g["anonymous"]]
    assert anon["anonymous"] and anon["shirt_color"] == "red"
    shots = {a["candidate_id"]: a for a in state["assignments"]}
    assert shots["c3000"]["shirt_color"] == "blue"


def test_unnamed_group_has_no_color_until_recognition_records_one(project, monkeypatch):
    from engine.python.basketball_engine import shooter_jobs

    call, _, store, _ = project
    monkeypatch.setattr(shooter_jobs, "run_adapter", fake_adapter)
    state = group(call, store)
    (anon,) = [g for g in state["groups"] if g["anonymous"]]
    assert anon["shirt_color"] is None
    assert all("shirt_color" not in a for a in state["assignments"])


def test_negative_cache_table_is_added_to_a_legacy_project_db(project):
    call, _, store, _ = project
    with store.connect() as db:
        db.executescript("DROP TABLE IF EXISTS shooter_empty;")
    assert call("list_shooters")["assignments"]
    with store.connect() as db:
        assert db.execute("SELECT 1 FROM sqlite_master WHERE name='shooter_empty'").fetchone()


def test_naming_a_group_immediately_suggests_the_same_player_in_this_game(project, monkeypatch):
    from engine.python.basketball_engine import shooter_jobs

    call, _, store, _ = project

    def adapter(**kwargs):
        results = fake_adapter(**kwargs)
        look = {"c1000": (0, None), "c5000": (0, None), "c7000": (0, .1), "c3000": (2, None)}
        for row in results:
            row.pop("group_key", None)
            hue, tilt = look[row["candidate_id"]]
            vector = _vec((hue, 1), *([(1, tilt)] if tilt else []))
            row["appearance"] = vector.tolist()
            if row["candidate_id"] in ("c1000", "c5000"):
                row["group_key"] = "outfit"
        return results

    monkeypatch.setattr(shooter_jobs, "run_adapter", adapter)
    state = group(call, store)
    (anon,) = [g for g in state["groups"] if g["anonymous"]]
    assert set(anon["candidate_ids"]) == {"c1000", "c5000"}
    pending = next(a for a in state["assignments"] if a["candidate_id"] == "c7000")
    assert pending["shooter_id"] is None and pending.get("suggestions", []) == []

    renamed = call("edit_shooters", op="rename", shooter_id=anon["id"], name="Captain")
    suggested = next(a for a in renamed["assignments"] if a["candidate_id"] == "c7000")
    assert [s["name"] for s in suggested["suggestions"]] == ["Captain"]
    assert suggested["shooter_id"] is None and suggested["source"] != "manual"
    other = next(a for a in renamed["assignments"] if a["candidate_id"] == "c3000")
    assert other.get("suggestions", []) == []
    # Nothing was reassigned behind the user's back.
    assert owners(renamed)["c7000"][0] is None and owners(renamed)["c1000"] == (anon["id"], "manual")


def test_naming_one_pending_clip_suggests_unnamed_group_with_same_outfit(project, monkeypatch):
    from engine.python.basketball_engine import shooter_jobs

    call, _, store, _ = project
    alex, _ = pick_roster(call)

    def adapter(**kwargs):
        results = fake_adapter(**kwargs)
        for row in results:
            row.pop("group_key", None)
            row["appearance"] = _vec((0, 1)).tolist() if row["candidate_id"] in ("c1000", "c3000", "c5000") \
                else _vec((4, 1)).tolist()
            if row["candidate_id"] in ("c3000", "c5000"):
                row["group_key"] = "same-outfit"
        return results

    monkeypatch.setattr(shooter_jobs, "run_adapter", adapter)
    state = group(call, store)
    (anon,) = [g for g in state["groups"] if g["anonymous"]]
    assert state["group_suggestions"] == []
    named = call("edit_shooters", op="assign", shooter_id=alex, candidate_ids=["c1000"])
    (suggestion,) = named["group_suggestions"]
    assert (suggestion["source_group_id"], suggestion["target_shooter_id"], suggestion["clip_count"]) == (
        anon["id"], alex, 2)


def test_machine_matched_clips_of_this_game_suggest_pending_clips_until_the_user_confirms_someone(
    project, monkeypatch
):
    from engine.python.basketball_engine import shooter_jobs

    call, _, store, _ = project
    alex, ben = pick_roster(call)

    def adapter(**kwargs):
        results = fake_adapter(**kwargs)
        for row in results:
            row.pop("group_key", None)
            row["appearance"] = _vec((0, 1)).tolist() if row["candidate_id"] in ("c1000", "c7000") \
                else _vec((4, 1)).tolist()
        return results

    monkeypatch.setattr(shooter_jobs, "run_adapter", adapter)
    group(call, store)
    with store.connect() as db:
        db.execute("UPDATE shooter_auto SET shooter_id=? WHERE candidate_id='c1000'", (alex,))
    state = call("list_shooters")
    pending = next(a for a in state["assignments"] if a["candidate_id"] == "c7000")
    assert [s["shooter_id"] for s in pending["suggestions"]] == [alex]
    # A confirmed clip of the same player becomes the live prototype; the machine match steps back.
    confirmed = call("edit_shooters", op="assign", shooter_id=alex, candidate_ids=["c5000"])
    pending = next(a for a in confirmed["assignments"] if a["candidate_id"] == "c7000")
    assert pending.get("suggestions", []) == []


def test_sync_roster_members_only_appends_new_named_players(project):
    call, _, _, _ = project
    alex, ben = pick_roster(call)
    before = call("list_shooters")
    assert before["unsynced_members"] == []
    state = call("edit_shooters", op="assign", name="Cara", candidate_ids=["c1000", "c5000"])
    call("edit_shooters", op="assign", shooter_id=alex, candidate_ids=["c3000"])
    state = call("edit_shooters", op="create_group", name="Dana", candidate_ids=[])
    members = lambda s: [m["name"] for m in s["rosters"][0]["members"]]
    assert members(state) == ["Alex", "Ben"]
    assert [m["name"] for m in state["unsynced_members"]] == ["Cara", "Dana"]
    assert state["unsynced_members"][0]["clip_count"] == 2
    synced = call("edit_shooters", op="sync_roster_members")
    assert members(synced) == ["Alex", "Ben", "Cara", "Dana"]
    assert len(synced["synced_member_ids"]) == 2 and synced["unsynced_members"] == []
    assert call("edit_shooters", op="sync_roster_members")["synced_member_ids"] == []
    assert [m["id"] for m in synced["rosters"][0]["members"][:2]] == [alex, ben]
    assert call("list_shooters")["can_undo"] == synced["can_undo"]


def test_rotation_and_relink_do_not_crash_on_a_project_without_the_empty_cache_table(project):
    call, _, store, _ = project
    call("list_shooters")
    with store.connect() as db:
        db.execute("DROP TABLE shooter_empty")
    video_id = store.list_candidates()[0]["video_id"]
    store.set_video_rotation(video_id, 90)
    with store.connect() as db:
        assert db.execute("SELECT 1 FROM sqlite_master WHERE name='shooter_empty'").fetchone() is None
    assert call("list_shooters")["assignments"]


def test_sync_roster_members_survives_a_renamed_member_leaving_a_stale_import_name(project):
    call, _, _, _ = project
    alex, _ = pick_roster(call)
    call("edit_shooters", op="rename", shooter_id=alex, name="Alexander")
    state = call("edit_shooters", op="create_group", name="Alex", candidate_ids=["c1000"])
    assert [m["name"] for m in state["unsynced_members"]] == ["Alex"]
    synced = call("edit_shooters", op="sync_roster_members")
    assert [m["name"] for m in synced["rosters"][0]["members"]] == ["Alexander", "Ben", "Alex"]
    assert synced["unsynced_members"] == []


def test_extract_version_bump_invalidates_v1_empty_cache_and_forwards_hoop_bbox(project, monkeypatch):
    import cv2
    import numpy as np
    from engine.python.basketball_engine import shooters
    from engine.python.basketball_engine.adapters import shooter_grouping as vision

    assert shooters.SHOOTER_EXTRACT_VERSION >= 2
    call, _, store, _ = project
    store.review_candidate("c1000", "goal")
    video = store.list_videos()[0]
    expected_hoop = [905.0, 373.0, 954.0, 452.0]
    with store.connect() as db:
        db.execute("UPDATE rois SET is_active=0 WHERE video_id=?", (video["id"],))
        db.execute(
            "INSERT INTO rois(id, video_id, name, x1, y1, x2, y2, calibration_json, is_active, created_at, updated_at) "
            "VALUES (?, ?, ?, 905, 373, 954, 452, ?, 1, '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z')",
            ("roi_hoop_test", video["id"], "hoop", json.dumps({"hoop_bbox": expected_hoop})),
        )

    # Seed legacy v1 shooter_empty record for c1000 matching clip range and source fingerprint.
    call("list_shooters")
    c1000 = next(c for c in store.list_candidates() if c["id"] == "c1000")
    with store.connect() as db:
        db.execute(
            "INSERT OR REPLACE INTO shooter_empty VALUES (?,?,?,?,?,?,?)",
            (
                c1000["id"],
                c1000["video_id"],
                int(c1000["event_time_ms"]),
                int(c1000["review_start_ms"]),
                int(c1000["review_end_ms"]),
                video.get("source_fingerprint"),
                1,
            ),
        )

    seen_hoops = []
    crop = np.full((80, 40, 3), 120, dtype=np.uint8)

    class FakeCap:
        def isOpened(self):
            return True

        def get(self, _):
            return 30.0

        def release(self):
            pass

    monkeypatch.setattr(vision, "_sessions", lambda: (None, None))
    monkeypatch.setattr(cv2, "VideoCapture", lambda _: FakeCap())

    def fake_locate(_cap, _fps, candidate, _det, _cancel):
        seen_hoops.append((candidate["id"], candidate.get("hoop_bbox")))
        return {"box": (10, 10, 50, 90), "ms": candidate["event_time_ms"], "crop": crop}

    monkeypatch.setattr(vision, "_locate", fake_locate)
    monkeypatch.setattr(vision, "describe", lambda _e, img: (_vec((0, 1)), vision.extract_palette(img)))

    cp = _checkpoint(call, store, scope="goals")
    assert cp["skipped_empty_count"] == 0 and cp["inferred_count"] == 1
    assert seen_hoops == [("c1000", tuple(expected_hoop))]
    with store.connect() as db:
        assert db.execute("SELECT 1 FROM shooter_empty WHERE candidate_id='c1000'").fetchone() is None


def test_roster_crud_ops_for_preview_dialog(project):
    from engine.python.basketball_engine.protocol import ProtocolError

    call, _, _, _ = project

    first = call("edit_shooters", op="create_roster", name="周三球局")
    wed = first["roster_id"]
    second = call("edit_shooters", op="create_roster", name="周五球局")
    fri = second["roster_id"]
    assert wed != fri

    # Can add members to non-active roster without switching active roster.
    added = call("edit_shooters", op="add_roster_member", roster_id=wed, name="老王")
    wang_id = added["added_member_id"]
    assert added["roster_id"] == fri
    wed_row = next(r for r in added["rosters"] if r["id"] == wed)
    assert [m["name"] for m in wed_row["members"]] == ["老王"]

    # Duplicate member name in the same roster is rejected cleanly.
    with pytest.raises(ProtocolError) as exc:
        call("edit_shooters", op="add_roster_member", roster_id=wed, name="老王")
    assert exc.value.code == "ROSTER_NAME_CONFLICT"

    # Rename non-active roster succeeds and rejects collision with existing name.
    renamed = call("edit_shooters", op="rename_roster", roster_id=wed, name="周三夜场")
    assert next(r for r in renamed["rosters"] if r["id"] == wed)["name"] == "周三夜场"
    with pytest.raises(ProtocolError):
        call("edit_shooters", op="rename_roster", roster_id=wed, name="周五球局")

    # Remove member from roster keeps snapshot valid.
    removed = call("edit_shooters", op="remove_roster_member", roster_id=wed, shooter_id=wang_id)
    assert next(r for r in removed["rosters"] if r["id"] == wed)["members"] == []

    # Deleting the active roster clears roster_id without affecting other rosters.
    after_del = call("edit_shooters", op="delete_roster", roster_id=fri)
    assert after_del["roster_id"] is None
    assert [r["id"] for r in after_del["rosters"]] == [wed]


def test_remove_member_and_delete_roster_preserve_project_assignments(project):
    call, _, store, _ = project
    alex, ben = pick_roster(call)
    snap = call("list_shooters")
    rid = snap["roster_id"]
    c1, c2, c3 = [c["id"] for c in store.list_candidates()[:3]]

    # Seed one manual assignment for Alex, one auto assignment for Alex,
    # and one auto-only assignment for Ben (with no shooter_identities row yet).
    with store.connect() as db:
        db.execute(
            "INSERT OR REPLACE INTO shooter_manual VALUES (?, ?, 0)", (c1, alex)
        )
        db.execute(
            "INSERT OR REPLACE INTO shooter_auto VALUES (?, ?, NULL, NULL)", (c2, alex)
        )
        db.execute(
            "INSERT OR REPLACE INTO shooter_auto VALUES (?, ?, NULL, NULL)", (c3, ben)
        )
        db.execute("DELETE FROM shooter_identities WHERE id IN (?, ?)", (alex, ben))

    # Removing Alex from the active roster keeps both manual & auto clips named Alex.
    after_remove = call(
        "edit_shooters", op="remove_roster_member", roster_id=rid, shooter_id=alex
    )
    roster_after = next(r for r in after_remove["rosters"] if r["id"] == rid)
    assert [m["id"] for m in roster_after["members"]] == [ben]
    by_cid = {a["candidate_id"]: a for a in after_remove["assignments"]}
    assert (by_cid[c1]["shooter_id"], by_cid[c1]["source"]) == (alex, "manual")
    assert (by_cid[c2]["shooter_id"], by_cid[c2]["source"]) == (alex, "auto")
    groups_by_id = {g["id"]: g for g in after_remove["groups"]}
    assert groups_by_id[alex]["name"] == "Alex"
    assert groups_by_id[alex]["anonymous"] is False

    # Deleting the active roster keeps Ben's auto clip AND Alex's clips intact.
    after_delete = call("edit_shooters", op="delete_roster", roster_id=rid)
    assert after_delete["roster_id"] is None
    assert after_delete["rosters"] == []
    by_cid2 = {a["candidate_id"]: a for a in after_delete["assignments"]}
    assert (by_cid2[c1]["shooter_id"], by_cid2[c1]["source"]) == (alex, "manual")
    assert (by_cid2[c2]["shooter_id"], by_cid2[c2]["source"]) == (alex, "auto")
    assert (by_cid2[c3]["shooter_id"], by_cid2[c3]["source"]) == (ben, "auto")
    groups_by_id2 = {g["id"]: g for g in after_delete["groups"]}
    assert groups_by_id2[alex]["name"] == "Alex"
    assert groups_by_id2[ben]["name"] == "Ben"
    assert groups_by_id2[ben]["anonymous"] is False


def test_sync_roster_members_auto_saves_best_reference_photo(project):
    call, _, store, _ = project
    pick_roster(call)
    c1, c2 = [c["id"] for c in store.list_candidates()[:2]]

    img_dir = store.root / "artifacts/shooter/runs/job_sync_ref"
    img_dir.mkdir(parents=True, exist_ok=True)
    preview_file = img_dir / "clear.jpg"
    preview_file.write_bytes(b"\xff\xd8\xff\xe0sync-clear-jpeg")
    rel_preview = preview_file.relative_to(store.root).as_posix()

    # Create local named player Leo (with a usable preview + vector) and Mia (no preview).
    leo = call("edit_shooters", op="create_group", name="Leo", candidate_ids=[c1])["created_group_id"]
    call("edit_shooters", op="create_group", name="Mia", candidate_ids=[c2])
    with store.connect() as db:
        db.execute(
            "INSERT OR REPLACE INTO shooter_auto VALUES (?, ?, ?, NULL)",
            (c1, leo, rel_preview),
        )
        db.execute(
            "INSERT OR REPLACE INTO shooter_appearance(candidate_id, vector, confirmed, rejected) "
            "VALUES (?, ?, 1, 0)",
            (c1, b"\x01" * (256 * 4)),
        )

    synced = call("edit_shooters", op="sync_roster_members")
    assert synced["unsynced_members"] == []
    active = next(r for r in synced["rosters"] if r["id"] == synced["roster_id"])
    by_name = {m["name"]: m for m in active["members"]}
    assert by_name["Leo"]["reference_count"] == 1
    assert by_name["Leo"]["reference_path"] is not None
    # Mia has no preview; sync silently keeps name only without failing.
    assert by_name["Mia"]["reference_count"] == 0


def _seed_shot_preview(store, cid, payload, *, rejected=False):
    """Give a candidate a stored shot image so it can become a reference photo."""
    image = store.root / "artifacts" / "shooter" / "runs" / "job_reference" / f"{cid}.jpg"
    image.parent.mkdir(parents=True, exist_ok=True)
    image.write_bytes(payload)
    with store.connect() as db:
        db.execute(
            "INSERT OR REPLACE INTO shooter_auto(candidate_id, preview) VALUES (?,?)",
            (cid, image.relative_to(store.root).as_posix()),
        )
        if rejected:
            db.execute(
                "INSERT OR REPLACE INTO shooter_appearance(candidate_id, rejected) VALUES (?,1)",
                (cid,),
            )
    return image


def test_create_roster_from_current_named_gives_each_member_a_reference_photo(project):
    call, _, store, _ = project
    c1, c2 = [c["id"] for c in store.list_candidates()[:2]]
    call("edit_shooters", op="create_group", name="Leo", candidate_ids=[c1, c2])
    call("edit_shooters", op="create_group", name="Mia", candidate_ids=[])
    clear = _seed_shot_preview(store, c1, b"\xff\xd8\xff\xe0leo-clear")
    # A rejected shot must never be promoted to the member photo.
    _seed_shot_preview(store, c2, b"\xff\xd8\xff\xe0leo-rejected", rejected=True)

    state = call("edit_shooters", op="create_roster", name="周一球局", from_current_named=True)
    roster = next(r for r in state["rosters"] if r["id"] == state["roster_id"])
    members = {m["name"]: m for m in roster["members"]}
    assert members["Leo"]["reference_count"] == 1
    assert Path(members["Leo"]["reference_path"]).read_bytes() == clear.read_bytes()
    # No usable shot: the name is kept and nothing fails.
    assert members["Mia"]["reference_count"] == 0


def test_reselecting_or_syncing_a_roster_backfills_missing_reference_photos(project):
    call, _, store, _ = project
    alex, ben = pick_roster(call)
    rid = call("list_shooters")["roster_id"]
    c1, c2 = [c["id"] for c in store.list_candidates()[:2]]

    # Alex owns a clear shot but the roster was saved before it existed.
    call("edit_shooters", op="assign", shooter_id=alex, candidate_ids=[c1])
    shot = _seed_shot_preview(store, c1, b"\xff\xd8\xff\xe0alex-shot")
    reselected = call("edit_shooters", op="select_roster", roster_id=rid)
    members = {m["name"]: m for m in next(r for r in reselected["rosters"] if r["id"] == rid)["members"]}
    assert members["Alex"]["reference_count"] == 1
    assert Path(members["Alex"]["reference_path"]).read_bytes() == shot.read_bytes()
    # Ben has no clips in this project: still name only.
    assert members["Ben"]["reference_count"] == 0

    # Sync backfills an existing member who got clips after the roster was saved.
    call("edit_shooters", op="assign", shooter_id=ben, candidate_ids=[c2])
    _seed_shot_preview(store, c2, b"\xff\xd8\xff\xe0ben-shot")
    synced = call("edit_shooters", op="sync_roster_members")
    roster_members = next(r for r in synced["rosters"] if r["id"] == rid)["members"]
    assert next(m for m in roster_members if m["id"] == ben)["reference_count"] == 1
    # A member whose photo is already saved is not overwritten.
    again = call("edit_shooters", op="select_roster", roster_id=rid)
    alex_refs = next(m for m in next(r for r in again["rosters"] if r["id"] == rid)["members"] if m["id"] == alex)
    assert alex_refs["reference_count"] == 1


def _seed_foreign_reference(store, sid, payload):
    """Save a member photo from another project: its own ref row, not this one's."""
    from engine.python.basketball_engine import shooters

    image = store.root / "artifacts" / "shooter" / "foreign" / f"{sid}.jpg"
    image.parent.mkdir(parents=True, exist_ok=True)
    image.write_bytes(payload)
    with shooters.session(store) as db:
        db.execute(
            "INSERT OR REPLACE INTO lib.refs VALUES(?,?,?,?,?,?)",
            ("other-project", f"foreign-{sid}", sid, "v1", 0, str(image)),
        )
    return image


def test_create_roster_skips_removed_groups_and_adopts_a_live_one_by_name(project):
    call, _, store, _ = project
    c1, c2 = [c["id"] for c in store.list_candidates()[:2]]
    ghost = call("edit_shooters", op="create_group", name="Ghost", candidate_ids=[c1])["created_group_id"]
    _seed_shot_preview(store, c1, b"\xff\xd8\xff\xe0ghost-shot")
    call("edit_shooters", op="remove_group", shooter_id=ghost)
    # Removing a group clears its clips but keeps the identity row behind.
    with store.connect() as db:
        assert db.execute(
            "SELECT anonymous FROM shooter_identities WHERE id=?", (ghost,)
        ).fetchone()["anonymous"] == 0
    keeper = call("edit_shooters", op="create_group", name="Ghost", candidate_ids=[c2])["created_group_id"]
    keeper_shot = _seed_shot_preview(store, c2, b"\xff\xd8\xff\xe0keeper-shot")

    state = call("edit_shooters", op="create_roster", name="周一球局", from_current_named=True)
    roster = next(r for r in state["rosters"] if r["id"] == state["roster_id"])
    assert [m["name"] for m in roster["members"]] == ["Ghost"]
    member = roster["members"][0]
    assert member["id"] == keeper
    assert member["reference_count"] == 1
    assert Path(member["reference_path"]).read_bytes() == keeper_shot.read_bytes()


def _seed_stale_auto(store, cid, sid):
    """Leave a recognition row behind for a player whose clip was unassigned."""
    with store.connect() as db:
        db.execute(
            "INSERT OR REPLACE INTO shooter_auto(candidate_id, shooter_id) VALUES(?,?)", (cid, sid)
        )
        db.execute("INSERT OR REPLACE INTO shooter_manual VALUES(?,NULL,0)", (cid,))


def test_create_roster_reuses_another_rosters_member_id_without_losing_photos(project):
    from engine.python.basketball_engine import shooters

    call, _, store, _ = project
    alex, ben = pick_roster(call)
    wed = call("list_shooters")["roster_id"]
    carl = call("edit_shooters", op="add_roster_member", roster_id=wed, name="Carl")["added_member_id"]
    c1, c2, c3 = [c["id"] for c in store.list_candidates()[:3]]
    call("edit_shooters", op="assign", shooter_id=alex, candidate_ids=[c1])
    call("edit_shooters", op="assign", shooter_id=ben, candidate_ids=[c2])
    alex_shot = _seed_shot_preview(store, c1, b"\xff\xd8\xff\xe0alex-shot")
    _seed_shot_preview(store, c2, b"\xff\xd8\xff\xe0ben-shot")
    # Wednesday's photos come from another game and must survive the switch.
    for sid in (alex, ben, carl):
        _seed_foreign_reference(store, sid, f"\xff\xd8\xff\xe0{sid}".encode())
    # Carl is not part of this game any more: only a stale automatic row is left.
    _seed_stale_auto(store, c3, carl)

    state = call("edit_shooters", op="create_roster", name="周一球局", from_current_named=True)
    rid = state["roster_id"]
    members = {m["name"]: m for m in next(r for r in state["rosters"] if r["id"] == rid)["members"]}
    # lib.members.id is global, so the imported players get ids of their own.
    assert sorted(members) == ["Alex", "Ben"]
    assert alex not in {members["Alex"]["id"], members["Ben"]["id"]}
    assert ben not in {members["Alex"]["id"], members["Ben"]["id"]}
    # Each new member gets this game's photo; Wednesday's other-game photo is
    # not the same row, so it stays where it is.
    assert members["Alex"]["reference_count"] == 1
    assert members["Ben"]["reference_count"] == 1
    assert Path(members["Alex"]["reference_path"]).read_bytes() == alex_shot.read_bytes()
    # Wednesday keeps its members and their other-game photos untouched.
    wed_members = {m["id"]: m for m in next(r for r in state["rosters"] if r["id"] == wed)["members"]}
    assert wed_members[alex]["reference_count"] == 1
    assert wed_members[ben]["reference_count"] == 1
    assert wed_members[carl]["reference_count"] == 1
    # This game's clips now belong to the new members, and only to them.
    assert {cid: sid for cid, (sid, _) in owners(state).items() if sid} == {
        c1: members["Alex"]["id"],
        c2: members["Ben"]["id"],
    }
    with shooters.session(store) as db:
        assert db.execute("SELECT shooter_id FROM shooter_auto WHERE candidate_id=?", (c3,)).fetchone()[0] is None
        assert {
            r[0] for r in db.execute("SELECT import_name FROM lib.members WHERE roster_id=?", (rid,))
        } == {None}
        # The new photos are this game's rows, not the other game's.
        assert db.execute(
            "SELECT count(*) FROM lib.refs WHERE shooter_id IN "
            "(SELECT id FROM lib.members WHERE roster_id=?) AND project_id=?",
            (rid, shooters.project_id(db)),
        ).fetchone()[0] == 2


def test_per_shooter_export_keeps_an_assigned_low_evidence_suspect(project):
    call, _, store, _ = project
    alex, _ = pick_roster(call)
    suspect = store.list_candidates()[2]["id"]
    # score 0 without a rim crossing is the low-evidence suspect the review
    # screen folds away; assigning it by hand must keep it exportable.
    with store.connect() as db:
        db.execute(
            "UPDATE candidates SET score=0.0, evidence_json=? WHERE id=?",
            (json.dumps({"score": 0.0, "rim_check": {"status": "skipped"}}), suspect),
        )
    assert next(
        a for a in call("list_shooters")["assignments"] if a["candidate_id"] == suspect
    )["eligible"] is False
    call("edit_shooters", op="assign", shooter_id=alex, candidate_ids=[suspect])

    preview = call(
        "preview_shooter_export", mode="merge_by_player", player_scope="shooter",
        player_ids=[alex], tiers=["suspect"],
    )
    assert [row["id"] for row in preview["candidates"]] == [suspect]


def test_add_roster_member_and_select_roster_merge_same_name_local_group(project):
    call, _, store, _ = project
    pick_roster(call)
    snap = call("list_shooters")
    rid = snap["roster_id"]
    c1, c2 = [c["id"] for c in store.list_candidates()[:2]]

    # Local player named "灰色" (with trailing space on add_roster_member).
    gray_local = call("edit_shooters", op="create_group", name="灰色", candidate_ids=[c1])["created_group_id"]
    after_add = call("edit_shooters", op="add_roster_member", roster_id=rid, name=" 灰色 ")
    assert after_add["added_member_id"] == gray_local
    active = next(r for r in after_add["rosters"] if r["id"] == rid)
    gray_members = [m for m in active["members"] if m["name"].strip() == "灰色"]
    assert len(gray_members) == 1
    gray_groups = [g for g in after_add["groups"] if g["name"].strip() == "灰色"]
    assert len(gray_groups) == 1
    assert gray_groups[0]["id"] == gray_local
    assert c1 in gray_groups[0]["candidate_ids"]

    # Also verify select_roster merges an unlinked local group with a pre-existing regular.
    other = call("edit_shooters", op="create_roster", name="周六球局")["roster_id"]
    target_sid = call("edit_shooters", op="add_roster_member", roster_id=other, name="老陈")["added_member_id"]
    call("edit_shooters", op="select_roster", roster_id=rid)
    call("edit_shooters", op="create_group", name="老陈", candidate_ids=[c2])
    switched = call("edit_shooters", op="select_roster", roster_id=other)
    chen_groups = [g for g in switched["groups"] if g["name"] == "老陈"]
    assert len(chen_groups) == 1
    assert chen_groups[0]["id"] == target_sid
    assert c2 in chen_groups[0]["candidate_ids"]


def test_start_shooter_grouping_goals_falls_back_to_suspects_when_no_goals(project, monkeypatch):
    call, _, store, _ = project
    # Candidates in the fixture start as pending suspects with 0 confirmed goals.
    all_ids = {c["id"] for c in store.list_candidates()}
    _stub_vision(monkeypatch, {}, empty=all_ids)

    # Default scope="goals" must fall back to all_eligible instead of raising NO_SHOOTER_CANDIDATES.
    cp = _checkpoint(call, store, scope="goals")
    assert cp["scope"] == "all_eligible"
    assert cp["total"] == len(all_ids)

    # When truly zero eligible candidates exist, NO_SHOOTER_CANDIDATES is still raised.
    for cid in all_ids:
        store.review_candidate(cid, "excluded")
    with pytest.raises(ProtocolError) as err:
        call("start_shooter_grouping", scope="goals")
    assert err.value.code == "NO_SHOOTER_CANDIDATES"


def test_new_project_defaults_without_roster_while_existing_keeps_selection(project, tmp_path):
    call, service, _, _ = project
    pick_roster(call)
    old_rid = call("list_shooters")["roster_id"]
    assert old_rid is not None

    new_root = tmp_path / "fresh-project"
    service.handle("create_project", {"name": "fresh", "root_path": str(new_root)})
    fresh = service.handle("list_shooters", {"project_root": str(new_root)})
    assert fresh["roster_id"] is None
    assert any(r["id"] == old_rid for r in fresh["rosters"])
    assert call("list_shooters")["roster_id"] == old_rid


def test_likely_miss_excluded_from_scope_and_eligible_until_promoted_or_manual(project):
    from engine.python.basketball_engine import shooters

    call, _, store, _ = project
    alex, _ = pick_roster(call)
    c_zero, c_nocross, c_far, c_keep = [c["id"] for c in store.list_candidates()[:4]]

    with store.connect() as db:
        db.execute(
            "UPDATE candidates SET score=0.0, evidence_json=? WHERE id=?",
            (json.dumps({"rim_check": {"status": "skipped"}}), c_zero),
        )
        db.execute(
            "UPDATE candidates SET score=0.8, evidence_json=? WHERE id=?",
            (json.dumps({"rim_check": {"status": "unsure", "reason": "no_crossing"}}), c_nocross),
        )
        db.execute(
            "UPDATE candidates SET score=0.8, evidence_json=? WHERE id=?",
            (
                json.dumps({
                    "rim_check": {"status": "unsure", "reason": "no_entry"},
                    "overlay": {
                        "rim": {"center_x": 100, "rim_y": 100, "width": 20},
                        "trajectory": [{"x": 500, "y": 500}],
                    },
                }),
                c_far,
            ),
        )

    snap = call("list_shooters")
    by_id = {a["candidate_id"]: a for a in snap["assignments"]}
    assert by_id[c_zero]["eligible"] is False
    assert by_id[c_nocross]["eligible"] is False
    assert by_id[c_far]["eligible"] is False
    assert by_id[c_keep]["eligible"] is True

    # Manually promoting a likely_miss clip to goal makes it immediately eligible.
    store.review_candidate(c_nocross, "goal")
    assert next(a for a in call("list_shooters")["assignments"] if a["candidate_id"] == c_nocross)["eligible"] is True

    # Manually assigning a likely_miss clip preserves it in the shooter's group.
    assigned = call("edit_shooters", op="assign", candidate_ids=[c_zero], shooter_id=alex)
    alex_group = next(g for g in assigned["groups"] if g["id"] == alex)
    assert c_zero in alex_group["candidate_ids"]
    assert shooters.in_scope(
        next(c for c in store.list_candidates() if c["id"] == c_zero),
        "goals_and_suspect",
    ) is False
    assert shooters.in_scope(
        next(c for c in store.list_candidates() if c["id"] == c_zero),
        "all_eligible",
    ) is True


def test_goals_and_suspect_falls_back_when_only_folded_suspects_exist(project, monkeypatch):
    call, _, store, _ = project
    all_ids = [c["id"] for c in store.list_candidates()]
    with store.connect() as db:
        for cid in all_ids:
            db.execute(
                "UPDATE candidates SET score=0.0, evidence_json=? WHERE id=?",
                (json.dumps({"rim_check": {"status": "unsure", "reason": "no_crossing"}}), cid),
            )
    _stub_vision(monkeypatch, {all_ids[0]: _vec((0, 1))}, empty=set(all_ids[1:]))

    cp = _checkpoint(call, store, scope="goals_and_suspect")
    assert cp["scope"] == "all_eligible"
    assert cp["total"] == len(all_ids)
    assert cp["dropped_count"] == 0


def test_snapshot_scope_follows_last_completed_run_and_keeps_manual_assignments(project, monkeypatch):
    call, _, store, _ = project
    alex, _ = pick_roster(call)
    # Default before any completed job is goals_and_suspect.
    assert call("list_shooters")["scope"] == "goals_and_suspect"

    # c1000 is confirmed goal; c3000 is top suspect; c5000 is folded likely_miss.
    store.review_candidate("c1000", "goal")
    with store.connect() as db:
        db.execute(
            "UPDATE candidates SET score=0.0, evidence_json=? WHERE id='c5000'",
            (json.dumps({"rim_check": {"status": "unsure", "reason": "no_crossing"}}),),
        )
    _stub_vision(
        monkeypatch,
        {"c1000": _vec((0, 1)), "c3000": _vec((1, 1)), "c7000": _vec((2, 1))},
        empty={"c5000"},
    )

    # Run goals-only: snapshot scope becomes 'goals', unrun suspect c3000 is NOT eligible.
    cp_goals = _checkpoint(call, store, scope="goals")
    assert cp_goals["scope"] == "goals"
    snap_goals = call("list_shooters")
    assert snap_goals["scope"] == "goals"
    by_id = {a["candidate_id"]: a for a in snap_goals["assignments"]}
    assert by_id["c1000"]["eligible"] is True
    assert by_id["c3000"]["eligible"] is False
    assert by_id["c5000"]["eligible"] is False

    # Manually assigned suspect remains visible in its shooter group even while scope='goals'.
    assigned = call("edit_shooters", op="assign", candidate_ids=["c3000"], shooter_id=alex)
    assert "c3000" in next(g for g in assigned["groups"] if g["id"] == alex)["candidate_ids"]

    # Re-run goals_and_suspect: top suspect c3000 enters scope, folded likely_miss c5000 stays out.
    cp_mixed = _checkpoint(call, store, scope="goals_and_suspect")
    assert cp_mixed["scope"] == "goals_and_suspect"
    snap_mixed = call("list_shooters")
    assert snap_mixed["scope"] == "goals_and_suspect"
    by_id2 = {a["candidate_id"]: a for a in snap_mixed["assignments"]}
    assert by_id2["c1000"]["eligible"] is True
    assert by_id2["c3000"]["eligible"] is True
    assert by_id2["c5000"]["eligible"] is False


def test_remember_group_links_existing_member_and_reassigns_clips_manually(project, monkeypatch):
    from engine.python.basketball_engine import shooter_jobs

    call, _, store, _ = project
    monkeypatch.setattr(shooter_jobs, "run_adapter", fake_adapter)
    alex, _ = pick_roster(call)
    initial = group(call, store)
    (anon,) = initial["groups"]
    assert anon["anonymous"] and len(anon["candidate_ids"]) == 3
    refs = anon["candidate_ids"][:1]
    result = call(
        "edit_shooters",
        op="remember_group",
        shooter_id=anon["id"],
        name="Old Label",
        existing_member_id=alex,
        reference_candidate_ids=refs,
    )
    assert all(g["id"] != anon["id"] for g in result["groups"])
    alex_group = next(g for g in result["groups"] if g["id"] == alex)
    assert alex_group["anonymous"] is False
    assert set(alex_group["candidate_ids"]) == set(anon["candidate_ids"])
    by_id = {a["candidate_id"]: a for a in result["assignments"]}
    for cid in anon["candidate_ids"]:
        assert by_id[cid]["shooter_id"] == alex
        assert by_id[cid]["source"] == "manual"
    assert next(m for m in result["rosters"][0]["members"] if m["id"] == alex)["reference_count"] == 1
