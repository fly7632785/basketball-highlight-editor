// test/components/cs_notice_test.dart
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:desktop/components/cs_notice.dart';
import 'package:desktop/providers/notice_provider.dart';
import 'package:desktop/theme/app_theme.dart';

void main() {
  testWidgets('success notice shows title icon and close, tap dismisses', (
    tester,
  ) async {
    var dismissed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.dark),
        home: Center(
          child: CsNotice(
            message: const NoticeMessage(
              id: '1',
              severity: NoticeSeverity.success,
              title: '保存成功',
            ),
            onDismiss: () => dismissed = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('保存成功'), findsOneWidget);
    expect(find.byIcon(LucideIcons.circleCheck), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.x));
    expect(dismissed, isTrue);
  });

  timingTests();
}

Future<List<String>> _pumpNotice(
  WidgetTester tester,
  NoticeMessage message, {
  bool reduceMotion = false,
}) async {
  final dismissed = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: appTheme(Brightness.dark),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Center(
          child: SizedBox(
            width: 440,
            child: Center(
              child: CsNotice(
                message: message,
                onDismiss: () => dismissed.add(message.id),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return dismissed;
}

void timingTests() {
  testWidgets('成功 4 秒、带操作至少 8 秒、报错 10 秒', (tester) async {
    for (final (message, seconds) in [
      (
        const NoticeMessage(
          id: 's',
          severity: NoticeSeverity.success,
          title: '已保存',
        ),
        4,
      ),
      (
        NoticeMessage(
          id: 'a',
          severity: NoticeSeverity.info,
          title: '发现新版本 v0.1.19',
          actionLabel: '查看',
          action: () {},
        ),
        8,
      ),
      (
        const NoticeMessage(
          id: 'e',
          severity: NoticeSeverity.error,
          title: '保存失败',
        ),
        10,
      ),
    ]) {
      final dismissed = await _pumpNotice(tester, message);
      await tester.pump(Duration(milliseconds: seconds * 1000 - 100));
      expect(dismissed, isEmpty, reason: message.id);
      await tester.pump(const Duration(milliseconds: 200));
      expect(dismissed, [message.id]);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('悬停时暂停计时，移开后重新计时', (tester) async {
    final dismissed = await _pumpNotice(
      tester,
      const NoticeMessage(
        id: 'h',
        severity: NoticeSeverity.success,
        title: '已保存',
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('已保存')));
    await tester.pump(const Duration(seconds: 6));
    expect(dismissed, isEmpty);
    await mouse.moveTo(Offset.zero);
    await tester.pump(const Duration(seconds: 4, milliseconds: 100));
    expect(dismissed, ['h']);
  });

  testWidgets('同一提示再次推送原位重新计时；后台时新建的提示先不计时', (tester) async {
    final dismissed = <String>[];
    Widget notice(int pushCount) => MaterialApp(
      theme: appTheme(Brightness.dark),
      home: Center(
        child: CsNotice(
          message: const NoticeMessage(
            id: 'e',
            severity: NoticeSeverity.error,
            title: '选择输出位置失败',
          ),
          pushCount: pushCount,
          onDismiss: () => dismissed.add('e'),
        ),
      ),
    );
    await tester.pumpWidget(notice(1));
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpWidget(notice(2));
    await tester.pump(const Duration(seconds: 9));
    expect(dismissed, isEmpty);
    await tester.pump(const Duration(seconds: 2));
    expect(dismissed, ['e']);
    await tester.pumpWidget(const SizedBox());

    dismissed.clear();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    await tester.pumpWidget(notice(1));
    await tester.pump(const Duration(seconds: 20));
    expect(dismissed, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 10, milliseconds: 100));
    expect(dismissed, ['e']);
  });

  testWidgets('减少动态效果时第一帧就完全显示', (tester) async {
    await _pumpNotice(
      tester,
      const NoticeMessage(
        id: 'r',
        severity: NoticeSeverity.success,
        title: '已保存',
      ),
      reduceMotion: true,
    );
    final fade = tester.widget<FadeTransition>(
      find.descendant(
        of: find.byType(CsNotice),
        matching: find.byType(FadeTransition),
      ),
    );
    expect(fade.opacity.value, 1);
  });

  testWidgets('超过三行时可就地展开全文并复制', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    const path =
        '/Users/someone/Movies/BasketballProjects/2026-11-30 Saturday Night Riverside League Semi-final Q2/project';
    await _pumpNotice(
      tester,
      const NoticeMessage(
        id: 'long',
        severity: NoticeSeverity.warning,
        title: '导入失败，项目已保留',
        description: '项目可能保存在：$path，可在首页「打开项目」选择该文件夹。',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('展开'), findsOneWidget);
    await tester.tap(find.text('展开'));
    await tester.pumpAndSettle();
    expect(find.text('收起'), findsOneWidget);
    await tester.tap(find.text('复制'));
    await tester.pumpAndSettle();
    expect(copied, contains(path));
    expect(tester.takeException(), isNull);
  });
}
