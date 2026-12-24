import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/core/engine_client.dart';
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/features/export/export_screen.dart';
import 'package:desktop/features/shooters/shooter_controls.dart';
import 'package:desktop/features/shooters/shooter_loop.dart';
import 'package:desktop/providers/export_output_picker.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/providers/shooter_grouping.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _cjkRegex = RegExp(r'[\u4e00-\u9fff]');

class _RecordingTransport implements EngineTransport {
  _RecordingTransport({this.editError});

  Object? editError;
  final calls = <(String, JsonMap)>[];

  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    calls.add((command, payload));
    switch (command) {
      case 'get_latest_job':
        return {
          'job': {'id': 'job-1', 'state': 'completed'},
        };
      case 'list_shooters':
        return {
          'roster_id': null,
          'rosters': <JsonMap>[
            {'id': 'r-existing', 'name': 'Wednesday', 'members': <JsonMap>[]},
          ],
          'groups': <JsonMap>[
            {
              'id': 'p-named',
              'name': 'Alex',
              'anonymous': false,
              'candidate_ids': ['c1'],
            },
            {
              'id': 'p-anon',
              'name': '球员 3',
              'anonymous': true,
              'shirt_color': 'black',
              'candidate_ids': ['c2'],
            },
          ],
          'assignments': <JsonMap>[
            {'candidate_id': 'c1', 'shooter_id': 'p-named', 'source': 'manual'},
            {'candidate_id': 'c2', 'shooter_id': 'p-anon', 'source': 'auto'},
          ],
          'orphans': <JsonMap>[],
          'unsynced_members': <JsonMap>[],
          'can_undo': false,
        };
      case 'preview_shooter_export':
        return {
          'candidates': [
            {
              'id': 'c1',
              'video_id': 'v1',
              'shooter_id': 'p-named',
              'tier': 'must',
              'review_status': 'goal',
              'event_time_ms': 10000,
              'review_start_ms': 7000,
              'review_end_ms': 11000,
            },
            {
              'id': 'c2',
              'video_id': 'v1',
              'shooter_id': 'p-anon',
              'tier': 'must',
              'review_status': 'goal',
              'event_time_ms': 20000,
              'review_start_ms': 17000,
              'review_end_ms': 21000,
            },
          ],
        };
      case 'edit_shooters':
        if (editError != null) throw editError!;
        return {'groups': <JsonMap>[], 'rosters': <JsonMap>[]};
      default:
        return {'ok': true};
    }
  }
}

class _CapturingExportNotifier extends ProjectNotifier {
  _CapturingExportNotifier(this.initial);

  final ProjectState initial;
  Map<String, String>? capturedDisplayNames;
  String? capturedPlayerScope;
  String? capturedMode;

  @override
  ProjectState build() => initial;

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
    capturedMode = mode;
    capturedPlayerScope = playerScope;
    capturedDisplayNames = playerDisplayNames;
  }
}

class _FakeOutputPicker extends ExportOutputPicker {
  @override
  Future<String?> directory({String? confirmLabel}) async => '/tmp/exports';

  @override
  Future<String?> mergedPath({
    required String typeLabel,
    String projectName = 'Project',
  }) async => '/tmp/exports/out.mp4';
}

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
      'courtside.sidebar_extended': false,
      'shooter_grouping_help_seen_v1': true,
      'shooter_workspace_guide_seen_v1': true,
    }),
  );

  group('N1: anonymous shooter display names forwarded on export', () {
    test('EngineSession.startExport forwards non-empty player_display_names and omits when empty', () async {
      final transport = _RecordingTransport();
      final session = EngineSession(transport);

      await session.startExport(
        projectRoot: '/tmp/p',
        mode: 'merge_by_player',
        playerScope: 'shooter',
        playerDisplayNames: const {'p-anon': 'Black 1'},
      );
      expect(
        transport.calls.last.$2['player_display_names'],
        {'p-anon': 'Black 1'},
      );

      await session.startExport(
        projectRoot: '/tmp/p',
        mode: 'merge_by_player',
        playerScope: 'shooter',
        playerDisplayNames: const {},
      );
      expect(
        transport.calls.last.$2.containsKey('player_display_names'),
        isFalse,
      );
    });

    for (final (locale, expectedAnonName) in [
      (BheLocale.zh, '黑衣 1'),
      (BheLocale.en, 'Black 1'),
    ]) {
      testWidgets(
        'ExportScreen passes localized color name ($expectedAnonName) on shooter export in $locale',
        (tester) async {
          tester.view.physicalSize = const Size(1400, 1000);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          final transport = _RecordingTransport();
          final session = ProjectSession(EngineSession(transport))
            ..restore(
              const ProjectSessionCheckpoint(
                projectRoot: '/tmp/p-n1',
                projectId: 'p1',
                videoId: 'v1',
              ),
            );
          final projectNotifier = _CapturingExportNotifier(
            const ProjectState(
              video: {'id': 'v1', 'source_path': '/tmp/game.mp4', 'duration_ms': 60000},
              videoPath: '/tmp/game.mp4',
              videos: [
                {'id': 'v1', 'source_path': '/tmp/game.mp4', 'duration_ms': 60000},
              ],
              statistics: {
                'project': {'id': 'p1', 'name': 'N1 Game'},
              },
              candidates: [
                {
                  'id': 'c1',
                  'video_id': 'v1',
                  'tier': 'must',
                  'review_status': 'goal',
                  'event_time_ms': 10000,
                  'review_start_ms': 7000,
                  'review_end_ms': 11000,
                },
                {
                  'id': 'c2',
                  'video_id': 'v1',
                  'tier': 'must',
                  'review_status': 'goal',
                  'event_time_ms': 20000,
                  'review_start_ms': 17000,
                  'review_end_ms': 21000,
                },
              ],
            ),
          );

          final container = ProviderContainer(
            overrides: [
              projectSessionProvider.overrideWithValue(session),
              projectProvider.overrideWith(() => projectNotifier),
              exportOutputPickerProvider.overrideWithValue(_FakeOutputPicker()),
            ],
          );
          addTearDown(container.dispose);

          container.read(shooterExportScopeProvider.notifier).state = (
            active: true,
            ids: null,
          );
          container.read(shooterExportModeProvider.notifier).state =
              'merge_by_player';

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                locale: locale,
                localizationsDelegates: BheLocalizations.localizationsDelegates,
                supportedLocales: BheLocalizations.supportedLocales,
                home: const Scaffold(
                  body: ExportScreen(fromShooterGroups: true),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final exportButton = find.byKey(const Key('export-start'));
          await tester.ensureVisible(exportButton);
          await tester.tap(exportButton);
          await tester.pumpAndSettle();

          expect(projectNotifier.capturedPlayerScope, 'shooter');
          expect(projectNotifier.capturedMode, 'merge_by_player');
          expect(projectNotifier.capturedDisplayNames, {'p-anon': expectedAnonName});
          if (locale == BheLocale.en) {
            expect(
              projectNotifier.capturedDisplayNames!.values.join(' '),
              isNot(matches(_cjkRegex)),
            );
          }
        },
      );
    }
  });

  group('N2: shooter hover loop rotation filters and cache keys', () {
    test('shooterLoopArguments prepends clockwise transpose filter before scale for 0/90/180/270', () {
      String vfFor(int angle) {
        final args = shooterLoopArguments(
          'clip.mp4',
          10000,
          30000,
          hardwareDecode: false,
          userRotation: angle,
        );
        return args[args.indexOf('-vf') + 1];
      }

      expect(vfFor(0), "scale='min(iw,1280)':-2");
      expect(vfFor(90), "transpose=1,scale='min(iw,1280)':-2");
      expect(vfFor(180), "transpose=1,transpose=1,scale='min(iw,1280)':-2");
      expect(vfFor(270), "transpose=2,scale='min(iw,1280)':-2");
    });

    test('shooterLoopCacheKey includes normalized userRotation so orientations never collide', () {
      final keys = {
        for (final angle in [0, 90, 180, 270])
          shooterLoopCacheKey(
            clipId: 'c1',
            sourcePath: '/v/game.mp4',
            eventMs: 10000,
            durationMs: 60000,
            userRotation: angle,
          ),
      };
      expect(keys.length, 4);
      expect(
        shooterLoopCacheKey(
          clipId: 'c1',
          sourcePath: '/v/game.mp4',
          eventMs: 10000,
          durationMs: 60000,
          userRotation: 45,
        ),
        shooterLoopCacheKey(
          clipId: 'c1',
          sourcePath: '/v/game.mp4',
          eventMs: 10000,
          durationMs: 60000,
          userRotation: 0,
        ),
      );
    });
  });

  group('N3: roster save empty-name guard and non-locking localized conflict error', () {
    test('ShooterGrouping keeps needsReload false on ROSTER_NAME_CONFLICT / INVALID_REQUEST', () async {
      final transport = _RecordingTransport();
      final model = ShooterGrouping(EngineSession(transport), '/tmp/p-n3', false);
      addTearDown(model.dispose);
      await model.reload();
      expect(model.needsReload, isFalse);
      expect(model.editable, isTrue);

      transport.editError = const EngineException(
        'ROSTER_NAME_CONFLICT',
        '已有同名名单，请换一个名称',
      );
      await model.edit({'op': 'create_roster', 'name': 'Wednesday'});
      expect(model.error, isA<EngineException>());
      expect(model.needsReload, isFalse);
      expect(model.editable, isTrue);
      expect(model.manualEditable, isTrue);

      model.clearError();
      expect(model.error, isNull);

      transport.editError = const EngineException('INVALID_REQUEST', '名称不能为空');
      await model.edit({'op': 'create_roster', 'name': '   '});
      expect(model.needsReload, isFalse);
      expect(model.editable, isTrue);

      // Non-validation errors still require reload.
      transport.editError = const EngineException(
        'SHOOTER_RESULT_STALE',
        'stale',
      );
      await model.edit({'op': 'undo'});
      expect(model.needsReload, isTrue);
      expect(model.editable, isFalse);
    });

    for (final (locale, expectedDuplicate) in [
      (BheLocale.zh, '已有同名名单，请换一个名称。'),
      (
        BheLocale.en,
        'A roster with that name already exists. Please choose another name.',
      ),
    ]) {
      testWidgets(
        'Workspace save-roster disables Save on blank input and handles duplicate without locking workspace ($locale)',
        (tester) async {
          tester.view.physicalSize = const Size(1400, 960);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          final transport = _RecordingTransport(
            editError: const EngineException(
              'ROSTER_NAME_CONFLICT',
              '已有同名名单，请换一个名称',
            ),
          );
          final session = ProjectSession(EngineSession(transport))
            ..restore(
              const ProjectSessionCheckpoint(
                projectRoot: '/tmp/p-n3',
                projectId: 'p1',
                videoId: 'v1',
              ),
            );
          final projectState = const ProjectState(
            video: {'id': 'v1', 'source_path': '/nonexistent/game.mp4', 'duration_ms': 60000},
            videoPath: '/nonexistent/game.mp4',
            videos: [
              {'id': 'v1', 'source_path': '/nonexistent/game.mp4', 'duration_ms': 60000},
            ],
            statistics: {
              'project': {'id': 'p1', 'name': 'N3 Game'},
            },
            candidates: [
              {
                'id': 'c1',
                'video_id': 'v1',
                'tier': 'must',
                'review_status': 'goal',
                'event_time_ms': 10000,
                'review_start_ms': 7000,
                'review_end_ms': 11000,
              },
            ],
          );

          final container = ProviderContainer(
            overrides: [
              projectSessionProvider.overrideWithValue(session),
              projectProvider.overrideWith(
                () => _CapturingExportNotifier(projectState),
              ),
            ],
          );
          addTearDown(container.dispose);

          final router = GoRouter(
            initialLocation: '/review',
            routes: [
              GoRoute(
                path: '/review',
                builder: (context, _) => Scaffold(
                  body: ShooterToolbar(
                    candidates: projectState.candidates,
                    onPause: () async {},
                    onLoadCover: null,
                  ),
                ),
              ),
              shooterWorkspaceRoute(),
            ],
          );
          addTearDown(router.dispose);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp.router(
                locale: locale,
                localizationsDelegates: BheLocalizations.localizationsDelegates,
                supportedLocales: BheLocalizations.supportedLocales,
                routerConfig: router,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Open workspace from ShooterToolbar.
          await tester.tap(find.byKey(const Key('shooter-show-groups')));
          await tester.pumpAndSettle();

          final saveBtn = find.byKey(const Key('shooter-save-current-as-roster'));
          expect(saveBtn, findsOneWidget);
          await tester.tap(saveBtn);
          await tester.pumpAndSettle();

          // Empty / whitespace name disables Save button.
          final confirmFinder = find.byKey(
            const Key('shooter-roster-create-confirm'),
          );
          expect(
            tester.widget<FilledButton>(confirmFinder).onPressed,
            isNull,
          );
          await tester.enterText(
            find.byKey(const Key('shooter-roster-name')),
            '   ',
          );
          await tester.pump();
          expect(
            tester.widget<FilledButton>(confirmFinder).onPressed,
            isNull,
          );

          // Enter duplicate name and submit.
          await tester.enterText(
            find.byKey(const Key('shooter-roster-name')),
            'Wednesday',
          );
          await tester.pump();
          expect(
            tester.widget<FilledButton>(confirmFinder).onPressed,
            isNotNull,
          );
          await tester.tap(confirmFinder);
          await tester.pumpAndSettle();

          // Friendly localized error shown; no internal error code; workspace NOT locked.
          expect(find.text(expectedDuplicate), findsOneWidget);
          expect(find.textContaining('INVALID_REQUEST'), findsNothing);
          expect(find.textContaining('ROSTER_NAME_CONFLICT'), findsNothing);
          expect(find.text('暂时读不到投篮人分组'), findsNothing);
          expect(find.text("Can't read shooter groups"), findsNothing);
          final model = container.read(shooterGroupingProvider);
          expect(model.needsReload, isFalse);
          expect(model.editable, isTrue);
          // Save-as-roster button remains clickable (workspace not greyed out).
          final saveWidget = tester.widget(saveBtn);
          expect(
            saveWidget is TextButton
                ? saveWidget.onPressed
                : (saveWidget as IconButton).onPressed,
            isNotNull,
          );
          if (locale == BheLocale.en) {
            expect(expectedDuplicate, isNot(matches(_cjkRegex)));
          }
        },
      );
    }
  });
}
