import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/core/engine_client.dart';
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/core/video_orientation.dart';
import 'package:desktop/features/home/project_info_dialog.dart';
import 'package:desktop/features/import_video/import_video_screen.dart';
import 'package:desktop/providers/notice_provider.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _screenshotDir = String.fromEnvironment('BHE_ROTATION_SCREENSHOTS');

Future<void> _loadRealFonts() async {
  final candidates = [
    '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
    '/Library/Fonts/Arial Unicode.ttf',
  ];
  ByteData? textFont;
  for (final path in candidates) {
    final f = File(path);
    if (f.existsSync()) {
      textFont = ByteData.sublistView(await f.readAsBytes());
      break;
    }
  }
  if (textFont != null) {
    for (final family in [
      'Inter',
      'Roboto',
      'Ahem',
      'FlutterTest',
      'monospace',
      '.SF Pro Text',
    ]) {
      await (FontLoader(family)..addFont(Future.value(textFont))).load();
    }
  }
  try {
    final manifestJson = await rootBundle.loadString('FontManifest.json');
    final manifest = jsonDecode(manifestJson) as List<dynamic>;
    for (final entry in manifest.whereType<Map<String, dynamic>>()) {
      final family = entry['family']?.toString();
      final fonts = entry['fonts'] as List<dynamic>?;
      if (family == null || fonts == null) continue;
      final loader = FontLoader(family);
      for (final font in fonts.whereType<Map<String, dynamic>>()) {
        final asset = font['asset']?.toString();
        if (asset != null) {
          loader.addFont(rootBundle.load(asset));
        }
      }
      await loader.load();
    }
  } catch (_) {}
}

Future<void> _saveScreenshot(WidgetTester tester, String name) async {
  if (_screenshotDir.isEmpty) return;
  await tester.runAsync(() async {
    final dir = Directory(_screenshotDir);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final rootFinder = find.byKey(const Key('screenshot-root'));
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      rootFinder.evaluate().isNotEmpty
          ? rootFinder
          : find.byType(RepaintBoundary).first,
    );
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$_screenshotDir/$name.png').writeAsBytes(
      bytes!.buffer.asUint8List(),
    );
    image.dispose();
  });
}

class _RotationImportNotifier extends ProjectNotifier {
  _RotationImportNotifier({
    this.initialStep = 2,
    this.initialUserRotation = 0,
    this.withRoi = true,
    this.withCandidates = false,
    this.multiVideo = false,
    this.initialBusy = false,
    this.initialRoiDetecting = false,
  });

  final int initialStep;
  final int initialUserRotation;
  final bool withRoi;
  final bool withCandidates;
  final bool multiVideo;
  final bool initialBusy;
  final bool initialRoiDetecting;

  final List<({String videoId, int userRotation, bool clearAnalysis})>
  rotateCalls = [];
  final List<({String videoId, int userRotation, int? startMs})>
  suggestRoiCalls = [];
  int saveDraftCalls = 0;
  int backgroundPreviewCalls = 0;

  @override
  ProjectState build() {
    final swapped = initialUserRotation % 180 == 90;
    final primary = <String, dynamic>{
      'id': 'v1',
      'source_path': '/nonexistent/live_game.mp4',
      'source_exists': true,
      'duration_ms': 120000,
      'width': swapped ? 1920 : 1080,
      'height': swapped ? 1080 : 1920,
      'rotation': 0,
      'user_rotation': initialUserRotation,
      'fps': 30.0,
      'video_codec': 'h264',
      'audio_codec': 'aac',
      'candidate_count': withCandidates ? 5 : 0,
    };
    final secondary = <String, dynamic>{
      'id': 'v2',
      'source_path': '/nonexistent/quarter2.mp4',
      'source_exists': true,
      'duration_ms': 120000,
      'width': 1920,
      'height': 1080,
      'rotation': 0,
      'user_rotation': 0,
      'fps': 30.0,
      'video_codec': 'h264',
      'audio_codec': 'aac',
      'candidate_count': 0,
    };
    return ProjectState(
      video: primary,
      videoPath: primary['source_path'] as String,
      videos: multiVideo ? [primary, secondary] : [primary],
      busy: initialBusy,
      busyMessage: initialRoiDetecting ? '正在识别篮筐区域…' : null,
      roiDetecting: initialRoiDetecting,
      suggestedRoi: withRoi ? const Rect.fromLTRB(0.30, 0.15, 0.70, 0.55) : null,
      roiSource: withRoi ? 'manual' : null,
      candidates: withCandidates
          ? [
              for (var i = 0; i < 5; i++)
                <String, dynamic>{
                  'id': 'c$i',
                  'video_id': 'v1',
                  'event_time_ms': (i + 1) * 10000,
                  'review_start_ms': (i + 1) * 10000 - 3000,
                  'review_end_ms': (i + 1) * 10000 + 1000,
                  'tier': 'must',
                  'review_status': 'pending',
                },
            ]
          : const [],
    );
  }

  @override
  Future<JsonMap?> loadWorkflowDraft() async => {
    'version': 4,
    'video_id': 'v1',
    'step': initialStep,
    'analysis_range': {'start_ms': 0, 'end_ms': 120000},
    'analysis_mode': 'standard',
    'before_seconds': 3,
    'after_seconds': 1,
    if (withRoi)
      'roi': {'left': 0.30, 'top': 0.15, 'right': 0.70, 'bottom': 0.55},
  };

  @override
  Future<void> saveWorkflowDraft(JsonMap draft) async {
    saveDraftCalls++;
    state = state.copyWith(workflowDraft: draft);
  }

  @override
  void refreshPreviewInBackground({String? videoId, int? timeMs}) {
    backgroundPreviewCalls++;
  }

  @override
  Future<bool> suggestRoiForCurrentVideo({int? startMs}) async {
    final current = state.video;
    if (current == null) return false;
    suggestRoiCalls.add((
      videoId: current['id'].toString(),
      userRotation: videoUserRotation(current),
      startMs: startMs,
    ));
    state = state.copyWith(
      suggestedRoi: const Rect.fromLTRB(0.35, 0.18, 0.65, 0.52),
      roiSource: 'auto',
      roiDetecting: false,
    );
    return true;
  }

  @override
  Future<
    ({
      JsonMap video,
      int userRotation,
      bool roiCleared,
      int candidatesCleared,
    })?
  >
  rotateCurrentVideo({
    bool clearAnalysis = false,
    bool refreshPreview = true,
  }) async {
    final current = state.video;
    if (current == null) return null;
    final videoId = current['id'].toString();
    final prevRot = videoUserRotation(current);
    final nextRot = nextUserRotation(prevRot);
    rotateCalls.add((
      videoId: videoId,
      userRotation: nextRot,
      clearAnalysis: clearAnalysis,
    ));
    final prevW = (current['width'] as num).toInt();
    final prevH = (current['height'] as num).toInt();
    final swap = (prevRot % 180) != (nextRot % 180);
    final updated = <String, dynamic>{
      ...current,
      'user_rotation': nextRot,
      'width': swap ? prevH : prevW,
      'height': swap ? prevW : prevH,
    };
    final clearedCount = clearAnalysis
        ? state.candidates.where((c) => c['video_id'] == videoId).length
        : 0;
    state = state.copyWith(
      video: updated,
      videos: [
        for (final v in state.videos)
          if (v['id'] == videoId)
            {...v, ...updated, 'roi': null, if (clearedCount > 0) 'candidate_count': 0}
          else
            v,
      ],
      suggestedRoi: null,
      netRoi: null,
      hoopBbox: null,
      previewPath: null,
      candidates: clearedCount > 0
          ? state.candidates.where((c) => c['video_id'] != videoId).toList()
          : state.candidates,
    );
    return (
      video: updated,
      userRotation: nextRot,
      roiCleared: withRoi,
      candidatesCleared: clearedCount,
    );
  }
}

class _BusyDraftTransport implements EngineTransport {
  _BusyDraftTransport({required this.onRequest});

  final Future<JsonMap> Function(String command, JsonMap payload) onRequest;

  @override
  Future<JsonMap> request(String command, JsonMap payload) =>
      onRequest(command, payload);
}

class _FastRetryProjectSession extends ProjectSession {
  _FastRetryProjectSession(super.engine);

  static const _zeroDelays = <Duration>[
    Duration.zero,
    Duration.zero,
    Duration.zero,
    Duration.zero,
  ];

  @override
  Future<JsonMap> saveWorkflowDraft(
    JsonMap draft, {
    List<Duration> retryDelays = _zeroDelays,
  }) => super.saveWorkflowDraft(draft, retryDelays: _zeroDelays);

  @override
  Future<JsonMap> setVideoUserRotation({
    String? videoId,
    required int userRotation,
    bool clearAnalysis = false,
    List<Duration> retryDelays = _zeroDelays,
  }) => super.setVideoUserRotation(
    videoId: videoId,
    userRotation: userRotation,
    clearAnalysis: clearAnalysis,
    retryDelays: _zeroDelays,
  );
}

class _RealSessionRotationNotifier extends ProjectNotifier {
  @override
  ProjectState build() {
    final primary = <String, dynamic>{
      'id': 'v1',
      'source_path': '/nonexistent/live_game.mp4',
      'source_exists': true,
      'duration_ms': 120000,
      'width': 1080,
      'height': 1920,
      'rotation': 0,
      'user_rotation': 0,
      'fps': 30.0,
      'video_codec': 'h264',
      'audio_codec': 'aac',
      'candidate_count': 0,
    };
    return ProjectState(
      video: primary,
      videoPath: primary['source_path'] as String,
      videos: [primary],
      suggestedRoi: const Rect.fromLTRB(0.30, 0.15, 0.70, 0.55),
      roiSource: 'manual',
    );
  }
}

Widget _wrapApp({
  required ProviderContainer container,
  required Widget child,
  Locale locale = BheLocale.zh,
  ThemeMode themeMode = ThemeMode.light,
}) {
  return UncontrolledProviderScope(
    key: UniqueKey(),
    container: container,
    child: RepaintBoundary(
      key: const Key('screenshot-root'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: locale,
        supportedLocales: BheLocalizations.supportedLocales,
        localizationsDelegates: BheLocalizations.localizationsDelegates,
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        themeMode: themeMode,
        home: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
    }),
  );

  testWidgets('导入页旋转按钮顺时针 90° 循环并即时切换画布比例、清空 ROI 与提示', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final notifier = _RotationImportNotifier(
      initialUserRotation: 0,
      withRoi: true,
      withCandidates: false,
      multiVideo: true,
    );
    final container = ProviderContainer(
      overrides: [projectProvider.overrideWith(() => notifier)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      _wrapApp(container: container, child: const ImportVideoScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // 初始竖屏 1080x1920，无角度徽标
    expect(find.byKey(const Key('import-rotate-video-button')), findsOneWidget);
    expect(find.byKey(const Key('import-rotate-angle-badge')), findsNothing);
    final initialCanvas = tester.getSize(find.byKey(const Key('roi-canvas-frame')));
    expect(initialCanvas.aspectRatio, closeTo(1080 / 1920, 0.02));

    // 点击旋转 90° -> 画布立即变横屏 1920x1080，显示 90° 徽标，轻提示确认篮筐，不影响 v2
    await tester.tap(find.byKey(const Key('import-rotate-video-button')));
    await tester.pumpAndSettle();

    expect(notifier.rotateCalls.length, 1);
    expect(notifier.rotateCalls.single.videoId, 'v1');
    expect(notifier.rotateCalls.single.userRotation, 90);
    expect(notifier.rotateCalls.single.clearAnalysis, isFalse);
    expect(find.byKey(const Key('import-rotate-angle-badge')), findsOneWidget);
    expect(find.text('90°'), findsOneWidget);
    final rotatedCanvas = tester.getSize(find.byKey(const Key('roi-canvas-frame')));
    expect(rotatedCanvas.aspectRatio, closeTo(1920 / 1080, 0.02));
    // 多视频项目中未选中的 v2 不受影响
    expect(container.read(projectProvider).videos[1]['user_rotation'], 0);
    final notice = container.read(noticeProvider).last;
    expect(notice.title, contains('90°'));
    expect(notice.title, contains('篮筐'));

    // 继续点击 180° -> 270° -> 0°（回到 0° 时隐藏徽标）
    for (final expected in [180, 270, 0]) {
      await tester.tap(find.byKey(const Key('import-rotate-video-button')));
      await tester.pumpAndSettle();
      if (expected == 0) {
        expect(find.byKey(const Key('import-rotate-angle-badge')), findsNothing);
      } else {
        expect(find.text('$expected°'), findsOneWidget);
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('已有分析结果时点击旋转弹出确认框，取消不变、确认后清空分析结果', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final notifier = _RotationImportNotifier(
      initialUserRotation: 0,
      withRoi: true,
      withCandidates: true,
    );
    final container = ProviderContainer(
      overrides: [projectProvider.overrideWith(() => notifier)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      _wrapApp(container: container, child: const ImportVideoScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // 点旋转先弹确认框
    await tester.tap(find.byKey(const Key('import-rotate-video-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rotate-clear-analysis-dialog')), findsOneWidget);

    // 点取消：不调用旋转、保留候选
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(notifier.rotateCalls, isEmpty);
    expect(container.read(projectProvider).candidates.length, 5);

    // 再次点击旋转并确认：清空候选并转到 90°
    await tester.tap(find.byKey(const Key('import-rotate-video-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-rotate-clear-btn')));
    await tester.pumpAndSettle();

    expect(notifier.rotateCalls.length, 1);
    expect(notifier.rotateCalls.single.clearAnalysis, isTrue);
    expect(container.read(projectProvider).candidates, isEmpty);
    expect(find.text('90°'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('分析范围页旋转按钮常驻顶栏：自动识别篮筐或忙时置灰并给清晰 Tooltip', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // 1) 刚导入正在识别篮筐（roiDetecting=true, busy=true）：按钮仍常驻视频上方顶栏、置灰且有明确提示
    final detectingNotifier = _RotationImportNotifier(
      initialStep: 1,
      initialUserRotation: 0,
      withRoi: false,
      initialBusy: true,
      initialRoiDetecting: true,
    );
    final detectingContainer = ProviderContainer(
      overrides: [projectProvider.overrideWith(() => detectingNotifier)],
    );
    addTearDown(detectingContainer.dispose);

    await tester.pumpWidget(
      _wrapApp(
        container: detectingContainer,
        child: const ImportVideoScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(find.byKey(const Key('analysis-range-toolbar')), findsOneWidget);
    final btnFinder = find.byKey(const Key('import-rotate-video-button'));
    expect(btnFinder, findsOneWidget);
    final btnTop = tester.getTopLeft(btnFinder).dy;
    final videoTop = tester
        .getTopLeft(find.byKey(const Key('analysis-range-video-frame')))
        .dy;
    expect(btnTop, lessThan(videoTop), reason: '旋转按钮必须在分析范围页视频上方工具栏');
    final btnWidget = tester.widget<TextButton>(btnFinder);
    expect(btnWidget.onPressed, isNull, reason: '自动识别篮筐期间应置灰禁用');
    final tooltipWidget = tester.widget<Tooltip>(
      find.byKey(const Key('import-rotate-video-tooltip')),
    );
    expect(tooltipWidget.message, '正在识别篮筐，完成后可旋转');

    // 2) 非识别篮筐但项目忙（busy=true, roiDetecting=false）：同样可见置灰并提示忙
    final busyNotifier = _RotationImportNotifier(
      initialStep: 1,
      initialUserRotation: 0,
      withRoi: true,
      initialBusy: true,
      initialRoiDetecting: false,
    );
    final busyContainer = ProviderContainer(
      overrides: [projectProvider.overrideWith(() => busyNotifier)],
    );
    addTearDown(busyContainer.dispose);

    await tester.pumpWidget(
      _wrapApp(container: busyContainer, child: const ImportVideoScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(find.byKey(const Key('import-rotate-video-button')), findsOneWidget);
    expect(
      tester.widget<TextButton>(find.byKey(const Key('import-rotate-video-button'))).onPressed,
      isNull,
    );
    expect(
      tester.widget<Tooltip>(find.byKey(const Key('import-rotate-video-tooltip'))).message,
      '当前有任务进行中，完成后可旋转',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('分析范围页连续点击 90°→180°→270° 即时转正比例且不阻塞，点下一步进入篮筐区域才自动识别一次', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final notifier = _RotationImportNotifier(
      initialStep: 1,
      initialUserRotation: 0,
      withRoi: true,
    );
    final container = ProviderContainer(
      overrides: [projectProvider.overrideWith(() => notifier)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      _wrapApp(container: container, child: const ImportVideoScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    // 初始 1080x1920（竖屏）
    final frameFinder = find.byKey(const Key('analysis-range-video-frame'));
    expect(frameFinder, findsOneWidget);
    expect(tester.getSize(frameFinder).aspectRatio, closeTo(1080 / 1920, 0.02));

    // 连续点击 90° → 180° → 270°，每次立刻切换画布比例且不触发 28 秒自动找篮筐
    final expectedAnglesAndRatios = <(int, double)>[
      (90, 1920 / 1080),
      (180, 1080 / 1920),
      (270, 1920 / 1080),
    ];
    for (final (angle, ratio) in expectedAnglesAndRatios) {
      await tester.tap(find.byKey(const Key('import-rotate-video-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('$angle°'), findsOneWidget);
      expect(tester.getSize(frameFinder).aspectRatio, closeTo(ratio, 0.02));
      expect(
        notifier.suggestRoiCalls,
        isEmpty,
        reason: '分析范围页连续旋转时不得触发阻塞的 suggestRoi',
      );
    }

    // 点「下一步」进入篮筐区域：按最终 270° 自动触发一次 suggestRoi
    await tester.tap(find.textContaining('篮筐区域').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(notifier.suggestRoiCalls.length, 1);
    expect(notifier.suggestRoiCalls.single.userRotation, 270);
    expect(find.byKey(const Key('roi-canvas-frame')), findsOneWidget);

    // 返回分析范围再进篮筐区域（未再旋转）：不再重复跑 suggestRoi
    await tester.tap(find.byKey(const ValueKey('import-step-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const ValueKey('import-step-2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(notifier.suggestRoiCalls.length, 1);

    // 在篮筐区域再点旋转：清空旧框且不阻塞，显示「自动识别篮筐」入口，点击后手动触发一次
    await tester.tap(find.byKey(const Key('import-rotate-video-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(notifier.suggestRoiCalls.length, 1);
    final redetectBtn = find.byKey(const Key('import-redetect-roi-button'));
    expect(redetectBtn, findsOneWidget);
    await tester.tap(redetectBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(notifier.suggestRoiCalls.length, 2);
    expect(notifier.suggestRoiCalls.last.userRotation, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('旋转后 saveWorkflowDraft 前两次 PROJECT_BUSY 第三次成功，无错误提示且先写草稿后刷新预览', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final commands = <String>[];
    var draftAttempts = 0;
    final transport = _BusyDraftTransport(
      onRequest: (command, payload) async {
        commands.add(command);
        switch (command) {
          case 'create_project':
            return {
              'project': {'id': 'p1', 'root_path': '/tmp/p1'},
            };
          case 'link_video':
            return {
              'video': {
                'id': 'v1',
                'source_path': '/nonexistent/live_game.mp4',
                'source_exists': true,
                'duration_ms': 120000,
                'width': 1080,
                'height': 1920,
                'rotation': 0,
                'user_rotation': 0,
              },
            };
          case 'get_workflow_draft':
            return {
              'draft': {
                'version': 4,
                'video_id': 'v1',
                'step': 1,
                'analysis_range': {'start_ms': 0, 'end_ms': 120000},
              },
            };
          case 'set_video_user_rotation':
            return {
              'video': {
                'id': 'v1',
                'source_path': '/nonexistent/live_game.mp4',
                'source_exists': true,
                'duration_ms': 120000,
                'width': 1920,
                'height': 1080,
                'rotation': 0,
                'user_rotation': payload['user_rotation'],
              },
              'roi_cleared': true,
              'candidates_cleared': 0,
            };
          case 'save_workflow_draft':
            draftAttempts++;
            if (draftAttempts < 3) {
              throw const EngineException('PROJECT_BUSY', '项目正在读取，请稍后重试');
            }
            return {'ok': true, 'draft': payload['draft']};
          case 'extract_preview':
            return {'path': '/tmp/preview_90.jpg'};
          default:
            return {'ok': true};
        }
      },
    );

    final session = _FastRetryProjectSession(EngineSession(transport));
    await session.createProject(name: 'rot', rootPath: '/tmp/p1');
    await session.linkVideo('/nonexistent/live_game.mp4');

    final container = ProviderContainer(
      overrides: [
        projectSessionProvider.overrideWithValue(session),
        projectProvider.overrideWith(
          () => _RealSessionRotationNotifier(),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      _wrapApp(container: container, child: const ImportVideoScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    // 点击旋转 90°
    await tester.tap(find.byKey(const Key('import-rotate-video-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // 草稿保存前两次 PROJECT_BUSY、第三次成功
    expect(draftAttempts, 3);
    expect(
      commands.where((c) => c == 'save_workflow_draft').length,
      3,
    );
    // 在 500ms 去抖窗口内，save_workflow_draft 已经全部完成，extract_preview 尚未抢锁
    final lastDraftIdx = commands.lastIndexOf('save_workflow_draft');
    expect(commands.indexOf('extract_preview'), -1);

    // 500ms 后后台静帧预览刷新才触发
    await tester.pump(const Duration(milliseconds: 550));
    final firstPreviewIdx = commands.indexOf('extract_preview');
    expect(firstPreviewIdx, greaterThan(lastDraftIdx));

    // 断言无任何错误提示（尤其是无「配置保存失败」）
    final notices = container.read(noticeProvider);
    expect(
      notices.where((n) => n.severity == NoticeSeverity.error),
      isEmpty,
      reason: '不应出现配置保存失败 / PROJECT_BUSY 错误提示',
    );
    expect(find.text('90°'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('UI 截图验收：导入页未旋转/已旋转 90°/确认弹窗/项目详情（中英日深浅色）', (
    tester,
  ) async {
    if (_screenshotDir.isEmpty) return;
    await tester.runAsync(_loadRealFonts);
    tester.view.physicalSize = const Size(1280, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final matrix = <(String, Locale, ThemeMode)>[
      ('zh_light', BheLocale.zh, ThemeMode.light),
      ('zh_dark', BheLocale.zh, ThemeMode.dark),
      ('en_light', BheLocale.en, ThemeMode.light),
      ('en_dark', BheLocale.en, ThemeMode.dark),
      ('ja_light', BheLocale.ja, ThemeMode.light),
      ('ja_dark', BheLocale.ja, ThemeMode.dark),
    ];

    Future<void> unmountAndDispose(ProviderContainer container) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      container.dispose();
    }

    for (final (tag, locale, mode) in matrix) {
      // 0) 分析范围页（Step 1）顶栏未旋转 / 已旋转 90°（三语浅色 + 中文深色）
      if (mode == ThemeMode.light || locale == BheLocale.zh) {
        final a0 = _RotationImportNotifier(
          initialStep: 1,
          initialUserRotation: 0,
          withRoi: true,
        );
        final ca0 = ProviderContainer(
          overrides: [projectProvider.overrideWith(() => a0)],
        );
        await tester.pumpWidget(
          _wrapApp(
            container: ca0,
            locale: locale,
            themeMode: mode,
            child: const ImportVideoScreen(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        await _saveScreenshot(tester, 'analysis_step_unrotated_$tag');
        await unmountAndDispose(ca0);

        final a90 = _RotationImportNotifier(
          initialStep: 1,
          initialUserRotation: 90,
          withRoi: true,
        );
        final ca90 = ProviderContainer(
          overrides: [projectProvider.overrideWith(() => a90)],
        );
        await tester.pumpWidget(
          _wrapApp(
            container: ca90,
            locale: locale,
            themeMode: mode,
            child: const ImportVideoScreen(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        await _saveScreenshot(tester, 'analysis_step_rotated_90_$tag');
        await unmountAndDispose(ca90);
      }

      // 0b) 分析范围页正在识别篮筐（按钮常驻可见置灰）
      if (locale == BheLocale.zh && mode == ThemeMode.light) {
        final ad = _RotationImportNotifier(
          initialStep: 1,
          initialUserRotation: 0,
          withRoi: false,
          initialBusy: true,
          initialRoiDetecting: true,
        );
        final cad = ProviderContainer(
          overrides: [projectProvider.overrideWith(() => ad)],
        );
        await tester.pumpWidget(
          _wrapApp(
            container: cad,
            locale: locale,
            themeMode: mode,
            child: const ImportVideoScreen(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        await _saveScreenshot(tester, 'analysis_step_detecting_roi_$tag');
        await unmountAndDispose(cad);
      }
      // 1) 未旋转状态（中浅/中深）
      if (locale == BheLocale.zh) {
        final n0 = _RotationImportNotifier(initialUserRotation: 0, withRoi: true);
        final c0 = ProviderContainer(overrides: [projectProvider.overrideWith(() => n0)]);
        await tester.pumpWidget(
          _wrapApp(container: c0, locale: locale, themeMode: mode, child: const ImportVideoScreen()),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        await _saveScreenshot(tester, 'import_unrotated_$tag');
        await unmountAndDispose(c0);
      }

      // 2) 已旋转 90° 状态（全矩阵中英日深浅色）
      final n90 = _RotationImportNotifier(initialUserRotation: 90, withRoi: true);
      final c90 = ProviderContainer(overrides: [projectProvider.overrideWith(() => n90)]);
      await tester.pumpWidget(
        _wrapApp(container: c90, locale: locale, themeMode: mode, child: const ImportVideoScreen()),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      await _saveScreenshot(tester, 'import_rotated_90_$tag');
      await unmountAndDispose(c90);

      // 3) 已有分析结果确认弹窗（浅色三语 + 中文深色）
      if (mode == ThemeMode.light || locale == BheLocale.zh) {
        final nc = _RotationImportNotifier(
          initialUserRotation: 0,
          withRoi: true,
          withCandidates: true,
        );
        final cc = ProviderContainer(overrides: [projectProvider.overrideWith(() => nc)]);
        await tester.pumpWidget(
          _wrapApp(container: cc, locale: locale, themeMode: mode, child: const ImportVideoScreen()),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        await tester.tap(find.byKey(const Key('import-rotate-video-button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(const Key('rotate-clear-analysis-dialog')), findsOneWidget);
        await _saveScreenshot(tester, 'import_rotate_confirm_$tag');
        await unmountAndDispose(cc);
      }
    }

    // 4) 项目详情弹窗显示旋转后的分辨率与旋转角度
    final infoContainer = ProviderContainer();
    await tester.pumpWidget(
      _wrapApp(
        container: infoContainer,
        locale: BheLocale.zh,
        themeMode: ThemeMode.light,
        child: ProjectInfoDialog(
          projectRoot: '/tmp/demo',
          initialName: '横屏直播转正测试',
          onLoadDetails: () async => {},
          onRename: (_) async => true,
          onCleanCache: () async => {'freed_bytes': 0, 'storage': {}},
          onRelinkVideo: (_, _) async => {},
          initialDetails: const {
            'project': {
              'id': 'p1',
              'name': '横屏直播转正测试',
              'root_path': '/tmp/demo',
              'created_at': '2026-12-24T02:00:00Z',
              'updated_at': '2026-12-24T02:30:00Z',
            },
            'videos': [
              {
                'id': 'v1',
                'source_path': '/fixtures/live_stream.mp4',
                'exists': true,
                'source_size_bytes': 524288000,
                'duration_ms': 600000,
                'width': 1920,
                'height': 1080,
                'rotation': 0,
                'user_rotation': 90,
                'effective_rotation': 270,
                'fps': 30.0,
                'video_codec': 'h264',
                'audio_codec': 'aac',
                'hdr_label': 'SDR',
              },
            ],
            'analysis': {'mode': 'standard', 'state': 'completed'},
            'candidates': {'total': 8, 'must': 6, 'suspect': 2, 'excluded': 0, 'non_shot': 0, 'reviewed': 6},
            'shooter': {'group_count': 0, 'pending_count': 0, 'has_run': false},
            'storage': {
              'total_bytes': 12000000,
              'cleanable_bytes': 8000000,
              'proxies': 5000000,
              'portrait_previews': 1000000,
              'previews': 1000000,
              'detections': 1000000,
              'project_db': 1000000,
              'shooter_assets': 0,
              'exports': 3000000,
              'is_busy': false,
            },
            'recent_exports': [],
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _saveScreenshot(tester, 'project_info_rotated_zh_light');
    await unmountAndDispose(infoContainer);
    expect(tester.takeException(), isNull);
  });
}
