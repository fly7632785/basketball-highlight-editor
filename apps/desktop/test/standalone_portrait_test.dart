import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/components/cs_button.dart';
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/work_directory.dart';
import 'package:desktop/features/export/standalone_portrait_screen.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/router/app_router.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixed_export_temp.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('home opens the independent tool with no current project', (
    tester,
  ) async {
    _setWindow(tester);
    final project = _EmptyProject();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [projectProvider.overrideWith(() => project)],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp.router(
            routerConfig: ref.watch(appRouterProvider),
            locale: const Locale('en'),
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            supportedLocales: BheLocalizations.supportedLocales,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CsButton, 'Landscape to Portrait'));
    await tester.pumpAndSettle();
    expect(find.byType(StandalonePortraitScreen), findsOneWidget);
    expect(find.text('Choose landscape video'), findsOneWidget);
    _expectEnglish(tester);
    await tester.tap(find.widgetWithText(CsButton, 'Back'));
    await tester.pumpAndSettle();
    expect(find.text('Landscape to Portrait'), findsOneWidget);
    expect(project.currentVideo, isNull);
  });

  testWidgets('file-picker cancellation and job cancellation are distinct', (
    tester,
  ) async {
    final engine = _Engine();
    final picker = _FilePicker();
    await _pump(tester, engine, picker);
    await tester.tap(find.text('Choose landscape video'));
    await tester.pumpAndSettle();
    expect(engine.commands, isEmpty);

    picker.path = '/tmp/clip.mp4';
    await tester.tap(find.text('Choose landscape video'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 270));
    await tester.pump();
    expect(engine.commands, contains('start_portrait'));
    expect(find.text('Tracking the ball'), findsOneWidget);
    _expectEnglish(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 270));
    await tester.pumpAndSettle();
    expect(engine.commands, contains('cancel_portrait'));
    expect(
      find.text('Conversion cancelled. You can choose the video again.'),
      findsOneWidget,
    );
    expect(find.text('Choose another video'), findsOneWidget);
    _expectEnglish(tester);
  });

  for (final locale in ['en', 'zh']) {
    testWidgets('non-landscape validation in $locale', (tester) async {
      final engine = _Engine()
        ..terminal = {
          'state': 'failed',
          'error_code': 'PORTRAIT_LANDSCAPE_REQUIRED',
        };
      await _pump(
        tester,
        engine,
        _FilePicker()..path = '/tmp/vertical.mp4',
        locale,
      );
      final english = locale == 'en';
      await tester.tap(
        find.text(english ? 'Choose landscape video' : '选择横屏视频'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 270));
      await tester.pump();
      expect(engine.commands, contains('start_portrait'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          english
              ? 'Choose a landscape video. Portrait and square videos are unsupported.'
              : '请选择横屏视频。竖屏与方形视频无法转换。',
        ),
        findsOneWidget,
      );
      expect(
        find.text(english ? 'Export portrait video' : '导出竖屏视频'),
        findsNothing,
      );
      if (english) _expectEnglish(tester);
    });
  }
}

void _setWindow(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void _expectEnglish(WidgetTester tester) {
  final cjk = RegExp(r'[\u3400-\u9fff]');
  final leak = tester
      .widgetList<Text>(find.byType(Text))
      .map((text) => text.data ?? text.textSpan?.toPlainText() ?? '')
      .where(cjk.hasMatch);
  expect(leak, isEmpty);
}

Future<void> _pump(
  WidgetTester tester,
  _Engine engine,
  _FilePicker picker, [
  String locale = 'en',
]) async {
  _setWindow(tester);
  const channel = MethodChannel('bhe/file_dialog');
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (_) async => true);
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  final previous = FileSelectorPlatform.instance;
  FileSelectorPlatform.instance = picker;
  addTearDown(() => FileSelectorPlatform.instance = previous);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        portraitEngineProvider.overrideWithValue(() async => engine),
        workDirectoriesProvider.overrideWithValue(FixedExportTemp()),
      ],
      child: MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: BheLocalizations.localizationsDelegates,
        supportedLocales: BheLocalizations.supportedLocales,
        home: const StandalonePortraitScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _EmptyProject extends ProjectNotifier {
  Object? get currentVideo => state.video;

  @override
  ProjectState build() => const ProjectState();

  @override
  Future<void> loadRecentProjects() async {}
}

class _FilePicker extends FileSelectorPlatform {
  String? path;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => path == null ? null : XFile(path!);
}

class _Engine implements EngineTransport {
  static const job = {
    'id': 'portrait-job',
    'state': 'running',
    'stage': 'portrait_tracking',
  };
  JsonMap? terminal;
  final commands = <String>[];

  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    commands.add(command);
    if (command == 'start_portrait') {
      expect(payload.keys, ['video_path', 'temp_dir']);
      expect(payload['temp_dir'], FixedExportTemp.path);
      return job;
    }
    expect(payload['job_id'], 'portrait-job');
    if (command == 'portrait_status') return {...job, ...?terminal};
    if (command == 'cancel_portrait') terminal = {'state': 'cancelled'};
    return {};
  }
}
