import 'dart:io';
import 'package:flutter/material.dart';
import 'package:bhe_l10n/bhe_l10n.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:desktop/components/cs_notice_overlay.dart';
import 'package:desktop/components/cs_button.dart';
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/video_orientation.dart';
import 'package:desktop/features/export/export_screen.dart';
import 'package:desktop/features/export/portrait_export_picker.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/providers/playback_coordinator.dart';
import 'package:desktop/providers/export_output_picker.dart';
import 'package:desktop/theme/app_colors.dart';
import 'package:desktop/theme/app_theme.dart';

import 'package:media_kit/media_kit.dart' show Player, Playable;
import 'review_advance_playback_test.dart' show MemoryPlayback;
import 'tiers_ui_test.dart' as harness;

class _BrokenPreview extends MemoryPlayback {
  @override
  Future<void> open(Playable playable, {bool play = true}) async {
    throw StateError('unplayable preview');
  }
}

typedef PreviewRequest = Future<JsonMap> Function(JsonMap, Future<void>);

void main() {
  testWidgets('partial export history continues or skips the original task', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final notifier = _RecoveryExportNotifier();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [projectProvider.overrideWith(() => notifier)],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: BheLocalizations.localizationsDelegates,
          supportedLocales: BheLocalizations.supportedLocales,
          home: const Scaffold(body: ExportScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 succeeded · 1 failed · 0 skipped'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('export-continue-job-1')));
    await tester.tap(find.byKey(const ValueKey('export-skip-job-1')));
    expect(notifier.actions, [('job-1', 2, false), ('job-1', 2, true)]);
    expect(find.text('Start a new export'), findsOneWidget);
    expect(find.byKey(const ValueKey('export-start')), findsOneWidget);
  });

  for (final locale in ['zh', 'en']) {
    for (final count in [0, 2]) {
      testWidgets('overlap export notice $locale count=$count', (tester) async {
        tester.view.physicalSize = const Size(760, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              projectProvider.overrideWith(
                () => _ExportNotifier(
                  ProjectState(
                    exportHistory: [
                      {
                        'mode': 'merge',
                        'candidate_count': 3,
                        'output_path': '/tmp/highlights.mp4',
                        'metadata': {'merged_overlap_count': count},
                      },
                    ],
                  ),
                ),
              ),
            ],
            child: MaterialApp(
              locale: Locale(locale),
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              supportedLocales: BheLocalizations.supportedLocales,
              home: const Scaffold(body: ExportScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final message = locale == 'en'
            ? '$count overlapping clips merged into continuous segments'
            : '有 $count 个重叠片段已合并为一段';
        expect(find.text(message), count > 0 ? findsOneWidget : findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('export action stays put across settings and locales', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final locale = ValueNotifier(const Locale('zh'));
    addTearDown(locale.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectProvider.overrideWith(() => _ExportNotifier(_filterState())),
        ],
        child: ValueListenableBuilder<Locale>(
          valueListenable: locale,
          builder: (_, value, _) => MaterialApp(
            theme: appTheme(Brightness.dark),
            locale: value,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            supportedLocales: BheLocalizations.supportedLocales,
            home: const Scaffold(body: ExportScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final start = find.byKey(const Key('export-start'));
    final actionTop = tester.getTopLeft(start).dy;
    const warningZh = '竖屏下回放沿用跟球画面，不再单独放大篮筐。';
    const warningEn =
        'In portrait, the replay keeps the follow-ball frame instead of zooming on the hoop.';

    expect(find.byType(MenuItemButton), findsNothing);
    await _openExportSetting(tester, 'mode');
    expect(find.byKey(const Key('export-menu-mode')), findsOneWidget);
    expect(tester.getTopLeft(start).dy, actionTop);

    await _openExportSetting(tester, 'framing');
    expect(find.byKey(const Key('export-menu-mode')), findsNothing);
    await tester.tap(find.byKey(const Key('export-framing-portrait_916')));
    await tester.pumpAndSettle();
    expect(find.text(warningZh), findsNothing);
    expect(tester.getTopLeft(start).dy, actionTop);

    await _openExportSetting(tester, 'effect');
    for (final effect in ['none', 'approach', 'replay']) {
      expect(
        tester
            .widget<MenuItemButton>(find.byKey(Key('export-effect-$effect')))
            .onPressed,
        isNotNull,
      );
    }
    await tester.tap(find.byKey(const Key('export-effect-replay')));
    await tester.pumpAndSettle();
    // 单选选中后弹框自动关闭
    expect(find.byKey(const Key('export-menu-effect')), findsNothing);
    expect(tester.getTopLeft(start).dy, actionTop);

    // 重新打开「进球效果」确认提示文案与对齐
    await _openExportSetting(tester, 'effect');
    expect(find.text(warningZh), findsOneWidget);
    expect(tester.getTopLeft(start).dy, actionTop);

    locale.value = const Locale('en');
    await tester.pumpAndSettle();
    expect(find.text(warningEn), findsOneWidget);
    expect(
      tester.getTopRight(find.byKey(const Key('export-effect-replay'))).dx,
      lessThanOrEqualTo(
        tester.getTopRight(find.byKey(const Key('export-menu-effect'))).dx,
      ),
    );
    expect(find.textContaining(RegExp(r'[\u3400-\u9fff]')), findsNothing);
    expect(tester.getTopLeft(start).dy, actionTop);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNothing);
    expect(tester.getTopLeft(start).dy, actionTop);
    await _openExportSetting(tester, 'codec');
    expect(find.textContaining('Export mode'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('original picture is default and portrait reaches export', (
    tester,
  ) async {
    final notifier = _FilterExportNotifier(_filterState());
    final picker = _TestOutputPicker();
    await _pumpFilterExport(tester, notifier, picker: picker);
    final original = find.byKey(const Key('export-framing-original'));
    final portrait = find.byKey(const Key('export-framing-portrait_916'));
    expect(find.text('原比例'), findsOneWidget);
    expect(original, findsNothing);
    await _openExportSetting(tester, 'framing');
    expect(original, findsOneWidget);
    expect(portrait, findsOneWidget);
    expect(find.byKey(const Key('export-framing-portrait_blur')), findsNothing);
    await tester.tap(portrait);
    await tester.pumpAndSettle();
    await _openExportSetting(tester, 'framing');
    await _exportFiltered(tester, picker);
    expect(notifier.exportedFraming, 'portrait_916');
    expect(notifier.exportedEffect, 'none');
    expect(notifier.exportedExclusions, isNull);
  });

  for (final english in [false, true]) {
    testWidgets('picker counts existing and preloaded clips en=$english', (
      tester,
    ) async {
      await harness.pump(
        tester,
        harness.FakeProject(),
        path: '/home',
        size: const Size(710, 840),
      );
      final notifier = _FilterExportNotifier(
        _filterState().copyWith(
          candidates: [
            for (var i = 0; i < 10; i++)
              {
                'id': 'v$i',
                'tier': 'must',
                'video_id': 'v',
                'review_start_ms': i * 5000,
                'review_end_ms': i * 5000 + 4000,
              },
          ],
        ),
      );
      final calls = <String>[];
      final warm = Completer<void>();
      final manual = Completer<void>();
      final lang = english ? 'en' : 'zh';
      Future<JsonMap> preview(JsonMap payload, Future<void> _) async {
        final id = payload['candidate_id'] as String;
        calls.add(id);
        if (id == 'v6') await warm.future;
        if (id == 'v7') await manual.future;
        return {
          'path': '/tmp/$id.mp4',
          'start_ms': 0,
          'end_ms': 4000,
          'group_names': [],
        };
      }

      await _pumpExport(
        tester,
        PlaybackCoordinator(),
        _TestOutputPicker(),
        notifier,
        localized: true,
        previewRequest: preview,
        english: english,
        brightness: english ? Brightness.light : Brightness.dark,
        previewStatus: (_) async => {
          'clips': <String, dynamic>{
            for (var i = 0; i < 10; i++)
              'v$i': <String, dynamic>{
                'content_key': 'v$i',
                'group_names': [],
                if (i < 2) ...{
                  'path': '/tmp/v$i.mp4',
                  'start_ms': 0,
                  'end_ms': 4000,
                },
              },
          },
        },
      );
      await _openExportSetting(tester, 'framing');
      await tester.tap(find.byKey(const Key('export-framing-portrait_916')));
      await tester.pumpAndSettle();
      await _openExportSetting(tester, 'framing');
      final open = find.byKey(const Key('export-preview-select'));
      await tester.ensureVisible(open);
      await tester.tap(open);
      await _drainPreviews(tester);
      await harness.screenshot(tester, 'preload-$lang');
      expect(
        find.text(english ? 'Generating previews · 6/10' : '正在生成预览 · 6/10'),
        findsOneWidget,
      );
      warm.complete();
      await _drainPreviews(tester);
      await harness.screenshot(tester, 'partial-$lang');
      expect(find.text(english ? '7/10 ready' : '已就绪 7/10'), findsOneWidget);
      expect(calls.length, 5);
      final button = find.byKey(const Key('export-preview-prepare-all-button'));
      await tester.tap(button);
      await _drainPreviews(tester);
      await harness.screenshot(tester, 'manual-$lang');
      expect(find.text(english ? '7/10 ready' : '已就绪 7/10'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('export-preview-prepare-all-cancel')),
      );
      manual.complete();
      await _drainPreviews(tester);
      expect(find.text(english ? '8/10 ready' : '已就绪 8/10'), findsOneWidget);
      await tester.tap(button);
      await _drainPreviews(tester);
      await harness.screenshot(tester, 'all-$lang');
      expect(
        find.text(english ? 'All ready 10/10' : '已全部就绪 10/10'),
        findsOneWidget,
      );
      debugPrint('existing=2 requests=$calls');
      expect(calls, [for (var i = 2; i < 10; i++) 'v$i']);
      if (english) {
        expect(
          tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).join(),
          isNot(matches(RegExp(r'[一-鿿]'))),
        );
      }
    });
  }

  testWidgets(
    'saved previews reopen without renders and a playback error expires only its unit',
    (tester) async {
      await harness.pump(
        tester,
        harness.FakeProject(),
        path: '/home',
        size: const Size(710, 840),
      );
      final statusGate = Completer<void>();
      final calls = <String>[];
      var checks = 0;
      var players = 0;
      await _pumpExport(
        tester,
        PlaybackCoordinator(),
        _TestOutputPicker(),
        _FilterExportNotifier(_filterState()),
        localized: true,
        playerFactory: () => Player(
          platformPlayer: ++players == 2 ? _BrokenPreview() : MemoryPlayback(),
        ),
        previewStatus: (_) async {
          checks++;
          await statusGate.future;
          return {
            'clips': <String, dynamic>{
              for (final id in ['c1', 'c2', 'c3'])
                id: <String, dynamic>{
                  'content_key': id,
                  'group_names': [],
                  'path': '/tmp/$id.mp4',
                  'start_ms': 0,
                  'end_ms': 4000,
                },
            },
          };
        },
        previewRequest: (p, _) async {
          calls.add("${p['candidate_id']} skip=${p['skip_saved']}");
          return {'start_ms': 0, 'end_ms': 4000, 'group_names': []};
        },
      );
      await _openExportSetting(tester, 'framing');
      await tester.tap(find.byKey(const Key('export-framing-portrait_916')));
      await tester.pumpAndSettle();
      await _openExportSetting(tester, 'framing');
      final open = find.byKey(const Key('export-preview-select'));
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pump();
      expect(find.text('正在核对预览…'), findsOneWidget);
      expect(find.textContaining('已就绪'), findsNothing);
      expect(calls, isEmpty);
      statusGate.complete();
      await _drainPreviews(tester);
      expect(find.text('已全部就绪 3/3'), findsOneWidget);
      final button = find.byKey(const Key('export-preview-prepare-all-button'));
      expect(button, findsNothing);
      await tester.tap(find.byKey(const Key('export-preview-done')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(open);
      await tester.tap(open);
      await _drainPreviews(tester);
      expect(checks, 2);
      expect(calls, isEmpty);
      expect(find.text('已就绪 2/3'), findsOneWidget);
      expect(find.text('重试未就绪的 1 / 3 段'), findsOneWidget);
      await harness.screenshot(tester, 'playback-failed-zh');
      await tester.tap(button);
      await _drainPreviews(tester);
      expect(calls, ['c1 skip=true']);
      expect(find.text('已全部就绪 3/3'), findsOneWidget);
    },
  );

  testWidgets('picker cancels a running preparation pass', (tester) async {
    tester.view.physicalSize = const Size(710, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final notifier = _FilterExportNotifier(_filterState());
    final picker = _TestOutputPicker();
    final gates = <String, Completer<void>>{};
    final requests = <String>[];
    Future<JsonMap> preview(JsonMap payload, Future<void> _) async {
      final id = payload['candidate_id'] as String;
      requests.add(id);
      // Hold every render so the pass stays in the progress state.
      await gates.putIfAbsent(id, Completer<void>.new).future;
      return {
        'path': '/tmp/$id.mp4',
        'start_ms': 0,
        'end_ms': 4000,
        'group_names': [],
      };
    }

    await _pumpExport(
      tester,
      PlaybackCoordinator(),
      picker,
      notifier,
      localized: true,
      previewRequest: preview,
    );
    await _openExportSetting(tester, 'framing');
    await tester.tap(find.byKey(const Key('export-framing-portrait_916')));
    await tester.pumpAndSettle();
    final previewButton = find.byKey(const Key('export-preview-select'));
    await tester.ensureVisible(previewButton);
    await tester.tap(previewButton);
    await tester.pump();

    await tester.tap(
      find.byKey(const Key('export-preview-prepare-all-button')),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    final cache = tester
        .widget<PortraitExportPicker>(find.byType(PortraitExportPicker))
        .cache;
    final pass = cache.activePrepareAll!;
    expect(pass.running, isTrue);
    expect(
      find.byKey(const ValueKey('export-preview-prepare-all-progress-row')),
      findsOneWidget,
    );
    expect(find.text('已就绪 0/3'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('export-preview-prepare-all-cancel')),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    // Release the held render so the stop can settle.
    for (final gate in gates.values) {
      if (!gate.isCompleted) gate.complete();
    }
    await _drainPreviews(tester);
    expect(pass.running, isFalse);
    expect((await pass.status).state, 'cancelled');
    expect(
      find.byKey(const ValueKey('export-preview-prepare-all-progress-row')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('export-preview-prepare-all-button')),
      findsOneWidget,
    );
  });

  testWidgets('picker prepares every clip ahead and shows ready state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(710, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final notifier = _FilterExportNotifier(_filterState());
    final picker = _TestOutputPicker();
    final requests = <String>[];
    Future<JsonMap> preview(JsonMap payload, Future<void> _) async {
      final id = payload['candidate_id'] as String;
      requests.add(id);
      return {
        'path': '/tmp/$id.mp4',
        'start_ms': 0,
        'end_ms': 4000,
        'group_names': [],
      };
    }

    await _pumpExport(
      tester,
      PlaybackCoordinator(),
      picker,
      notifier,
      localized: true,
      previewRequest: preview,
    );
    await _openExportSetting(tester, 'framing');
    await tester.tap(find.byKey(const Key('export-framing-portrait_916')));
    await tester.pumpAndSettle();
    final previewButton = find.byKey(const Key('export-preview-select'));
    await tester.ensureVisible(previewButton);
    await tester.tap(previewButton);
    await tester.pump();

    final button = find.byKey(const Key('export-preview-prepare-all-button'));
    expect(button, findsOneWidget);
    expect(find.text('提前准备全部'), findsOneWidget);
    // The control sits on its own row: standard spacing above, not glued to
    // the shortcut hint.
    final hint = find.text('↑/↓ 上一段/下一段 · 空格 播放/暂停 · C 选中并继续 · X 不导出并继续');
    expect(hint, findsOneWidget);
    final hintBottom = tester.getRect(hint).bottom;
    final buttonTop = tester.getRect(button).top;
    expect(buttonTop - hintBottom, greaterThanOrEqualTo(8));

    await tester.tap(button);
    await tester.pump();
    await _drainPreviews(tester);
    // The picker header switches to progress/ready as the pass advances.
    expect(find.byKey(const Key('export-preview-prepare-all')), findsNothing);
    expect(requests, ['c1', 'c2', 'c3']);
    // Every clip was prepared, so the row settles on the ready state.
    await tester.pump();
    expect(
      find.byKey(const Key('export-preview-prepare-all-done')),
      findsOneWidget,
      reason: 'ready state after all clips are prepared',
    );
    // All ready: the row is inert — no actionable button stays behind.
    expect(
      find.byKey(const Key('export-preview-prepare-all-button')),
      findsNothing,
    );
    expect(find.text('已全部就绪 3/3'), findsOneWidget);
  });

  testWidgets('picker retries only the clips that did not render', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(710, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final notifier = _FilterExportNotifier(_filterState());
    final picker = _TestOutputPicker();
    final requests = <String>[];
    Future<JsonMap> preview(JsonMap payload, Future<void> _) async {
      final id = payload['candidate_id'] as String;
      requests.add(id);
      if (id == 'c2') throw StateError('render failed');
      return {
        'path': '/tmp/$id.mp4',
        'start_ms': 0,
        'end_ms': 4000,
        'group_names': [],
      };
    }

    await _pumpExport(
      tester,
      PlaybackCoordinator(),
      picker,
      notifier,
      localized: true,
      previewRequest: preview,
    );
    await _openExportSetting(tester, 'framing');
    await tester.tap(find.byKey(const Key('export-framing-portrait_916')));
    await tester.pumpAndSettle();
    final previewButton = find.byKey(const Key('export-preview-select'));
    await tester.ensureVisible(previewButton);
    await tester.tap(previewButton);
    await tester.pump();

    await tester.tap(
      find.byKey(const Key('export-preview-prepare-all-button')),
    );
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    // One clip failed, so the pass is not "all ready": the control offers a
    // retry for the unready clip instead of claiming everything is prepared.
    expect(
      find.byKey(const Key('export-preview-prepare-all-done')),
      findsNothing,
    );
    expect(find.text('重试未就绪的 1 / 3 段'), findsOneWidget);
    expect(
      find.byKey(const Key('export-preview-prepare-all-button')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const Key('export-preview-prepare-all-button')),
    );
    await _drainPreviews(tester);
    expect(requests, ['c1', 'c2', 'c3', 'c2']);
    expect(find.text('重试未就绪的 1 / 3 段'), findsOneWidget);
  });

  for (final scenario in ['retry', 'exclude', 'restore', 'rapid']) {
    testWidgets('portrait picker taps $scenario', (tester) async {
      await harness.pump(
        tester,
        harness.FakeProject(),
        path: '/home',
        size: const Size(1180, 720),
      );
      final notifier = _FilterExportNotifier(
        _filterState().copyWith(
          candidates: [
            for (var i = 0; i < 2; i++)
              {
                'id': i == 0 ? 'A' : 'B',
                'video_id': 'v',
                'tier': 'must',
                'review_start_ms': i * (scenario == 'retry' ? 10000 : 7000),
                'review_end_ms': i * 7000 + 9000,
                'event_time_ms': i * 7000 + 6000,
              },
          ],
        ),
      );
      final picker = _TestOutputPicker();
      final calls = <String>[];
      final delayed = Completer<void>();
      Future<JsonMap> preview(JsonMap p, Future<void> _) async {
        final id = p['candidate_id'] as String;
        final excluded = p['exclude_candidate_ids'] as List? ?? [];
        final end = scenario == 'retry'
            ? (id == 'A' ? 9000 : 16000)
            : excluded.contains('B')
            ? 9000
            : 16000;
        calls.add('$id:$end');
        if (scenario == 'retry' && id == 'B' && calls.length == 2) {
          throw StateError('transient');
        }
        if (scenario == 'rapid' && end == 9000) await delayed.future;
        return {'path': '/tmp/$id.mp4', 'start_ms': 0, 'end_ms': end};
      }

      Future<void> tap(String key) async {
        final target = find.byKey(Key(key));
        await tester.ensureVisible(target);
        await tester.pump();
        await tester.tap(target);
        await _drainPreviews(tester);
        debugPrint('$key $calls');
      }

      await _pumpExport(
        tester,
        PlaybackCoordinator(),
        picker,
        notifier,
        localized: true,
        previewRequest: preview,
        previewStatus: (p) async {
          final single = (p['exclude_candidate_ids'] as List).contains('B');
          return {
            'clips': <String, dynamic>{
              'A': <String, dynamic>{
                'content_key': single || scenario == 'retry' ? 'A' : 'AB',
                'group_names': [],
              },
              'B': <String, dynamic>{
                'content_key': scenario == 'retry' ? 'B' : 'AB',
                'group_names': [],
              },
            },
          };
        },
      );
      await _openExportSetting(tester, 'framing');
      await tester.tap(find.byKey(const Key('export-framing-portrait_916')));
      await tester.pumpAndSettle();
      await tap('export-preview-select');
      if (scenario == 'retry') {
        await tap('export-preview-prepare-all-button');
      }
      if (scenario == 'retry') {
        expect(calls, ['A:9000', 'B:16000']);
        expect(find.text('重试未就绪的 1 / 2 段'), findsOneWidget);
        await tap('export-preview-prepare-all-button');
        await harness.screenshot(tester, 'retry');
        expect(calls, ['A:9000', 'B:16000', 'B:16000']);
        expect(find.text('已全部就绪 2/2'), findsOneWidget);
        return;
      }
      expect(calls, ['A:16000']);
      expect(find.text('已全部就绪 2/2'), findsOneWidget);
      await tap('export-preview-check-B');
      final restore = scenario == 'restore' || scenario == 'rapid';
      if (restore) await tap('export-preview-check-B');
      if (scenario == 'rapid') {
        delayed.complete();
        await _drainPreviews(tester);
        expect(find.text('已全部就绪 2/2'), findsOneWidget);
        final cache = tester
            .widget<PortraitExportPicker>(find.byType(PortraitExportPicker))
            .cache;
        expect(
          (await cache.plan(['A'], playback: true)!.result)!['end_ms'],
          16000,
        );
      }
      final current = tester
          .widget<PortraitExportPicker>(find.byType(PortraitExportPicker))
          .cache;
      final interval = await current.plan(['A'], playback: true)!.result;
      debugPrint(
        'A end=${interval!['end_ms']} ready=${current.ready(['A', 'B'])}',
      );
      expect(interval['end_ms'], restore ? 16000 : 9000);
      await tap('export-preview-done');
      await harness.screenshot(tester, 'plan-$scenario');
      expect(find.textContaining(restore ? '00:16' : '00:09'), findsOneWidget);
      await _exportFiltered(tester, picker);
      expect(notifier.exportedExclusions, restore ? <String>[] : ['B']);
      expect(calls, ['A:16000', 'A:9000']);
    });
  }

  testWidgets('checking a clip keeps the prepared previews and pass state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(710, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final notifier = _FilterExportNotifier(_filterState());
    final picker = _TestOutputPicker();
    var requests = 0;
    Future<JsonMap> preview(JsonMap payload, Future<void> _) async {
      requests++;
      final id = payload['candidate_id'] as String;
      return {
        'path': '/tmp/$id.mp4',
        'start_ms': 0,
        'end_ms': 4000,
        'group_names': [],
      };
    }

    await _pumpExport(
      tester,
      PlaybackCoordinator(),
      picker,
      notifier,
      localized: true,
      previewRequest: preview,
    );
    await _openExportSetting(tester, 'framing');
    await tester.tap(find.byKey(const Key('export-framing-portrait_916')));
    await tester.pumpAndSettle();
    final previewButton = find.byKey(const Key('export-preview-select'));
    await tester.ensureVisible(previewButton);
    await tester.tap(previewButton);
    await tester.pump();
    await tester.tap(
      find.byKey(const Key('export-preview-prepare-all-button')),
    );
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    final cache = tester
        .widget<PortraitExportPicker>(find.byType(PortraitExportPicker))
        .cache;
    final pass = cache.activePrepareAll!;
    expect(find.text('已全部就绪 3/3'), findsOneWidget);
    final rendered = requests;

    // Uncheck a clip: same cache, same pass, nothing re-rendered or dropped.
    await tester.tap(find.byKey(const ValueKey('export-preview-check-c2')));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(
      tester
          .widget<PortraitExportPicker>(find.byType(PortraitExportPicker))
          .cache,
      same(cache),
      reason: 'independent intervals keep their renders',
    );
    expect(cache.activePrepareAll, same(pass));
    expect(find.text('已全部就绪 3/3'), findsOneWidget);
    expect(
      requests,
      rendered,
      reason: 'prepared files are reused, not re-rendered',
    );
    expect(cache.exclusions, ['c2']);
  });

  testWidgets('finishing the picker confirms an unchanged selection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(710, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final notifier = _FilterExportNotifier(_filterState());
    final picker = _TestOutputPicker();
    await _pumpExport(
      tester,
      PlaybackCoordinator(),
      picker,
      notifier,
      localized: true,
    );
    await _openExportSetting(tester, 'framing');
    await tester.tap(find.byKey(const Key('export-framing-portrait_916')));
    await tester.pumpAndSettle();
    final preview = find.byKey(const Key('export-preview-select'));
    await tester.ensureVisible(preview);
    await tester.tap(preview);
    await tester.pump();
    await tester.tap(find.byKey(const Key('export-preview-done')));
    await tester.pumpAndSettle();
    await _exportFiltered(tester, picker);
    expect(notifier.exportedExclusions, isEmpty);
  });

  testWidgets('picker keys set inclusion and advance without wrapping', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(710, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final notifier = _FilterExportNotifier(_filterState());
    final picker = _TestOutputPicker();
    await _pumpExport(
      tester,
      PlaybackCoordinator(),
      picker,
      notifier,
      localized: true,
    );
    await _openExportSetting(tester, 'framing');
    await tester.tap(find.byKey(const Key('export-framing-portrait_916')));
    await tester.pumpAndSettle();
    final preview = find.byKey(const Key('export-preview-select'));
    await tester.ensureVisible(preview);
    await tester.tap(preview);
    await tester.pump();

    Finder check(String id) => find.byKey(ValueKey('export-preview-check-$id'));
    bool included(String id) => tester.widget<Checkbox>(check(id)).value!;
    void expectCurrent(String id) {
      final row = find.byKey(ValueKey('export-preview-row-$id'));
      final material = find.ancestor(of: row, matching: find.byType(Material));
      final shape = tester.widget<Material>(material.first).shape!;
      expect(
        (shape as RoundedRectangleBorder).side.color,
        AppColors.of(tester.element(row)).orange,
        reason: '$id should be the current clip',
      );
    }

    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }

    expectCurrent('c1');
    await press(LogicalKeyboardKey.arrowUp);
    expectCurrent('c1');
    await press(LogicalKeyboardKey.keyC);
    expect(included('c1'), isTrue);
    expectCurrent('c2');

    // Insert two decisions before Flutter rebuilds the export draft.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
    await tester.pump();
    expect(included('c2'), isFalse);
    expect(included('c3'), isFalse);
    expectCurrent('c3');
    await press(LogicalKeyboardKey.keyX);
    await press(LogicalKeyboardKey.arrowDown);
    expect(included('c3'), isFalse);
    expectCurrent('c3');

    await press(LogicalKeyboardKey.arrowUp);
    expectCurrent('c2');
    await press(LogicalKeyboardKey.keyC);
    expect(included('c2'), isTrue);
    expectCurrent('c3');
    await press(LogicalKeyboardKey.keyC);
    await press(LogicalKeyboardKey.keyC);
    expect(included('c3'), isTrue);
    expectCurrent('c3');
    await press(LogicalKeyboardKey.keyX);

    final done = find.byKey(const Key('export-preview-done'));
    unawaited(
      showDialog<void>(
        context: tester.element(done),
        builder: (_) => const AlertDialog(content: TextField(autofocus: true)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    final editor = tester.widget<EditableText>(find.byType(EditableText));
    expect(editor.focusNode.hasFocus, isTrue);
    await press(LogicalKeyboardKey.keyC);
    await press(LogicalKeyboardKey.arrowUp);
    expect(editor.focusNode.hasFocus, isTrue);
    Navigator.of(tester.element(find.byType(TextField))).pop();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    expectCurrent('c3');
    expect(included('c3'), isFalse);

    await tester.tap(done);
    await tester.pumpAndSettle();
    await press(LogicalKeyboardKey.keyX);
    expect(done, findsNothing);
    await _exportFiltered(tester, picker);
    expect(notifier.exportedExclusions, ['c3']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'portrait settings prewarm before opening the picker and stop on tab exit',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final notifier = _PreviewFlushNotifier(_filterState());
      final active = ValueNotifier(true);
      addTearDown(active.dispose);
      await _pumpExport(
        tester,
        PlaybackCoordinator(),
        _TestOutputPicker(),
        notifier,
        localized: true,
        routeActive: active,
      );
      expect(notifier.flushes, 0);
      await _openExportSetting(tester, 'framing');
      await tester.tap(find.byKey(const Key('export-framing-portrait_916')));
      await tester.pumpAndSettle();
      expect(notifier.flushes, 1);
      final first = notifier.gate;
      notifier.gate = Completer<void>();
      await _openExportSetting(tester, 'effect');
      await tester.tap(find.byKey(const Key('export-effect-approach')));
      await tester.pumpAndSettle();
      first.complete();
      await tester.pump();
      expect(notifier.flushes, 2);
      final second = notifier.gate;
      notifier.gate = Completer<void>();
      final changed = _filterState();
      notifier.replace(
        changed.copyWith(
          candidates: [
            {...changed.candidates.first, 'review_end_ms': 3900},
            ...changed.candidates.skip(1),
          ],
        ),
      );
      await tester.pump();
      second.complete();
      await tester.pump();
      expect(notifier.flushes, 3);
      active.value = false;
      await tester.pump();
      notifier.gate.complete();
      await tester.pump();
      expect(notifier.flushes, 3);
      notifier.gate = Completer<void>();
      active.value = true;
      await tester.pump();
      expect(notifier.flushes, 4);
      active.value = false;
      await tester.pump();
      notifier.gate.complete();
      await tester.pump();
    },
  );

  testWidgets(
    'portrait draft follows the export range and clears on project switch',
    (tester) async {
      tester.view.physicalSize = const Size(710, 840);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final notifier = _FilterExportNotifier(_filterState());
      final picker = _TestOutputPicker();
      final routeActive = ValueNotifier(true);
      addTearDown(routeActive.dispose);
      await _pumpExport(
        tester,
        PlaybackCoordinator(),
        picker,
        notifier,
        localized: true,
        routeActive: routeActive,
      );

      final preview = find.byKey(const Key('export-preview-select'));
      final remove = find.byKey(const Key('export-preview-remove'));
      final done = find.byKey(const Key('export-preview-done'));
      Finder check(String id) =>
          find.byKey(ValueKey('export-preview-check-$id'));
      Future<void> chooseFraming(String id) async {
        await _openExportSetting(tester, 'framing');
        await tester.tap(find.byKey(ValueKey('export-framing-$id')));
        await tester.pumpAndSettle();
      }

      Future<void> openPicker() async {
        await tester.ensureVisible(preview);
        await tester.tap(preview);
        await tester.pump();
      }

      expect(preview, findsNothing);
      await chooseFraming('portrait_916');
      await openPicker();
      expect(find.text('已选 3 / 3 段'), findsOneWidget);
      await tester.tap(remove);
      await tester.pump();
      expect(tester.widget<Checkbox>(check('c1')).value, false);
      routeActive.value = false;
      await tester.pumpAndSettle();
      expect(done, findsNothing);
      routeActive.value = true;
      await tester.pumpAndSettle();
      expect(done, findsNothing);
      await openPicker();
      expect(tester.widget<Checkbox>(check('c1')).value, false);
      await tester.tap(remove);
      await tester.pump();
      expect(tester.widget<Checkbox>(check('c2')).value, false);
      await tester.tap(remove);
      await tester.pump();
      expect(find.text('请勾选片段后预览'), findsOneWidget);
      await tester.tap(done);
      await tester.pumpAndSettle();
      expect(_mergeButton(tester).onPressed, isNull);
      expect(find.text('0 个 MP4'), findsOneWidget);
      await openPicker();
      await tester.tap(check('c1'));
      await tester.pump();
      await tester.tap(remove);
      await tester.pump();
      await tester.tap(find.byKey(const Key('export-preview-undo')));
      await tester.pump();
      expect(tester.widget<Checkbox>(check('c1')).value, true);
      await tester.tap(done);
      await tester.pumpAndSettle();
      expect(find.text('将导出 1 段 · 00:04'), findsOneWidget);
      expect(find.text('1 个 MP4'), findsOneWidget);
      await _pickFilter(tester, 'Bob');
      expect(_mergeButton(tester).onPressed, isNull);
      await _pickFilter(tester, 'Bob');
      await chooseFraming('original');
      expect(preview, findsNothing);
      await _exportFiltered(tester, picker);
      expect(notifier.exportedFraming, 'original');
      expect(notifier.exportedExclusions, unorderedEquals(['c2', 'c3']));
      notifier.replace(_filterState().copyWith(reviewSessionRevision: 1));
      await tester.pumpAndSettle();
      expect(find.textContaining('将导出 3 段'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'portrait preview auto-plays on entry and advances + auto-plays on C/X/check, respects Space pause',
    (tester) async {
      final players = <Player>[];
      final notifier = _FilterExportNotifier(_filterState());
      await _pumpExport(
        tester,
        PlaybackCoordinator(),
        _TestOutputPicker(),
        notifier,
        localized: true,
        previewStatus: (_) async => {
          'clips': <String, dynamic>{
            'c1': <String, dynamic>{
              'content_key': 'c1',
              'group_names': const [''],
            },
            'c2': <String, dynamic>{
              'content_key': 'c2',
              'group_names': const [''],
            },
            'c3': <String, dynamic>{
              'content_key': 'c3',
              'group_names': const [''],
            },
          },
        },
        previewRequest: (payload, _) async => {
          'path': '/tmp/${payload['candidate_id']}.mp4',
          'start_ms': 0,
          'end_ms': 4000,
          'group_names': const [''],
        },
        playerFactory: () {
          final p = Player(platformPlayer: MemoryPlayback());
          players.add(p);
          return p;
        },
      );

      await _openExportSetting(tester, 'framing');
      await tester.tap(find.byKey(const Key('export-framing-portrait_916')));
      await tester.pumpAndSettle();
      // 单选后下拉已自动关闭
      expect(find.byKey(const Key('export-menu-framing')), findsNothing);

      final preview = find.byKey(const Key('export-preview-select'));
      await tester.ensureVisible(preview);
      await tester.tap(preview);
      await _drainPreviews(tester);

      // 1. 进入竖屏挑选页且首段就绪 -> 自动起播
      expect(players, isNotEmpty);
      expect(players.last.state.playing, isTrue);

      // 2. 按 Space 暂停，不会强行重播
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await _drainPreviews(tester);
      expect(players.last.state.playing, isFalse);

      // 3. 按 C 保留当前片段 -> 推进到下一段 c2 并自动起播
      final countBeforeC = players.length;
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await _drainPreviews(tester);
      expect(players.length, greaterThan(countBeforeC));
      expect(players.last.state.playing, isTrue);

      // 4. 取消勾选当前片段 c2 -> 推进到 c3 并自动起播
      final countBeforeCheck = players.length;
      await tester.tap(find.byKey(const ValueKey('export-preview-check-c2')));
      await _drainPreviews(tester);
      expect(players.length, greaterThan(countBeforeCheck));
      expect(players.last.state.playing, isTrue);

      // 5. 已在最后一段 c3 按 X -> 停留在最后一段不跳回 c1
      await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
      await _drainPreviews(tester);
      expect(
        tester
            .widget<Checkbox>(
              find.byKey(const ValueKey('export-preview-check-c3')),
            )
            .value,
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
  );

  // 默认当作已看过引导，免得遮罩挡住别的用例；引导本身在专门的用例里测。
  setUp(() {
    resetVideoSurfaceHoldsForTest();
    SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
    });
  });

  for (final locale in ['zh', 'en']) {
    testWidgets('legacy source warning appears $locale', (tester) async {
      tester.view.physicalSize = const Size(760, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            projectProvider.overrideWith(
              () => _ExportNotifier(
                ProjectState(
                  exportHistory: [
                    {
                      'mode': 'merge',
                      'output_path': '/tmp/out.mp4',
                      'metadata': {'source_unverified': true},
                    },
                  ],
                ),
              ),
            ),
          ],
          child: MaterialApp(
            locale: Locale(locale),
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            supportedLocales: BheLocalizations.supportedLocales,
            home: const Scaffold(body: ExportScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('export-source-unverified')), findsOneWidget);
      expect(
        find.text(
          locale == 'en'
              ? 'This older project lacks verification info, so BHE cannot confirm if the original video changed.'
              : '旧版项目缺少校验信息，无法确认原视频是否被改动。',
        ),
        findsOneWidget,
      );
    });
  }

  for (final locale in ['zh', 'en']) {
    for (final stage in ['validate_source', 'verify_source']) {
      testWidgets('export $stage shows elapsed and indeterminate $locale', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(900, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final notifier = _CancelExportNotifier(
          ProjectState(
            exportJob: {
              'id': 'job-1',
              'state': 'running',
              'stage': stage,
              'progress': .4,
            },
          ),
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [projectProvider.overrideWith(() => notifier)],
            child: MaterialApp(
              locale: Locale(locale),
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              supportedLocales: BheLocalizations.supportedLocales,
              home: const Scaffold(body: ExportScreen()),
            ),
          ),
        );
        await tester.pump();
        final stageLabel = stage == 'validate_source'
            ? (locale == 'en' ? 'Checking source video' : '校验原视频')
            : (locale == 'en' ? 'Rechecking source video' : '复核原视频');
        expect(find.textContaining(stageLabel), findsOneWidget);
        expect(find.byKey(const Key('export-elapsed')), findsOneWidget);
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator),
              )
              .value,
          isNull,
        );
        expect(find.textContaining('40%'), findsNothing);
        final cancel = find.text(locale == 'en' ? 'Cancel export' : '取消导出');
        await tester.ensureVisible(cancel);
        await tester.tap(cancel);
        await tester.pump();
        expect(notifier.cancelled, isTrue);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('unknown export disables start until task check resolves', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final notifier = _UnconfirmedExportNotifier();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [projectProvider.overrideWith(() => notifier)],
        child: const MaterialApp(home: Scaffold(body: ExportScreen())),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<CsButton>(find.byKey(const Key('export-start'))).onPressed,
      isNull,
    );
    expect(find.text('上次导出状态没确认，请先检查是否还在跑'), findsOneWidget);
    await tester.tap(find.byKey(const Key('export-check-unknown')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CsButton>(find.byKey(const Key('export-start'))).onPressed,
      isNotNull,
    );
  });

  testWidgets('the goal effect picks one option and the total follows it', (
    tester,
  ) async {
    final notifier = _FilterExportNotifier(
      const ProjectState(
        video: {'id': 'A'},
        candidates: [
          {
            'id': 'goal',
            'event_time_ms': 3000,
            'tier': 'must',
            'review_start_ms': 0,
            'review_end_ms': 4000,
            'detector_version': 'python-v2',
          },
          {
            'id': 'manual',
            'event_time_ms': 12000,
            'tier': 'must',
            'review_start_ms': 10000,
            'review_end_ms': 14000,
            'detector_version': 'manual-v1',
          },
        ],
      ),
    );
    final picker = _TestOutputPicker();
    await _pumpFilterExport(tester, notifier, picker: picker);
    expect(find.textContaining('00:08'), findsOneWidget);

    // 临门慢动作：进球那个片段多出 1.3 秒，手动片段不加。
    await _openExportSetting(tester, 'effect');
    final approach = find.byKey(const Key('export-effect-approach'));
    await tester.ensureVisible(approach);
    await tester.tap(approach);
    await tester.pumpAndSettle();
    expect(find.textContaining('00:09'), findsOneWidget);

    // 慢放特写回放：多出 1.6 秒（单选后下拉自动关闭，需再次打开）。
    await _openExportSetting(tester, 'effect');
    final replay = find.byKey(const Key('export-effect-replay'));
    await tester.ensureVisible(replay);
    await tester.tap(replay);
    await tester.pumpAndSettle();
    expect(find.textContaining('00:09'), findsOneWidget);

    final start = find.byKey(const Key('export-start'));
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pump();
    picker.result.complete('/tmp/game.mp4');
    await tester.pumpAndSettle();
    expect(notifier.exportedEffect, 'replay');
    expect(
      (await SharedPreferences.getInstance()).getString('export_goal_effect'),
      'replay',
    );
  });

  testWidgets('one video per tag asks for a folder and exports per tag', (
    tester,
  ) async {
    final notifier = _FilterExportNotifier(_filterState());
    final picker = _TestOutputPicker();
    await _pumpFilterExport(tester, notifier, picker: picker);

    await _openExportSetting(tester, 'mode');
    final byTag = find.byKey(const Key('export-mode-by-player'));
    await tester.tap(byTag);
    await tester.pumpAndSettle();
    final start = find.byKey(const Key('export-start'));
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pump();
    picker.result.complete('/tmp/by-tag');
    await tester.pumpAndSettle();

    expect(notifier.exportedMode, 'merge_by_player');
    expect(notifier.exportedOutputDir, '/tmp/by-tag');
    expect(notifier.exportedOutputPath, isNull);
  });

  testWidgets('the per-tag option only appears when the project has tags', (
    tester,
  ) async {
    final notifier = _FilterExportNotifier(
      const ProjectState(
        video: {'id': 'A'},
        candidates: [
          {
            'id': 'a',
            'tier': 'must',
            'default_start_ms': 0,
            'default_end_ms': 4000,
          },
        ],
      ),
    );
    await _pumpFilterExport(tester, notifier);

    await _openExportSetting(tester, 'mode');
    expect(find.byKey(const Key('export-mode-by-player')), findsNothing);
  });

  testWidgets('shows game stats from the current review', (tester) async {
    final notifier = _FilterExportNotifier(
      const ProjectState(
        video: {'id': 'A'},
        players: [
          {'id': 'p1', 'name': 'Alice'},
        ],
        candidates: [
          {
            'id': 'a',
            'tier': 'must',
            'event_time_ms': 60000,
            'player_id': 'p1',
            'review_status': 'included',
          },
          {'id': 'b', 'event_time_ms': 720000, 'review_status': 'pending'},
          {
            'id': 'c',
            'event_time_ms': 90000,
            'review_status': 'excluded',
            'selection_status': 'excluded',
            'review_reason': 'auto_rim_check',
          },
        ],
      ),
    );
    await _pumpFilterExport(tester, notifier);

    // 默认在「导出集锦」Tab，切到「比赛数据」Tab 查看完整统计
    expect(find.byKey(const Key('export-game-stats')), findsNothing);
    await tester.tap(find.byKey(const Key('export-tab-stats')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('export-game-stats')), findsOneWidget);
    // 只算有效出手：1 个进球 + 1 个复核判没进；未审核的 b 不进分母，也不进时间分布。
    expect(
      tester.widget<Text>(find.byKey(const Key('stats-overall-hit-rate'))).data,
      '50.0%',
    );
    expect(find.textContaining('进 1 / 共 2 投'), findsOneWidget);
    expect(find.textContaining('0–10 分'), findsOneWidget);
    expect(find.textContaining('10–20 分'), findsNothing);
  });

  testWidgets(
    'export tag selection survives refresh and active-video changes inside a project',
    (tester) async {
      final initial = _filterState();
      final notifier = _FilterExportNotifier(initial);
      await _pumpFilterExport(tester, notifier);
      await _pickFilter(tester, 'Alice');
      notifier.replace(initial.copyWith(hydrating: true, players: []));
      await tester.pump();
      expect(_mergeButton(tester).onPressed, isNull);
      notifier.replace(initial.copyWith(video: {'id': 'B'}));
      await tester.pumpAndSettle();
      expect(_filterChip(tester, 'Alice').selected, isTrue);
      expect(_filterChip(tester, '不限').selected, isFalse);
      expect(find.textContaining('将导出 1 段'), findsOneWidget);
    },
  );

  testWidgets('tag choices use OR and unlimited is mutually exclusive', (
    tester,
  ) async {
    final notifier = _FilterExportNotifier(_filterState());
    final picker = _TestOutputPicker();
    await _pumpFilterExport(tester, notifier, picker: picker);
    await _pickFilter(tester, 'Alice');
    await _pickFilter(tester, 'Bob');
    expect(_filterChip(tester, '不限').selected, isFalse);
    expect(find.textContaining('将导出 2 段'), findsOneWidget);
    await _exportFiltered(tester, picker);
    expect(notifier.exportedPlayerIds, unorderedEquals(['p1', 'p2']));
    expect(notifier.exportedTiers, ['must']);
  });

  testWidgets('removing last tag selection restores unlimited', (tester) async {
    final notifier = _FilterExportNotifier(_filterState());
    await _pumpFilterExport(tester, notifier);
    await _pickFilter(tester, 'Alice');
    await _pickFilter(tester, 'Alice');
    expect(_filterChip(tester, '不限').selected, isTrue);
    expect(find.textContaining('将导出 3 段'), findsOneWidget);
  });

  testWidgets(
    'deleted selected tag cannot broaden export until unlimited is explicitly chosen',
    (tester) async {
      final initial = _filterState();
      final notifier = _FilterExportNotifier(initial);
      await _pumpFilterExport(tester, notifier);
      await _pickFilter(tester, 'Alice');
      notifier.replace(
        initial.copyWith(
          players: [],
          candidates: [
            for (final c in initial.candidates)
              {...c, 'tags': [], 'player_id': null},
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('将导出 0 段'), findsOneWidget);
      expect(_mergeButton(tester).onPressed, isNull);
      await _pickFilter(tester, '不限');
      expect(find.textContaining('将导出 3 段'), findsOneWidget);
    },
  );

  testWidgets(
    'export hides video, opens the picker and prevents duplicate dialogs',
    (tester) async {
      final coordinator = PlaybackCoordinator();
      final picker = _TestOutputPicker();
      final notifier = _TrackingExportNotifier();
      await _pumpExport(tester, coordinator, picker, notifier);
      final merge = find.byKey(const Key('export-start'));
      await tester.ensureVisible(merge);
      await tester.tap(merge);
      await tester.pump();
      expect(tester.widget<CsButton>(merge).onPressed, isNull);
      expect(find.text('请在弹出的窗口中选择保存位置'), findsOneWidget);
      await tester.pump();
      expect(picker.calls, 1);
      expect(videoSurfaceHidden.value, isTrue);
      picker.result.complete(null);
      await tester.pumpAndSettle();
      expect(videoSurfaceHidden.value, isFalse);
      expect(notifier.exports, isEmpty);
      expect(tester.widget<CsButton>(merge).onPressed, isNotNull);
      picker.result = Completer<String?>();
      await tester.tap(merge);
      await tester.pump();
      await tester.pump();
      expect(picker.calls, 2);
      picker.result.complete('/tmp/highlights.mp4');
      await tester.pumpAndSettle();
      expect(notifier.exports, ['merge:/tmp/highlights.mp4']);
    },
  );

  testWidgets('export page shows the onboarding guide once on first visit', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final picker = _TestOutputPicker();
    final notifier = _TrackingExportNotifier();
    await _pumpExport(tester, PlaybackCoordinator(), picker, notifier);
    await tester.pump();
    expect(find.byKey(const Key('onboarding-overlay')), findsOneWidget);
    expect(find.text('先选输出方式'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pump();
    await tester.pump();
    expect(find.text('竖屏 9:16 跟球'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pump();
    await tester.pump();
    expect(find.text('点这里导出'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('onboarding-overlay')), findsNothing);
    expect(picker.calls, 0);
    // 看过之后，导出按钮可以正常点。
    final merge = find.byKey(const Key('export-start'));
    await tester.ensureVisible(merge);
    await tester.tap(merge);
    await tester.pump();
    await tester.pump();
    expect(picker.calls, 1);
  });

  testWidgets('stuck frame still opens the picker and says so', (tester) async {
    final stuck = Completer<void>();
    final coordinator = PlaybackCoordinator(
      prepareTimeout: const Duration(seconds: 10),
      nextFrame: () => stuck.future,
    );
    final picker = _TestOutputPicker();
    final notifier = _TrackingExportNotifier();
    await _pumpExport(tester, coordinator, picker, notifier);
    final merge = find.byKey(const Key('export-start'));
    await tester.ensureVisible(merge);
    await tester.tap(merge);
    await tester.pump();
    expect(picker.calls, 0);
    await tester.pump(const Duration(seconds: 11));
    expect(picker.calls, 1);
    expect(find.text('视频画面准备较慢，已直接打开选择窗口'), findsOneWidget);
    picker.result.complete(null);
    await tester.pumpAndSettle();
    expect(tester.widget<CsButton>(merge).onPressed, isNotNull);
  });

  testWidgets('picker failure leaves export retryable', (tester) async {
    final picker = _TestOutputPicker()..failure = StateError('picker failed');
    final notifier = _TrackingExportNotifier();
    await _pumpExport(tester, PlaybackCoordinator(), picker, notifier);
    final merge = find.byKey(const Key('export-start'));
    await tester.ensureVisible(merge);
    await tester.tap(merge);
    await tester.pump();
    await tester.pump();
    expect(notifier.exports, isEmpty);
    expect(find.textContaining('选择输出位置失败'), findsOneWidget);
    expect(tester.widget<CsButton>(merge).onPressed, isNotNull);
    expect(videoSurfaceHidden.value, isFalse);
  });

  testWidgets(
    'picker opens while an unrelated pause remains stuck and restores the surface',
    (tester) async {
      final player = _HungPausePlayer();
      unawaited(player.pause());
      final picker = _TestOutputPicker();
      final notifier = _TrackingExportNotifier();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            projectProvider.overrideWith(() => notifier),
            playbackCoordinatorProvider.overrideWithValue(
              PlaybackCoordinator(),
            ),
            exportOutputPickerProvider.overrideWithValue(picker),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  const ExportScreen(),
                  IgnorePointer(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: videoSurfaceHidden,
                      builder: (_, hidden, _) =>
                          Text(hidden ? 'video placeholder' : 'video surface'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('video surface'), findsOneWidget);
      final start = find.byKey(const Key('export-start'));
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pump();
      await tester.pump();
      expect(picker.calls, 1);
      expect(player.pauseCalls, 1);
      expect(player.pauseFinished, isFalse);
      expect(find.text('video placeholder'), findsOneWidget);
      picker.result.complete(null);
      await tester.pumpAndSettle();
      expect(find.text('video surface'), findsOneWidget);
      expect(tester.widget<CsButton>(start).onPressed, isNotNull);
    },
  );

  testWidgets('diagnostic failures cannot block or strand picker', (
    tester,
  ) async {
    final picker = _TestOutputPicker();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectProvider.overrideWith(_TrackingExportNotifier.new),
          exportOutputPickerProvider.overrideWithValue(picker),
          exportDialogLogProvider.overrideWithValue(
            (_, _, _) => throw StateError('log failed'),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: ExportScreen())),
      ),
    );
    await tester.pumpAndSettle();
    final start = find.byKey(const Key('export-start'));
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pump();
    await tester.pump();
    expect(picker.calls, 1);
    picker.result.complete(null);
    await tester.pumpAndSettle();
    expect(tester.widget<CsButton>(start).onPressed, isNotNull);
    expect(videoSurfaceHidden.value, isFalse);
  });

  testWidgets('provider failure resets the export button', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectProvider.overrideWith(_TrackingExportNotifier.new),
          playbackCoordinatorProvider.overrideWith(
            (ref) => throw StateError('provider failed'),
          ),
        ],
        child: MaterialApp(
          builder: (context, child) => CsNoticeOverlay(child: child!),
          home: const Scaffold(body: ExportScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final start = find.byKey(const Key('export-start'));
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.textContaining('选择输出位置失败'), findsOneWidget);
    expect(tester.widget<CsButton>(start).onPressed, isNotNull);
    expect(videoSurfaceHidden.value, isFalse);
  });

  testWidgets('separate export uses the same paused native-dialog path', (
    tester,
  ) async {
    final picker = _TestOutputPicker();
    final notifier = _TrackingExportNotifier();
    await _pumpExport(tester, PlaybackCoordinator(), picker, notifier);
    await _openExportSetting(tester, 'mode');
    final mode = find.byKey(const Key('export-mode-separate'));
    await tester.tap(mode);
    await tester.pumpAndSettle();
    await _openExportSetting(tester, 'mode');
    final separate = find.byKey(const Key('export-start'));
    await tester.ensureVisible(separate);
    await tester.tap(separate);
    await tester.pump();
    await tester.pump();
    picker.result.complete('/tmp/clips');
    await tester.pumpAndSettle();
    expect(notifier.exports, ['separate:/tmp/clips']);
  });

  for (final locale in ['zh', 'en']) {
    testWidgets('export color warning is visible $locale', (tester) async {
      tester.view.physicalSize = const Size(1000, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            projectProvider.overrideWith(
              () => _ExportNotifier(
                const ProjectState(
                  exportHistory: [
                    {
                      'mode': 'merge',
                      'candidate_count': 1,
                      'output_path': '/tmp/out.mp4',
                      'metadata': {
                        'color_warnings': ['HDR 色调映射不可用，画面可能偏亮'],
                      },
                    },
                  ],
                ),
              ),
            ),
          ],
          child: MaterialApp(
            locale: Locale(locale),
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            supportedLocales: BheLocalizations.supportedLocales,
            home: const Scaffold(body: ExportScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('export-color-warning')), findsOneWidget);
      expect(
        find.text(
          locale == 'en'
              ? 'Could not convert HDR color automatically; the exported video may look bright or washed out.'
              : 'HDR 色调映射不可用，画面可能偏亮',
        ),
        findsOneWidget,
      );
    });
  }

  testWidgets('导出历史提供打开目录按钮', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectProvider.overrideWith(
            () => _ExportNotifier(
              const ProjectState(
                exportHistory: [
                  {
                    'mode': 'merge',
                    'candidate_count': 2,
                    'duration_ms': 12000,
                    'processing_ms': 3000,
                    'output_path': '/tmp/highlights.mp4',
                    'metadata': {
                      'files': ['/tmp/highlights.mp4'],
                    },
                    'created_at': '2026-08-07T01:00:00.000Z',
                  },
                ],
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: appTheme(Brightness.dark),
          home: const Scaffold(body: ExportScreen()),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('打开目录'), findsOneWidget);
  });

  for (final isEnglish in [false, true]) {
    testWidgets(
      'export history renders all 4 modes cleanly (${isEnglish ? 'en' : 'zh'})',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              projectProvider.overrideWith(
                () => _ExportNotifier(
                  const ProjectState(
                    exportHistory: [
                      {
                        'mode': 'merge',
                        'candidate_count': 3,
                        'duration_ms': 12000,
                        'processing_ms': 3000,
                        'output_path': '/synthetic/out/merged.mp4',
                        'metadata': {
                          'files': ['/synthetic/out/merged.mp4'],
                        },
                        'created_at': '2026-08-07T01:00:00.000Z',
                      },
                      {
                        'mode': 'separate',
                        'candidate_count': 1,
                        'duration_ms': 5000,
                        'processing_ms': 1000,
                        'output_path': '/synthetic/out/clips',
                        'metadata': {
                          'files': ['/synthetic/out/clips/c1.mp4'],
                        },
                        'created_at': '2026-08-07T01:01:00.000Z',
                      },
                      {
                        'mode': 'merge_by_player',
                        'candidate_count': 2,
                        'duration_ms': 8000,
                        'processing_ms': 2000,
                        'output_path': '/synthetic/out/tags',
                        'metadata': {
                          'files': ['/synthetic/out/tags/t1.mp4'],
                        },
                        'created_at': '2026-08-07T01:02:00.000Z',
                      },
                      {
                        'mode': 'merge_by_player',
                        'candidate_count': 4,
                        'duration_ms': 16000,
                        'processing_ms': 4000,
                        'output_path': '/synthetic/out/shooters',
                        'metadata': {
                          'player_scope': 'shooter',
                          'files': ['/synthetic/out/shooters/s1.mp4'],
                        },
                        'created_at': '2026-08-07T01:03:00.000Z',
                      },
                    ],
                  ),
                ),
              ),
            ],
            child: MaterialApp(
              locale: Locale(isEnglish ? 'en' : 'zh'),
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              supportedLocales: BheLocalizations.supportedLocales,
              theme: appTheme(Brightness.dark),
              home: const Scaffold(body: ExportScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        if (isEnglish) {
          expect(find.text('Merged export · 3 clips'), findsOneWidget);
          expect(find.text('Separate exports · 1 clip'), findsOneWidget);
          expect(find.text('Per-tag export · 2 clips'), findsOneWidget);
          expect(find.text('Export by shooter · 4 clips'), findsOneWidget);
          final han = RegExp(r'[\u4e00-\u9fff]');
          for (final element in find.byType(Text).evaluate()) {
            final widget = element.widget as Text;
            final value = widget.data ?? widget.textSpan?.toPlainText() ?? '';
            expect(
              han.hasMatch(value),
              isFalse,
              reason: 'English export history contains Chinese: $value',
            );
          }
        } else {
          expect(find.text('合并导出 · 3 个片段'), findsOneWidget);
          expect(find.text('分别导出 · 1 个片段'), findsOneWidget);
          expect(find.text('按标签导出 · 2 个片段'), findsOneWidget);
          expect(find.text('按投篮人导出 · 4 个片段'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('快速分析导出前显示漏检风险但不阻塞导出', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectProvider.overrideWith(
            () => _ExportNotifier(
              const ProjectState(
                analysisMode: 'fast',
                candidates: [
                  {
                    'id': 'candidate-1',
                    'event_time_ms': 12000,
                    'tier': 'must',
                    'default_start_ms': 6000,
                    'default_end_ms': 15000,
                  },
                ],
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: appTheme(Brightness.dark),
          home: const Scaffold(body: ExportScreen()),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('当前结果来自快速分析，可能漏检；如需更完整结果，建议先用标准模式重新分析。'), findsOneWidget);
    expect(
      tester.widget<CsButton>(find.byKey(const Key('export-start'))).onPressed,
      isNotNull,
    );
    await _openExportSetting(tester, 'mode');
    expect(find.byKey(const Key('export-mode-merge')), findsOneWidget);
    expect(find.byKey(const Key('export-mode-separate')), findsOneWidget);
  });
}

Future<void> _openExportSetting(WidgetTester tester, String setting) async {
  final button = find.byKey(Key('export-setting-$setting'));
  await tester.tap(button);
  await tester.pumpAndSettle();
}

class _ExportNotifier extends ProjectNotifier {
  _ExportNotifier(this.initialState);

  final ProjectState initialState;

  @override
  ProjectState build() => initialState;
}

class _RecoveryExportNotifier extends _ExportNotifier {
  _RecoveryExportNotifier()
    : super(
        const ProjectState(
          exportHistory: [
            {
              'mode': 'separate',
              'candidate_count': 2,
              'output_path': '/tmp/first.mp4',
              'metadata': {
                'task_id': 'job-1',
                'revision': 2,
                'remaining': 1,
                'succeeded': 1,
                'failed': 1,
                'skipped': 0,
              },
            },
          ],
        ),
      );

  final actions = <(String, int, bool)>[];

  @override
  Future<void> resumeExport(
    String jobId,
    int revision, {
    bool skip = false,
  }) async {
    actions.add((jobId, revision, skip));
  }
}

ProjectState _filterState() => const ProjectState(
  video: {'id': 'A'},
  players: [
    {'id': 'p1', 'name': 'Alice'},
    {'id': 'p2', 'name': 'Bob'},
  ],
  candidates: [
    {
      'id': 'c1',
      'tier': 'must',
      'default_start_ms': 0,
      'default_end_ms': 4000,
      'player_id': 'p1',
    },
    {
      'id': 'c2',
      'tier': 'must',
      'default_start_ms': 5000,
      'default_end_ms': 9000,
      'player_id': 'p2',
    },
    {
      'id': 'c3',
      'tier': 'must',
      'default_start_ms': 10000,
      'default_end_ms': 14000,
    },
  ],
);

class _FilterExportNotifier extends _ExportNotifier {
  _FilterExportNotifier(super.initialState);

  List<String>? exportedPlayerIds;
  List<String>? exportedTiers;
  List<String>? exportedExclusions;
  bool? exportedIncludeUnassigned;
  bool? exportedIncludeNonShot;
  String? exportedMode;
  String? exportedEffect;
  String? exportedFraming;
  String? exportedOutputDir;
  String? exportedOutputPath;

  void replace(ProjectState value) => state = value;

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
    exportedMode = mode;
    exportedEffect = effect;
    exportedFraming = framing;
    exportedOutputDir = outputDir;
    exportedOutputPath = outputPath;
    exportedPlayerIds = tags;
    exportedTiers = tiers;
    exportedExclusions = excludeCandidateIds;
    exportedIncludeUnassigned = includeUnassigned;
    exportedIncludeNonShot = includeNonShot;
  }
}

class _PreviewFlushNotifier extends _FilterExportNotifier {
  _PreviewFlushNotifier(super.initialState);
  int flushes = 0;
  var gate = Completer<void>();

  @override
  Future<void> flushReviewQueue() {
    flushes++;
    return gate.future;
  }
}

Future<void> _pumpFilterExport(
  WidgetTester tester,
  _FilterExportNotifier notifier, {
  _TestOutputPicker? picker,
}) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await _pumpExport(
    tester,
    PlaybackCoordinator(),
    picker ?? _TestOutputPicker(),
    notifier,
  );
}

FilterChip _filterChip(WidgetTester tester, String label) =>
    tester.widget<FilterChip>(find.widgetWithText(FilterChip, label));

CsButton _mergeButton(WidgetTester tester) =>
    tester.widget<CsButton>(find.byKey(const Key('export-start')));

Future<void> _pickFilter(WidgetTester tester, String label) async {
  final chip = find.widgetWithText(FilterChip, label);
  await tester.ensureVisible(chip);
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

Future<void> _exportFiltered(
  WidgetTester tester,
  _TestOutputPicker picker,
) async {
  final merge = find.byKey(const Key('export-start'));
  await tester.ensureVisible(merge);
  await tester.tap(merge);
  await tester.pump();
  await tester.pump();
  expect(picker.calls, 1);
  picker.result.complete('/tmp/filter-regression.mp4');
  await tester.pumpAndSettle();
}

Future<void> _drainPreviews(WidgetTester tester) async {
  for (var i = 0; i < 24; i++) {
    await tester.pump(const Duration(milliseconds: 40));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 4)),
    );
  }
}

Future<void> _pumpExport(
  WidgetTester tester,
  PlaybackCoordinator coordinator,
  _TestOutputPicker picker,
  ProjectNotifier notifier, {
  bool localized = false,
  ValueNotifier<bool>? routeActive,
  PreviewRequest? previewRequest,
  Future<JsonMap> Function(JsonMap)? previewStatus,
  Player Function()? playerFactory,
  bool english = false,
  Brightness brightness = Brightness.dark,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        projectProvider.overrideWith(() => notifier),
        playbackCoordinatorProvider.overrideWithValue(coordinator),
        exportOutputPickerProvider.overrideWithValue(picker),
        if (previewRequest != null) ...[
          exportPreviewRequestProvider.overrideWithValue((
            payload,
            cancel,
          ) async {
            final response = await previewRequest(payload, cancel);
            final file = File("${payload['preview_directory']}/preview.mp4");
            file.writeAsBytesSync([1]);
            return {...response, 'path': file.path};
          }),
          exportPreviewStatusProvider.overrideWithValue(
            previewStatus ??
                (_) async => {
                  'clips': <String, dynamic>{
                    for (final id in ['c1', 'c2', 'c3'])
                      id: <String, dynamic>{
                        'content_key': id,
                        'group_names': [],
                      },
                  },
                },
          ),
          exportPreviewPlayerProvider.overrideWithValue(
            playerFactory ?? () => Player(platformPlayer: MemoryPlayback()),
          ),
        ],
      ],
      child: MaterialApp(
        theme: previewRequest == null ? null : appTheme(brightness),
        locale: localized ? Locale(english ? 'en' : 'zh') : null,
        localizationsDelegates: localized
            ? BheLocalizations.localizationsDelegates
            : null,
        supportedLocales: localized
            ? BheLocalizations.supportedLocales
            : const [Locale('en')],
        builder: (context, child) => CsNoticeOverlay(child: child!),
        home: routeActive == null
            ? const Scaffold(body: ExportScreen())
            : ValueListenableBuilder(
                valueListenable: routeActive,
                builder: (_, active, child) =>
                    TickerMode(enabled: active, child: child!),
                child: const Scaffold(body: ExportScreen()),
              ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _TestOutputPicker extends ExportOutputPicker {
  var result = Completer<String?>();
  var calls = 0;
  Object? failure;
  @override
  Future<String?> mergedPath({
    required String typeLabel,
    String projectName = 'Project',
  }) {
    calls++;
    if (failure != null) throw failure!;
    return result.future;
  }

  @override
  Future<String?> directory({required String confirmLabel}) {
    calls++;
    if (failure != null) throw failure!;
    return result.future;
  }
}

class _HungPausePlayer {
  final _pending = Completer<void>();
  int pauseCalls = 0;
  bool pauseFinished = false;
  Future<void> pause() async {
    pauseCalls++;
    await _pending.future;
    pauseFinished = true;
  }
}

class _TrackingExportNotifier extends _ExportNotifier {
  _TrackingExportNotifier()
    : super(
        const ProjectState(
          candidates: [
            {
              'id': 'c1',
              'tier': 'must',
              'default_start_ms': 0,
              'default_end_ms': 4000,
            },
          ],
        ),
      );
  final exports = <String>[];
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
    exports.add('$mode:${outputPath ?? outputDir}');
  }
}

class _CancelExportNotifier extends _ExportNotifier {
  _CancelExportNotifier(super.initialState);
  bool cancelled = false;
  @override
  Future<void> cancelExport() async {
    cancelled = true;
  }
}

class _UnconfirmedExportNotifier extends ProjectNotifier {
  @override
  ProjectState build() => const ProjectState(
    exportStartUnconfirmed: true,
    candidates: [
      {
        'id': 'c1',
        'tier': 'must',
        'default_start_ms': 0,
        'default_end_ms': 1000,
      },
    ],
  );
  @override
  Future<void> checkUnconfirmedExport() async {
    state = state.copyWith(
      exportStartUnconfirmed: false,
      exportJob: {'id': 'found', 'state': 'completed'},
    );
  }
}
