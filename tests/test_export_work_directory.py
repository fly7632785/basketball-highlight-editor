import json
from pathlib import Path

import pytest

from engine.python.basketball_engine import service as module
from engine.python.basketball_engine.protocol import ProtocolError
from tests.test_export_job_validation import setup_export, wait_job


def test_merge_uses_selected_work_volume_and_publishes_on_target(tmp_path, monkeypatch):
    service, store, _, request = setup_export(tmp_path)
    work = tmp_path / "work" / "Temp"
    work.mkdir(parents=True)
    target = Path(request["output_path"])
    observed = []
    monkeypatch.setattr(service, "inspect_video", lambda _: {})

    def encode(candidates, directory, mode, output, **options):
        scratch = options.get("temp_dir")
        observed.append((scratch, output))
        clip_dir = scratch or directory
        clip_dir.mkdir(parents=True, exist_ok=True)
        clip = clip_dir / "clip.mp4"
        clip.write_bytes(b"scratch")
        output.write_bytes(b"finished")
        return dict(files=[str(output)], clip_files=[str(clip)], duration_ms=1000,
                    processing_ms=1, merged_overlap_count=0)

    monkeypatch.setattr(module, "export_goal_clips", encode)
    try:
        job = service.start_export({**request, "temp_dir": str(work)})["job"]
        assert wait_job(store, job["id"])["state"] == "completed"
    finally:
        service.shutdown()
    scratch, staged = observed[0]
    assert scratch is not None and scratch.is_relative_to(work)
    assert staged.parent == target.parent
    assert target.read_bytes() == b"finished"
    assert not list(work.iterdir())
    assert json.loads(store.get_job(job["id"])["checkpoint_json"])["temp_dir"] == str(work)
    assert store.list_exports(store.project()["id"])[0]["metadata"]["clip_files"] == []


def test_missing_explicit_work_volume_is_not_created_or_replaced(tmp_path):
    service, _, _, request = setup_export(tmp_path)
    missing = tmp_path / "disconnected" / "Temp"
    try:
        with pytest.raises(ProtocolError) as error:
            service.start_export({**request, "temp_dir": str(missing)})
        assert error.value.code == "WORK_DIRECTORY_UNAVAILABLE"
        assert not missing.exists()
        assert not Path(request["output_path"]).exists()
    finally:
        service.shutdown()


def test_retry_separate_export_does_not_require_old_temp(tmp_path, monkeypatch):
    service, store, _, request = setup_export(tmp_path)
    previous_temp = tmp_path / "unavailable"
    job = store.create_job(store.project()["id"], request["video_id"], "export", {
        "mode": "separate", "temp_dir": str(previous_temp),
    })
    store.update_job(job["id"], state="failed")
    monkeypatch.setattr(service, "start_export", lambda payload: payload)
    retry = {"project_root": str(store.root), "job_id": job["id"]}
    try:
        with pytest.raises(ProtocolError) as error:
            service.retry_export({**retry, "temp_dir": str(previous_temp)})
        assert error.value.code == "WORK_DIRECTORY_UNAVAILABLE"
        restarted = service.retry_export(retry)
        assert restarted["mode"] == "separate"
        assert "temp_dir" not in restarted
        assert not previous_temp.exists()
    finally:
        service.shutdown()
