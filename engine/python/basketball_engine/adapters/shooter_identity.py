"""Conservative, project-local appearance matching from full-body shooter crops."""
import hashlib
from collections import defaultdict
from itertools import combinations

import cv2
import numpy as np

_HSV_SOFT_THRESHOLD = 0.64
_HSV_PENALTY_WEIGHT = 0.35

# Thresholds calibrated (+0.04; +0.02 on group claim) for 3-frame fused ReID embeddings
# so multi-frame mean-pooling variance shrinkage does not increase cross-player merges.
_SEED_THRESHOLD = 0.74
_AVG_LINK_THRESHOLD = 0.71
_AVG_LINK_FLOOR = 0.62
_GROUP_AGREEMENT = 0.64
_RIVAL_MARGIN = 0.08

_DIRECT_MATCH_MIN = 0.69
_DIRECT_MATCH_SECOND_MIN = 0.59

_CENTROID_MERGE_COS = 0.71
_CENTROID_MERGE_AVG = 0.46
_CENTROID_MERGE_FLOOR = 0.30
_CENTROID_MERGE_MARGIN = 0.08
_CENTROID_COMPAT_COS = 0.66

GROUP_CLAIM_MIN_SCORE = 0.82
GROUP_CLAIM_MIN_MARGIN = 0.15
GROUP_CLAIM_MIN_SOFT = 0.74
SUGGESTION_MIN_SCORE = 0.55
GROUP_SUGGESTION_MIN_MARGIN = 0.06

# Upper-garment bins 0-11 are hue (h // 15), bins 12-15 are low-saturation
# greys ordered dark to bright: black, grey, grey, white.
_SHIRT_HUE_COLORS = (
    "red", "orange", "yellow", "green", "green", "green",
    "blue", "blue", "blue", "purple", "purple", "red",
)
_SHIRT_NEUTRAL_COLORS = ("black", "gray", "gray", "white")
_SHIRT_MIN_SHARE = 0.35
_SHIRT_MIN_LEAD = 0.10


def extract_palette(crop):
    """Compute upper/lower garment HSV Bhattacharyya histograms from a shooter crop."""
    if crop is None or crop.shape[0] < 40 or crop.shape[1] < 13:
        return None
    person = cv2.resize(crop, (128, 256))
    hsv = cv2.cvtColor(person, cv2.COLOR_BGR2HSV)
    palette = []
    for region in (hsv[70:142, 34:94], hsv[150:208, 35:93]):
        # Keep dark and light greys distinct; hue is meaningless on grey fabric.
        h, s, v = cv2.split(region)
        bins = np.where(s < 48, 12 + v.astype(int) // 64, h.astype(int) // 15)
        freq = np.bincount(bins.ravel(), minlength=16)
        palette.append(np.sqrt(freq / freq.sum()))
    return palette


def shirt_color(palette):
    """Dominant jersey colour of a shirt from extract_palette's upper histogram."""
    if not palette:
        return None
    try:
        bins = np.asarray(palette[0], dtype=np.float64).ravel()
    except (IndexError, TypeError, ValueError):
        return None
    if bins.size != 16 or not np.all(np.isfinite(bins)):
        return None
    # The histogram is stored as sqrt(frequency) so Bhattacharyya stays L2.
    shares = np.square(np.maximum(bins, 0.0))
    totals = {}
    for index, share in enumerate(shares):
        key = _SHIRT_HUE_COLORS[index] if index < 12 else _SHIRT_NEUTRAL_COLORS[index - 12]
        totals[key] = totals.get(key, 0.0) + float(share)
    ranked = sorted(totals.items(), key=lambda item: -item[1])
    if not ranked or ranked[0][1] < _SHIRT_MIN_SHARE:
        return None
    # Two-tone or washed-out jerseys have no honest name.
    if len(ranked) > 1 and ranked[0][1] - ranked[1][1] < _SHIRT_MIN_LEAD:
        return None
    return ranked[0][0]


def describe(session, crop):
    """Extract L2-normalized ReID embedding and garment HSV palette (SIFT removed: 0.2% hit rate)."""
    if crop is None or crop.shape[0] < 40 or crop.shape[1] < 13:
        return None
    person = cv2.resize(crop, (128, 256))
    data = person.transpose(2, 0, 1)[None].astype(np.float32)
    vector = session.run(["reid_embedding"], {"data": data})[0].ravel()
    norm = np.linalg.norm(vector)
    if not np.isfinite(norm) or norm < 1e-8:
        return None
    palette = extract_palette(person)
    if palette is None:
        return None
    return vector / norm, palette


def affinity(a, b):
    """Cosine similarity with continuous soft HSV garment penalty instead of a hard veto."""
    cos = float(a[0] @ b[0])
    penalty = sum(max(0.0, _HSV_SOFT_THRESHOLD - float(x @ y)) for x, y in zip(a[1], b[1]))
    return cos - _HSV_PENALTY_WEIGHT * penalty


def independent(a, b):
    if a.get("candidate_id") and a["candidate_id"] == b.get("candidate_id"):
        return False
    if (a.get("video_id") and a["video_id"] == b.get("video_id")
            and a.get("event_time_ms") is not None and b.get("event_time_ms") is not None):
        return abs(a["event_time_ms"] - b["event_time_ms"]) > 3000
    return True


def _unit_centroid(vectors):
    center = np.mean(vectors, axis=0)
    norm = float(np.linalg.norm(center))
    return center / norm if np.isfinite(norm) and norm >= 1e-8 else None


def _has_vector_feature(row):
    feat = row.get("feature")
    return isinstance(feat, tuple) and len(feat) >= 2 and isinstance(feat[0], np.ndarray)


def rank_feedback(shot, references, *, min_score=SUGGESTION_MIN_SCORE):
    """Rank confirmed identities by the average of their two closest crops."""
    scores = defaultdict(list)
    for reference in references:
        if independent(shot, reference):
            scores[reference["shooter_id"]].append(float(shot["appearance"] @ reference["appearance"]))
    ranked = []
    for sid, values in scores.items():
        best = sorted(values, reverse=True)[:2]
        score = sum(best) / len(best)
        if score >= min_score:
            ranked.append((score, sid))
    return sorted(ranked, reverse=True)[:3]


def suggest_group_merges(
    anon_groups,
    named_prototypes,
    *,
    min_score=SUGGESTION_MIN_SCORE,
    min_margin=GROUP_SUGGESTION_MIN_MARGIN,
):
    """Score anonymous group centroids against named player prototypes for UI one-click merge."""
    if not anon_groups or not named_prototypes:
        return []
    proto_centroids = {}
    for sid, info in named_prototypes.items():
        vecs = info.get("vectors") or []
        if not vecs:
            continue
        center = _unit_centroid(vecs)
        if center is not None:
            proto_centroids[sid] = (center, info["name"])
    if not proto_centroids:
        return []

    suggestions = []
    for gid, info in anon_groups.items():
        vecs = info.get("vectors") or []
        if not vecs:
            continue
        center = _unit_centroid(vecs)
        if center is None:
            continue
        scored = sorted(
            ((float(center @ p_vec), sid, name) for sid, (p_vec, name) in proto_centroids.items()),
            key=lambda item: (-item[0], item[1]),
        )
        top_score, top_sid, top_name = scored[0]
        second_score = scored[1][0] if len(scored) > 1 else 0.0
        margin = top_score - second_score
        if top_score >= min_score and margin >= min_margin:
            suggestions.append({
                "source_group_id": gid,
                "target_shooter_id": top_sid,
                "target_name": top_name,
                "score": round(float(top_score), 4),
                "margin": round(float(margin), 4),
                "clip_count": int(info.get("clip_count", len(vecs))),
            })
    suggestions.sort(key=lambda item: (-item["score"], item["source_group_id"], item["target_shooter_id"]))
    return suggestions


def _recover_singletons(groups, scores, check):
    # Two isolated crops may form a seed only when they independently prefer each
    # other over every incompatible alternative, including already grouped shots.
    nearest = {key: max(options, key=lambda peer: (options[peer], peer))
               for key, options in scores.items() if options}
    for a, b in nearest.items():
        check()
        if a >= b or nearest.get(b) != a or len(groups[a]) > 1 or len(groups[b]) > 1:
            continue
        score = scores[a][b]
        if score < .69:
            continue
        if any(score - value < _RIVAL_MARGIN and scores[other].get(peer, -1.) < _GROUP_AGREEMENT
               for key, other in ((a, b), (b, a))
               for peer, value in scores[key].items() if peer != other):
            continue
        groups[a] = groups[b] = {a, b}

    # Freeze seed membership. Newly admitted shots cannot vouch for further shots.
    seeds = {key: min(members) for key, members in groups.items() if len(members) > 1}
    proposals = []
    for key, options in scores.items():
        check()
        if key in seeds:
            continue
        for seed in {seeds[peer] for peer in options if peer in seeds}:
            members = groups[seed]
            support = sorted((options.get(peer, -1.) for peer in members), reverse=True)
            if len(support) < 2 or support[-1] < _GROUP_AGREEMENT:
                continue
            score = (support[0] + support[1]) / 2
            # An alternative seed or a conflicting individual with comparable
            # evidence makes the assignment ambiguous.
            if any(score - value < _RIVAL_MARGIN and
                   (peer in seeds or any(scores[peer].get(m, -1.) < _GROUP_AGREEMENT for m in members))
                   for peer, value in options.items() if peer not in members):
                continue
            proposals.append((-score, key, seed))
    for _, key, seed in sorted(proposals):
        check()
        members = groups[seed]
        if all(scores[key].get(peer, -1.) >= _GROUP_AGREEMENT for peer in members):
            members.add(key)
            groups[key] = members


def _merge_clusters_by_centroid(group, by_id, pair_scores, check):
    """Two-stage centroid merge reduces 2-3 clip fragmentation without chaining distinct players."""
    while True:
        check()
        reps = {min(members): members for members in group.values() if len(members) > 1}
        rep_ids = sorted(reps)
        if len(rep_ids) < 2:
            return
        centroids = {}
        for rid, members in reps.items():
            if not all(_has_vector_feature(by_id[m]) for m in members):
                return
            center = _unit_centroid([by_id[m]["feature"][0] for m in members])
            if center is None:
                return
            centroids[rid] = center
        best = None
        for i, ra in enumerate(rep_ids):
            for rb in rep_ids[i + 1:]:
                check()
                c_cos = float(centroids[ra] @ centroids[rb])
                if c_cos < _CENTROID_MERGE_COS:
                    continue
                cross = [pair_scores[(x, y)] for x in reps[ra] for y in reps[rb] if (x, y) in pair_scores]
                if not cross:
                    continue
                if (sum(cross) / len(cross)) < _CENTROID_MERGE_AVG or min(cross) < _CENTROID_MERGE_FLOOR:
                    continue
                # A third cluster mutually compatible with both ra and rb is another fragment
                # of the same player, not an incompatible rival.
                rivals = []
                for rc in rep_ids:
                    if rc in (ra, rb):
                        continue
                    sa = float(centroids[ra] @ centroids[rc])
                    sb = float(centroids[rb] @ centroids[rc])
                    if sa < _CENTROID_COMPAT_COS or sb < _CENTROID_COMPAT_COS:
                        rivals.append(max(sa, sb))
                if c_cos - max(rivals, default=-1.0) < _CENTROID_MERGE_MARGIN:
                    continue
                candidate = (c_cos, ra, rb)
                if best is None or candidate[0] > best[0]:
                    best = candidate
        if best is None:
            return
        _, ra, rb = best
        merged = reps[ra] | reps[rb]
        for key in merged:
            group[key] = merged


def _build_named_prototypes(all_refs, matched_rows):
    by_sid = defaultdict(list)
    for item in list(all_refs) + list(matched_rows):
        sid = item.get("shooter_id")
        if sid and _has_vector_feature(item):
            by_sid[sid].append(item)
    prototypes = {}
    for sid, items in by_sid.items():
        vec = _unit_centroid([item["feature"][0] for item in items])
        if vec is None:
            continue
        p0 = _unit_centroid([item["feature"][1][0] for item in items])
        p1 = _unit_centroid([item["feature"][1][1] for item in items])
        palette = [p0, p1] if (p0 is not None and p1 is not None) else None
        prototypes[sid] = (vec, palette, items)
    return prototypes


def _claim_clusters_by_centroid(reps, by_id, prototypes, check):
    """Second-pass group-centroid claiming against named prototypes and roster references."""
    if not prototypes:
        return set()
    claimed = set()
    for rid, members in sorted(reps.items()):
        check()
        if not all(_has_vector_feature(by_id[m]) for m in members):
            continue
        g_vec = _unit_centroid([by_id[m]["feature"][0] for m in members])
        if g_vec is None:
            continue
        g_p0 = _unit_centroid([by_id[m]["feature"][1][0] for m in members])
        g_p1 = _unit_centroid([by_id[m]["feature"][1][1] for m in members])
        g_palette = [g_p0, g_p1] if (g_p0 is not None and g_p1 is not None) else None

        scored = []
        for sid, (p_vec, p_palette, proto_items) in prototypes.items():
            # Require at least one prototype clip independent from and not identical to the cluster.
            has_independent = any(
                all(independent(by_id[m], ref) and by_id[m].get("digest") != ref.get("digest")
                    for m in members)
                for ref in proto_items
            )
            if not has_independent:
                continue
            cos = float(g_vec @ p_vec)
            soft = affinity((g_vec, g_palette), (p_vec, p_palette)) if (g_palette and p_palette) else cos
            scored.append((cos, soft, sid))
        if not scored:
            continue
        scored.sort(key=lambda entry: (-entry[0], entry[2]))
        top_cos, top_soft, top_sid = scored[0]
        second_cos = scored[1][0] if len(scored) > 1 else 0.0
        margin = top_cos - second_cos
        if (top_cos >= GROUP_CLAIM_MIN_SCORE
                and margin >= GROUP_CLAIM_MIN_MARGIN
                and top_soft >= GROUP_CLAIM_MIN_SOFT):
            claimed.add(rid)
            for key in members:
                by_id[key]["shooter_id"] = top_sid
    return claimed


def identify(rows, refs, check, *, prototypes=None):
    """Rows and refs contain feature, candidate/source provenance; modify only job rows."""
    all_refs = list(refs) + list(prototypes or [])
    unmatched = []
    matched = []
    for row in rows:
        check()
        scores = defaultdict(list)
        for ref in all_refs:
            if independent(row, ref) and row.get("digest") != ref.get("digest"):
                scores[ref["shooter_id"]].append((affinity(row["feature"], ref["feature"]), ref))
        candidates = []
        for who, matches in scores.items():
            matches.sort(key=lambda m: -m[0])
            for first, second in combinations(matches, 2):
                if second[0] < _DIRECT_MATCH_SECOND_MIN:
                    continue
                if independent(first[1], second[1]) and first[1].get("digest") != second[1].get("digest"):
                    candidates.append(((first[0] + second[0]) / 2, who))
                    break
        if candidates:
            score, who = max(candidates)
            rival = max((m[0] for other, seq in scores.items() if other != who for m in seq), default=-1)
            if score >= _DIRECT_MATCH_MIN and score - rival >= .10:
                row["shooter_id"] = who
                matched.append(row)
                continue
        unmatched.append(row)

    # Stage 1: Average-linkage clustering with minimum-pair floor + contested guard.
    by_id = {r["candidate_id"]: r for r in unmatched}
    group = {key: {key} for key in by_id}
    edges = []
    choices = defaultdict(list)
    neighbors = defaultdict(set)
    pair_scores = {}
    scores_by_id = {key: {} for key in by_id}
    for i, left in enumerate(unmatched):
        check()
        for right in unmatched[i + 1:]:
            if not independent(left, right):
                continue
            score = affinity(left["feature"], right["feature"])
            a, b = left["candidate_id"], right["candidate_id"]
            pair_scores[(a, b)] = pair_scores[(b, a)] = score
            if score >= _GROUP_AGREEMENT - _RIVAL_MARGIN:
                scores_by_id[a][b] = scores_by_id[b][a] = score
            if score >= _SEED_THRESHOLD:
                lo, hi = sorted((a, b))
                edges.append((-score, lo, hi))
                choices[lo].append((score, hi))
                choices[hi].append((score, lo))
                neighbors[lo].add(hi)
                neighbors[hi].add(lo)
    contested = set()
    for key, options in choices.items():
        best, first = max(options)
        if any(best - score < _RIVAL_MARGIN and other != first and other not in neighbors[first]
               for score, other in options):
            contested.add(key)
    for _, a, b in sorted(edges):
        check()
        lhs, rhs = group[a], group[b]
        if a in contested or b in contested or lhs is rhs:
            continue
        cross = [pair_scores[(x, y)] for x in lhs for y in rhs if (x, y) in pair_scores]
        if not cross or min(cross) < _AVG_LINK_FLOOR or (sum(cross) / len(cross)) < _AVG_LINK_THRESHOLD:
            continue
        merged = lhs | rhs
        for key in merged:
            group[key] = merged

    _recover_singletons(group, scores_by_id, check)
    _merge_clusters_by_centroid(group, by_id, pair_scores, check)

    reps = {min(members): members for members in group.values() if len(members) > 1}
    named_prototypes = _build_named_prototypes(all_refs, matched)
    claimed = _claim_clusters_by_centroid(reps, by_id, named_prototypes, check)

    for rid, members in reps.items():
        if rid in claimed:
            continue
        token = hashlib.sha256("\0".join(sorted(members)).encode()).hexdigest()[:24]
        for key in members:
            by_id[key]["group_key"] = token
