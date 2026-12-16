import 'package:bhe_core/bhe_core.dart';
import 'package:bhe_mobile/features/game_stats/game_stats.dart';
import 'package:flutter_test/flutter_test.dart';

Candidate candidate(
  String id, {
  int eventMs = 1000,
  CandidateSelection selection = CandidateSelection.included,
  bool reviewed = true,
  String? player,
  List<String> players = const [],
  int? shotPoints,
  DateTime? nonShotAt,
  Map<String, dynamic>? rimCheck,
}) => Candidate(
  id: id,
  startMs: eventMs - 500 < 0 ? 0 : eventMs - 500,
  endMs: eventMs + 500,
  eventMs: eventMs,
  selection: selection,
  reviewed: reviewed,
  player: player,
  players: players,
  shotPoints: shotPoints,
  nonShotAt: nonShotAt,
  rimCheck: rimCheck,
);

Candidate made(
  String id, {
  int eventMs = 1000,
  int? points,
  List<String> players = const [],
}) => candidate(id, eventMs: eventMs, shotPoints: points, players: players);

Candidate missed(
  String id, {
  int eventMs = 1000,
  int? points,
  List<String> players = const [],
}) => candidate(
  id,
  eventMs: eventMs,
  selection: CandidateSelection.excluded,
  shotPoints: points,
  players: players,
);

Candidate neverNearRim(String id) => Candidate.fromJson({
  'id': id,
  'start_ms': 0,
  'end_ms': 2000,
  'event_ms': 1000,
  'trajectory': [
    {'x': .2, 'y': .3},
    {'x': .3, 'y': .4},
  ],
  'trajectory_rim': {
    'center_x': 960,
    'rim_y': 540,
    'width': 96,
    'frame_width': 1920,
    'frame_height': 1080,
  },
  'rim_check': {'status': 'unsure', 'reason': 'no_crossing'},
});

void main() {
  final stamp = DateTime.utc(2026, 12, 14, 8);

  test('empty project has no rate and no buckets', () {
    final stats = computeGameStats(const [], const ['Alice']);
    expect(stats.candidateCount, 0);
    expect(stats.overallHitRate, isNull);
    expect(stats.fieldGoalRate, isNull);
    expect(stats.timeBuckets, isEmpty);
    expect(stats.playerCounts, isEmpty);
    expect(stats.tagStats, isEmpty);
  });

  test('splits made, missed, unreviewed, manual and rim-check results', () {
    final stats = computeGameStats([
      candidate('a'),
      candidate('b', reviewed: false),
      candidate('c', selection: CandidateSelection.excluded),
      candidate(
        'd',
        selection: CandidateSelection.excluded,
        reviewed: false,
        rimCheck: const {'status': 'rejected'},
      ),
      candidate(
        'e',
        selection: CandidateSelection.excluded,
        rimCheck: const {'status': 'rejected'},
      ),
      candidate(
        'f',
        selection: CandidateSelection.excluded,
        reviewed: false,
        rimCheck: const {'status': 'accepted'},
      ),
      candidate('g', nonShotAt: stamp),
    ], const []);
    expect(stats.candidateCount, 6);
    expect(stats.madeCount, 1);
    expect(stats.missedCount, 4);
    expect(stats.attemptCount, 5);
    expect(stats.unreviewedCount, 1);
    expect(stats.manualNonShotCount, 1);
    // c and e were decided by the user, f is excluded without a rim rejection.
    expect(stats.manuallyExcludedCount, 3);
    expect(stats.rimRejectedCount, 1);
    expect(stats.excludedCount, 4);
    expect(stats.overallHitRate, closeTo(1 / 5, 1e-9));
  });

  test('counts made shots by player, ties follow the roster, strangers sort last', () {
    final stats = computeGameStats([
      candidate('1', player: 'Bob'),
      candidate('2', player: 'Alice'),
      candidate('3', player: 'Zed'),
      candidate('4', player: 'Bob'),
      candidate('5', player: '  '),
      candidate('6'),
      candidate('7', player: ' Alice '),
      candidate('8', player: 'Bob', selection: CandidateSelection.excluded),
    ], const ['Alice', 'Bob']);
    expect(stats.playerCounts.map((p) => (p.name, p.count)).toList(), [
      ('Alice', 2),
      ('Bob', 2),
      ('Zed', 1),
    ]);
    expect(stats.unassignedCount, 2);
  });

  test('buckets use 10 minute boundaries and keep empty gaps', () {
    final stats = computeGameStats([
      candidate('a', eventMs: 0),
      candidate('b', eventMs: 599999),
      candidate('c', eventMs: 600000),
      candidate('d', eventMs: 1800000),
    ], const []);
    expect(stats.bucketMinutes, 10);
    expect(
      stats.timeBuckets.map((b) => (b.startMinute, b.endMinute, b.count)),
      [(0, 10, 2), (10, 20, 1), (20, 30, 0), (30, 40, 1)],
    );
  });

  test('negative and out of range event times are clamped', () {
    final stats = computeGameStats(
      [
        candidate('a', eventMs: -5000),
        candidate('b', eventMs: 99999999),
      ],
      const [],
      videoDurationMs: 700000,
    );
    expect(
      stats.timeBuckets.map((b) => (b.startMinute, b.count)).toList(),
      [(0, 1), (10, 1)],
    );
  });

  test('long videos widen buckets so the list stays short', () {
    final stats = computeGameStats([
      candidate('a', eventMs: 0),
      candidate('b', eventMs: 3 * 3600 * 1000),
    ], const []);
    expect(stats.bucketMinutes, greaterThan(10));
    expect(stats.timeBuckets.length, lessThanOrEqualTo(12));
    expect(stats.timeBuckets.fold<int>(0, (s, b) => s + b.count), 2);
  });

  test('regression 268: all unreviewed uncertain clips yield 0 made and null hit rate (never 100%)', () {
    final stats = computeGameStats([
      candidate('u1', reviewed: false),
      candidate('u2', reviewed: false),
    ], const []);
    expect(stats.madeCount, 0);
    expect(stats.unreviewedCount, 2);
    expect(stats.attemptCount, 0);
    expect(stats.overallHitRate, isNull);
  });

  test('regression 268: never_near_rim is excluded from hit-rate denominator and rimRejectedCount', () {
    final stats = computeGameStats([
      candidate('g1'),
      neverNearRim('far'),
    ], const []);
    expect(stats.madeCount, 1);
    expect(stats.rimRejectedCount, 0);
    expect(stats.manuallyExcludedCount, 0);
    expect(stats.autoFilteredNonShotCount, 1);
    expect(stats.attemptCount, 1);
    expect(stats.overallHitRate, closeTo(1.0, 1e-9));
  });

  test('a never_near_rim clip the user reviewed counts as an attempt again', () {
    final far = neverNearRim('far').copyWith(
      reviewed: true,
      selection: CandidateSelection.excluded,
    );
    final stats = computeGameStats([far, candidate('g')], const []);
    expect(stats.autoFilteredNonShotCount, 0);
    expect((stats.madeCount, stats.missedCount), (1, 1));
  });

  test('non-shot clips never enter any count whatever their review result', () {
    final stats = computeGameStats([
      made('a', points: 3).copyWith(nonShotAt: stamp),
      missed('b').copyWith(nonShotAt: stamp),
      candidate('c', reviewed: false, nonShotAt: stamp),
      made('d'),
    ], const []);
    expect(stats.candidateCount, 1);
    expect(stats.manualNonShotCount, 3);
    expect((stats.madeCount, stats.missedCount, stats.unreviewedCount), (1, 0, 0));
    expect(stats.totalPoints, 2);
    expect(stats.timeBuckets.fold<int>(0, (s, b) => s + b.count), 1);
  });

  test('missing points count as 2 and 1/2/3 split into rates, points and field goal rate', () {
    final stats = computeGameStats([
      made('m1', points: 1),
      missed('x1', points: 1),
      made('m2'),
      made('m3', points: 2),
      missed('x2'),
      missed('x3', points: 2),
      made('m4', points: 3),
      made('m5', points: 3),
      missed('x4', points: 3),
    ], const []);
    expect(stats.totalPoints, 11);
    expect((stats.freeThrowStats.made, stats.freeThrowStats.attempts), (1, 2));
    expect((stats.twoPointStats.made, stats.twoPointStats.attempts), (2, 4));
    expect((stats.threePointStats.made, stats.threePointStats.attempts), (2, 3));
    expect(stats.overallHitRate, closeTo(5 / 9, 1e-9));
    expect(stats.fieldGoalRate, closeTo(4 / 7, 1e-9));
  });

  test('tag stats count a multi-tag clip under each tag while the game total counts it once', () {
    final stats = computeGameStats([
      made('a', points: 3, players: const ['Alice', 'Bob']),
      missed('b', players: const ['Alice']),
      made('c'),
    ], const ['Alice', 'Bob']);
    expect(stats.attemptCount, 3);
    expect(stats.madeCount, 2);
    final byName = {for (final row in stats.tagStats) row.name: row};
    expect((byName['Alice']!.points, byName['Alice']!.overall.made, byName['Alice']!.overall.attempts), (3, 1, 2));
    expect((byName['Bob']!.overall.made, byName['Bob']!.overall.attempts), (1, 1));
    expect(stats.tagStats.map((row) => row.name), ['Alice', 'Bob']);
    expect(stats.unassignedCount, 1);
  });

  test('highlights compute top scoring tag, chronological longest make streak, and hottest period', () {
    final stats = computeGameStats([
      // Out-of-order input to verify chronological sorting for streak.
      made('m3', eventMs: 12 * 60 * 1000, points: 3, players: const ['Corner 3']),
      made('m1', eventMs: 2 * 60 * 1000, points: 2, players: const ['Fast Break']),
      made('m2', eventMs: 4 * 60 * 1000, points: 3, players: const ['Corner 3']),
      missed('x1', eventMs: 5 * 60 * 1000, players: const ['Fast Break']),
      // Non-shot & unreviewed in between must NOT break a streak.
      made('ns1', eventMs: 13 * 60 * 1000).copyWith(nonShotAt: stamp),
      candidate('u1', eventMs: 13 * 60 * 1000 + 5000, reviewed: false),
      made('m4', eventMs: 14 * 60 * 1000, points: 2, players: const ['Corner 3']),
      made('m5', eventMs: 16 * 60 * 1000, points: 2, players: const ['Fast Break']),
    ], const ['Fast Break', 'Corner 3']);

    final hl = stats.highlights;
    expect(hl.isEmpty, isFalse);
    expect(hl.topTag?.name, 'Corner 3');
    expect((hl.topTag?.points, hl.topTag?.made), (8, 3));
    expect(hl.longestStreak?.count, 3);
    expect((hl.longestStreak?.startMs, hl.longestStreak?.endMs), (
      12 * 60 * 1000,
      16 * 60 * 1000,
    ));
    expect((hl.hottestPeriod?.startMinute, hl.hottestPeriod?.endMinute, hl.hottestPeriod?.count), (
      10,
      20,
      3,
    ));
  });

  test('highlights fall back to primary scoring when untagged and omit streak < 2 or empty game', () {
    final untagged = computeGameStats([
      made('m1', eventMs: 60 * 1000, points: 3),
      missed('x1', eventMs: 120 * 1000),
      made('m2', eventMs: 180 * 1000, points: 3),
    ], const []);
    expect(untagged.highlights.topTag, isNull);
    expect(untagged.highlights.primaryScoring?.shotPoints, 3);
    expect(untagged.highlights.primaryScoring?.points, 6);
    expect(untagged.highlights.primaryScoring?.pointShare, closeTo(1.0, 1e-9));
    expect(untagged.highlights.longestStreak, isNull);
    expect(untagged.highlights.hottestPeriod?.count, 2);

    final empty = computeGameStats([
      missed('x1', eventMs: 60 * 1000),
      candidate('u1', reviewed: false),
    ], const []);
    expect(empty.highlights.isEmpty, isTrue);
  });
}
