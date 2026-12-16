import 'package:bhe_core/bhe_core.dart';

import '../review_tiers/mobile_tiers.dart';

class TopScoringTagHighlight {
  const TopScoringTagHighlight({
    required this.name,
    required this.points,
    required this.made,
  });

  final String name;
  final int points;
  final int made;
}

class PrimaryScoringHighlight {
  const PrimaryScoringHighlight({
    required this.shotPoints,
    required this.points,
    required this.made,
    required this.pointShare,
  });

  final int shotPoints;
  final int points;
  final int made;
  final double pointShare;
}

class MadeStreakHighlight {
  const MadeStreakHighlight({
    required this.count,
    required this.startMs,
    required this.endMs,
  });

  final int count;
  final int startMs;
  final int endMs;
}

class HotPeriodHighlight {
  const HotPeriodHighlight({
    required this.startMinute,
    required this.endMinute,
    required this.count,
  });

  final int startMinute;
  final int endMinute;
  final int count;
}

class MobileGameHighlights {
  const MobileGameHighlights({
    this.topTag,
    this.primaryScoring,
    this.longestStreak,
    this.hottestPeriod,
  });

  static const empty = MobileGameHighlights();

  /// 最高分标签：仅当存在带分标签且得分 > 0 时非空。
  final TopScoringTagHighlight? topTag;

  /// 主要得分方式：总得分 > 0 时非空，用于在无带分标签时展示。
  final PrimaryScoringHighlight? primaryScoring;

  /// 全场最长连进：按有效出手时间顺序连续进球且 >= 2 球时非空。
  final MadeStreakHighlight? longestStreak;

  /// 火力最旺时段：每段进球数最多的时段，仅当 count > 0 时非空。
  final HotPeriodHighlight? hottestPeriod;

  bool get isEmpty =>
      topTag == null &&
      primaryScoring == null &&
      longestStreak == null &&
      hottestPeriod == null;
}

/// 导出页「比赛数据」的统计。只读审核结果，不写盘，不进修改管道。
///
/// 命中率只算有效出手：进球（[madeCount]）加上没进（[missedCount]）。还没审的
/// 疑似片段、标成非投篮的片段、球没靠近篮筐被自动过滤的片段都不进分母。
class GameStats {
  const GameStats({
    required this.candidateCount,
    required this.madeCount,
    required this.missedCount,
    required this.unreviewedCount,
    required this.manuallyExcludedCount,
    required this.rimRejectedCount,
    required this.manualNonShotCount,
    required this.autoFilteredNonShotCount,
    required this.totalPoints,
    required this.freeThrowStats,
    required this.twoPointStats,
    required this.threePointStats,
    required this.fieldGoalStats,
    required this.tagStats,
    this.untaggedTagStats,
    required this.playerCounts,
    required this.unassignedCount,
    required this.bucketMinutes,
    required this.timeBuckets,
    this.highlights = MobileGameHighlights.empty,
  });

  /// 没被标成非投篮的全部片段：进球、没进、疑似、未近筐过滤。
  final int candidateCount;
  final int madeCount;
  final int missedCount;

  /// 还没人工看过的疑似片段，不计入命中率。
  final int unreviewedCount;

  /// 没进里用户自己判的。
  final int manuallyExcludedCount;

  /// 没进里根据篮筐复核判的。
  final int rimRejectedCount;
  final int manualNonShotCount;

  /// 球没靠近篮筐、系统自动过滤的片段。
  final int autoFilteredNonShotCount;

  /// 进球按分值累计，没单独标分的按 2 分。
  final int totalPoints;
  final ShotTally freeThrowStats;
  final ShotTally twoPointStats;
  final ShotTally threePointStats;

  /// 不含 1 分罚球。
  final ShotTally fieldGoalStats;

  /// 多标签片段分别计入每个标签，各行相加会大于整场。
  final List<GameStatsCsvGroup> tagStats;

  /// 无任何标签的有效出手汇总（仅在项目存在至少一个标签时用于「未标记」兜底行）。
  final GameStatsCsvGroup? untaggedTagStats;
  final List<({String name, int count})> playerCounts;
  final int unassignedCount;
  final int bucketMinutes;
  final List<({int startMinute, int endMinute, int count})> timeBuckets;
  final MobileGameHighlights highlights;

  int get excludedCount => manuallyExcludedCount + rimRejectedCount;
  int get attemptCount => madeCount + missedCount;

  /// 没有有效出手时是 null，界面显示 —，不会出现 0% 或 100%。
  double? get overallHitRate =>
      attemptCount == 0 ? null : madeCount / attemptCount;

  double? get fieldGoalRate => fieldGoalStats.rate;
}

const _defaultBucketMinutes = 10;
const _maxBuckets = 12;

/// 投篮分值，没标的按 2 分。
int candidateShotPoints(Candidate candidate) =>
    const {1, 2, 3}.contains(candidate.shotPoints) ? candidate.shotPoints! : 2;

class _Acc {
  final made = <int, int>{1: 0, 2: 0, 3: 0};
  final attempts = <int, int>{1: 0, 2: 0, 3: 0};

  void add(int points, bool isMade) {
    attempts[points] = attempts[points]! + 1;
    if (isMade) made[points] = made[points]! + 1;
  }

  int get totalMade => made.values.fold(0, (a, b) => a + b);
  int get totalAttempts => attempts.values.fold(0, (a, b) => a + b);
  int get points => made[1]! + made[2]! * 2 + made[3]! * 3;
  ShotTally tally(int points) => ShotTally(made[points]!, attempts[points]!);
  ShotTally get overall => ShotTally(totalMade, totalAttempts);
  ShotTally get fieldGoal =>
      ShotTally(totalMade - made[1]!, totalAttempts - attempts[1]!);

  GameStatsCsvGroup group(String name) => GameStatsCsvGroup(
    name: name,
    points: points,
    overall: overall,
    fieldGoal: fieldGoal,
    freeThrow: tally(1),
    twoPoint: tally(2),
    threePoint: tally(3),
  );
}

GameStats computeGameStats(
  List<Candidate> candidates,
  List<String> roster, {
  int videoDurationMs = 0,
}) {
  var made = 0;
  var missed = 0;
  var unreviewed = 0;
  var manual = 0;
  var rim = 0;
  var manualNonShot = 0;
  var autoFiltered = 0;
  var unassigned = 0;
  var counted = 0;
  final overall = _Acc();
  final noTag = _Acc();
  final perPlayer = <String, int>{};
  final perTag = <String, _Acc>{};
  final eventTimes = <int>[];
  final effectiveShots = <({int order, int eventMs, bool isMade})>[];
  for (final candidate in candidates) {
    if (candidate.isNonShot) {
      manualNonShot++;
      continue;
    }
    counted++;
    final tier = mobileTier(candidate);
    if (tier == MobileTier.uncertain) {
      unreviewed++;
      continue;
    }
    final isMade = tier == MobileTier.goal;
    if (!isMade) {
      if (!candidate.reviewed && isNeverNearRimExcluded(candidate)) {
        autoFiltered++;
        continue;
      }
      missed++;
      if (!candidate.reviewed && candidate.rimCheckStatus == 'rejected') {
        rim++;
      } else {
        manual++;
      }
    } else {
      made++;
    }
    final points = candidateShotPoints(candidate);
    overall.add(points, isMade);
    var shotEventMs = candidate.eventMs;
    if (shotEventMs < 0) shotEventMs = 0;
    if (videoDurationMs > 0 && shotEventMs > videoDurationMs) {
      shotEventMs = videoDurationMs;
    }
    effectiveShots.add((
      order: effectiveShots.length,
      eventMs: shotEventMs,
      isMade: isMade,
    ));
    final names = {
      for (final label in candidate.effectivePlayers)
        if (label.trim().isNotEmpty) label.trim(),
    };
    if (names.isEmpty) {
      noTag.add(points, isMade);
    } else {
      for (final name in names) {
        perTag.putIfAbsent(name, _Acc.new).add(points, isMade);
      }
    }
    if (!isMade) continue;
    if (names.isEmpty) unassigned++;
    for (final name in names) {
      perPlayer[name] = (perPlayer[name] ?? 0) + 1;
    }
    eventTimes.add(shotEventMs);
  }

  final rosterIndex = {
    for (var i = 0; i < roster.length; i++) roster[i]: i,
  };
  final playerCounts = [
    for (final entry in perPlayer.entries)
      (name: entry.key, count: entry.value),
  ]..sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      if (byCount != 0) return byCount;
      final ai = rosterIndex[a.name];
      final bi = rosterIndex[b.name];
      if (ai != null && bi != null) return ai.compareTo(bi);
      if (ai != null) return -1;
      if (bi != null) return 1;
      return a.name.compareTo(b.name);
    });

  var bucketMinutes = _defaultBucketMinutes;
  if (eventTimes.isNotEmpty) {
    final last = eventTimes.reduce((a, b) => a > b ? a : b);
    while (last ~/ (bucketMinutes * 60000) + 1 > _maxBuckets) {
      bucketMinutes *= 2;
    }
  }
  final counts = <int, int>{};
  for (final time in eventTimes) {
    final index = time ~/ (bucketMinutes * 60000);
    counts[index] = (counts[index] ?? 0) + 1;
  }
  // 从 0 分钟连续列到最后一个有进球的时间段，没进球的段显示 0。
  final lastBucket = counts.isEmpty
      ? -1
      : counts.keys.reduce((a, b) => a > b ? a : b);
  final tagStats = [
    for (final entry in perTag.entries) entry.value.group(entry.key),
  ]..sort((a, b) {
      final byPoints = b.points.compareTo(a.points);
      if (byPoints != 0) return byPoints;
      final byMade = b.overall.made.compareTo(a.overall.made);
      if (byMade != 0) return byMade;
      final byAttempts = b.overall.attempts.compareTo(a.overall.attempts);
      if (byAttempts != 0) return byAttempts;
      final ai = rosterIndex[a.name];
      final bi = rosterIndex[b.name];
      if (ai != null && bi != null) return ai.compareTo(bi);
      if (ai != null) return -1;
      if (bi != null) return 1;
      return a.name.compareTo(b.name);
    });
  final timeBuckets = [
    for (var index = 0; index <= lastBucket; index++)
      (
        startMinute: index * bucketMinutes,
        endMinute: (index + 1) * bucketMinutes,
        count: counts[index] ?? 0,
      ),
  ];

  TopScoringTagHighlight? topTag;
  if (tagStats.isNotEmpty && tagStats.first.points > 0) {
    final top = tagStats.first;
    topTag = TopScoringTagHighlight(
      name: top.name,
      points: top.points,
      made: top.overall.made,
    );
  }

  PrimaryScoringHighlight? primaryScoring;
  if (overall.points > 0) {
    final categories = [
      (shotPoints: 2, points: overall.made[2]! * 2, made: overall.made[2]!),
      (shotPoints: 3, points: overall.made[3]! * 3, made: overall.made[3]!),
      (shotPoints: 1, points: overall.made[1]!, made: overall.made[1]!),
    ]..sort((a, b) {
        final byPoints = b.points.compareTo(a.points);
        if (byPoints != 0) return byPoints;
        final byMade = b.made.compareTo(a.made);
        if (byMade != 0) return byMade;
        return b.shotPoints.compareTo(a.shotPoints);
      });
    final best = categories.first;
    primaryScoring = PrimaryScoringHighlight(
      shotPoints: best.shotPoints,
      points: best.points,
      made: best.made,
      pointShare: best.points / overall.points,
    );
  }

  effectiveShots.sort((a, b) {
    final timeCmp = a.eventMs.compareTo(b.eventMs);
    return timeCmp != 0 ? timeCmp : a.order.compareTo(b.order);
  });
  MadeStreakHighlight? longestStreak;
  var curCount = 0;
  var curStartMs = 0;
  var curEndMs = 0;
  for (final shot in effectiveShots) {
    if (shot.isMade) {
      if (curCount == 0) {
        curCount = 1;
        curStartMs = shot.eventMs;
        curEndMs = shot.eventMs;
      } else {
        curCount++;
        curEndMs = shot.eventMs;
      }
      if (curCount >= 2 &&
          (longestStreak == null || curCount > longestStreak.count)) {
        longestStreak = MadeStreakHighlight(
          count: curCount,
          startMs: curStartMs,
          endMs: curEndMs,
        );
      }
    } else {
      curCount = 0;
    }
  }

  HotPeriodHighlight? hottestPeriod;
  for (final bucket in timeBuckets) {
    if (bucket.count > 0 &&
        (hottestPeriod == null || bucket.count > hottestPeriod.count)) {
      hottestPeriod = HotPeriodHighlight(
        startMinute: bucket.startMinute,
        endMinute: bucket.endMinute,
        count: bucket.count,
      );
    }
  }

  return GameStats(
    candidateCount: counted,
    madeCount: made,
    missedCount: missed,
    unreviewedCount: unreviewed,
    manuallyExcludedCount: manual,
    rimRejectedCount: rim,
    manualNonShotCount: manualNonShot,
    autoFilteredNonShotCount: autoFiltered,
    totalPoints: overall.points,
    freeThrowStats: overall.tally(1),
    twoPointStats: overall.tally(2),
    threePointStats: overall.tally(3),
    fieldGoalStats: overall.fieldGoal,
    tagStats: tagStats,
    untaggedTagStats: noTag.totalAttempts == 0 ? null : noTag.group(''),
    playerCounts: playerCounts,
    unassignedCount: unassigned,
    bucketMinutes: bucketMinutes,
    timeBuckets: timeBuckets,
    highlights: MobileGameHighlights(
      topTag: topTag,
      primaryScoring: primaryScoring,
      longestStreak: longestStreak,
      hottestPeriod: hottestPeriod,
    ),
  );
}

/// 生成手机端分享用的比赛数据 CSV 默认文件名。
String mobileStatsCsvFileName(String projectName, {required bool english}) {
  final sanitized = projectName
      .trim()
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]+'), '_')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[.\s]+|[.\s]+$'), '');
  final base = sanitized.isEmpty ? (english ? 'game' : 'BHE') : sanitized;
  return english ? '${base}_game_stats.csv' : '${base}_比赛数据.csv';
}

/// 把手机端比赛统计和有效出手片段组装成供 `encodeGameStatsCsv` / `buildGameStatsCsv` 使用的数据对象。
GameStatsCsvData buildMobileGameStatsCsvData({
  required String projectName,
  required GameStats stats,
  required List<Candidate> candidates,
  DateTime? exportedAt,
  bool english = false,
}) {
  final untaggedLabel = english ? 'Untagged' : '未标记';
  final effective = <Candidate>[
    for (final c in candidates)
      if (!c.isNonShot &&
          mobileTier(c) != MobileTier.uncertain &&
          !(!c.reviewed && isNeverNearRimExcluded(c)))
        c,
  ]..sort((a, b) => a.eventMs.compareTo(b.eventMs));

  final shots = <GameStatsCsvShot>[
    for (var i = 0; i < effective.length; i++)
      () {
        final c = effective[i];
        final isMade = mobileTier(c) == MobileTier.goal;
        final byAlgorithm =
            !isMade && !c.reviewed && c.rimCheckStatus == 'rejected';
        return GameStatsCsvShot(
          index: i + 1,
          eventMs: c.eventMs,
          startMs: c.startMs,
          endMs: c.endMs,
          made: isMade,
          source: byAlgorithm
              ? GameStatsDecisionSource.algorithm
              : GameStatsDecisionSource.user,
          points: candidateShotPoints(c),
          tags: [
            for (final label in c.effectivePlayers)
              if (label.trim().isNotEmpty) label.trim(),
          ],
          note: c.note,
        );
      }(),
  ];

  final untagged = stats.untaggedTagStats;
  final tags = stats.tagStats.isEmpty
      ? const <GameStatsCsvGroup>[]
      : <GameStatsCsvGroup>[
          ...stats.tagStats,
          if (untagged != null && untagged.overall.attempts > 0)
            GameStatsCsvGroup(
              name: untaggedLabel,
              points: untagged.points,
              overall: untagged.overall,
              fieldGoal: untagged.fieldGoal,
              freeThrow: untagged.freeThrow,
              twoPoint: untagged.twoPoint,
              threePoint: untagged.threePoint,
            ),
        ];

  return GameStatsCsvData(
    projectName: projectName,
    exportedAt: exportedAt ?? DateTime.now(),
    totalPoints: stats.totalPoints,
    overall: ShotTally(stats.madeCount, stats.attemptCount),
    fieldGoal: stats.fieldGoalStats,
    freeThrow: stats.freeThrowStats,
    twoPoint: stats.twoPointStats,
    threePoint: stats.threePointStats,
    manualMissed: stats.manuallyExcludedCount,
    algorithmMissed: stats.rimRejectedCount,
    unreviewedCount: stats.unreviewedCount,
    manualNonShotCount: stats.manualNonShotCount,
    autoFilteredNonShotCount: stats.autoFilteredNonShotCount,
    tags: tags,
    shots: shots,
  );
}
