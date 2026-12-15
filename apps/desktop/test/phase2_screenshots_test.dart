import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/features/export/export_screen.dart';
import 'package:desktop/features/review/review_screen.dart';
import 'package:desktop/features/review/review_shortcuts.dart';
import 'package:desktop/features/shooters/shooter_controls.dart'
    show shooterWorkspaceRoute;
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/theme/app_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _screenshotDir = String.fromEnvironment('BHE_PHASE2_SCREENSHOTS');

Future<void> _loadRealFonts() async {
  // Load a real CJK+Latin TTF font when available on macOS so screenshots render readable text.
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
  if (textFont == null) {
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root != null) {
      final roboto = File(
        '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      );
      if (roboto.existsSync()) {
        textFont = ByteData.sublistView(await roboto.readAsBytes());
      }
    }
  }
  if (textFont != null) {
    for (final family in ['Inter', 'Roboto', 'Ahem', '.SF Pro Text']) {
      await (FontLoader(family)..addFont(Future.value(textFont))).load();
    }
  }
  // Load MaterialIcons and Lucide icon fonts from the test asset bundle.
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

class _ShotTransport implements EngineTransport {
  _ShotTransport({
    required this.candidates,
    required this.players,
    required this.shooterGroups,
    required this.shooterAssignments,
  });

  final List<JsonMap> candidates;
  final List<JsonMap> players;
  final List<JsonMap> shooterGroups;
  final List<JsonMap> shooterAssignments;

  Future<void> start() async {}

  Future<void> close() async {}

  @override
  Future<JsonMap> request(
    String command,
    JsonMap payload, {
    Duration? timeout,
  }) async {
    return switch (command) {
      'list_candidates' => {'candidates': candidates},
      'list_players' => {'players': players},
      'get_statistics' => {
        'project': {'id': 'proj-shot', 'name': '周六城南球场 5v5'},
      },
      'get_latest_job' => {'job': {'id': 'job-1', 'state': 'completed'}},
      'list_shooters' => {
        'groups': shooterGroups,
        'assignments': shooterAssignments,
        'orphans': <JsonMap>[],
        'rosters': <JsonMap>[],
        'roster_id': null,
        'can_undo': false,
      },
      _ => {'ok': true},
    };
  }
}

class _StaticProjectNotifier extends ProjectNotifier {
  _StaticProjectNotifier(this._initial);
  final ProjectState _initial;

  @override
  ProjectState build() => _initial;

  @override
  Future<void> refreshStatistics({
    int? generation,
    ProjectSessionScope? scope,
  }) async {}

  @override
  Future<void> startReview(String id) async {}
}

ProjectSession _makeSession(_ShotTransport transport) {
  final session = ProjectSession(EngineSession(transport));
  session.restore(
    const ProjectSessionCheckpoint(
      projectRoot: '/tmp/phase2-shots',
      projectId: 'proj-shot',
      videoId: 'v1',
    ),
  );
  return session;
}

({
  List<JsonMap> candidates,
  List<JsonMap> players,
  List<JsonMap> groups,
  List<JsonMap> assignments,
})
_richFixture() {
  final players = <JsonMap>[
    {'id': 't1', 'name': '3分空心'},
    {'id': 't2', 'name': '底角接球'},
    {'id': 't3', 'name': '快攻'},
    {'id': 't4', 'name': '关键球'},
    {'id': 't5', 'name': '挡拆顺下'},
    {'id': 't6', 'name': '干拔跳投'},
  ];
  final candidates = <JsonMap>[
    // 疑似片段（用于审核页首屏）
    {
      'id': 'c1',
      'video_id': 'v1',
      'event_time_ms': 23000,
      'default_start_ms': 16000,
      'default_end_ms': 24000,
      'tier': 'suspect',
      'tier_source': 'algorithm',
      'tier_reason': 'weak_net_motion',
      'review_status': 'pending',
      'selection_status': 'pending',
      'shot_points': 3,
      'tags': [players[0], players[1], players[2], players[3], players[4], players[5]],
      'players': [players[0], players[1], players[2], players[3], players[4], players[5]],
      'player_id': 't1',
      'player_name': '3分空心',
      'evidence_json': jsonEncode({
        'net_motion': 0.18,
        'rim_check': {'status': 'unsure', 'reason': 'no_crossing'},
      }),
    },
    {
      'id': 'c2',
      'video_id': 'v1',
      'event_time_ms': 27000,
      'default_start_ms': 20000,
      'default_end_ms': 28000,
      'tier': 'suspect',
      'tier_source': 'algorithm',
      'review_status': 'pending',
      'selection_status': 'pending',
      'shot_points': null, // 默认 2 分不贴标
      'tags': [players[2]],
      'players': [players[2]],
      'player_id': 't3',
      'player_name': '快攻',
    },
    {
      'id': 'c3',
      'video_id': 'v1',
      'event_time_ms': 31000,
      'default_start_ms': 24000,
      'default_end_ms': 32000,
      'tier': 'suspect',
      'tier_source': 'algorithm',
      'review_status': 'pending',
      'selection_status': 'pending',
      'shot_points': 1,
      'tags': <JsonMap>[],
      'players': <JsonMap>[],
    },
    // 进球片段（用于统计与投篮人页）
    for (var i = 0; i < 6; i++)
      {
        'id': 'made-s1-$i',
        'video_id': 'v1',
        'event_time_ms': (60 + i * 180) * 1000,
        'default_start_ms': (55 + i * 180) * 1000,
        'default_end_ms': (63 + i * 180) * 1000,
        'tier': 'must',
        'tier_source': 'user',
        'review_status': 'goal',
        'selection_status': 'included',
        'shot_points': i < 2 ? 3 : (i < 4 ? 1 : null),
        'tags': [players[i % 3]],
        'players': [players[i % 3]],
      },
    for (var i = 0; i < 4; i++)
      {
        'id': 'miss-s1-$i',
        'video_id': 'v1',
        'event_time_ms': (90 + i * 200) * 1000,
        'default_start_ms': (85 + i * 200) * 1000,
        'default_end_ms': (93 + i * 200) * 1000,
        'tier': 'excluded',
        'tier_source': i < 2 ? 'user' : 'algorithm',
        'review_status': 'excluded',
        'review_reason': i < 2 ? null : 'auto_rim_check',
        'selection_status': 'excluded',
        'shot_points': i == 0 ? 3 : null,
        'tags': [players[0]],
        'players': [players[0]],
      },
    for (var i = 0; i < 5; i++)
      {
        'id': 'made-s2-$i',
        'video_id': 'v1',
        'event_time_ms': (700 + i * 210) * 1000,
        'default_start_ms': (695 + i * 210) * 1000,
        'default_end_ms': (703 + i * 210) * 1000,
        'tier': 'must',
        'tier_source': 'user',
        'review_status': 'goal',
        'selection_status': 'included',
        'shot_points': i < 2 ? 3 : (i == 2 ? 1 : null),
        'tags': [players[1], players[2]],
        'players': [players[1], players[2]],
      },
    for (var i = 0; i < 4; i++)
      {
        'id': 'miss-s2-$i',
        'video_id': 'v1',
        'event_time_ms': (750 + i * 220) * 1000,
        'default_start_ms': (745 + i * 220) * 1000,
        'default_end_ms': (753 + i * 220) * 1000,
        'tier': 'excluded',
        'tier_source': 'user',
        'review_status': 'excluded',
        'selection_status': 'excluded',
        'shot_points': i == 0 ? 3 : (i == 1 ? 1 : null),
        'tags': [players[1]],
        'players': [players[1]],
      },
    // 未归属命中 + 打铁
    {
      'id': 'made-unassigned',
      'video_id': 'v1',
      'event_time_ms': 1500000,
      'default_start_ms': 1495000,
      'default_end_ms': 1503000,
      'tier': 'must',
      'tier_source': 'user',
      'review_status': 'goal',
      'selection_status': 'included',
      'shot_points': null,
      'tags': <JsonMap>[],
      'players': <JsonMap>[],
    },
    {
      'id': 'miss-unassigned',
      'video_id': 'v1',
      'event_time_ms': 1560000,
      'default_start_ms': 1555000,
      'default_end_ms': 1563000,
      'tier': 'excluded',
      'tier_source': 'algorithm',
      'review_status': 'excluded',
      'review_reason': 'auto_rim_check',
      'selection_status': 'excluded',
      'shot_points': null,
      'tags': <JsonMap>[],
      'players': <JsonMap>[],
    },
    // 自动未近筐（不计入分母）
    {
      'id': 'nnr-1',
      'video_id': 'v1',
      'event_time_ms': 1620000,
      'default_start_ms': 1615000,
      'default_end_ms': 1623000,
      'tier': 'excluded',
      'tier_source': 'algorithm',
      'tier_reason': 'never_near_rim',
      'review_status': 'pending',
      'selection_status': 'excluded',
    },
    // 手动标为非投篮（移出主队列与统计，可恢复）
    {
      'id': 'nonshot-1',
      'video_id': 'v1',
      'event_time_ms': 42000,
      'default_start_ms': 38000,
      'default_end_ms': 45000,
      'tier': 'suspect',
      'tier_source': 'algorithm',
      'review_status': 'pending',
      'selection_status': 'pending',
      'is_non_shot': true,
      'non_shot_at': '2026-12-14T11:30:00Z',
      'shot_points': 3,
      'note': '发底线球传球误检',
    },
    {
      'id': 'nonshot-2',
      'video_id': 'v1',
      'event_time_ms': 86000,
      'default_start_ms': 82000,
      'default_end_ms': 89000,
      'tier': 'excluded',
      'tier_source': 'user',
      'review_status': 'excluded',
      'selection_status': 'excluded',
      'is_non_shot': true,
      'non_shot_at': '2026-12-14T11:32:00Z',
    },
  ];
  final groups = <JsonMap>[
    {
      'id': 's1',
      'name': '7号陈宇',
      'candidate_ids': ['c1', for (var i = 0; i < 6; i++) 'made-s1-$i'],
    },
    {
      'id': 's2',
      'name': '23号林枫',
      'candidate_ids': [for (var i = 0; i < 5; i++) 'made-s2-$i'],
    },
  ];
  final assignments = <JsonMap>[
    {'candidate_id': 'c1', 'shooter_id': 's1', 'source': 'manual', 'eligible': true},
    {'candidate_id': 'c2', 'shooter_id': null, 'source': 'unknown', 'eligible': true},
    {'candidate_id': 'c3', 'shooter_id': null, 'source': 'unknown', 'eligible': true},
    for (var i = 0; i < 6; i++)
      {'candidate_id': 'made-s1-$i', 'shooter_id': 's1', 'source': 'manual', 'eligible': true},
    for (var i = 0; i < 4; i++)
      {'candidate_id': 'miss-s1-$i', 'shooter_id': 's1', 'source': 'manual', 'eligible': false},
    for (var i = 0; i < 5; i++)
      {'candidate_id': 'made-s2-$i', 'shooter_id': 's2', 'source': 'manual', 'eligible': true},
    for (var i = 0; i < 4; i++)
      {'candidate_id': 'miss-s2-$i', 'shooter_id': 's2', 'source': 'manual', 'eligible': false},
  ];
  return (
    candidates: candidates,
    players: players,
    groups: groups,
    assignments: assignments,
  );
}

void main() {
  setUpAll(_loadRealFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
      'courtside.sidebar_extended': false,
      'shooter_workspace_guide_seen_v1': true,
    });
  });

  Future<void> pumpReviewShot(
    WidgetTester tester, {
    required Size size,
    required Brightness brightness,
    required Locale locale,
    required String filename,
    bool openNonShotView = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final data = _richFixture();
    final transport = _ShotTransport(
      candidates: data.candidates,
      players: data.players,
      shooterGroups: data.groups,
      shooterAssignments: data.assignments,
    );
    final session = _makeSession(transport);
    final notifier = _StaticProjectNotifier(
      ProjectState(
        video: const {'id': 'v1', 'duration_ms': 2400000, 'source_exists': false},
        videos: const [
          {'id': 'v1', 'duration_ms': 2400000, 'source_exists': false},
        ],
        job: const {'state': 'completed'},
        statistics: const {
          'project': {'id': 'proj-shot', 'name': '周六城南球场 5v5'},
        },
        players: data.players,
        candidates: data.candidates,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectSessionProvider.overrideWithValue(session),
          projectProvider.overrideWith(() => notifier),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(brightness).copyWith(platform: TargetPlatform.macOS),
          locale: locale,
          supportedLocales: BheLocalizations.supportedLocales,
          localizationsDelegates: BheLocalizations.localizationsDelegates,
          home: const Scaffold(body: ReviewScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    if (openNonShotView) {
      await tester.tap(find.byKey(const ValueKey('review-status-non_shot')));
      await tester.pumpAndSettle();
    }

    expect(tester.takeException(), isNull);
    await _saveScreenshot(tester, filename);
  }

  testWidgets('screenshot: review 1440x900 dark zh', (tester) async {
    await pumpReviewShot(
      tester,
      size: const Size(1440, 900),
      brightness: Brightness.dark,
      locale: const Locale('zh'),
      filename: '01-review-1440x900-dark-zh',
    );
  });

  testWidgets('screenshot: review 1440x900 light zh', (tester) async {
    await pumpReviewShot(
      tester,
      size: const Size(1440, 900),
      brightness: Brightness.light,
      locale: const Locale('zh'),
      filename: '02-review-1440x900-light-zh',
    );
  });

  testWidgets('screenshot: review 1180x720 dark zh', (tester) async {
    await pumpReviewShot(
      tester,
      size: const Size(1180, 720),
      brightness: Brightness.dark,
      locale: const Locale('zh'),
      filename: '03-review-1180x720-dark-zh',
    );
  });

  testWidgets('screenshot: review 1180x720 light en', (tester) async {
    await pumpReviewShot(
      tester,
      size: const Size(1180, 720),
      brightness: Brightness.light,
      locale: const Locale('en'),
      filename: '04-review-1180x720-light-en',
    );
  });

  testWidgets('screenshot: non-shot recovery view 1440x900 dark zh', (
    tester,
  ) async {
    await pumpReviewShot(
      tester,
      size: const Size(1440, 900),
      brightness: Brightness.dark,
      locale: const Locale('zh'),
      filename: '05-review-non-shot-restore-1440x900-dark-zh',
      openNonShotView: true,
    );
  });

  testWidgets('screenshot: export stats by shooter (dark zh) and by tag (light en)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final data = _richFixture();
    final transport = _ShotTransport(
      candidates: data.candidates,
      players: data.players,
      shooterGroups: data.groups,
      shooterAssignments: data.assignments,
    );
    final session = _makeSession(transport);
    final notifier = _StaticProjectNotifier(
      ProjectState(
        video: const {'id': 'v1', 'duration_ms': 2400000, 'source_exists': false},
        job: const {'state': 'completed'},
        statistics: const {
          'project': {'id': 'proj-shot', 'name': '周六城南球场 5v5'},
        },
        players: data.players,
        candidates: data.candidates,
      ),
    );
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: ExportScreen()),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('screenshot-root'),
        child: ProviderScope(
          overrides: [
            projectSessionProvider.overrideWithValue(session),
            projectProvider.overrideWith(() => notifier),
          ],
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            routerConfig: router,
            theme: appTheme(Brightness.dark),
            locale: const Locale('zh'),
            supportedLocales: BheLocalizations.supportedLocales,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // 13: 导出集锦 Tab + 展开「画面」下拉
    await tester.tap(find.byKey(const Key('export-setting-framing')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('export-menu-framing')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _saveScreenshot(tester, '13-export-tabs-clips-dropdown-open-dark-zh');
    await tester.tap(find.byKey(const Key('export-setting-framing')));
    await tester.pumpAndSettle();

    // 13b: 导出集锦 Tab + 展开「进球效果」下拉（3 项 + (i) 图标 + 3 张触发卡）
    await tester.tap(find.byKey(const Key('export-setting-effect')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('export-menu-effect')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _saveScreenshot(tester, '13b-export-effect-dropdown-open-dark-zh');
    await tester.tap(find.byKey(const Key('export-setting-effect')));
    await tester.pumpAndSettle();

    // 切到「比赛数据」Tab 截图 06 & 14
    await tester.tap(find.byKey(const Key('export-tab-stats')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('export-game-stats')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _saveScreenshot(tester, '06-export-stats-shooter-1440x900-dark-zh');
    await _saveScreenshot(tester, '14-export-tabs-stats-dark-zh');

    // Light English + By Tag view
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('screenshot-root'),
        child: ProviderScope(
          overrides: [
            projectSessionProvider.overrideWithValue(session),
            projectProvider.overrideWith(() => notifier),
          ],
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            routerConfig: router,
            theme: appTheme(Brightness.light),
            locale: const Locale('en'),
            supportedLocales: BheLocalizations.supportedLocales,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('export-tab-stats')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('stats-group-by-tag')));
    await tester.tap(find.byKey(const Key('stats-group-by-tag')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('export-game-stats')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _saveScreenshot(tester, '07-export-stats-tag-1440x900-light-en');
  });

  testWidgets('screenshot: shooter workspace 1440x900 dark zh', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final data = _richFixture();
    final transport = _ShotTransport(
      candidates: data.candidates,
      players: data.players,
      shooterGroups: data.groups,
      shooterAssignments: data.assignments,
    );
    final session = _makeSession(transport);
    final notifier = _StaticProjectNotifier(
      ProjectState(
        video: const {'id': 'v1', 'duration_ms': 2400000, 'source_exists': false},
        videos: const [
          {'id': 'v1', 'duration_ms': 2400000, 'source_exists': false},
        ],
        job: const {'state': 'completed'},
        statistics: const {
          'project': {'id': 'proj-shot', 'name': '周六城南球场 5v5'},
        },
        players: data.players,
        candidates: data.candidates,
      ),
    );
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: ReviewScreen()),
        ),
        shooterWorkspaceRoute(),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectSessionProvider.overrideWithValue(session),
          projectProvider.overrideWith(() => notifier),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          routerConfig: router,
          theme: appTheme(Brightness.dark),
          locale: const Locale('zh'),
          supportedLocales: BheLocalizations.supportedLocales,
          localizationsDelegates: BheLocalizations.localizationsDelegates,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shooter-show-groups')));
    await tester.pumpAndSettle();
    // Pick 2 clips so footer with 非投篮 (Del / ⇧X) is visible
    await tester.tap(find.byKey(const Key('shooter-pick-c2')));
    await tester.tap(find.byKey(const Key('shooter-pick-c3')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _saveScreenshot(tester, '08-shooter-workspace-1440x900-dark-zh');
  });

  testWidgets('screenshot: shortcuts modal dark zh', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('screenshot-root'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(Brightness.dark).copyWith(
            platform: TargetPlatform.macOS,
          ),
          locale: const Locale('zh'),
          supportedLocales: BheLocalizations.supportedLocales,
          localizationsDelegates: BheLocalizations.localizationsDelegates,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  key: const Key('open-shortcuts'),
                  onPressed: () => showReviewShortcutsDialog(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-shortcuts')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shortcuts-dialog')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _saveScreenshot(tester, '09-shortcuts-modal-1440x900-dark-zh');
  });

  testWidgets('screenshot: shortcuts modal light en 1180x720', (tester) async {
    tester.view.physicalSize = const Size(1180, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('screenshot-root'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(Brightness.light).copyWith(
            platform: TargetPlatform.windows,
          ),
          locale: const Locale('en'),
          supportedLocales: BheLocalizations.supportedLocales,
          localizationsDelegates: BheLocalizations.localizationsDelegates,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  key: const Key('open-shortcuts'),
                  onPressed: () => showReviewShortcutsDialog(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-shortcuts')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shortcuts-dialog')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _saveScreenshot(tester, '10-shortcuts-modal-1180x720-light-en');
  });

  Future<void> pumpLargeSampleMoreFiltersShot(
    WidgetTester tester, {
    required Size size,
    required Brightness brightness,
    required Locale locale,
    required String filename,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // 708 valid candidates (190 must, 0 suspect, 518 excluded) + 12 non-shot,
    // 0 tags, rim_check made=237 & unsure=173, across 2 segments (354 / 354).
    final candidates = <JsonMap>[];
    for (var i = 0; i < 708; i++) {
      final isMust = i < 190;
      final vid = i < 354 ? 'vid-1' : 'vid-2';
      final seg = i < 354 ? 1 : 2;
      String? rimStatus;
      if (i < 237) {
        rimStatus = 'made';
      } else if (i < 237 + 173) {
        rimStatus = 'unsure';
      }
      candidates.add({
        'id': 'big-$i',
        'video_id': vid,
        'segment': seg,
        'event_time_ms': 15000 + i * 3000,
        'default_start_ms': 11000 + i * 3000,
        'default_end_ms': 18000 + i * 3000,
        'tier': isMust ? 'must' : 'excluded',
        'tier_source': 'algorithm',
        'review_status': isMust ? 'goal' : 'excluded',
        'shot_points': i == 0 ? 3 : null,
        'tags': const <JsonMap>[],
        if (rimStatus != null)
          'evidence_json': jsonEncode({
            'rim_check': {
              'status': rimStatus,
              'reason': rimStatus == 'made' ? 'trajectory_cross' : 'net_still',
            },
          }),
      });
    }
    for (var i = 0; i < 12; i++) {
      candidates.add({
        'id': 'big-ns-$i',
        'video_id': 'vid-1',
        'segment': 1,
        'event_time_ms': 2500000 + i * 5000,
        'default_start_ms': 2496000 + i * 5000,
        'default_end_ms': 2503000 + i * 5000,
        'tier': 'excluded',
        'tier_source': 'user',
        'review_status': 'non_shot',
        'is_non_shot': true,
        'tags': const <JsonMap>[],
      });
    }

    final transport = _ShotTransport(
      candidates: candidates,
      players: const [],
      shooterGroups: const [],
      shooterAssignments: const [],
    );
    final session = _makeSession(transport);
    final notifier = _StaticProjectNotifier(
      ProjectState(
        video: const {
          'id': 'vid-1',
          'duration_ms': 3600000,
          'source_exists': false,
        },
        videos: const [
          {'id': 'vid-1', 'duration_ms': 1800000, 'source_exists': false},
          {'id': 'vid-2', 'duration_ms': 1800000, 'source_exists': false},
        ],
        job: const {'state': 'completed'},
        statistics: const {
          'project': {'id': 'proj-708', 'name': '全场 708 样本核对'},
        },
        players: const [],
        candidates: candidates,
      ),
    );

    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('screenshot-root'),
        child: ProviderScope(
          overrides: [
            projectSessionProvider.overrideWithValue(session),
            projectProvider.overrideWith(() => notifier),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: appTheme(brightness).copyWith(platform: TargetPlatform.macOS),
            locale: locale,
            supportedLocales: BheLocalizations.supportedLocales,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            home: const Scaffold(body: ReviewScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('review-status-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-tag-more')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('review-rim-filter')), findsOneWidget);
    expect(find.byKey(const Key('review-segment-filter')), findsOneWidget);
    expect(find.text('标签 +0'), findsNothing);
    expect(tester.takeException(), isNull);
    await _saveScreenshot(tester, filename);
  }

  testWidgets('screenshot: 5 tabs + more filters open 708 dark zh 1440x900', (
    tester,
  ) async {
    await pumpLargeSampleMoreFiltersShot(
      tester,
      size: const Size(1440, 900),
      brightness: Brightness.dark,
      locale: const Locale('zh'),
      filename: '11-review-5tabs-more-filters-open-708-dark-zh',
    );
  });

  testWidgets('screenshot: 5 tabs + more filters open 708 light en 1180x720', (
    tester,
  ) async {
    await pumpLargeSampleMoreFiltersShot(
      tester,
      size: const Size(1180, 720),
      brightness: Brightness.light,
      locale: const Locale('en'),
      filename: '12-review-5tabs-more-filters-open-1180-light-en',
    );
  });

  testWidgets(
    'screenshot: review empty tab locked height + row full-card hover',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final data = _richFixture();
      // 16: Hover candidate row #2 in dark zh
      final transport = _ShotTransport(
        candidates: data.candidates,
        players: data.players,
        shooterGroups: data.groups,
        shooterAssignments: data.assignments,
      );
      final session = _makeSession(transport);
      final notifier = _StaticProjectNotifier(
        ProjectState(
          video: const {
            'id': 'v1',
            'duration_ms': 2400000,
            'source_exists': false,
          },
          videos: const [
            {'id': 'v1', 'duration_ms': 2400000, 'source_exists': false},
          ],
          job: const {'state': 'completed'},
          statistics: const {
            'project': {'id': 'proj-shot', 'name': '周六城南球场 5v5'},
          },
          players: data.players,
          candidates: data.candidates,
        ),
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('screenshot-root'),
          child: ProviderScope(
            overrides: [
              projectSessionProvider.overrideWithValue(session),
              projectProvider.overrideWith(() => notifier),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: appTheme(Brightness.dark).copyWith(
                platform: TargetPlatform.macOS,
              ),
              locale: const Locale('zh'),
              supportedLocales: BheLocalizations.supportedLocales,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              home: const Scaffold(body: ReviewScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final row2 = find.byKey(const ValueKey('candidate-row-c2'));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();
      await mouse.moveTo(tester.getCenter(row2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _saveScreenshot(tester, '16-review-row-hover-fullcard-dark-zh');
      await mouse.removePointer();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'screenshot: review empty tab locked height 1440x900 dark zh',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final data = _richFixture();
      // 15: Empty suspect tab (suspect=0) keeps locked inspector height
      final noSuspectCandidates = data.candidates
          .where((c) => c['tier'] == 'must' || c['tier'] == 'excluded')
          .toList();
      final emptyTransport = _ShotTransport(
        candidates: noSuspectCandidates,
        players: data.players,
        shooterGroups: data.groups,
        shooterAssignments: data.assignments,
      );
      final emptySession = _makeSession(emptyTransport);
      final emptyNotifier = _StaticProjectNotifier(
        ProjectState(
          video: const {
            'id': 'v1',
            'duration_ms': 2400000,
            'source_exists': false,
          },
          videos: const [
            {'id': 'v1', 'duration_ms': 2400000, 'source_exists': false},
          ],
          job: const {'state': 'completed'},
          statistics: const {
            'project': {'id': 'proj-shot-empty', 'name': '周六城南球场 5v5'},
          },
          players: data.players,
          candidates: noSuspectCandidates,
        ),
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('screenshot-root'),
          child: ProviderScope(
            overrides: [
              projectSessionProvider.overrideWithValue(emptySession),
              projectProvider.overrideWith(() => emptyNotifier),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: appTheme(Brightness.dark).copyWith(
                platform: TargetPlatform.macOS,
              ),
              locale: const Locale('zh'),
              supportedLocales: BheLocalizations.supportedLocales,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              home: const Scaffold(
                body: ReviewScreen(key: ValueKey('review-empty-shot')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('review-status-suspect')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('candidate-inspector-empty')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _saveScreenshot(tester, '15-review-empty-tab-locked-height-dark-zh');
    },
  );

  testWidgets(
    'screenshot: export stats highlights unassigned misses (190/518 dark zh)',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      // 17: Realistic 190 made / 518 unassigned missed game in dark zh
      final shooterDefs = <(String, String, int)>[
        ('s1', '7号陈宇', 46),
        ('s2', '11号周航', 38),
        ('s3', '3号林峰', 32),
        ('s4', '23号王鹏', 28),
        ('s5', '8号赵强', 24),
        ('s6', '15号孙凯', 22),
      ];
      final candidates17 = <Map<String, dynamic>>[];
      final assignments17 = <Map<String, dynamic>>[];
      final groupClips17 = <String, List<String>>{
        for (final s in shooterDefs) s.$1: <String>[],
      };

      // Build 518 unassigned misses spread across 0–100 min (leaving a 72:10–75:40 streak window clean!)
      var missIdx = 0;
      for (var i = 0; i < 518; i++) {
        final minute = (i * 100) ~/ 518;
        final sec = (i * 17) % 60;
        var eventMs = (minute * 60 + sec) * 1000;
        // Keep 72:00–76:00 clear for a clean 6-shot streak
        if (eventMs >= 4320000 && eventMs <= 4560000) {
          eventMs = 4600000 + (i % 200) * 1000;
        }
        final id = 'm-${missIdx++}';
        candidates17.add({
          'id': id,
          'video_id': 'v1',
          'event_time_ms': eventMs,
          'tier': 'excluded',
          'review_status': 'excluded',
          'tier_source': i < 180 ? 'user' : 'algorithm',
        });
        assignments17.add({
          'candidate_id': id,
          'shooter_id': null,
          'source': 'unknown',
          'eligible': false,
        });
      }

      // Build 190 made shots distributed across the 6 named shooters
      var madeIdx = 0;
      for (final (sid, _, count) in shooterDefs) {
        for (var j = 0; j < count; j++) {
          final id = 'g-${madeIdx++}';
          int eventMs;
          if (madeIdx <= 6) {
            // 6 consecutive makes between 72:10 and 75:40
            eventMs = 4330000 + (madeIdx - 1) * 42000;
          } else if (madeIdx <= 30) {
            // Concentrate 24 makes in 70–80 min hottest stretch (total 30 makes in 70–80)
            eventMs = 4210000 + (madeIdx - 7) * 4000;
          } else {
            final bucket = (madeIdx * 9) % 10;
            final minute = bucket == 7 ? 6 : bucket;
            eventMs = (minute * 10 * 60 + (madeIdx * 23) % 580) * 1000;
          }
          candidates17.add({
            'id': id,
            'video_id': 'v1',
            'event_time_ms': eventMs,
            'tier': 'must',
            'review_status': 'goal',
            'tier_source': 'algorithm',
          });
          assignments17.add({
            'candidate_id': id,
            'shooter_id': sid,
            'source': 'auto',
            'eligible': true,
          });
          groupClips17[sid]!.add(id);
        }
      }

      final transport17 = _ShotTransport(
        candidates: candidates17,
        players: const [],
        shooterGroups: [
          for (final (sid, name, _) in shooterDefs)
            {'id': sid, 'name': name, 'candidate_ids': groupClips17[sid]!},
        ],
        shooterAssignments: assignments17,
      );
      final session17 = _makeSession(transport17);
      final notifier17 = _StaticProjectNotifier(
        ProjectState(
          video: const {'id': 'v1', 'duration_ms': 6200000, 'source_exists': false},
          job: const {'state': 'completed'},
          statistics: const {
            'project': {'id': 'proj-17', 'name': '周日全场实拍 5v5'},
          },
          candidates: candidates17,
        ),
      );
      final router17 = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: ExportScreen(initialTab: 1)),
          ),
        ],
      );
      addTearDown(router17.dispose);

      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('screenshot-root'),
          child: ProviderScope(
            overrides: [
              projectSessionProvider.overrideWithValue(session17),
              projectProvider.overrideWith(() => notifier17),
            ],
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              routerConfig: router17,
              theme: appTheme(Brightness.dark),
              locale: const Locale('zh'),
              supportedLocales: BheLocalizations.supportedLocales,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('stats-shooter-miss-notice')), findsOneWidget);
      expect(find.byKey(const Key('stats-hit-rate-help')), findsOneWidget);
      expect(find.byKey(const Key('stats-highlights-card')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _saveScreenshot(
        tester,
        '17-export-stats-highlights-unassigned-miss-dark-zh',
      );
    },
  );

  testWidgets(
    'screenshot: export stats highlights partial assigned misses (light en)',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      // 18: Partial assigned misses + 3PT & FT leaders in light en
      final candidates18 = <Map<String, dynamic>>[
        // #7 Chen: 8 made (4x3PT, 4x2PT) + 4 assigned misses -> 8/12 = 66.7% (green)
        for (var i = 0; i < 4; i++)
          {
            'id': 'e-g1-$i',
            'video_id': 'v1',
            'event_time_ms': 4330000 + i * 35000, // 72:10..73:55 (4-streak start)
            'tier': 'must',
            'review_status': 'goal',
            'shot_points': 3,
          },
        for (var i = 0; i < 4; i++)
          {
            'id': 'e-g2-$i',
            'video_id': 'v1',
            'event_time_ms': 4470000 + i * 25000, // continues streak to 8 in a row
            'tier': 'must',
            'review_status': 'goal',
            'shot_points': 2,
          },
        for (var i = 0; i < 4; i++)
          {
            'id': 'e-m1-$i',
            'video_id': 'v1',
            'event_time_ms': 600000 + i * 40000,
            'tier': 'excluded',
            'review_status': 'excluded',
            'tier_source': 'user',
          },
        // #11 Zhou: 6 made (3xFT, 3x2PT) + 4 assigned misses -> 6/10 = 60.0% (green)
        for (var i = 0; i < 3; i++)
          {
            'id': 'e-g3-$i',
            'video_id': 'v1',
            'event_time_ms': 1200000 + i * 30000,
            'tier': 'must',
            'review_status': 'goal',
            'shot_points': 1,
          },
        for (var i = 0; i < 3; i++)
          {
            'id': 'e-g4-$i',
            'video_id': 'v1',
            'event_time_ms': 1800000 + i * 30000,
            'tier': 'must',
            'review_status': 'goal',
            'shot_points': 2,
          },
        for (var i = 0; i < 4; i++)
          {
            'id': 'e-m2-$i',
            'video_id': 'v1',
            'event_time_ms': 1950000 + i * 30000,
            'tier': 'excluded',
            'review_status': 'excluded',
            'tier_source': 'user',
          },
        // #3 Lin: 5 made (all 2PT) + 0 assigned misses -> shows '5 made · 26%' & '—'
        for (var i = 0; i < 5; i++)
          {
            'id': 'e-g5-$i',
            'video_id': 'v1',
            'event_time_ms': 2500000 + i * 30000,
            'tier': 'must',
            'review_status': 'goal',
            'shot_points': 2,
          },
        // 12 unassigned misses remain
        for (var i = 0; i < 12; i++)
          {
            'id': 'e-mu-$i',
            'video_id': 'v1',
            'event_time_ms': 3100000 + i * 45000,
            'tier': 'excluded',
            'review_status': 'excluded',
            'tier_source': 'algorithm',
          },
      ];
      final assignments18 = <Map<String, dynamic>>[
        for (var i = 0; i < 4; i++)
          {'candidate_id': 'e-g1-$i', 'shooter_id': 's1', 'source': 'auto', 'eligible': true},
        for (var i = 0; i < 4; i++)
          {'candidate_id': 'e-g2-$i', 'shooter_id': 's1', 'source': 'auto', 'eligible': true},
        for (var i = 0; i < 4; i++)
          {'candidate_id': 'e-m1-$i', 'shooter_id': 's1', 'source': 'manual', 'eligible': false},
        for (var i = 0; i < 3; i++)
          {'candidate_id': 'e-g3-$i', 'shooter_id': 's2', 'source': 'auto', 'eligible': true},
        for (var i = 0; i < 3; i++)
          {'candidate_id': 'e-g4-$i', 'shooter_id': 's2', 'source': 'auto', 'eligible': true},
        for (var i = 0; i < 4; i++)
          {'candidate_id': 'e-m2-$i', 'shooter_id': 's2', 'source': 'manual', 'eligible': false},
        for (var i = 0; i < 5; i++)
          {'candidate_id': 'e-g5-$i', 'shooter_id': 's3', 'source': 'auto', 'eligible': true},
        for (var i = 0; i < 12; i++)
          {'candidate_id': 'e-mu-$i', 'shooter_id': null, 'source': 'unknown', 'eligible': false},
      ];
      final transport18 = _ShotTransport(
        candidates: candidates18,
        players: const [],
        shooterGroups: [
          {'id': 's1', 'name': '#7 Chen', 'candidate_ids': const <String>[]},
          {'id': 's2', 'name': '#11 Zhou', 'candidate_ids': const <String>[]},
          {'id': 's3', 'name': '#3 Lin', 'candidate_ids': const <String>[]},
        ],
        shooterAssignments: assignments18,
      );
      final session18 = _makeSession(transport18);
      final notifier18 = _StaticProjectNotifier(
        ProjectState(
          video: const {'id': 'v1', 'duration_ms': 4800000, 'source_exists': false},
          job: const {'state': 'completed'},
          statistics: const {
            'project': {'id': 'proj-18', 'name': 'Sunday Scrimmage 5v5'},
          },
          candidates: candidates18,
        ),
      );
      final router18 = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: ExportScreen(initialTab: 1)),
          ),
        ],
      );
      addTearDown(router18.dispose);

      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('screenshot-root'),
          child: ProviderScope(
            overrides: [
              projectSessionProvider.overrideWithValue(session18),
              projectProvider.overrideWith(() => notifier18),
            ],
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              routerConfig: router18,
              theme: appTheme(Brightness.light),
              locale: const Locale('en'),
              supportedLocales: BheLocalizations.supportedLocales,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('stats-highlight-three-leader')), findsOneWidget);
      expect(find.byKey(const Key('stats-highlight-ft-leader')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _saveScreenshot(
        tester,
        '18-export-stats-highlights-assigned-miss-light-en',
      );
    },
  );
}
