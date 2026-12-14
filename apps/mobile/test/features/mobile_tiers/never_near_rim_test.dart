import 'package:bhe_core/bhe_core.dart';
import 'package:bhe_mobile/features/export/export_modes.dart';
import 'package:bhe_mobile/features/game_stats/game_stats.dart';
import 'package:bhe_mobile/features/review_tiers/mobile_tiers.dart';
import 'package:flutter_test/flutter_test.dart';

const _androidCandidate = <String, dynamic>{
  'id': 'far',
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
};

Candidate _candidate([Map<String, dynamic> overrides = const {}]) =>
    Candidate.fromJson({..._androidCandidate, ...overrides});

void main() {
  test('read-time exclusion is shared by review and export after reload', () {
    final candidate = _candidate();
    final saved = candidate.toJson();
    final reopened = Candidate.fromJson(saved);
    expect(mobileTier(reopened), MobileTier.excluded);
    expect(ExportScope.all.select([reopened], MobileOutputMode.clips), isEmpty);
    const excluded = ExportScope.anyTag(tiers: {MobileTier.excluded});
    expect(excluded.select([reopened], MobileOutputMode.clips), [reopened]);
    final stats = computeGameStats([reopened], const []);
    expect(stats.madeCount, 0);
    expect(stats.rimRejectedCount, 0);
    expect(stats.autoFilteredNonShotCount, 1);
    expect(stats.attemptCount, 0);
    expect(reopened.toJson(), saved);
    expect(reopened.selection, CandidateSelection.included);
    expect(reopened.reviewed, isFalse);

    final restored = reopened.copyWith(reviewed: true);
    expect(mobileTier(restored), MobileTier.goal);
    expect(ExportScope.all.select([restored], MobileOutputMode.clips), [
      restored,
    ]);
  });

  test(
    'near-rim or unusable evidence leaves an unsure candidate in review',
    () {
      final cases = <Map<String, dynamic>>[
        {
          'trajectory': [
            {'x': .52, 'y': .60},
          ],
        },
        {
          'rim_check': {
            'status': 'unsure',
            'reason': 'no_entry',
            'ball_approached': true,
          },
        },
        {
          'rim_check': {
            'status': 'unsure',
            'reason': 'no_exit',
            'cross_frame': 26,
            'x_cross': .7,
          },
        },
        {'trajectory_rim': null},
        {
          'trajectory_rim': {
            ..._androidCandidate['trajectory_rim'] as Map<String, dynamic>,
            'width': 0,
          },
        },
        {
          'trajectory_rim': {
            ..._androidCandidate['trajectory_rim'] as Map<String, dynamic>,
            'frame_height': null,
          },
        },
        {'trajectory': []},
        {
          'trajectory': [
            {'x': .2, 'y': .3},
            {'x': .3},
          ],
        },
        {
          'trajectory': [
            {'x': .2, 'y': .3},
            {'x': 'unknown', 'y': .4},
          ],
        },
        {'analysis_mode': 'fast'},
        {'rim_check': null},
      ];
      for (final data in cases) {
        final candidate = _candidate(data);
        expect(mobileTier(candidate), MobileTier.uncertain, reason: '$data');
        final edited = candidate.copyWith(note: 'note');
        expect(
          mobileTier(Candidate.fromJson(edited.toJson())),
          MobileTier.uncertain,
          reason: '$data after edit and reload',
        );
      }
    },
  );
}
