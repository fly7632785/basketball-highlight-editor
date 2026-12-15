import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/semantics.dart' show SemanticsData;

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/features/import_video/import_video_screen.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/theme/app_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 最小窗口 1180×720 去掉侧栏（76）和顶栏（32）后的内容区。
const _minContent = Size(1104, 688);
const _shotRoi = Rect.fromLTRB(.30, .10, .60, .60);
const _netRoi = Rect.fromLTRB(.40, .30, .50, .50);

final _shot = find.byKey(const ValueKey('region-target-shot'));
final _net = find.byKey(const ValueKey('region-target-net'));
final _canvas = find.byKey(const Key('roi-canvas-frame'));

/// 从真实语义树里找名称含 [label] 的可点节点（已合并进父节点、不会交给系统读屏的不算）；
/// 每个区域必须正好一个。
SemanticsData _regionNode(String label) {
  final nodes = find.semantics
      .byPredicate((node) {
        final data = node.getSemanticsData();
        return !node.isMergedIntoParent &&
            data.hasAction(SemanticsAction.tap) &&
            data.label.contains(label);
      })
      .evaluate()
      .toList();
  expect(nodes, hasLength(1), reason: label);
  return nodes.single.getSemanticsData();
}

/// 两个区域按钮各是一个有名称、可聚焦、可点的按钮节点，且该节点本身带选中与互斥分组。
void _expectRegionSemantics({
  required String shot,
  required String net,
  required bool netSelected,
}) {
  for (final (label, selected) in [(shot, !netSelected), (net, netSelected)]) {
    final flags = _regionNode(label).flagsCollection;
    expect(flags.isButton, isTrue, reason: label);
    expect(flags.isFocused, isNot(Tristate.none), reason: label);
    expect(flags.isEnabled, Tristate.isTrue, reason: label);
    expect(flags.isInMutuallyExclusiveGroup, isTrue, reason: label);
    expect(
      flags.isSelected,
      selected ? Tristate.isTrue : Tristate.isFalse,
      reason: label,
    );
  }
}

Future<_RegionNotifier> _pump(
  WidgetTester tester, {
  String language = 'zh',
  Brightness brightness = Brightness.dark,
  Size size = _minContent,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final notifier = _RegionNotifier();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [projectProvider.overrideWith(() => notifier)],
      child: MaterialApp(
        theme: appTheme(brightness),
        locale: Locale(language),
        localizationsDelegates: BheLocalizations.localizationsDelegates,
        supportedLocales: BheLocalizations.supportedLocales,
        home: const Scaffold(body: ImportVideoScreen()),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump();
  return notifier;
}

Rect _scaled(Rect r, Size s) =>
    Rect.fromLTRB(r.left * s.width, r.top * s.height, r.right * s.width, r.bottom * s.height);

Map<String, double> _rect(Map<String, dynamic> draft, String key) =>
    (draft[key] as Map).cast<String, double>();

/// 画布在拖动开始后的下一帧才挂上 onPanUpdate，这里像真实鼠标一样逐帧移动。
/// 先挪一小步越过拖动阈值（拖动从越过阈值处算起），之后的位移就是框的位移。
Future<void> _mouseDrag(WidgetTester tester, Offset start, Offset delta) async {
  final gesture = await tester.startGesture(
    start,
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump();
  await gesture.moveBy(Offset.fromDirection(delta.direction, 4));
  await tester.pump();
  for (var i = 0; i < 4; i++) {
    await gesture.moveBy(delta / 4);
    await tester.pump();
  }
  await gesture.up();
  await tester.pump();
}

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
    }),
  );

  for (final language in ['zh', 'en']) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'region switch is in the first viewport above the preview: $language $brightness',
        (tester) async {
          await _pump(tester, language: language, brightness: brightness);
          expect(
            find.text(
              language == 'zh'
                  ? '发现上次未完成的配置。'
                  : 'Found an unfinished setup from last time.',
            ),
            findsOneWidget,
          );
          final footerTop = tester
              .getRect(find.byKey(const Key('import-footer')))
              .top;
          final canvasTop = tester.getRect(_canvas).top;
          for (final option in [_shot, _net]) {
            final rect = tester.getRect(option);
            expect(rect.top, greaterThan(0));
            expect(rect.bottom, lessThan(footerTop));
            expect(rect.bottom, lessThan(canvasTop));
          }
          expect(
            find.text(language == 'zh' ? '投篮区（橙色）' : 'Shot area (Orange)'),
            findsWidgets,
          );
          expect(
            find.text(language == 'zh' ? '篮网区（白色）' : 'Net area (White)'),
            findsWidgets,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('English region buttons carry selection on their own nodes', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    // 展开侧栏时最小窗口的内容区。
    await _pump(
      tester,
      language: 'en',
      brightness: Brightness.light,
      size: const Size(956, 648),
    );
    _expectRegionSemantics(
      shot: 'Shot area (Orange)',
      net: 'Net area (White)',
      netSelected: false,
    );
    await tester.tap(_net);
    await tester.pump();
    _expectRegionSemantics(
      shot: 'Shot area (Orange)',
      net: 'Net area (White)',
      netSelected: true,
    );
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('both selections switch the hint, reset label and selection', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    _expectRegionSemantics(shot: '投篮区（橙色）', net: '篮网区（白色）', netSelected: false);
    expect(find.textContaining('当前编辑橙色投篮区'), findsOneWidget);
    expect(find.text('恢复投篮区'), findsOneWidget);

    await tester.tap(_net);
    await tester.pump();
    _expectRegionSemantics(shot: '投篮区（橙色）', net: '篮网区（白色）', netSelected: true);
    expect(find.textContaining('当前编辑白色篮网区'), findsOneWidget);
    expect(find.textContaining('当前编辑橙色投篮区'), findsNothing);
    expect(find.text('恢复篮网区'), findsOneWidget);

    await tester.tap(_shot);
    await tester.pump();
    _expectRegionSemantics(shot: '投篮区（橙色）', net: '篮网区（白色）', netSelected: false);
    expect(find.textContaining('当前编辑橙色投篮区'), findsOneWidget);
    expect(find.text('恢复投篮区'), findsOneWidget);
    // 自动识别与草稿自动保存的说明仍在页面上。
    expect(find.textContaining('系统会先自动识别篮筐。橙色框住投篮区'), findsOneWidget);
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('keyboard reaches the switch, shows a focus ring and toggles', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    bool netFocused() {
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused == null) return false;
      var inside = false;
      focused.visitAncestorElements((element) {
        if (element.widget.key == const ValueKey('region-target-net')) {
          inside = true;
          return false;
        }
        return true;
      });
      return inside;
    }

    for (var i = 0; i < 60 && !netFocused(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(netFocused(), isTrue);
    final button = tester.widget<OutlinedButton>(
      find.descendant(of: _net, matching: find.byType(OutlinedButton)),
    );
    expect(button.style!.side!.resolve({WidgetState.focused})!.width, 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    _expectRegionSemantics(shot: '投篮区（橙色）', net: '篮网区（白色）', netSelected: true);
    expect(find.text('恢复篮网区'), findsOneWidget);
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('drag edits only the selected region and saves the draft', (
    tester,
  ) async {
    final notifier = await _pump(tester);
    final canvas = tester.getRect(_canvas);

    // 默认编辑投篮分析区：拖动框内一点只移动它，篮网区不变。
    final shotStart = canvas.topLeft +
        _scaled(_shotRoi, canvas.size).topLeft +
        const Offset(12, 12);
    await _mouseDrag(tester, shotStart, const Offset(40, 20));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(notifier.saves, isNotEmpty);
    final first = notifier.saves.last;
    final shot = _rect(first, 'roi');
    expect(shot['x1'], closeTo(_shotRoi.left + 40 / canvas.width, .01));
    expect(shot['y1'], closeTo(_shotRoi.top + 20 / canvas.height, .01));
    final netBefore = _rect(first, 'net_roi');
    expect(first['net_roi_source'], 'manual');
    expect(netBefore['x1'], closeTo(_netRoi.left, 1e-9));

    // 切到篮网检测区后，拖动篮网框内一点只移动篮网区。
    await tester.tap(_net);
    await tester.pump();
    final netStart = canvas.topLeft + _scaled(_netRoi, canvas.size).center;
    await _mouseDrag(tester, netStart, const Offset(-30, 10));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    final second = notifier.saves.last;
    expect(_rect(second, 'roi'), shot);
    expect(
      _rect(second, 'net_roi')['x1'],
      closeTo(_netRoi.left - 30 / canvas.width, .01),
    );
    expect(second['net_roi_source'], 'manual');
    expect(tester.takeException(), isNull);
  });
}

class _RegionNotifier extends ProjectNotifier {
  final saves = <Map<String, dynamic>>[];

  @override
  ProjectState build() => ProjectState(
    video: {'id': 'v1', 'duration_ms': 1122000, 'width': 1280, 'height': 720},
    suggestedRoi: _shotRoi,
    hoopBbox: const Rect.fromLTRB(.42, .28, .48, .34),
    workflowDraft: {
      'step': 2,
      'video_id': 'v1',
      'analysis_mode': 'standard',
      'analysis_range': {'start_ms': 0, 'end_ms': 1122000},
      'roi': {'x1': _shotRoi.left, 'y1': _shotRoi.top, 'x2': _shotRoi.right, 'y2': _shotRoi.bottom},
      'net_roi': {'x1': _netRoi.left, 'y1': _netRoi.top, 'x2': _netRoi.right, 'y2': _netRoi.bottom},
      'net_roi_source': 'manual',
    },
  );

  @override
  Future<Map<String, dynamic>?> loadWorkflowDraft() async => state.workflowDraft;

  @override
  Future<void> saveWorkflowDraft(Map<String, dynamic> draft) async =>
      saves.add(Map<String, dynamic>.from(draft));
}
