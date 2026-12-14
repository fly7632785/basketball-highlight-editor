import 'dart:convert';

import 'package:bhe_core/bhe_core.dart';
import 'package:test/test.dart';

void main() {
  const codec = ProjectPackageCodec();
  final stamp = DateTime.utc(2026, 12, 14, 8, 30, 0, 123);

  ProjectSnapshot project(Candidate candidate) => ProjectSnapshot(
    id: 'p',
    name: '统计',
    video: null,
    candidates: [candidate],
  );

  Map<String, dynamic> rawCandidate(ProjectSnapshot value) {
    final manifest = (jsonDecode(codec.encode(value)) as Map)['manifest'] as Map;
    return ((manifest['candidates'] as List).single as Map)
        .cast<String, dynamic>();
  }

  test('non-shot marker and shot points survive a version 2 package round trip', () {
    final candidate = Candidate(
      id: 'c',
      startMs: 0,
      endMs: 1000,
      eventMs: 500,
      selection: CandidateSelection.included,
      reviewed: true,
      nonShotAt: stamp,
      shotPoints: 3,
    );
    final encoded = jsonDecode(codec.encode(project(candidate))) as Map;
    expect(encoded['version'], 2);

    final restored = codec.decode(codec.encode(project(candidate))).candidates.single;
    expect(restored.isNonShot, isTrue);
    expect(restored.nonShotAt, stamp);
    expect(restored.priorSelection, CandidateSelection.included);
    expect(restored.shotPoints, 3);
    expect(restored.reviewed, isTrue);
    // 再导出一次也不会把原选择冲掉。
    expect(rawCandidate(project(restored))['prior_selection'], 'included');
  });

  test('old clients read a non-shot clip as excluded, never as a kept goal', () {
    final candidate = Candidate(
      id: 'c',
      startMs: 0,
      endMs: 1000,
      eventMs: 500,
      selection: CandidateSelection.included,
      nonShotAt: stamp,
    );
    final raw = rawCandidate(project(candidate));
    expect(raw['selection'], 'excluded');
    expect(raw['prior_selection'], 'included');
    expect(raw['non_shot_at'], stamp.toIso8601String());
    // 旧版的解码方式：只认 selection，未知值回落成 included。
    final oldSelection = CandidateSelection.values.firstWhere(
      (value) => value.name == raw['selection'],
      orElse: () => CandidateSelection.included,
    );
    expect(oldSelection, CandidateSelection.excluded);
  });

  test('packages without the new fields decode as ordinary candidates', () {
    final plain = Candidate.fromJson({'id': 'c', 'selection': 'excluded'});
    expect(plain.isNonShot, isFalse);
    expect(plain.nonShotAt, isNull);
    expect(plain.priorSelection, isNull);
    expect(plain.shotPoints, isNull);
    final raw = plain.toJson();
    expect(raw.containsKey('non_shot_at'), isFalse);
    expect(raw.containsKey('prior_selection'), isFalse);
    expect(raw.containsKey('shot_points'), isFalse);
  });

  test('shot points only accept 1, 2 and 3', () {
    for (final value in [1, 2, 3]) {
      expect(Candidate.fromJson({'id': 'c', 'shot_points': value}).shotPoints, value);
    }
    for (final value in [0, 4, -1, '2', 2.5, true, null]) {
      expect(Candidate.fromJson({'id': 'c', 'shot_points': value}).shotPoints, isNull);
    }
  });

  test('copyWith sets and clears the new fields', () {
    const base = Candidate(id: 'c', startMs: 0, endMs: 1, eventMs: 0);
    final marked = base.copyWith(
      nonShotAt: stamp,
      priorSelection: CandidateSelection.included,
      shotPoints: 1,
    );
    expect(marked.isNonShot, isTrue);
    expect(marked.copyWith(note: 'x').shotPoints, 1);
    final cleared = marked.copyWith(
      clearNonShotAt: true,
      clearPriorSelection: true,
      clearShotPoints: true,
    );
    expect(cleared.isNonShot, isFalse);
    expect(cleared.priorSelection, isNull);
    expect(cleared.shotPoints, isNull);
  });

  test('project included and excluded counts leave non-shot clips out', () {
    final snapshot = ProjectSnapshot(
      id: 'p',
      name: '统计',
      video: null,
      candidates: [
        const Candidate(id: 'a', startMs: 0, endMs: 1, eventMs: 0),
        const Candidate(
          id: 'b',
          startMs: 0,
          endMs: 1,
          eventMs: 0,
          selection: CandidateSelection.excluded,
        ),
        Candidate(id: 'c', startMs: 0, endMs: 1, eventMs: 0, nonShotAt: stamp),
        Candidate(
          id: 'd',
          startMs: 0,
          endMs: 1,
          eventMs: 0,
          selection: CandidateSelection.excluded,
          nonShotAt: stamp,
        ),
      ],
    );
    expect(snapshot.includedCount, 1);
    expect(snapshot.excludedCount, 1);
  });
}
