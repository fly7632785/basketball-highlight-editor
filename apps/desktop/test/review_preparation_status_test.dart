import 'dart:async';

import 'package:desktop/components/cs_button.dart';
import 'package:desktop/components/cs_progress_track.dart';
import 'package:desktop/core/engine_client.dart';
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tiers_ui_test.dart' as harness;

JsonMap _preparation({
  String state = 'running',
  String? phase,
  bool recoverable = false,
  int left = 183,
}) => {
  'id': 'prepare',
  'state': state,
  'stage': recoverable ? 'analysis_paused' : 'shooter_grouping',
  'recoverable': recoverable,
  'checkpoint': {
    'video_ids': ['main'],
    'video_index': 1,
    'stages': {
      'portrait_follow': {'state': 'skipped'},
      'shooter_grouping': {'state': phase ?? state},
    },
  },
  if (state == 'running' && !recoverable)
    'child': {
      'state': 'running',
      'type': 'shooter_grouping',
      'progress': (193 - left) / 193,
      'checkpoint': {'processed': 193 - left, 'total': 193},
    },
};

class _Project extends harness.FakeProject {
  _Project(JsonMap? preparation) {
    final candidates = harness.fixture().candidates;
    initial = initial.copyWith(
      analysisPrepare: preparation,
      players: [],
      candidates: [
        for (var i = 0; i < 193; i++)
          {
            ...candidates[i % candidates.length],
            'id': 'clip-$i',
            'event_time_ms': (i + 1) * 3500,
            'default_start_ms': i * 3500,
            'default_end_ms': (i + 1) * 3500,
            'tier': i == 0 ? 'must' : 'suspect',
            'review_status': i == 0 ? 'goal' : 'pending',
            'selection_status': i == 0 ? 'included' : 'pending',
            'tags': [],
          },
      ],
    );
  }

  final actions = <(String, String?)>[];

  void show(JsonMap preparation, {JsonMap? analysis}) =>
      state = state.copyWith(analysisPrepare: preparation, job: analysis);

  @override
  Future<void> updatePreparation(String action, {String? stage}) async {
    actions.add((action, stage));
  }

  @override
  Future<void> flushReviewQueue() async {}
}

const _busy = EngineException('PROJECT_BUSY', '项目正在读取，请稍后重试');
const _readFailed = EngineException('PROJECT_NOT_FOUND', '项目读取失败');

class _GroupingRead implements EngineTransport {
  EngineException? error = _busy;
  Completer<JsonMap>? firstRead;
  bool grouped = false;
  int reads = 0;

  ProjectSession get session => ProjectSession(EngineSession(this))
    ..restore(
      const ProjectSessionCheckpoint(
        projectRoot: '/synthetic-review-preparation',
        projectId: 'fixture',
        videoId: 'main',
      ),
    );

  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    if (command == 'get_latest_job') return {'job': null};
    if (command != 'list_shooters') throw UnsupportedError(command);
    reads++;
    if (reads == 1 && firstRead != null) return firstRead!.future;
    if (error case final failure?) throw failure;
    return {
      'groups': [
        if (grouped)
          {
            'id': 'fixture-group',
            'name': 'A',
            'candidate_ids': ['clip-0'],
          },
      ],
    };
  }
}

Finder _key(String key) => find.byKey(Key(key));

Finder get _export => find.descendant(
  of: _key('candidate-actions-inset'),
  matching: find.byType(CsButton),
);

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
      'courtside.sidebar_extended': false,
      'shooter_grouping_help_seen_v1': true,
    }),
  );
  for (final language in ['zh', 'en']) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'review preparation progress and waiting $language $brightness',
        (tester) async {
          final project = _Project(_preparation());
          final read = _GroupingRead();
          final english = language == 'en';
          await harness.pump(
            tester,
            project,
            locale: Locale(language),
            brightness: brightness,
            size: const Size(1440, 900),
            session: read.session,
          );
          await harness.screenshot(
            tester,
            'running-$language-${brightness.name}',
          );
          expect(read.reads, 1);
          expect(
            find.text(english ? 'You can keep reviewing' : '仍可审核'),
            findsOneWidget,
          );
          expect(
            find.text(english ? 'About 23 min left' : '剩余约 23 分钟'),
            findsOneWidget,
          );
          expect(
            find.text(english ? '10 of 193 clips processed' : '已处理 10 / 193 段'),
            findsOneWidget,
          );
          expect(
            find.text(english ? 'Waiting for shooter groups' : '正在等待投篮人分组'),
            findsOneWidget,
          );
          expect(find.textContaining('PROJECT_BUSY'), findsNothing);
          expect(_key('shooter-reload'), findsNothing);
          final status = _key('analysis-prepare-status');
          final track = find.descendant(
            of: status,
            matching: find.byType(CsProgressTrack),
          );
          expect(
            tester.widget<CsProgressTrack>(track).value,
            closeTo(10 / 193, .001),
          );
          expect(find.text(english ? 'No work needed' : '无需处理'), findsNothing);
          final keep = find.descendant(
            of: _key('inspector-keep'),
            matching: find.byType(InkWell),
          );
          expect(tester.widget<InkWell>(keep).onTap, isNotNull);
          expect(tester.widget<CsButton>(_export).onPressed, isNull);
          if (english) {
            final texts = tester.widgetList<Text>(find.byType(Text));
            expect(
              texts.map((t) => t.data ?? t.textSpan?.toPlainText()).join(' '),
              isNot(matches(RegExp(r'[\u4e00-\u9fff]'))),
            );
          }
          if (english && brightness == Brightness.light) {
            tester.view.physicalSize = const Size(1180, 720);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await harness.screenshot(tester, 'running-en-light-minimum');
            tester.view.physicalSize = const Size(690, 820);
            await tester.pumpAndSettle();
            final details = find.text('Preparation details');
            expect(
              tester.getTopLeft(details).dy,
              greaterThan(
                tester.getTopLeft(find.text('Shooter grouping')).dy + 5,
              ),
            );
            await tester.tap(details);
            await tester.pumpAndSettle();
            expect(find.text('No work needed'), findsOneWidget);
            await harness.screenshot(tester, 'running-en-light-narrow-details');
            final cancel = find.text('Cancel background tasks');
            await tester.tap(cancel);
            expect(project.actions, [('cancel', null)]);
            await tester.ensureVisible(find.text('Waiting for shooter groups'));
            await tester.pumpAndSettle();
            await harness.screenshot(tester, 'running-en-light-narrow-queue');
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'grouping completion reloads after the existing project read releases',
    (tester) async {
      final project = _Project(_preparation());
      final read = _GroupingRead();
      await harness.pump(tester, project, session: read.session);
      expect(read.reads, 1);
      project.show(_preparation(state: 'completed'));
      await tester.pump();
      expect(read.reads, 2);
      expect(_key('shooter-reload'), findsNothing);
      read
        ..error = null
        ..grouped = true;
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(read.reads, 3);
      expect(_key('shooter-show-groups'), findsOneWidget);
      expect(_key('analysis-prepare-status'), findsNothing);
      expect(tester.widget<CsButton>(_export).onPressed, isNotNull);
      expect(find.textContaining('PROJECT_BUSY'), findsNothing);
      await harness.screenshot(tester, 'refreshed-zh-dark');
    },
  );

  testWidgets(
    'late busy read after cancellation refreshes then shows a real error',
    (tester) async {
      final project = _Project(_preparation());
      final gate = Completer<JsonMap>();
      final read = _GroupingRead()..firstRead = gate;
      await harness.pump(tester, project, session: read.session);
      project.show({..._preparation(), 'stage': 'cancelling'});
      await tester.pumpAndSettle();
      expect(find.text('正在停止准备'), findsOneWidget);
      expect(find.text('取消准备'), findsNothing);
      project.show(_preparation(state: 'cancelled'));
      await tester.pump();
      read.error = _readFailed;
      gate.completeError(_busy);
      await tester.pumpAndSettle();
      expect(read.reads, 2);
      expect(find.textContaining('PROJECT_NOT_FOUND'), findsOneWidget);
      expect(_key('shooter-reload'), findsOneWidget);
      expect(_key('analysis-prepare-status'), findsNothing);
      await harness.screenshot(tester, 'real-read-error-zh-dark');
      read.error = null;
      await tester.tap(_key('shooter-reload'));
      await tester.pumpAndSettle();
      expect(read.reads, 3);
      expect(_key('shooter-reload'), findsNothing);
      expect(_key('shooter-start'), findsOneWidget);
    },
  );

  testWidgets('paused preparation and genuine errors keep their actions', (
    tester,
  ) async {
    final project = _Project(_preparation());
    final read = _GroupingRead()..error = _readFailed;
    await harness.pump(tester, project, session: read.session);
    expect(_key('shooter-reload'), findsOneWidget);
    project.show(
      _preparation(recoverable: true),
      analysis: {'state': 'running', 'type': 'analysis'},
    );
    await tester.pumpAndSettle();
    expect(find.text('后台处理已暂停'), findsOneWidget);
    expect(find.text('其他分析或导出任务正在运行'), findsNothing);
    await tester.tap(find.text('继续处理'));
    expect(project.actions.single, ('continue', null));
    expect(read.reads, 1);
    await harness.screenshot(tester, 'paused-zh-dark');
    await tester.tap(_key('preparation-details'));
    await tester.pumpAndSettle();
    final status = _key('analysis-prepare-status');
    double labelY(String text) => tester.getTopLeft(
      find.descendant(of: status, matching: find.text(text)),
    ).dy;
    await harness.screenshot(tester, 'paused-details');
    expect(labelY('竖屏跟球'), lessThan(labelY('投篮人分组')));
    await tester.tap(_key('preparation-details'));
    await tester.pumpAndSettle();
    project.show(_preparation(state: 'failed'));
    await tester.pumpAndSettle();
    expect(find.text('部分后台处理失败'), findsOneWidget);
    await tester.tap(find.text('重试此项'));
    expect(project.actions.last, ('retry', 'shooter_grouping'));
    await harness.screenshot(tester, 'preparation-failed-zh-dark');
  });

  testWidgets('remaining estimates use local seconds, minutes and hours', (
    tester,
  ) async {
    const locale = Locale('en');
    final project = _Project(_preparation(left: 2));
    await harness.pump(tester, project, locale: locale);
    expect(find.text('About 15 sec left'), findsOneWidget);
    project.show(_preparation(left: 8));
    await tester.pumpAndSettle();
    expect(find.text('About 1 min left'), findsOneWidget);
    // The same clip count needs over an hour for portrait previews.
    final portrait = _preparation(left: 193);
    (portrait['child'] as JsonMap)
      ..['type'] = 'portrait_follow'
      ..['checkpoint'] = {'processed': 0, 'total': 300};
    portrait['stage'] = 'portrait_follow';
    ((portrait['checkpoint'] as JsonMap)['stages']
        as JsonMap)['portrait_follow'] = {
      'state': 'running',
    };
    project.show(portrait);
    await tester.pumpAndSettle();
    expect(find.text('About 1 hr 20 min left'), findsOneWidget);
  });
}
