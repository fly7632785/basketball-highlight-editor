import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/components/cs_button.dart';
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/features/import_video/import_video_screen.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 最小窗口 1180×720 去掉侧栏和顶栏后的内容区。
const _minContent = Size(1104, 688);

const _note = Key('import-queue-readiness');
const _action = Key('import-queue-readiness-action');
const _analyzeAll = Key('import-analyze-all');
const _queueStatus = Key('import-queue-status');

JsonMap _part(
  String id, {
  String? hoop,
  String? job,
  int candidates = 0,
  bool exists = true,
}) => {
  'id': id,
  'source_path': '/v/$id.mp4',
  'source_exists': exists,
  'duration_ms': 300000,
  'width': 1920,
  'height': 1440,
  'roi': hoop == null
      ? null
      : {
          'x1': 700,
          'y1': 300,
          'x2': 1260,
          'y2': 1000,
          'calibration': {'source': hoop},
        },
  'analysis_job': job == null ? null : {'state': job},
  'candidate_count': candidates,
};

/// 用户截图里的四段：第 1 段已完成，第 2 段自动识别待确认，第 3、4 段沿用篮筐。
List<JsonMap> _screenshotParts() => [
  _part('v1', hoop: 'manual', job: 'completed', candidates: 102),
  _part('v2', hoop: 'suggested'),
  _part('v3', hoop: 'reused'),
  _part('v4', hoop: 'reused'),
];

class _PartsNotifier extends ProjectNotifier {
  _PartsNotifier(
    this.parts, {
    this.queue = const [],
    this.job,
    this.paused = false,
    this.exportJob,
    this.settling = false,
  });

  final List<JsonMap> parts;
  final List<String> queue;
  final JsonMap? job;
  final bool paused;
  final bool settling;
  final JsonMap? exportJob;
  final queued = <(double, double)>[];
  final preparationOptions = <AnalysisPrepareOptions>[];
  final activated = <String>[];
  final relinked = <String>[];

  @override
  ProjectState build() => ProjectState(
    video: {
      for (final entry in parts.first.entries)
        if (entry.key != 'roi' && entry.key != 'analysis_job') entry.key: entry.value,
    },
    videoPath: '/v/v1.mp4',
    videos: parts,
    analysisQueue: queue,
    queuePaused: paused,
    analysisQueueSettling: settling,
    job: job,
    exportJob: exportJob,
  );

  /// 模拟重新定位成功：原视频找回来了，篮筐仍待确认。
  @override
  Future<bool> relinkCurrentVideo(
    String path, {
    Future<bool> Function()? confirmReplaceDifferentVideo,
  }) async {
    relinked.add(path);
    state = state.copyWith(
      // 空路径：测试里不打开真实播放器。
      video: {...?state.video, 'source_path': ''},
      videoPath: '',
      videos: [
        for (final video in state.videos)
          video['source_exists'] == false ? {...video, 'source_exists': true} : video,
      ],
    );
    return true;
  }

  @override
  Future<Map<String, dynamic>?> loadWorkflowDraft() async => null;

  @override
  Future<void> startAnalysisQueue({
    required double beforeSeconds,
    required double afterSeconds,
    AnalysisPrepareOptions prepareOptions = const AnalysisPrepareOptions(),
  }) async {
    queued.add((beforeSeconds, afterSeconds));
    preparationOptions.add(prepareOptions);
  }

  @override
  void activateVideo(String videoId) => activated.add(videoId);
}

class _Picker extends FileSelectorPlatform {
  int picks = 0;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    picks++;
    return XFile('/v/found/v2.mp4');
  }
}

_Picker _usePicker() {
  final picker = _Picker();
  final previous = FileSelectorPlatform.instance;
  FileSelectorPlatform.instance = picker;
  addTearDown(() => FileSelectorPlatform.instance = previous);
  return picker;
}

bool _rowEditEnabled(WidgetTester tester, String id) =>
    tester.widget<CsButton>(find.byKey(ValueKey('video-segment-edit-$id'))).onPressed != null;

Future<_PartsNotifier> _pump(
  WidgetTester tester,
  _PartsNotifier notifier, {
  String language = 'zh',
  Size size = const Size(1200, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [projectProvider.overrideWith(() => notifier)],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: Locale(language),
        supportedLocales: BheLocalizations.supportedLocales,
        localizationsDelegates: BheLocalizations.localizationsDelegates,
        home: const Scaffold(body: ImportVideoScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return notifier;
}

String _noteText(WidgetTester tester) => tester
    .widgetList<Text>(find.descendant(of: find.byKey(_note), matching: find.byType(Text)))
    .map((text) => text.data)
    .join('\n');

bool _enabled(WidgetTester tester, Key key) =>
    tester.widget<CsButton>(find.byKey(key)).onPressed != null;

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
    }),
  );

  testWidgets('analysis options are independent and freeze for the batch', (tester) async {
    final notifier = await _pump(tester, _PartsNotifier(_screenshotParts()), language: 'en');
    final portrait = find.byKey(const Key('prepare-portrait'));
    final grouping = find.byKey(const Key('prepare-shooter'));
    expect(tester.widget<CheckboxListTile>(portrait).value, isFalse);
    expect(tester.widget<CheckboxListTile>(grouping).value, isFalse);
    await tester.ensureVisible(portrait);
    await tester.tap(portrait);
    await tester.pump();
    expect(tester.widget<CheckboxListTile>(portrait).value, isTrue);
    expect(tester.widget<CheckboxListTile>(grouping).value, isFalse);
    expect(find.text('Export unlocks once analysis and background tasks finish.'), findsOneWidget);
    await tester.ensureVisible(grouping);
    await tester.tap(grouping);
    await tester.pump();
    await tester.tap(find.byKey(_analyzeAll));
    await tester.pump();
    expect(notifier.preparationOptions.single.toJson(), {
      'portrait_follow': true, 'shooter_grouping': true,
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('截图四段：开始前说清只分析第 3、4 段，第 2 段待确认', (tester) async {
    final notifier = await _pump(tester, _PartsNotifier(_screenshotParts()));

    expect(find.text('分析已就绪的 2 段'), findsOneWidget);
    expect(_noteText(tester), '2 段已就绪\n第 2 段待确认篮筐，本次暂不分析\n确认第 2 段篮筐');
    expect(find.text('已完成 · 102 个片段'), findsOneWidget);

    await tester.tap(find.byKey(_analyzeAll));
    await tester.pump();
    expect(notifier.queued, [(3.0, 1.0)]);

    await tester.tap(find.byKey(_action));
    await tester.pumpAndSettle();
    expect(notifier.activated, ['v2'], reason: '走现有「确认篮筐」编辑路径，不自动确认');
  });

  testWidgets('第 3 段在跑、第 4 段排队时，第 2 段为什么没排上仍然看得到', (tester) async {
    final notifier = await _pump(tester, _PartsNotifier(_screenshotParts()));
    final edit = find.byKey(const ValueKey('video-segment-edit-v2'));
    final mouse = await tester.startGesture(
      tester.getCenter(edit),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(const Duration(milliseconds: 220));
    notifier.state = notifier.state.copyWith(
      analysisQueue: const ['v3', 'v4'],
      job: const {'id': 'job-3', 'video_id': 'v3', 'state': 'running', 'progress': .4},
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await mouse.up();
    await tester.pump();
    expect(notifier.activated, isEmpty);

    expect(_noteText(tester), '第 2 段待确认篮筐，本次暂不分析\n本轮分析结束后可确认第 2 段');
    expect(find.byKey(_action), findsNothing, reason: '分析中进入配置会卡在下一步/返回都灰掉的页面');
    expect(_rowEditEnabled(tester, 'v2'), isFalse, reason: '行内「确认篮筐」同样不能进入');
    expect(find.text('分析中 40%'), findsOneWidget);
    expect(find.text('排队中'), findsOneWidget);
    expect(find.text('未分析'), findsOneWidget);
    expect(find.text('正在排队分析'), findsOneWidget, reason: '页脚显示队列状态，不再写「分析已就绪的 2 段」');
    expect(find.text('分析已就绪的 2 段'), findsNothing);
    expect(find.byKey(_analyzeAll), findsNothing, reason: '队列在跑时不能再排一次，页脚只显示状态');
    expect(
      find.descendant(of: find.byKey(_queueStatus), matching: find.text('正在排队分析')),
      findsOneWidget,
    );

    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(notifier.activated, isEmpty);

    // 这一轮跑完（队列清空、没有任务在跑），确认入口恢复。
    notifier.state = notifier.state.copyWith(
      analysisQueue: const [],
      job: const {'id': 'job-4', 'video_id': 'v4', 'state': 'completed'},
      videos: [
        for (final video in notifier.state.videos)
          video['id'] == 'v3' || video['id'] == 'v4'
              ? {...video, 'analysis_job': {'state': 'completed'}}
              : video,
      ],
    );
    await tester.pumpAndSettle();
    expect(_noteText(tester), '暂时没有可分析的段\n第 2 段待确认篮筐，本次暂不分析\n确认第 2 段篮筐');
    expect(_rowEditEnabled(tester, 'v2'), isTrue);
    await tester.tap(find.byKey(_action));
    await tester.pumpAndSettle();
    expect(notifier.activated, ['v2']);
    expect(notifier.queued, isEmpty);
  });

  testWidgets('队列暂停、没有任务在跑时可以去确认第 2 段，页脚显示已暂停', (tester) async {
    final notifier = await _pump(
      tester,
      _PartsNotifier(_screenshotParts(), queue: const ['v4'], paused: true),
    );
    expect(_noteText(tester), '第 2 段待确认篮筐，本次暂不分析\n确认第 2 段篮筐');
    expect(
      find.descendant(of: find.byKey(_queueStatus), matching: find.text('队列已暂停')),
      findsOneWidget,
    );
    expect(find.byKey(_analyzeAll), findsNothing);
    await tester.tap(find.byKey(_action));
    await tester.pumpAndSettle();
    expect(notifier.activated, ['v2']);
  });

  testWidgets('最后一段刚结束、列表还没刷新：页脚只显示分析中，不给就绪数和按钮', (tester) async {
    await _pump(
      tester,
      _PartsNotifier(
        _screenshotParts(),
        settling: true,
        job: const {'id': 'job-4', 'video_id': 'v4', 'state': 'completed'},
      ),
    );
    expect(
      find.descendant(of: find.byKey(_queueStatus), matching: find.text('分析中')),
      findsOneWidget,
    );
    expect(find.byKey(_analyzeAll), findsNothing);
    expect(find.textContaining('已就绪'), findsNothing);
    expect(_noteText(tester), '第 2 段待确认篮筐，本次暂不分析\n本轮分析结束后可确认第 2 段');
  });

  testWidgets('导出进行中只说明导出结束后可确认', (tester) async {
    await _pump(
      tester,
      _PartsNotifier(
        _screenshotParts(),
        exportJob: const {'id': 'export-1', 'state': 'running'},
      ),
    );
    expect(_noteText(tester), '2 段已就绪\n第 2 段待确认篮筐，本次暂不分析\n导出结束后可确认第 2 段');
    expect(find.byKey(_action), findsNothing);
    expect(_rowEditEnabled(tester, 'v2'), isFalse);
  });

  testWidgets('同一段缺原视频又待确认：两条原因都写，入口先重新定位，找回后进入这一段的配置', (tester) async {
    final picker = _usePicker();
    final notifier = await _pump(
      tester,
      _PartsNotifier([
        _part('v1', hoop: 'manual', job: 'completed', candidates: 102),
        _part('v2', hoop: 'suggested', exists: false),
        _part('v3', hoop: 'manual'),
      ]),
    );
    expect(
      _noteText(tester),
      '1 段已就绪\n第 2 段待确认篮筐，本次暂不分析\n第 2 段原视频找不到，本次暂不分析\n重新定位第 2 段',
    );
    await tester.tap(find.byKey(_action));
    // 配置页有持续的加载动画，不能 pumpAndSettle。
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(picker.picks, 1);
    expect(notifier.activated, ['v2']);
    expect(notifier.relinked, ['/v/found/v2.mp4']);
    expect(find.byKey(_note), findsNothing, reason: '找回后直接进入这一段的配置流程去确认篮筐');
    final next = find.widgetWithText(CsButton, '下一步：篮筐区域');
    expect(next, findsOneWidget);
    expect(tester.widget<CsButton>(next).onPressed, isNotNull);
  });

  testWidgets('同一段缺原视频又待确认、分析进行中：只说明本轮结束后可重新定位', (tester) async {
    await _pump(
      tester,
      _PartsNotifier(
        [
          _part('v1', hoop: 'manual', job: 'completed', candidates: 102),
          _part('v2', hoop: 'suggested', exists: false),
          _part('v3', hoop: 'manual'),
        ],
        queue: const ['v3'],
        job: const {'id': 'job-3', 'video_id': 'v3', 'state': 'running', 'progress': .1},
      ),
    );
    expect(
      _noteText(tester),
      '第 2 段待确认篮筐，本次暂不分析\n第 2 段原视频找不到，本次暂不分析\n本轮分析结束后可重新定位第 2 段',
    );
    expect(find.byKey(_action), findsNothing);
    expect(find.byKey(const ValueKey('video-segment-relink-v2')), findsNothing);
  });

  testWidgets('列表说明不再要求每段都设好篮筐才能分析', (tester) async {
    await _pump(tester, _PartsNotifier(_screenshotParts()));
    expect(find.text('设好篮筐的段会按顺序分析，先完的可以直接去审核。'), findsOneWidget);
    expect(find.textContaining('每段都设置好篮筐后'), findsNothing);
  });

  testWidgets('全部剩余段都就绪时保持原按钮文字，不显示提示', (tester) async {
    await _pump(
      tester,
      _PartsNotifier([
        _part('v1', hoop: 'manual', job: 'completed', candidates: 102),
        _part('v2', hoop: 'auto', job: 'failed'),
        _part('v3', hoop: 'reused'),
      ]),
    );

    expect(find.text('分析全部（2）'), findsOneWidget, reason: '失败的段可以重新排队，已完成的不再排');
    expect(find.byKey(_note), findsNothing);
  });

  testWidgets('没有就绪段：区分「待确认」和「都已完成」，按钮不可点', (tester) async {
    await _pump(
      tester,
      _PartsNotifier([
        _part('v1', hoop: 'manual', job: 'completed', candidates: 5),
        _part('v2', hoop: 'suggested'),
        _part('v3'),
      ]),
    );
    expect(_noteText(tester), '暂时没有可分析的段\n第 2、3 段待确认篮筐，本次暂不分析\n确认第 2 段篮筐');
    expect(find.text('分析全部（0）'), findsOneWidget);
    expect(_enabled(tester, _analyzeAll), isFalse);
  });

  testWidgets('全部完成时说明已完成，而不是待确认或失败', (tester) async {
    await _pump(
      tester,
      _PartsNotifier([
        _part('v1', hoop: 'manual', job: 'completed', candidates: 5),
        _part('v2', hoop: 'reused', job: 'completed', candidates: 7),
      ]),
    );
    expect(_noteText(tester), '所有视频段都已分析完成');
    expect(find.byKey(_action), findsNothing);
    expect(_enabled(tester, _analyzeAll), isFalse);
  });

  testWidgets('多段待确认加原视频缺失：分开说明，就绪数不含缺失段', (tester) async {
    await _pump(
      tester,
      _PartsNotifier([
        _part('v1', hoop: 'manual'),
        _part('v2', hoop: 'suggested'),
        _part('v3'),
        _part('v4', hoop: 'reused', exists: false),
        _part('v5', hoop: 'reused'),
      ]),
    );
    expect(find.text('分析已就绪的 2 段'), findsOneWidget);
    expect(
      _noteText(tester),
      '2 段已就绪\n第 2、3 段待确认篮筐，本次暂不分析\n第 4 段原视频找不到，本次暂不分析\n确认第 2 段篮筐',
    );
  });

  testWidgets('只剩缺失段时，入口是重新定位那一段', (tester) async {
    final notifier = await _pump(
      tester,
      _PartsNotifier([
        _part('v1', hoop: 'manual'),
        _part('v2', hoop: 'reused', exists: false),
      ]),
    );
    expect(_noteText(tester), '1 段已就绪\n第 2 段原视频找不到，本次暂不分析\n重新定位第 2 段');
    await tester.tap(find.byKey(_action));
    await tester.pump();
    expect(notifier.activated, ['v2']);
  });

  testWidgets('键盘：Tab 能走到「确认第 2 段篮筐」，回车打开这一段', (tester) async {
    final notifier = await _pump(tester, _PartsNotifier(_screenshotParts()));
    bool focusedOnAction() {
      final context = FocusManager.instance.primaryFocus?.context;
      return context != null &&
          find
              .ancestor(of: find.byElementPredicate((e) => e == context), matching: find.byKey(_action))
              .evaluate()
              .isNotEmpty;
    }

    for (var i = 0; i < 60 && !focusedOnAction(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(focusedOnAction(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(notifier.activated, ['v2']);
  });

  for (final language in ['zh', 'en']) {
    testWidgets('最小窗口内容区下长列表不溢出：$language', (tester) async {
      await _pump(
        tester,
        _PartsNotifier([
          _part('v1', hoop: 'manual', job: 'completed', candidates: 102),
          for (var i = 2; i <= 12; i++)
            _part('v$i', hoop: i.isEven ? 'suggested' : 'reused', exists: i != 11),
        ]),
        language: language,
        size: _minContent,
      );
      expect(tester.takeException(), isNull);
      final text = _noteText(tester);
      if (language == 'en') {
        expect(text, isNot(matches(RegExp(r'[一-鿿]'))));
        expect(find.text('Analyse 4 ready parts'), findsOneWidget);
        expect(
          text,
          '4 parts ready\n'
          "Parts 2, 4, 6, 8, 10, 12 need their hoops confirmed and won't be analysed this time\n"
          "Part 11: source video not found, so it won't be analysed this time\n"
          'Confirm hoop for part 2',
        );
      } else {
        expect(find.text('分析已就绪的 4 段'), findsOneWidget);
        expect(text, contains('第 2、4、6、8、10、12 段待确认篮筐，本次暂不分析'));
      }
      final note = tester.getRect(find.byKey(_note));
      expect(note.right, lessThanOrEqualTo(_minContent.width));
    });
  }

  testWidgets('英文单段待确认用单数', (tester) async {
    await _pump(tester, _PartsNotifier(_screenshotParts()), language: 'en');
    expect(find.text('Analyse 2 ready parts'), findsOneWidget);
    expect(
      _noteText(tester),
      "2 parts ready\nPart 2 needs its hoop confirmed and won't be analysed this time\nConfirm hoop for part 2",
    );
  });
}
