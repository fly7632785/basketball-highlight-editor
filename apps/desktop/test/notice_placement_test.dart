import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/components/cs_notice.dart';
import 'package:desktop/components/cs_notice_overlay.dart';
import 'package:desktop/features/review/review_screen.dart';
import 'package:desktop/providers/notice_provider.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Review extends ProjectNotifier {
  @override
  ProjectState build() => ProjectState(
    video: const {'id': 'v1'},
    job: const {'state': 'completed'},
    candidates: [
      for (var i = 0; i < 6; i++)
        {
          'id': 'c$i',
          'event_time_ms': 20000 + i * 4000,
          'default_start_ms': 14000 + i * 4000,
          'default_end_ms': 22000 + i * 4000,
          'tier': i < 3 ? 'suspect' : 'must',
          'tier_reason': 'weak_net_motion',
          'review_status': i < 3 ? 'pending' : 'goal',
          'selection_status': i < 3 ? 'pending' : 'included',
        },
    ],
  );
}

/// 现有真实最长的几条：项目路径（带复制）、带底层错误的加载失败、更新（带查看）、审完。
const _longPath =
    '/Users/someone/Movies/BasketballProjects/2026-11-30 Saturday Night Riverside League Semi-final Q2/project';
final _notices = [
  NoticeMessage(
    id: 'path',
    severity: NoticeSeverity.warning,
    title: '导入失败，项目已保留',
    description: '项目可能保存在：$_longPath，可在首页「打开项目」选择该文件夹。',
    actionLabel: '复制项目路径',
    action: () {},
    duration: const Duration(seconds: 30),
  ),
  const NoticeMessage(
    id: 'err',
    severity: NoticeSeverity.error,
    title:
        '候选片段加载失败：SqliteException(5): while executing statement, database is locked, database is locked (code 5)',
  ),
  NoticeMessage(
    id: 'update',
    severity: NoticeSeverity.info,
    title: '发现新版本 v0.1.19',
    description: '点「查看」了解更新内容',
    actionLabel: '查看',
    action: () {},
    duration: const Duration(seconds: 10),
  ),
  const NoticeMessage(
    id: 'done',
    severity: NoticeSeverity.success,
    title: '本页已审完',
  ),
];

Future<ProviderContainer> _pump(
  WidgetTester tester,
  Size size,
  Locale locale,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [projectProvider.overrideWith(_Review.new)],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: appTheme(Brightness.dark),
        locale: locale,
        localizationsDelegates: BheLocalizations.localizationsDelegates,
        supportedLocales: BheLocalizations.supportedLocales,
        builder: (context, child) => CsNoticeOverlay(child: child!),
        // 与桌面外壳一致：左侧 76 px 侧栏、顶部 40 px 顶栏。
        home: const Scaffold(
          body: Row(
            children: [
              SizedBox(width: 76),
              Expanded(
                child: Column(
                  children: [
                    SizedBox(height: 40),
                    Expanded(child: ReviewScreen()),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return container;
}

Rect _buttonRect(WidgetTester tester, String label) {
  final text = find.descendant(
    of: find.byKey(const Key('candidate-inspector')),
    matching: find.text(label),
  );
  expect(text, findsOneWidget, reason: label);
  final button = find.ancestor(
    of: text,
    matching: find.byWidgetPredicate(
      (w) => w is ButtonStyleButton || w is InkWell,
    ),
  );
  return tester.getRect(button.first);
}

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
    }),
  );

  for (final size in const [Size(1180, 720), Size(1440, 900)]) {
    for (final lang in const ['zh', 'en']) {
      testWidgets(
        '${size.width.toInt()}x${size.height.toInt()} $lang：四条提示叠满也在顶栏下方居中，不挡审核与导出按钮',
        (tester) async {
          final container = await _pump(tester, size, Locale(lang));
          for (final m in _notices) {
            container.read(noticeProvider.notifier).push(m);
          }
          await tester.pumpAndSettle();

          final zh = lang == 'zh';
          final buttons = [
            _buttonRect(tester, zh ? '保留 · 进' : 'Keep · Made'),
            _buttonRect(tester, zh ? '未进' : 'Missed'),
            _buttonRect(tester, zh ? '跳过' : 'Skip'),
            _buttonRect(tester, zh ? '撤销上一步' : 'Undo last'),
            tester.getRect(find.byKey(const Key('candidate-actions-inset'))),
          ];
          final notices = find.byType(CsNotice);
          expect(notices, findsNWidgets(4));
          for (final element in notices.evaluate()) {
            final rect = tester.getRect(find.byWidget(element.widget));
            expect(rect.top, greaterThanOrEqualTo(40), reason: '在顶栏下方');
            expect(rect.width, lessThanOrEqualTo(noticeMaxWidth));
            expect(rect.width, lessThan(size.width / 2), reason: '不整条铺满');
            expect(
              (rect.center.dx - size.width / 2).abs(),
              lessThan(1),
              reason: '水平居中',
            );
            for (final button in buttons) {
              expect(
                rect.overlaps(button),
                isFalse,
                reason: '提示 $rect 挡住了按钮 $button',
              );
            }
          }
          if (!zh) {
            final cjk = RegExp(r'[一-鿿]');
            for (final element
                in find
                    .descendant(of: notices, matching: find.byType(RichText))
                    .evaluate()) {
              final text = (element.widget as RichText).text.toPlainText();
              expect(cjk.hasMatch(text), isFalse, reason: text);
            }
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
