import 'package:bhe_core/bhe_core.dart'
    show
        GameStatsCsvData,
        GameStatsCsvGroup,
        GameStatsCsvShot,
        GameStatsDecisionSource,
        ShotTally;

import '../review/tier_selection.dart';

/// 按投篮人或标签汇总的一行。
class ShotGroupStat {
  const ShotGroupStat({
    required this.id,
    required this.name,
    required this.index,
    required this.unassigned,
    required this.points,
    required this.overall,
    required this.fieldGoal,
    required this.freeThrow,
    required this.twoPoint,
    required this.threePoint,
    this.pointShare,
  });

  final String id;
  final String name;

  /// 名单里的顺序，用来取颜色；未归属的一行是 -1。
  final int index;
  final bool unassigned;
  final int points;
  final ShotTally overall;
  final ShotTally fieldGoal;
  final ShotTally freeThrow;
  final ShotTally twoPoint;
  final ShotTally threePoint;

  /// 占整场总得分的比例，只在按投篮人（每个片段只归一个人）时才有。
  final double? pointShare;
}

/// 导出页「比赛数据」用到的统计，只读审核结果，不改任何数据。
///
/// 命中率只算有效出手：进球（[madeCount]）加上没进（[missedCount]）。还没审的
/// 疑似片段、手动标成非投篮的片段、球没靠近篮筐被系统自动过滤的片段都不进分母。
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
    required this.shooterStats,
    required this.tagStats,
    required this.playerCounts,
    required this.unassignedCount,
    required this.timeBuckets,
  });

  /// 没被标成非投篮的全部片段：进球、没进、疑似、未近筐过滤。
  final int candidateCount;
  final int madeCount;
  final int missedCount;
  final int unreviewedCount;

  /// 没进里用户自己判的。
  final int manuallyExcludedCount;

  /// 没进里篮筐复核判的。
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

  /// 每个片段只归一个投篮人；没传归属数据时是空列表。
  final List<ShotGroupStat> shooterStats;

  /// 多标签片段分别计入每个标签，各行相加会大于整场。
  final List<ShotGroupStat> tagStats;

  /// 标签和进球数，按进球数从多到少。
  final List<({String id, String name, int index, int count})> playerCounts;
  final int unassignedCount;
  final List<({int? segment, int startMinute, int endMinute, int count})>
  timeBuckets;

  int get attemptCount => madeCount + missedCount;

  /// 没有有效出手时是 null，界面显示 —，不会出现 0% 或 100%。
  double? get overallHitRate =>
      attemptCount == 0 ? null : madeCount / attemptCount;

  double? get fieldGoalRate => fieldGoalStats.rate;
}

const _bucketMinutes = 10;

/// 投篮分值，没标的按 2 分。
int candidateShotPoints(Map<String, dynamic> candidate) {
  final value = candidate['shot_points'];
  return value is int && value >= 1 && value <= 3 ? value : 2;
}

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

  ShotGroupStat group(
    String id,
    String name,
    int index, {
    bool unassigned = false,
    int? totalPoints,
  }) => ShotGroupStat(
    id: id,
    name: name,
    index: index,
    unassigned: unassigned,
    points: points,
    overall: overall,
    fieldGoal: fieldGoal,
    freeThrow: tally(1),
    twoPoint: tally(2),
    threePoint: tally(3),
    pointShare: totalPoints == null || totalPoints == 0
        ? null
        : points / totalPoints,
  );
}

List<ShotGroupStat> _sorted(List<ShotGroupStat> rows) {
  final named = rows.where((row) => !row.unassigned).toList()
    ..sort((a, b) {
      final byPoints = b.points.compareTo(a.points);
      if (byPoints != 0) return byPoints;
      final byMade = b.overall.made.compareTo(a.overall.made);
      if (byMade != 0) return byMade;
      final byAttempts = b.overall.attempts.compareTo(a.overall.attempts);
      return byAttempts != 0 ? byAttempts : a.index.compareTo(b.index);
    });
  return [...named, ...rows.where((row) => row.unassigned)];
}

/// [shooterAssignments] 是片段 id 到投篮人 id 的归属，[shooterNames] 是投篮人
/// 名单（顺序决定颜色）。两个都不传时不出按投篮人的统计。
GameStats computeGameStats(
  List<Map<String, dynamic>> candidates,
  List<Map<String, dynamic>> players, {
  Map<String, String?> shooterAssignments = const {},
  Map<String, String> shooterNames = const {},
}) {
  var made = 0;
  var missed = 0;
  var unreviewed = 0;
  var manualMissed = 0;
  var algorithmMissed = 0;
  var manualNonShot = 0;
  var autoFiltered = 0;
  var unassigned = 0;
  final overall = _Acc();
  final perTag = <String, _Acc>{};
  final noTag = _Acc();
  final perShooter = <String, _Acc>{};
  final noShooter = _Acc();
  final buckets = <(int?, int), int>{};
  var counted = 0;
  for (final candidate in candidates) {
    if (isCandidateNonShot(candidate)) {
      manualNonShot++;
      continue;
    }
    counted++;
    final tier = candidateTier(candidate);
    if (tier == 'suspect') {
      unreviewed++;
      continue;
    }
    if (tier == 'excluded' &&
        candidate['tier_reason']?.toString() == 'never_near_rim') {
      autoFiltered++;
      continue;
    }
    final isMade = tier == 'must';
    final points = candidateShotPoints(candidate);
    if (isMade) {
      made++;
    } else {
      missed++;
      final source = candidate['tier_source']?.toString();
      final byAlgorithm =
          source == 'algorithm' ||
          (source == null &&
              candidate['review_reason']?.toString() == 'auto_rim_check');
      if (byAlgorithm) {
        algorithmMissed++;
      } else {
        manualMissed++;
      }
    }
    overall.add(points, isMade);
    final tagIds = candidateTagIds(candidate).toSet();
    if (tagIds.isEmpty) {
      noTag.add(points, isMade);
      if (isMade) unassigned++;
    } else {
      for (final id in tagIds) {
        perTag.putIfAbsent(id, _Acc.new).add(points, isMade);
      }
    }
    final shooterId = shooterAssignments[candidate['id']?.toString()];
    if (shooterId == null ||
        shooterId.isEmpty ||
        !shooterNames.containsKey(shooterId)) {
      noShooter.add(points, isMade);
    } else {
      perShooter.putIfAbsent(shooterId, _Acc.new).add(points, isMade);
    }
    if (isMade) {
      final eventMs = (candidate['event_time_ms'] as num?)?.toInt() ?? 0;
      final key = (
        (candidate['segment'] as num?)?.toInt(),
        eventMs ~/ (_bucketMinutes * 60000),
      );
      buckets[key] = (buckets[key] ?? 0) + 1;
    }
  }

  final totalPoints = overall.points;
  final namedTags = [
    for (var index = 0; index < players.length; index++)
      if (perTag[players[index]['id']?.toString()] case final _Acc acc)
        acc.group(
          players[index]['id'].toString(),
          players[index]['name']?.toString() ?? '',
          index,
        ),
  ];
  // 没有任何具名标签时不出标签统计，只剩「未标记」一行没有意义。
  final tagStats = namedTags.isEmpty
      ? const <ShotGroupStat>[]
      : _sorted([
          ...namedTags,
          if (noTag.totalAttempts > 0)
            noTag.group('', '', -1, unassigned: true),
        ]);
  final shooterIds = shooterNames.keys.toList();
  // 归属表里一个有效投篮人都没有（比如全是 null）时，不出按投篮人的统计。
  final hasShooter = shooterAssignments.values.any(
    (id) => id != null && id.isNotEmpty && shooterNames.containsKey(id),
  );
  final shooterStats = !hasShooter
      ? const <ShotGroupStat>[]
      : _sorted([
          for (var index = 0; index < shooterIds.length; index++)
            if (perShooter[shooterIds[index]] case final _Acc acc)
              acc.group(
                shooterIds[index],
                shooterNames[shooterIds[index]] ?? '',
                index,
                totalPoints: totalPoints,
              ),
          if (noShooter.totalAttempts > 0)
            noShooter.group(
              '',
              '',
              -1,
              unassigned: true,
              totalPoints: totalPoints,
            ),
        ]);

  final playerCounts = [
    for (var index = 0; index < players.length; index++)
      if (perTag[players[index]['id']?.toString()] case final _Acc acc)
        if (acc.totalMade > 0)
          (
            id: players[index]['id'].toString(),
            name: players[index]['name']?.toString() ?? '',
            index: index,
            count: acc.totalMade,
          ),
  ]..sort((a, b) => b.count.compareTo(a.count));
  // 每段从 0 分钟连续列到最后一个有进球的时间段，没进球的段显示 0，避免看起来是连续的。
  final lastBucket = <int?, int>{};
  for (final key in buckets.keys) {
    final last = lastBucket[key.$1];
    if (last == null || key.$2 > last) lastBucket[key.$1] = key.$2;
  }
  final segments = lastBucket.keys.toList()
    ..sort((a, b) => (a ?? 0).compareTo(b ?? 0));
  final bucketKeys = [
    for (final segment in segments)
      for (var index = 0; index <= lastBucket[segment]!; index++) (segment, index),
  ];
  return GameStats(
    candidateCount: counted,
    madeCount: made,
    missedCount: missed,
    unreviewedCount: unreviewed,
    manuallyExcludedCount: manualMissed,
    rimRejectedCount: algorithmMissed,
    manualNonShotCount: manualNonShot,
    autoFilteredNonShotCount: autoFiltered,
    totalPoints: totalPoints,
    freeThrowStats: overall.tally(1),
    twoPointStats: overall.tally(2),
    threePointStats: overall.tally(3),
    fieldGoalStats: overall.fieldGoal,
    shooterStats: shooterStats,
    tagStats: tagStats,
    playerCounts: playerCounts,
    unassignedCount: unassigned,
    timeBuckets: [
      for (final key in bucketKeys)
        (
          segment: key.$1,
          startMinute: key.$2 * _bucketMinutes,
          endMinute: (key.$2 + 1) * _bucketMinutes,
          count: buckets[key] ?? 0,
        ),
    ],
  );
}

/// 把当前比赛统计和有效出手片段组装成四区块 CSV 数据对象（可直接交给
/// `encodeGameStatsCsv` / `buildGameStatsCsv`）。
GameStatsCsvData buildGameStatsCsvData({
  required String projectName,
  required GameStats stats,
  required List<Map<String, dynamic>> candidates,
  required List<Map<String, dynamic>> players,
  Map<String, String?> shooterAssignments = const {},
  Map<String, String> shooterNames = const {},
  DateTime? exportedAt,
  bool english = false,
}) {
  final unassignedShooter = english ? 'Unassigned' : '未归属';
  final untaggedLabel = english ? 'Untagged' : '未标记';
  final playerNames = <String, String>{
    for (final player in players)
      if (player['id'] != null)
        player['id'].toString(): player['name']?.toString() ?? '',
  };

  final effectiveCandidates = <Map<String, dynamic>>[
    for (final candidate in candidates)
      if (!isCandidateNonShot(candidate) &&
          candidateTier(candidate) != 'suspect' &&
          !(candidateTier(candidate) == 'excluded' &&
              candidate['tier_reason']?.toString() == 'never_near_rim'))
        candidate,
  ]..sort((a, b) {
      final segA = (a['segment'] as num?)?.toInt() ?? 0;
      final segB = (b['segment'] as num?)?.toInt() ?? 0;
      if (segA != segB) return segA.compareTo(segB);
      final timeA = (a['event_time_ms'] as num?)?.toInt() ?? 0;
      final timeB = (b['event_time_ms'] as num?)?.toInt() ?? 0;
      return timeA.compareTo(timeB);
    });

  final shots = <GameStatsCsvShot>[];
  for (var i = 0; i < effectiveCandidates.length; i++) {
    final c = effectiveCandidates[i];
    final tier = candidateTier(c);
    final isMade = tier == 'must';
    final source = c['tier_source']?.toString();
    final byAlgorithm =
        source == 'algorithm' ||
        (source == null && c['review_reason']?.toString() == 'auto_rim_check');
    final eventMs = (c['event_time_ms'] as num?)?.toInt() ?? 0;
    final startMs =
        ((c['review_start_ms'] ?? c['default_start_ms']) as num?)?.toInt() ??
        eventMs;
    final endMs =
        ((c['review_end_ms'] ?? c['default_end_ms']) as num?)?.toInt() ??
        eventMs;
    final shooterId = shooterAssignments[c['id']?.toString()];
    final shooter =
        shooterId != null && shooterNames.containsKey(shooterId)
            ? shooterNames[shooterId]
            : null;
    final tagNames = <String>[
      for (final id in candidateTagIds(c))
        if ((playerNames[id] ?? '').isNotEmpty) playerNames[id]!,
    ];
    shots.add(
      GameStatsCsvShot(
        index: i + 1,
        segment: (c['segment'] as num?)?.toInt(),
        eventMs: eventMs,
        startMs: startMs,
        endMs: endMs,
        made: isMade,
        source: byAlgorithm
            ? GameStatsDecisionSource.algorithm
            : GameStatsDecisionSource.user,
        points: candidateShotPoints(c),
        shooter: shooter,
        tags: tagNames,
        note: c['note']?.toString(),
      ),
    );
  }

  GameStatsCsvGroup toCsvGroup(ShotGroupStat row, String fallbackName) =>
      GameStatsCsvGroup(
        name: row.unassigned ? fallbackName : row.name,
        points: row.points,
        overall: row.overall,
        fieldGoal: row.fieldGoal,
        freeThrow: row.freeThrow,
        twoPoint: row.twoPoint,
        threePoint: row.threePoint,
        pointShare: row.pointShare,
      );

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
    shooters: [
      for (final row in stats.shooterStats)
        toCsvGroup(row, unassignedShooter),
    ],
    tags: [
      for (final row in stats.tagStats) toCsvGroup(row, untaggedLabel),
    ],
    shots: shots,
  );
}
