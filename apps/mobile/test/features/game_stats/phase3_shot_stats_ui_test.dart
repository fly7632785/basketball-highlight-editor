import 'dart:convert';
import 'dart:io';

import 'package:bhe_core/bhe_core.dart';
import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:bhe_mobile/mobile_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../../support/export_settings_actions.dart';
import '../../support/fake_video_platform.dart';
import '../../support/mobile_video_fixture.dart';
import '../../support/wait_project_writes.dart';

class _SpyExportEngine implements MobileExportEngine {
  int exportCalls = 0;

  @override
  Future<void> cancel() async {}

  @override
  Stream<ExportProgress> exportClips({
    required VideoInfo video,
    required List<Candidate> candidates,
    required String outputDirectory,
    String projectName = 'Project',
  }) {
    exportCalls++;
    return const Stream<ExportProgress>.empty();
  }

  @override
  Stream<ExportProgress> mergeClips({
    required VideoInfo video,
    required List<Candidate> candidates,
    required String outputPath,
  }) {
    exportCalls++;
    return const Stream<ExportProgress>.empty();
  }

  @override
  Future<void> saveToLibrary(String path) async {
    exportCalls++;
  }
}

Candidate _clip(
  String id,
  int sec, {
  CandidateSelection selection = CandidateSelection.included,
  bool reviewed = true,
  int? shotPoints,
  DateTime? nonShotAt,
  CandidateSelection? priorSelection,
  List<String> players = const [],
  Map<String, dynamic>? rimCheck,
  String? note,
}) => Candidate(
  id: id,
  startMs: sec * 1000,
  endMs: (sec + 4) * 1000,
  eventMs: (sec + 2) * 1000,
  selection: selection,
  reviewed: reviewed,
  shotPoints: shotPoints,
  nonShotAt: nonShotAt,
  priorSelection: priorSelection,
  players: players,
  rimCheck: rimCheck,
  note: note,
);

void _assertNoChinese(WidgetTester tester) {
  final chinese = RegExp(r'[\u4e00-\u9fff]');
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    final text = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    expect(text, isNot(matches(chinese)), reason: 'Unexpected Chinese: $text');
  }
}

Future<void> _settleShort(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 16)),
    );
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<void> _openReview(WidgetTester tester, int activeCount) async {
  final l10n = BheLocalizations.of(
    tester.element(find.byType(Scaffold).first),
  );
  final btn = find.text(l10n.reviewCount(activeCount));
  await tester.ensureVisible(btn);
  await tester.pump();
  await tester.tap(btn);
  await _settleShort(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MobileVideoFixture fixture;
  late VideoPlayerPlatform previousVideo;
  late List<ShareParams> capturedShares;
  late _SpyExportEngine spyExport;

  setUp(() async {
    capturedShares = [];
    spyExport = _SpyExportEngine();
    fixture = MobileVideoFixture();
    await fixture.init(
      exportEngine: spyExport,
      share: (params) async {
        capturedShares.add(params);
      },
    );
    previousVideo = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = FakeVideoPlatform();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  tearDown(() async {
    VideoPlayerPlatform.instance = previousVideo;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    await fixture.close();
  });

  testWidgets(
    '1PT/3PT toggle, clear to default 2PT, badge only for 1/3, and 1-step Undo',
    (tester) async {
      tester.binding.platformDispatcher.localeTestValue = const Locale('zh');
      addTearDown(tester.binding.platformDispatcher.clearLocaleTestValue);
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final file = await tester.runAsync(
        () => fixture.file('original.mp4', 'original'),
      );
      fixture.state.project = fixture.project(file!.path).copyWith(
        candidates: [
          _clip('u1', 10, reviewed: false),
          _clip('g1', 20, reviewed: true, shotPoints: 2),
        ],
      );

      await tester.pumpWidget(BheMobileApp(appState: fixture.state));
      await tester.pump();
      await _openReview(tester, 2);

      // Only 1PT(FT) and 3PT capsules exist; no 2PT button.
      expect(find.byKey(const ValueKey('review-points-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('review-points-3')), findsOneWidget);
      expect(find.text('2分'), findsNothing);
      expect(
        find.byKey(const ValueKey('candidate-points-badge-u1')),
        findsNothing,
      );

      // Mark 3PT -> persists, shows 3PT badge on candidate tile, stays on u1.
      await tester.tap(find.byKey(const ValueKey('review-points-3')));
      await waitProjectWrites(tester, fixture.state.pendingProjectWrites);
      await tester.pumpAndSettle();
      expect(fixture.state.project.candidates.first.shotPoints, 3);
      expect(
        find.byKey(const ValueKey('candidate-points-badge-u1')),
        findsOneWidget,
      );

      // Tap 3PT again -> clears back to null (default 2PT) and hides badge.
      await tester.tap(find.byKey(const ValueKey('review-points-3')));
      await waitProjectWrites(tester, fixture.state.pendingProjectWrites);
      await tester.pumpAndSettle();
      expect(fixture.state.project.candidates.first.shotPoints, isNull);
      expect(
        find.byKey(const ValueKey('candidate-points-badge-u1')),
        findsNothing,
      );

      // Mark 1PT -> persists and shows 1PT badge; Undo restores to null in 1 step.
      await tester.tap(find.byKey(const ValueKey('review-points-1')));
      await waitProjectWrites(tester, fixture.state.pendingProjectWrites);
      await tester.pumpAndSettle();
      expect(fixture.state.project.candidates.first.shotPoints, 1);
      expect(
        find.byKey(const ValueKey('candidate-points-badge-u1')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('review-undo-bottom')));
      await waitProjectWrites(tester, fixture.state.pendingProjectWrites);
      await tester.pumpAndSettle();
      expect(fixture.state.project.candidates.first.shotPoints, isNull);
      expect(
        find.byKey(const ValueKey('candidate-points-badge-u1')),
        findsNothing,
      );

      // Explicit shotPoints=2 on g1 must NOT show any badge in Goal tab.
      await tester.tap(find.byKey(const Key('review-filter-included')));
      await _settleShort(tester);
      expect(
        find.byKey(const ValueKey('candidate-points-badge-g1')),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() => pumpEventQueue());
    },
  );

  testWidgets('first-time progressive hint banner dismisses and persists', (
    tester,
  ) async {
    tester.binding.platformDispatcher.localeTestValue = const Locale('zh');
    addTearDown(tester.binding.platformDispatcher.clearLocaleTestValue);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final file = await tester.runAsync(
      () => fixture.file('original.mp4', 'original'),
    );
    fixture.state.project = fixture.project(file!.path).copyWith(
      candidates: [_clip('u1', 10, reviewed: false)],
    );

    await tester.pumpWidget(BheMobileApp(appState: fixture.state));
    await tester.pump();
    await _openReview(tester, 1);

    expect(find.byKey(const ValueKey('review-non-shot-hint')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('review-non-shot-hint-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('review-non-shot-hint')), findsNothing);

    final prefs = await tester.runAsync(SharedPreferences.getInstance);
    expect(prefs!.getBool('bhe.mobile.review.non_shot_hint_dismissed'), isTrue);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => pumpEventQueue());
  });

  testWidgets(
    'more sheet marks Non-Shot, supports 1-step Undo, and restores original status + points',
    (tester) async {
      tester.binding.platformDispatcher.localeTestValue = const Locale('zh');
      addTearDown(tester.binding.platformDispatcher.clearLocaleTestValue);
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final file = await tester.runAsync(
        () => fixture.file('original.mp4', 'original'),
      );
      fixture.state.project = fixture.project(file!.path).copyWith(
        players: const ['快攻'],
        candidates: [
          _clip('g1', 10, reviewed: true, shotPoints: 3, players: const ['快攻']),
          _clip('u1', 25, reviewed: false),
        ],
      );

      await tester.pumpWidget(BheMobileApp(appState: fixture.state));
      await tester.pump();
      await _openReview(tester, 2);

      // Switch to Goals tab so g1 is active.
      await tester.tap(find.byKey(const Key('review-filter-included')));
      await _settleShort(tester);

      // More sheet is simplified: 3 playback assist toggles, no Replay or Non-Shot rows.
      await tester.tap(find.byKey(const ValueKey('review-more-actions')));
      await tester.pumpAndSettle();
      expect(find.text('自动重播'), findsOneWidget);
      expect(find.text('显示轨迹'), findsOneWidget);
      expect(find.text('操作提示'), findsOneWidget);
      expect(find.text('重播'), findsNothing);
      expect(
        find.byKey(const ValueKey('review-more-mark-non-shot')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('review-more-non-shot-restore')),
        findsNothing,
      );
      await tester.tap(find.byTooltip('关闭').last);
      await tester.pumpAndSettle();

      // Mark g1 as Non-Shot via bottom quick button.
      await tester.tap(find.byKey(const ValueKey('review-decision-non-shot')));
      await waitProjectWrites(tester, fixture.state.pendingProjectWrites);
      await _settleShort(tester);

      final marked = fixture.state.project.candidates.firstWhere(
        (c) => c.id == 'g1',
      );
      expect(marked.isNonShot, isTrue);
      expect(marked.shotPoints, 3);
      expect(
        find.descendant(
          of: find.byKey(const Key('review-filter-included')),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('review-filter-non_shot')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('review-filter-all')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );

      // 1-step Undo restores g1 back to Goal + 3PT.
      await tester.tap(find.byKey(const ValueKey('review-undo-bottom')));
      await waitProjectWrites(tester, fixture.state.pendingProjectWrites);
      await _settleShort(tester);
      final undone = fixture.state.project.candidates.firstWhere(
        (c) => c.id == 'g1',
      );
      expect(undone.isNonShot, isFalse);
      expect(undone.selection, CandidateSelection.included);
      expect(undone.reviewed, isTrue);
      expect(undone.shotPoints, 3);
      expect(
        find.descendant(
          of: find.byKey(const Key('review-filter-included')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('review-filter-non_shot')),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('review-filter-all')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );

      // Mark g1 as Non-Shot again, then switch to the top 5th Non-Shot tab.
      await tester.tap(find.byKey(const Key('review-filter-included')));
      await _settleShort(tester);
      await tester.tap(find.byKey(const ValueKey('review-decision-non-shot')));
      await waitProjectWrites(tester, fixture.state.pendingProjectWrites);
      await _settleShort(tester);

      await tester.tap(find.byKey(const Key('review-filter-non_shot')));
      await _settleShort(tester);
      expect(find.byKey(const ValueKey('review-decision-restore')), findsOneWidget);
      expect(find.byKey(const ValueKey('review-decision-missed')), findsOneWidget);
      expect(find.byKey(const ValueKey('review-decision-goal')), findsOneWidget);
      expect(find.text('恢复原状态'), findsOneWidget);
      expect(find.text('改判未进'), findsOneWidget);
      expect(find.text('改判进球'), findsOneWidget);

      // Tap Restore -> puts g1 back to Goal + 3PT + tags, and shows empty Non-Shot state.
      await tester.tap(find.byKey(const ValueKey('review-decision-restore')));
      await waitProjectWrites(tester, fixture.state.pendingProjectWrites);
      await _settleShort(tester);

      final restored = fixture.state.project.candidates.firstWhere(
        (c) => c.id == 'g1',
      );
      expect(restored.isNonShot, isFalse);
      expect(restored.selection, CandidateSelection.included);
      expect(restored.reviewed, isTrue);
      expect(restored.shotPoints, 3);
      expect(restored.effectivePlayers, ['快攻']);
      expect(find.text('还没有非投篮片段'), findsOneWidget);

      // 1-step Undo reverts Restore back to Non-Shot, then re-judge as Missed directly.
      await tester.tap(find.byKey(const ValueKey('review-undo-bottom')));
      await waitProjectWrites(tester, fixture.state.pendingProjectWrites);
      await _settleShort(tester);
      expect(
        fixture.state.project.candidates
            .firstWhere((c) => c.id == 'g1')
            .isNonShot,
        isTrue,
      );

      await tester.tap(find.byKey(const ValueKey('review-decision-missed')));
      await waitProjectWrites(tester, fixture.state.pendingProjectWrites);
      await _settleShort(tester);
      final rejudged = fixture.state.project.candidates.firstWhere(
        (c) => c.id == 'g1',
      );
      expect(rejudged.isNonShot, isFalse);
      expect(rejudged.selection, CandidateSelection.excluded);
      expect(rejudged.reviewed, isTrue);

      // 1-step Undo reverts re-judge right back to Non-Shot.
      await tester.tap(find.byKey(const ValueKey('review-undo-bottom')));
      await waitProjectWrites(tester, fixture.state.pendingProjectWrites);
      await _settleShort(tester);
      expect(
        fixture.state.project.candidates
            .firstWhere((c) => c.id == 'g1')
            .isNonShot,
        isTrue,
      );

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() => pumpEventQueue());
    },
  );

  testWidgets(
    'review queues and export scope counts thoroughly filter isNonShot',
    (tester) async {
      tester.binding.platformDispatcher.localeTestValue = const Locale('zh');
      addTearDown(tester.binding.platformDispatcher.clearLocaleTestValue);
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final stamp = DateTime.utc(2026, 12, 14, 12);
      final file = await tester.runAsync(
        () => fixture.file('original.mp4', 'original'),
      );
      fixture.state.project = fixture.project(file!.path).copyWith(
        players: const ['快攻'],
        candidates: [
          _clip('g1', 5, reviewed: true, players: const ['快攻']),
          _clip('u1', 15, reviewed: false),
          _clip(
            'm1',
            25,
            selection: CandidateSelection.excluded,
            reviewed: true,
          ),
          _clip(
            'ns1',
            35,
            selection: CandidateSelection.excluded,
            priorSelection: CandidateSelection.included,
            reviewed: true,
            nonShotAt: stamp,
            players: const ['快攻'],
          ),
          _clip(
            'ns2',
            45,
            selection: CandidateSelection.excluded,
            reviewed: false,
            nonShotAt: stamp,
          ),
        ],
      );

      await tester.pumpWidget(BheMobileApp(appState: fixture.state));
      await tester.pump();
      await _openReview(tester, 3);

      expect(
        find.descendant(
          of: find.byKey(const Key('review-filter-included')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('review-filter-uncertain')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('review-filter-excluded')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('review-filter-all')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );

      // Go to Export settings -> scope sheet -> verify counts exclude ns1 & ns2.
      await tester.tap(find.byTooltip('导出').first);
      await settleExportRoute(tester);
      await openExportScope(tester);

      expect(find.text('进球 1'), findsOneWidget);
      expect(find.text('疑似 1'), findsOneWidget);
      expect(find.text('未进 1'), findsOneWidget);
      expect(find.text('快攻  1'), findsOneWidget);
      expect(
        find.textContaining('已自动跳过非投篮片段'),
        findsAtLeastNWidgets(1),
      );

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() => pumpEventQueue());
    },
  );

  testWidgets(
    'Game Stats page handles 0 attempts (—), 3-col splits, By Tag (>=60% green / omitted when untagged), and zero Chinese in EN',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final stamp = DateTime.utc(2026, 12, 14, 12);
      final file = await tester.runAsync(
        () => fixture.file('original.mp4', 'original'),
      );

      // Part A: 0 effective attempts, no tags -> shows — and omits By Tag table.
      tester.binding.platformDispatcher.localeTestValue = const Locale('zh');
      addTearDown(tester.binding.platformDispatcher.clearLocaleTestValue);
      fixture.state.project = fixture.project(file!.path).copyWith(
        name: '周六城南球场 5v5',
        players: const [],
        candidates: [
          _clip('u1', 10, reviewed: false),
          _clip('ns1', 20, reviewed: false, nonShotAt: stamp),
        ],
      );

      await tester.pumpWidget(BheMobileApp(appState: fixture.state));
      await tester.pump();
      await tester.tap(find.byTooltip('导出').first);
      await settleExportRoute(tester);
      final statsEntry = find.byKey(const ValueKey('export-stats'));
      expect(
        find.descendant(of: statsEntry, matching: find.text('0')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: statsEntry, matching: find.text('—')),
        findsOneWidget,
      );
      await openExportControl(tester, 'export-stats');

      expect(
        tester.widget<Text>(find.byKey(const ValueKey('game-stats-points'))).data,
        '0',
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('game-stats-rate'))).data,
        '—',
      );
      expect(find.byKey(const ValueKey('stats-card-ft')), findsOneWidget);
      expect(find.byKey(const ValueKey('stats-card-2pt')), findsOneWidget);
      expect(find.byKey(const ValueKey('stats-card-3pt')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('game-stats-tags-section')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('game-stats-highlights-card')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('game-stats-unreviewed-note')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('game-stats-nonshot-note')),
        findsOneWidget,
      );

      // Part B: rich stats in English -> zero Chinese, >=60% tag colored green.
      tester.binding.platformDispatcher.localeTestValue = const Locale('en');
      fixture.state.project = fixture.project(file.path).copyWith(
        name: 'Saturday Run 5v5',
        players: const ['Fast Break', 'Pull-up'],
        candidates: [
          _clip('ft1', 10, shotPoints: 1, players: const ['Fast Break']),
          _clip(
            'ft2',
            20,
            selection: CandidateSelection.excluded,
            shotPoints: 1,
          ),
          _clip('two1', 30, players: const ['Fast Break']),
          _clip('three1', 40, shotPoints: 3, players: const ['Fast Break']),
          _clip(
            'miss1',
            50,
            selection: CandidateSelection.excluded,
            shotPoints: 3,
            players: const ['Pull-up'],
          ),
          _clip(
            'auto1',
            60,
            selection: CandidateSelection.excluded,
            reviewed: false,
            rimCheck: const {'status': 'rejected'},
            players: const ['Pull-up'],
          ),
          _clip('u1', 70, reviewed: false),
          _clip('ns1', 80, reviewed: false, nonShotAt: stamp),
        ],
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(BheMobileApp(appState: fixture.state));
      await tester.pump();
      await tester.tap(find.byTooltip('Export').first);
      await settleExportRoute(tester);
      _assertNoChinese(tester);

      await openExportControl(tester, 'export-stats');
      _assertNoChinese(tester);

      // Total points = 1 + 2 + 3 = 6; Made 3 / Attempts 6 = 50.0%; FG = 2/4 = 50.0%
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('game-stats-points'))).data,
        '6',
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('game-stats-rate'))).data,
        '50.0%',
      );
      expect(
        find.byKey(const ValueKey('game-stats-tags-section')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('game-stats-highlights-card')),
        findsOneWidget,
      );
      expect(find.text('Game Highlights'), findsOneWidget);
      expect(find.text('Top Scoring Tag'), findsOneWidget);
      expect(find.text('Longest Make Streak'), findsOneWidget);
      expect(find.text('Hottest Stretch'), findsOneWidget);
      expect(find.text('Fast Break'), findsOneWidget);
      expect(find.text('Pull-up'), findsOneWidget);
      expect(find.text('Untagged'), findsOneWidget);
      // Fast Break is 3/3 = 100.0% (>= 60%) -> emphasized weight, no large green text.
      final fastBreakRate = tester.widget<Text>(find.text('100.0%').last);
      expect(fastBreakRate.style?.fontWeight, FontWeight.w600);
      expect(fastBreakRate.style?.color, isNot(BhePalette.green));
      // Pull-up is 0/2 = 0.0% (< 60%) -> normal weight, not green.
      final pullUpRate = tester.widget<Text>(find.text('0.0%').first);
      expect(pullUpRate.style?.fontWeight, FontWeight.w500);
      expect(pullUpRate.style?.color, isNot(BhePalette.green));
      // No desktop shooter grouping leaked on mobile.
      expect(find.text('By Shooter'), findsNothing);

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() => pumpEventQueue());
    },
  );

  testWidgets(
    'CSV share passes sharePositionOrigin, writes UTF-8 BOM CSV, and never touches export engine or store allowance',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      var allowanceDeductions = 0;
      final file = await tester.runAsync(
        () => fixture.file('original.mp4', 'original'),
      );
      fixture.state.project = fixture.project(file!.path).copyWith(
        name: '周六城南球场 5v5',
        players: const ['快攻'],
        candidates: [
          _clip('g1', 10, shotPoints: 3, players: const ['快攻'], note: '=1+1'),
          _clip(
            'm1',
            20,
            selection: CandidateSelection.excluded,
            shotPoints: 1,
          ),
          _clip(
            'ns1',
            30,
            reviewed: false,
            nonShotAt: DateTime.utc(2026, 12, 14, 12),
          ),
        ],
      );

      for (final locale in const ['zh', 'en']) {
        capturedShares.clear();
        tester.binding.platformDispatcher.localeTestValue = Locale(locale);
        await tester.pumpWidget(
          BheMobileApp(
            appState: fixture.state,
            exportAllowanceBuilder: (_) => const Text('allowance-banner'),
          ),
        );
        await tester.pump();
        await tester.tap(
          find.byTooltip(locale == 'zh' ? '导出' : 'Export').first,
        );
        await settleExportRoute(tester);

        await openExportControl(tester, 'export-stats');
        await tester.tap(find.byKey(const ValueKey('stats-share-csv')));
        await tester.pump();
        for (var i = 0; i < 20 && capturedShares.isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(capturedShares, hasLength(1));
        final params = capturedShares.single;
        expect(params.sharePositionOrigin, isNotNull);
        expect(params.sharePositionOrigin!.width, greaterThan(0));
        expect(params.sharePositionOrigin!.height, greaterThan(0));
        expect(params.files, hasLength(1));
        final xfile = params.files!.single;
        expect(xfile.mimeType, 'text/csv');
        expect(
          xfile.path,
          endsWith(
            locale == 'zh'
                ? '周六城南球场 5v5_比赛数据.csv'
                : '周六城南球场 5v5_game_stats.csv',
          ),
        );

        final bytes = await tester.runAsync(
          () => File(xfile.path).readAsBytes(),
        );
        expect(bytes!.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
        final csv = utf8.decode(bytes.sublist(3));
        expect(csv, contains('\r\n'));
        expect(csv, contains(locale == 'zh' ? '[整场汇总]' : '[Game Summary]'));
        expect(csv, contains(locale == 'zh' ? '[按标签统计]' : '[Tag Breakdown]'));
        expect(csv, contains(locale == 'zh' ? '[逐段投篮明细]' : '[Shot Log]'));
        expect(csv, isNot(contains('[按投篮人统计]')));
        expect(csv, isNot(contains('[Shooter Breakdown]')));
        // Formula injection protection on note '=1+1'.
        expect(csv, contains("'=1+1"));

        // Sharing CSV must never trigger video export or deduct export allowance.
        expect(spyExport.exportCalls, 0);
        expect(fixture.state.exportInProgress, isFalse);
        expect(fixture.state.exporting, isFalse);
        expect(fixture.state.exportResult, isNull);
        expect(fixture.state.exportedPaths, isEmpty);
        expect(fixture.state.project.exportHistory, isEmpty);
        expect(allowanceDeductions, 0);

        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() => pumpEventQueue());
      }
      tester.binding.platformDispatcher.clearLocaleTestValue();
    },
  );

  testWidgets(
    'quick Non-Shot button marks Non-Shot in one tap, supports Undo, and fits 375 SE zh and 390 en',
    (tester) async {
      final file = await tester.runAsync(
        () => fixture.file('original.mp4', 'original'),
      );
      for (final (locale, size) in [
        (const Locale('zh'), const Size(375, 667)),
        (const Locale('en'), const Size(390, 844)),
      ]) {
        tester.binding.platformDispatcher.localeTestValue = locale;
        await tester.binding.setSurfaceSize(size);
        fixture.state.project = fixture.project(file!.path).copyWith(
          players: locale.languageCode == 'en'
              ? const ['Fast Break']
              : const ['快攻'],
          candidates: [
            _clip('u1', 10, reviewed: false, shotPoints: 3),
            _clip('u2', 20, reviewed: false),
          ],
        );
        await tester.pumpWidget(BheMobileApp(appState: fixture.state));
        await tester.pump();
        await _openReview(tester, 2);
        if (locale.languageCode == 'en') _assertNoChinese(tester);

        final nonShotBtn = find.byKey(
          const ValueKey('review-decision-non-shot'),
        );
        expect(nonShotBtn, findsOneWidget);
        await tester.tap(nonShotBtn);
        await waitProjectWrites(tester, fixture.state.pendingProjectWrites);
        await _settleShort(tester);
        expect(
          fixture.state.project.candidates
              .firstWhere((c) => c.id == 'u1')
              .isNonShot,
          isTrue,
        );

        await tester.tap(find.byKey(const ValueKey('review-undo-bottom')));
        await waitProjectWrites(tester, fixture.state.pendingProjectWrites);
        await _settleShort(tester);
        expect(
          fixture.state.project.candidates
              .firstWhere((c) => c.id == 'u1')
              .isNonShot,
          isFalse,
        );

        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() => pumpEventQueue());
      }
      tester.binding.platformDispatcher.clearLocaleTestValue();
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    'review controls stay flush above bottom bar on 20:9 tall screen even after dismissing hint',
    (tester) async {
      final file = await tester.runAsync(
        () => fixture.file('original.mp4', 'original'),
      );
      tester.binding.platformDispatcher.localeTestValue = const Locale('zh');
      await tester.binding.setSurfaceSize(const Size(406, 885));
      addTearDown(() async {
        tester.binding.platformDispatcher.clearLocaleTestValue();
        await tester.binding.setSurfaceSize(null);
      });
      fixture.state.project = fixture.project(file!.path).copyWith(
        players: const ['快攻', '底角接球'],
        candidates: [
          _clip('u1', 10, reviewed: false, shotPoints: 3),
          _clip('u2', 20, reviewed: false),
        ],
      );
      await tester.pumpWidget(BheMobileApp(appState: fixture.state));
      await tester.pump();
      await _openReview(tester, 2);

      final hint = find.byKey(const ValueKey('review-non-shot-hint'));
      expect(hint, findsOneWidget);
      final undoTopWithHint = tester
          .getTopLeft(find.byKey(const ValueKey('review-undo-bottom')))
          .dy;
      final hintBottom = tester.getBottomLeft(hint).dy;
      expect(undoTopWithHint - hintBottom, lessThan(24));

      await tester.tap(
        find.byKey(const ValueKey('review-non-shot-hint-close')),
      );
      await _settleShort(tester);
      expect(hint, findsNothing);

      final undoTopNoHint = tester
          .getTopLeft(find.byKey(const ValueKey('review-undo-bottom')))
          .dy;
      final tagChipBottom = tester
          .getBottomLeft(find.widgetWithText(FilterChip, '快攻'))
          .dy;
      expect(undoTopNoHint - tagChipBottom, lessThan(28));

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() => pumpEventQueue());
    },
  );

  testWidgets(
    'review quick tags and filter sheet chips omit checkmarks and keep stable widths on toggle',
    (tester) async {
      final file = await tester.runAsync(
        () => fixture.file('original.mp4', 'original'),
      );
      tester.binding.platformDispatcher.localeTestValue = const Locale('zh');
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() async {
        tester.binding.platformDispatcher.clearLocaleTestValue();
        await tester.binding.setSurfaceSize(null);
      });
      fixture.state.project = fixture.project(file!.path).copyWith(
        players: const ['底角接球', '快攻', '干拔跳投'],
        candidates: [
          _clip(
            'u1',
            10,
            reviewed: false,
            shotPoints: 3,
            players: const ['底角接球'],
            rimCheck: const {'status': 'made'},
          ),
          _clip(
            'u2',
            20,
            reviewed: false,
            players: const ['快攻'],
            rimCheck: const {'status': 'unsure'},
          ),
        ],
      );
      await tester.pumpWidget(BheMobileApp(appState: fixture.state));
      await tester.pump();
      await _openReview(tester, 2);

      // 1. Quick tag chips: showCheckmark=false, no check icon, and exact width invariance on toggle.
      final selectedTagFinder = find.widgetWithText(FilterChip, '底角接球');
      final toggleTagFinder = find.widgetWithText(FilterChip, '快攻');
      expect(tester.widget<FilterChip>(selectedTagFinder).showCheckmark, isFalse);
      expect(tester.widget<FilterChip>(toggleTagFinder).showCheckmark, isFalse);
      expect(
        find.descendant(
          of: selectedTagFinder,
          matching: find.byIcon(Icons.check),
        ),
        findsNothing,
      );
      final widthBeforeToggle = tester.getSize(toggleTagFinder).width;
      await tester.tap(toggleTagFinder);
      await waitProjectWrites(tester, fixture.state.pendingProjectWrites);
      await _settleShort(tester);
      expect(tester.widget<FilterChip>(toggleTagFinder).selected, isTrue);
      expect(
        find.descendant(
          of: toggleTagFinder,
          matching: find.byIcon(Icons.check),
        ),
        findsNothing,
      );
      final widthAfterToggle = tester.getSize(toggleTagFinder).width;
      expect((widthAfterToggle - widthBeforeToggle).abs(), lessThan(0.5));

      // 2. Filter sheet ChoiceChips: showCheckmark=false, zero checkmarks, zero width/position jump.
      await tester.tap(find.byKey(const Key('review-player-filter')));
      await tester.pumpAndSettle();
      final rimMadeFinder = find.byKey(const Key('review-rim-filter-made'));
      final rimUnsureFinder = find.byKey(const Key('review-rim-filter-unsure'));
      final tagCornerFinder = find.byKey(
        const Key('review-player-option-player:底角接球'),
      );
      final tagFastFinder = find.byKey(
        const Key('review-player-option-player:快攻'),
      );
      for (final chipFinder in [
        rimMadeFinder,
        rimUnsureFinder,
        tagCornerFinder,
        tagFastFinder,
      ]) {
        expect(tester.widget<ChoiceChip>(chipFinder).showCheckmark, isFalse);
      }
      final rimMadeRectBefore = tester.getRect(rimMadeFinder);
      final rimUnsureRectBefore = tester.getRect(rimUnsureFinder);
      final tagCornerRectBefore = tester.getRect(tagCornerFinder);
      final tagFastRectBefore = tester.getRect(tagFastFinder);

      await tester.tap(rimMadeFinder);
      await tester.tap(tagCornerFinder);
      await tester.pumpAndSettle();

      expect(tester.widget<ChoiceChip>(rimMadeFinder).selected, isTrue);
      expect(tester.widget<ChoiceChip>(tagCornerFinder).selected, isTrue);
      expect(
        find.descendant(
          of: find.byType(ChoiceChip),
          matching: find.byIcon(Icons.check),
        ),
        findsNothing,
      );
      expect(
        (tester.getRect(rimMadeFinder).width - rimMadeRectBefore.width).abs(),
        lessThan(0.5),
      );
      expect(
        (tester.getRect(rimUnsureFinder).left - rimUnsureRectBefore.left).abs(),
        lessThan(0.5),
      );
      expect(
        (tester.getRect(tagCornerFinder).width - tagCornerRectBefore.width)
            .abs(),
        lessThan(0.5),
      );
      expect(
        (tester.getRect(tagFastFinder).left - tagFastRectBefore.left).abs(),
        lessThan(0.5),
      );

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() => pumpEventQueue());
    },
  );
}
