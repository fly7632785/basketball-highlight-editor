import 'package:desktop/features/review/tier_selection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('clips marked as non-shot never match an export tier selection', () {
    final all = TierSelection(tiers: {'must', 'suspect', 'excluded'});
    final goal = {'id': 'a', 'tier': 'must'};
    final marked = {
      'id': 'b',
      'tier': 'must',
      'is_non_shot': true,
      'non_shot_at': '2026-12-14T08:00:00.000+00:00',
    };
    final onlyTimestamp = {
      'id': 'c',
      'tier': 'excluded',
      'non_shot_at': '2026-12-14T08:00:00.000+00:00',
    };
    expect(isCandidateNonShot(goal), isFalse);
    expect(isCandidateNonShot(marked), isTrue);
    expect(isCandidateNonShot(onlyTimestamp), isTrue);
    expect(all.apply([goal, marked, onlyTimestamp]).map((it) => it['id']), ['a']);
  });
}
