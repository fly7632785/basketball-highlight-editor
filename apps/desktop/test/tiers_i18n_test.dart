import 'dart:io';
import 'package:media_kit/media_kit.dart';
import 'package:desktop/features/review/review_screen.dart';
import 'review_advance_playback_test.dart' show MemoryPlayback;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:desktop/providers/onboarding_provider.dart';

import 'tiers_ui_test.dart' as harness;
import 'tiers_i18n_test_support.dart';

/// L444：分档界面英文补齐。en 渲染审核页和导出页不得漏出中文；
/// zh 模式的既有文字保持不变。
void main() {
  final cjk = RegExp(r'[\u4e00-\u9fff]');
  setUpAll(loadSdkTextFont);

  setUp(
    () => SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
      'courtside.sidebar_extended': false,
    }),
  );

  harness.FakeProject enProject() {
    final notifier = harness.FakeProject();
    notifier.initial = harness.fixture().copyWith(
      players: [
        for (final p in harness.fixture().players)
          {'id': p['id'], 'name': p['name']},
      ],
      candidates: [
        // 与 tiers_ui_test.fixture 相同的 9 个候选，补上 tier 证据字段，
        // 保证依据句、可能没进折叠组都会渲染。球员名是用户数据，不翻译。
        for (var i = 0; i < 9; i++)
          {
            ...harness.fixture().candidates[i],
            'tier_reason': i < 3
                ? 'r2_net_motion'
                : i == 3
                ? 'contrary_evidence'
                : null,
            'likely_miss': i == 3,
          },
      ],
    );
    return notifier;
  }

  Iterable<String> visibleTexts(WidgetTester tester) => tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? '')
      .where((s) => s.isNotEmpty);

  /// 球员名是用户数据，英文模式下保留原文，不算泄漏。
  bool isUserData(String s, Set<String> names) => names.any(s.contains);

  testWidgets('review page renders fully in English without CJK', (
    tester,
  ) async {
    await harness.pump(tester, enProject(), locale: const Locale('en'));

    // 五档顶栏页签
    void expectTab(String key, String label, String count) {
      final tab = find.byKey(ValueKey('review-status-$key'));
      expect(tab, findsOneWidget);
      expect(
        find.descendant(of: tab, matching: find.text(label)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tab, matching: find.text(count)),
        findsOneWidget,
      );
    }

    expectTab('must', 'Goals', '3');
    expectTab('suspect', 'Uncertain', '2');
    expectTab('excluded', 'Missed', '3');
    expectTab('non_shot', 'Non-Shot', '0');
    expectTab('all', 'All', '9');
    // 可能没进折叠组
    expect(
      find.text('Maybe missed 1 clips · not seen going in'),
      findsOneWidget,
    );
    // 悬停说明（Tooltip.message 不经过 Text，检查内容）
    final tierTooltips = tester
        .widgetList<Tooltip>(find.byType(Tooltip))
        .map((t) => t.message ?? '');
    expect(
      tierTooltips.any((m) => m.startsWith('Confirmed goals plus clips')),
      isTrue,
    );
    expect(
      tierTooltips.any((m) => m.startsWith('Ball was not seen going in')),
      isTrue,
    );

    // 展开依据详情
    await tester.tap(
      find.byKey(const Key('candidate-evidence-details-toggle')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('candidate-evidence-overlay')), findsOneWidget);

    // 更多筛选面板
    await tester.tap(find.byKey(const Key('review-tag-more')));
    await tester.pumpAndSettle();

    final userNames = {'科比', '三分', '囧', '空标签'};
    final leaked = visibleTexts(
      tester,
    ).where(cjk.hasMatch).where((s) => !isUserData(s, userNames)).toList();
    expect(leaked, isEmpty, reason: 'en 渲染不得出现中文: $leaked');
    expect(tester.takeException(), isNull);
  });

  for (final (language, reason) in [
    ('zh', '系统判非投篮：球没到篮筐'),
    ('en', 'Auto non-shot: ball never reached the rim'),
  ]) {
    testWidgets('system exclusion reason and one-click restore ($language)', (
      tester,
    ) async {
      final notifier = enProject();
      notifier.initial = notifier.initial.copyWith(
        candidates: [
          for (final candidate in notifier.initial.candidates)
            if (candidate['id'] == 'c6')
              {
                ...candidate,
                'tier_reason': 'never_near_rim',
                'review_status': 'pending',
                'evidence_json':
                    '{"rim_check":{"status":"unsure","reason":"no_crossing"}}',
              }
            else
              candidate,
        ],
      );
      await harness.pump(tester, notifier, locale: Locale(language));
      await tester.tap(find.byKey(const ValueKey('review-status-excluded')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('review-never-near-rim-group')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('candidate-row-c6')));
      await tester.pumpAndSettle();
      expect(find.text(reason), findsOneWidget);

      await tester.tap(find.byKey(const Key('inspector-keep')));
      await tester.pumpAndSettle();
      final restored = notifier.current.candidates.firstWhere(
        (candidate) => candidate['id'] == 'c6',
      );
      expect(restored['tier'], 'must');
      expect(restored['review_status'], 'goal');
      expect(restored['tier_source'], 'user');
      await tester.tap(find.byKey(const ValueKey('review-status-must')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('candidate-row-c6')));
      await tester.pumpAndSettle();
      expect(find.text(reason), findsNothing);
      expect(
        find.text(language == 'zh' ? '人工确认：进' : 'Confirmed by you: goal'),
        findsOneWidget,
      );
    });
  }

  testWidgets('export page renders fully in English without CJK', (
    tester,
  ) async {
    await harness.pump(
      tester,
      enProject(),
      path: '/export',
      locale: const Locale('en'),
    );

    expect(find.text('Tier'), findsOneWidget);
    expect(find.textContaining('Goals'), findsWidgets);
    expect(find.text('Will export 3 clips · 00:27'), findsOneWidget);
    expect(find.text('Review these 3 clips →'), findsOneWidget);
    // 档位悬停说明
    final tooltips = tester
        .widgetList<Tooltip>(find.byType(Tooltip))
        .map((t) => t.message ?? '');
    expect(
      tooltips.any((m) => m.startsWith('Confirmed goals plus clips')),
      isTrue,
    );

    final leaked = visibleTexts(tester)
        .where(cjk.hasMatch)
        .where(
          (s) =>
              !s.contains('科比') &&
              !s.contains('三分') &&
              !s.contains('囧') &&
              !s.contains('空标签'),
        )
        .toList();
    expect(leaked, isEmpty, reason: 'en 渲染不得出现中文: $leaked');
    expect(tester.takeException(), isNull);
  });

  testWidgets('zh review page keeps existing copy', (tester) async {
    await harness.pump(tester, enProject(), locale: const Locale('zh'));

    void expectZhTab(String key, String label, String count) {
      final tab = find.byKey(ValueKey('review-status-$key'));
      expect(tab, findsOneWidget);
      expect(
        find.descendant(of: tab, matching: find.text(label)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tab, matching: find.text(count)),
        findsOneWidget,
      );
    }

    expectZhTab('must', '进球', '3');
    expectZhTab('suspect', '疑似', '2');
    expectZhTab('excluded', '未进', '3');
    expectZhTab('non_shot', '非投篮', '0');
    expectZhTab('all', '全部', '9');
    expect(find.text('可能没进 1 段 · 没看到进筐'), findsOneWidget);
    expect(find.text('更多筛选'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('candidate-evidence-details-toggle')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('candidate-evidence-overlay')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('English guide walks all ten review steps and export guide', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: onboardingStepIds[onboardingImportPage]!,
      'courtside.sidebar_extended': false,
    });
    final project = enProject();
    final temporary = Directory.systemTemp.createTempSync('bhe-english-guide-');
    addTearDown(() => temporary.deleteSync(recursive: true));
    final media = File('${temporary.path}/synthetic.mp4')
      ..writeAsBytesSync([0]);
    project.initial = project.initial.copyWith(
      video: {'id': 'synthetic-video', 'source_path': media.path},
      videoPath: media.path,
      reviewVideoPath: media.path,
      exportStartUnconfirmed: true,
    );
    final app = await harness.pump(
      tester,
      project,
      locale: const Locale('en'),
      reviewScreen: ReviewScreen(
        playbackPlayer: Player(platformPlayer: MemoryPlayback()),
      ),
    );
    void expectEnglish() {
      final texts = [
        ...tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? t.textSpan?.toPlainText() ?? ''),
        ...tester
            .widgetList<Tooltip>(find.byType(Tooltip))
            .map((t) => t.message ?? ''),
      ];
      final leaked = texts.where((s) {
        for (final name in ['科比', '三分', '囧', '空标签']) {
          s = s.replaceAll(name, '');
        }
        return cjk.hasMatch(s);
      }).toList();
      expect(leaked, isEmpty, reason: 'English UI leaked Chinese: $leaked');
      final rawKeys = texts
          .where(
            (s) => RegExp(
              r'\b(import|range|calibrate|analysis|review|export|shooter)[A-Z]\w+',
            ).hasMatch(s),
          )
          .toList();
      expect(rawKeys, isEmpty, reason: 'English UI leaked keys: $rawKeys');
      expect(tester.takeException(), isNull);
    }

    for (var i = 1; i <= 10; i++) {
      expect(find.byKey(const Key('onboarding-overlay')), findsOneWidget);
      expect(
        find.text('$i/10'),
        findsOneWidget,
        reason: visibleTexts(tester).join(' | '),
      );
      expectEnglish();
      await tester.tap(find.byKey(const Key('onboarding-next')));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const Key('onboarding-overlay')), findsNothing);
    app.router.go('/export');
    await tester.pumpAndSettle();
    for (var i = 1; i <= 4; i++) {
      expect(
        find.descendant(
          of: find.byKey(const Key('onboarding-overlay')),
          matching: find.text('$i/4'),
        ),
        findsOneWidget,
      );
      expectEnglish();
      await tester.tap(find.byKey(const Key('onboarding-next')));
      await tester.pumpAndSettle();
    }
    expectEnglish();
    expect(find.text('Tier'), findsOneWidget);
    await tester.tap(find.text('Yes, export again'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expectEnglish();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('export-tier-must')));
    await tester.tap(find.byKey(const Key('export-tier-must')));
    await tester.pumpAndSettle();
    expect(find.text('Will export 0 clips · 00:00'), findsOneWidget);
    expectEnglish(); // Empty export selection.
    app.router.go('/review');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Set clip duration in bulk'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expectEnglish();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-more-actions')));
    await tester.pumpAndSettle();
    expectEnglish();
    await tester.tap(find.text('Analyze this video again'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expectEnglish();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const Key('inspector-keep')));
      await tester.pumpAndSettle();
    }
    expect(
      find.text('All clips on this page have been reviewed'),
      findsOneWidget,
    );
    expectEnglish();
  });
}
