import 'dart:io';

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/components/cs_button.dart';
import 'package:desktop/core/engine_client.dart';
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/core/video_orientation.dart';
import 'package:desktop/features/home/home_screen.dart';
import 'package:desktop/features/home/project_info_dialog.dart';
import 'package:desktop/features/import_video/import_video_screen.dart';
import 'package:desktop/features/review/review_screen.dart';
import 'package:desktop/providers/notice_provider.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/providers/session_provider.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_advance_playback_test.dart' show MemoryPlayback;
import 'tiers_ui_test.dart' as harness;

final _cjkRegex = RegExp(r'[\u4e00-\u9fff]');

class _StubBootstrap extends EngineBootstrapNotifier {
  @override
  AsyncValue<bool> build() => const AsyncData(true);

  @override
  Future<void> ensure({
    String? runtimeRootOverride,
    String? pythonExecutableOverride,
  }) async {
    state = const AsyncData(true);
  }
}

class _FixedFilePicker extends FileSelectorPlatform {
  _FixedFilePicker(this.pathToReturn);

  final String? pathToReturn;
  int openFileCalls = 0;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    openFileCalls++;
    return pathToReturn == null ? null : XFile(pathToReturn!);
  }
}

class _RelinkTransport implements EngineTransport {
  _RelinkTransport({
    required this.projectRoot,
    required this.missingPath,
    required this.sameVideoPath,
    required this.differentVideoPath,
  });

  final String projectRoot;
  final String missingPath;
  final String sameVideoPath;
  final String differentVideoPath;

  final List<String> commands = [];
  bool analysisCleared = false;
  String currentSourcePath = '';
  bool sourceExists = false;

  JsonMap _videoPayload() => {
    'id': 'v1',
    'source_path': currentSourcePath.isEmpty ? missingPath : currentSourcePath,
    'source_exists': sourceExists,
    'source_status': sourceExists ? 'linked' : 'missing',
    'duration_ms': 120000,
    'width': 1920,
    'height': 1080,
    'rotation': 0,
    'user_rotation': 0,
    'candidate_count': analysisCleared ? 0 : 2,
  };

  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    commands.add(command);
    switch (command) {
      case 'open_project':
        final video = _videoPayload();
        return {
          'project_root': projectRoot,
          'project': {'id': 'p1', 'name': '缺失原片球局'},
          'analysis_mode': 'standard',
          'workflow_draft': null,
          'video': video,
          'roi': analysisCleared
              ? null
              : {
                  'x1': 600,
                  'y1': 200,
                  'x2': 1200,
                  'y2': 800,
                  'calibration': {'source': 'manual'},
                },
          'videos': [video],
          'analysis_queue': {'video_ids': const <String>[]},
          'statistics': {
            'project': {'id': 'p1', 'name': '缺失原片球局'},
          },
        };
      case 'relink_video_source':
        final newPath = payload['new_path']?.toString() ?? '';
        if (newPath == differentVideoPath) {
          throw const EngineException(
            'VIDEO_SOURCE_CHANGED',
            '所选文件与原视频内容不一致，请重新选择原视频文件；如需更换为新视频，请新建项目',
          );
        }
        currentSourcePath = newPath;
        sourceExists = true;
        return {'video': _videoPayload()};
      case 'relink_video':
        final newPath = payload['video_path']?.toString() ?? '';
        currentSourcePath = newPath;
        sourceExists = true;
        analysisCleared = true;
        return {
          'video': {
            ..._videoPayload(),
            'analysis_invalidated': true,
          },
        };
      case 'list_candidates':
        return {
          'candidates': analysisCleared
              ? const <JsonMap>[]
              : const <JsonMap>[
                  {
                    'id': 'c1',
                    'video_id': 'v1',
                    'tier': 'must',
                    'review_status': 'goal',
                  },
                  {
                    'id': 'c2',
                    'video_id': 'v1',
                    'tier': 'suspect',
                    'review_status': 'pending',
                  },
                ],
          'players': const <JsonMap>[],
        };
      case 'list_exports':
        return {'exports': const <JsonMap>[]};
      case 'get_statistics':
        return {
          'statistics': {
            'project': {'id': 'p1', 'name': '缺失原片球局'},
          },
        };
      case 'get_analysis_mode':
        return {'mode': 'standard'};
      case 'get_active_jobs':
        return {'jobs': const <JsonMap>[]};
      case 'get_latest_job':
        return {'job': null};
      case 'extract_preview':
        return {'path': ''};
      case 'list_recent_projects':
        return {'projects': const <JsonMap>[]};
      case 'save_workflow_draft':
        return {'saved': true};
      case 'get_workflow_draft':
        return {'workflow_draft': null};
      default:
        return <String, dynamic>{};
    }
  }
}

class _HomeWithMissingRecentNotifier extends ProjectNotifier {
  _HomeWithMissingRecentNotifier(this.missingRecentItem);

  final JsonMap missingRecentItem;

  @override
  ProjectState build() => ProjectState(recentProjects: [missingRecentItem]);

  @override
  Future<void> loadRecentProjects() async {}
}

class _AutoDetectFailImportNotifier extends ProjectNotifier {
  _AutoDetectFailImportNotifier({
    this.initialStep = 2,
    this.failWithError = false,
    this.mutateRotationDuringDetect = false,
  });

  final int initialStep;
  final bool failWithError;
  final bool mutateRotationDuringDetect;
  int suggestCalls = 0;

  @override
  ProjectState build() => const ProjectState(
    video: {
      'id': 'v1',
      'source_path': '/nonexistent/game.mp4',
      'source_exists': true,
      'duration_ms': 120000,
      'width': 1920,
      'height': 1080,
      'rotation': 0,
      'user_rotation': 0,
      'candidate_count': 2,
    },
    videoPath: '/nonexistent/game.mp4',
    videos: [
      {
        'id': 'v1',
        'source_path': '/nonexistent/game.mp4',
        'source_exists': true,
        'duration_ms': 120000,
        'width': 1920,
        'height': 1080,
        'rotation': 0,
        'user_rotation': 0,
        'candidate_count': 2,
      },
    ],
    candidates: [
      {'id': 'c1', 'video_id': 'v1', 'tier': 'must', 'review_status': 'goal'},
      {'id': 'c2', 'video_id': 'v1', 'tier': 'suspect', 'review_status': 'pending'},
    ],
  );

  @override
  Future<JsonMap?> loadWorkflowDraft() async => {
    'version': 4,
    'video_id': 'v1',
    'step': initialStep,
    'analysis_range': {'start_ms': 0, 'end_ms': 120000},
    'analysis_mode': 'standard',
    'before_seconds': 3,
    'after_seconds': 1,
  };

  @override
  Future<void> saveWorkflowDraft(JsonMap draft) async {
    state = state.copyWith(workflowDraft: draft);
  }

  @override
  void refreshPreviewInBackground({String? videoId, int? timeMs}) {}

  @override
  Future<bool> suggestRoiForCurrentVideo({int? startMs}) async {
    suggestCalls++;
    if (mutateRotationDuringDetect) {
      state = state.copyWith(
        video: {...?state.video, 'user_rotation': 90},
        roiDetecting: false,
      );
      return false;
    }
    state = state.copyWith(
      roiDetecting: false,
      roiSuggestionError: failWithError ? 'MODEL_UNAVAILABLE' : null,
    );
    return false;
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
    final current = state.video!;
    final nextRot = nextUserRotation(videoUserRotation(current));
    final updated = {...current, 'user_rotation': nextRot};
    state = state.copyWith(
      video: updated,
      videos: [updated],
      candidates: clearAnalysis ? const [] : state.candidates,
    );
    return (
      video: updated,
      userRotation: nextRot,
      roiCleared: false,
      candidatesCleared: clearAnalysis ? 2 : 0,
    );
  }
}

class _A6HomeNotifier extends ProjectNotifier {
  _A6HomeNotifier({
    required this.candidatesList,
    required this.recentList,
  });

  final List<JsonMap> candidatesList;
  final List<JsonMap> recentList;

  @override
  ProjectState build() => ProjectState(
    video: const {
      'id': 'v1',
      'source_path': '/v/sunday.mp4',
      'duration_ms': 600000,
    },
    statistics: const {
      'project': {'id': 'p1', 'name': '周日半场'},
    },
    candidates: candidatesList,
    recentProjects: recentList,
  );
}

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
      'courtside.sidebar_extended': false,
    }),
  );

  group('A1: missing video pre-prompt & fingerprint-guarded relink', () {
    testWidgets(
      'Home missing-video card shows pre-prompt before file picker; skip opens without picking',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final dir = Directory.systemTemp.createTempSync('bhe-a1-home-skip-');
        addTearDown(() => dir.deleteSync(recursive: true));
        final same = File('${dir.path}/orig.mp4')..writeAsStringSync('same');
        final diff = File('${dir.path}/other.mp4')..writeAsStringSync('diff');
        final transport = _RelinkTransport(
          projectRoot: dir.path,
          missingPath: '${dir.path}/moved.mp4',
          sameVideoPath: same.path,
          differentVideoPath: diff.path,
        );
        final picker = _FixedFilePicker(diff.path);
        final prevPicker = FileSelectorPlatform.instance;
        FileSelectorPlatform.instance = picker;
        addTearDown(() => FileSelectorPlatform.instance = prevPicker);

        var openedCallbackCalled = false;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              projectSessionProvider.overrideWithValue(
                ProjectSession(EngineSession(transport)),
              ),
              engineBootstrapProvider.overrideWith(_StubBootstrap.new),
              projectProvider.overrideWith(
                () => _HomeWithMissingRecentNotifier({
                  'project_root': dir.path,
                  'project': {'name': '缺失原片球局'},
                  'video': {
                    'id': 'v1',
                    'source_path': '${dir.path}/moved.mp4',
                    'source_status': 'missing',
                    'duration_ms': 120000,
                  },
                  'statistics': {'must_count': 1, 'candidate_count': 2},
                }),
              ),
            ],
            child: MaterialApp(
              locale: BheLocale.zh,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              supportedLocales: BheLocalizations.supportedLocales,
              home: Scaffold(
                body: HomeScreen(
                  onProjectOpened: () => openedCallbackCalled = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('缺失原片球局'));
        await tester.tap(find.text('缺失原片球局'));
        await tester.pumpAndSettle();

        // Pre-prompt appears BEFORE system file picker is invoked.
        final locateDialog = find.byKey(const Key('missing-video-locate-dialog'));
        expect(locateDialog, findsOneWidget);
        expect(
          find.descendant(
            of: locateDialog,
            matching: find.textContaining('moved.mp4'),
          ),
          findsOneWidget,
        );
        expect(picker.openFileCalls, 0);

        await tester.tap(find.byKey(const Key('missing-video-locate-skip')));
        await tester.pumpAndSettle();

        expect(picker.openFileCalls, 0);
        expect(transport.commands, isNot(contains('relink_video')));
        expect(transport.commands, isNot(contains('relink_video_source')));
        expect(transport.analysisCleared, isFalse);
        expect(openedCallbackCalled, isTrue);
      },
    );

    testWidgets(
      'Home missing-video card picking different video requires explicit confirm; cancel keeps data, confirm calls relinkVideo',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final dir = Directory.systemTemp.createTempSync('bhe-a1-home-diff-');
        addTearDown(() => dir.deleteSync(recursive: true));
        final same = File('${dir.path}/orig.mp4')..writeAsStringSync('same');
        final diff = File('${dir.path}/other.mp4')..writeAsStringSync('diff');
        final transport = _RelinkTransport(
          projectRoot: dir.path,
          missingPath: '${dir.path}/moved.mp4',
          sameVideoPath: same.path,
          differentVideoPath: diff.path,
        );
        final picker = _FixedFilePicker(diff.path);
        final prevPicker = FileSelectorPlatform.instance;
        FileSelectorPlatform.instance = picker;
        addTearDown(() => FileSelectorPlatform.instance = prevPicker);

        final container = ProviderContainer(
          overrides: [
            projectSessionProvider.overrideWithValue(
              ProjectSession(EngineSession(transport)),
            ),
            engineBootstrapProvider.overrideWith(_StubBootstrap.new),
            projectProvider.overrideWith(
              () => _HomeWithMissingRecentNotifier({
                'project_root': dir.path,
                'project': {'name': '缺失原片球局'},
                'video': {
                  'id': 'v1',
                  'source_path': '${dir.path}/moved.mp4',
                  'source_status': 'missing',
                  'duration_ms': 120000,
                },
                'statistics': {'must_count': 1, 'candidate_count': 2},
              }),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              locale: BheLocale.en,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              supportedLocales: BheLocalizations.supportedLocales,
              home: Scaffold(body: HomeScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // First attempt: user clicks Locate, picks different video, then CANCELS.
        await tester.ensureVisible(find.text('缺失原片球局'));
        await tester.tap(find.text('缺失原片球局'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('missing-video-locate-dialog')), findsOneWidget);
        // Verify EN dialog has zero Chinese characters (except file name itself).
        final locateTexts = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byKey(const Key('missing-video-locate-dialog')),
                matching: find.byType(Text),
              ),
            )
            .map((t) => t.data ?? '')
            .join('\n');
        expect(locateTexts, isNot(matches(_cjkRegex)));

        await tester.tap(find.byKey(const Key('missing-video-locate-confirm')));
        await tester.pumpAndSettle();

        expect(picker.openFileCalls, 1);
        expect(transport.commands, contains('relink_video_source'));
        expect(transport.commands, isNot(contains('relink_video')));
        expect(find.byKey(const Key('relink-different-video-dialog')), findsOneWidget);
        final confirmTexts = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byKey(const Key('relink-different-video-dialog')),
                matching: find.byType(Text),
              ),
            )
            .map((t) => t.data ?? '')
            .join('\n');
        expect(confirmTexts, isNot(matches(_cjkRegex)));
        expect(confirmTexts, allOf(contains('clips'), contains('review'), contains('hoop'), contains('shooter'), contains('reference photos')));

        await tester.tap(find.byKey(const Key('relink-different-video-cancel')));
        await tester.pumpAndSettle();

        expect(transport.commands, isNot(contains('relink_video')));
        expect(transport.analysisCleared, isFalse);
        expect(container.read(projectProvider).candidates, hasLength(2));

        // Second attempt: user explicitly confirms Replace and clear -> calls relink_video.
        await tester.ensureVisible(find.text('缺失原片球局').last);
        await tester.tap(find.text('缺失原片球局').last);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('missing-video-locate-confirm')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('relink-different-video-confirm')));
        await tester.pumpAndSettle();

        expect(transport.commands, contains('relink_video'));
        expect(transport.analysisCleared, isTrue);
        expect(container.read(projectProvider).candidates, isEmpty);
      },
    );

    testWidgets(
      'Import page relinkCurrentVideo uses relinkVideoSource first and guards VIDEO_SOURCE_CHANGED with confirmation',
      (tester) async {
        final dir = Directory.systemTemp.createTempSync('bhe-a1-import-');
        addTearDown(() => dir.deleteSync(recursive: true));
        final samePath = '${dir.path}/orig-virtual.mp4';
        final diffPath = '${dir.path}/other-virtual.mp4';
        final transport = _RelinkTransport(
          projectRoot: dir.path,
          missingPath: '${dir.path}/moved.mp4',
          sameVideoPath: samePath,
          differentVideoPath: diffPath,
        );
        final session = ProjectSession(EngineSession(transport));
        await session.openProject(dir.path);

        final picker = _FixedFilePicker(diffPath);
        final prevPicker = FileSelectorPlatform.instance;
        FileSelectorPlatform.instance = picker;
        addTearDown(() => FileSelectorPlatform.instance = prevPicker);

        final container = ProviderContainer(
          overrides: [
            projectSessionProvider.overrideWithValue(session),
            engineBootstrapProvider.overrideWith(_StubBootstrap.new),
          ],
        );
        addTearDown(container.dispose);

        // Open project skipping missing video locate so videoPath stays null on Import screen.
        await container.read(projectProvider.notifier).openProject(
          dir.path,
          confirmLocateMissingVideo: (_) async => false,
        );
        expect(container.read(projectProvider).videoPath, isNull);

        tester.view.physicalSize = const Size(1400, 960);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              locale: BheLocale.zh,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              supportedLocales: BheLocalizations.supportedLocales,
              home: Scaffold(body: ImportVideoScreen()),
            ),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }

        // Click "重新定位视频" button on Import screen -> different video -> cancel.
        await tester.tap(find.text('重新定位视频').first);
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(find.byKey(const Key('relink-different-video-dialog')), findsOneWidget);
        expect(find.textContaining('本场保存的参考照'), findsOneWidget);

        await tester.tap(find.byKey(const Key('relink-different-video-cancel')));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(transport.commands, isNot(contains('relink_video')));
        expect(transport.analysisCleared, isFalse);

        // Now pick the SAME original video -> relink_video_source succeeds directly without dialog.
        FileSelectorPlatform.instance = _FixedFilePicker(samePath);
        await tester.tap(find.text('重新定位视频').first);
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(find.byKey(const Key('relink-different-video-dialog')), findsNothing);
        expect(transport.commands, isNot(contains('relink_video')));
        expect(transport.analysisCleared, isFalse);
        expect(container.read(projectProvider).videoPath, samePath);
      },
    );
  });

  group('A2: rotate confirmation dialog lists full clear scope', () {
    testWidgets('shows full clear scope in zh and en (zero Chinese in en)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 960);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      for (final locale in [BheLocale.zh, BheLocale.en]) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              projectProvider.overrideWith(
                () => _AutoDetectFailImportNotifier(initialStep: 2),
              ),
            ],
            child: MaterialApp(
              locale: locale,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              supportedLocales: BheLocalizations.supportedLocales,
              home: const Scaffold(body: ImportVideoScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('import-rotate-video-button')));
        await tester.pumpAndSettle();

        final dialog = find.byKey(const Key('rotate-clear-analysis-dialog'));
        expect(dialog, findsOneWidget);
        final text = tester
            .widgetList<Text>(
              find.descendant(of: dialog, matching: find.byType(Text)),
            )
            .map((t) => t.data ?? '')
            .join('\n');
        if (locale == BheLocale.zh) {
          expect(text, allOf(contains('已审结果'), contains('投篮人归属'), contains('本场保存的参考照')));
        } else {
          expect(text, allOf(contains('review results'), contains('shooter assignments'), contains('reference photos')));
          expect(text, isNot(matches(_cjkRegex)));
        }
        await tester.tap(
          find.descendant(of: dialog, matching: find.byType(TextButton)),
        );
        await tester.pumpAndSettle();
      }
    });
  });

  group('A3: auto-detect ROI failure shows gentle localized notice', () {
    testWidgets(
      'manual auto-detect failure pushes localized notice; rotation mid-flight suppresses notice',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 960);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        // Case 1: manual click fails on same video & rotation -> shows notice.
        final container = ProviderContainer(
          overrides: [
            projectProvider.overrideWith(
              () => _AutoDetectFailImportNotifier(
                initialStep: 2,
                failWithError: true,
              ),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              locale: BheLocale.en,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              supportedLocales: BheLocalizations.supportedLocales,
              home: Scaffold(body: ImportVideoScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('import-redetect-roi-button')));
        await tester.pumpAndSettle();

        final notices = container.read(noticeProvider);
        expect(notices, isNotEmpty);
        expect(
          notices.last.title,
          'No hoop detected automatically. Drag directly on the frame to select the hoop area.',
        );
        expect(notices.last.severity, NoticeSeverity.info);

        // Case 2: rotation changed while detecting -> notice suppressed.
        final container2 = ProviderContainer(
          overrides: [
            projectProvider.overrideWith(
              () => _AutoDetectFailImportNotifier(
                initialStep: 2,
                mutateRotationDuringDetect: true,
              ),
            ),
          ],
        );
        addTearDown(container2.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container2,
            child: const MaterialApp(
              locale: BheLocale.zh,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              supportedLocales: BheLocalizations.supportedLocales,
              home: Scaffold(body: ImportVideoScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('import-redetect-roi-button')));
        await tester.pumpAndSettle();
        expect(container2.read(noticeProvider), isEmpty);
      },
    );
  });

  group('A4: review wraps around to skipped unreviewed clips before done', () {
    testWidgets(
      'skipping first clip then reviewing last wraps back to skipped clip while respecting collapsed group',
      (tester) async {
        final dir = Directory.systemTemp.createTempSync('bhe-a4-review-');
        final file = File('${dir.path}/synthetic.mp4')..writeAsBytesSync([0]);
        addTearDown(() => dir.deleteSync(recursive: true));

        final notifier = harness.FakeProject();
        notifier.initial = harness.fixture().copyWith(
          video: {'id': 'v1', 'source_path': file.path},
          videoPath: file.path,
          reviewVideoPath: file.path,
          candidates: [
            {
              ...harness.fixture().candidates[3], // c3 @ 00:36
              'tier': 'suspect',
              'review_status': 'pending',
              'likely_miss': false,
            },
            {
              ...harness.fixture().candidates[4], // c4 @ 00:45
              'tier': 'suspect',
              'review_status': 'pending',
              'likely_miss': false,
            },
            {
              ...harness.fixture().candidates[5], // c5 @ 00:54 (collapsed)
              'tier': 'suspect',
              'review_status': 'pending',
              'likely_miss': true,
            },
          ],
        );

        final player = MemoryPlayback();
        await harness.pump(
          tester,
          notifier,
          reviewScreen: ReviewScreen(playbackPlayer: Player(platformPlayer: player)),
        );

        // Start on c3 (00:36), press Z to skip to c4 (00:45).
        expect(find.text('片段 00:36'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.pumpAndSettle();
        expect(find.text('片段 00:45'), findsOneWidget);

        // Mark c4 as goal -> must wrap back to unreviewed c3 instead of "本页已审完".
        await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
        await tester.pumpAndSettle();
        expect(find.text('片段 00:36'), findsOneWidget);
        expect(find.text('本页已审完'), findsNothing);
        expect(player.state.playing, isTrue);

        // Mark c3 as missed -> no unreviewed visible left (c5 is collapsed) -> "本页已审完".
        await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
        await tester.pumpAndSettle();
        expect(find.text('本页已审完'), findsOneWidget);
        expect(player.state.playing, isFalse);
        expect(notifier.current.candidates.last['review_status'], 'pending');
      },
    );
  });

  group('A5: ProjectInfoDialog friendly VIDEO_SOURCE_CHANGED error', () {
    for (final locale in [
      BheLocale.zh,
      BheLocale.en,
      BheLocale.ja,
      BheLocale.zhHant,
    ]) {
      testWidgets('displays localized friendly message without error code in $locale', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        late BheLocalizations l10n;
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            supportedLocales: BheLocalizations.supportedLocales,
            home: Builder(
              builder: (context) {
                l10n = BheLocalizations.of(context);
                return Scaffold(
                  body: ProjectInfoDialog(
                    projectRoot: '/tmp/p',
                    initialName: 'Game',
                    initialDetails: {
                      'project': {
                        'id': 'p1',
                        'name': 'Game',
                        'root_path': '/tmp/p',
                      },
                      'videos': [
                        {
                          'id': 'v1',
                          'source_path': '/tmp/missing.mp4',
                          'exists': false,
                          'duration_ms': 60000,
                        },
                      ],
                      'analysis': const <String, dynamic>{},
                      'candidates': const {'total': 10, 'must': 4},
                      'shooter': const <String, dynamic>{},
                      'storage': const {'total_bytes': 1024, 'cleanable_bytes': 0},
                      'recent_exports': const <JsonMap>[],
                    },
                    onLoadDetails: () async => const <String, dynamic>{},
                    onRename: (_) async => true,
                    onCleanCache: () async => const <String, dynamic>{},
                    onPickVideoFile: () async => '/tmp/wrong.mp4',
                    onRelinkVideo: (_, _) async {
                      throw const EngineException(
                        'VIDEO_SOURCE_CHANGED',
                        '所选文件与原视频内容不一致，请重新选择原视频文件；如需更换为新视频，请使用重新关联功能',
                      );
                    },
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text(l10n.projectInfoRelink));
        await tester.pumpAndSettle();

        expect(find.text(l10n.projectInfoRelinkSourceChanged), findsOneWidget);
        expect(find.textContaining('VIDEO_SOURCE_CHANGED'), findsNothing);
        expect(find.textContaining('重新关联'), findsNothing);
        if (locale == BheLocale.en) {
          expect(l10n.projectInfoRelinkSourceChanged, isNot(matches(_cjkRegex)));
        }
      });
    }
  });

  group('A6: Home screen goal counts exclude unreviewed suspect clips', () {
    testWidgets(
      'Continue card counts only must tier and disables Export when only suspect clips exist; Recent card uses must_count',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        // Case 1: Only suspect clips (0 must) -> goals == 0 and Export button disabled.
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              projectProvider.overrideWith(
                () => _A6HomeNotifier(
                  candidatesList: const [
                    {'id': 'c1', 'tier': 'suspect', 'review_status': 'pending'},
                    {'id': 'c2', 'tier': 'suspect', 'review_status': 'pending'},
                    {'id': 'c3', 'tier': 'excluded', 'review_status': 'excluded'},
                  ],
                  recentList: const [
                    {
                      'project_root': '/tmp/p-recent',
                      'project': {'name': '待审球局'},
                      'video': {
                        'source_path': '/tmp/game.mp4',
                        'duration_ms': 600000,
                      },
                      'statistics': {
                        'candidate_count': 40,
                        'included_count': 40,
                        'goal_count': 0,
                        'must_count': 12,
                        'pending_count': 40,
                      },
                    },
                  ],
                ),
              ),
            ],
            child: const MaterialApp(
              locale: BheLocale.zh,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              supportedLocales: BheLocalizations.supportedLocales,
              home: Scaffold(body: HomeScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Recent card displays 12 进球 (must_count), NOT 40 进球 (included_count).
        expect(find.textContaining('12 进球 · 共 40 段'), findsOneWidget);
        expect(find.textContaining('40 进球'), findsNothing);

        // Continue card Export button is disabled when must == 0.
        final exportBtn = tester.widget<CsButton>(
          find.ancestor(
            of: find.text('导出集锦'),
            matching: find.byType(CsButton),
          ),
        );
        expect(exportBtn.onPressed, isNull);

        // Case 2: 2 must + 3 suspect -> Continue card shows 2 goals and enables Export.
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              projectProvider.overrideWith(
                () => _A6HomeNotifier(
                  candidatesList: const [
                    {'id': 'c1', 'tier': 'must', 'review_status': 'pending'},
                    {'id': 'c2', 'tier': 'must', 'review_status': 'goal'},
                    {'id': 'c3', 'tier': 'suspect', 'review_status': 'pending'},
                    {'id': 'c4', 'tier': 'suspect', 'review_status': 'pending'},
                    {'id': 'c5', 'tier': 'suspect', 'review_status': 'pending'},
                  ],
                  recentList: const [],
                ),
              ),
            ],
            child: const MaterialApp(
              locale: BheLocale.zh,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              supportedLocales: BheLocalizations.supportedLocales,
              home: Scaffold(body: HomeScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final exportBtnEnabled = tester.widget<CsButton>(
          find.ancestor(
            of: find.text('导出集锦'),
            matching: find.byType(CsButton),
          ),
        );
        expect(exportBtnEnabled.onPressed, isNotNull);
        // Goal stat shows 2 (must), NOT 5 (must + suspect).
        final goalLabel = find.text('进球');
        final goalStatColumn = find.ancestor(
          of: goalLabel,
          matching: find.byType(Column),
        ).first;
        expect(
          find.descendant(of: goalStatColumn, matching: find.text('2')),
          findsOneWidget,
        );
      },
    );
  });
}
