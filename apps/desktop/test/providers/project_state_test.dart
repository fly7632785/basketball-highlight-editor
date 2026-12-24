// test/providers/project_state_test.dart
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/widgets.dart' show Rect, Locale;

import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/engine_client.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/core/work_directory.dart';
import 'package:desktop/providers/notice_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/providers/session_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('将 ROI 后端错误转换成可操作提示', () {
    expect(
      userFacingNotice(
        const EngineException('ROI_INVALID', 'ROI_COORDINATES_INVALID'),
      ),
      (title: '检测区域无法保存', description: '请从左上向右下拖出一个有效矩形，再松开鼠标。'),
    );
    expect(
      userFacingNotice(
        const EngineException('ROI_INVALID', 'ROI_TOO_SMALL: 检测区域太小'),
      ),
      (title: '投篮分析区太小', description: '请扩大橙色区域，覆盖篮筐、篮网和球落下的位置。'),
    );
  });

  test('文件找不到、没有权限、磁盘满时给出明确说明', () {
    final missing = userFacingNotice(
      const EngineException(
        'FILE_NOT_FOUND',
        r'D:\Videos\BasketballProjects',
      ),
    );
    expect(missing.title, r'找不到文件或文件夹：D:\Videos\BasketballProjects');
    expect(missing.description, contains('重新定位视频'));

    final wrapped = userFacingNotice(
      Exception('视频预览加载失败：FILE_NOT_FOUND: /movies/game.mp4'),
    );
    expect(wrapped.title, '找不到文件或文件夹：/movies/game.mp4');

    expect(
      userFacingNotice(const EngineException('FILE_ACCESS_DENIED', '/data/project.db')).title,
      '没有权限访问：/data/project.db',
    );
    expect(
      userFacingNotice(const EngineException('DISK_FULL', '[Errno 28] No space left on device')),
      (title: '磁盘空间不足', description: '请清理磁盘空间后再试。'),
    );
  });

  test('changing work folder affects new projects and exports, and keeps the old session', () async {
    final sandbox = Directory.systemTemp.createTempSync('bhe-work-projects-');
    addTearDown(() => sandbox.deleteSync(recursive: true));
    final first = Directory('${sandbox.path}/first')..createSync();
    final second = Directory('${sandbox.path}/second')..createSync();
    final directories = WorkDirectories(
      environment: {'HOME': sandbox.path},
      executable: Platform.resolvedExecutable,
      isWindows: false,
    );
    final fake = _FakeProjectSession();
    final container = ProviderContainer(
      overrides: [
        projectSessionProvider.overrideWithValue(fake),
        engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        workDirectoriesProvider.overrideWithValue(directories),
      ],
    );
    addTearDown(container.dispose);
    final project = container.read(projectProvider.notifier);

    await directories.choose(first.path);
    await project.selectVideo('${sandbox.path}/first-source.mp4');
    final original = fake.createdProjectRoots.single;
    expect(original, startsWith('${first.path}${Platform.pathSeparator}Projects'));
    fake.restore(ProjectSessionCheckpoint(
      projectRoot: original,
      projectId: 'proj-1',
      videoId: 'vid-1',
    ));

    await directories.choose(second.path);
    expect(fake.projectRoot, original);
    await project.export('merge', outputPath: '${sandbox.path}/result.mp4');
    expect(fake.exportProjectRoot, original);
    expect(fake.exportTempDir, '${second.path}${Platform.pathSeparator}Temp');
    await project.selectVideo('${sandbox.path}/second-source.mp4');
    expect(fake.createdProjectRoots.last, startsWith('${second.path}${Platform.pathSeparator}Projects'));
    expect(fake.scannedProjectRoots, contains(
      '${first.path}${Platform.pathSeparator}Projects',
    ));
  });

  test('automatic separate export does not need Temp; unavailable manual selection blocks it', () async {
    final sandbox = Directory.systemTemp.createTempSync('bhe-separate-');
    addTearDown(() => sandbox.deleteSync(recursive: true));
    final directories = WorkDirectories(
      environment: {'HOME': sandbox.path},
      executable: Platform.resolvedExecutable,
      isWindows: false,
    );
    final temp = File('${Directory(directories.fallbackProjects).parent.path}/Temp')
      ..createSync(recursive: true)
      ..writeAsStringSync('existing file');
    final fake = _FakeProjectSession()
      ..restore(ProjectSessionCheckpoint(
        projectRoot: '${sandbox.path}/existing-project',
        projectId: 'proj-1',
      ));
    final container = ProviderContainer(overrides: [
      workDirectoriesProvider.overrideWithValue(directories),
      projectSessionProvider.overrideWithValue(fake),
      engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
    ]);
    addTearDown(container.dispose);
    final project = container.read(projectProvider.notifier);
    await project.export('separate', outputDir: '${sandbox.path}/output');
    expect(fake.exportCalls, 1);
    expect(fake.exportTempDir, isNull);
    expect(temp.readAsStringSync(), 'existing file');

    SharedPreferences.setMockInitialValues({
      workDirectoryPrefsKey: '${sandbox.path}/disconnected',
    });
    final blocked = _FakeProjectSession()..restore(fake.checkpoint());
    final other = ProviderContainer(overrides: [
      workDirectoriesProvider.overrideWithValue(directories),
      projectSessionProvider.overrideWithValue(blocked),
      engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
    ]);
    addTearDown(other.dispose);
    await other.read(projectProvider.notifier).export('separate', outputDir: '${sandbox.path}/output');
    expect(blocked.exportCalls, 0);
    expect(other.read(noticeProvider).map((notice) => notice.title),
        contains(workDirectoryUnavailable));
  });

  group('ProjectNotifier.startReview', () {
    ProviderContainer containerFor(_FakeProjectSession session) {
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(session),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('项目忙到重试用完：只写日志，不弹错误通知', () async {
      final session = _FakeProjectSession()
        ..startReviewError = const EngineException(
          'PROJECT_BUSY',
          '项目正在读取，请稍后重试',
        );
      final container = containerFor(session);
      final notifier = container.read(projectProvider.notifier);

      await notifier.startReview('candidate-1');

      expect(session.startReviewCalls, ['candidate-1']);
      expect(container.read(noticeProvider), isEmpty, reason: '只记日志');
    });

    test('其它错误照旧弹通知', () async {
      final session = _FakeProjectSession()
        ..startReviewError = const EngineException('ENGINE_ERROR', '引擎出错');
      final container = containerFor(session);

      await container.read(projectProvider.notifier).startReview('candidate-1');

      expect(container.read(noticeProvider), isNotEmpty);
    });
  });

  group('ProjectNotifier.selectVideo', () {
    ProviderContainer containerFor(_FakeProjectSession session) {
      // These cases cover the automatic project directory and its fallback;
      // keep them independent of a host-level BHE_PROJECTS_ROOT used to
      // isolate test runs from the real application data directory.
      final environment = Map<String, String>.of(Platform.environment)
        ..remove('BHE_PROJECTS_ROOT');
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(session),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
          workDirectoriesProvider.overrideWithValue(
            WorkDirectories(
              environment: environment,
              executable: Platform.resolvedExecutable,
              isWindows: Platform.isWindows,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('忙碌拒绝重定位不使新项目导入失效，写入归属新项目', () async {
      final transport = _RaceTransport();
      final session = _RaceSession(transport);
      final container = ProviderContainer(overrides: [
        projectSessionProvider.overrideWithValue(session),
        engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
      ]);
      addTearDown(container.dispose);
      final notifier = container.read(projectProvider.notifier);
      await notifier.selectVideo('/path/a.mp4');
      expect(container.read(projectProvider).videoPath, '/path/a.mp4');
      transport.createGate = Completer<void>();
      final pending = notifier.selectVideo('/path/b.mp4');
      await transport.createStarted.future;
      expect(await notifier.relinkCurrentVideo('/path/old.mp4'), isFalse);
      transport.createGate!.complete();
      await pending;
      final root = session.projectRoot!;
      expect(root, contains('/b-'));
      expect(session.videoId, 'b.mp4');
      expect(container.read(projectProvider).videoPath, '/path/b.mp4');
      await session.updateProjectSettings(name: 'renamed');
      expect(transport.lastWriteRoot, root);
    });

    test('打开失败迟到不恢复并覆盖新会话', () async {
      final transport = _RaceTransport()..openGate = Completer<void>();
      final session = _RaceSession(transport);
      session.restore(const ProjectSessionCheckpoint(projectRoot: '/old', projectId: 'old'));
      final container = ProviderContainer(overrides: [
        projectSessionProvider.overrideWithValue(session),
        engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
      ]);
      addTearDown(container.dispose);
      final pending = container.read(projectProvider.notifier).openProject('/failing');
      await transport.openStarted.future;
      session.restore(const ProjectSessionCheckpoint(projectRoot: '/new', projectId: 'new', videoId: 'new-video'));
      transport.openGate!.completeError(StateError('open failed'));
      await pending;
      expect(session.projectRoot, '/new');
      expect(session.videoId, 'new-video');
    });

    test('备用目录偏好失败和关联失败提示可复制实际项目路径', () async {
      final oldStore = SharedPreferencesStorePlatform.instance;
      SharedPreferencesStorePlatform.instance = _FailingPreferences();
      addTearDown(() => SharedPreferencesStorePlatform.instance = oldStore);
      final fake = _FakeProjectSession()
        ..createProjectErrors.add(const EngineException('FILE_ACCESS_DENIED', 'denied'))
        ..linkError = const EngineException('VIDEO_INVALID', 'invalid');
      final container = containerFor(fake);
      await container.read(projectProvider.notifier).selectVideo('/path/sample.mp4');
      final path = fake.createdProjectRoots.last;
      final notices = container.read(noticeProvider);
      final pathNotices = notices.where((n) => n.actionLabel == '复制项目路径').toList();
      expect(pathNotices, hasLength(2));
      for (final notice in pathNotices) {
        expect(notice.description, contains(path));
        expect(notice.description, contains('打开项目'));
        expect(notice.action, isNotNull);
        expect(notice.description, isNot(contains('最近项目')));
        final english = lookupBheLocalizations(const Locale('en')).text(notice.description!);
        expect(english, contains(path));
        expect(english, contains('Open project'));
      }
      String? copied;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = call.arguments['text'] as String;
        return null;
      });
      addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      pathNotices.last.action!();
      await Future<void>.delayed(Duration.zero);
      expect(copied, path);
    });

    test('关联明确失败保留项目、恢复会话并刷新最近列表', () async {
      final fake = _FakeProjectSession()
        ..linkError = const EngineException('VIDEO_INVALID', 'invalid video');
      fake.restore(
        const ProjectSessionCheckpoint(
          projectRoot: '/old',
          projectId: 'old',
          videoId: 'old-video',
        ),
      );
      final container = containerFor(fake);
      await container
          .read(projectProvider.notifier)
          .selectVideo('/path/sample.mp4');
      expect(fake.deletedRoots, isEmpty);
      expect(fake.projectRoot, '/old');
      expect(fake.videoId, 'old-video');
      expect(fake.loadRecentProjectsCalls, greaterThan(0));
      expect(container.read(projectProvider).video, isNull);
      final notices = container.read(noticeProvider);
      expect(notices.any((n) => n.title.contains('项目已保留')), isTrue);
      expect(notices.any((n) => n.title.contains('视频已加载')), isFalse);
    });

    test('关联超时保留项目并提示结果未确认', () async {
      final gate = Completer<void>();
      final fake = _FakeProjectSession()..linkGate = gate;
      fake.restore(const ProjectSessionCheckpoint(projectRoot: '/old', projectId: 'old'));
      final container = containerFor(fake);
      final pending = container.read(projectProvider.notifier).selectVideo('/path/sample.mp4');
      while (fake.linkCalls == 0) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(container.read(projectProvider).busy, isTrue);
      gate.completeError(const EngineException('ENGINE_TIMEOUT', 'link_video'));
      await pending;
      expect(fake.deletedRoots, isEmpty);
      expect(fake.projectRoot, '/old');
      expect(fake.loadRecentProjectsCalls, greaterThan(0));
      final notices = container.read(noticeProvider);
      expect(notices.map((n) => n.title), contains('导入未确认，项目已保留；稍后打开检查，请勿重复导入'));
      expect(notices.any((n) => n.title.contains('视频已加载')), isFalse);
    });

    test('创建超时提示可能已创建并刷新最近列表', () async {
      final fake = _FakeProjectSession()
        ..createProjectErrors.add(
          const EngineException('ENGINE_TIMEOUT', 'create_project'),
        );
      final container = containerFor(fake);
      await container
          .read(projectProvider.notifier)
          .selectVideo('/path/sample.mp4');
      expect(fake.deletedRoots, isEmpty);
      expect(fake.loadRecentProjectsCalls, greaterThan(0));
      expect(
        container.read(noticeProvider).map((n) => n.title),
        contains('项目可能已创建；稍后打开检查，请勿重复导入'),
      );
    });

    test('备用目录创建后关联失败仍记住目录', () async {
      final fake = _FakeProjectSession()
        ..createProjectErrors.add(
          const EngineException('FILE_ACCESS_DENIED', 'denied'),
        )
        ..linkError = const EngineException('VIDEO_INVALID', 'invalid');
      final container = containerFor(fake);
      await container
          .read(projectProvider.notifier)
          .selectVideo('/path/sample.mp4');
      final root = fallbackProjectsRoot(Platform.environment);
      expect(fake.deletedRoots, isEmpty);
      expect(container.read(projectProvider).knownProjectsRoot, root);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getStringList(recentProjectOriginsPrefsKey),
        contains(Directory(root).absolute.path),
      );
      expect(fake.loadRecentProjectsCalls, greaterThan(0));
    });

    test('空选择不创建项目', () async {
      final fake = _FakeProjectSession();
      final container = containerFor(fake);
      await container
          .read(projectProvider.notifier)
          .createProjectFromVideos([]);
      expect(fake.createdProjectRoots, isEmpty);
      expect(fake.deletedRoots, isEmpty);
    });

    test('默认项目目录建不了项目时改存到应用数据目录', () async {
      final fakeSession = _FakeProjectSession()
        ..createProjectErrors.add(
          const EngineException('FILE_NOT_FOUND', r'D:\Videos\BasketballProjects'),
        );
      final container = containerFor(fakeSession);

      await container.read(projectProvider.notifier).selectVideo('/path/sample.mp4');

      final fallback = fallbackProjectsRoot(Platform.environment);
      expect(fakeSession.createdProjectRoots, hasLength(2));
      expect(fakeSession.createdProjectRoots.first, isNot(startsWith(fallback)));
      expect(fakeSession.createdProjectRoots.last, startsWith('$fallback/sample-'));
      expect(
        fakeSession.createdProjectRoots.first.split('/').last,
        fakeSession.createdProjectRoots.last.split('/').last,
      );
      final state = container.read(projectProvider);
      expect(state.knownProjectsRoot, fallback);
      expect(state.video?['id'], 'vid-1');
      expect(
        container.read(noticeProvider).map((notice) => notice.title),
        contains(contains('已改存到 $fallback')),
      );
    });

    test('其它建项目错误不换目录，照常报错', () async {
      final fakeSession = _FakeProjectSession()
        ..createProjectErrors.add(const EngineException('DISK_FULL', 'No space left'));
      final container = containerFor(fakeSession);

      await container.read(projectProvider.notifier).selectVideo('/path/sample.mp4');

      expect(fakeSession.createdProjectRoots, hasLength(1));
      expect(container.read(projectProvider).video, isNull);
      expect(
        container.read(noticeProvider).map((notice) => notice.title),
        contains('磁盘空间不足'),
      );
    });

    test(
      '更新 videoPath/previewPath,自动 ROI 失败时记录 roiSuggestionError,push 成功 notice',
      () async {
        final fakeSession = _FakeProjectSession();
        final container = ProviderContainer(
          overrides: <Override>[
            projectSessionProvider.overrideWithValue(fakeSession),
            engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(projectProvider.notifier);
        await notifier.selectVideo('/path/sample.mp4');

        final state = container.read(projectProvider);
        expect(state.videoPath, '/path/sample.mp4');
        expect(state.previewPath, '/tmp/preview.jpg');
        expect(state.video?['id'], 'vid-1');
        // suggestRoi 默认抛错,selectVideo 内部捕获,不应阻塞导入。
        expect(state.roiSuggestionError, isNotNull);
        expect(state.roiSource, isNull);
        expect(state.candidates, isEmpty);
        // 成功 notice 已 push(取最后一条)。
        final notices = container.read(noticeProvider);
        expect(notices, isNotEmpty);
        expect(notices.last.severity, NoticeSeverity.success);
        expect(notices.last.title, contains('视频已加载'));
      },
    );

    test('创建视频项目后刷新最近项目列表', () async {
      final fakeSession = _FakeProjectSession()
        ..recentProjects = <JsonMap>[
          <String, dynamic>{
            'project_root': '/tmp/projects/sample-1',
            'project': <String, dynamic>{'name': 'sample'},
          },
        ];
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(projectProvider.notifier)
          .selectVideo('/path/sample.mp4');

      expect(fakeSession.loadRecentProjectsCalls, greaterThan(0));
      expect(
        container.read(projectProvider).recentProjects.single['project_root'],
        '/tmp/projects/sample-1',
      );
    });

    test('切换标记画面时显示处理提示', () async {
      final fakeSession = _FakeProjectSession()
        ..previewDelay = const Duration(milliseconds: 20);
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(projectProvider.notifier);
      await notifier.selectVideo('/tmp/sample.mp4');

      final refresh = notifier.refreshPreviewAt(5000);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      expect(container.read(projectProvider).previewRefreshing, isTrue);
      expect(container.read(projectProvider).busyMessage, isNull);
      await refresh;
      expect(container.read(projectProvider).previewRefreshing, isFalse);
    });

    test('自动 ROI 返回最佳帧时更新标记画面时间', () async {
      final fakeSession = _FakeProjectSession()..returnRoiSuggestion = true;
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(projectProvider.notifier)
          .selectVideo('/path/sample.mp4');

      expect(container.read(projectProvider).previewTimeMs, 4000);
    });

    test('opening an invalid project keeps the current UI state', () async {
      final fakeSession = _FakeProjectSession();
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(projectProvider.notifier);
      await notifier.selectVideo('/path/current.mp4');
      fakeSession.throwOnOpenProject = true;

      await notifier.openProject('/path/invalid-project');

      final state = container.read(projectProvider);
      expect(state.videoPath, '/path/current.mp4');
      expect(state.video?['id'], 'vid-1');
      expect(
        container.read(noticeProvider).last.severity,
        NoticeSeverity.error,
      );
    });
  });

  test(
    'startAnalysis replaces a recoverable queued job when requested',
    () async {
      final fakeSession = _FakeProjectSession()
        ..activeAnalysisJobs = <JsonMap>[
          <String, dynamic>{
            'id': 'old-job',
            'state': 'queued',
            'recovery_state': 'queued_recoverable',
            'recoverable': true,
          },
        ]
        ..retryAnalysisResult = <String, dynamic>{
          'job': <String, dynamic>{'id': 'new-job', 'state': 'queued'},
        };
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);

      final started = await container
          .read(projectProvider.notifier)
          .startAnalysis(replaceRecoverable: true);

      expect(started, isTrue);
      expect(fakeSession.retryAnalysisCalls, ['old-job']);
      expect(fakeSession.startAnalysisCalls, 0);
      expect(container.read(projectProvider).job?['id'], 'new-job');
      await Future<void>.delayed(Duration.zero);
    },
  );

  test(
    'retryAnalysis keeps the previous candidate result while the new job runs',
    () async {
      final fakeSession = _FakeProjectSession()..clearCandidatesOnRetry = true;
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(projectProvider.notifier);
      await notifier.startAnalysis();
      fakeSession.seedCandidates(<JsonMap>[
        <String, dynamic>{'id': 'old-candidate', 'review_status': 'goal'},
      ]);
      await notifier.refreshCandidates();
      expect(container.read(projectProvider).candidates, isNotEmpty);

      await notifier.retryAnalysis();

      final state = container.read(projectProvider);
      expect(state.job?['id'], 'retry-job');
      expect(state.candidates, isNotEmpty);
      expect(fakeSession.lastRetryBeforeSeconds, isNull);
      expect(fakeSession.lastRetryAfterSeconds, isNull);
    },
  );

  test('startAnalysis forwards the selected clip window', () async {
    final fakeSession = _FakeProjectSession();
    final container = ProviderContainer(
      overrides: <Override>[
        projectSessionProvider.overrideWithValue(fakeSession),
        engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
      ],
    );
    addTearDown(container.dispose);

    await container
        .read(projectProvider.notifier)
        .startAnalysis(beforeSeconds: 5, afterSeconds: 4);

    expect(fakeSession.lastStartBeforeSeconds, 5);
    expect(fakeSession.lastStartAfterSeconds, 4);
  });

  test('retryAnalysis uses the mode persisted on the previous job', () async {
    final fakeSession = _FakeProjectSession()
      ..activeAnalysisJobs = <JsonMap>[
        <String, dynamic>{
          'id': 'old-job',
          'state': 'failed',
          'checkpoint': <String, dynamic>{'mode': 'fast'},
        },
      ]
      ..retryAnalysisResult = <String, dynamic>{
        'job': <String, dynamic>{'id': 'retry-job', 'state': 'queued'},
      };
    final container = ProviderContainer(
      overrides: <Override>[
        projectSessionProvider.overrideWithValue(fakeSession),
        engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(projectProvider.notifier);
    await notifier.startAnalysis();
    await notifier.retryAnalysis();

    expect(fakeSession.lastRetryMode, 'fast');
  });

  test(
    'engine transport failure makes a running analysis recoverable',
    () async {
      final fakeSession = _FakeProjectSession();
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(projectProvider.notifier);
      await notifier.startAnalysis();
      await Future<void>.delayed(Duration.zero);
      final scope = ProjectSessionScope(
        engine: EngineSession(_ThrowingTransport()),
        projectRoot: '/tmp/project',
        videoId: 'video-1',
      );

      await notifier.pollJob('start-job', scope: scope);

      final state = container.read(projectProvider);
      expect(state.analysisRunning, isFalse);
      expect(state.job?['recoverable'], isTrue);
      expect(state.job?['recovery_state'], 'stale_recoverable');
      expect(state.job?['error_code'], 'ENGINE_EXITED');
      expect(container.read(engineBootstrapProvider).hasError, isTrue);
    },
  );

  test('transport timeout restores an attached analysis worker', () async {
    final fakeSession = _FakeProjectSession();
    final container = ProviderContainer(
      overrides: <Override>[
        projectSessionProvider.overrideWithValue(fakeSession),
        engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(projectProvider.notifier);
    await notifier.startAnalysis();
    await Future<void>.delayed(Duration.zero);

    final scope = ProjectSessionScope(
      engine: EngineSession(_RecoveringTransport()),
      projectRoot: '/tmp/project',
      videoId: 'video-1',
    );
    await notifier.pollJob('start-job', scope: scope);
    await Future<void>.delayed(Duration.zero);

    final state = container.read(projectProvider);
    expect(state.job?['state'], 'completed');
    expect(state.job?['recoverable'], isNot(true));
    expect(state.job?['recovery_state'], isNull);
    expect(
      container
          .read(noticeProvider)
          .where((notice) => notice.title.contains('ENGINE_TIMEOUT'))
          .isEmpty,
      isTrue,
    );
  });

  test(
    'cancel analysis reports cancelling until the engine reaches terminal state',
    () async {
      final fakeSession = _FakeProjectSession()
        ..cancelJobResult = <String, dynamic>{
          'job': <String, dynamic>{
            'id': 'start-job',
            'state': 'running',
            'stage': 'cancelling',
          },
        };
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(projectProvider.notifier);
      await notifier.startAnalysis();
      await Future<void>.delayed(Duration.zero);

      await notifier.cancelAnalysis();

      expect(container.read(projectProvider).job?['stage'], 'cancelling');
      expect(container.read(noticeProvider).last.title, '正在取消分析…');
      expect(container.read(noticeProvider).last.severity, NoticeSeverity.info);
    },
  );

  group('ProjectNotifier.reviewCandidate', () {
    test('reviewCandidate(id,"goal") 更新候选 status 并 push 成功 notice', () async {
      final fakeSession = _FakeProjectSession()
        ..seedCandidates(<JsonMap>[
          <String, dynamic>{'id': 'c1', 'review_status': 'pending'},
        ]);
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(projectProvider.notifier);
      await notifier.refreshCandidates();
      expect(
        container.read(projectProvider).candidates.first['review_status'],
        'pending',
      );

      await notifier.reviewCandidate('c1', 'goal');

      final state = container.read(projectProvider);
      expect(state.candidates.first['review_status'], 'goal');
      final notices = container.read(noticeProvider);
      expect(notices.last.severity, NoticeSeverity.success);
      expect(notices.last.title, '已判进球');
    });

    test('reviewCandidate(id,"rejected") push 排除 notice', () async {
      final fakeSession = _FakeProjectSession()
        ..seedCandidates(<JsonMap>[
          <String, dynamic>{'id': 'c2', 'review_status': 'pending'},
        ]);
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(projectProvider.notifier);
      await notifier.refreshCandidates();
      await notifier.reviewCandidate('c2', 'rejected');

      final state = container.read(projectProvider);
      expect(state.candidates.first['review_status'], 'rejected');
      final notices = container.read(noticeProvider);
      expect(notices.last.title, '已判未进');
    });

    test('reviewCandidate(id,"deferred") pushes a deferred notice', () async {
      final fakeSession = _FakeProjectSession()
        ..seedCandidates(<JsonMap>[
          <String, dynamic>{'id': 'c3', 'review_status': 'pending'},
        ]);
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(projectProvider.notifier);
      await notifier.refreshCandidates();
      await notifier.reviewCandidate('c3', 'deferred', reason: 'uncertain');

      final notices = container.read(noticeProvider);
      expect(notices.last.title, '已暂缓审核');
    });

    test('loadReviewHistory returns persisted review actions', () async {
      final fakeSession = _FakeProjectSession()
        ..reviewHistory = <JsonMap>[
          <String, dynamic>{
            'candidate_id': 'c4',
            'status': 'excluded',
            'reason': 'rebound',
          },
        ];
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);

      final history = await container
          .read(projectProvider.notifier)
          .loadReviewHistory('c4');

      expect(history.single['reason'], 'rebound');
    });

    test(
      'refreshStatistics stores backend statistics without requiring duration fields',
      () async {
        final fakeSession = _FakeProjectSession()
          ..statistics = <String, dynamic>{'candidate_count': 3};
        final container = ProviderContainer(
          overrides: <Override>[
            projectSessionProvider.overrideWithValue(fakeSession),
            engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
          ],
        );
        addTearDown(container.dispose);

        await container.read(projectProvider.notifier).refreshStatistics();

        expect(container.read(projectProvider).statistics, {
          'candidate_count': 3,
        });
      },
    );

    test(
      'startReview restarts timing when the candidate is revisited',
      () async {
        final fakeSession = _FakeProjectSession();
        final container = ProviderContainer(
          overrides: <Override>[
            projectSessionProvider.overrideWithValue(fakeSession),
            engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(projectProvider.notifier);
        await notifier.startReview('c1');
        await notifier.startReview('c1');
        await notifier.startReview('c2');

        expect(fakeSession.startReviewCalls, ['c1', 'c1', 'c2']);
      },
    );

    test(
      'rapid review operations are serialized without dropping input',
      () async {
        final fakeSession =
            _FakeProjectSession(reviewDelay: const Duration(milliseconds: 20))
              ..seedCandidates(<JsonMap>[
                <String, dynamic>{'id': 'c1', 'review_status': 'pending'},
                <String, dynamic>{'id': 'c2', 'review_status': 'pending'},
              ]);
        final container = ProviderContainer(
          overrides: <Override>[
            projectSessionProvider.overrideWithValue(fakeSession),
            engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
          ],
        );
        addTearDown(container.dispose);
        final notifier = container.read(projectProvider.notifier);
        await notifier.refreshCandidates();

        final first = notifier.reviewCandidate(
          'c1',
          'included',
          showNotice: false,
        );
        final second = notifier.reviewCandidate(
          'c2',
          'excluded',
          showNotice: false,
        );

        expect(await Future.wait([first, second]), [true, true]);
        expect(fakeSession.reviewCalls, ['c1', 'c2']);
        expect(
          container
              .read(projectProvider)
              .candidates
              .map((candidate) => candidate['review_status']),
          ['goal', 'excluded'],
        );
      },
    );
  });

  group('ProjectNotifier.updateClipRange', () {
    test(
      'updateClipRange 更新候选的 review_start_ms/review_end_ms 并 push 片段范围 notice',
      () async {
        final fakeSession = _FakeProjectSession()
          ..seedCandidates(<JsonMap>[
            <String, dynamic>{
              'id': 'c1',
              'review_status': 'goal',
              'review_start_ms': 0,
              'review_end_ms': 1000,
            },
          ]);
        final container = ProviderContainer(
          overrides: <Override>[
            projectSessionProvider.overrideWithValue(fakeSession),
            engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(projectProvider.notifier);
        await notifier.refreshCandidates();
        await notifier.updateClipRange('c1', 100, 900);

        final candidate = container.read(projectProvider).candidates.first;
        expect(candidate['review_start_ms'], 100);
        expect(candidate['review_end_ms'], 900);
        final notices = container.read(noticeProvider);
        expect(notices.last.title, '片段范围已更新');
      },
    );
  });

  test('export start timeout warns result is unconfirmed', () async {
    final session = _FakeProjectSession()..exportError = const EngineException('ENGINE_TIMEOUT', 'start_export');
    session.restore(const ProjectSessionCheckpoint(projectRoot: '/project', projectId: 'p', videoId: 'v'));
    final transport = _UnconfirmedExportTransport();
    session.testScope = ProjectSessionScope(engine: EngineSession(transport), projectRoot: '/project', projectId: 'p', videoId: 'v');
    final container = ProviderContainer(overrides: [
      projectSessionProvider.overrideWithValue(session),
      engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
    ]);
    addTearDown(container.dispose);
    await container.read(projectProvider.notifier).export('merge');
    expect(container.read(noticeProvider).last.title, '上次导出状态没确认，请先检查是否还在跑');
    expect(container.read(projectProvider).busy, isFalse);
    expect(container.read(projectProvider).exportStartUnconfirmed, isTrue);
    await container.read(projectProvider.notifier).export('merge');
    expect(session.exportCalls, 1);
    await container.read(projectProvider.notifier).checkUnconfirmedExport();
    expect(container.read(projectProvider).exportStartUnconfirmed, isTrue);
    transport.latest = {'id':'old-job', 'state':'completed', 'created_at':DateTime.now().toUtc().subtract(const Duration(seconds: 1)).toIso8601String()};
    await container.read(projectProvider.notifier).checkUnconfirmedExport();
    expect(container.read(projectProvider).exportStartUnconfirmed, isTrue);
    transport.latest = {'id':'new-job', 'state':'completed', 'created_at':DateTime.now().toUtc().toIso8601String()};
    await container.read(projectProvider.notifier).checkUnconfirmedExport();
    expect(container.read(projectProvider).exportStartUnconfirmed, isFalse);
    expect(container.read(projectProvider).exportJob?['id'], 'new-job');
  });

  test('unknown export remains scoped to project after reopening and notifier recreation', () async {
    final session = _FakeProjectSession()..exportError = const EngineException('ENGINE_TIMEOUT', 'start_export');
    session.restore(const ProjectSessionCheckpoint(projectRoot: '/project', projectId: 'p', videoId: 'v'));
    ProviderContainer makeContainer() => ProviderContainer(overrides: [
      projectSessionProvider.overrideWithValue(session),
      engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
    ]);
    final first = makeContainer();
    await first.read(projectProvider.notifier).export('merge');
    expect(first.read(projectProvider).exportStartUnconfirmed, isTrue);
    first.read(projectProvider.notifier).closeProject();
    session.restore(const ProjectSessionCheckpoint(projectRoot: '/other', projectId: 'other'));
    await first.read(projectProvider.notifier).openProject('/other');
    expect(first.read(projectProvider).exportStartUnconfirmed, isFalse);
    session.restore(const ProjectSessionCheckpoint(projectRoot: '/project', projectId: 'p', videoId: 'v'));
    await first.read(projectProvider.notifier).openProject('/project');
    expect(first.read(projectProvider).exportStartUnconfirmed, isTrue);
    first.dispose();
    final second = makeContainer();
    addTearDown(second.dispose);
    await second.read(projectProvider.notifier).openProject('/project');
    expect(second.read(projectProvider).exportStartUnconfirmed, isTrue);
    second.read(projectProvider.notifier).confirmUncertainExportChecked();
    expect(second.read(projectProvider).exportStartUnconfirmed, isFalse);
  });

  for (final damaged in ['json', 'record', 'missing_previous']) {
    test('damaged export guard $damaged does not block opening and is retried', () async {
      const prefKey = 'bhe.desktop.uncertain_export_starts';
      final projectKey = '/project${String.fromCharCode(0)}p';
      final otherKey = '/other${String.fromCharCode(0)}other';
      final valid = {'startedAt': DateTime.now().toUtc().toIso8601String(), 'previousId': null};
      final badRecord = damaged == 'missing_previous' ? {'startedAt': valid['startedAt']} : {'previousId': 'x'};
      final initial = damaged == 'json' ? '{broken' : jsonEncode({'bad': badRecord, otherKey: valid});
      SharedPreferences.setMockInitialValues({prefKey: initial});
      final session = _FakeProjectSession();
      session.restore(const ProjectSessionCheckpoint(projectRoot: '/project', projectId: 'p'));
      final container = ProviderContainer(overrides: [
        projectSessionProvider.overrideWithValue(session),
        engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
      ]);
      addTearDown(container.dispose);
      final notifier = container.read(projectProvider.notifier);
      expect(await notifier.openProject('/project'), isTrue);
      expect(container.read(projectProvider).exportStartUnconfirmed, isFalse);
      expect(await notifier.openProject('/project'), isTrue);
      expect(container.read(noticeProvider).where((n) => n.title == '导出状态读取异常，请自行确认输出文件'), hasLength(1));
      if (damaged != 'json') {
        session.restore(const ProjectSessionCheckpoint(projectRoot: '/other', projectId: 'other'));
        expect(await notifier.openProject('/other'), isTrue);
        expect(container.read(projectProvider).exportStartUnconfirmed, isTrue);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefKey, jsonEncode({projectKey: valid}));
      session.restore(const ProjectSessionCheckpoint(projectRoot: '/project', projectId: 'p'));
      expect(await notifier.openProject('/project'), isTrue);
      expect(container.read(projectProvider).exportStartUnconfirmed, isTrue);
    });
  }

  test('review session identity changes on reopen/create/close even for the same project', () async {
    final session = _FakeProjectSession();
    session.restore(const ProjectSessionCheckpoint(projectRoot: '/project', projectId: 'p'));
    final container = ProviderContainer(overrides: [
      projectSessionProvider.overrideWithValue(session),
      engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(projectProvider.notifier);
    expect(await notifier.openProject('/project'), isTrue);
    final first = container.read(projectProvider).reviewSessionRevision;
    expect(first, greaterThan(0));
    expect(await notifier.openProject('/project'), isTrue);
    final reopened = container.read(projectProvider).reviewSessionRevision;
    expect(reopened, greaterThan(first));
    expect(container.read(projectProvider).copyWith(busy: false).reviewSessionRevision, reopened);
    expect(await notifier.startNewProject(), isTrue);
    final created = container.read(projectProvider).reviewSessionRevision;
    expect(created, greaterThan(reopened));
    notifier.closeProject();
    expect(container.read(projectProvider).reviewSessionRevision, greaterThan(created));
  });

  test('temporary preferences initialization failure does not block opening and retries', () async {
    const prefKey = 'bhe.desktop.uncertain_export_starts';
    final key = '/project${String.fromCharCode(0)}p';
    final value = jsonEncode({key: {'startedAt': DateTime.now().toUtc().toIso8601String(), 'previousId': null}});
    SharedPreferences.setMockInitialValues({});
    final backend = _IntermittentPreferences({'flutter.$prefKey': value});
    SharedPreferencesStorePlatform.instance = backend;
    final session = _FakeProjectSession();
    session.restore(const ProjectSessionCheckpoint(projectRoot: '/project', projectId: 'p'));
    final container = ProviderContainer(overrides: [
      projectSessionProvider.overrideWithValue(session),
      engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(projectProvider.notifier);
    expect(await notifier.openProject('/project'), isTrue);
    expect(container.read(projectProvider).exportStartUnconfirmed, isFalse);
    expect(container.read(noticeProvider).where((n) => n.title == '导出状态读取异常，请自行确认输出文件'), hasLength(1));
    backend.fail = false;
    expect(await notifier.openProject('/project'), isTrue);
    expect(container.read(projectProvider).exportStartUnconfirmed, isTrue);
    expect(backend.attempts, greaterThanOrEqualTo(2));
  });

  test('export does not start when its uncertainty guard cannot be saved', () async {
    final oldStore = SharedPreferencesStorePlatform.instance;
    SharedPreferencesStorePlatform.instance = _FailingPreferences();
    addTearDown(() => SharedPreferencesStorePlatform.instance = oldStore);
    final session = _FakeProjectSession();
    session.restore(const ProjectSessionCheckpoint(projectRoot: '/project', projectId: 'p', videoId: 'v'));
    final container = ProviderContainer(overrides: [
      projectSessionProvider.overrideWithValue(session),
      engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
    ]);
    addTearDown(container.dispose);
    await container.read(projectProvider.notifier).export('merge');
    expect(session.exportCalls, 0);
    expect(container.read(noticeProvider).last.title, '导出状态保存失败，本次未开始，请重试。');
  });

  group('ProjectNotifier.saveRoi', () {
    test('Engine 拒绝保存 ROI 时返回 false', () async {
      final fakeSession = _FakeProjectSession()..throwOnSaveRoi = true;
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(projectProvider.notifier);
      await notifier.selectVideo('/path/sample.mp4');
      final saved = await notifier.saveRoi(
        const Rect.fromLTWH(0.1, 0.1, 0.3, 0.3),
      );

      expect(saved, isFalse);
      expect(container.read(projectProvider).roiSource, isNull);
    });
  });

  group('ProjectNotifier.export', () {
    test('后台导出不会锁死后续审核操作', () async {
      final fakeSession = _FakeProjectSession()
        ..seedCandidates(<JsonMap>[
          <String, dynamic>{'id': 'c-export', 'review_status': 'pending'},
        ]);
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(projectProvider.notifier);
      await notifier.refreshCandidates();
      await notifier.export('separate', outputDir: '/tmp/highlights');

      expect(container.read(projectProvider).busy, isFalse);
      expect(container.read(projectProvider).exportRunning, isTrue);

      final succeeded = await notifier.reviewCandidate(
        'c-export',
        'included',
        showNotice: false,
      );

      expect(succeeded, isTrue);
      expect(
        container.read(projectProvider).candidates.single['review_status'],
        'goal',
      );
    });
  });

  group('ProjectNotifier.deleteProject', () {
    test('删除项目后保留最近项目列表并提示成功', () async {
      final fakeSession = _FakeProjectSession();
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(projectProvider.notifier)
          .deleteProject('/tmp/project');

      expect(fakeSession.deletedRoots, ['/tmp/project']);
      expect(container.read(noticeProvider).last.title, contains('项目已删除'));
    });
  });

  test('linked recent projects survive deduplication and opening preserves their origin', () async {
    final sandbox = Directory.systemTemp.createTempSync('bhe-link-origins-');
    addTearDown(() => sandbox.deleteSync(recursive: true));
    final directories = WorkDirectories(
      environment: {'HOME': sandbox.path},
      executable: Platform.resolvedExecutable,
      isWindows: false,
    );
    final originalLibrary = '${sandbox.path}/outside';
    final original = '$originalLibrary/game';
    final linked = '${directories.legacyProjects}/link';
    final fakeSession = _FakeProjectSession()
      ..recentProjectsByRoot[directories.legacyProjects] = [
        {
          'project_root': linked,
          'canonical_project_root': original,
          'project_path_redirected': true,
        },
      ]
      ..recentProjectsByRoot[originalLibrary] = [
        {
          'project_root': original,
          'canonical_project_root': original,
          'project_path_redirected': false,
        },
      ];
    SharedPreferences.setMockInitialValues({
      recentProjectRootsPrefsKey: [originalLibrary],
    });
    final container = ProviderContainer(
      overrides: [
        projectSessionProvider.overrideWithValue(fakeSession),
        engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        workDirectoriesProvider.overrideWithValue(directories),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(projectProvider.notifier);
    await notifier.loadRecentProjects();
    expect(container.read(projectProvider).recentProjects.single['project_root'], linked);

    expect(await notifier.openProject(linked), isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(recentProjectOriginsPrefsKey), [Directory(linked).parent.path]);
    await notifier.loadRecentProjects();
    expect(container.read(projectProvider).recentProjects.single['project_root'], linked);

    // Legacy preferences could have been written by opening an alias that is no longer visible.
    fakeSession.recentProjectsByRoot.remove(directories.legacyProjects);
    await notifier.loadRecentProjects();
    expect(container.read(projectProvider).recentProjects.single['project_origin_unverified'], isTrue);
    expect(await notifier.openProject(original, rememberLibrary: false), isTrue);
    expect(prefs.getStringList(recentProjectOriginsPrefsKey), [Directory(linked).parent.path]);
    await notifier.loadRecentProjects();
    expect(container.read(projectProvider).recentProjects.single['project_origin_unverified'], isTrue);

    // An explicitly opened original directory is independent of the linked discovery.
    expect(await notifier.openProject(original), isTrue);
    fakeSession.recentProjectsByRoot[directories.legacyProjects] = [
      {
        'project_root': linked,
        'canonical_project_root': original,
        'project_path_redirected': true,
      },
    ];
    await notifier.loadRecentProjects();
    expect(container.read(projectProvider).recentProjects.single['project_root'], original);
    expect(container.read(projectProvider).recentProjects.single['project_origin_unverified'], isNull);
  });

  group('ProjectNotifier player changes', () {
    ProviderContainer playerContainer(
      _FakeProjectSession session, {
      ProjectNotifier? notifier,
    }) {
      final container = ProviderContainer(
        overrides: [
          if (notifier != null) projectProvider.overrideWith(() => notifier),
          projectSessionProvider.overrideWithValue(session),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('连续创建十二个球员并绑定，不丢弃忙碌期间提交的操作', () async {
      final session = _FakeProjectSession()
        ..playerDelay = const Duration(milliseconds: 2)
        ..seedCandidates([
          for (var i = 0; i < 12; i++) {'id': 'c$i'},
        ]);
      final container = playerContainer(session);
      final notifier = container.read(projectProvider.notifier);
      await notifier.refreshCandidates();
      final ids = await Future.wait([
        for (var index = 0; index < 12; index++)
          notifier.createPlayer('球员$index', candidateIds: ['c$index']),
      ]);
      expect(ids.toSet(), hasLength(12));
      expect(ids, isNot(contains(null)));
      expect(container.read(projectProvider).players, hasLength(12));
      expect(session.setCandidatesPlayerCalls, hasLength(12));
      expect(session.listPlayersCalls, 0);
      expect(session.listCandidatesCalls, 1);
      for (var i = 0; i < 12; i++) {
        expect(
          container.read(projectProvider).candidates[i]['player_id'],
          ids[i],
        );
      }
      expect(container.read(projectProvider).busy, isFalse);
    });

    test('单个标签仅局部更新，保留片段及缩略图信息', () async {
      final session = _FakeProjectSession()
        ..seedCandidates([
          {
            'id': 'c1',
            'preview_path': '/tmp/cover.jpg',
            'review_status': 'goal',
          },
          {'id': 'c2', 'review_status': 'pending'},
        ])
        ..players = [
          {'id': 'p1', 'name': '科比'},
        ];
      final container = playerContainer(session);
      final notifier = container.read(projectProvider.notifier);
      await notifier.refreshCandidates();
      await notifier.setCandidatePlayer('c1', 'p1');
      final candidates = container.read(projectProvider).candidates;
      expect(session.listCandidatesCalls, 1);
      expect(candidates.first['player_name'], '科比');
      expect(candidates.first['review_status'], 'goal');
      expect(candidates.first['preview_path'], '/tmp/cover.jpg');
      expect(candidates.last.containsKey('player_id'), isFalse);
      await notifier.setCandidatePlayer('c1', null);
      expect(
        container.read(projectProvider).candidates.first['player_id'],
        isNull,
      );
      expect(session.listCandidatesCalls, 1);
    });

    test('单个标签只改主标签，不静默清掉其他标签', () async {
      final session = _FakeProjectSession()
        ..seedCandidates([
          {
            'id': 'c1',
            'tags': [
              {'id': 'p1', 'name': '科比'},
              {'id': 'p2', 'name': '三分'},
            ],
          },
        ])
        ..players = [
          {'id': 'p1', 'name': '科比'},
          {'id': 'p2', 'name': '三分'},
        ];
      final container = playerContainer(session);
      final notifier = container.read(projectProvider.notifier);
      await notifier.refreshCandidates();
      await notifier.setCandidatePlayer('c1', 'p2');
      final candidate = container.read(projectProvider).candidates.first;
      expect(candidate['player_id'], 'p2');
      expect(candidate['player_name'], '三分');
      expect(
        [for (final tag in candidate['tags'] as List) tag['id']],
        ['p2', 'p1'],
        reason: 'the new tag leads; the existing one stays attached',
      );
      expect(
        [for (final tag in candidate['players'] as List) tag['id']],
        ['p2', 'p1'],
      );
      await notifier.setCandidatePlayer('c1', null);
      final cleared = container.read(projectProvider).candidates.first;
      expect(cleared['player_id'], isNull);
      expect(cleared['tags'], isEmpty);
    });

    test('保存失败不更新本地标签，后续保存仍能完成', () async {
      final session = _FakeProjectSession()
        ..seedCandidates([
          {'id': 'c1'},
        ])
        ..players = [
          {'id': 'p1', 'name': '科比'},
        ]
        ..throwOnPlayerChange = true;
      final container = playerContainer(session);
      final notifier = container.read(projectProvider.notifier);
      await notifier.refreshCandidates();
      await notifier.setCandidatePlayer('c1', 'p1');
      expect(
        container.read(projectProvider).candidates.first['player_id'],
        isNull,
      );
      expect(
        container.read(noticeProvider).last.severity,
        NoticeSeverity.error,
      );
      session.throwOnPlayerChange = false;
      await notifier.setCandidatePlayer('c1', 'p1');
      expect(
        container.read(projectProvider).candidates.first['player_name'],
        '科比',
      );
      expect(container.read(projectProvider).busy, isFalse);
    });

    test('关闭项目等待正在创建及已排队的标签保存，而不是直接返回', () async {
      final session = _FakeProjectSession()..playerGate = Completer<void>();
      final container = playerContainer(session);
      final notifier = container.read(projectProvider.notifier);
      final first = notifier.createPlayer('第一位', candidateIds: ['c1']);
      final second = notifier.createPlayer('第二位', candidateIds: ['c2']);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(projectProvider).busy, isTrue);
      final closing = notifier.closeProjectSafely();
      expect(session.resetCalls, 0);
      session.playerGate!.complete();
      expect(await first, isNotNull);
      expect(await second, isNotNull);
      expect(await closing, isTrue);
      expect(session.setCandidatesPlayerCalls, [
        ['c1'],
        ['c2'],
      ]);
      expect(session.resetCalls, 1);
      expect(container.read(projectProvider).players, isEmpty);
    });

    test('关闭项目不等待未完成的缩略图', () async {
      final session = _FakeProjectSession()..previewGate = Completer<void>();
      final container = playerContainer(session);
      final notifier = container.read(projectProvider.notifier);
      final preview = notifier.loadCandidatePreview('c1', 0);
      expect(await notifier.closeProjectSafely(), isTrue);
      expect(session.previewGate!.isCompleted, isFalse);
      session.previewGate!.complete();
      await preview;
      expect(container.read(projectProvider).candidates, isEmpty);
    });

    test('取消任务并关闭也等待已提交标签，之后才取消任务', () async {
      final session = _FakeProjectSession()..playerGate = Completer<void>();
      final scope = _ClosingScope(session);
      session.testScope = scope;
      final container = playerContainer(
        session,
        notifier: _ActiveJobNotifier(),
      );
      final notifier = container.read(projectProvider.notifier);
      final save = notifier.createPlayer('第三位', candidateIds: ['c1']);
      await Future<void>.delayed(Duration.zero);
      final closing = notifier.cancelTasksAndCloseProject();
      expect(scope.cancelled, isEmpty);
      session.playerGate!.complete();
      expect(await save, isNotNull);
      expect(await closing, isTrue);
      expect(scope.cancelled, ['job-1']);
      expect(session.resetCalls, 1);
    });

    test('导入分组只新建项目里还没有的球员', () async {
      final session = _FakeProjectSession();
      final container = playerContainer(session);
      final notifier = container.read(projectProvider.notifier);
      await notifier.createPlayer('科比');
      await notifier.importPlayers(['科比', '罗斯', '小夏']);
      await notifier.importPlayers(['小夏', '科比', '罗斯']);
      expect(
        [
          for (final player in container.read(projectProvider).players)
            player['name'],
        ],
        ['科比', '罗斯', '小夏'],
      );
      expect(container.read(projectProvider).busy, isFalse);
    });

    test('删除标签只清除关联标签，不重新拉取全部候选', () async {
      final session = _FakeProjectSession()
        ..players = [
          {'id': 'p1', 'name': '科比'},
          {'id': 'p2', 'name': '罗斯'},
        ]
        ..seedCandidates([
          {'id': 'c1', 'player_id': 'p1', 'player_name': '科比'},
          {'id': 'c2', 'player_id': 'p2', 'player_name': '罗斯'},
        ]);
      final container = playerContainer(session);
      final notifier = container.read(projectProvider.notifier);
      await notifier.refreshCandidates();
      expect(await notifier.deletePlayer('p1'), isTrue);
      expect(container.read(projectProvider).players.single['id'], 'p2');
      expect(
        container.read(projectProvider).candidates.first['player_id'],
        isNull,
      );
      expect(
        container.read(projectProvider).candidates.last['player_id'],
        'p2',
      );
      expect(session.listCandidatesCalls, 1);
      expect(session.listPlayersCalls, 0);
    });
  });

  test('批量时长跳过结尾片段时在提示中说明数量', () async {
    final fakeSession = _FakeProjectSession()
      ..seedCandidates(<JsonMap>[
        <String, dynamic>{'id': 'c1', 'review_status': 'pending'},
        <String, dynamic>{'id': 'c2', 'review_status': 'pending'},
      ])
      ..clipRangesResult = <String, dynamic>{
        'updated': 1,
        'skipped_manual': 0,
        'skipped_invalid': 1,
        'total': 2,
      };
    final container = ProviderContainer(
      overrides: <Override>[
        projectSessionProvider.overrideWithValue(fakeSession),
        engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(projectProvider.notifier);
    await notifier.refreshCandidates();

    final result = await notifier.updateClipRanges(
      candidateIds: const ['c1', 'c2'],
      beforeMs: 0,
      afterMs: 3000,
    );

    expect(result?['skipped_invalid'], 1);
    expect(
      container.read(noticeProvider).last.title,
      '已更新片段时长，1 个片段靠近视频结尾未调整',
    );
    expect(container.read(projectProvider).busy, isFalse);
  });

  group('ProjectNotifier 错误路径', () {
    test('action 抛错时 push error notice,busy 复位 false', () async {
      final fakeSession = _FakeProjectSession()
        ..throwOnReviewCandidate = true
        ..seedCandidates(<JsonMap>[
          <String, dynamic>{'id': 'c1', 'review_status': 'pending'},
        ]);
      final container = ProviderContainer(
        overrides: <Override>[
          projectSessionProvider.overrideWithValue(fakeSession),
          engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(projectProvider.notifier);
      await notifier.refreshCandidates();
      await notifier.reviewCandidate('c1', 'goal');

      final state = container.read(projectProvider);
      expect(state.busy, isFalse);
      // 候选 status 未变(fake 抛错,listCandidates 返回旧值)。
      expect(state.candidates.first['review_status'], 'pending');
      final notices = container.read(noticeProvider);
      expect(notices.last.severity, NoticeSeverity.error);
    });
  });
}

/// 测试专用 EngineBootstrap:build() 直接返回 AsyncData(true),ensure() 空操作。
class _StubEngineBootstrap extends EngineBootstrapNotifier {
  @override
  AsyncValue<bool> build() => const AsyncData<bool>(true);

  @override
  Future<void> ensure({
    String? runtimeRootOverride,
    String? pythonExecutableOverride,
  }) async {}
}

class _ActiveJobNotifier extends ProjectNotifier {
  @override
  ProjectState build() {
    super.build();
    return const ProjectState(job: {'id': 'job-1', 'state': 'running'});
  }
}

class _ClosingScope extends ProjectSessionScope {
  _ClosingScope(this.session)
    : super(
        engine: EngineSession(_NeverTransport()),
        projectRoot: '/tmp/project',
      );
  final _FakeProjectSession session;
  final List<String> cancelled = [];

  @override
  Future<JsonMap> cancelJob({required String jobId}) async {
    expect(session.setCandidatesPlayerCalls, [
      ['c1'],
    ]);
    cancelled.add(jobId);
    return {};
  }

  @override
  Future<JsonMap> waitForJob({
    required String jobId,
    Duration interval = const Duration(milliseconds: 200),
  }) async => {};
}

/// 子类化 ProjectSession(方案 A)。重写所有被 ProjectNotifier 调用的高层方法,
/// 返回预设 JsonMap;底层 engine.client 永不触达(_NeverTransport 兜底)。
class _FakeProjectSession extends ProjectSession {
  _FakeProjectSession({this.reviewDelay = Duration.zero})
    : super(EngineSession(_NeverTransport()));

  final Duration reviewDelay;
  Duration previewDelay = Duration.zero;
  Duration playerDelay = Duration.zero;
  Completer<void>? playerGate;
  Completer<void>? previewGate;
  bool throwOnPlayerChange = false;
  int listPlayersCalls = 0;
  int resetCalls = 0;
  ProjectSessionScope? testScope;

  @override
  ProjectSessionScope snapshot({bool requireVideo = false}) =>
      testScope ?? super.snapshot(requireVideo: requireVideo);

  @override
  void reset() {
    resetCalls++;
    super.reset();
  }

  @override
  Future<JsonMap> createPlayer(String name) async {
    await playerGate?.future;
    await Future<void>.delayed(playerDelay);
    final player = <String, dynamic>{
      'id': 'p${players.length + 1}',
      'name': name,
    };
    players.add(player);
    return {'player': player};
  }

  @override
  Future<JsonMap> listPlayers() async {
    listPlayersCalls++;
    return {'players': players};
  }

  @override
  Future<JsonMap> deletePlayer(String id) async {
    players.removeWhere((player) => player['id'] == id);
    return {'deleted': true};
  }

  @override
  Future<JsonMap> setCandidatePlayer({
    required String candidateId,
    String? playerId,
  }) async {
    if (throwOnPlayerChange) throw StateError('tag save failed');
    return {'updated': true};
  }

  final List<JsonMap> _candidates = <JsonMap>[];
  List<JsonMap> players = <JsonMap>[];
  List<JsonMap> reviewHistory = <JsonMap>[];
  JsonMap statistics = <String, dynamic>{};
  final List<String> startReviewCalls = <String>[];
  final List<List<String>> setCandidatesPlayerCalls = <List<String>>[];
  final List<String> retryAnalysisCalls = <String>[];
  final List<String> deletedRoots = <String>[];
  final List<String> reviewCalls = <String>[];
  int startAnalysisCalls = 0;
  double? lastStartBeforeSeconds;
  double? lastStartAfterSeconds;
  double? lastRetryBeforeSeconds;
  double? lastRetryAfterSeconds;
  List<JsonMap> activeAnalysisJobs = <JsonMap>[];
  String? lastRetryMode;
  JsonMap retryAnalysisResult = <String, dynamic>{
    'job': <String, dynamic>{'id': 'retry-job', 'state': 'queued'},
  };
  JsonMap cancelJobResult = <String, dynamic>{};
  bool throwOnReviewCandidate = false;
  bool throwOnSaveRoi = false;
  bool throwOnOpenProject = false;
  bool clearCandidatesOnRetry = false;
  bool returnRoiSuggestion = false;
  int loadRecentProjectsCalls = 0;
  List<JsonMap> recentProjects = <JsonMap>[];
  final recentProjectsByRoot = <String, List<JsonMap>>{};
  final List<String> createdProjectRoots = <String>[];
  final List<EngineException> createProjectErrors = <EngineException>[];
  EngineException? linkError;
  EngineException? exportError;
  int exportCalls = 0;
  String? exportProjectRoot;
  String? exportTempDir;
  final scannedProjectRoots = <String>[];
  Completer<void>? linkGate;
  int linkCalls = 0;

  void seedCandidates(List<JsonMap> seed) {
    _candidates
      ..clear()
      ..addAll(seed);
  }

  @override
  Future<JsonMap> createProject({
    required String name,
    required String rootPath,
    String? projectId,
    String language = 'zh-CN',
  }) async {
    createdProjectRoots.add(rootPath);
    if (createProjectErrors.isNotEmpty) throw createProjectErrors.removeAt(0);
    startAnalysisCalls++;
    return <String, dynamic>{
      'job': <String, dynamic>{'id': 'start-job', 'state': 'queued'},
    };
  }

  @override
  Future<JsonMap> deleteProject(String projectRoot) async {
    deletedRoots.add(projectRoot);
    return <String, dynamic>{'deleted': true};
  }

  @override
  Future<JsonMap> openProject(String projectRoot) async {
    if (throwOnOpenProject) throw StateError('invalid project');
    return <String, dynamic>{
      'project_root': projectRoot,
      'project': <String, dynamic>{'id': 'proj-1'},
    };
  }

  @override
  Future<List<JsonMap>> loadRecentProjects({
    required String knownRoot,
    int limit = 20,
  }) async {
    loadRecentProjectsCalls++;
    scannedProjectRoots.add(knownRoot);
    return recentProjectsByRoot[knownRoot] ?? recentProjects;
  }

  @override
  Future<JsonMap> linkVideo(String videoPath) async {
    linkCalls++;
    await linkGate?.future;
    if (linkError case final error?) throw error;
    return <String, dynamic>{
      'video': <String, dynamic>{
        'id': 'vid-1',
        'source_path': videoPath,
        'duration_ms': 5000,
        'width': 1920,
        'height': 1080,
      },
    };
  }

  @override
  Future<JsonMap> extractPreview({int timeMs = 1000, String? videoId, bool shooterCover = false}) async {
    await previewGate?.future;
    if (previewDelay > Duration.zero) await Future<void>.delayed(previewDelay);
    return <String, dynamic>{'path': '/tmp/preview.jpg'};
  }

  @override
  Future<JsonMap> suggestRoi({
    String? videoId,
    String? modelPath,
    int? startMs,
    double? sampleFps,
    double? duration,
    int? maxSamples,
    double? confidence,
  }) async {
    if (!returnRoiSuggestion) throw StateError('no roi available');
    return <String, dynamic>{
      'roi': <String, dynamic>{'x1': 400, 'y1': 200, 'x2': 900, 'y2': 900},
      'calibration': <String, dynamic>{
        'confidence': 0.8,
        'hoop_bbox': <num>[600, 400, 640, 440],
      },
      'preview_time_ms': 4000,
    };
  }

  @override
  Future<JsonMap> saveRoi({
    required num x1,
    required num y1,
    required num x2,
    required num y2,
    String? name,
    JsonMap? calibration,
    String? videoId,
  }) async {
    if (throwOnSaveRoi) throw StateError('save_roi failed');
    return <String, dynamic>{};
  }

  @override
  Future<JsonMap> startAnalysis({
    AnalysisPrepareOptions prepareOptions = const AnalysisPrepareOptions(),
    List<String>? prepareVideoIds,
    String? videoId,
    String? mode,
    double? sampleFps,
    double? windowSeconds,
    double? beforeSeconds,
    double? afterSeconds,
    int? proxyWidth,
    int? proxyHeight,
    double? proxyFps,
    String? modelPath,
  }) async {
    startAnalysisCalls++;
    lastStartBeforeSeconds = beforeSeconds;
    lastStartAfterSeconds = afterSeconds;
    return <String, dynamic>{
      'job': <String, dynamic>{'id': 'start-job', 'state': 'queued'},
    };
  }

  @override
  Future<JsonMap> retryAnalysis({
    required String jobId,
    String? mode,
    double? sampleFps,
    double? windowSeconds,
    double? beforeSeconds,
    double? afterSeconds,
    int? proxyWidth,
    int? proxyHeight,
    double? proxyFps,
    String? modelPath,
  }) async {
    retryAnalysisCalls.add(jobId);
    lastRetryMode = mode;
    lastRetryBeforeSeconds = beforeSeconds;
    lastRetryAfterSeconds = afterSeconds;
    if (clearCandidatesOnRetry) _candidates.clear();
    return retryAnalysisResult;
  }

  @override
  Future<JsonMap> cancelJob({required String jobId}) async =>
      cancelJobResult.isNotEmpty
      ? cancelJobResult
      : <String, dynamic>{
          'job': <String, dynamic>{'id': jobId, 'state': 'cancelled'},
        };

  int listCandidatesCalls = 0;

  @override
  Future<JsonMap> listCandidates() async {
    listCandidatesCalls++;
    return <String, dynamic>{
      'candidates': List<JsonMap>.from(_candidates),
      'players': List<JsonMap>.from(players),
    };
  }

  @override
  Future<JsonMap> listReviewHistory(String candidateId) async =>
      <String, dynamic>{'history': reviewHistory};

  @override
  Future<JsonMap> getStatistics() async => <String, dynamic>{
    'statistics': statistics,
  };

  /// 为「项目忙时不弹通知」用例准备的异常。
  Object? startReviewError;

  @override
  Future<JsonMap> startReview(
    String candidateId, {
    String? reviewStartedAt,
  }) async {
    startReviewCalls.add(candidateId);
    final error = startReviewError;
    if (error != null) throw error;
    return <String, dynamic>{
      'review_started_at': '2026-08-07T01:00:00.000+00:00',
    };
  }

  @override
  Future<JsonMap> reviewCandidate(
    String candidateId, {
    required String status,
    String? note,
    String? reason,
  }) async {
    reviewCalls.add(candidateId);
    await Future<void>.delayed(reviewDelay);
    if (throwOnReviewCandidate) {
      throw StateError('review_candidate failed');
    }
    final idx = _candidates.indexWhere((c) => c['id'] == candidateId);
    if (idx >= 0) {
      _candidates[idx] = <String, dynamic>{
        ..._candidates[idx],
        'review_status': status,
        'review_reason': reason,
        'note': note,
      };
    }
    return <String, dynamic>{};
  }

  @override
  Future<JsonMap> setCandidatesPlayer({
    required List<String> candidateIds,
    String? playerId,
  }) async {
    setCandidatesPlayerCalls.add(List<String>.from(candidateIds));
    return <String, dynamic>{'updated': candidateIds.length};
  }

  JsonMap clipRangesResult = <String, dynamic>{};

  @override
  Future<JsonMap> updateClipRanges({
    required List<String> candidateIds,
    required int beforeMs,
    required int afterMs,
    bool overwriteManual = false,
  }) async => clipRangesResult;

  @override
  Future<JsonMap> updateClipRange({
    required String candidateId,
    required int startMs,
    required int endMs,
  }) async {
    final idx = _candidates.indexWhere((c) => c['id'] == candidateId);
    if (idx >= 0) {
      _candidates[idx] = <String, dynamic>{
        ..._candidates[idx],
        'review_start_ms': startMs,
        'review_end_ms': endMs,
      };
    }
    return <String, dynamic>{};
  }

  @override
  Future<JsonMap> startExport({
    String mode = 'separate',
    String? outputDir,
    String? outputPath,
    String? tempDir,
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
    exportCalls++;
    exportProjectRoot = projectRoot;
    exportTempDir = tempDir;
    if (exportError != null) throw exportError!;
    return <String, dynamic>{'job': <String, dynamic>{'id': 'export-1', 'state': 'running'}};
  }

  @override
  Future<List<JsonMap>> getActiveJobs({String jobType = 'analysis'}) async =>
      jobType == 'analysis' ? activeAnalysisJobs : <JsonMap>[];

  @override
  Future<List<JsonMap>> listExports({int limit = 20}) async => <JsonMap>[];

  @override
  Stream<JsonMap> pollJob({
    required String jobId,
    Duration interval = const Duration(seconds: 1),
  }) async* {}
}

class _NeverTransport implements EngineTransport {
  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    throw StateError('unexpected engine call: $command');
  }
}

class _ThrowingTransport implements EngineTransport {
  @override
  Future<JsonMap> request(String command, JsonMap payload) {
    throw const EngineException('ENGINE_EXITED', 'Engine 已退出');
  }
}

class _RecoveringTransport implements EngineTransport {
  var _jobPolls = 0;

  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    if (command == 'get_active_jobs') {
      return <String, dynamic>{
        'jobs': <JsonMap>[
          <String, dynamic>{
            'id': 'start-job',
            'state': 'running',
            'stage': 'prepare_proxy',
            'recovery_state': 'worker_attached',
            'recoverable': false,
          },
        ],
      };
    }
    if (command == 'get_job') {
      if (_jobPolls++ == 0) {
        throw const EngineException('ENGINE_TIMEOUT', '请求处理超时：get_job');
      }
      return <String, dynamic>{
        'job': <String, dynamic>{
          'id': 'start-job',
          'state': 'completed',
          'stage': 'persist_candidates',
          'progress': 1.0,
        },
      };
    }
    throw StateError('unexpected engine call: $command');
  }
}

class _FailingPreferences extends InMemorySharedPreferencesStore {
  _FailingPreferences() : super.empty();
  @override
  Future<bool> setValue(String valueType, String key, Object value) async => false;
}

class _RaceTransport implements EngineTransport {
  Completer<void>? createGate;
  Completer<void>? openGate;
  final createStarted = Completer<void>();
  final openStarted = Completer<void>();
  String? lastWriteRoot;
  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    if (command == 'create_project') {
      if (createGate != null) {
        if (!createStarted.isCompleted) createStarted.complete();
        await createGate!.future;
      }
      return {'project': {'id': payload['name'], 'root_path': payload['root_path']}};
    }
    if (command == 'link_video') {
      return {'video': {'id': payload['video_path'].toString().split('/').last,
        'source_path': payload['video_path'], 'duration_ms': 5000, 'width': 1920, 'height': 1080}};
    }
    if (command == 'open_project') {
      openStarted.complete();
      await openGate!.future;
    }
    if (command == 'update_project_settings') lastWriteRoot = payload['project_root'] as String;
    return {};
  }
}

class _RaceSession extends ProjectSession {
  _RaceSession(_RaceTransport transport) : super(EngineSession(transport));
  @override
  Future<JsonMap> extractPreview({int timeMs = 1000, String? videoId, bool shooterCover = false}) async => {'path': '/tmp/preview.jpg'};
  @override
  Future<JsonMap> suggestRoi({String? videoId, String? modelPath, int? startMs,
      double? sampleFps, double? duration, double? confidence, int? maxSamples}) async => {};
  @override
  Future<List<JsonMap>> loadRecentProjects({required String knownRoot, int limit = 20}) async => [];
}

class _UnconfirmedExportTransport implements EngineTransport {
  JsonMap? latest;
  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    if (command == 'get_active_jobs') return {'jobs': []};
    if (command == 'get_latest_job') return {'job': latest};
    throw StateError('unexpected $command');
  }
}

class _IntermittentPreferences extends InMemorySharedPreferencesStore {
  _IntermittentPreferences(super.data) : super.withData();
  bool fail = true;
  int attempts = 0;
  @override
  Future<Map<String, Object>> getAll() async {
    attempts++;
    if (fail) throw StateError('temporary preferences failure');
    return super.getAll();
  }
}
