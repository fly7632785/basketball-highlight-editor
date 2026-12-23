import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/features/home/home_screen.dart';
import 'package:desktop/features/home/project_info_dialog.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _screenshotDir = String.fromEnvironment('BHE_UX_V2_SCREENSHOTS');
final _cjkRegex = RegExp(r'[\u4e00-\u9fff]');

Map<String, dynamic> _normalDetails() => {
  'project': {
    'id': 'proj_1',
    'name': 'dji_mimo_20260822_092224',
    'root_path': '/Users/mac/Movies/BasketballProjects/dji_mimo_20260822-179603',
    'created_at': '2026-12-20T06:08:00.000Z',
    'updated_at': '2026-12-23T07:11:00.000Z',
  },
  'videos': [
    {
      'id': 'v1',
      'source_path': '/Users/mac/Movies/球局原片/dji_mimo_20260822_092224.mp4',
      'exists': true,
      'source_size_bytes': 2587717795,
      'duration_ms': 1040000,
      'width': 1920,
      'height': 1080,
      'rotation': 0,
      'fps': 60.0,
      'video_codec': 'hevc',
      'audio_codec': 'aac',
      'pix_fmt': 'yuv420p10le',
      'color_transfer': 'smpte2084',
      'color_primaries': 'bt2020',
      'color_space': 'bt2020nc',
      'hdr_label': '杜比视界',
    },
  ],
  'analysis': {
    'mode': 'standard',
    'state': 'completed',
    'started_at': '2026-12-23T07:03:48.000Z',
    'finished_at': '2026-12-23T07:08:00.000Z',
    'elapsed_ms': 252000,
    'device': 'mps',
    'accelerated': true,
  },
  'candidates': {
    'total': 105,
    'must': 38,
    'suspect': 6,
    'excluded': 59,
    'non_shot': 2,
    'reviewed': 44,
  },
  'shooter': {
    'group_count': 10,
    'pending_count': 2,
    'roster_name': '森林公园组',
    'device': 'coreml',
    'providers': ['CoreMLExecutionProvider', 'CPUExecutionProvider'],
    'elapsed_ms': 155000,
    'finished_at': '2026-12-23T07:10:35.000Z',
    'has_run': true,
  },
  'storage': {
    'project_root':
        '/Users/mac/Movies/BasketballProjects/dji_mimo_20260822-179603',
    'total_bytes': 438304768,
    'cleanable_bytes': 375390208,
    'proxies': 251658240,
    'portrait_previews': 44040192,
    'previews': 52428800,
    'detections': 27262976,
    'project_db': 8388608,
    'shooter_assets': 18874368,
    'exports': 35651584,
    'is_busy': false,
  },
  'recent_exports': [
    {
      'id': 'exp_1',
      'created_at': '2026-12-23T07:11:00.000Z',
      'mode': 'merge',
      'player_scope': null,
      'candidate_count': 38,
      'output_path':
          '/Users/mac/Movies/BasketballProjects/dji_mimo_20260822-179603/artifacts/exports/highlights.mp4',
      'output_exists': true,
      'file_size_bytes': 35651584,
      'duration_ms': 152000,
    },
  ],
};

Map<String, dynamic> _normalDetailsEn() => {
  ..._normalDetails(),
  'project': {
    'id': 'proj_1',
    'name': 'Sunday Scrimmage',
    'root_path': '/Users/mac/Movies/BasketballProjects/sunday-scrimmage',
    'created_at': '2026-12-20T06:08:00.000Z',
    'updated_at': '2026-12-23T07:11:00.000Z',
  },
  'videos': [
    {
      ...((_normalDetails()['videos'] as List).first as Map<String, dynamic>),
      'source_path': '/Users/mac/Movies/Games/sunday_scrimmage_full.mp4',
    },
  ],
  'shooter': {
    ...(_normalDetails()['shooter'] as Map<String, dynamic>),
    'roster_name': 'Forest Park Crew',
  },
  'storage': {
    ...(_normalDetails()['storage'] as Map<String, dynamic>),
    'project_root': '/Users/mac/Movies/BasketballProjects/sunday-scrimmage',
  },
};

Map<String, dynamic> _missingDetails() => {
  'project': {
    'id': 'proj_2',
    'name': 'VID_20261119_142436',
    'root_path': '/Users/mac/Movies/BasketballProjects/VID_20261119-179507',
    'created_at': '2026-11-19T06:24:00.000Z',
    'updated_at': '2026-12-19T13:30:00.000Z',
  },
  'videos': [
    {
      'id': 'v2',
      'source_path': '/Users/mac/Movies/VID_20261119_142436.mp4',
      'exists': false,
      'source_size_bytes': 1245678901,
      'duration_ms': 810000,
      'width': 1920,
      'height': 1080,
      'rotation': 0,
      'fps': 30.0,
      'video_codec': 'h264',
      'audio_codec': 'aac',
      'pix_fmt': 'yuv420p',
      'color_transfer': 'bt709',
      'color_primaries': 'bt709',
      'color_space': 'bt709',
      'hdr_label': 'SDR',
    },
  ],
  'analysis': {
    'mode': 'standard',
    'state': 'completed',
    'started_at': '2026-12-19T13:21:15.000Z',
    'finished_at': '2026-12-19T13:30:00.000Z',
    'elapsed_ms': 525000,
    'device': null,
    'accelerated': null,
  },
  'candidates': {
    'total': 42,
    'must': 12,
    'suspect': 3,
    'excluded': 27,
    'non_shot': 0,
    'reviewed': 12,
  },
  'shooter': {
    'group_count': 0,
    'pending_count': 0,
    'roster_name': null,
    'device': null,
    'providers': null,
    'elapsed_ms': null,
    'finished_at': null,
    'has_run': false,
  },
  'storage': {
    'project_root': '/Users/mac/Movies/BasketballProjects/VID_20261119-179507',
    'total_bytes': 148897792,
    'cleanable_bytes': 144703488,
    'proxies': 123731968,
    'portrait_previews': 0,
    'previews': 12582912,
    'detections': 8388608,
    'project_db': 4194304,
    'shooter_assets': 0,
    'exports': 0,
    'is_busy': false,
  },
  'recent_exports': const <Map<String, dynamic>>[],
};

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
      '.SF Pro Text',
      'Menlo',
      'SF Mono',
      'Consolas',
      'monospace',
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
        if (asset != null) loader.addFont(rootBundle.load(asset));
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
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('screenshot-root')),
    );
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$_screenshotDir/$name.png').writeAsBytes(
      bytes!.buffer.asUint8List(),
    );
    image.dispose();
  });
}

void _assertNoChinese(WidgetTester tester) {
  for (final text in tester.widgetList<Text>(find.byType(Text))) {
    final content = text.data ?? text.textSpan?.toPlainText() ?? '';
    expect(
      _cjkRegex.hasMatch(content),
      isFalse,
      reason: 'Unexpected Chinese text in English locale: "$content"',
    );
  }
}

class _MenuFakeNotifier extends ProjectNotifier {
  _MenuFakeNotifier({required this.missing});
  final bool missing;
  Map<String, dynamic>? lastDetailsRequested;

  @override
  ProjectState build() => ProjectState(
    recentProjects: [
      {
        'project_root': '/tmp/projects/game-1',
        'project': {'name': '周末训练赛'},
        'video': {
          'id': 'v1',
          'source_path': '/tmp/videos/game.mp4',
          'duration_ms': 600000,
          'source_status': missing ? 'missing' : 'linked',
        },
        'statistics': {'included_count': 4, 'candidate_count': 7},
      },
    ],
  );

  @override
  Future<JsonMap> getProjectDetails({String? projectRoot}) async {
    lastDetailsRequested = {'project_root': projectRoot};
    return missing ? _missingDetails() : _normalDetails();
  }

  @override
  Future<JsonMap> cleanupProjectCache({String? projectRoot}) async => {
    'freed_bytes': 144703488,
    'storage': {
      ...(_normalDetails()['storage'] as Map<String, dynamic>),
      'cleanable_bytes': 0,
      'proxies': 0,
      'portrait_previews': 0,
      'previews': 0,
      'detections': 0,
    },
  };
}

Widget _wrapDialogApp({
  required Locale locale,
  required ThemeData theme,
  required Widget dialog,
}) {
  final isDark = theme.brightness == Brightness.dark;
  return MaterialApp(
    locale: locale,
    theme: theme,
    localizationsDelegates: BheLocalizations.localizationsDelegates,
    supportedLocales: BheLocalizations.supportedLocales,
    home: RepaintBoundary(
      key: const Key('screenshot-root'),
      child: Scaffold(
        backgroundColor: isDark
            ? const Color(0xFF07090D)
            : const Color(0xFFEAECEF),
        body: Center(child: dialog),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    if (_screenshotDir.isNotEmpty) {
      await _loadRealFonts();
    }
  });

  testWidgets('recent card menu has 5 ordered items and missing disables open source', (
    tester,
  ) async {
    final fake = _MenuFakeNotifier(missing: true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [projectProvider.overrideWith(() => fake)],
        child: MaterialApp(
          locale: BheLocale.zh,
          theme: appTheme(Brightness.dark),
          localizationsDelegates: BheLocalizations.localizationsDelegates,
          supportedLocales: BheLocalizations.supportedLocales,
          home: const Scaffold(body: HomeScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final actions = find.byTooltip('项目操作');
    await tester.ensureVisible(actions);
    await tester.tap(actions);
    await tester.pumpAndSettle();

    expect(find.text('项目详情'), findsOneWidget);
    expect(find.text('打开原视频位置'), findsOneWidget);
    expect(find.text('原视频已移位'), findsOneWidget);
    expect(find.text('打开项目数据目录'), findsOneWidget);
    expect(find.text('重命名项目'), findsOneWidget);
    expect(find.text('删除项目'), findsOneWidget);
    expect(find.byType(PopupMenuDivider), findsOneWidget);

    final revealItem = tester.widget<PopupMenuItem<String>>(
      find.ancestor(
        of: find.text('打开原视频位置'),
        matching: find.byType(PopupMenuItem<String>),
      ),
    );
    expect(revealItem.enabled, isFalse);

    await tester.tap(find.text('项目详情'));
    await tester.pumpAndSettle();
    expect(fake.lastDetailsRequested?['project_root'], '/tmp/projects/game-1');
    expect(find.text('原视频信息'), findsOneWidget);
  });

  testWidgets('normal zh dark dialog renders and cleans cache cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var cleaned = false;

    await tester.pumpWidget(
      _wrapDialogApp(
        locale: BheLocale.zh,
        theme: appTheme(Brightness.dark),
        dialog: ProjectInfoDialog(
          projectRoot: _normalDetails()['project']['root_path'].toString(),
          initialName: _normalDetails()['project']['name'].toString(),
          initialDetails: _normalDetails(),
          onLoadDetails: () async => _normalDetails(),
          onRename: (_) async => true,
          onCleanCache: () async {
            cleaned = true;
            return {
              'freed_bytes': 375390208,
              'storage': {
                ...(_normalDetails()['storage'] as Map<String, dynamic>),
                'cleanable_bytes': 0,
                'proxies': 0,
                'portrait_previews': 0,
                'previews': 0,
                'detections': 0,
                'total_bytes': 62914560,
              },
            };
          },
          onRelinkVideo: (_, _) async => _normalDetails(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _saveScreenshot(tester, '19-project-info-normal-zh-dark');

    expect(find.text('杜比视界'), findsOneWidget);
    expect(find.text('GPU 加速'), findsOneWidget);
    expect(find.text('森林公园组'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Click clean cache -> confirm -> verify inline refresh & no missing warning
    await tester.tap(find.byKey(const Key('clean-preview-cache-btn')));
    await tester.pumpAndSettle();
    expect(find.text('清理预览缓存？'), findsOneWidget);
    expect(find.byKey(const Key('clean-cache-missing-warning')), findsNothing);
    await tester.tap(find.byKey(const Key('confirm-clean-cache-btn')));
    await tester.pumpAndSettle();

    expect(cleaned, isTrue);
    expect(find.text('暂无可清理缓存'), findsOneWidget);
    final btn = tester.widget<OutlinedButton>(
      find.byKey(const Key('clean-preview-cache-btn')),
    );
    expect(btn.onPressed, isNull);
  });

  testWidgets('missing zh dark dialog warns on clean and supports relink', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? relinkedPath;

    await tester.pumpWidget(
      _wrapDialogApp(
        locale: BheLocale.zh,
        theme: appTheme(Brightness.dark),
        dialog: ProjectInfoDialog(
          projectRoot: _missingDetails()['project']['root_path'].toString(),
          initialName: _missingDetails()['project']['name'].toString(),
          initialDetails: _missingDetails(),
          onLoadDetails: () async => _missingDetails(),
          onRename: (_) async => true,
          onCleanCache: () async => {
            'freed_bytes': 144703488,
            'storage': _missingDetails()['storage'],
          },
          onPickVideoFile: () async => '/Users/mac/Moved/VID_20261119_142436.mp4',
          onRelinkVideo: (_, newPath) async {
            relinkedPath = newPath;
            return _normalDetails();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _saveScreenshot(tester, '20-project-info-missing-zh-dark');

    expect(find.text('原视频已移位'), findsOneWidget);
    expect(find.text('未记录'), findsOneWidget);
    expect(find.text('重新定位'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Confirm clean dialog shows extra missing-video warning
    await tester.tap(find.byKey(const Key('clean-preview-cache-btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('clean-cache-missing-warning')), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    // Relink updates dialog state
    await tester.tap(find.text('重新定位'));
    await tester.pumpAndSettle();
    expect(relinkedPath, '/Users/mac/Moved/VID_20261119_142436.mp4');
    expect(find.text('已重新定位原视频'), findsOneWidget);
    expect(find.text('原视频已移位'), findsNothing);
  });

  testWidgets('normal en light dialog renders with zero Chinese characters', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrapDialogApp(
        locale: BheLocale.en,
        theme: appTheme(Brightness.light),
        dialog: ProjectInfoDialog(
          projectRoot: _normalDetailsEn()['project']['root_path'].toString(),
          initialName: _normalDetailsEn()['project']['name'].toString(),
          initialDetails: _normalDetailsEn(),
          onLoadDetails: () async => _normalDetailsEn(),
          onRename: (_) async => true,
          onCleanCache: () async => {'freed_bytes': 0, 'storage': _normalDetailsEn()['storage']},
          onRelinkVideo: (_, _) async => _normalDetailsEn(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _saveScreenshot(tester, '21-project-info-normal-en-light');

    expect(find.text('Dolby Vision'), findsOneWidget);
    expect(find.text('GPU accelerated'), findsOneWidget);
    expect(find.text('Forest Park Crew'), findsOneWidget);
    _assertNoChinese(tester);
    expect(tester.takeException(), isNull);
  });
}
