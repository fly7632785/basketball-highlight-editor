import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/features/about/about_dialog.dart';
import 'package:desktop/features/feedback/feedback_dialog.dart';
import 'package:desktop/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 现有最长的一类报错：导出失败带 ffmpeg 输出（多行、含长路径）。
const _longError =
    '导出失败：ffmpeg 退出码 234\n'
    'Error opening output file /Users/someone/Movies/BHE-Exports/Riverside League · Final/2026-11-30 Saturday Night Semi-final Q2/BHE-Riverside-League-Final-highlights.mp4.\n'
    'Error opening output files: No such file or directory\n'
    '[out#0/mp4 @ 0x600003a1c000] Error initializing the muxer for /Users/someone/Movies/BHE-Exports/Riverside League · Final/2026-11-30 Saturday Night Semi-final Q2/BHE-Riverside-League-Final-highlights.mp4: Invalid argument\n'
    'Conversion failed!';

Future<BuildContext> _host(WidgetTester tester, String lang) async {
  tester.view.physicalSize = const Size(1180, 720);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      theme: appTheme(Brightness.light),
      locale: Locale(lang),
      localizationsDelegates: BheLocalizations.localizationsDelegates,
      supportedLocales: BheLocalizations.supportedLocales,
      home: Builder(
        builder: (c) {
          context = c;
          return const Scaffold();
        },
      ),
    ),
  );
  return context;
}

void _expectInside(WidgetTester tester, Finder finder) {
  expect(finder, findsOneWidget);
  final rect = tester.getRect(finder);
  expect(rect.top, greaterThanOrEqualTo(0), reason: '$rect');
  expect(rect.bottom, lessThanOrEqualTo(720), reason: '$rect');
  expect(rect.left, greaterThanOrEqualTo(0), reason: '$rect');
  expect(rect.right, lessThanOrEqualTo(1180), reason: '$rect');
}

void main() {
  for (final lang in const ['zh', 'en']) {
    final zh = lang == 'zh';
    testWidgets('1180x720 $lang：带长报错的反馈弹窗标题、正文、按钮都完整可见', (tester) async {
      final context = await _host(tester, lang);
      showFeedbackDialog(context, error: _longError);
      await tester.pumpAndSettle();
      _expectInside(tester, find.text(zh ? '反馈问题' : 'Report a problem'));
      _expectInside(tester, find.byKey(const Key('feedback-error')));
      _expectInside(tester, find.byKey(const Key('feedback-open-logs')));
      _expectInside(tester, find.byKey(const Key('feedback-copy')));
      final dialog = tester.getRect(
        find
            .descendant(
              of: find.byType(Dialog),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(dialog.width, lessThanOrEqualTo(560));
      expect(tester.takeException(), isNull);
    });

    testWidgets('1180x720 $lang：关于弹窗不再放日志，按钮完整可见', (tester) async {
      final context = await _host(tester, lang);
      showCourtsideAboutDialog(context);
      await tester.pumpAndSettle();
      expect(find.text(zh ? '打开日志目录' : 'Open log folder'), findsNothing);
      _expectInside(tester, find.text(zh ? '发送反馈' : 'Send feedback'));
      _expectInside(tester, find.text(zh ? '检查更新' : 'Check for updates'));
      expect(tester.takeException(), isNull);
    });
  }
}
