import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/core/engine_session.dart';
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
    this.initialUserRotation = 0,
    this.withRoi = true,
    this.withCandidates = false,
    this.multiVideo = false,
  });

  final int initialUserRotation;
  final bool withRoi;
  final bool withCandidates;
  final bool multiVideo;

  final List<({String videoId, int userRotation, bool clearAnalysis})>
  rotateCalls = [];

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
    'step': 2,
    'analysis_range': {'start_ms': 0, 'end_ms': 120000},
    'analysis_mode': 'standard',
    'before_seconds': 3,
    'after_seconds': 1,
    if (withRoi)
      'roi': {'left': 0.30, 'top': 0.15, 'right': 0.70, 'bottom': 0.55},
  };

  @override
  Future<void> saveWorkflowDraft(JsonMap draft) async {}

  @override
  Future<
    ({
      JsonMap video,
      int userRotation,
      bool roiCleared,
      int candidatesCleared,
    })?
  >
  rotateCurrentVideo({bool clearAnalysis = false}) async {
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
                'source_path': '/Users/demo/live_stream.mp4',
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
