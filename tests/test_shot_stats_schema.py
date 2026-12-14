"""非投篮标记（non_shot_at）与投篮分值（shot_points）的存储契约。"""
import hashlib
import json
import sqlite3
from concurrent.futures import ThreadPoolExecutor

import pytest

from engine.python.basketball_engine.protocol import ProtocolError
from engine.python.basketball_engine.storage import ProjectStore
from tests.test_tiers import project, row  # noqa: F401  (fixture)


def _drop_stats_columns(store):
    with sqlite3.connect(store.db_path) as db:
        db.execute('ALTER TABLE candidate_reviews DROP COLUMN non_shot_at')
        db.execute('ALTER TABLE candidate_reviews DROP COLUMN shot_points')


def _review_columns(store):
    with sqlite3.connect(store.db_path) as db:
        return {r[1] for r in db.execute('PRAGMA table_info(candidate_reviews)')}


def test_legacy_project_migrates_idempotently_under_concurrent_first_open(project):
    _, store, _, a, _ = project
    store.review_candidate('c1', 'goal', reason='made')
    store.set_candidate_players('c1', [a])
    before = {c['id']: (c['tier'], c['review_status'], [t['id'] for t in c['tags']]) for c in store.list_candidates()}
    _drop_stats_columns(store)
    assert 'non_shot_at' not in _review_columns(store)

    with ThreadPoolExecutor(4) as pool:
        results = list(pool.map(lambda _: ProjectStore(store.root).list_candidates(), range(4)))

    assert {'non_shot_at', 'shot_points'} <= _review_columns(store)
    for listed in results:
        assert all(c['non_shot_at'] is None and c['is_non_shot'] is False and c['shot_points'] is None for c in listed)
        assert {c['id']: (c['tier'], c['review_status'], [t['id'] for t in c['tags']]) for c in listed} == before
    ProjectStore(store.root).list_candidates()  # 第二次打开不再迁移，也不报重复列


def test_non_shot_is_lossless_and_hidden_from_internal_consumers(project):
    service, store, _, a, _ = project
    store.set_candidate_players('c1', [a])
    store.review_candidate('c1', 'goal', reason='made')
    store.set_candidates_shot_points(['c1'], 3)
    store.review_candidate('c2', 'excluded', reason='rim_out')
    original = {c['id']: c for c in store.list_candidates()}

    result = store.set_candidates_non_shot(['c1', 'c2'], True)
    assert result['updated'] == 2 and result['non_shot'] is True and result['non_shot_at']

    assert store.list_candidates() == []
    everything = {c['id']: c for c in store.list_candidates(include_non_shot=True)}
    assert all(c['is_non_shot'] and c['non_shot_at'] == result['non_shot_at'] for c in everything.values())
    root = str(store.root)
    default = service.list_candidates(dict(project_root=root))['candidates']
    assert {c['id'] for c in default} == {'c1', 'c2'} and all(c['is_non_shot'] for c in default)
    for tiers in (['must'], ['must', 'suspect', 'excluded']):
        assert service.list_candidates(dict(project_root=root, tiers=tiers))['candidates'] == []
    with pytest.raises(ProtocolError) as error:
        service._export_candidate_snapshot(store, None, dict(tiers=['must', 'suspect', 'excluded']))
    assert error.value.code == 'NO_EXPORT_CANDIDATES'

    store.set_candidates_non_shot(['c1', 'c2'], False)
    restored = {c['id']: c for c in store.list_candidates()}
    for cid, old in original.items():
        new = restored[cid]
        assert new['non_shot_at'] is None and new['is_non_shot'] is False
        for key in ('tier', 'tier_reason', 'tier_source', 'review_status', 'review_reason', 'shot_points'):
            assert new[key] == old[key], key
        assert [t['id'] for t in new['tags']] == [t['id'] for t in old['tags']]
    assert restored['c1']['shot_points'] == 3
    assert restored['c1']['review_status'] == 'goal' and restored['c2']['review_status'] == 'excluded'


def test_non_shot_batch_is_atomic_and_audited(project):
    _, store, _, _, _ = project
    with pytest.raises(LookupError):
        store.set_candidates_non_shot(['c1', 'missing'], True)
    assert [c['id'] for c in store.list_candidates()] == ['c1', 'c2']
    for bad in ([], 'c1', [''], [1]):
        with pytest.raises(ValueError):
            store.set_candidates_non_shot(bad, True)
    for bad in ('true', 1, None):
        with pytest.raises(ValueError):
            store.set_candidates_non_shot(['c1'], bad)
    store.set_candidates_non_shot(['c1', 'c1'], True)
    with store.connect() as db:
        events = db.execute("SELECT payload_json FROM audit_events WHERE event_type='set_candidates_non_shot'").fetchall()
    assert [json.loads(e[0])['candidate_ids'] for e in events] == [['c1']]


@pytest.mark.parametrize('bad', [0, 4, -1, '2', True, False, 2.5])
def test_shot_points_rejects_invalid_values(project, bad):
    service, store, _, _, _ = project
    with pytest.raises(ValueError):
        store.set_candidates_shot_points(['c1'], bad)
    with pytest.raises(ProtocolError) as error:
        service.handle('set_candidates_shot_points', dict(project_root=str(store.root), candidate_id='c1', shot_points=bad))
    assert error.value.code == 'INVALID_REQUEST'
    assert store.list_candidates()[0]['shot_points'] is None


def test_shot_points_roundtrip_keeps_review_state_and_tags(project):
    service, store, _, a, _ = project
    root = str(store.root)
    for value in (1, 2, 3, None):
        service.handle('set_candidates_shot_points', dict(project_root=root, candidate_ids=['c1', 'c2'], shot_points=value))
        assert [c['shot_points'] for c in store.list_candidates()] == [value, value]
    store.set_candidates_shot_points(['c1'], 3)
    pending = store.list_candidates()[0]
    assert pending['review_status'] == 'pending' and pending['tier'] == 'suspect'
    store.set_candidate_players('c1', [a])
    store.review_candidate('c1', 'excluded', reason='rim_out')
    after = store.list_candidates()[0]
    assert after['shot_points'] == 3 and [t['id'] for t in after['tags']] == [a]
    store.set_candidates_shot_points(['c1'], None)
    assert store.list_candidates()[0]['review_status'] == 'excluded'
    with pytest.raises(ProtocolError):
        service.handle('set_candidates_shot_points', dict(project_root=root, candidate_ids=['c1']))


def test_reanalysis_inherits_non_shot_and_shot_points_by_nearest_event(project):
    _, store, video, _, _ = project
    store.replace_candidates(video['id'], [row('o1', 5000), row('o2', 12000)])
    store.set_candidates_non_shot(['o1'], True)
    store.set_candidates_shot_points(['o1', 'o2'], 3)
    stamp = next(c for c in store.list_candidates(include_non_shot=True) if c['id'] == 'o1')['non_shot_at']

    # 5400 离 o1 400ms；12300 离 o2 300ms；20000 离任何旧事件都超过 2s。
    store.replace_candidates(video['id'], [row('n1', 5400), row('n2', 12300), row('n3', 20000)])
    listed = {c['id']: c for c in store.list_candidates(include_non_shot=True)}
    assert (listed['n1']['non_shot_at'], listed['n1']['shot_points']) == (stamp, 3)
    assert (listed['n2']['non_shot_at'], listed['n2']['shot_points']) == (None, 3)
    assert (listed['n3']['non_shot_at'], listed['n3']['shot_points']) == (None, None)


def test_statistics_exclude_non_shot(project):
    _, store, _, _, _ = project
    store.review_candidate('c1', 'goal')
    assert store.statistics()['candidate_count'] == 2
    store.set_candidates_non_shot(['c1'], True)
    stats = store.statistics()
    assert (stats['candidate_count'], stats['goal_count'], stats['included_count']) == (1, 0, 1)


def test_recent_context_filters_non_shot_and_stays_read_only_on_unmigrated_db(project):
    service, store, _, _, _ = project
    store.review_candidate('c1', 'goal')
    store.set_candidates_non_shot(['c1'], True)

    def recent():
        item, = service.handle('list_recent_projects', dict(roots=[str(store.root.parent)]))['projects']
        return item['statistics']

    assert recent()['candidate_count'] == 1 and recent()['goal_count'] == 0

    store.set_candidates_non_shot(['c1'], False)
    _drop_stats_columns(store)
    snapshot = hashlib.sha256(store.db_path.read_bytes()).hexdigest(), store.db_path.stat().st_mtime_ns
    assert recent()['candidate_count'] == 2 and recent()['goal_count'] == 1
    assert (hashlib.sha256(store.db_path.read_bytes()).hexdigest(), store.db_path.stat().st_mtime_ns) == snapshot
    assert 'non_shot_at' not in _review_columns(store)
