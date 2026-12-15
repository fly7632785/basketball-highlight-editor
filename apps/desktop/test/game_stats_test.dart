import 'package:desktop/features/export/game_stats.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _candidate(
  String id, {
  int minute = 0,
  int? eventMs,
  String tier = 'suspect',
  String? tierReason,
  String? tierSource,
  String reviewStatus = 'pending',
  String? reason,
  String? playerId,
  List<String> tags = const [],
  int? points,
  bool nonShot = false,
  int? segment,
}) => {
  'id': id,
  'event_time_ms': eventMs ?? (minute * 60000 + 30000),
  'tier': tier,
  'tier_reason': ?tierReason,
  'tier_source': ?tierSource,
  'review_status': reviewStatus,
  'review_reason': reason,
  'player_id': playerId,
  if (tags.isNotEmpty) 'tags': [for (final tag in tags) {'id': tag, 'name': tag}],
  'shot_points': points,
  'is_non_shot': nonShot,
  'non_shot_at': nonShot ? '2026-12-14T08:00:00.000+00:00' : null,
  'segment': segment,
};

Map<String, dynamic> _made(String id, {int minute = 0, int? eventMs, String? playerId, int? points, int? segment, bool nonShot = false, List<String> tags = const []}) =>
    _candidate(id, minute: minute, eventMs: eventMs, tier: 'must', tierReason: 'user_goal', tierSource: 'user', reviewStatus: 'goal', playerId: playerId, points: points, segment: segment, nonShot: nonShot, tags: tags);

Map<String, dynamic> _missed(String id, {int minute = 0, int? eventMs, int? points, bool byAlgorithm = false, bool nonShot = false, List<String> tags = const []}) =>
    byAlgorithm
        ? _candidate(id, minute: minute, eventMs: eventMs, tier: 'excluded', tierReason: 'seen_miss', tierSource: 'algorithm', reviewStatus: 'excluded', reason: 'auto_rim_check', points: points, nonShot: nonShot, tags: tags)
        : _candidate(id, minute: minute, eventMs: eventMs, tier: 'excluded', tierReason: 'user_excluded', tierSource: 'user', reviewStatus: 'excluded', points: points, nonShot: nonShot, tags: tags);

void main() {
  const players = [
    {'id': 'p1', 'name': '张三'},
    {'id': 'p2', 'name': '李四'},
    {'id': 'p3', 'name': '没进球'},
  ];

  test('counts valid attempts only and splits misses by who decided them', () {
    final stats = computeGameStats([
      _made('a', playerId: 'p2'),
      _made('b', playerId: 'p2'),
      _made('c', playerId: 'p1'),
      _made('d'),
      _candidate('e'),
      _candidate('f'),
      _missed('g', byAlgorithm: true),
      _missed('h', byAlgorithm: true),
      _missed('i'),
      _candidate('j', tier: 'excluded', tierReason: 'never_near_rim', tierSource: 'algorithm'),
      _made('k', nonShot: true),
    ], players);

    expect(stats.candidateCount, 10);
    expect(stats.madeCount, 4);
    expect(stats.missedCount, 3);
    expect(stats.attemptCount, 7);
    expect(stats.unreviewedCount, 2);
    expect(stats.manuallyExcludedCount, 1);
    expect(stats.rimRejectedCount, 2);
    expect(stats.autoFilteredNonShotCount, 1);
    expect(stats.manualNonShotCount, 1);
    expect(stats.playerCounts.map((item) => (item.name, item.count)), [('李四', 2), ('张三', 1)]);
    expect(stats.unassignedCount, 1);
    // 4 个进球 / 7 次有效出手
    expect(stats.overallHitRate, closeTo(4 / 7, 1e-9));
  });

  test('groups made shots into ten-minute buckets per part', () {
    final stats = computeGameStats([
      _made('a', minute: 3, segment: 2),
      _made('b', minute: 12, segment: 1),
      _made('c', minute: 4, segment: 1),
      _made('d', minute: 8, segment: 1),
      _missed('e'),
    ], players);

    expect(
      stats.timeBuckets.map((b) => (b.segment, b.startMinute, b.endMinute, b.count)),
      [(1, 0, 10, 2), (1, 10, 20, 1), (2, 0, 10, 1)],
    );
  });

  test('quiet ten-minute stretches still show up as zero', () {
    final stats = computeGameStats([_made('a', minute: 3), _made('b', minute: 25)], players);

    expect(stats.timeBuckets.map((b) => (b.startMinute, b.count)), [(0, 1), (10, 0), (20, 1)]);
  });

  test('there is no hit rate before any shot is recognised', () {
    final stats = computeGameStats(const [], players);
    expect(stats.overallHitRate, isNull);
    expect(stats.fieldGoalRate, isNull);
    expect(stats.shooterStats, isEmpty);
  });

  test('regression 268: all unreviewed suspect clips yield 0 made and null hit rate (never 100%)', () {
    final stats = computeGameStats([
      _candidate('s1', minute: 0),
      _candidate('s2', minute: 1),
    ], players);

    expect(stats.madeCount, 0);
    expect(stats.unreviewedCount, 2);
    expect(stats.attemptCount, 0);
    expect(stats.overallHitRate, isNull);
  });

  test('regression 268: never_near_rim is excluded from denominator and manuallyExcludedCount', () {
    final stats = computeGameStats([
      _made('g1'),
      _candidate('nnr1', tier: 'excluded', tierReason: 'never_near_rim', tierSource: 'algorithm', reviewStatus: 'pending'),
    ], players);

    expect(stats.madeCount, 1);
    expect(stats.manuallyExcludedCount, 0);
    expect(stats.rimRejectedCount, 0);
    expect(stats.autoFilteredNonShotCount, 1);
    expect(stats.attemptCount, 1);
    expect(stats.overallHitRate, closeTo(1.0, 1e-9));
  });

  test('a user decision on a never_near_rim clip counts it as an attempt again', () {
    final stats = computeGameStats([
      _candidate('nnr', tier: 'excluded', tierReason: 'user_excluded', tierSource: 'user', reviewStatus: 'excluded'),
      _candidate('nnr2', tier: 'must', tierReason: 'user_goal', tierSource: 'user', reviewStatus: 'goal'),
    ], players);
    expect(stats.autoFilteredNonShotCount, 0);
    expect((stats.madeCount, stats.missedCount), (1, 1));
  });

  test('clips marked as non-shot never enter any count, whatever their review result', () {
    final stats = computeGameStats([
      _made('a', nonShot: true, points: 3),
      _missed('b', nonShot: true),
      _candidate('c', nonShot: true),
      _made('d'),
    ], players);
    expect(stats.candidateCount, 1);
    expect(stats.manualNonShotCount, 3);
    expect((stats.madeCount, stats.missedCount, stats.unreviewedCount), (1, 0, 0));
    expect(stats.totalPoints, 2);
  });

  test('missing points count as 2, and 1/2/3 split into rates, points and field goal rate', () {
    final stats = computeGameStats([
      _made('m1', points: 1),
      _missed('x1', points: 1),
      _made('m2'),
      _made('m3', points: 2),
      _missed('x2'),
      _missed('x3', points: 2),
      _made('m4', points: 3),
      _made('m5', points: 3),
      _missed('x4', points: 3),
    ], players);

    expect(stats.totalPoints, 1 + 2 + 2 + 3 + 3);
    expect((stats.freeThrowStats.made, stats.freeThrowStats.attempts), (1, 2));
    expect((stats.twoPointStats.made, stats.twoPointStats.attempts), (2, 4));
    expect((stats.threePointStats.made, stats.threePointStats.attempts), (2, 3));
    expect(stats.overallHitRate, closeTo(5 / 9, 1e-9));
    // 不含罚球：(5 - 1) / (9 - 2)
    expect(stats.fieldGoalRate, closeTo(4 / 7, 1e-9));
    expect(stats.freeThrowStats.rate, closeTo(.5, 1e-9));
    expect(stats.twoPointStats.rate, closeTo(.5, 1e-9));
    expect(stats.threePointStats.rate, closeTo(2 / 3, 1e-9));
  });

  test('invalid points fall back to 2', () {
    final stats = computeGameStats([_made('a', points: 7), _made('b', points: 0)], players);
    expect(stats.totalPoints, 4);
    expect(stats.twoPointStats.attempts, 2);
  });

  test('tag stats count a multi-tag clip under each tag while the game total counts it once', () {
    final stats = computeGameStats([
      _made('a', tags: ['p1', 'p2'], points: 3),
      _missed('b', tags: ['p1']),
      _made('c'),
    ], players);

    expect(stats.madeCount, 2);
    expect(stats.attemptCount, 3);
    final byName = {for (final row in stats.tagStats) row.name: row};
    expect((byName['张三']!.overall.made, byName['张三']!.overall.attempts, byName['张三']!.points), (1, 2, 3));
    expect((byName['李四']!.overall.made, byName['李四']!.overall.attempts), (1, 1));
    expect(stats.tagStats.last.unassigned, isTrue);
    expect(stats.tagStats.last.overall.attempts, 1);
    expect(stats.tagStats.fold<int>(0, (sum, row) => sum + row.overall.attempts), 4);
    expect(stats.playerCounts.map((item) => (item.name, item.count)), [('张三', 1), ('李四', 1)]);
    expect(stats.unassignedCount, 1);
  });

  test('shooter stats close over the game: every attempt belongs to one shooter or to nobody', () {
    final candidates = [
      _made('a', points: 3),
      _made('b'),
      _missed('c'),
      _made('d'),
      _missed('e', byAlgorithm: true, points: 3),
      _candidate('f'),
    ];
    final stats = computeGameStats(
      candidates,
      players,
      shooterAssignments: {'a': 's1', 'b': 's1', 'c': 's2', 'd': null, 'e': 's2', 'f': 's1'},
      shooterNames: {'s1': '甲', 's2': '乙'},
    );

    expect(stats.attemptCount, 5);
    expect(stats.shooterStats.fold<int>(0, (sum, row) => sum + row.overall.attempts), stats.attemptCount);
    expect(stats.shooterStats.fold<int>(0, (sum, row) => sum + row.overall.made), stats.madeCount);
    expect(stats.shooterStats.fold<int>(0, (sum, row) => sum + row.points), stats.totalPoints);
    expect(stats.shooterStats.map((row) => row.name), ['甲', '乙', '']);
    final first = stats.shooterStats.first;
    expect((first.points, first.overall.made, first.overall.attempts), (5, 2, 2));
    expect(first.pointShare, closeTo(5 / 7, 1e-9));
    expect(stats.shooterStats.last.unassigned, isTrue);
    expect(stats.shooterStats.fold<double>(0, (sum, row) => sum + (row.pointShare ?? 0)), closeTo(1, 1e-9));
  });

  test('an attempt assigned to an unknown or empty shooter id stays in the unassigned row', () {
    final stats = computeGameStats(
      [_made('a', points: 3), _missed('b'), _missed('c'), _made('d')],
      players,
      shooterAssignments: {'a': 's1', 'b': 'ghost', 'c': '', 'd': null},
      shooterNames: {'s1': '甲'},
    );
    expect(stats.attemptCount, 4);
    expect(stats.shooterStats.fold<int>(0, (sum, row) => sum + row.overall.attempts), 4);
    expect(stats.shooterStats.map((row) => (row.name, row.overall.attempts)), [('甲', 1), ('', 3)]);
    expect(stats.shooterStats.last.unassigned, isTrue);
  });

  test('a shooter who only missed still shows up and the table closes', () {
    final stats = computeGameStats(
      [_made('a'), _missed('b'), _missed('c')],
      players,
      shooterAssignments: {'a': 's1', 'b': 's2', 'c': 's2'},
      shooterNames: {'s1': '甲', 's2': '乙'},
    );
    final miss = stats.shooterStats.firstWhere((row) => row.name == '乙');
    expect((miss.overall.made, miss.overall.attempts, miss.points), (0, 2, 0));
    expect(stats.shooterStats.fold<int>(0, (sum, row) => sum + row.overall.attempts), stats.attemptCount);
  });

  test('no shooter stats when the assignment map has no valid shooter', () {
    final candidates = [_made('a'), _missed('b')];
    for (final assignments in <Map<String, String?>>[
      {'a': null, 'b': null},
      {'a': '', 'b': 'ghost'},
    ]) {
      final stats = computeGameStats(
        candidates,
        players,
        shooterAssignments: assignments,
        shooterNames: {'s1': '甲'},
      );
      expect(stats.shooterStats, isEmpty);
    }
  });

  test('no tag stats when no clip carries a named tag', () {
    final stats = computeGameStats([_made('a'), _missed('b')], players);
    expect(stats.tagStats, isEmpty);
    expect(stats.unassignedCount, 1);
    expect(stats.attemptCount, 2);
    // 标签不在名单里（已删除的球员）也不算具名标签。
    final stale = computeGameStats([_made('c', tags: ['gone'])], players);
    expect(stale.tagStats, isEmpty);
  });

  test('hides individual hit rate only when unassigned misses exist and shooter has 0 misses', () {
    final stats = computeGameStats(
      [
        _made('g1', points: 2, eventMs: 10000),
        _made('g2', points: 3, eventMs: 20000),
        _made('g3', points: 2, eventMs: 30000),
        _made('g4', points: 2, eventMs: 40000),
        _missed('m1', eventMs: 50000), // assigned to s2
        _missed('m2', eventMs: 60000), // unassigned
      ],
      players,
      shooterAssignments: {'g1': 's1', 'g2': 's1', 'g3': 's2', 'g4': 's2', 'm1': 's2'},
      shooterNames: {'s1': '7号陈宇', 's2': '11号周航'},
    );
    expect(stats.unassignedMissedCount, 1);
    final s1 = stats.shooterStats.firstWhere((r) => r.id == 's1');
    final s2 = stats.shooterStats.firstWhere((r) => r.id == 's2');
    final un = stats.shooterStats.firstWhere((r) => r.unassigned);

    expect(s1.missed, 0);
    expect(s1.madeShare, closeTo(2 / 4, 1e-9));
    expect(s1.hideIndividualHitRate(unassignedMissed: stats.unassignedMissedCount), isTrue);

    expect(s2.missed, 1);
    expect(s2.hideIndividualHitRate(unassignedMissed: stats.unassignedMissedCount), isFalse);

    expect(un.hideIndividualHitRate(unassignedMissed: stats.unassignedMissedCount), isFalse);

    // Assigning the last miss restores every named shooter to real hit rate.
    final allAssigned = computeGameStats(
      [
        _made('g1', points: 2, eventMs: 10000),
        _made('g2', points: 3, eventMs: 20000),
        _missed('m1', eventMs: 50000),
      ],
      players,
      shooterAssignments: {'g1': 's1', 'g2': 's1', 'm1': 's2'},
      shooterNames: {'s1': '7号陈宇', 's2': '11号周航'},
    );
    expect(allAssigned.unassignedMissedCount, 0);
    final s1Full = allAssigned.shooterStats.firstWhere((r) => r.id == 's1');
    expect(s1Full.hideIndividualHitRate(unassignedMissed: allAssigned.unassignedMissedCount), isFalse);
  });

  test('highlights compute scoring leader, longest streak, hottest period, and conditional 3PT/FT leaders', () {
    final candidates = [
      // Out-of-order input to verify chronological streak calculation.
      _made('g5', points: 2, eventMs: 4540000), // 75:40
      _made('g3', points: 3, eventMs: 4330000), // 72:10
      _made('g4', points: 2, eventMs: 4400000), // 73:20
      _missed('m1', eventMs: 4300000),          // 71:40 breaks earlier streak
      _made('g1', points: 2, eventMs: 60000),   // 01:00
      _made('g2', points: 1, eventMs: 120000),  // 02:00
      _made('g6', points: 2, eventMs: 4600000), // 76:40 -> streak of 4 (g3,g4,g5,g6)
    ];
    final stats = computeGameStats(
      candidates,
      players,
      shooterAssignments: {
        'g1': 's1',
        'g2': 's2',
        'g3': 's1',
        'g4': 's1',
        'g5': 's1',
        'g6': 's2',
      },
      shooterNames: {'s1': '7号陈宇', 's2': '11号周航'},
    );
    final h = stats.highlights;
    expect(h.scoringLeader?.name, '7号陈宇');
    expect(h.scoringLeader?.points, 9);
    expect(h.scoringLeader?.made, 4);
    expect(h.scoringLeader?.madeShare, closeTo(4 / 6, 1e-9));

    expect(h.longestStreak?.count, 4);
    expect(h.longestStreak?.startMs, 4330000);
    expect(h.longestStreak?.endMs, 4600000);

    expect(h.hottestPeriod?.startMinute, 70);
    expect(h.hottestPeriod?.endMinute, 80);
    expect(h.hottestPeriod?.count, 4);

    expect(h.threePointLeader?.name, '7号陈宇');
    expect(h.threePointLeader?.made, 1);
    expect(h.freeThrowLeader?.name, '11号周航');
    expect(h.freeThrowLeader?.made, 1);

    // Without any 3PT or FT makes, conditional leaders stay null (never show 0).
    final twoOnly = computeGameStats(
      [_made('a', points: 2, eventMs: 10000), _missed('b', eventMs: 20000)],
      players,
      shooterAssignments: {'a': 's1'},
      shooterNames: {'s1': '7号陈宇'},
    );
    expect(twoOnly.highlights.longestStreak, isNull); // < 2 makes in a row
    expect(twoOnly.highlights.threePointLeader, isNull);
    expect(twoOnly.highlights.freeThrowLeader, isNull);
  });
}
