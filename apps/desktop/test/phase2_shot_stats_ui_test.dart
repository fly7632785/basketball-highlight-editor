import 'dart:convert';
import 'dart:io';

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/features/export/export_screen.dart';
import 'package:desktop/features/review/review_screen.dart';
import 'package:desktop/features/shooters/shooter_controls.dart'
    show shooterWorkspaceRoute;
import 'package:desktop/providers/export_output_picker.dart';
import 'package:desktop/providers/notice_provider.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/theme/app_colors.dart';
import 'package:desktop/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Phase2Transport implements EngineTransport {
  final List<(String, JsonMap)> calls = [];
  final List<JsonMap> candidates = [];
  final List<JsonMap> players = [];
  final List<JsonMap> shooterGroups = [];
  final List<JsonMap> shooterAssignments = [];

  Future<void> start() async {}

  Future<void> close() async {}

  @override
  Future<JsonMap> request(
    String command,
    JsonMap payload, {
    Duration? timeout,
  }) async {
    calls.add((command, Map<String, dynamic>.from(payload)));
    switch (command) {
      case 'list_candidates':
        return {'candidates': candidates.map((c) => Map<String, dynamic>.from(c)).toList()};
      case 'list_players':
        return {'players': players};
      case 'get_statistics':
        return {
          'project': {'id': 'proj-phase2', 'name': '周六城南球场 5v5'},
        };
      case 'start_review':
        return {'ok': true};
      case 'review_candidate':
        final id = payload['candidate_id']?.toString();
        final status = payload['status']?.toString() ?? 'pending';
        for (var i = 0; i < candidates.length; i++) {
          if (candidates[i]['id'] == id) {
            candidates[i] = {
              ...candidates[i],
              'review_status': status,
              'selection_status': status == 'excluded' ? 'excluded' : 'included',
              'tier': status == 'goal'
                  ? 'must'
                  : status == 'excluded'
                  ? 'excluded'
                  : 'suspect',
              'tier_source': status == 'pending' ? 'algorithm' : 'user',
              'review_reason': payload['reason'],
            };
          }
        }
        return {'ok': true};
      case 'set_candidates_non_shot':
        final ids = (payload['candidate_ids'] as List).cast<String>().toSet();
        final nonShot = payload['non_shot'] == true;
        final stamp = nonShot ? '2026-12-14T12:00:00Z' : null;
        for (var i = 0; i < candidates.length; i++) {
          if (ids.contains(candidates[i]['id'])) {
            candidates[i] = {
              ...candidates[i],
              'is_non_shot': nonShot,
              'non_shot_at': stamp,
            };
          }
        }
        return {'updated': ids.length, 'non_shot': nonShot, 'non_shot_at': stamp};
      case 'set_candidates_shot_points':
        final ids = (payload['candidate_ids'] as List).cast<String>().toSet();
        final points = payload['shot_points'] as int?;
        for (var i = 0; i < candidates.length; i++) {
          if (ids.contains(candidates[i]['id'])) {
            candidates[i] = {...candidates[i], 'shot_points': points};
          }
        }
        return {'updated': ids.length, 'shot_points': points};
      case 'get_latest_job':
        return {'job': {'id': 'job-1', 'state': 'completed'}};
      case 'list_shooters':
        return {
          'groups': shooterGroups,
          'assignments': shooterAssignments,
          'orphans': <JsonMap>[],
          'rosters': <JsonMap>[],
          'roster_id': null,
          'can_undo': false,
        };
      case 'edit_shooters':
        if (payload['op'] == 'assign') {
          final ids = (payload['candidate_ids'] as List).cast<String>();
          final sid = payload['shooter_id'] as String?;
          for (final cid in ids) {
            shooterAssignments.removeWhere((a) => a['candidate_id'] == cid);
            shooterAssignments.add({
              'candidate_id': cid,
              'shooter_id': sid,
              'source': 'manual',
              'eligible': true,
            });
          }
        }
        return {
          'groups': shooterGroups,
          'assignments': shooterAssignments,
          'orphans': <JsonMap>[],
          'rosters': <JsonMap>[],
          'roster_id': null,
          'can_undo': true,
        };
      default:
        return {};
    }
  }
}

class _SeededProjectNotifier extends ProjectNotifier {
  _SeededProjectNotifier(this._initial);
  final ProjectState _initial;
  int exportCallCount = 0;

  @override
  ProjectState build() => _initial;

  @override
  Future<void> refreshStatistics({
    int? generation,
    ProjectSessionScope? scope,
  }) async {}

  @override
  Future<void> startReview(String id) async {}

  @override
  Future<void> export(
    String mode, {
    String? outputDir,
    String? outputPath,
    String? playerScope,
    List<String>? playerIds,
    Map<String, String>? playerDisplayNames,
    List<String>? tiers,
    List<String>? tags,
    List<String>? excludeCandidateIds,
    bool? includeUnassigned,
    bool? includeNonShot,
    String effect = 'none',
    String framing = 'original',
  }) async {
    exportCallCount++;
  }
}

class _FakeCsvOutputPicker extends ExportOutputPicker {
  _FakeCsvOutputPicker(this.csvTargetPath);
  final String? csvTargetPath;
  String? lastSuggestedProject;
  bool? lastEnglish;

  @override
  Future<String?> statsCsvPath({
    required String typeLabel,
    String projectName = 'Project',
    bool english = false,
  }) async {
    lastSuggestedProject = projectName;
    lastEnglish = english;
    return csvTargetPath;
  }
}

ProjectSession _createSession(_Phase2Transport transport) {
  final session = ProjectSession(EngineSession(transport));
  session.restore(
    const ProjectSessionCheckpoint(
      projectRoot: '/tmp/phase2-project',
      projectId: 'proj-phase2',
      videoId: 'vid-1',
    ),
  );
  return session;
}

List<JsonMap> _sampleCandidates() => [
  {
    'id': 'cand-internal-secret-1',
    'video_id': 'vid-1',
    'event_time_ms': 23000,
    'default_start_ms': 16000,
    'default_end_ms': 24000,
    'tier': 'suspect',
    'tier_source': 'algorithm',
    'tier_reason': 'weak_net_motion',
    'review_status': 'pending',
    'selection_status': 'pending',
    'shot_points': 3,
    'tags': [
      {'id': 't1', 'name': '3分空心'},
      {'id': 't2', 'name': '底角接球'},
    ],
    'players': [
      {'id': 't1', 'name': '3分空心'},
      {'id': 't2', 'name': '底角接球'},
    ],
    'player_id': 't1',
    'player_name': '3分空心',
    'evidence_json': jsonEncode({
      'rim_check': {'status': 'unsure', 'reason': 'no_crossing'},
    }),
  },
  {
    'id': 'cand-internal-secret-2',
    'video_id': 'vid-1',
    'event_time_ms': 45000,
    'default_start_ms': 38000,
    'default_end_ms': 46000,
    'tier': 'suspect',
    'tier_source': 'algorithm',
    'review_status': 'pending',
    'selection_status': 'pending',
    'shot_points': null, // default 2PT -> no badge
    'tags': <JsonMap>[],
    'players': <JsonMap>[],
  },
  {
    'id': 'cand-internal-secret-3',
    'video_id': 'vid-1',
    'event_time_ms': 70000,
    'default_start_ms': 64000,
    'default_end_ms': 72000,
    'tier': 'excluded',
    'tier_source': 'user',
    'tier_reason': 'user_excluded',
    'review_status': 'excluded',
    'selection_status': 'excluded',
    'shot_points': 1,
    'tags': <JsonMap>[],
    'players': <JsonMap>[],
  },
  {
    'id': 'cand-internal-secret-4',
    'video_id': 'vid-1',
    'event_time_ms': 95000,
    'default_start_ms': 90000,
    'default_end_ms': 97000,
    'tier': 'excluded',
    'tier_source': 'algorithm',
    'tier_reason': 'never_near_rim',
    'review_status': 'pending',
    'selection_status': 'excluded',
    'tags': <JsonMap>[],
    'players': <JsonMap>[],
  },
  {
    'id': 'cand-internal-secret-5',
    'video_id': 'vid-1',
    'event_time_ms': 120000,
    'default_start_ms': 115000,
    'default_end_ms': 123000,
    'tier': 'must',
    'tier_source': 'user',
    'review_status': 'goal',
    'selection_status': 'included',
    'shot_points': null,
    'tags': [
      {'id': 't1', 'name': '3分空心'},
    ],
    'players': [
      {'id': 't1', 'name': '3分空心'},
    ],
    'player_id': 't1',
    'player_name': '3分空心',
  },
];

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
      'courtside.sidebar_extended': false,
    });
  });

  testWidgets(
    'Delete / Shift+X non-shot, Cmd/Ctrl+Backspace ignored, Cmd/Ctrl+1/3/0 points, Undo & restore view',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final transport = _Phase2Transport()
        ..candidates.addAll(_sampleCandidates())
        ..players.addAll([
          {'id': 't1', 'name': '3分空心'},
          {'id': 't2', 'name': '底角接球'},
        ])
        ..shooterGroups.addAll([
          {'id': 's1', 'name': '7号陈宇', 'candidate_ids': ['cand-internal-secret-1']},
        ])
        ..shooterAssignments.addAll([
          {
            'candidate_id': 'cand-internal-secret-1',
            'shooter_id': 's1',
            'source': 'manual',
            'eligible': true,
          },
        ]);
      final session = _createSession(transport);
      final initialState = ProjectState(
        video: const {'id': 'vid-1', 'duration_ms': 300000},
        job: const {'state': 'completed'},
        statistics: const {
          'project': {'id': 'proj-phase2', 'name': '周六城南球场 5v5'},
        },
        players: transport.players,
        candidates: transport.candidates.map((c) => Map<String, dynamic>.from(c)).toList(),
      );
      final notifier = _SeededProjectNotifier(initialState);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            projectSessionProvider.overrideWithValue(session),
            projectProvider.overrideWith(() => notifier),
          ],
          child: MaterialApp(
            theme: appTheme(Brightness.dark),
            locale: const Locale('zh'),
            supportedLocales: BheLocalizations.supportedLocales,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            home: const Scaffold(body: ReviewScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. 首次说明显示且可关闭，严禁露出 candidate ID
      expect(find.byKey(const Key('review-non-shot-hint')), findsOneWidget);
      expect(find.textContaining('cand-internal-secret'), findsNothing);
      await tester.tap(find.byKey(const Key('review-non-shot-hint-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('review-non-shot-hint')), findsNothing);

      // 2. 只有 1分 / 3分 胶囊按钮（无 2分按钮）；列表仅 3分/1分贴标，默认 2分不贴标
      expect(find.byKey(const Key('inspector-points-1')), findsOneWidget);
      expect(find.byKey(const Key('inspector-points-3')), findsOneWidget);
      expect(find.byKey(const Key('inspector-points-2')), findsNothing);
      expect(
        find.byKey(const ValueKey('candidate-points-cand-internal-secret-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('candidate-points-cand-internal-secret-2')),
        findsNothing,
      );

      // 3. Cmd+3 切换 3分 -> null（回默认 2 分），再按 Cmd+1 -> 1 分，按 Cmd+0 -> null
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.digit3);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.digit3);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(
        transport.calls.last.$1,
        'set_candidates_shot_points',
      );
      expect(transport.calls.last.$2['shot_points'], isNull);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.digit1);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.digit1);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(transport.calls.last.$2['shot_points'], 1);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.digit0);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.digit0);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(transport.calls.last.$2['shot_points'], isNull);

      // 4. Cmd+Backspace 和 Ctrl+Backspace 绝不触发非投篮或未进
      final callsBeforeForbidden = transport.calls.length;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(transport.calls.length, callsBeforeForbidden);

      // 5. Delete 标为非投篮 -> 立刻从主队列移除
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pumpAndSettle();
      expect(
        transport.calls.any(
          (call) =>
              call.$1 == 'set_candidates_non_shot' &&
              call.$2['non_shot'] == true &&
              (call.$2['candidate_ids'] as List).contains('cand-internal-secret-1'),
        ),
        isTrue,
      );
      // The All filter retains the newly classified row; selection advances.
      expect(
        find.byKey(const ValueKey('candidate-row-cand-internal-secret-1')),
        findsOneWidget,
      );

      // 6. Shift+X 把下一段也标为非投篮
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyX);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyX);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(
        transport.calls.any(
          (call) =>
              call.$1 == 'set_candidates_non_shot' &&
              call.$2['non_shot'] == true &&
              (call.$2['candidate_ids'] as List).contains('cand-internal-secret-2'),
        ),
        isTrue,
      );

      // 7. Cmd+Z 一步无损撤销最近一次非投篮
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('candidate-row-cand-internal-secret-2')),
        findsOneWidget,
      );

      // 8. 顶栏 5 页签「非投篮」直接进入恢复视图并恢复（更多筛选里不再重复放非投篮）
      expect(find.byKey(const ValueKey('review-status-non_shot')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('review-status-non_shot')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('review-non-shot-banner')), findsOneWidget);
      expect(find.byKey(const Key('inspector-non-shot')), findsOneWidget);
      expect(find.byKey(const Key('inspector-keep')), findsOneWidget);

      await tester.tap(find.byKey(const Key('inspector-non-shot')));
      await tester.pumpAndSettle();
      expect(
        transport.calls.last.$1 == 'set_candidates_non_shot' ||
            transport.calls.any(
              (c) =>
                  c.$1 == 'set_candidates_non_shot' &&
                  c.$2['non_shot'] == false &&
                  (c.$2['candidate_ids'] as List).contains('cand-internal-secret-1'),
            ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Missed tab folds never_near_rim and allows A-L manual shooter assignment on Missed clips',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final transport = _Phase2Transport()
        ..candidates.addAll(_sampleCandidates())
        ..shooterGroups.addAll([
          {'id': 's1', 'name': '7号陈宇', 'candidate_ids': ['cand-internal-secret-5']},
        ])
        ..shooterAssignments.addAll([
          {
            'candidate_id': 'cand-internal-secret-5',
            'shooter_id': 's1',
            'source': 'manual',
            'eligible': true,
          },
        ]);
      final session = _createSession(transport);
      final notifier = _SeededProjectNotifier(
        ProjectState(
          video: const {'id': 'vid-1', 'duration_ms': 300000},
          job: const {'state': 'completed'},
          statistics: const {
            'project': {'id': 'proj-phase2', 'name': '周六城南球场 5v5'},
          },
          candidates: transport.candidates.map((c) => Map<String, dynamic>.from(c)).toList(),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            projectSessionProvider.overrideWithValue(session),
            projectProvider.overrideWith(() => notifier),
          ],
          child: MaterialApp(
            theme: appTheme(Brightness.dark),
            locale: const Locale('zh'),
            supportedLocales: BheLocalizations.supportedLocales,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            home: const Scaffold(body: ReviewScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 切到「未进」页签：never_near_rim 默认折叠，只显示真实打铁 cand-3
      await tester.tap(find.byKey(const ValueKey('review-status-excluded')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('candidate-row-cand-internal-secret-3')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('candidate-row-cand-internal-secret-4')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('review-never-near-rim-group')),
        findsOneWidget,
      );

      // 对未进片段按 A 手动归属投篮人 s1
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pumpAndSettle();
      expect(
        transport.calls.any(
          (call) =>
              call.$1 == 'edit_shooters' &&
              call.$2['op'] == 'assign' &&
              (call.$2['candidate_ids'] as List).contains('cand-internal-secret-3') &&
              call.$2['shooter_id'] == 's1',
        ),
        isTrue,
      );

      // 展开未近筐分组可见 cand-4
      await tester.tap(find.byKey(const Key('review-never-near-rim-group')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('candidate-row-cand-internal-secret-4')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Export GameStats renders 3-column splits, shooter/tag switch, 0-attempt dash, and atomic UTF-8 BOM CSV without deducting export quota',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final tmpDir = Directory.systemTemp.createTempSync('bhe-phase2-csv-');
      addTearDown(() => tmpDir.deleteSync(recursive: true));
      final csvPath = '${tmpDir.path}/game_stats.csv';
      final picker = _FakeCsvOutputPicker(csvPath);

      final transport = _Phase2Transport()
        ..candidates.addAll([
          {
            'id': 'c1',
            'tier': 'must',
            'tier_source': 'user',
            'event_time_ms': 60000,
            'default_start_ms': 55000,
            'default_end_ms': 63000,
            'shot_points': 3,
            'tags': [{'id': 't1', 'name': '3分空心'}],
            'players': [{'id': 't1', 'name': '3分空心'}],
          },
          {
            'id': 'c2',
            'tier': 'must',
            'tier_source': 'user',
            'event_time_ms': 120000,
            'default_start_ms': 115000,
            'default_end_ms': 123000,
            'shot_points': 1,
            'tags': [{'id': 't1', 'name': '3分空心'}],
            'players': [{'id': 't1', 'name': '3分空心'}],
          },
          {
            'id': 'c3',
            'tier': 'excluded',
            'tier_source': 'user',
            'event_time_ms': 180000,
            'default_start_ms': 175000,
            'default_end_ms': 183000,
            'shot_points': null, // default 2PT
            'tags': <JsonMap>[],
            'players': <JsonMap>[],
          },
          {
            'id': 'c4',
            'tier': 'suspect',
            'tier_source': 'algorithm',
            'event_time_ms': 240000,
          },
          {
            'id': 'c5',
            'tier': 'excluded',
            'tier_source': 'algorithm',
            'tier_reason': 'never_near_rim',
            'event_time_ms': 300000,
          },
          {
            'id': 'c6',
            'tier': 'must',
            'tier_source': 'user',
            'is_non_shot': true,
            'non_shot_at': '2026-12-14T12:00:00Z',
            'event_time_ms': 360000,
          },
        ])
        ..players.addAll([
          {'id': 't1', 'name': '3分空心'},
        ])
        ..shooterGroups.addAll([
          {'id': 's1', 'name': '7号陈宇', 'candidate_ids': ['c1', 'c2']},
        ])
        ..shooterAssignments.addAll([
          {'candidate_id': 'c1', 'shooter_id': 's1', 'source': 'manual'},
          {'candidate_id': 'c2', 'shooter_id': 's1', 'source': 'manual'},
          {'candidate_id': 'c3', 'shooter_id': 's1', 'source': 'manual'},
        ]);

      final session = _createSession(transport);
      final notifier = _SeededProjectNotifier(
        ProjectState(
          video: const {'id': 'vid-1', 'duration_ms': 900000},
          job: const {'state': 'completed'},
          statistics: const {
            'project': {'id': 'proj-phase2', 'name': '周六城南球场 5v5'},
          },
          players: transport.players,
          candidates: transport.candidates,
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

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            projectSessionProvider.overrideWithValue(session),
            projectProvider.overrideWith(() => notifier),
            exportOutputPickerProvider.overrideWithValue(picker),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return MaterialApp.router(
                routerConfig: router,
                theme: appTheme(Brightness.dark),
                locale: const Locale('zh'),
                supportedLocales: BheLocalizations.supportedLocales,
                localizationsDelegates: BheLocalizations.localizationsDelegates,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 默认停在「导出集锦」Tab，可点击顶栏「比赛数据」切换到统计页
      expect(find.byKey(const Key('export-tab-clips')), findsOneWidget);
      expect(find.byKey(const Key('export-tab-stats')), findsOneWidget);
      expect(find.byKey(const Key('export-game-stats')), findsNothing);
      await tester.tap(find.byKey(const Key('export-tab-stats')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('export-game-stats')), findsOneWidget);

      // 总得分 = 3 + 1 = 4 分；总命中率 = 2 / 3 = 66.7%；运动战 FG% = 1 / 2 = 50.0%
      expect(
        tester.widget<Text>(find.byKey(const Key('stats-total-points-value'))).data,
        '4',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('stats-overall-hit-rate'))).data,
        '66.7%',
      );
      expect(find.textContaining('两分+三分 50.0%'), findsOneWidget);
      // 固定三栏
      expect(find.text('罚球 (1分)'), findsOneWidget);
      expect(find.text('两分 (默认)'), findsOneWidget);
      expect(find.text('三分 (3分)'), findsOneWidget);
      // 分段切换：默认按投篮人，可切换到按标签
      expect(find.byKey(const Key('stats-group-switch')), findsOneWidget);
      expect(find.byKey(const Key('stats-table-shooter')), findsOneWidget);
      // >=60% 命中率标绿
      final rateText = tester.widget<Text>(
        find
            .descendant(
              of: find.byKey(const Key('stats-table-shooter')),
              matching: find.text('66.7%'),
            )
            .first,
      );
      expect(rateText.style?.color, darkAppColors.goal);

      await tester.ensureVisible(find.byKey(const Key('stats-group-by-tag')));
      await tester.tap(find.byKey(const Key('stats-group-by-tag')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('stats-table-tag')), findsOneWidget);
      expect(find.textContaining('各行不相加汇总'), findsOneWidget);

      // 底部口径说明
      expect(find.textContaining('1 段疑似还没看，暂不算命中率'), findsOneWidget);
      expect(find.textContaining('未计入 2 段非投篮（手动 1 · 球没到筐 1）'), findsOneWidget);

      // 导出 CSV：原子写入 UTF-8 BOM 四区块且不调用视频导出
      await tester.ensureVisible(find.byKey(const Key('export-stats-csv')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('export-stats-csv')));
      for (var i = 0; i < 10 && !File(csvPath).existsSync(); i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
      }
      await tester.pumpAndSettle();

      expect(picker.lastSuggestedProject, '周六城南球场 5v5');
      expect(picker.lastEnglish, isFalse);
      final file = File(csvPath);
      expect(
        file.existsSync(),
        isTrue,
        reason:
            'notices=${container.read(noticeProvider).map((n) => '${n.id}:${n.title}').toList()} dir=${tmpDir.listSync()}',
      );
      final bytes = file.readAsBytesSync();
      expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      final csv = utf8.decode(bytes.sublist(3));
      expect(csv, contains('[整场汇总]'));
      expect(csv, contains('[按投篮人统计]'));
      expect(csv, contains('[按标签统计]'));
      expect(csv, contains('[逐段投篮明细]'));
      expect(csv, contains('7号陈宇'));
      expect(notifier.exportCallCount, 0);
      expect(
        container.read(noticeProvider).any((n) => n.id == 'export-stats-csv-done'),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Export GameStats renders dash for 0 attempts and hides empty table', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final transport = _Phase2Transport()
      ..candidates.addAll([
        {'id': 's1', 'tier': 'suspect', 'event_time_ms': 10000},
      ]);
    final session = _createSession(transport);
    final notifier = _SeededProjectNotifier(
      ProjectState(
        video: const {'id': 'vid-1', 'duration_ms': 60000},
        job: const {'state': 'completed'},
        statistics: const {
          'project': {'id': 'proj-empty', 'name': 'Empty Game'},
        },
        candidates: transport.candidates,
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
      ProviderScope(
        overrides: [
          projectSessionProvider.overrideWithValue(session),
          projectProvider.overrideWith(() => notifier),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: appTheme(Brightness.light),
          locale: const Locale('en'),
          supportedLocales: BheLocalizations.supportedLocales,
          localizationsDelegates: BheLocalizations.localizationsDelegates,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('export-tab-stats')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('stats-overall-hit-rate'))).data,
      '—',
    );
    expect(find.byKey(const Key('stats-group-switch')), findsNothing);
    expect(find.byKey(const Key('stats-table-shooter')), findsNothing);
    expect(find.byKey(const Key('stats-table-tag')), findsNothing);
    // 英文模式零中文硬编码
    final cjk = RegExp(r'[\u4e00-\u9fff]');
    final leaked = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const Key('export-game-stats')),
            matching: find.byType(Text),
          ),
        )
        .map((t) => t.data ?? '')
        .where(cjk.hasMatch)
        .toList();
    expect(leaked, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'ShooterWorkspace shows 1pt/3pt badges only, single-line Del/Shift+X hint, and non-shot action + undo',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        onboardingStepsPrefsKey: allOnboardingStepIds,
        'courtside.sidebar_extended': false,
        'shooter_workspace_guide_seen_v1': true,
      });

      final transport = _Phase2Transport()
        ..candidates.addAll([
          {
            'id': 'clip-3pt',
            'video_id': 'vid-1',
            'event_time_ms': 9000,
            'default_start_ms': 5000,
            'default_end_ms': 11000,
            'tier': 'must',
            'review_status': 'goal',
            'shot_points': 3,
          },
          {
            'id': 'clip-2pt',
            'video_id': 'vid-1',
            'event_time_ms': 14000,
            'default_start_ms': 10000,
            'default_end_ms': 16000,
            'tier': 'must',
            'review_status': 'goal',
            'shot_points': null,
          },
          {
            'id': 'clip-1pt',
            'video_id': 'vid-1',
            'event_time_ms': 21000,
            'default_start_ms': 17000,
            'default_end_ms': 23000,
            'tier': 'must',
            'review_status': 'goal',
            'shot_points': 1,
          },
        ])
        ..shooterGroups.addAll([
          {'id': 's1', 'name': '7号陈宇', 'candidate_ids': <String>[]},
        ])
        ..shooterAssignments.addAll([
          {'candidate_id': 'clip-3pt', 'shooter_id': null, 'source': 'unknown', 'eligible': true},
          {'candidate_id': 'clip-2pt', 'shooter_id': null, 'source': 'unknown', 'eligible': true},
          {'candidate_id': 'clip-1pt', 'shooter_id': null, 'source': 'unknown', 'eligible': true},
        ]);
      final session = _createSession(transport);
      final notifier = _SeededProjectNotifier(
        ProjectState(
          video: const {'id': 'vid-1', 'duration_ms': 60000, 'source_exists': false},
          videos: const [
            {'id': 'vid-1', 'duration_ms': 60000, 'source_exists': false},
          ],
          job: const {'state': 'completed'},
          statistics: const {
            'project': {'id': 'proj-phase2', 'name': '周六城南球场 5v5'},
          },
          candidates: transport.candidates.map((c) => Map<String, dynamic>.from(c)).toList(),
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

      // 单行快捷键提示包含非投篮快捷键（macOS ⌫ / ⇧X，Windows Del / ⇧X）
      final hintData =
          tester.widget<Text>(find.byKey(const Key('shooter-workspace-hint'))).data!;
      expect(hintData.contains('⌫ / ⇧X') || hintData.contains('Del / ⇧X'), isTrue);
      // 仅 1分 / 3分卡片贴标，默认 2分不贴标
      expect(find.byKey(const Key('shooter-card-points-clip-3pt')), findsOneWidget);
      expect(find.byKey(const Key('shooter-card-points-clip-1pt')), findsOneWidget);
      expect(find.byKey(const Key('shooter-card-points-clip-2pt')), findsNothing);

      // 选中卡片后底部出现「非投篮 (Del / ⇧X)」按钮并可一键标为非投篮
      await tester.tap(find.byKey(const Key('shooter-pick-clip-3pt')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shooter-mark-non-shot')), findsOneWidget);
      await tester.tap(find.byKey(const Key('shooter-mark-non-shot')));
      await tester.pumpAndSettle();
      expect(
        transport.calls.any(
          (call) =>
              call.$1 == 'set_candidates_non_shot' &&
              call.$2['non_shot'] == true &&
              (call.$2['candidate_ids'] as List).contains('clip-3pt'),
        ),
        isTrue,
      );
      expect(find.byKey(const Key('shooter-workspace-clip-clip-3pt')), findsNothing);

      // 撤销非投篮恢复该卡片
      expect(find.byKey(const Key('shooter-workspace-undo')), findsOneWidget);
      await tester.tap(find.byKey(const Key('shooter-workspace-undo')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shooter-workspace-clip-clip-3pt')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'export scope tag chip counts exclude non-shot clips in tier mode',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final transport = _Phase2Transport()
        ..players.addAll([
          {'id': 't1', 'name': '快攻'},
        ])
        ..candidates.addAll([
          {
            'id': 'c1',
            'video_id': 'vid-1',
            'event_time_ms': 10000,
            'default_start_ms': 7000,
            'default_end_ms': 13000,
            'tier': 'must',
            'review_status': 'goal',
            'tags': [
              {'id': 't1', 'name': '快攻'},
            ],
          },
          {
            'id': 'c2',
            'video_id': 'vid-1',
            'event_time_ms': 20000,
            'default_start_ms': 17000,
            'default_end_ms': 23000,
            'tier': 'must',
            'review_status': 'goal',
            'tags': <Map<String, dynamic>>[],
          },
          {
            'id': 'c3-non-shot',
            'video_id': 'vid-1',
            'event_time_ms': 30000,
            'default_start_ms': 27000,
            'default_end_ms': 33000,
            'tier': 'must',
            'review_status': 'non_shot',
            'is_non_shot': true,
            'tags': [
              {'id': 't1', 'name': '快攻'},
            ],
          },
        ]);
      final session = _createSession(transport);
      final notifier = _SeededProjectNotifier(
        ProjectState(
          video: const {'id': 'vid-1', 'duration_ms': 60000, 'source_exists': false},
          videos: const [
            {'id': 'vid-1', 'duration_ms': 60000, 'source_exists': false},
          ],
          job: const {'state': 'completed'},
          players: transport.players,
          statistics: const {
            'project': {'id': 'proj-scope', 'name': '非投篮口径核对'},
          },
          candidates: transport.candidates
              .map((c) => Map<String, dynamic>.from(c))
              .toList(),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            projectSessionProvider.overrideWithValue(session),
            projectProvider.overrideWith(() => notifier),
          ],
          child: MaterialApp(
            theme: appTheme(Brightness.dark),
            locale: const Locale('zh'),
            supportedLocales: BheLocalizations.supportedLocales,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            home: const Scaffold(body: ExportScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 档位 chip 仅计入 2 段真实进球，不包含非投篮 c3-non-shot
      expect(
        find.descendant(
          of: find.byKey(const Key('export-tier-must')),
          matching: find.text('进球 2'),
        ),
        findsOneWidget,
      );
      // 标签区「不限」应为 2（而非 3），「快攻」应为 1（而非 2）
      final anyTagChip = find.ancestor(
        of: find.text('不限'),
        matching: find.byType(FilterChip),
      );
      expect(
        find.descendant(of: anyTagChip, matching: find.text('2')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: anyTagChip, matching: find.text('3')),
        findsNothing,
      );
      final fastBreakChip = find.ancestor(
        of: find.text('快攻'),
        matching: find.byType(FilterChip),
      );
      expect(
        find.descendant(of: fastBreakChip, matching: find.text('1')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: fastBreakChip, matching: find.text('2')),
        findsNothing,
      );
      expect(find.textContaining('将导出 2 段'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'shooter workspace hint shows Ctrl+Z on Windows and ⌘Z on macOS',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        onboardingStepsPrefsKey: allOnboardingStepIds,
        'courtside.sidebar_extended': false,
        'shooter_workspace_guide_seen_v1': true,
      });
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Future<String> pumpAndReadHint(
        TargetPlatform platform, {
        Locale locale = const Locale('zh'),
        bool selectClip = false,
      }) async {
        final transport = _Phase2Transport()
          ..candidates.addAll([
            {
              'id': 'clip-1',
              'video_id': 'vid-1',
              'event_time_ms': 8000,
              'default_start_ms': 4000,
              'default_end_ms': 10000,
              'tier': 'must',
              'review_status': 'goal',
            },
          ])
          ..shooterGroups.addAll([
            {'id': 's1', 'name': '7号陈宇', 'candidate_ids': <String>[]},
          ])
          ..shooterAssignments.addAll([
            {
              'candidate_id': 'clip-1',
              'shooter_id': null,
              'source': 'unknown',
              'eligible': true,
            },
          ]);
        final session = _createSession(transport);
        final notifier = _SeededProjectNotifier(
          ProjectState(
            video: const {
              'id': 'vid-1',
              'duration_ms': 60000,
              'source_exists': false,
            },
            videos: const [
              {'id': 'vid-1', 'duration_ms': 60000, 'source_exists': false},
            ],
            job: const {'state': 'completed'},
            statistics: const {
              'project': {'id': 'proj-plat', 'name': '平台快捷键校验'},
            },
            candidates: transport.candidates
                .map((c) => Map<String, dynamic>.from(c))
                .toList(),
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
              routerConfig: router,
              theme: appTheme(Brightness.dark).copyWith(platform: platform),
              locale: locale,
              supportedLocales: BheLocalizations.supportedLocales,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('shooter-show-groups')));
        await tester.pumpAndSettle();
        if (selectClip) {
          await tester.tap(find.byKey(const Key('shooter-pick-clip-1')));
          await tester.pumpAndSettle();
        }
        return tester
            .widget<Text>(find.byKey(const Key('shooter-workspace-hint')))
            .data!;
      }

      final winHint = await pumpAndReadHint(TargetPlatform.windows);
      expect(winHint, contains('Ctrl+Z'));
      expect(winHint, contains('Del / ⇧X'));
      expect(winHint, contains('拖拽卡片到左侧分组'));
      expect(winHint, isNot(contains('⌘Z')));

      final macHint = await pumpAndReadHint(TargetPlatform.macOS);
      expect(macHint, contains('⌘Z'));
      expect(macHint, contains('⌫ / ⇧X'));
      expect(macHint, contains('拖拽卡片到左侧分组'));
      expect(macHint, isNot(contains('Ctrl+Z')));

      final zhSelectedHint = await pumpAndReadHint(
        TargetPlatform.macOS,
        selectClip: true,
      );
      expect(zhSelectedHint, contains('拖到左侧分组'));

      final enHint = await pumpAndReadHint(
        TargetPlatform.macOS,
        locale: const Locale('en'),
      );
      expect(enHint, contains('Drag to a group'));
      expect(RegExp(r'[\u4e00-\u9fff]').hasMatch(enHint), isFalse);

      final enSelectedHint = await pumpAndReadHint(
        TargetPlatform.macOS,
        locale: const Locale('en'),
        selectClip: true,
      );
      expect(enSelectedHint, contains('Drag to a group'));
      expect(RegExp(r'[\u4e00-\u9fff]').hasMatch(enSelectedHint), isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'All tab with suspect=0: Backspace marks non-shot & advances, X marks missed & advances without false page-done, Cmd/Ctrl+Backspace no-op, 5 tabs & 0-tag more-filters',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        onboardingStepsPrefsKey: allOnboardingStepIds,
        'courtside.sidebar_extended': false,
      });

      final transport = _Phase2Transport()
        ..candidates.addAll([
          {
            'id': 'c1',
            'video_id': 'vid-1',
            'event_time_ms': 10000,
            'default_start_ms': 6000,
            'default_end_ms': 14000,
            'tier': 'must',
            'tier_source': 'user',
            'review_status': 'goal',
            'evidence_json': jsonEncode({
              'rim_check': {'status': 'made'},
            }),
          },
          {
            'id': 'c2',
            'video_id': 'vid-1',
            'event_time_ms': 20000,
            'default_start_ms': 16000,
            'default_end_ms': 24000,
            'tier': 'must',
            'tier_source': 'user',
            'review_status': 'goal',
            'evidence_json': jsonEncode({
              'rim_check': {'status': 'made'},
            }),
          },
          {
            'id': 'c3',
            'video_id': 'vid-1',
            'event_time_ms': 30000,
            'default_start_ms': 26000,
            'default_end_ms': 34000,
            'tier': 'excluded',
            'tier_source': 'user',
            'review_status': 'excluded',
            'evidence_json': jsonEncode({
              'rim_check': {'status': 'unsure'},
            }),
          },
        ]);
      final session = _createSession(transport);
      final notifier = _SeededProjectNotifier(
        ProjectState(
          video: const {'id': 'vid-1', 'duration_ms': 60000, 'source_exists': false},
          videos: const [
            {'id': 'vid-1', 'duration_ms': 60000, 'source_exists': false},
          ],
          job: const {'state': 'completed'},
          players: const [],
          statistics: const {
            'project': {'id': 'proj-all-0-suspect', 'name': '全量0疑似验证'},
          },
          candidates: transport.candidates
              .map((c) => Map<String, dynamic>.from(c))
              .toList(),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            projectSessionProvider.overrideWithValue(session),
            projectProvider.overrideWith(() => notifier),
          ],
          child: MaterialApp(
            theme: appTheme(Brightness.dark).copyWith(
              platform: TargetPlatform.macOS,
            ),
            locale: const Locale('zh'),
            supportedLocales: BheLocalizations.supportedLocales,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            home: const Scaffold(body: ReviewScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 顶栏 5 页签都在，切到「全部」页签（suspect = 0）
      for (final tier in ['must', 'suspect', 'excluded', 'non_shot', 'all']) {
        expect(find.byKey(ValueKey('review-status-$tier')), findsOneWidget);
      }
      await tester.tap(find.byKey(const ValueKey('review-status-all')));
      await tester.pumpAndSettle();
      expect(find.text('片段 00:10'), findsOneWidget);

      // 无标签时打开「更多筛选」：不显示「标签 +0」，也不再重复显示非投篮
      await tester.tap(find.byKey(const Key('review-tag-more')));
      await tester.pumpAndSettle();
      expect(find.text('标签 +0'), findsNothing);
      expect(find.byKey(const Key('review-filter-non-shot')), findsNothing);
      expect(find.byKey(const Key('review-rim-filter')), findsOneWidget);
      await tester.tap(find.byKey(const Key('review-tag-more')));
      await tester.pumpAndSettle();

      // c) Cmd+Backspace 与 Ctrl+Backspace 不触发任何动作
      final callsBefore = transport.calls.length;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(transport.calls.length, callsBefore);

      // a) 在全部页签（疑似=0）按 Backspace（Mac delete）标为非投篮，丝滑切到 c2，绝不弹「本页已审完」
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(
        transport.calls.any(
          (call) =>
              call.$1 == 'set_candidates_non_shot' &&
              call.$2['non_shot'] == true &&
              (call.$2['candidate_ids'] as List).contains('c1'),
        ),
        isTrue,
      );
      expect(find.text('片段 00:20'), findsOneWidget);
      expect(find.text('本页已审完'), findsNothing);

      // b) 在全部页签（疑似=0，且后续 c3 已审）按 X 标未进，正常推进到 c3，不提前弹「本页已审完」
      await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
      await tester.pumpAndSettle();
      expect(
        transport.calls.any(
          (call) =>
              call.$1 == 'review_candidate' &&
              call.$2['candidate_id'] == 'c2' &&
              call.$2['status'] == 'excluded',
        ),
        isTrue,
      );
      expect(find.text('片段 00:30'), findsOneWidget);
      expect(find.text('本页已审完'), findsNothing);

      // d) 顶栏切到「非投篮」页签（计数 1），恢复 c1
      final nonShotTab = find.byKey(const ValueKey('review-status-non_shot'));
      expect(
        find.descendant(of: nonShotTab, matching: find.text('1')),
        findsOneWidget,
      );
      await tester.tap(nonShotTab);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('review-non-shot-banner')), findsOneWidget);
      await tester.tap(find.byKey(const Key('inspector-non-shot')));
      await tester.pumpAndSettle();
      expect(
        transport.calls.any(
          (call) =>
              call.$1 == 'set_candidates_non_shot' &&
              call.$2['non_shot'] == false &&
              (call.$2['candidate_ids'] as List).contains('c1'),
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'review empty tab keeps inspector height locked with zero video viewport jump',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        onboardingStepsPrefsKey: allOnboardingStepIds,
        'courtside.sidebar_extended': false,
      });

      final transport = _Phase2Transport()
        ..candidates.addAll([
          {
            'id': 'g1',
            'video_id': 'vid-1',
            'event_time_ms': 10000,
            'default_start_ms': 6000,
            'default_end_ms': 14000,
            'tier': 'must',
            'tier_source': 'user',
            'review_status': 'goal',
          },
        ]);
      final session = _createSession(transport);
      final notifier = _SeededProjectNotifier(
        ProjectState(
          video: const {
            'id': 'vid-1',
            'duration_ms': 60000,
            'source_exists': false,
          },
          videos: const [
            {'id': 'vid-1', 'duration_ms': 60000, 'source_exists': false},
          ],
          job: const {'state': 'completed'},
          statistics: const {
            'project': {'id': 'proj-empty-lock', 'name': '空页签稳态测试'},
          },
          candidates: transport.candidates
              .map((c) => Map<String, dynamic>.from(c))
              .toList(),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            projectSessionProvider.overrideWithValue(session),
            projectProvider.overrideWith(() => notifier),
          ],
          child: MaterialApp(
            theme: appTheme(Brightness.dark),
            locale: const Locale('zh'),
            supportedLocales: BheLocalizations.supportedLocales,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            home: const Scaffold(body: ReviewScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 切到「进球 1」有内容页签，量取检视区顶部 y 与高度
      await tester.tap(find.byKey(const ValueKey('review-status-must')));
      await tester.pumpAndSettle();
      final populatedRect = tester.getRect(
        find.byKey(const Key('candidate-inspector')),
      );

      // 切到「疑似 0」空页签，应渲染占位底栏且顶部 y 与高度一致，不导致上方视频框跳动
      await tester.tap(find.byKey(const ValueKey('review-status-suspect')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('candidate-inspector-empty')), findsOneWidget);
      final emptyRect = tester.getRect(
        find.byKey(const Key('candidate-inspector-empty')),
      );
      expect(emptyRect.top, closeTo(populatedRect.top, 1.0));
      expect(emptyRect.height, closeTo(populatedRect.height, 1.0));
      expect(
        find.text('当前筛选下暂无片段，可切换上方页签查看'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'shooter stats hides fake 100% when unassigned misses exist, reveals real rate per assigned shooter, shows ? guide and highlights card',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final transport = _Phase2Transport()
        ..candidates.addAll([
          {
            'id': 'g1',
            'video_id': 'vid-1',
            'event_time_ms': 4330000, // 72:10
            'tier': 'must',
            'review_status': 'goal',
            'shot_points': 3,
          },
          {
            'id': 'g2',
            'video_id': 'vid-1',
            'event_time_ms': 4400000, // 73:20
            'tier': 'must',
            'review_status': 'goal',
            'shot_points': 2,
          },
          {
            'id': 'g3',
            'video_id': 'vid-1',
            'event_time_ms': 4540000, // 75:40
            'tier': 'must',
            'review_status': 'goal',
            'shot_points': 2,
          },
          {
            'id': 'm1',
            'video_id': 'vid-1',
            'event_time_ms': 100000,
            'tier': 'excluded',
            'review_status': 'excluded',
            'tier_source': 'user',
          },
          {
            'id': 'm2',
            'video_id': 'vid-1',
            'event_time_ms': 200000,
            'tier': 'excluded',
            'review_status': 'excluded',
            'tier_source': 'algorithm',
          },
        ])
        ..shooterGroups.addAll([
          {'id': 's1', 'name': '7号陈宇', 'candidate_ids': ['g1', 'g2']},
          {'id': 's2', 'name': '11号周航', 'candidate_ids': ['g3', 'm1']},
        ])
        ..shooterAssignments.addAll([
          {'candidate_id': 'g1', 'shooter_id': 's1', 'source': 'auto', 'eligible': true},
          {'candidate_id': 'g2', 'shooter_id': 's1', 'source': 'auto', 'eligible': true},
          {'candidate_id': 'g3', 'shooter_id': 's2', 'source': 'auto', 'eligible': true},
          {'candidate_id': 'm1', 'shooter_id': 's2', 'source': 'manual', 'eligible': false},
          {'candidate_id': 'm2', 'shooter_id': null, 'source': 'unknown', 'eligible': false},
        ]);

      final session = _createSession(transport);
      final notifier = _SeededProjectNotifier(
        ProjectState(
          video: const {'id': 'vid-1', 'duration_ms': 5000000},
          job: const {'state': 'completed'},
          statistics: const {
            'project': {'id': 'proj-hi', 'name': '高亮测试赛'},
          },
          candidates: transport.candidates,
        ),
      );
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: ExportScreen(initialTab: 1)),
          ),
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
            routerConfig: router,
            theme: appTheme(Brightness.dark),
            locale: const Locale('zh'),
            supportedLocales: BheLocalizations.supportedLocales,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Notice + ? help icon visible because m2 is an unassigned miss.
      expect(find.byKey(const Key('stats-shooter-miss-notice')), findsOneWidget);
      expect(find.byKey(const Key('stats-hit-rate-help')), findsOneWidget);
      // s1 has 0 misses while unassignedMissed > 0 -> shows share & '—', never '100.0%'.
      final rowS1 = find.byKey(const Key('stats-row-s1'));
      expect(find.descendant(of: rowS1, matching: find.text('2 球 · 67%')), findsOneWidget);
      expect(find.descendant(of: rowS1, matching: find.text('100.0%')), findsNothing);
      // s2 has 1 assigned miss -> shows real 1 / 2 and 50.0%.
      final rowS2 = find.byKey(const Key('stats-row-s2'));
      expect(find.descendant(of: rowS2, matching: find.text('1 / 2')), findsOneWidget);
      expect(find.descendant(of: rowS2, matching: find.text('50.0%')), findsOneWidget);

      // Clicking ? opens the 2-step guide popover.
      await tester.tap(find.byKey(const Key('stats-hit-rate-help')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('stats-hit-rate-help-popover')), findsOneWidget);
      expect(find.textContaining('为什么个人命中率显示 —'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Highlights card: scoring leader, longest streak (3 in a row, 72:10–75:40),
      // hottest period (70–80 分 · 3 球), 3PT leader (7号陈宇), and NO FT leader (0 FTs).
      expect(find.byKey(const Key('stats-highlights-card')), findsOneWidget);
      expect(find.byKey(const Key('stats-highlight-scoring-leader')), findsOneWidget);
      expect(find.byKey(const Key('stats-highlight-streak')), findsOneWidget);
      expect(find.textContaining('最高连进 3 球'), findsOneWidget);
      expect(find.textContaining('72:10–75:40'), findsOneWidget);
      expect(find.byKey(const Key('stats-highlight-hot-period')), findsOneWidget);
      expect(find.textContaining('70–80 分 · 3 球'), findsOneWidget);
      expect(find.byKey(const Key('stats-highlight-three-leader')), findsOneWidget);
      expect(find.byKey(const Key('stats-highlight-ft-leader')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
