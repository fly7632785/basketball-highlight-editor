import shutil
from pathlib import Path
from stat import FILE_ATTRIBUTE_REPARSE_POINT

import pytest

from engine.python.basketball_engine import service as engine_module
from engine.python.basketball_engine.protocol import ProtocolError
from engine.python.basketball_engine.service import EngineService


@pytest.fixture
def project_paths(tmp_path, monkeypatch):
    base = tmp_path.resolve()
    visible = base / "visible"
    visible.mkdir()
    library = base / "original"
    project = library / "game"
    engine = EngineService()
    engine.create_project({"root_path": str(project), "name": "Fixture game"})
    leaf = visible / "linked-game"
    ancestor = base / "linked-library"
    try:
        leaf.symlink_to(project, target_is_directory=True)
        ancestor.symlink_to(library, target_is_directory=True)
    except OSError as exc:
        pytest.skip(f"Directory symlinks unavailable: {exc}")
    deleted = []
    monkeypatch.setattr(shutil, "rmtree", deleted.append)
    yield engine, project, leaf, ancestor, deleted
    engine.shutdown()


def test_linked_project_can_open_and_stays_protected_until_found_directly(project_paths):
    engine, project, leaf, ancestor, _ = project_paths
    for root, origin in [(leaf.parent, leaf), (ancestor, ancestor / project.name)]:
        (row,) = engine.list_recent_projects({"roots": [str(root)]})["projects"]
        assert row["project_root"] == str(origin)
        assert row["canonical_project_root"] == str(project)
        assert row["project_path_redirected"] is True
        assert engine.open_project({"project_root": row["project_root"]})["project"]["name"] == "Fixture game"

    roots = [str(leaf.parent), str(ancestor), str(project.parent)]
    for order in (roots, roots[::-1]):
        (row,) = engine.list_recent_projects({"roots": order})["projects"]
        assert row["project_root"] == str(project)
        assert row["project_path_redirected"] is False


def test_delete_refuses_directory_symlink_in_ancestor(project_paths):
    engine, project, leaf, ancestor, deleted = project_paths
    before = (project / "project.db").read_bytes()
    for path in [leaf, ancestor / project.name]:
        with pytest.raises(ProtocolError) as error:
            engine.delete_project({"project_root": str(path)})
        assert error.value.code == "PROJECT_PATH_REDIRECTED"
    assert deleted == []
    assert (project / "project.db").read_bytes() == before


def test_windows_reparse_attributes_protect_leaf_and_ancestors(project_paths, monkeypatch):
    engine, project, leaf, ancestor, deleted = project_paths
    # Model the native attribute probe while Python's symlink predicate misses a junction.
    monkeypatch.setattr(Path, "is_symlink", lambda self: False)
    monkeypatch.setattr(
        engine_module, "_windows_file_attributes",
        lambda path: FILE_ATTRIBUTE_REPARSE_POINT if path in (leaf, ancestor) else 0,
        raising=False,
    )
    for root, origin in [(leaf.parent, leaf), (ancestor, ancestor / project.name)]:
        (row,) = engine.list_recent_projects({"roots": [str(root)]})["projects"]
        assert row["project_root"] == str(origin)
        assert row["project_path_redirected"] is True
        with pytest.raises(ProtocolError) as error:
            engine.delete_project({"project_root": row["project_root"]})
        assert error.value.code == "PROJECT_PATH_REDIRECTED"
    assert deleted == []
    assert engine.delete_project({"project_root": str(project)})["deleted"] is True
    assert deleted == [project]
    assert (project / "project.db").is_file()


@pytest.mark.parametrize("late", [False, True])
def test_delete_rechecks_path_and_refuses_unverifiable_attributes(project_paths, monkeypatch, late):
    engine, project, _, _, deleted = project_paths
    unavailable = not late

    def attributes(path):
        if path == project and unavailable:
            raise PermissionError("synthetic metadata failure")
        return 0

    def nested_check(_):
        nonlocal unavailable
        unavailable = True

    monkeypatch.setattr(engine_module, "_windows_file_attributes", attributes, raising=False)
    monkeypatch.setattr(engine, "_reject_nested_projects", nested_check)
    with pytest.raises(ProtocolError) as error:
        engine.delete_project({"project_root": str(project)})
    assert error.value.code == "PROJECT_PATH_REDIRECTED"
    assert deleted == []
    assert (project / "project.db").is_file()
