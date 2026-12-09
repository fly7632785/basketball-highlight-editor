import 'dart:io';
import 'dart:ui' as ui;

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/components/cs_banner.dart';
import 'package:desktop/features/import_video/import_video_screen.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tiers_i18n_test_support.dart';

// 最小窗口 1180×720 去掉侧栏和顶栏后的内容区。
const _minContent = Size(1104, 688);
const _screenshots = String.fromEnvironment('BHE_ANALYSIS_PREPARE_SCREENSHOTS');

Future<void> _loadCaptureFonts(String language) async {
  final chineseFont = Platform.environment['BHE_ANALYSIS_PREPARE_CHINESE_FONT'];
  if (language == 'zh' && chineseFont != null) {
    final data = ByteData.sublistView(await File(chineseFont).readAsBytes());
    for (final family in ['Inter', 'Roboto', 'Ahem']) {
      await (FontLoader(family)..addFont(Future.value(data))).load();
    }
  } else {
    await loadSdkTextFont();
  }
  final lucide = FontLoader('packages/lucide_icons_flutter/Lucide')
    ..addFont(
      rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'),
    );
  await lucide.load();
  final material = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await material.load();
}

Future<void> _capture(WidgetTester tester, String name) async {
  if (_screenshots.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(
      '$_screenshots/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Finder _step(int index) => find.byKey(ValueKey('import-step-$index'));

bool _selected(WidgetTester tester, int index) =>
    tester
        .widget<Semantics>(
          find
              .ancestor(of: _step(index), matching: find.byType(Semantics))
              .first,
        )
        .properties
        .selected ==
    true;

double _scale(WidgetTester tester, int index) => tester
    .widget<AnimatedScale>(
      find.descendant(of: _step(index), matching: find.byType(AnimatedScale)),
    )
    .scale;

Future<void> _pump(
  WidgetTester tester, {
  String language = 'zh',
  Brightness brightness = Brightness.dark,
  bool reduceMotion = false,
}) async {
  tester.view.physicalSize = _minContent;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [projectProvider.overrideWith(_ConfiguredNotifier.new)],
      child: MaterialApp(
        theme: appTheme(brightness),
        locale: Locale(language),
        localizationsDelegates: BheLocalizations.localizationsDelegates,
        supportedLocales: BheLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: const Scaffold(body: ImportVideoScreen()),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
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
        'every step lays out at the minimum window: $language $brightness',
        (tester) async {
          if (_screenshots.isNotEmpty) {
            await tester.runAsync(() => _loadCaptureFonts(language));
          }
          await _pump(tester, language: language, brightness: brightness);
          expect(_selected(tester, 3), isTrue);
          expect(tester.takeException(), isNull);
          if (_screenshots.isNotEmpty) {
            tester.view.physicalSize = const Size(1440, 900);
            await tester.pumpAndSettle();
            final continueDraft = find.descendant(
              of: find.byType(CsBanner),
              matching: find.byType(FilledButton),
            );
            if (continueDraft.evaluate().length == 1) {
              await tester.tap(continueDraft);
              await tester.pumpAndSettle();
            }
          }
          await _capture(tester, '$language-${brightness.name}-off');
          if (_screenshots.isNotEmpty &&
              find.byKey(const Key('prepare-portrait')).evaluate().isNotEmpty) {
            for (final key in ['prepare-portrait', 'prepare-shooter']) {
              final option = find.byKey(Key(key));
              await tester.ensureVisible(option);
              await tester.tap(option);
              await tester.pumpAndSettle();
            }
            await _capture(tester, '$language-${brightness.name}-on');
          }
          for (final index in [2, 1, 0, 3]) {
            await tester.tap(_step(index));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
            expect(_selected(tester, index), isTrue);
            expect(tester.takeException(), isNull);
          }
        },
      );
    }
  }

  testWidgets('steps are reachable by keyboard and show a focus ring', (
    tester,
  ) async {
    await _pump(tester);
    expect(_selected(tester, 3), isTrue);
    double ringWidth() =>
        (tester
                    .widget<Material>(
                      find
                          .descendant(
                            of: _step(1),
                            matching: find.byType(Material),
                          )
                          .first,
                    )
                    .shape
                as RoundedRectangleBorder)
            .side
            .width;
    for (var i = 0; i < 40 && ringWidth() != 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(ringWidth(), 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_selected(tester, 1), isTrue);
    expect(tester.takeException(), isNull);
  });

  for (final reduceMotion in [false, true]) {
    testWidgets('step press feedback respects reduced motion: $reduceMotion', (
      tester,
    ) async {
      await _pump(tester, reduceMotion: reduceMotion);
      final gesture = await tester.startGesture(tester.getCenter(_step(2)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(_scale(tester, 2), reduceMotion ? 1 : .98);
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 300));
      expect(_scale(tester, 2), 1);
      expect(_selected(tester, 2), isTrue);
    });
  }
}

class _ConfiguredNotifier extends ProjectNotifier {
  @override
  ProjectState build() => ProjectState(
    video: {
      'id': 'v1',
      'duration_ms': 1122000,
      'width': 1280,
      'height': 720,
      'fps': 60,
    },
    suggestedRoi: const Rect.fromLTRB(.47, .14, .64, .52),
    hoopBbox: const Rect.fromLTRB(.52, .27, .58, .36),
    workflowDraft: const {
      'step': 3,
      'video_id': 'v1',
      'analysis_mode': 'standard',
      'analysis_range': {'start_ms': 0, 'end_ms': 1122000},
    },
  );

  @override
  Future<Map<String, dynamic>?> loadWorkflowDraft() async =>
      state.workflowDraft;
}
