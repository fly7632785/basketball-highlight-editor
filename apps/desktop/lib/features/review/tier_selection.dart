import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/project_state.dart';

const tierLabels = {'must': '进球', 'suspect': '疑似', 'excluded': '未进'};

// Only read the engine's classification; never duplicate its evidence rules here.
String candidateTier(Map<String, dynamic> candidate) {
  final tier = candidate['tier']?.toString();
  if (tierLabels.containsKey(tier)) return tier!;
  if (candidate['review_status'] == 'goal') return 'must';
  if (candidate['selection_status'] == 'excluded' ||
      candidate['review_status'] == 'excluded') {
    return 'excluded';
  }
  return 'suspect';
}

/// 标成「非投篮」的片段，不参与档位、导出和统计。
bool isCandidateNonShot(Map<String, dynamic> candidate) =>
    candidate['is_non_shot'] == true || candidate['non_shot_at'] != null;

/// 系统自动判定球未近筐的片段：留在未进视图底部折叠区，不计入命中率分母。
bool candidateNeverNearRim(Map<String, dynamic> candidate) =>
    !isCandidateNonShot(candidate) &&
    candidateTier(candidate) == 'excluded' &&
    candidate['tier_source'] != 'user' &&
    candidate['tier_reason']?.toString() == 'never_near_rim';

/// 仅返回显式标为 1 分或 3 分的分值；默认 2 分（null 或 2）返回 null（不贴标）。
int? candidateExplicitShotPoints(Map<String, dynamic> candidate) {
  final value = candidate['shot_points'];
  if (value is int && (value == 1 || value == 3)) return value;
  return null;
}

// Manual review can optimistically change the tier before the next engine read.
bool candidateLikelyMiss(Map<String, dynamic> candidate) =>
    candidateTier(candidate) == 'suspect' && candidate['likely_miss'] == true;

bool canMarkLikelyMiss(Map<String, dynamic> candidate) {
  final status = candidate['review_status'];
  return candidateLikelyMiss(candidate) &&
      candidate['tier_source'] != 'user' &&
      (status == null ||
          status == '' ||
          status == 'pending' ||
          (status == 'excluded' && candidate['review_reason'] == 'auto_rim_check'));
}

List<String> candidateTagIds(Map<String, dynamic> candidate) {
  final tags = candidate['tags'] ?? candidate['players'];
  if (tags is List) {
    return tags
        .whereType<Map>()
        .map((tag) => tag['id']?.toString())
        .whereType<String>()
        .toList();
  }
  final id = candidate['player_id']?.toString();
  return id == null || id.isEmpty ? [] : [id];
}

class TierSelection {
  TierSelection({Set<String> tiers = const {'must'}, Set<String>? tags})
    : tiers = Set.unmodifiable(tiers),
      tags = tags == null ? null : Set.unmodifiable(tags);
  final Set<String> tiers;
  final Set<String>? tags;
  bool matches(Map<String, dynamic> item) =>
      !isCandidateNonShot(item) &&
      tiers.contains(candidateTier(item)) &&
      (tags == null || candidateTagIds(item).any(tags!.contains));
  List<Map<String, dynamic>> apply(List<Map<String, dynamic>> items) =>
      items.where(matches).toList();
  TierSelection toggleTier(String tier) => TierSelection(
    tiers: tiers.contains(tier) ? ({...tiers}..remove(tier)) : {...tiers, tier},
    tags: tags,
  );
  TierSelection toggleTag(String id) {
    final next = {...?tags};
    next.contains(id) ? next.remove(id) : next.add(id);
    return TierSelection(tiers: tiers, tags: next.isEmpty ? null : next);
  }

  String get reviewTier =>
      tiers.length == 3 ? 'all' : 'tiers:${tiers.join(',')}';
  String get reviewTags => tags == null ? 'all' : 'players:${tags!.join(',')}';
}

// Scope follows the project, not the active video in a multi-video project.
final exportSelectionProvider = StateProvider<TierSelection>((ref) {
  ref.watch(projectProvider.select((s) => s.statistics?['project']?['id']));
  return TierSelection();
});

class ExportReviewSelection extends TierSelection {
  ExportReviewSelection(
    TierSelection selection, {
    this.candidateIds,
    this.includeNonShot = false,
  }) : super(tiers: selection.tiers, tags: selection.tags);

  // Shooter membership comes from the same engine snapshot as the export list.
  final Set<String>? candidateIds;
  final bool includeNonShot;
}

final exportReviewProvider = StateProvider<ExportReviewSelection?>((ref) {
  ref.watch(projectProvider.select((s) => s.statistics?['project']?['id']));
  return null;
});
