import 'dart:convert';
import 'dart:io';

import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/features/review/tier_selection.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tiers_ui_test.dart' as harness;

class _BulkProject extends ProjectNotifier {
  _BulkProject(this.initial);

  final ProjectState initial;

  @override
  ProjectState build() => initial;
}

class _BulkReviewTransport implements EngineTransport {
  _BulkReviewTransport(this.initial)
    : stored = {
        for (final c in initial.candidates) c['id'] as String: {...c},
      };

  final ProjectState initial;
  final Map<String, JsonMap> stored;
  final writes = <(String, String)>[];

  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    switch (command) {
      case 'start_review':
        return {};
      case 'get_statistics':
        return {'statistics': initial.statistics};
      case 'list_candidates':
        return {
          'candidates': stored.values.toList(),
          'players': initial.players,
        };
      case 'review_candidate':
        final id = payload['candidate_id'] as String;
        final status = payload['status'] as String;
        writes.add((id, status));
        final original = initial.candidates.singleWhere((c) => c['id'] == id);
        stored[id] = {
          ...stored[id]!,
          'review_status': status,
          'review_reason': payload['reason'],
          'note': payload['note'],
          'selection_status': status == 'excluded'
              ? 'excluded'
              : status == 'included' || status == 'goal'
              ? 'included'
              : original['selection_status'],
          'tier': status == 'excluded'
              ? 'excluded'
              : status == 'included' || status == 'goal'
              ? 'must'
              : original['tier'],
          'tier_source':
              status == 'excluded' || status == 'included' || status == 'goal'
              ? 'user'
              : original['tier_source'],
        };
        return {'updated': true};
      case 'set_candidates_non_shot':
        final ids = (payload['candidate_ids'] as List).cast<String>();
        final nonShot = payload['is_non_shot'] == true;
        for (final id in ids) {
          writes.add((id, nonShot ? 'non_shot' : 'restore'));
          stored[id] = {...stored[id]!, 'is_non_shot': nonShot};
        }
        return {'updated': ids.length};
      default:
        throw StateError('Unexpected command: $command');
    }
  }
}

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
      'courtside.sidebar_extended': false,
    }),
  );

  harness.FakeProject groupedProject() {
    final notifier = harness.FakeProject();
    notifier.initial = harness.fixture().copyWith(
      candidates: [
        for (final i in [3, 4, 5])
          {...harness.fixture().candidates[i], 'likely_miss': i == 3},
      ],
    );
    return notifier;
  }

  testWidgets(
    'bulk miss confirms the filtered count, saves and undoes one batch',
    (tester) async {
      final fixture = harness.fixture();
      final initial = fixture.copyWith(
        candidates: [
          for (final (index, candidate) in fixture.candidates.take(5).indexed)
            {
              ...candidate,
              'tier': 'suspect',
              'tier_source': 'algorithm',
              'review_status': index == 2 ? 'second_review' : 'pending',
              'review_reason': index == 2 ? 'uncertain' : null,
              'selection_status': 'included',
              'likely_miss': index < 4,
              'note': 'Note $index',
              'tags': index >= 3 ? [fixture.players.first] : <JsonMap>[],
            },
        ],
      );
      final transport = _BulkReviewTransport(initial);
      final session = ProjectSession(EngineSession(transport));
      session.restore(
        const ProjectSessionCheckpoint(
          projectRoot: '/virtual/l505',
          projectId: 'tiers-ui-fixture',
        ),
      );
      final notifier = _BulkProject(initial);
      final app = await harness.pump(tester, notifier, session: session);
      const button = Key('review-bulk-miss');
      expect(find.text('可能没进 4 段 · 没看到进筐'), findsOneWidget);
      expect(find.byKey(button), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('review-tag-option-untagged')),
      );
      await tester.pumpAndSettle();
      expect(find.text('可能没进 3 段 · 没看到进筐'), findsOneWidget);

      await tester.tap(find.byKey(button));
      await tester.pumpAndSettle();
      expect(find.text('把这 2 段还没审的片段都标为未进？可随时撤销。'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(transport.writes, isEmpty);

      await tester.tap(find.byKey(button));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('review-bulk-miss-confirm')));
      await tester.pumpAndSettle();
      expect(transport.writes, [('c0', 'excluded'), ('c1', 'excluded')]);
      expect(notifier.reviewUndoDepth, 1);
      for (final candidate
          in app.container.read(projectProvider).candidates.take(2)) {
        expect(candidate['review_status'], 'excluded');
        expect(candidate['tier_source'], 'user');
        expect(transport.stored[candidate['id']]!['tier_source'], 'user');
      }
      for (final candidate in initial.candidates.skip(2)) {
        expect(transport.stored[candidate['id']], candidate);
      }
      expect(tester.widget<TextButton>(find.byKey(button)).onPressed, isNull);

      expect(find.byKey(const Key('inspector-undo')), findsNothing);
      await tester.tap(find.byKey(const Key('review-empty-undo')));
      await tester.pumpAndSettle();
      expect(notifier.reviewUndoDepth, 0);
      expect(transport.writes, [
        ('c0', 'excluded'),
        ('c1', 'excluded'),
        ('c1', 'pending'),
        ('c0', 'pending'),
      ]);
      expect(transport.stored.values.toList(), initial.candidates);
      expect(find.text('可能没进 3 段 · 没看到进筐'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('bulk miss control and confirmation are localized in English', (
    tester,
  ) async {
    await harness.pump(tester, groupedProject(), locale: const Locale('en'));
    expect(find.text('Mark all as missed'), findsOneWidget);
    await tester.tap(find.byKey(const Key('review-bulk-miss')));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    expect(
      find.text('Mark 1 unreviewed clip as missed? You can undo this action.'),
      findsOneWidget,
    );
    final texts = tester.widgetList<Text>(
      find.descendant(of: dialog, matching: find.byType(Text)),
    );
    expect(
      texts.every(
        (text) => !RegExp(r'[\u3400-\u9fff]').hasMatch(text.data ?? ''),
      ),
      isTrue,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('review-status-all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('review-bulk-miss')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  if (const String.fromEnvironment('BHE_TIERS_SCREENSHOTS').isNotEmpty) {
    for (final hasFold in [true, false]) {
      testWidgets('L505 screenshot ${hasFold ? 'with' : 'without'} fold', (
        tester,
      ) async {
        final notifier = groupedProject();
        if (!hasFold) {
          notifier.initial = notifier.initial.copyWith(
            candidates: [
              for (final c in notifier.initial.candidates)
                {...c, 'likely_miss': false},
            ],
          );
        }
        await harness.pump(tester, notifier, size: const Size(1428, 880));
        expect(
          find.byKey(const Key('review-bulk-miss')),
          hasFold ? findsOneWidget : findsNothing,
        );
        expect(tester.takeException(), isNull);
        await harness.screenshot(
          tester,
          hasFold ? 'l505-with-fold' : 'l505-without-fold',
        );
      });
    }
  }

  testWidgets(
    'collapsed group stays suspect and is skipped by arrows and Z; expanded is reviewable',
    (tester) async {
      final notifier = groupedProject();
      await harness.pump(tester, notifier);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('review-status-suspect')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      expect(find.text('可能没进 1 段 · 没看到进筐'), findsOneWidget);
      expect(find.byKey(const ValueKey('candidate-row-c3')), findsNothing);
      expect(find.text('片段 00:45'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(find.text('片段 00:54'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      expect(find.text('片段 00:54'), findsOneWidget);
      expect(notifier.current.candidates.first['tier'], 'suspect');
      await tester.tap(find.byKey(const Key('review-likely-miss-group')));
      await tester.pumpAndSettle();
      final normal = tester.getTopLeft(
        find.byKey(const ValueKey('candidate-row-c5')),
      );
      final far = tester.getTopLeft(
        find.byKey(const ValueKey('candidate-row-c3')),
      );
      expect(
        far.dy,
        greaterThan(normal.dy),
        reason: 'group must sink even when its event is earlier',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      expect(find.text('片段 00:36'), findsOneWidget);
      expect(find.text('可能没进 · 没看到球穿过篮筐'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.pumpAndSettle();
      expect(notifier.current.candidates.first['tier'], 'must');
      expect(candidateLikelyMiss(notifier.current.candidates.first), isFalse);
      // With wrap-around review, marking the tail item advances back to the
      // first unreviewed clip (c4 @ 00:45); re-select c3 to flip its verdict.
      expect(find.text('片段 00:45'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('candidate-row-c3')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.backquote);
      await tester.pumpAndSettle();
      expect(notifier.current.candidates.first['tier'], 'excluded');
      await tester.tap(find.byKey(const ValueKey('review-status-excluded')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('candidate-row-c3')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.pumpAndSettle();
      expect(notifier.current.candidates.first['tier'], 'must');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('all tab shows every candidate and keeps filters effective', (
    tester,
  ) async {
    final notifier = groupedProject();
    await harness.pump(tester, notifier);
    await tester.tap(find.byKey(const ValueKey('review-status-all')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('review-status-all')),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('candidate-row-c3')),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('candidate-row-c3')), findsOneWidget);
    expect(find.byKey(const Key('review-likely-miss-group')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('candidate-row-c3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inspector-keep')));
    await tester.pumpAndSettle();
    expect(notifier.current.candidates.first['tier'], 'must');
    expect(find.byKey(const ValueKey('candidate-row-c3')), findsOneWidget);

    // A secondary tag filter still limits the all-candidates list.
    await tester.tap(find.byKey(const ValueKey('review-tag-option-untagged')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('review-likely-miss-group')), findsNothing);
    expect(find.byKey(const ValueKey('candidate-row-c5')), findsOneWidget);
    expect(find.byKey(const ValueKey('candidate-row-c3')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'all tab interleaves likely_miss chronologically across segments while suspect keeps fold at bottom',
    (tester) async {
      final notifier = harness.FakeProject();
      notifier.initial = harness.fixture().copyWith(
        videos: const [
          {'id': 'v1', 'source_exists': false},
          {'id': 'v2', 'source_exists': false},
        ],
        video: const {'id': 'v1', 'source_exists': false},
        players: const [],
        candidates: [
          {
            'id': 's1_miss',
            'video_id': 'v1',
            'segment': 1,
            'event_time_ms': 10000,
            'default_start_ms': 7000,
            'default_end_ms': 11000,
            'tier': 'suspect',
            'tier_source': 'algorithm',
            'review_status': 'pending',
            'selection_status': 'pending',
            'likely_miss': true,
            'evidence_json': jsonEncode({
              'score': 0,
              'rim_check': {'status': 'unsure'},
            }),
            'tags': const <JsonMap>[],
          },
          {
            'id': 's1_goal',
            'video_id': 'v1',
            'segment': 1,
            'event_time_ms': 20000,
            'default_start_ms': 17000,
            'default_end_ms': 21000,
            'tier': 'must',
            'tier_source': 'algorithm',
            'review_status': 'pending',
            'selection_status': 'included',
            'likely_miss': false,
            'tags': const <JsonMap>[],
          },
          {
            'id': 's1_susp',
            'video_id': 'v1',
            'segment': 1,
            'event_time_ms': 30000,
            'default_start_ms': 27000,
            'default_end_ms': 31000,
            'tier': 'suspect',
            'tier_source': 'algorithm',
            'review_status': 'pending',
            'selection_status': 'pending',
            'likely_miss': false,
            'tags': const <JsonMap>[],
          },
          {
            'id': 's2_miss',
            'video_id': 'v2',
            'segment': 2,
            'event_time_ms': 5000,
            'default_start_ms': 2000,
            'default_end_ms': 6000,
            'tier': 'suspect',
            'tier_source': 'algorithm',
            'review_status': 'pending',
            'selection_status': 'pending',
            'likely_miss': true,
            'evidence_json': jsonEncode({
              'score': 0,
              'rim_check': {'status': 'skipped'},
            }),
            'tags': const <JsonMap>[],
          },
          {
            'id': 's2_susp',
            'video_id': 'v2',
            'segment': 2,
            'event_time_ms': 15000,
            'default_start_ms': 12000,
            'default_end_ms': 16000,
            'tier': 'suspect',
            'tier_source': 'algorithm',
            'review_status': 'pending',
            'selection_status': 'pending',
            'likely_miss': false,
            'tags': const <JsonMap>[],
          },
        ],
      );
      await harness.pump(tester, notifier, size: const Size(1428, 960));

      // Suspect tab keeps likely_miss collapsed at bottom and sunk when expanded.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('review-status-suspect')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      expect(find.text('可能没进 2 段 · 没看到进筐'), findsOneWidget);
      expect(find.byKey(const ValueKey('candidate-row-s1_miss')), findsNothing);
      expect(find.byKey(const ValueKey('candidate-row-s2_miss')), findsNothing);
      await tester.tap(find.byKey(const Key('review-likely-miss-group')));
      await tester.pumpAndSettle();
      expect(
        tester
            .getTopLeft(find.byKey(const ValueKey('candidate-row-s1_miss')))
            .dy,
        greaterThan(
          tester
              .getTopLeft(find.byKey(const ValueKey('candidate-row-s2_susp')))
              .dy,
        ),
      );
      await tester.tap(find.byKey(const Key('review-likely-miss-group')));
      await tester.pumpAndSettle();

      // All tab interleaves all candidates strictly by (segment, event_time_ms).
      await tester.tap(find.byKey(const ValueKey('review-status-all')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('review-status-all')),
          matching: find.text('5'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('review-likely-miss-group')), findsNothing);

      final orderedIds = [
        's1_miss',
        's1_goal',
        's1_susp',
        's2_miss',
        's2_susp',
      ];
      final ys = [
        for (final id in orderedIds)
          tester.getTopLeft(find.byKey(ValueKey('candidate-row-$id'))).dy,
      ];
      for (var i = 1; i < ys.length; i++) {
        expect(
          ys[i],
          greaterThan(ys[i - 1]),
          reason:
              '${orderedIds[i]} must appear after ${orderedIds[i - 1]} in All tab',
        );
      }
      await tester.tap(find.byKey(const ValueKey('review-status-must')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('candidate-row-s1_goal')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('review-likely-miss-group')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('review-status-all')));
      await tester.pumpAndSettle();

      // Keyboard navigation follows chronological order across segments.
      await tester.tap(find.byKey(const ValueKey('candidate-row-s1_miss')));
      await tester.pumpAndSettle();
      expect(find.text('第 1 段 · 00:10'), findsOneWidget);
      for (final expected in [
        '第 1 段 · 00:20',
        '第 1 段 · 00:30',
        '第 2 段 · 00:05',
        '第 2 段 · 00:15',
      ]) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(find.text(expected), findsOneWidget);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(find.text('第 2 段 · 00:05'), findsOneWidget);

      // Reviewing from first to last advances monotonically without looping back to seg 1.
      await tester.tap(find.byKey(const ValueKey('candidate-row-s1_miss')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
      await tester.pumpAndSettle();
      expect(find.text('第 1 段 · 00:20'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.pumpAndSettle();
      expect(find.text('第 1 段 · 00:30'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.pumpAndSettle();
      expect(find.text('第 2 段 · 00:05'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
      await tester.pumpAndSettle();
      expect(find.text('第 2 段 · 00:15'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.pumpAndSettle();
      expect(find.text('第 2 段 · 00:15'), findsOneWidget);
      expect(find.text('本页已审完'), findsOneWidget);

      // Undoing s2_susp then s2_miss restores s2_miss in place between s1_susp and s2_susp.
      await tester.tap(find.byKey(const Key('inspector-undo')));
      await tester.pumpAndSettle();
      expect(find.text('第 2 段 · 00:15'), findsOneWidget);
      await tester.tap(find.byKey(const Key('inspector-undo')));
      await tester.pumpAndSettle();
      expect(find.text('第 2 段 · 00:05'), findsOneWidget);
      final s1SuspY = tester
          .getTopLeft(find.byKey(const ValueKey('candidate-row-s1_susp')))
          .dy;
      final s2MissY = tester
          .getTopLeft(find.byKey(const ValueKey('candidate-row-s2_miss')))
          .dy;
      final s2SuspY = tester
          .getTopLeft(find.byKey(const ValueKey('candidate-row-s2_susp')))
          .dy;
      expect(s2MissY, greaterThan(s1SuspY));
      expect(s2SuspY, greaterThan(s2MissY));

      // Returning to Suspect tab still keeps likely_miss collapsed.
      await tester.tap(find.byKey(const ValueKey('review-status-suspect')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('review-likely-miss-group')), findsOneWidget);
      expect(find.byKey(const ValueKey('candidate-row-s2_miss')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'only likely misses still show an expandable group and can be manually excluded',
    (tester) async {
      final notifier = groupedProject();
      notifier.initial = notifier.initial.copyWith(
        candidates: [notifier.initial.candidates.first],
      );
      await harness.pump(tester, notifier);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('review-status-suspect')),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('review-likely-miss-group')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.pumpAndSettle();
      expect(notifier.current.candidates.first['tier'], 'suspect');
      await tester.tap(find.byKey(const Key('review-likely-miss-group')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
      await tester.pumpAndSettle();
      expect(notifier.current.candidates.first['tier'], 'excluded');
      expect(notifier.current.candidates.first['tier_source'], 'user');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'marking expanded likely-miss rows goal, miss, or non-shot keeps them below the fold header until tab switch',
    (tester) async {
      Map<String, dynamic> row(
        String id,
        int timeMs, {
        required bool likelyMiss,
      }) => {
        'id': id,
        'video_id': 'v1',
        'event_time_ms': timeMs,
        'default_start_ms': timeMs - 2000,
        'default_end_ms': timeMs + 3000,
        'tier': 'suspect',
        'tier_source': 'algorithm',
        'tier_reason': likelyMiss ? 'no_crossing' : 'unsure',
        'review_status': 'pending',
        'likely_miss': likelyMiss,
        'player_ids': const <String>[],
        'player_names': const <String>[],
      };
      final initial = harness.fixture().copyWith(
        candidates: [
          row('s_top', 5000, likelyMiss: false),
          row('m_goal', 15000, likelyMiss: true),
          row('m_miss', 25000, likelyMiss: true),
          row('m_nonshot', 35000, likelyMiss: true),
        ],
        players: const [],
      );
      final transport = _BulkReviewTransport(initial);
      final session = ProjectSession(EngineSession(transport));
      session.restore(
        const ProjectSessionCheckpoint(
          projectRoot: '/synthetic/likely-miss-retain',
          projectId: 'p1',
          videoId: 'v1',
        ),
      );
      await harness.pump(
        tester,
        _BulkProject(initial),
        session: session,
        size: const Size(1280, 900),
      );

      final group = find.byKey(const Key('review-likely-miss-group'));
      expect(find.text('可能没进 3 段 · 没看到进筐'), findsOneWidget);
      await tester.tap(group);
      await tester.pumpAndSettle();

      double rowY(String id) =>
          tester.getTopLeft(find.byKey(ValueKey('candidate-row-$id'))).dy;
      double groupY() => tester.getTopLeft(group).dy;

      // Mark m_goal as goal, m_miss as excluded, m_nonshot as non-shot via row buttons.
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('candidate-row-m_goal')),
          matching: find.byIcon(Icons.check_rounded),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('candidate-row-m_miss')),
          matching: find.byIcon(Icons.close_rounded),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('candidate-row-m_nonshot')),
          matching: find.byIcon(LucideIcons.ban),
        ),
      );
      await tester.pumpAndSettle();

      // All three remain in place below the fold header in original order.
      final headerY = groupY();
      expect(rowY('s_top'), lessThan(headerY));
      expect(rowY('m_goal'), greaterThan(headerY));
      expect(rowY('m_miss'), greaterThan(rowY('m_goal')));
      expect(rowY('m_nonshot'), greaterThan(rowY('m_miss')));

      // Switching tabs and coming back clears retained sets and removes all three.
      await tester.tap(find.byKey(const ValueKey('review-status-must')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('candidate-row-m_goal')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('review-status-suspect')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('candidate-row-s_top')), findsOneWidget);
      expect(find.byKey(const ValueKey('candidate-row-m_goal')), findsNothing);
      expect(find.byKey(const ValueKey('candidate-row-m_miss')), findsNothing);
      expect(find.byKey(const ValueKey('candidate-row-m_nonshot')), findsNothing);
      expect(find.byKey(const Key('review-likely-miss-group')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  // Optional local evidence rendering uses a read-only snapshot, never a live DB.
  const snapshot = String.fromEnvironment('BHE_L439B_FIXTURE');
  if (snapshot.isNotEmpty) {
    for (final width in [1428.0, 1280.0]) {
      testWidgets('L439b l437 snapshot ${width.toInt()} collapsed expanded', (
        tester,
      ) async {
        late List<Map<String, dynamic>> candidates;
        await tester.runAsync(() async {
          candidates = (jsonDecode(await File(snapshot).readAsString()) as List)
              .map((c) => Map<String, dynamic>.from(c as Map))
              .toList();
        });
        final notifier = harness.FakeProject();
        notifier.initial = harness.fixture().copyWith(
          candidates: candidates,
          players: [],
        );
        await harness.pump(tester, notifier, size: Size(width, 880));
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('review-status-must')),
            matching: find.text('8'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('review-status-suspect')),
            matching: find.text('34'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('review-status-excluded')),
            matching: find.text('21'),
          ),
          findsOneWidget,
        );
        final group = find.byKey(const Key('review-likely-miss-group'));
        // The group is genuinely at the end, not a duplicated sticky header.
        await tester.scrollUntilVisible(
          group,
          500,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        expect(find.text('可能没进 65 段 · 没看到进筐'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await harness.screenshot(tester, 'l439b-${width.toInt()}-collapsed');
        await tester.tap(group);
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView).last, const Offset(0, -250));
        await tester.pumpAndSettle();
        final firstLikely = candidates.firstWhere(candidateLikelyMiss);
        await tester.tap(find.byKey(ValueKey('tier-dot-${firstLikely['id']}')));
        await tester.pumpAndSettle();
        expect(find.text('可能没进 · 没看到球穿过篮筐'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await harness.screenshot(tester, 'l439b-${width.toInt()}-expanded');
      });
    }
  }
}
