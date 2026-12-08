"""Conservative, project-local appearance matching from full-body shooter crops."""
import hashlib
from collections import defaultdict
from itertools import combinations

import cv2
import numpy as np


def describe(session, crop):
    if crop is None or crop.shape[0] < 40 or crop.shape[1] < 13:
        return None
    person = cv2.resize(crop, (128, 256))
    data = person.transpose(2, 0, 1)[None].astype(np.float32)
    vector = session.run(["reid_embedding"], {"data": data})[0].ravel()
    norm = np.linalg.norm(vector)
    if not np.isfinite(norm) or norm < 1e-8:
        return None
    # A mismatch in either clothing region can veto an otherwise close embedding.
    hsv = cv2.cvtColor(person, cv2.COLOR_BGR2HSV)
    palette = []
    for region in (hsv[70:142, 34:94], hsv[150:208, 35:93]):
        # Keep dark and light greys distinct; hue is meaningless on grey fabric.
        h, s, v = cv2.split(region)
        bins = np.where(s < 48, 12 + v.astype(int) // 64, h.astype(int) // 15)
        freq = np.bincount(bins.ravel(), minlength=16)
        palette.append(np.sqrt(freq / freq.sum()))
    # Keep only the interior of the clothing; background and faces should
    # not certify a name when there is just one confirmed reference.
    patch = cv2.cvtColor(person[68:206, 28:100], cv2.COLOR_BGR2GRAY)
    keypoints, descriptors = cv2.SIFT_create(nfeatures=100).detectAndCompute(patch, None)
    xy = np.float32([kp.pt for kp in keypoints])
    return vector / norm, palette, xy, descriptors


def affinity(a, b):
    if any(float(x @ y) < .64 for x, y in zip(a[1], b[1])):
        return -1.
    return float(a[0] @ b[0])


def garment_agrees(a, b):
    points, desc = a[2:]
    target, other = b[2:]
    if desc is None or other is None or min(len(desc), len(other)) < 8:
        return False
    matcher = cv2.BFMatcher()
    forward = matcher.knnMatch(desc, other, k=2)
    backward = matcher.knnMatch(other, desc, k=2)
    mutual = {m.queryIdx: m.trainIdx for m, n in backward if m.distance < .72 * n.distance}
    pairs = [(m.queryIdx, m.trainIdx) for m, n in forward
             if m.distance < .72 * n.distance and mutual.get(m.trainIdx) == m.queryIdx]
    if len(pairs) < 8:
        return False
    src, dst = (np.float32([pts[p[i]] for p in pairs]) for i, pts in enumerate((points, target)))
    affine, mask = cv2.estimateAffinePartial2D(src, dst, ransacReprojThreshold=3)
    if affine is None or mask.sum() < max(8, .75 * len(pairs)):
        return False
    # Repeated keypoints at one logo, background stripe or single seam are weak evidence.
    kept = src[mask.ravel().astype(bool)]
    return (np.ptp(kept[:, 0]) >= 22 and np.ptp(kept[:, 1]) >= 38
            and .65 <= np.linalg.norm(affine[:, 0]) <= 1.5)


def independent(a, b):
    if a.get("candidate_id") and a["candidate_id"] == b.get("candidate_id"):
        return False
    if (a.get("video_id") and a["video_id"] == b.get("video_id")
            and a.get("event_time_ms") is not None and b.get("event_time_ms") is not None):
        return abs(a["event_time_ms"] - b["event_time_ms"]) > 3000
    return True


def rank_feedback(shot, references):
    """Rank confirmed identities by the average of their two closest crops."""
    scores = defaultdict(list)
    for reference in references:
        if independent(shot, reference):
            scores[reference["shooter_id"]].append(float(shot["appearance"] @ reference["appearance"]))
    ranked = []
    for sid, values in scores.items():
        best = sorted(values, reverse=True)[:2]
        ranked.append((sum(best) / len(best), sid))
    return sorted(ranked, reverse=True)[:3]


_GROUP_AGREEMENT = .60
_RIVAL_MARGIN = .08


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
            if support[-1] < _GROUP_AGREEMENT:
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


def identify(rows, refs, check):
    """Rows and refs contain feature, candidate/source provenance; modify only job rows."""
    unmatched = []
    for row in rows:
        check()
        scores = defaultdict(list)
        for ref in refs:
            if independent(row, ref) and row.get("digest") != ref["digest"]:
                scores[ref["shooter_id"]].append((affinity(row["feature"], ref["feature"]), ref))
        candidates = []
        for who, matches in scores.items():
            matches.sort(key=lambda m: -m[0])
            if len(matches) == 1:
                score, ref = matches[0]
                # A second, geometrically verified cue is required for one-shot enrollment.
                if score >= .80 and garment_agrees(row["feature"], ref["feature"]):
                    candidates.append((score, who))
            for first, second in combinations(matches, 2):
                if second[0] < .55:
                    continue
                if independent(first[1], second[1]) and first[1]["digest"] != second[1]["digest"]:
                    candidates.append(((first[0] + second[0]) / 2, who))
                    break
        if candidates:
            score, who = max(candidates)
            rival = max((m[0] for other, seq in scores.items() if other != who for m in seq), default=-1)
            if score >= .65 and score - rival >= .10:
                row["shooter_id"] = who
                continue
        unmatched.append(row)

    # Complete linkage: all pairs in a group must independently pass. Compute
    # pair scores once; deterministic strongest pair first, including tied scores.
    by_id = {r["candidate_id"]: r for r in unmatched}
    group = {key: {key} for key in by_id}
    edges = []
    choices = defaultdict(list)
    neighbors = defaultdict(set)
    scores_by_id = {key: {} for key in by_id}
    for i, left in enumerate(unmatched):
        check()
        for right in unmatched[i + 1:]:
            if not independent(left, right):
                continue
            score = affinity(left["feature"], right["feature"])
            if score >= _GROUP_AGREEMENT - _RIVAL_MARGIN:
                a, b = left["candidate_id"], right["candidate_id"]
                scores_by_id[a][b] = scores_by_id[b][a] = score
            if score >= .70:
                a, b = sorted((left["candidate_id"], right["candidate_id"]))
                edges.append((-score, a, b))
                choices[a].append((score, b))
                choices[b].append((score, a))
                neighbors[a].add(b)
                neighbors[b].add(a)
    contested = set()
    for key, options in choices.items():
        best, first = max(options)
        if any(best - score < .08 and other != first and other not in neighbors[first]
               for score, other in options):
            contested.add(key)
    for _, a, b in sorted(edges):
        check()
        lhs, rhs = group[a], group[b]
        if a in contested or b in contested or lhs is rhs or not all(rhs <= neighbors[x] for x in lhs):
            continue
        merged = lhs | rhs
        for key in merged:
            group[key] = merged
    _recover_singletons(group, scores_by_id, check)
    for key, members in group.items():
        if len(members) > 1:
            token = hashlib.sha256("\0".join(sorted(members)).encode()).hexdigest()[:24]
            by_id[key]["group_key"] = token
