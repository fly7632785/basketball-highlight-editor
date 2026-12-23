// test/router/app_router_test.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:desktop/components/cs_bottom_nav.dart';
import 'package:desktop/components/cs_notice.dart';
import 'package:desktop/components/cs_notice_overlay.dart';
import 'package:desktop/components/cs_sidebar_shell.dart';
import 'package:desktop/core/engine_client.dart';
import 'package:desktop/features/feedback/feedback_dialog.dart';
import 'package:desktop/features/feedback/feedback_guide.dart';
import 'package:desktop/providers/notice_provider.dart';
import 'package:desktop/providers/session_provider.dart';
import 'package:desktop/providers/theme_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/router/app_router.dart';

void main() {
  group('appRouterProvider', () {
    test('initial location is /home', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final router = container.read(appRouterProvider);
      expect(router.routeInformationProvider.value.uri.path, '/home');
    });

    test('go("/review") updates location', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final router = container.read(appRouterProvider);
      router.go('/review');
      expect(router.routeInformationProvider.value.uri.path, '/review');
    });

    test('go("/export") updates location', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final router = container.read(appRouterProvider);
      router.go('/export');
      expect(router.routeInformationProvider.value.uri.path, '/export');
    });
  });

  group('CsScaffold responsive', () {
    testWidgets('the basketball inside the collapsed sidebar expands it', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1180, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pumpHarness(tester);
      await tester.tap(find.byTooltip('收起侧边栏'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('展开侧边栏'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.sports_basketball_rounded));
      await tester.pumpAndSettle();
      expect(find.byTooltip('收起侧边栏'), findsOneWidget);
    });

    testWidgets(
      'more menu groups settings, help and feedback; logs live in feedback',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await _pumpHarness(tester);
        // 侧栏只留工作导航；顶栏不再单独放主题、语言、引导图标。
        expect(find.text('反馈'), findsNothing);
        expect(find.byTooltip('切换主题'), findsNothing);
        expect(find.byTooltip('切换语言'), findsNothing);
        await tester.tap(find.byTooltip('更多'));
        await tester.pumpAndSettle();
        for (final label in [
          '偏好设置',
          '语言',
          '主题',
          '帮助',
          '重播本页引导',
          '快捷键一览',
          '重置新手引导',
          '反馈与版本',
          '反馈',
          '检查更新',
          '关于 BHE',
        ]) {
          expect(find.text(label), findsOneWidget, reason: label);
        }
        expect(find.text('跟随系统'), findsNWidgets(2), reason: '主题和语言都显示当前值');
        expect(find.text('English'), findsNothing, reason: '打开菜单不自动展开语言子菜单');
        expect(find.text('打开日志目录'), findsNothing);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('偏好设置'), findsNothing);

        await tester.tap(find.byTooltip('更多'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('反馈'));
        await tester.pumpAndSettle();
        expect(find.text('打开日志目录'), findsOneWidget);
        expect(find.text('日志目录'), findsOneWidget);
      },
    );

    testWidgets('键盘：更多菜单内 Tab 在菜单项间循环，Esc 回到「更多」', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pumpHarness(tester);
      final more = tester
          .widget<TextButton>(find.byKey(feedbackMenuKey))
          .focusNode!;
      more.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('偏好设置'), findsOneWidget);
      final visited = <String>{};
      for (var i = 0; i < 9; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final focus = FocusManager.instance.primaryFocus;
        final item =
            focus?.context?.findAncestorWidgetOfExactType<MenuItemButton>() ??
            focus?.context?.findAncestorWidgetOfExactType<SubmenuButton>();
        expect(item, isNotNull, reason: '第 ${i + 1} 次 Tab 仍在菜单项上');
        visited.add('$focus');
      }
      expect(find.text('偏好设置'), findsOneWidget);
      expect(visited.length, greaterThanOrEqualTo(7), reason: '能 Tab 到每个可用项');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(more.hasPrimaryFocus, isTrue);
      expect(find.text('偏好设置'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      for (var i = 0; i < 3 && find.text('偏好设置').evaluate().isNotEmpty; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
      expect(find.text('偏好设置'), findsNothing);
      expect(more.hasPrimaryFocus, isTrue);
    });

    testWidgets('报错提示消失后顶栏仍保留入口，可查看与清除', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pumpHarness(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(_RouterHost)),
      );
      expect(find.byKey(const Key('recent-errors')), findsNothing);
      container
          .read(noticeProvider.notifier)
          .push(
            const NoticeMessage(
              id: 'e1',
              severity: NoticeSeverity.error,
              title: '候选片段加载失败：database is locked',
            ),
          );
      container.read(noticeProvider.notifier).dismiss('e1');
      await tester.pumpAndSettle();
      expect(container.read(noticeProvider), isEmpty);
      await tester.tap(find.byKey(const Key('recent-errors')));
      await tester.pumpAndSettle();
      expect(find.text('候选片段加载失败：database is locked'), findsOneWidget);
      await tester.tap(find.text('清除'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('recent-errors')), findsNothing);
    });

    testWidgets('弹窗打开时全局提示让位，弹窗的关闭按钮能点到', (tester) async {
      tester.view.physicalSize = const Size(1180, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pumpHarness(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(_RouterHost)),
      );
      container
          .read(noticeProvider.notifier)
          .push(
            const NoticeMessage(
              id: 'e1',
              severity: NoticeSeverity.error,
              title: '导出失败：ffmpeg 退出码 234',
              description: 'Error opening output file\nConversion failed!',
            ),
          );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('recent-errors')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(MenuItemButton).first);
      await tester.pumpAndSettle();
      final close = find.descendant(
        of: find.byType(FeedbackDialog),
        matching: find.byType(IconButton),
      );
      expect(find.byType(CsNotice).hitTestable(), findsNothing);
      expect(close.hitTestable(), findsOneWidget);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.byType(FeedbackDialog), findsNothing);
      expect(
        find.byType(CsNotice).hitTestable(),
        findsOneWidget,
        reason: '弹窗关掉后提示还在',
      );
    });

    testWidgets('close project remains clickable while a save is pending', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final notifier = _BusyProjectNotifier();
      await _pumpHarness(tester, notifier: notifier);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(_RouterHost)),
      );
      container.read(appRouterProvider).go('/import');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('关闭项目'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('关闭项目'));
      await tester.pumpAndSettle();
      expect(notifier.closeCalls, 1);
      expect(
        container
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        '/home',
      );
    });

    testWidgets('wide window renders CsSidebarShell', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpHarness(tester);

      expect(find.byType(CsSidebarShell), findsOneWidget);
      expect(find.byType(CsBottomNav), findsNothing);
    });

    testWidgets('narrow window renders CsBottomNav', (tester) async {
      tester.view.physicalSize = const Size(700, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpHarness(tester);

      expect(find.byType(CsBottomNav), findsOneWidget);
      expect(find.byType(CsSidebarShell), findsNothing);
    });
  });
}

Future<void> _pumpHarness(
  WidgetTester tester, {
  ProjectNotifier? notifier,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        if (notifier != null) projectProvider.overrideWith(() => notifier),
        engineBootstrapProvider.overrideWith(() => _StubEngine()),
        engineClientProvider.overrideWithValue(_StubClient()),
        themeModeProvider.overrideWith(() => _StubTheme()),
      ],
      child: const _RouterHost(),
    ),
  );
  await tester.pumpAndSettle();
}

class _BusyProjectNotifier extends ProjectNotifier {
  int closeCalls = 0;

  @override
  ProjectState build() =>
      const ProjectState(busy: true, video: {'id': 'video-1'});

  @override
  Future<void> loadRecentProjects() async {}

  @override
  Future<bool> closeProjectSafely() async {
    closeCalls++;
    state = const ProjectState();
    return true;
  }
}

class _StubEngine extends EngineBootstrapNotifier {
  @override
  AsyncValue<bool> build() => const AsyncData<bool>(true);
}

class _StubTheme extends ThemeModeNotifier {
  @override
  ThemeMode build() => ThemeMode.system;
}

class _StubClient extends EngineClient {
  @override
  bool get isRunning => true;

  @override
  Future<Map<String, dynamic>> request(
    String command,
    Map<String, dynamic> payload,
  ) async => <String, dynamic>{'ok': true, 'payload': <String, dynamic>{}};
}

class _RouterHost extends ConsumerWidget {
  const _RouterHost();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      routerConfig: ref.watch(appRouterProvider),
      builder: (context, child) => CsNoticeOverlay(child: child!),
      theme: ThemeData(),
      darkTheme: ThemeData(brightness: Brightness.dark),
    );
  }
}
