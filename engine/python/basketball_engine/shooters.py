"""Single-shooter decisions in project.db and opt-in identities in the local library."""

from __future__ import annotations

import hashlib
import json
import os
import sqlite3
import sys
from contextlib import contextmanager
from pathlib import Path

from .protocol import ProtocolError
from .storage import new_id
from .tiers import evidence_dict, filter_candidates, likely_miss

SHOOTER_SCOPES = ("goals", "goals_and_suspect", "all_eligible")
DEFAULT_SHOOTER_SCOPE = "goals_and_suspect"
# Bump when detector/ReID extraction changes so recorded "no clear portrait" results are retried.
SHOOTER_EXTRACT_VERSION = 2

PROJECT_SCHEMA = """
CREATE TABLE IF NOT EXISTS shooter_settings (
    singleton INTEGER PRIMARY KEY CHECK(singleton=1), roster_id TEXT, undo_json TEXT);
CREATE TABLE IF NOT EXISTS shooter_identities (
    id TEXT PRIMARY KEY, name TEXT NOT NULL, anonymous INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS shooter_local_groups (shooter_id TEXT PRIMARY KEY);
CREATE TABLE IF NOT EXISTS shooter_auto (
    candidate_id TEXT PRIMARY KEY REFERENCES candidates(id) ON DELETE CASCADE,
    shooter_id TEXT, preview TEXT, evidence TEXT);
CREATE TABLE IF NOT EXISTS shooter_appearance (
    candidate_id TEXT PRIMARY KEY REFERENCES shooter_auto(candidate_id) ON DELETE CASCADE,
    vector BLOB, confirmed INTEGER NOT NULL DEFAULT 0, rejected INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS shooter_manual (
    candidate_id TEXT PRIMARY KEY REFERENCES candidates(id) ON DELETE CASCADE,
    shooter_id TEXT, needs_recheck INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS shooter_empty (
    candidate_id TEXT PRIMARY KEY REFERENCES candidates(id) ON DELETE CASCADE,
    video_id TEXT NOT NULL, event_time_ms INTEGER NOT NULL,
    start_ms INTEGER NOT NULL, end_ms INTEGER NOT NULL,
    source_fingerprint TEXT, extract_version INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS shooter_orphans (
    id TEXT PRIMARY KEY, video_id TEXT NOT NULL, candidate_id TEXT NOT NULL,
    event_time_ms INTEGER NOT NULL, shooter_id TEXT NOT NULL, reason TEXT NOT NULL);
"""

LIBRARY_SCHEMA = """
CREATE TABLE IF NOT EXISTS lib.rosters(id TEXT PRIMARY KEY, name TEXT NOT NULL UNIQUE);
CREATE TABLE IF NOT EXISTS lib.members(
    id TEXT PRIMARY KEY, roster_id TEXT NOT NULL, name TEXT NOT NULL,
    import_name TEXT, UNIQUE(roster_id,name), UNIQUE(roster_id,import_name));
CREATE TABLE IF NOT EXISTS lib.refs(
    project_id TEXT NOT NULL, candidate_id TEXT NOT NULL, shooter_id TEXT NOT NULL,
    video_id TEXT NOT NULL, event_time_ms INTEGER NOT NULL, path TEXT NOT NULL,
    PRIMARY KEY(project_id,candidate_id));
CREATE TABLE IF NOT EXISTS lib.settings(singleton INTEGER PRIMARY KEY, roster_id TEXT);
"""


def library_dir():
    configured = os.environ.get("BHE_PROJECTS_ROOT")
    if configured:
        return Path(configured).expanduser().resolve() / ".bhe-shooters"
    if sys.platform == "darwin":
        base = Path.home() / "Library/Application Support"
    else:
        base = Path(os.getenv("LOCALAPPDATA") or os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share")
    return base / "BHE" / "Shooters"


def eligible(row, *, allow_excluded=False, include_likely_miss=None):
    if include_likely_miss is None:
        include_likely_miss = allow_excluded
    return (
        (allow_excluded or row["tier"] != "excluded")
        and (allow_excluded or row["review_status"] != "excluded")
        and row["tier_reason"] != "never_near_rim"
        and not row.get("is_non_shot")
        and (include_likely_miss or not is_low_evidence_suspect(row))
    )


def normalize_scope(scope=None):
    if scope is None:
        return DEFAULT_SHOOTER_SCOPE
    if isinstance(scope, str) and scope in SHOOTER_SCOPES:
        return scope
    raise ProtocolError("INVALID_REQUEST", f"不支持的投篮人识别范围: {scope}")


def is_low_evidence_suspect(row):
    if row.get("tier") != "suspect":
        return False
    if row.get("likely_miss") is True:
        return True
    ev = evidence_dict(row.get("evidence_json") or row.get("evidence"))
    if "score" not in ev and "score" in row:
        ev["score"] = row["score"]
    return likely_miss(ev)


def in_scope(row, scope=DEFAULT_SHOOTER_SCOPE):
    if scope == "all_eligible":
        return eligible(row, include_likely_miss=True)
    if not eligible(row):
        return False
    if scope == "goals":
        return row.get("tier") == "must"
    if scope == "goals_and_suspect":
        return row.get("tier") in {"must", "suspect"}
    raise ProtocolError("INVALID_REQUEST", f"不支持的投篮人识别范围: {scope}")


def require(condition, message, code="INVALID_REQUEST"):
    if not condition:
        raise ProtocolError(code, message)


def clean_name(value):
    require(isinstance(value, str) and value.strip(), "名称不能为空")
    return value.strip()


def feature_exists(db):
    return db.execute("SELECT 1 FROM sqlite_master WHERE name='shooter_settings'").fetchone() is not None


def invalidate_video(db, video_id):
    if feature_exists(db):
        db.execute(
            "DELETE FROM shooter_auto WHERE candidate_id IN (SELECT id FROM candidates WHERE video_id=?)",
            (video_id,),
        )
        # Projects last opened before this table existed only get it from shooters.session().
        if db.execute("SELECT 1 FROM sqlite_master WHERE name='shooter_empty'").fetchone():
            db.execute(
                "DELETE FROM shooter_empty WHERE candidate_id IN (SELECT id FROM candidates WHERE video_id=?)",
                (video_id,),
            )
        db.execute("UPDATE shooter_settings SET undo_json=NULL")


def clip_fingerprint(candidate, video):
    """What a recorded 'no clear portrait' result depends on."""
    return (
        int(candidate["event_time_ms"]),
        int(candidate["review_start_ms"]),
        int(candidate["review_end_ms"]),
        video.get("source_fingerprint") if video else None,
        SHOOTER_EXTRACT_VERSION,
    )


def known_empty_ids(db, candidates, videos):
    """Candidates already tried without a usable portrait whose clip and source are unchanged."""
    fingerprints = {v["id"]: v for v in videos}
    recorded = {
        r["candidate_id"]: (
            r["event_time_ms"], r["start_ms"], r["end_ms"], r["source_fingerprint"], r["extract_version"]
        )
        for r in db.execute("SELECT * FROM shooter_empty")
    }
    return {
        c["id"]
        for c in candidates
        if recorded.get(c["id"]) == clip_fingerprint(c, fingerprints.get(c["video_id"]))
    }


def record_empty(db, candidate, video):
    event, start, end, fingerprint, version = clip_fingerprint(candidate, video)
    db.execute(
        "INSERT OR REPLACE INTO shooter_empty VALUES(?,?,?,?,?,?,?)",
        (candidate["id"], candidate["video_id"], event, start, end, fingerprint, version),
    )


def retire_decisions(db, video_id, matches, reason):
    """Called inside the same transaction that replaces or deletes candidates."""
    if not feature_exists(db):
        return []
    rows = db.execute(
        """SELECT m.*, c.event_time_ms FROM shooter_manual m JOIN candidates c
                        ON c.id=m.candidate_id WHERE c.video_id=?""",
        (video_id,),
    ).fetchall()
    restore, retired = [], []
    for row in rows:
        old, owner = row["candidate_id"], row["shooter_id"]
        new = matches.get(old)
        if new:
            restore.append((new, owner, row["needs_recheck"] or int(bool(owner and new != old))))
        elif owner:
            db.execute(
                "INSERT INTO shooter_orphans VALUES(?,?,?,?,?,?)",
                (new_id("orphan"), video_id, old, row["event_time_ms"], owner, reason),
            )
        if old != new:
            retired.append((project_id(db), old))
    if retired and (library_dir() / "rosters.db").is_file():
        attach_library(db)
        db.executemany("DELETE FROM lib.refs WHERE project_id=? AND candidate_id=?", retired)
    db.execute("UPDATE shooter_settings SET undo_json=NULL")
    return restore


def attach_library(db):
    db.execute("ATTACH DATABASE ? AS lib", (str(library_dir() / "rosters.db"),))


@contextmanager
def session(store):
    library_dir().mkdir(parents=True, exist_ok=True)
    with store.connect() as db:
        attach_library(db)
        db.executescript(PROJECT_SCHEMA + LIBRARY_SCHEMA)
        db.execute("BEGIN IMMEDIATE")
        db.execute("INSERT OR IGNORE INTO shooter_settings(singleton,roster_id) VALUES(1,NULL)")
        yield db


def settings(db):
    return db.execute("SELECT * FROM shooter_settings WHERE singleton=1").fetchone()


def references(db):
    return [
        dict(row)
        for row in db.execute("""
        SELECT r.* FROM lib.refs r JOIN lib.members m ON m.id=r.shooter_id
        WHERE m.roster_id=(SELECT roster_id FROM shooter_settings WHERE singleton=1)
        ORDER BY r.shooter_id,r.project_id,r.candidate_id""")
        if Path(row["path"]).is_file()
    ]


def project_id(db):
    return db.execute("SELECT id FROM projects LIMIT 1").fetchone()[0]


def effective_rows(db):
    return db.execute("""
        SELECT c.id candidate_id, CASE WHEN m.candidate_id IS NOT NULL THEN
            CASE WHEN m.needs_recheck=0 THEN m.shooter_id END ELSE a.shooter_id END shooter_id,
            CASE WHEN m.candidate_id IS NOT NULL THEN 'manual'
                 WHEN a.shooter_id IS NOT NULL THEN 'auto' ELSE 'unknown' END source,
            coalesce(m.needs_recheck,0) needs_recheck,
            CASE WHEN m.needs_recheck THEN m.shooter_id END previous_shooter_id, a.preview, a.evidence,
            f.vector, f.confirmed, f.rejected
        FROM candidates c LEFT JOIN shooter_manual m ON c.id=m.candidate_id
        LEFT JOIN shooter_auto a ON c.id=a.candidate_id
        LEFT JOIN shooter_appearance f ON c.id=f.candidate_id""")


def identities(db):
    values = {r["id"]: dict(r) for r in db.execute("SELECT * FROM shooter_identities")}
    for row in db.execute("""SELECT id,name FROM lib.members WHERE
            roster_id=(SELECT roster_id FROM shooter_settings WHERE singleton=1)
            OR id IN (SELECT id FROM shooter_identities)"""):
        values[row["id"]] = {**dict(row), "anonymous": False}
    return values


def export_candidates(
    store,
    video_id,
    tiers,
    player_ids,
    tags=None,
    include_non_shot=False,
    display_names=None,
):
    with session(store) as db:
        people = identities(db)
        owners = {row["candidate_id"]: row["shooter_id"] for row in effective_rows(db)}
        # Validate tiers/tags with the same contract even when non-shots are included.
        filter_candidates([], tiers, tags)
        listed = store.list_candidates(video_id, include_non_shot=include_non_shot, connection=db)
        selected = None if player_ids is None else set(player_ids)
        allow_excluded = tiers is not None and "excluded" in tiers
        tag_ids = None if tags is None else set(tags)
        rows = []
        for candidate in listed:
            if candidate.get("is_non_shot"):
                if not include_non_shot:
                    continue
            elif tiers is not None and candidate["tier"] not in tiers:
                continue
            elif not eligible(
                candidate, allow_excluded=allow_excluded, include_likely_miss=True
            ):
                # Per-player export counts every assigned clip, including the
                # low-evidence suspects the review screen already shows.
                continue
            if tag_ids is not None and not tag_ids.intersection(tag["id"] for tag in candidate.get("tags", [])):
                continue
            sid = owners[candidate["id"]]
            if sid in people and (selected is None or sid in selected):
                override = (
                    display_names.get(sid)
                    if isinstance(display_names, dict)
                    else None
                )
                name = (
                    override.strip()
                    if isinstance(override, str) and override.strip()
                    else people[sid]["name"]
                )
                rows.append(
                    {
                        **candidate,
                        "shooter_id": sid,
                        "player_name": name,
                        "export_tags": [{"id": sid, "name": name}],
                    }
                )
        return rows


def shot_image_path(store, stored):
    """Resolve the project's stored crop on either desktop platform."""
    if not stored:
        return None
    recorded = Path(stored.replace("\\", "/"))
    if ".." in recorded.parts:
        return None
    try:
        path = (store.root / recorded).resolve()
    except (OSError, RuntimeError, ValueError):
        return None
    return path if path.is_relative_to(store.root / "artifacts/shooter/runs") else None


def effective_scope(db):
    row = db.execute(
        "SELECT checkpoint_json FROM jobs WHERE type='shooter_grouping' AND state='completed' "
        "ORDER BY created_at DESC, id DESC LIMIT 1"
    ).fetchone()
    if row and row["checkpoint_json"]:
        try:
            scope = json.loads(row["checkpoint_json"]).get("scope")
        except (TypeError, ValueError):
            scope = None
        if isinstance(scope, str) and scope in SHOOTER_SCOPES:
            return scope
    return DEFAULT_SHOOTER_SCOPE


def snapshot(store, db, candidates=None):
    if candidates is None:
        candidates = store.list_candidates(include_non_shot=True, connection=db)
    scope = effective_scope(db)
    people = identities(db)
    rows = {r["candidate_id"]: r for r in effective_rows(db)}
    groups, assignments = {}, []
    appearance = []
    colors = {}
    for candidate in candidates:
        row = rows[candidate["id"]]
        sid = row["shooter_id"]
        prior = row["previous_shooter_id"]
        preview = shot_image_path(store, row["preview"])
        has_image = preview is not None and preview.is_file()
        can_use_appearance = has_image and row["vector"] is not None and not row["rejected"]
        in_view = in_scope(candidate, scope)
        assignment = {
            "candidate_id": candidate["id"],
            "shooter_id": sid,
            "source": row["source"],
            "needs_recheck": bool(row["needs_recheck"]),
            "previous_shooter_id": prior,
            "previous_shooter_name": people.get(prior, {}).get("name"),
            "eligible": in_view,
            "preview_path": str(preview) if has_image else None,
            **({"preview_missing": True} if row["preview"] and not has_image else {}),
            **({"reference_rejected": True} if row["rejected"] else {}),
            **({"can_confirm_reference": True} if can_use_appearance and sid and not row["confirmed"] else {}),
            **json.loads(row["evidence"] or "{}"),
        }
        assignments.append(assignment)
        if can_use_appearance and assignment["eligible"]:
            appearance.append((candidate, row, assignment))
        if sid and sid in people and (
            row["source"] == "manual"
            or eligible(candidate, allow_excluded=True)
            or candidate.get("is_non_shot")
        ):
            group = groups.setdefault(
                sid, {**people[sid], "anonymous": bool(people[sid]["anonymous"]), "candidate_ids": []}
            )
            group["candidate_ids"].append(candidate["id"])
            color = assignment.get("shirt_color")
            if color:
                votes = colors.setdefault(sid, {})
                votes[color] = votes.get(color, 0) + 1
    # Explicit game groups and selected roster members can be used before recognition.
    for (sid,) in db.execute("SELECT shooter_id FROM shooter_local_groups ORDER BY rowid"):
        group = groups.pop(sid, None) or {**people[sid], "anonymous": False, "candidate_ids": []}
        groups[sid] = {**group, "local_group": True}
    # An unnamed group is named after the jersey most of its clips show. Ties go
    # to the alphabetically first colour so the label never flips between runs.
    for sid, group in groups.items():
        votes = colors.get(sid) or {}
        group["shirt_color"] = (
            min(votes.items(), key=lambda item: (-item[1], item[0]))[0] if votes else None
        )
    group_suggestions = add_suggestions(appearance, people, groups) if appearance else []
    rosters = {
        r["id"]: {**dict(r), "members": []} for r in db.execute("SELECT * FROM lib.rosters ORDER BY name")
    }
    images = {}
    for ref in db.execute(
        "SELECT project_id,candidate_id,shooter_id,path FROM lib.refs ORDER BY rowid"
    ):
        if Path(ref["path"]).is_file():
            images.setdefault(ref["shooter_id"], []).append(dict(ref))
    for r in db.execute("SELECT * FROM lib.members ORDER BY rowid"):
        refs = images.get(r["id"], [])
        rosters[r["roster_id"]]["members"].append(
            {
                "id": r["id"],
                "name": r["name"],
                "reference_path": refs[0]["path"] if refs else None,
                "reference_count": len(refs),
                "references": refs,
            }
        )
    current = settings(db)
    return {
        "scope": scope,
        "unsynced_members": unsynced_members(db, groups),
        "groups": list(groups.values()),
        "group_suggestions": group_suggestions,
        "assignments": assignments,
        "rosters": list(rosters.values()),
        "roster_id": current["roster_id"],
        "can_undo": bool(current["undo_json"]),
        "orphans": [
            {**dict(r), "previous_shooter_name": people.get(r["shooter_id"], {}).get("name")}
            for r in db.execute("SELECT * FROM shooter_orphans ORDER BY event_time_ms")
        ],
    }


def add_suggestions(appearance, people, groups=None):
    from numpy import frombuffer

    from .adapters.shooter_identity import rank_feedback, suggest_group_merges

    # "Live prototype": the same player keeps the same clothes within one game, so the
    # appearance of clips the user confirmed in this game (manual) is the primary evidence.
    # Machine-matched clips of this game (auto, e.g. from roster reference photos) only fill
    # in for players without any confirmed clip. Everything is recomputed from stored vectors,
    # so each snapshot reflects the latest confirmation without running a model.
    gallery, auto_gallery, pending = [], [], []
    manual_named_vecs = {}
    auto_named_vecs = {}
    anon_groups = {}
    for candidate, row, assignment in appearance:
        vec = frombuffer(row["vector"], dtype="<f4")
        shot = {
            "candidate_id": candidate["id"],
            "video_id": candidate["video_id"],
            "event_time_ms": candidate["event_time_ms"],
            "appearance": vec,
        }
        sid = assignment["shooter_id"]
        if sid in people:
            is_anon = bool(people[sid]["anonymous"])
            if not is_anon and row["source"] == "manual":
                gallery.append({**shot, "shooter_id": sid})
                manual_named_vecs.setdefault(sid, []).append(vec)
            elif not is_anon and row["source"] == "auto":
                auto_gallery.append({**shot, "shooter_id": sid})
                auto_named_vecs.setdefault(sid, []).append(vec)
            elif is_anon:
                entry = anon_groups.setdefault(
                    sid,
                    {
                        "vectors": [],
                        "clip_count": len(groups[sid]["candidate_ids"]) if groups and sid in groups else 0,
                    },
                )
                entry["vectors"].append(vec)
                if not entry["clip_count"]:
                    entry["clip_count"] = len(entry["vectors"])
        elif sid is None:
            pending.append((shot, assignment))
    gallery = gallery + [item for item in auto_gallery if item["shooter_id"] not in manual_named_vecs]
    if gallery:
        for shot, assignment in pending:
            ranked = rank_feedback(shot, gallery)
            if ranked:
                assignment["suggestions"] = [
                    {
                        **people[sid],
                        "shooter_id": sid,
                        "anonymous": bool(people[sid]["anonymous"]),
                        "similarity": float(score),
                        "score": round(float(score), 4),
                    }
                    for score, sid in ranked
                ]
    named_prototypes = {}
    for sid in set(manual_named_vecs) | set(auto_named_vecs):
        vecs = manual_named_vecs.get(sid) or auto_named_vecs.get(sid)
        if vecs:
            named_prototypes[sid] = {"name": people[sid]["name"], "vectors": vecs}
    return suggest_group_merges(anon_groups, named_prototypes)


def unsynced_members(db, groups):
    """Named players of this game that the selected roster does not know yet."""
    rid = settings(db)["roster_id"]
    if not rid:
        return []
    known_ids = {r[0] for r in db.execute("SELECT id FROM lib.members")}
    roster_names = {r[0] for r in db.execute("SELECT name FROM lib.members WHERE roster_id=?", (rid,))}
    result, seen = [], set()
    for sid, group in groups.items():
        if group.get("anonymous") or sid in known_ids or group["name"] in roster_names or group["name"] in seen:
            continue
        seen.add(group["name"])
        result.append({"id": sid, "name": group["name"], "clip_count": len(group["candidate_ids"])})
    return result


def _pick_best_reference_candidate(store, db, sid):
    """Pick the clearest non-rejected clip for a player to auto-save as reference."""
    rows = db.execute(
        """SELECT c.id, a.preview, f.vector, f.confirmed, f.rejected, m.candidate_id manual_id
           FROM candidates c
           LEFT JOIN shooter_manual m ON m.candidate_id=c.id AND m.needs_recheck=0
           LEFT JOIN shooter_auto a ON a.candidate_id=c.id
           LEFT JOIN shooter_appearance f ON f.candidate_id=c.id
           WHERE (CASE WHEN m.candidate_id IS NOT NULL THEN m.shooter_id ELSE a.shooter_id END)=?
             AND a.preview IS NOT NULL
             AND coalesce(f.rejected, 0)=0
           ORDER BY
             (f.vector IS NOT NULL AND length(f.vector) > 0) DESC,
             coalesce(f.confirmed, 0) DESC,
             (m.candidate_id IS NOT NULL) DESC,
             c.event_time_ms ASC""",
        (sid,),
    ).fetchall()
    for row in rows:
        path = shot_image_path(store, row["preview"])
        if path is not None and path.is_file() and path.stat().st_size > 0:
            return row["id"]
    return None


def _local_named_matches(db, name):
    """Return unlinked project-local named identity IDs matching stripped name."""
    norm = name.strip()
    if not norm:
        return []
    rows = db.execute(
        """SELECT id, name FROM shooter_identities
           WHERE anonymous=0 AND id NOT IN (SELECT id FROM lib.members)
           ORDER BY rowid"""
    ).fetchall()
    matched = []
    for row in rows:
        if row["name"].strip() != norm:
            continue
        sid = row["id"]
        used = db.execute(
            "SELECT 1 FROM shooter_manual WHERE shooter_id=? "
            "UNION ALL SELECT 1 FROM shooter_auto WHERE shooter_id=? "
            "UNION ALL SELECT 1 FROM shooter_local_groups WHERE shooter_id=? "
            "UNION ALL SELECT 1 FROM shooter_orphans WHERE shooter_id=? "
            "LIMIT 1",
            (sid, sid, sid, sid),
        ).fetchone()
        if used:
            matched.append(sid)
    return matched


def _repoint_identity(db, old_sid, new_sid):
    if old_sid == new_sid:
        return
    db.execute("UPDATE shooter_manual SET shooter_id=? WHERE shooter_id=?", (new_sid, old_sid))
    db.execute("UPDATE shooter_auto SET shooter_id=? WHERE shooter_id=?", (new_sid, old_sid))
    db.execute("UPDATE shooter_orphans SET shooter_id=? WHERE shooter_id=?", (new_sid, old_sid))
    db.execute("DELETE FROM shooter_local_groups WHERE shooter_id=?", (old_sid,))
    db.execute("DELETE FROM shooter_identities WHERE id=?", (old_sid,))


def _merge_local_groups_into_active_roster(db, rid):
    for member in db.execute("SELECT id, name FROM lib.members WHERE roster_id=?", (rid,)).fetchall():
        for local_sid in _local_named_matches(db, member["name"]):
            _repoint_identity(db, local_sid, member["id"])
            remember_identity(db, member["id"], member["name"], False)


def _backfill_references(store, db, rid):
    """Give roster members without a usable reference photo one from this project."""
    for row in db.execute(
        "SELECT id FROM lib.members WHERE roster_id=? ORDER BY rowid", (rid,)
    ).fetchall():
        sid = row["id"]
        if any(
            path and Path(path).is_file()
            for (path,) in db.execute("SELECT path FROM lib.refs WHERE shooter_id=?", (sid,))
        ):
            continue
        best_cid = _pick_best_reference_candidate(store, db, sid)
        if best_cid is None:
            continue
        try:
            save_reference(store, db, best_cid, sid)
        except ProtocolError:
            continue


def sync_roster_members(store, db, payload):
    """Append this game's new named players to the selected roster; never touch existing members."""
    rid = settings(db)["roster_id"]
    require(rid, "请先选择常用球友名单")
    wanted = payload.get("shooter_ids")
    require(wanted is None or isinstance(wanted, list) and all(isinstance(x, str) for x in wanted), "球友列表无效")
    added = []
    for item in snapshot(store, db)["unsynced_members"]:
        if wanted is not None and item["id"] not in wanted:
            continue
        db.execute(
            # No import name: an old member's stale import_name must not collide with it.
            "INSERT INTO lib.members(id,roster_id,name,import_name) VALUES(?,?,?,NULL)",
            (item["id"], rid, item["name"]),
        )
        best_cid = _pick_best_reference_candidate(store, db, item["id"])
        if best_cid is not None:
            try:
                save_reference(store, db, best_cid, item["id"])
            except ProtocolError:
                pass
        added.append(item["id"])
    _backfill_references(store, db, rid)
    return added


def select_roster(store, db, payload):
    rid = payload.get("roster_id")
    if "roster_name" in payload:
        name = clean_name(payload["roster_name"])
        members = payload.get("members")
        require(isinstance(members, list), "members 必须是名单成员列表")
        db.execute("INSERT OR IGNORE INTO lib.rosters VALUES(?,?)", (new_id("roster"), name))
        rid = db.execute("SELECT id FROM lib.rosters WHERE name=?", (name,)).fetchone()[0]
        for member in members:
            label = clean_name(member)
            db.execute(
                "INSERT OR IGNORE INTO lib.members VALUES(?,?,?,?)", (new_id("person"), rid, label, label)
            )
    else:
        require(
            "roster_id" in payload
            and (
                rid is None
                or isinstance(rid, str)
                and db.execute("SELECT id FROM lib.rosters WHERE id=?", (rid,)).fetchone()
            ),
            "名单不存在",
        )
    if rid != settings(db)["roster_id"]:
        # Named matches belong to the selected roster. Manual choices survive switching.
        db.execute(
            "UPDATE shooter_auto SET shooter_id=NULL WHERE shooter_id IN (SELECT id FROM lib.members)"
        )
    db.execute("UPDATE shooter_settings SET roster_id=?,undo_json=NULL", (rid,))
    db.execute("INSERT OR REPLACE INTO lib.settings VALUES(1,?)", (rid,))
    if rid is not None:
        _merge_local_groups_into_active_roster(db, rid)
        _backfill_references(store, db, rid)


def remember_identity(db, sid, name, anonymous=False):
    db.execute("INSERT OR REPLACE INTO shooter_identities VALUES(?,?,?)", (sid, name, int(anonymous)))


def previous(db, cid, *, assignment_only=False, shared_reference=True):
    manual = db.execute(
        "SELECT shooter_id,needs_recheck FROM shooter_manual WHERE candidate_id=?", (cid,)
    ).fetchone()
    item = {"candidate_id": cid, "manual": list(manual) if manual else None}
    if assignment_only:
        return item
    feedback = db.execute(
        "SELECT confirmed,rejected FROM shooter_appearance WHERE candidate_id=?", (cid,)
    ).fetchone()
    item["feedback"] = list(feedback) if feedback else None
    if shared_reference:
        ref = db.execute(
            "SELECT * FROM lib.refs WHERE project_id=? AND candidate_id=?", (project_id(db), cid)
        ).fetchone()
        item["ref"] = dict(ref) if ref else None
    return item


def save_reference(store, db, cid, sid):
    require(
        db.execute(
            "SELECT 1 FROM lib.members WHERE id=? AND roster_id=?", (sid, settings(db)["roster_id"])
        ).fetchone(),
        "请先关联到本场名单中的球友",
    )
    row = db.execute(
        """SELECT a.preview,f.rejected,c.video_id,c.event_time_ms FROM candidates c
                       LEFT JOIN shooter_auto a ON c.id=a.candidate_id
                       LEFT JOIN shooter_appearance f ON c.id=f.candidate_id WHERE c.id=?""",
        (cid,),
    ).fetchone()
    require(row and row["preview"], "该片段没有可留存的出手图", "SHOOTER_PREVIEW_UNAVAILABLE")
    require(not row["rejected"], "该出手图不能作为参考", "SHOOTER_PREVIEW_UNAVAILABLE")
    path = shot_image_path(store, row["preview"])
    require(
        path is not None and path.is_file(),
        "出手图已失效",
        "SHOOTER_PREVIEW_UNAVAILABLE",
    )
    data = path.read_bytes()
    require(data, "出手图为空", "SHOOTER_PREVIEW_UNAVAILABLE")
    target = library_dir() / (hashlib.sha256(data).hexdigest() + ".jpg")
    if not target.exists():
        # Serialized by the library transaction. Incomplete writes are never published.
        temp = target.with_suffix(".tmp")
        temp.write_bytes(data)
        temp.replace(target)
    db.execute(
        "INSERT OR REPLACE INTO lib.refs VALUES(?,?,?,?,?,?)",
        (project_id(db), cid, sid, row["video_id"], row["event_time_ms"], str(target)),
    )


def rename(db, sid, name):
    person = identities(db).get(sid)
    require(person, "投篮人不存在")
    try:
        db.execute("UPDATE lib.members SET name=? WHERE id=?", (name, sid))
    except sqlite3.IntegrityError as exc:
        raise ProtocolError("INVALID_REQUEST", "名单中已有同名球友") from exc
    remember_identity(db, sid, name)
    return [sid, person["name"], bool(person["anonymous"]), name]


def restore(db, change):
    if "created_group" in change:
        sid = change["created_group"]
        db.execute("DELETE FROM shooter_local_groups WHERE shooter_id=?", (sid,))
        db.execute("DELETE FROM shooter_identities WHERE id=?", (sid,))
    if "removed_group" in change:
        db.execute("INSERT INTO shooter_local_groups(rowid,shooter_id) VALUES(?,?)", change["removed_group"])
    if "orphan" in change:
        db.execute(
            """INSERT INTO shooter_orphans(id, video_id, candidate_id, event_time_ms, shooter_id, reason)
                      VALUES(:id,:video_id,:candidate_id,:event_time_ms,:shooter_id,:reason)""",
            change["orphan"],
        )
    if "rename" in change:
        sid, old, anonymous, expected = change["rename"]
        require(
            identities(db).get(sid, {}).get("name") == expected, "球友名称已被修改", "SHOOTER_RESULT_STALE"
        )
        rename(db, sid, old)
        remember_identity(db, sid, old, anonymous)
    for item in change.get("items", []):
        cid = item["candidate_id"]
        db.execute("DELETE FROM shooter_manual WHERE candidate_id=?", (cid,))
        if item["manual"] is not None:
            db.execute("INSERT INTO shooter_manual VALUES(?,?,?)", (cid, *item["manual"]))
        if "feedback" in item:
            confirmed, rejected = item["feedback"] or (0, 0)
            db.execute("UPDATE shooter_appearance SET confirmed=?,rejected=? WHERE candidate_id=?",
                       (confirmed, rejected, cid))
        if "ref" not in item:
            continue
        db.execute("DELETE FROM lib.refs WHERE project_id=? AND candidate_id=?", (project_id(db), cid))
        if item["ref"]:
            db.execute(
                """INSERT INTO lib.refs VALUES(:project_id,:candidate_id,:shooter_id,
                       :video_id,:event_time_ms,:path)""",
                item["ref"],
            )



def remember_group(store, db, payload):
    sid = payload.get("shooter_id")
    name = clean_name(payload.get("name"))
    rid = settings(db)["roster_id"]
    require(rid, "请先选择常用球友名单")
    people = identities(db)
    require(isinstance(sid, str) and sid in people, "投篮人不存在")
    refs = payload.get("reference_candidate_ids", [])
    target = payload.get("existing_member_id") or sid
    require(
        isinstance(refs, list)
        and all(isinstance(cid, str) for cid in refs)
        and 1 <= len(refs) <= 2
        and len(set(refs)) == len(refs),
        "请选择一至两张参考照",
    )
    target_row = None
    if payload.get("existing_member_id"):
        target_row = db.execute(
            "SELECT name FROM lib.members WHERE id=? AND roster_id=?", (target, rid)
        ).fetchone()
        require(target_row, "所选球友不在当前名单中")
        remember_identity(db, sid, name, people[sid]["anonymous"])
    else:
        existing = db.execute(
            "SELECT id FROM lib.members WHERE roster_id=? AND name=?", (rid, name)
        ).fetchone()
        require(
            existing is None or existing["id"] == sid,
            "该名单已有同名球友，请修改姓名或选择已有球友。",
            "ROSTER_NAME_CONFLICT",
        )
        try:
            db.execute(
                "INSERT INTO lib.members(id,roster_id,name,import_name) VALUES(?,?,?,NULL) "
                "ON CONFLICT(id) DO UPDATE SET roster_id=excluded.roster_id,name=excluded.name",
                (sid, rid, name),
            )
        except sqlite3.IntegrityError as exc:
            raise ProtocolError(
                "ROSTER_NAME_CONFLICT", "该名单已有同名球友，请修改姓名或选择已有球友。"
            ) from exc
        remember_identity(db, sid, name)
    rows = {r["candidate_id"]: r for r in effective_rows(db)}
    for cid in refs:
        require(cid in rows and rows[cid]["shooter_id"] == sid, "参考照必须来自当前球友分组")
        save_reference(store, db, cid, target)
    if target_row is not None and target != sid:
        for cid, row in rows.items():
            if row["shooter_id"] == sid:
                db.execute(
                    "INSERT OR REPLACE INTO shooter_manual(candidate_id,shooter_id,needs_recheck) VALUES(?,?,0)",
                    (cid, target),
                )
        db.execute("DELETE FROM shooter_local_groups WHERE shooter_id=?", (sid,))
        remember_identity(db, target, target_row["name"], False)
    return {"remembered": target}


def delete_reference(db, payload):
    sid = payload.get("shooter_id")
    project = payload.get("project_id")
    candidate = payload.get("candidate_id")
    row = db.execute(
        "SELECT path FROM lib.refs WHERE shooter_id=? AND project_id=? AND candidate_id=?",
        (sid, project, candidate),
    ).fetchone()
    require(row, "参考照已不存在", "SHOOTER_RESULT_STALE")
    db.execute(
        "DELETE FROM lib.refs WHERE shooter_id=? AND project_id=? AND candidate_id=?",
        (sid, project, candidate),
    )


def edit(store, payload):
    with session(store) as db:
        op = payload.get("op")
        if op == "select_roster":
            select_roster(store, db, payload)
        elif op == "create_roster":
            change = create_roster(store, db, payload)
        elif op == "rename_roster":
            change = rename_roster(db, payload)
        elif op == "delete_roster":
            change = delete_roster(db, payload)
        elif op == "add_roster_member":
            change = add_roster_member(db, payload)
        elif op == "remove_roster_member":
            change = remove_roster_member(db, payload)
        elif op == "delete_reference":
            delete_reference(db, payload)
        elif op == "sync_roster_members":
            synced = sync_roster_members(store, db, payload)
        elif op == "remember_group":
            change = remember_group(store, db, payload)
            db.execute("UPDATE shooter_settings SET undo_json=NULL")
        elif op == "undo":
            undo = settings(db)["undo_json"]
            require(undo, "没有可撤销的纠错")
            restore(db, json.loads(undo))
            db.execute("UPDATE shooter_settings SET undo_json=NULL")
        else:
            change = edit_people(store, db, op, payload)
            db.execute("UPDATE shooter_settings SET undo_json=?", (json.dumps(change),))
        result = snapshot(store, db)
        if op == "create_group":
            result["created_group_id"] = change["created_group"]
        if op == "sync_roster_members":
            result["synced_member_ids"] = synced
        if op == "add_roster_member":
            result["added_member_id"] = change["member_id"]
        return result


def rename_roster(db, payload):
    rid = payload.get("roster_id")
    require(
        isinstance(rid, str)
        and db.execute("SELECT 1 FROM lib.rosters WHERE id=?", (rid,)).fetchone(),
        "名单不存在",
    )
    name = clean_name(payload.get("name"))
    require(
        db.execute(
            "SELECT 1 FROM lib.rosters WHERE name=? AND id!=?", (name, rid)
        ).fetchone()
        is None,
        "已有同名名单，请换一个名称",
        "ROSTER_NAME_CONFLICT",
    )
    db.execute("UPDATE lib.rosters SET name=? WHERE id=?", (name, rid))
    return {"roster_id": rid}


def _preserve_local_identities(db, rows):
    """Keep project-level names/groups intact when a roster or regular is deleted."""
    for row in rows:
        sid = row["id"]
        has_project_ref = db.execute(
            "SELECT 1 FROM shooter_manual WHERE shooter_id=? "
            "UNION ALL SELECT 1 FROM shooter_auto WHERE shooter_id=? "
            "UNION ALL SELECT 1 FROM shooter_local_groups WHERE shooter_id=? "
            "UNION ALL SELECT 1 FROM shooter_orphans WHERE shooter_id=? "
            "LIMIT 1",
            (sid, sid, sid, sid),
        ).fetchone()
        if has_project_ref:
            remember_identity(db, sid, row["name"], False)


def delete_roster(db, payload):
    rid = payload.get("roster_id")
    require(
        isinstance(rid, str)
        and db.execute("SELECT 1 FROM lib.rosters WHERE id=?", (rid,)).fetchone(),
        "名单不存在",
    )
    rows = db.execute(
        "SELECT id,name FROM lib.members WHERE roster_id=?", (rid,)
    ).fetchall()
    _preserve_local_identities(db, rows)
    db.execute(
        "DELETE FROM lib.refs "
        "WHERE shooter_id IN (SELECT id FROM lib.members WHERE roster_id=?)",
        (rid,),
    )
    db.execute("DELETE FROM lib.members WHERE roster_id=?", (rid,))
    db.execute("DELETE FROM lib.rosters WHERE id=?", (rid,))
    if settings(db)["roster_id"] == rid:
        db.execute("UPDATE shooter_settings SET roster_id=NULL,undo_json=NULL")
        db.execute("INSERT OR REPLACE INTO lib.settings VALUES(1,NULL)")
    return {"roster_id": rid}


def add_roster_member(db, payload):
    rid = payload.get("roster_id")
    require(
        isinstance(rid, str)
        and db.execute("SELECT 1 FROM lib.rosters WHERE id=?", (rid,)).fetchone(),
        "名单不存在",
    )
    name = clean_name(payload.get("name"))
    require(
        db.execute(
            "SELECT 1 FROM lib.members WHERE roster_id=? AND name=?", (rid, name)
        ).fetchone()
        is None,
        "该名单已有同名球友，请修改姓名或选择已有球友。",
        "ROSTER_NAME_CONFLICT",
    )
    matches = _local_named_matches(db, name) if rid == settings(db)["roster_id"] else []
    sid = matches[0] if matches else new_id("person")
    try:
        db.execute(
            "INSERT INTO lib.members(id,roster_id,name,import_name) VALUES(?,?,?,NULL)",
            (sid, rid, name),
        )
    except sqlite3.IntegrityError as exc:
        raise ProtocolError(
            "ROSTER_NAME_CONFLICT", "该名单已有同名球友，请修改姓名或选择已有球友。"
        ) from exc
    if matches:
        for extra_sid in matches[1:]:
            _repoint_identity(db, extra_sid, sid)
        remember_identity(db, sid, name, False)
    return {"member_id": sid}


def remove_roster_member(db, payload):
    rid = payload.get("roster_id")
    sid = payload.get("shooter_id")
    row = (
        db.execute(
            "SELECT id,name FROM lib.members WHERE id=? AND roster_id=?", (sid, rid)
        ).fetchone()
        if isinstance(rid, str) and isinstance(sid, str)
        else None
    )
    require(row is not None, "球友不在这个名单中")
    _preserve_local_identities(db, [row])
    db.execute("DELETE FROM lib.refs WHERE shooter_id=?", (sid,))
    db.execute("DELETE FROM lib.members WHERE id=? AND roster_id=?", (sid, rid))
    return {"member_id": sid}


def create_roster(store, db, payload):
    name = clean_name(payload.get("name"))
    require(
        db.execute("SELECT 1 FROM lib.rosters WHERE name=?", (name,)).fetchone() is None,
        "已有同名名单，请换一个名称",
        "ROSTER_NAME_CONFLICT",
    )
    rid = new_id("roster")
    db.execute("INSERT INTO lib.rosters VALUES(?,?)", (rid, name))
    from_current_named = payload.get("from_current_named", False)
    require(isinstance(from_current_named, bool), "导入选项无效")
    previous = settings(db)["roster_id"]
    if from_current_named:
        # Only this game's live named groups: removed or merged identities keep a
        # row but are not players any more. A clip-less local group reports
        # anonymous=False whatever its identity says, so the identity decides.
        anonymous = {
            r[0] for r in db.execute("SELECT id FROM shooter_identities WHERE anonymous!=0")
        }
        for group in snapshot(store, db)["groups"]:
            sid = group.get("id")
            if not isinstance(sid, str) or group.get("anonymous") or sid in anonymous:
                continue
            if db.execute("SELECT 1 FROM lib.members WHERE id=?", (sid,)).fetchone():
                # lib.members.id is global: this player already belongs to another
                # roster. Give the new member a fresh id and move this project with
                # it; the other roster's row and photos stay untouched.
                fresh = new_id("person")
                _repoint_identity(db, sid, fresh)
                remember_identity(db, fresh, group["name"], False)
                sid = fresh
            db.execute(
                # No import name: it is only a legacy lookup key and NULL cannot
                # collide with an old member's stale one.
                "INSERT OR IGNORE INTO lib.members(id,roster_id,name,import_name)"
                " VALUES(?,?,?,NULL)",
                (sid, rid, group["name"]),
            )
    if previous is not None:
        # Switching rosters drops the old roster's automatic matches in this
        # project, exactly as selecting another roster does. Manual picks and the
        # new roster's own clips keep their player.
        db.execute(
            "UPDATE shooter_auto SET shooter_id=NULL WHERE shooter_id IN "
            "(SELECT id FROM lib.members WHERE roster_id!=?)",
            (rid,),
        )
    db.execute("UPDATE shooter_settings SET roster_id=?,undo_json=NULL", (rid,))
    db.execute("INSERT OR REPLACE INTO lib.settings VALUES(1,?)", (rid,))
    # The new roster only holds the imported players: each gets its clearest shot.
    _backfill_references(store, db, rid)
    return {"roster_id": rid}


def edit_people(store, db, op, payload):
    people = identities(db)
    rows = {r["candidate_id"]: r for r in effective_rows(db)}
    effective = {cid: r["shooter_id"] for cid, r in rows.items()}
    change = {}
    sid = payload.get("shooter_id")
    if op == "rename":
        require(isinstance(sid, str) and sid in people, "投篮人不存在")
        change["rename"] = rename(db, sid, clean_name(payload.get("name")))
        # Bind anonymous members to their newly named identity even on the next run.
        ids = [cid for cid, owner in effective.items() if owner == sid] if people[sid]["anonymous"] else []
    elif op == "remove_group":
        require(isinstance(sid, str) and sid in people, "投篮人不存在")
        ids = [cid for cid, row in rows.items() if sid in (row["shooter_id"], row["previous_shooter_id"])]
        local = db.execute(
            "SELECT rowid,shooter_id FROM shooter_local_groups WHERE shooter_id=?", (sid,)
        ).fetchone()
        require(ids or local, "候选已发生变化，请刷新", "SHOOTER_RESULT_STALE")
        if local:
            change["removed_group"] = list(local)
            db.execute("DELETE FROM shooter_local_groups WHERE shooter_id=?", (sid,))
        # Override automatic and manual owners in this project, including clips
        # currently excluded from review. Shared reference photos stay in the library.
        change["items"] = [previous(db, cid, assignment_only=True) for cid in ids]
        db.executemany("INSERT OR REPLACE INTO shooter_manual VALUES(?,NULL,0)", [(cid,) for cid in ids])
        return change
    elif op == "reject_reference":
        cid, rejected = payload.get("candidate_id"), payload.get("rejected")
        require(isinstance(cid, str) and cid in rows and rows[cid]["preview"] and isinstance(rejected, bool),
                "请选择有出手图的片段", "SHOOTER_PREVIEW_UNAVAILABLE")
        change["items"] = [previous(db, cid)]
        db.execute("""INSERT INTO shooter_appearance(candidate_id,rejected) VALUES(?,?)
                      ON CONFLICT(candidate_id) DO UPDATE SET rejected=excluded.rejected""", (cid, int(rejected)))
        if rejected:
            db.execute("DELETE FROM lib.refs WHERE project_id=? AND candidate_id=?", (project_id(db), cid))
        return change
    elif op == "save_reference":
        cid = payload.get("candidate_id")
        require(isinstance(cid, str) and effective.get(cid), "片段尚未关联球友")
        ids, sid = [cid], effective[cid]
    elif op == "restore_orphan":
        cid, oid = payload.get("candidate_id"), payload.get("orphan_id")
        require(isinstance(cid, str) and isinstance(oid, str), "请选择旧记录与目标片段")
        orphan = db.execute("SELECT * FROM shooter_orphans WHERE id=?", (oid,)).fetchone()
        require(orphan and orphan["shooter_id"] in people, "旧记录已发生变化", "SHOOTER_RESULT_STALE")
        require(
            cid in rows
            and rows[cid]["source"] == "unknown"
            and any(
                c["id"] == cid and eligible(c)
                for c in store.list_candidates(orphan["video_id"], connection=db)
            ),
            "请在原视频中选择尚未指定投篮人的可保留片段",
            "SHOOTER_RESULT_STALE",
        )
        ids, sid = [cid], orphan["shooter_id"]
        change["orphan"] = dict(orphan)
        db.execute("DELETE FROM shooter_orphans WHERE id=?", (oid,))
    elif op == "create_group":
        name = clean_name(payload.get("name"))
        ids = payload.get("candidate_ids", [])
        require(isinstance(ids, list) and all(isinstance(cid, str) and cid in rows for cid in ids),
                "候选已发生变化，请刷新", "SHOOTER_RESULT_STALE")
        sid = new_id("person")
        remember_identity(db, sid, name)
        db.execute("INSERT INTO shooter_local_groups VALUES(?)", (sid,))
        change["created_group"] = sid
    elif op == "assign":
        if "group_id" in payload:
            group = payload["group_id"]
            require(isinstance(group, str) and group in people, "球员组不存在")
            ids = [
                c["id"]
                for c in store.list_candidates(connection=db)
                if eligible(c, allow_excluded=True) and effective[c["id"]] == group
            ]
        else:
            ids = payload.get("candidate_ids")
        require(
            isinstance(ids, list) and ids and all(isinstance(cid, str) and cid in effective for cid in ids),
            "候选已发生变化，请刷新",
            "SHOOTER_RESULT_STALE",
        )
        ids = list(dict.fromkeys(ids))
        if "name" in payload:
            require("shooter_id" not in payload, "姓名和投篮人 ID 只能指定一个")
            name = clean_name(payload["name"])
            prior = rows[ids[0]]["previous_shooter_id"]
            if (
                prior
                and people.get(prior, {}).get("name") == name
                and all(rows[cid]["previous_shooter_id"] == prior for cid in ids)
            ):
                sid = prior
            else:
                sid = new_id("person")
                remember_identity(db, sid, name)
        else:
            require(
                "shooter_id" in payload and (sid is None or isinstance(sid, str) and sid in people),
                "投篮人不存在",
            )
            if sid:
                remember_identity(db, sid, people[sid]["name"], people[sid]["anonymous"])
    else:
        raise ProtocolError("INVALID_REQUEST", "不支持的投篮人操作")
    # Dragging into a game-only group leaves shared photos untouched, including on undo.
    shared_reference = op != "create_group"
    change["items"] = [previous(db, cid, shared_reference=shared_reference) for cid in ids]
    for cid in ids:
        db.execute("INSERT OR REPLACE INTO shooter_manual VALUES(?,?,0)", (cid, sid))
        if op in ("assign", "save_reference", "create_group"):
            db.execute("UPDATE shooter_appearance SET confirmed=? WHERE candidate_id=?", (int(bool(sid)), cid))
        if shared_reference:
            db.execute(
                "DELETE FROM lib.refs WHERE project_id=? AND candidate_id=? AND shooter_id IS NOT ?",
                (project_id(db), cid, sid),
            )
    ref = (
        payload.get("reference_candidate_id")
        if op == "assign"
        else payload.get("candidate_id")
        if op == "save_reference"
        else None
    )
    if ref is not None:
        require(ref in ids and sid, "参考图必须来自所选球友及片段")
        save_reference(store, db, ref, sid)
    return change
