import 'dart:async';
import 'dart:io';

import 'package:desktop/core/app_log.dart';
import 'package:desktop/core/engine_client.dart';
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/core/video_segments.dart';
import 'package:desktop/providers/notice_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/providers/session_provider.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late _GameEngine engine;
  late ProviderContainer container;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    directory = Directory.systemTemp.createTempSync('bhe-queue-');
    engine = _GameEngine(directory);
    container = ProviderContainer(
      overrides: [
        projectSessionProvider.overrideWithValue(
          ProjectSession(EngineSession(engine)),
        ),
        engineBootstrapProvider.overrideWith(_StubEngineBootstrap.new),
      ],
    );
  });

  tearDown(() {
    container.dispose();
    directory.deleteSync(recursive: true);
  });

  ProjectNotifier notifier() => container.read(projectProvider.notifier);
  ProjectState state() => container.read(projectProvider);

  Future<void> settle(bool Function() done, {int attempts = 400}) async {
    for (var i = 0; i < attempts && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(done(), isTrue);
  }

  String readLog() {
    final file = appLogFileOverride!;
    return file.existsSync() ? file.readAsStringSync() : '';
  }

  void clearLog() {
    final file = appLogFileOverride!;
    if (file.existsSync()) file.deleteSync();
  }

  test('队列暂停、继续、移除各记一行', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', roi: true);
    expect(await notifier().openProject(directory.path), isTrue);
    await notifier().startAnalysisQueue(beforeSeconds: 5, afterSeconds: 2);
    await settle(() => state().analysisQueue.isEmpty && !state().busy);

    clearLog();
    await notifier().pauseAnalysisQueue();
    await notifier().resumeAnalysisQueue();
    await notifier().removeFromAnalysisQueue('v2');
    final log = readLog();
    expect(log, contains('[info] [analysis] 队列 暂停'));
    expect(log, contains('[info] [analysis] 队列 继续'));
    expect(log, contains('[info] [analysis] 队列 移除 id=v2'));
    // 反向断言：不出现完整路径。
    expect(log, isNot(contains(directory.path)));
  });

  test('#198 retries at successive boundaries without user intervention', () async {
    for (final id in ['v1', 'v2', 'v3']) {
      engine.addVideo(id, roi: true);
    }
    engine.queueBusyResponses.addAll({'v1': 1, 'v2': 1});
    await notifier().openProject(directory.path);
    await notifier().startAnalysisQueue(beforeSeconds: 5, afterSeconds: 2);
    await settle(() => state().queueFinishedCount == 1);
    expect(engine.rejectedQueueSaves, 2);
    expect(engine.started, ['v1', 'v2', 'v3']);
    expect(engine.queuesAtStart, [['v1', 'v2', 'v3'], ['v2', 'v3'], ['v3']]);
    expect(engine.queue['video_ids'], isEmpty);
  });

  test('#198 export finishing during a busy retry cannot restart the old head', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', roi: true);
    engine.queueBusyResponses['v1'] = 1;
    await notifier().openProject(directory.path);
    await notifier().startAnalysisQueue(beforeSeconds: 5, afterSeconds: 2);
    await settle(() => engine.rejectedQueueSaves == 1);
    expect(state().analysisQueue, ['v1', 'v2']);
    await notifier().export('merge', outputPath: '${directory.path}/game.mp4');
    await settle(() => state().queueFinishedCount == 1 && !state().exportRunning);
    expect(engine.commands.where((c) => c == 'start_export' || c == 'start_analysis'),
        ['start_analysis', 'start_export', 'start_analysis']);
    expect(engine.started, ['v1', 'v2']);
    expect(engine.queuesAtStart, [['v1', 'v2'], ['v2']]);
  });

  test('#198 transient busy saves the remaining queue before starting once', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', roi: true);
    engine.addVideo('v3', roi: true);
    engine.queueBusyResponses['v1'] = 1;
    await notifier().openProject(directory.path);
    await notifier().startAnalysisQueue(beforeSeconds: 5, afterSeconds: 2);
    await settle(() => engine.rejectedQueueSaves == 1);
    expect(engine.queue['video_ids'], ['v1', 'v2', 'v3']);
    expect(engine.started, ['v1']);
    await notifier().removeFromAnalysisQueue('v3');
    await notifier().pauseAnalysisQueue();
    await notifier().resumeAnalysisQueue();
    await settle(() => state().queueFinishedCount == 1);
    expect(engine.started, ['v1', 'v2']);
    expect(engine.queuesAtStart, [['v1', 'v2', 'v3'], ['v2']]);
    expect(engine.queue['video_ids'], isEmpty);
  });

  for (final last in [false, true]) {
    test('#198 refreshes the saved queue after a longer export, last=$last', () async {
      engine.addVideo('previous', roi: true);
      engine.videos.first['analysis_job'] = {'state': 'completed'};
      engine.videos.first['candidate_count'] = 63;
      engine.addVideo('v1', roi: true);
      if (!last) engine.addVideo('v2', roi: true);
      engine.queueBusyResponses['v1'] = 1;
      engine.exportGate = Completer<void>();
      await notifier().openProject(directory.path);
      await notifier().startAnalysisQueue(beforeSeconds: 5, afterSeconds: 2);
      await settle(() => engine.rejectedQueueSaves == 1);
      await notifier().export('merge', outputPath: '${directory.path}/game.mp4');
      await settle(() => engine.refreshBlockedByExport);
      expect(engine.queue['video_ids'], last ? isEmpty : ['v2']);
      expect(state().exportRunning, isTrue);
      expect(engine.started, ['v1']);
      engine.exportGate!.complete();
      await settle(() => state().queueFinishedCount == 1 && !state().analysisQueueSettling);
      expect(state().videos.map(segmentQueueStatus), everyElement(SegmentQueueStatus.completed));
      await notifier().startAnalysisQueue(beforeSeconds: 5, afterSeconds: 2);
      expect(engine.started, last ? ['v1'] : ['v1', 'v2']);
      expect(state().queuePaused, isFalse);
    });
  }

  test('#198 persistent busy pauses and can continue in the same session', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', roi: true);
    engine.queueBusyResponses['v1'] = projectBusyRetryDelays.length + 1;
    await notifier().openProject(directory.path);
    await notifier().startAnalysisQueue(beforeSeconds: 5, afterSeconds: 2);
    await settle(() => state().queuePaused && !state().analysisQueueSettling,
        attempts: 2000);
    expect(engine.rejectedQueueSaves, projectBusyRetryDelays.length + 1);
    expect(state().analysisRunning, isFalse);
    expect(state().job?['state'], 'completed');
    expect(state().queueFinishedCount, 0);
    expect(state().analysisQueue, engine.queue['video_ids']);
    expect(state().analysisQueue, ['v1', 'v2']);
    expect(container.read(noticeProvider).map((item) => item.title),
        contains('项目正在读取，请稍后重试'));
    expect(engine.started, ['v1']);
    await notifier().export('merge', outputPath: '${directory.path}/game.mp4');
    await settle(() => state().exportJob?['state'] == 'completed');
    expect(state().queuePaused, isTrue);
    expect(engine.started, ['v1']);
    await notifier().resumeAnalysisQueue();
    await settle(() => state().queueFinishedCount == 1);
    expect(engine.started, ['v1', 'v2']);
    expect(engine.queue['video_ids'], isEmpty);
  });

  test('#198 reopening skips persisted completions and permits manual reanalysis', () async {
    for (final id in ['v1', 'v2', 'v3']) {
      engine.addVideo(id, roi: true);
    }
    for (final video in [engine.videos.first, engine.videos.last]) {
      video['analysis_job'] = {'state': 'completed'};
      video['candidate_count'] = 63;
    }
    engine.queue = {'video_ids': ['v1', 'v2', 'v3'], 'before_seconds': 5, 'after_seconds': 2};
    await notifier().openProject(directory.path);
    await settle(() => engine.commands.contains('extract_preview'));
    expect(state().queuePaused, isTrue);
    expect(engine.started, isEmpty);
    await notifier().resumeAnalysisQueue();
    await settle(() => state().queueFinishedCount == 1);
    expect(engine.started, ['v2']);
    expect(engine.startPayloads.single['before_seconds'], 5.0);
    expect(engine.startPayloads.single['after_seconds'], 2.0);
    expect(engine.queue['video_ids'], isEmpty);
    notifier().activateVideo('v1');
    expect(await notifier().startAnalysis(), isTrue);
    await settle(() => !state().analysisRunning);
    expect(engine.started, ['v2', 'v1']);
  });

  test('analyses every segment with a hoop in order and skips the rest', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', roi: true);
    engine.addVideo('v3');
    expect(await notifier().openProject(directory.path), isTrue);
    expect(state().videos, hasLength(3));
    expect(state().multiVideo, isTrue);

    await notifier().startAnalysisQueue(beforeSeconds: 5, afterSeconds: 2);
    await settle(() => state().analysisQueue.isEmpty && !state().busy);

    expect(engine.started, ['v1', 'v2']);
    expect(engine.startPayloads.map((item) => item['before_seconds']), [5.0, 5.0]);
    expect(engine.startPayloads.map((item) => item['after_seconds']), [2.0, 2.0]);
    expect(engine.queue['video_ids'], isEmpty);
    expect(
      container.read(noticeProvider).map((item) => item.title),
      containsAll(['第 1 段分析完成', '第 2 段分析完成', '本轮分析完成，列表里还有没分析的段']),
    );
    expect(
      container.read(noticeProvider).map((item) => item.title),
      isNot(contains('全部视频段分析完成')),
      reason: '第 3 段还没设篮筐，不能说全部完成',
    );
  });

  test('opening a multi-video project names every segment whose source is missing', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', roi: true);
    engine.addVideo('v3', roi: true);
    engine.videos[1]['source_exists'] = false;
    engine.videos[2]['source_exists'] = false;

    await notifier().openProject(directory.path);

    expect(
      container.read(noticeProvider).map((item) => item.title),
      contains('第 2、3 段的原视频找不到，请在导入页重新定位'),
    );
  });

  test('a single-video project does not get the per-segment missing notice', () async {
    engine.addVideo('v1', roi: true);
    engine.videos[0]['source_exists'] = false;

    await notifier().openProject(directory.path);

    expect(
      container.read(noticeProvider).map((item) => item.title),
      isNot(contains('第 1 段的原视频找不到，请在导入页重新定位')),
    );
  });

  test('the queue skips segments whose source is missing and says so', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', roi: true);
    engine.addVideo('v3', roi: true);
    engine.videos[1]['source_exists'] = false;
    await notifier().openProject(directory.path);

    await notifier().startAnalysisQueue(beforeSeconds: 5, afterSeconds: 2);
    await settle(() => state().analysisQueue.isEmpty && !state().busy);

    expect(engine.started, ['v1', 'v3']);
    expect(
      container.read(noticeProvider).map((item) => item.title),
      contains('第 2 段的原视频找不到，已跳过；请在导入页重新定位后再分析'),
    );
  });

  test('a fully successful queue marks the whole queue as completed', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', roi: true);
    await notifier().openProject(directory.path);

    await notifier().startAnalysisQueue(beforeSeconds: 5, afterSeconds: 2);
    await settle(() => state().queueFinishedCount == 1 && !state().busy);

    expect(state().lastQueueAllCompleted, isTrue);
  });

  test('a failed segment ends the queue but is not reported as all completed', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', roi: true);
    engine.failing.add('v2');
    await notifier().openProject(directory.path);

    await notifier().startAnalysisQueue(beforeSeconds: 5, afterSeconds: 2);
    await settle(() => state().queueFinishedCount == 1 && !state().busy);

    expect(state().lastQueueAllCompleted, isFalse);
    final titles = container.read(noticeProvider).map((item) => item.title);
    expect(titles, isNot(contains('全部视频段分析完成')));
    expect(titles, contains('分析队列已结束，有视频段没有分析成功，请在列表里查看'));
  });

  test('this queue failing is not rescued by an earlier successful segment', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', roi: true);
    // v1 在之前已经分析成功；这次排队只有 v2，而且失败了。
    engine.videos.first['analysis_job'] = {'id': 'job-earlier', 'state': 'completed'};
    engine.failing.add('v2');
    await notifier().openProject(directory.path);

    await notifier().startAnalysisQueue(beforeSeconds: 5, afterSeconds: 2);
    await settle(() => state().queueFinishedCount == 1 && !state().busy);

    expect(engine.started, ['v2']);
    expect(state().lastQueueAllCompleted, isFalse);
  });

  test('pausing lets the running segment finish without starting the next', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', roi: true);
    engine.hold = Completer<void>();
    await notifier().openProject(directory.path);

    await notifier().startAnalysisQueue(beforeSeconds: 6, afterSeconds: 3);
    await settle(() => engine.started.length == 1);
    await notifier().pauseAnalysisQueue();
    engine.hold!.complete();
    await settle(() => state().analysisQueue.length == 1 && !state().analysisRunning);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(engine.started, ['v1']);
    expect(state().queuePaused, isTrue);
    expect(engine.queue['video_ids'], ['v2']);

    await notifier().resumeAnalysisQueue();
    await settle(() => state().analysisQueue.isEmpty && !state().busy);
    expect(engine.started, ['v1', 'v2']);
  });

  test('an export requested while the queue runs goes between two segments', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', roi: true);
    engine.hold = Completer<void>();
    await notifier().openProject(directory.path);

    await notifier().startAnalysisQueue(beforeSeconds: 6, afterSeconds: 3);
    await settle(() => state().analysisRunning && !state().busy);
    await notifier().export('merge', outputPath: '${directory.path}/game.mp4');
    expect(state().exportQueued, isTrue);
    expect(engine.commands, isNot(contains('start_export')));

    engine.hold!.complete();
    await settle(() => state().analysisQueue.isEmpty && !state().busy && !state().exportRunning);

    final order = [
      for (final command in engine.commands)
        if (command == 'start_analysis' || command == 'start_export') command,
    ];
    expect(order, ['start_analysis', 'start_export', 'start_analysis']);
    expect(engine.started, ['v1', 'v2']);
    expect(state().exportQueued, isFalse);
  });

  test('added videos reuse a continuous hoop or trust only a stable detection', () async {
    engine.addVideo('v1', roi: true, recordedAt: '2026-10-17T10:00:00Z', durationMs: 600000);
    await notifier().openProject(directory.path);
    final continuous = engine.file('part2.mp4', recordedAt: '2026-10-17T10:10:02Z');
    final unstable = engine.file('later.mp4', recordedAt: '2026-10-17T11:30:00Z', confidence: 0.3);
    final stable = engine.file('other.mp4', recordedAt: '2026-10-17T12:00:00Z', confidence: 0.82);

    await notifier().addVideos([stable, continuous, unstable]);

    expect(
      [for (final video in state().videos) video['source_path'].toString().split('/').last],
      ['v1.mp4', 'part2.mp4', 'later.mp4', 'other.mp4'],
    );
    final saved = {
      for (final entry in engine.savedRois.entries)
        engine.videoName(entry.key): (entry.value['calibration'] as Map)['source'],
    };
    expect(saved, {
      'part2.mp4': 'reused',
      'later.mp4': 'suggested',
      'other.mp4': 'auto',
    });
    final auto = engine.savedRois.entries
        .firstWhere((entry) => engine.videoName(entry.key) == 'other.mp4')
        .value;
    expect((auto['calibration'] as Map)['net_roi'], isA<Map>());
    expect(engine.suggested, ['later.mp4', 'other.mp4']);
  });

  test('confirming a part hands its hoop to the following continuous parts', () async {
    engine.addVideo('v1', roi: true, recordedAt: '2026-10-17T10:00:00Z', durationMs: 300000);
    engine.addVideo('v2', recordedAt: '2026-10-17T10:05:00Z', durationMs: 300000, source: 'suggested');
    engine.addVideo('v3', recordedAt: '2026-10-17T10:10:01Z', durationMs: 300000);
    engine.addVideo('v4', recordedAt: '2026-10-17T11:00:00Z', durationMs: 300000, source: 'suggested');
    engine.addVideo('v5', recordedAt: '2026-10-17T11:05:00Z', durationMs: 300000);
    await notifier().openProject(directory.path);
    expect(
      [for (final video in state().videos) needsHoopConfirmation(video)],
      [false, true, true, true, true],
    );

    await notifier().propagateHoopToFollowingParts('v1');

    expect(engine.savedRois.keys, ['v2', 'v3']);
    expect((engine.savedRois['v3']!['calibration'] as Map)['reused_from'], 'v2');
    expect(
      [for (final video in state().videos) needsHoopConfirmation(video)],
      [false, false, false, true, true],
    );
    await notifier().startAnalysisQueue(beforeSeconds: 6, afterSeconds: 3);
    await settle(() => state().analysisQueue.isEmpty && !state().busy);
    expect(engine.started, ['v1', 'v2', 'v3']);
  });

  test('截图四段：跳过已完成和待确认的段，确认第 2 段后再排队只分析它', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', source: 'suggested');
    engine.addVideo('v3', source: 'reused');
    engine.addVideo('v4', source: 'reused');
    engine.videos.first['analysis_job'] = {'id': 'job-earlier', 'state': 'completed'};
    engine.videos.first['candidate_count'] = 102;
    engine.hold = Completer<void>();
    await notifier().openProject(directory.path);
    expect(
      [for (final video in state().videos) segmentQueueStatus(video)],
      [
        SegmentQueueStatus.completed,
        SegmentQueueStatus.needsHoop,
        SegmentQueueStatus.ready,
        SegmentQueueStatus.ready,
      ],
    );

    await notifier().startAnalysisQueue(beforeSeconds: 3, afterSeconds: 1);
    await settle(() => state().analysisRunning && !state().busy);
    expect(engine.started, ['v3']);
    expect(state().analysisQueue, ['v3', 'v4']);

    engine.hold!.complete();
    await settle(() => state().analysisQueue.isEmpty && !state().busy);
    expect(engine.started, ['v3', 'v4']);
    expect(segmentQueueStatus(state().videos[1]), SegmentQueueStatus.needsHoop);
    List<String> titles() => [
      for (final item in container.read(noticeProvider)) item.title,
    ];
    expect(titles(), contains('本轮分析完成，列表里还有没分析的段'));
    expect(titles(), isNot(contains('全部视频段分析完成')));
    expect(state().lastQueueAllCompleted, isTrue, reason: '自动去审核的规则不变');

    notifier().activateVideo('v2');
    expect(await notifier().saveRoi(const Rect.fromLTRB(.3, .2, .6, .7)), isTrue);
    await notifier().refreshVideos();
    expect(segmentQueueStatus(state().videos[1]), SegmentQueueStatus.ready);

    await notifier().startAnalysisQueue(beforeSeconds: 3, afterSeconds: 1);
    await settle(() => state().analysisQueue.isEmpty && !state().busy);
    expect(engine.started, ['v3', 'v4', 'v2']);
    expect(titles(), contains('全部视频段分析完成'));
  });

  test('一段结束到下一段开始、以及最后刷新列表时都算这轮没结束，不能再排队', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', source: 'suggested');
    engine.addVideo('v3', source: 'reused');
    engine.addVideo('v4', source: 'reused');
    engine.videos.first['analysis_job'] = {'id': 'job-earlier', 'state': 'completed'};
    engine.hold = Completer<void>();
    await notifier().openProject(directory.path);
    await notifier().startAnalysisQueue(beforeSeconds: 3, afterSeconds: 1);
    await settle(() => state().analysisRunning && !state().busy);

    final candidates = engine.candidatesGate = Completer<void>();
    engine.hold!.complete();
    await settle(() => state().job?['state'] == 'completed');
    expect(state().analysisRunning, isFalse);
    expect(state().analysisQueueSettling, isTrue);
    expect(state().analysisQueue, ['v3', 'v4']);
    await notifier().startAnalysisQueue(beforeSeconds: 3, afterSeconds: 1);
    expect(engine.started, ['v3']);

    engine.candidatesGate = null;
    engine.hold = Completer<void>();
    candidates.complete();
    await settle(() => state().analysisRunning && !state().analysisQueueSettling);
    expect(engine.started, ['v3', 'v4']);

    final refresh = engine.openGate = Completer<void>();
    engine.hold!.complete();
    await settle(() => state().analysisQueue.isEmpty);
    expect(state().analysisQueueSettling, isTrue, reason: '队列已清空但列表还没刷新');
    await notifier().startAnalysisQueue(beforeSeconds: 3, afterSeconds: 1);
    expect(engine.started, ['v3', 'v4']);

    engine.openGate = null;
    refresh.complete();
    await settle(() => state().queueFinishedCount == 1 && !state().analysisQueueSettling);
    expect(engine.started, ['v3', 'v4']);
    expect(state().lastQueueAllCompleted, isTrue);
  });

  test('重新定位成功后段列表同步更新，篮筐仍待确认', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', source: 'suggested');
    engine.videos[1]['source_exists'] = false;
    await notifier().openProject(directory.path);
    notifier().activateVideo('v2');
    expect(segmentQueueStatus(state().videos[1]), SegmentQueueStatus.needsHoop);
    expect(state().videos[1]['source_exists'], isFalse);

    expect(await notifier().relinkCurrentVideo('${directory.path}/found.mp4'), isTrue);

    expect(state().video?['id'], 'v2');
    expect(state().videos[1]['source_exists'], isTrue);
    expect(needsHoopConfirmation(state().videos[1]), isTrue);
    expect(state().videos[0]['roi'], isNotNull, reason: '其它段不受影响');
  });

  test('重新定位成功但随后刷新列表失败时，这一段也不再显示缺原视频', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', source: 'suggested');
    engine.videos[1]['source_exists'] = false;
    await notifier().openProject(directory.path);
    notifier().activateVideo('v2');
    engine.openFails = true;

    expect(await notifier().relinkCurrentVideo('${directory.path}/found.mp4'), isTrue);

    expect(
      container.read(noticeProvider).where((item) => item.severity == NoticeSeverity.error),
      isNotEmpty,
      reason: '刷新失败照常报错',
    );
    expect(container.read(noticeProvider).map((item) => item.title), isNot(contains('视频已重新定位')));
    expect(state().videos[1]['source_exists'], isTrue);
    expect(needsHoopConfirmation(state().videos[1]), isTrue, reason: '篮筐仍待确认');
    expect(state().videos[0]['roi'], isNotNull);
    expect(state().videos[0]['source_exists'], isTrue);
  });

  test('resuming after a restart replaces the interrupted job', () async {
    engine.addVideo('v1', roi: true);
    engine.addVideo('v2', roi: true);
    engine.jobs['job-old'] = {
      'id': 'job-old',
      'type': 'analysis',
      'state': 'running',
      'video_id': 'v1',
      'stale': true,
    };
    engine.queue = {'video_ids': ['v1', 'v2'], 'before_seconds': 6, 'after_seconds': 3};
    await notifier().openProject(directory.path);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(state().queuePaused, isTrue);

    await notifier().resumeAnalysisQueue();
    await settle(() => state().analysisQueue.isEmpty && !state().busy);
    expect(engine.jobs['job-old']!['state'], 'cancelled');
    expect(engine.started, ['v1', 'v2']);
  });

  test('recording time helpers', () {
    JsonMap video(String? recordedAt, String name, {int duration = 60000}) => {
      'recorded_at': recordedAt,
      'source_path': '/v/$name',
      'duration_ms': duration,
      'width': 1920,
      'height': 1440,
    };
    final videos = [
      video(null, 'b.mp4'),
      video('2026-10-17T10:05:00Z', 'z.mp4'),
      video('2026-10-17T10:00:00Z', 'y.mp4'),
      video(null, 'a.mp4'),
    ]..sort(compareByRecordingTime);
    expect(
      [for (final item in videos) item['source_path']],
      ['/v/y.mp4', '/v/z.mp4', '/v/a.mp4', '/v/b.mp4'],
    );
    final first = video('2026-10-17T10:00:00Z', 'a.mp4', duration: 300000);
    expect(continuesRecording(first, video('2026-10-17T10:05:04Z', 'b.mp4')), isTrue);
    expect(continuesRecording(first, video('2026-10-17T10:06:00Z', 'b.mp4')), isFalse);
    expect(continuesRecording(first, {...video('2026-10-17T10:05:00Z', 'b.mp4'), 'width': 1280}), isFalse);
    expect(continuesRecording(first, video(null, 'b.mp4')), isFalse);
    expect(reliableRoiSuggestion({'confidence': 0.6, 'stability': 0.8}), isTrue);
    expect(reliableRoiSuggestion({'confidence': 0.6, 'stability': 0.3}), isFalse);
    expect(reliableRoiSuggestion({'confidence': 0.2, 'stability': 1.0}), isFalse);
  });
}

class _StubEngineBootstrap extends EngineBootstrapNotifier {
  @override
  AsyncValue<bool> build() => const AsyncData<bool>(true);

  @override
  Future<void> ensure({
    String? runtimeRootOverride,
    String? pythonExecutableOverride,
  }) async {}
}

/// 用内存状态模拟引擎：一次只跑一个任务，get_job 在 [hold] 放行前保持 running。
class _GameEngine implements EngineTransport {
  _GameEngine(this.directory);

  final Directory directory;
  final List<JsonMap> videos = [];
  final Map<String, JsonMap> files = {};
  final Map<String, JsonMap> jobs = {};
  final Map<String, JsonMap> savedRois = {};
  final List<String> commands = [];
  final List<String> started = [];
  final List<List<String>> queuesAtStart = [];
  final queueBusyResponses = <String, int>{};
  int rejectedQueueSaves = 0;
  final List<JsonMap> startPayloads = [];
  final List<String> suggested = [];
  JsonMap queue = {'video_ids': <String>[], 'before_seconds': 6, 'after_seconds': 3};
  Completer<void>? hold;
  final failing = <String>{};
  /// 卡住读候选 / 刷新列表，模拟一段结束到下一段开始之间的空档。
  Completer<void>? candidatesGate;
  Completer<void>? openGate;
  Completer<void>? exportGate;
  bool refreshBlockedByExport = false;
  bool openFails = false;

  String _path(String name) => '${directory.path}/$name';

  void addVideo(
    String id, {
    bool roi = false,
    String? recordedAt,
    int durationMs = 300000,
    String? source,
  }) {
    final path = _path('$id.mp4');
    File(path).writeAsStringSync('video');
    videos.add({
      'id': id,
      'source_path': path,
      'source_exists': true,
      'duration_ms': durationMs,
      'width': 1920,
      'height': 1440,
      'recorded_at': recordedAt,
      'analysis_start_ms': 0,
      'analysis_end_ms': durationMs,
      'roi': roi || source != null ? _roi({'source': source ?? 'manual'}) : null,
      'analysis_job': null,
      'candidate_count': 0,
    });
  }

  String file(String name, {String? recordedAt, double confidence = 0.9}) {
    final path = _path(name);
    File(path).writeAsStringSync('video');
    files[path] = {
      'source_path': path,
      'duration_ms': 300000,
      'width': 1920,
      'height': 1440,
      'recorded_at': recordedAt,
      'confidence': confidence,
    };
    return path;
  }

  String videoName(String id) => videos
      .firstWhere((video) => video['id'] == id)['source_path']
      .toString()
      .split('/')
      .last;

  JsonMap _roi(JsonMap calibration) => {
    'x1': 700,
    'y1': 300,
    'x2': 1260,
    'y2': 1000,
    'calibration': calibration,
  };

  JsonMap _context() => {
    'project_root': directory.path,
    'project': {'id': 'project-1', 'name': '周六比赛'},
    'analysis_mode': 'standard',
    'workflow_draft': null,
    'video': videos.isEmpty ? null : videos.first,
    'roi': videos.isEmpty ? null : videos.first['roi'],
    'videos': videos,
    'analysis_queue': queue,
    'statistics': <String, dynamic>{},
  };

  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    commands.add(command);
    switch (command) {
      case 'open_project':
        if (jobs.values.any((j) => j['type'] == 'export' && j['state'] == 'running')) {
          refreshBlockedByExport = true;
          throw const EngineException('PROJECT_BUSY', '项目正在导出，请等待完成或取消');
        }
        if (openGate != null) await openGate!.future;
        if (openFails) throw StateError('ENGINE_TIMEOUT');
        return _context();
      case 'relink_video_source':
        final index = videos.indexWhere((item) => item['id'] == payload['video_id']);
        videos[index] = {
          ...videos[index],
          'source_path': payload['new_path'],
          'source_exists': true,
          'source_status': 'linked',
        };
        return {'video': {...videos[index]}..remove('roi')};
      case 'relink_video':
        final index = videos.indexWhere((item) => item['id'] == payload['video_id']);
        videos[index] = {...videos[index], 'source_exists': true};
        return {'video': {...videos[index]}..remove('roi')};
      case 'set_analysis_queue':
        final head = started.lastOrNull;
        final busyResponses = queueBusyResponses[head] ?? 0;
        if (head != null && busyResponses > 0) {
          queueBusyResponses[head] = busyResponses - 1;
          rejectedQueueSaves++;
          throw const EngineException('PROJECT_BUSY', '项目正在读取，请稍后重试');
        }
        queue = {
          'video_ids': List<String>.from(payload['video_ids'] as List),
          'before_seconds': payload['before_seconds'],
          'after_seconds': payload['after_seconds'],
        };
        return {'analysis_queue': queue};
      case 'start_analysis':
      case 'start_export':
        if (jobs.values.any((job) => job['state'] == 'running')) {
          throw StateError('JOB_ALREADY_RUNNING');
        }
        final id = 'job-${jobs.length + 1}';
        final videoId = payload['video_id']?.toString();
        jobs[id] = {
          'id': id,
          'type': command == 'start_export' ? 'export' : 'analysis',
          'state': 'running',
          'video_id': videoId,
        };
        if (command == 'start_analysis') {
          queuesAtStart.add(List<String>.from(queue['video_ids'] as List));
          started.add(videoId!);
          startPayloads.add(payload);
        }
        return {'job': {'id': id, 'state': 'queued'}};
      case 'get_job':
        final job = jobs[payload['job_id']]!;
        if (job['type'] == 'export') await exportGate?.future;
        if (job['type'] == 'export' || hold == null || hold!.isCompleted) {
          final outcome = failing.contains(job['video_id']) ? 'failed' : 'completed';
          job['state'] = outcome;
          final index = videos.indexWhere((item) => item['id'] == job['video_id']);
          if (index >= 0) {
            videos[index] = {
              ...videos[index],
              'analysis_job': {'id': job['id'], 'state': outcome},
            };
          }
        }
        return {'job': Map<String, dynamic>.from(job)};
      case 'inspect_video':
        return Map<String, dynamic>.from(files[payload['video_path']]!);
      case 'link_video':
        final metadata = files[payload['video_path']]!;
        final video = <String, dynamic>{
          ...metadata,
          'id': 'v${videos.length + 1}',
          'source_exists': true,
          'roi': null,
          'analysis_job': null,
          'candidate_count': 0,
        }..remove('confidence');
        videos.add(video);
        return {'video': video};
      case 'suggest_roi':
        final video = videos.firstWhere((item) => item['id'] == payload['video_id']);
        final name = videoName(video['id'].toString());
        suggested.add(name);
        final confidence = files[video['source_path']]!['confidence'];
        return {
          'roi': {'x1': 700, 'y1': 300, 'x2': 1260, 'y2': 1000},
          'calibration': {
            'source': 'auto_hoop_model',
            'confidence': confidence,
            'stability': 0.9,
            'hoop_bbox': [960, 560, 1000, 610],
          },
        };
      case 'save_roi':
        final videoId = payload['video_id'].toString();
        savedRois[videoId] = payload;
        videos.firstWhere((item) => item['id'] == videoId)['roi'] = _roi(
          Map<String, dynamic>.from(payload['calibration'] as Map),
        );
        return {'roi': payload};
      case 'list_candidates':
        if (candidatesGate != null) await candidatesGate!.future;
        return {'candidates': <dynamic>[], 'players': <dynamic>[]};
      case 'get_statistics':
        return {'statistics': <String, dynamic>{}};
      case 'list_exports':
        return {'exports': <dynamic>[]};
      case 'get_active_jobs':
        return {
          'jobs': [
            for (final job in jobs.values)
              if (job['state'] == 'running' && job['type'] == 'analysis')
                {...job, 'recovery_state': job['stale'] == true ? 'stale_recoverable' : 'worker_attached'},
          ],
        };
      case 'cancel_job':
        jobs[payload['job_id']]!['state'] = 'cancelled';
        return {'job': jobs[payload['job_id']]};
      case 'get_latest_job':
        return {'job': null};
      case 'get_analysis_mode':
        return {'mode': 'standard'};
      case 'extract_preview':
        return {'path': '${directory.path}/preview.jpg'};
      default:
        return <String, dynamic>{};
    }
  }
}
