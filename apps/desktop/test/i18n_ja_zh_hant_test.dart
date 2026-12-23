import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/work_directory.dart';
import 'package:desktop/features/export/export_screen.dart';
import 'package:desktop/features/home/home_screen.dart';
import 'package:desktop/features/home/project_info_dialog.dart';
import 'package:desktop/features/review/review_screen.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/providers/session_provider.dart';
import 'package:desktop/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixed_export_temp.dart';

const _screenshotDir = String.fromEnvironment('BHE_UX_V2_SCREENSHOTS');
final _simplifiedOnlyInJa = RegExp(
  r'[这们个为会发经进还说没时现关开里长门问间动车见贝鸟飞马鱼风饭饮选请设认该调导录删载输显确误败击换获启览检错链评赞赏简竖]',
);

Map<String, dynamic> _sampleDetails() => {
  'project': {
    'id': 'proj_i18n',
    'name': 'Sunday_Scrimmage_4K',
    'root_path': '/tmp/bhe-projects/sunday-scrimmage',
    'created_at': '2026-12-20T06:08:00.000Z',
    'updated_at': '2026-12-23T07:11:00.000Z',
  },
  'videos': [
    {
      'id': 'v1',
      'source_path': '/tmp/videos/sunday_scrimmage.mp4',
      'exists': true,
      'source_size_bytes': 2587717795,
      'duration_ms': 1040000,
      'width': 1920,
      'height': 1080,
      'rotation': 0,
      'fps': 60.0,
      'video_codec': 'hevc',
      'audio_codec': 'aac',
      'pix_fmt': 'yuv420p10le',
      'color_transfer': 'smpte2084',
      'color_primaries': 'bt2020',
      'color_space': 'bt2020nc',
      'hdr_label': 'HDR10',
    },
  ],
  'analysis': {
    'mode': 'standard',
    'state': 'completed',
    'started_at': '2026-12-23T07:03:48.000Z',
    'finished_at': '2026-12-23T07:08:00.000Z',
    'elapsed_ms': 252000,
    'device': 'mps',
    'accelerated': true,
  },
  'candidates': {
    'total': 105,
    'must': 38,
    'suspect': 6,
    'excluded': 59,
    'non_shot': 2,
    'reviewed': 44,
  },
  'shooter': {
    'group_count': 10,
    'pending_count': 2,
    'roster_name': 'Team A',
    'device': 'coreml',
    'providers': ['CoreMLExecutionProvider', 'CPUExecutionProvider'],
    'elapsed_ms': 155000,
    'finished_at': '2026-12-23T07:10:35.000Z',
    'has_run': true,
  },
  'storage': {
    'project_root': '/tmp/bhe-projects/sunday-scrimmage',
    'total_bytes': 438304768,
    'cleanable_bytes': 375390208,
    'proxies': 251658240,
    'portrait_previews': 44040192,
    'previews': 52428800,
    'detections': 27262976,
    'project_db': 8388608,
    'shooter_assets': 18874368,
    'exports': 35651584,
    'is_busy': false,
  },
  'recent_exports': const <Map<String, dynamic>>[],
};

Future<void> _loadRealFonts() async {
  final candidates = [
    '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
    '/Library/Fonts/Arial Unicode.ttf',
  ];
  ByteData? textFont;
  for (final path in candidates) {
    final f = File(path);
    if (f.existsSync()) {
      textFont = ByteData.sublistView(await f.readAsBytes());
      break;
    }
  }
  if (textFont != null) {
    for (final family in [
      'Inter',
      'Roboto',
      'Ahem',
      '.SF Pro Text',
      'Menlo',
      'SF Mono',
      'Consolas',
      'monospace',
    ]) {
      await (FontLoader(family)..addFont(Future.value(textFont))).load();
    }
  }
  try {
    final manifestJson = await rootBundle.loadString('FontManifest.json');
    final manifest = jsonDecode(manifestJson) as List<dynamic>;
    for (final entry in manifest.whereType<Map<String, dynamic>>()) {
      final family = entry['family']?.toString();
      final fonts = entry['fonts'] as List<dynamic>?;
      if (family == null || fonts == null) continue;
      final loader = FontLoader(family);
      for (final font in fonts.whereType<Map<String, dynamic>>()) {
        final asset = font['asset']?.toString();
        if (asset != null) loader.addFont(rootBundle.load(asset));
      }
      await loader.load();
    }
  } catch (_) {}
}

Future<void> _saveScreenshot(WidgetTester tester, String name) async {
  if (_screenshotDir.isEmpty) return;
  await tester.runAsync(() async {
    final dir = Directory(_screenshotDir);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('screenshot-root')),
    );
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$_screenshotDir/$name.png').writeAsBytes(
      bytes!.buffer.asUint8List(),
    );
    image.dispose();
  });
}

class _I18nProjectNotifier extends ProjectNotifier {
  @override
  ProjectState build() => ProjectState(
    recentProjects: [
      {
        'project_root': '/tmp/bhe-projects/sunday-scrimmage',
        'project': {'name': 'Sunday_Scrimmage_4K'},
        'video': {
          'id': 'v1',
          'source_path': '/tmp/videos/sunday_scrimmage.mp4',
          'duration_ms': 1040000,
          'source_status': 'linked',
        },
        'statistics': {'included_count': 38, 'candidate_count': 105},
      },
      {
        'project_root': '/tmp/bhe-projects/friday-night',
        'project': {'name': 'Friday_Night_3x3'},
        'video': {
          'id': 'v2',
          'source_path': '/tmp/videos/friday_night.mp4',
          'duration_ms': 620000,
          'source_status': 'linked',
        },
        'statistics': {'included_count': 19, 'candidate_count': 42},
      },
    ],
  );

  @override
  Future<JsonMap> getProjectDetails({String? projectRoot}) async =>
      _sampleDetails();
}

void main() {
  setUpAll(() async {
    if (_screenshotDir.isNotEmpty) {
      await _loadRealFonts();
    }
  });

  for (final (locale, filename) in [
    (BheLocale.ja, '22-i18n-ja-dark'),
    (BheLocale.zhHant, '23-i18n-zh-hant-dark'),
  ]) {
    testWidgets('renders home and project info cleanly in $locale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            projectProvider.overrideWith(_I18nProjectNotifier.new),
          ],
          child: RepaintBoundary(
            key: const Key('screenshot-root'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: locale,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              supportedLocales: BheLocalizations.supportedLocales,
              theme: appTheme(Brightness.dark),
              home: const HomeScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open project info dialog on the first project card for richer coverage.
      await tester.tap(find.byType(PopupMenuButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PopupMenuItem<String>).first);
      await tester.pumpAndSettle();

      expect(find.byType(ProjectInfoDialog), findsOneWidget);
      expect(tester.takeException(), isNull);

      final texts = tester
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();

      for (final text in texts) {
        expect(text, isNot(contains('\uFFFD')), reason: 'mojibake: $text');
        if (locale == BheLocale.ja && text != '简体中文') {
          expect(
            _simplifiedOnlyInJa.hasMatch(text),
            isFalse,
            reason: 'Simplified Chinese leaked in ja UI: "$text"',
          );
        }
        if (locale == BheLocale.zhHant) {
          expect(
            text,
            isNot(contains('竪屏')),
            reason: 'Awkward 竪屏 in zh-Hant UI: "$text"',
          );
        }
      }

      await _saveScreenshot(tester, filename);
    });
  }

  testWidgets('renders review screen cleanly in ja at 1280x800', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
      'courtside.sidebar_extended': false,
    });
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectProvider.overrideWith(_JaReviewProjectNotifier.new),
          engineBootstrapProvider.overrideWith(_JaReadyEngine.new),
          workDirectoriesProvider.overrideWithValue(FixedExportTemp()),
        ],
        child: RepaintBoundary(
          key: const Key('screenshot-root'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: BheLocale.ja,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            supportedLocales: BheLocalizations.supportedLocales,
            theme: appTheme(Brightness.dark),
            home: const Scaffold(body: ReviewScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-status-must')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();

    final jaForbiddenEn = RegExp(
      r'Standard analysis|\bclips\b|\bsec\b|\bUncertain\b|\bExport \d+ clips\b|\breviewed \d+|\bElapsed\b',
    );
    for (final text in texts) {
      expect(
        jaForbiddenEn.hasMatch(text),
        isFalse,
        reason: 'English fallback leaked in ja review screen: "$text"',
      );
      if (text != '简体中文') {
        expect(
          _simplifiedOnlyInJa.hasMatch(text),
          isFalse,
          reason: 'Simplified Chinese leaked in ja review screen: "$text"',
        );
      }
    }
    final summaryText = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const Key('candidate-evidence-summary')),
            matching: find.byType(Text),
          ),
        )
        .map((w) => w.data ?? '')
        .join('|');
    expect(find.text('標準解析 · 65 件 · 経過 30:58 · GPU'), findsOneWidget);
    expect(find.text('8 件を書き出す'), findsOneWidget);
    expect(find.text('見逃し補完'), findsOneWidget);
    expect(summaryText, 'リング確認');
    expect(find.text('4 秒'), findsWidgets);
    expect(find.text('クリップ 01:16'), findsOneWidget);

    await _saveScreenshot(tester, '24-review-screen-ja-dark');
  });

  testWidgets('renders export screen cleanly in ja at 1280x800', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
      'courtside.sidebar_extended': false,
    });
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectProvider.overrideWith(_JaReviewProjectNotifier.new),
          engineBootstrapProvider.overrideWith(_JaReadyEngine.new),
          workDirectoriesProvider.overrideWithValue(FixedExportTemp()),
        ],
        child: RepaintBoundary(
          key: const Key('screenshot-root'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: BheLocale.ja,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            supportedLocales: BheLocalizations.supportedLocales,
            theme: appTheme(Brightness.dark),
            home: const Scaffold(body: ExportScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();

    final jaForbiddenEn = RegExp(
      r'Standard analysis|\bclips\b|\bsec\b|\bUncertain\b|\bExport \d+ clips\b|\bMerged export\b|\bSeparate exports\b',
    );
    for (final text in texts) {
      expect(
        jaForbiddenEn.hasMatch(text),
        isFalse,
        reason: 'English fallback leaked in ja export screen: "$text"',
      );
      if (text != '简体中文') {
        expect(
          _simplifiedOnlyInJa.hasMatch(text),
          isFalse,
          reason: 'Simplified Chinese leaked in ja export screen: "$text"',
        );
      }
    }
    await _saveScreenshot(tester, '25-export-screen-ja-dark');
  });
}

class _JaReadyEngine extends EngineBootstrapNotifier {
  @override
  AsyncValue<bool> build() => const AsyncData(true);
}

class _JaReviewProjectNotifier extends ProjectNotifier {
  @override
  ProjectState build() => ProjectState(
    video: const {
      'id': 'v1',
      'source_path': '/tmp/videos/sunday_scrimmage.mp4',
      'duration_ms': 1858000,
      'width': 1920,
      'height': 1080,
      'source_status': 'linked',
    },
    statistics: const {
      'project': {'id': 'proj_ja', 'name': 'Sunday_Scrimmage_4K'},
    },
    analysisMode: 'standard',
    job: {
      'id': 'job_1',
      'job_type': 'analyze',
      'state': 'completed',
      'started_at': '2026-12-23T07:00:00.000Z',
      'finished_at': '2026-12-23T07:30:58.000Z',
      'checkpoint_json': jsonEncode({'inference_device': 'mps'}),
    },
    players: const [
      {'id': 'p1', 'name': 'Kenji'},
      {'id': 'p2', 'name': 'Taro'},
    ],
    candidates: [
      for (var i = 0; i < 65; i++)
        {
          'id': 'c$i',
          'event_time_ms': 76000 + i * 19000,
          'default_start_ms': 73000 + i * 19000,
          'default_end_ms': 77000 + i * 19000,
          'tier': i < 8 ? 'must' : 'excluded',
          'tier_source': 'algorithm',
          'tier_reason': i < 8 ? 'r2_net_motion' : 'seen_miss',
          'review_status': i < 8 ? 'goal' : 'excluded',
          'selection_status': i < 8 ? 'included' : 'excluded',
          'evidence_json': jsonEncode({
            'rim_check': {'status': i < 8 ? 'made' : 'rejected'},
          }),
        },
    ],
  );

  @override
  Future<void> startReview(String id) async {}

  @override
  Future<String?> loadCandidatePreview(String id, int timeMs) async => null;
}
