import 'dart:io';
import 'dart:ui' as ui;

import 'package:bhe_core/bhe_core.dart';
import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:bhe_mobile/mobile_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../../support/export_settings_actions.dart';
import '../../support/fake_video_platform.dart';
import '../../support/mobile_video_fixture.dart';

final _courtFramePath = Platform.environment['BHE_COURT_FRAME_PATH'];

class _StageVideoPlatform extends FakeVideoPlatform {
  _StageVideoPlatform({this.frameBytes});

  final Uint8List? frameBytes;

  @override
  Widget buildViewWithOptions(VideoViewOptions options) => frameBytes != null
      ? Image.memory(frameBytes!, fit: BoxFit.cover)
      : const ColoredBox(
          color: Color(0xFF242830),
          child: Center(
            child: Icon(
              Icons.sports_basketball,
              color: Color(0xFFFF6B2C),
              size: 54,
            ),
          ),
        );
}

Candidate _shot(
  String id,
  int minute,
  int second, {
  CandidateSelection selection = CandidateSelection.included,
  bool reviewed = true,
  int? shotPoints,
  DateTime? nonShotAt,
  CandidateSelection? priorSelection,
  List<String> players = const [],
  Map<String, dynamic>? rimCheck,
}) {
  final eventMs = (minute * 60 + second) * 1000;
  return Candidate(
    id: id,
    startMs: eventMs - 4000 < 0 ? 0 : eventMs - 4000,
    endMs: eventMs + 4000,
    eventMs: eventMs,
    selection: selection,
    reviewed: reviewed,
    shotPoints: shotPoints,
    nonShotAt: nonShotAt,
    priorSelection: priorSelection,
    players: players,
    rimCheck: rimCheck,
  );
}

Candidate _neverNearRim(String id, int minute, int second) {
  final eventMs = (minute * 60 + second) * 1000;
  return Candidate.fromJson({
    'id': id,
    'start_ms': eventMs - 3000,
    'end_ms': eventMs + 3000,
    'event_ms': eventMs,
    'trajectory': [
      {'x': .15, 'y': .25},
      {'x': .25, 'y': .35},
    ],
    'trajectory_rim': {
      'center_x': 960,
      'rim_y': 540,
      'width': 96,
      'frame_width': 1920,
      'frame_height': 1080,
    },
    'rim_check': {'status': 'unsure', 'reason': 'no_crossing'},
  });
}

List<Candidate> _sampleCandidates({required bool english}) {
  final t1 = english ? 'Fast Break' : '快攻';
  final t2 = english ? 'Corner 3' : '底角接球';
  final t3 = english ? 'Pull-up' : '干拔跳投';
  final t4 = english ? 'Clutch' : '关键球';
  final stamp = DateTime.utc(2026, 12, 14, 12);
  return [
    // 3 uncertain clips (one with 3PT, one with 1PT, one default 2PT)
    _shot(
      'u1',
      0,
      23,
      reviewed: false,
      shotPoints: 3,
      players: [t2, t1],
      rimCheck: const {'status': 'made', 'score': 0.71},
    ),
    _shot(
      'u2',
      0,
      48,
      reviewed: false,
      shotPoints: 1,
      players: [t4],
      rimCheck: const {'status': 'unsure'},
    ),
    _shot(
      'u3',
      1,
      12,
      reviewed: false,
      players: [t3],
      rimCheck: const {'status': 'unsure'},
    ),
    // 17 made shots (4 FT = 4, 9 2PT = 18, 4 3PT = 12 -> 34 pts)
    _shot('ft_m1', 2, 10, shotPoints: 1, players: [t4]),
    _shot('ft_m2', 5, 15, shotPoints: 1, players: [t1]),
    _shot('ft_m3', 12, 30, shotPoints: 1, players: [t1]),
    _shot('ft_m4', 24, 5, shotPoints: 1, players: [t4]),
    _shot('two_m1', 3, 20, players: [t1]),
    _shot('two_m2', 6, 40, players: [t1]),
    _shot('two_m3', 8, 50, players: [t2]),
    _shot('two_m4', 14, 10, players: [t2]),
    _shot('two_m5', 16, 25, players: [t3]),
    _shot('two_m6', 21, 15, players: [t3]),
    _shot('two_m7', 23, 45, players: [t4]),
    _shot('two_m8', 27, 10),
    _shot('two_m9', 32, 30),
    _shot('thr_m1', 4, 12, shotPoints: 3, players: [t1, t2]),
    _shot('thr_m2', 18, 5, shotPoints: 3, players: [t2]),
    _shot('thr_m3', 25, 40, shotPoints: 3, players: [t3, t4]),
    _shot('thr_m4', 35, 15, shotPoints: 3, players: [t2, t4]),
    // 14 missed shots (9 manual + 5 rim-rejected; 1 FT, 8 2PT, 5 3PT)
    _shot(
      'ft_x1',
      7,
      10,
      selection: CandidateSelection.excluded,
      shotPoints: 1,
      players: [t1],
    ),
    _shot(
      'two_x1',
      9,
      5,
      selection: CandidateSelection.excluded,
      players: [t1],
    ),
    _shot(
      'two_x2',
      11,
      20,
      selection: CandidateSelection.excluded,
      players: [t2],
    ),
    _shot(
      'two_x3',
      13,
      45,
      selection: CandidateSelection.excluded,
      players: [t3],
    ),
    _shot(
      'two_x4',
      15,
      30,
      selection: CandidateSelection.excluded,
      players: [t3],
    ),
    _shot(
      'two_x5',
      19,
      12,
      selection: CandidateSelection.excluded,
      players: [t4],
    ),
    _shot(
      'two_x6',
      22,
      18,
      selection: CandidateSelection.excluded,
      reviewed: false,
      rimCheck: const {'status': 'rejected'},
    ),
    _shot(
      'two_x7',
      26,
      33,
      selection: CandidateSelection.excluded,
      reviewed: false,
      rimCheck: const {'status': 'rejected'},
    ),
    _shot(
      'two_x8',
      28,
      42,
      selection: CandidateSelection.excluded,
      reviewed: false,
      rimCheck: const {'status': 'rejected'},
    ),
    _shot(
      'thr_x1',
      17,
      10,
      selection: CandidateSelection.excluded,
      shotPoints: 3,
      players: [t2],
    ),
    _shot(
      'thr_x2',
      20,
      50,
      selection: CandidateSelection.excluded,
      shotPoints: 3,
      players: [t3],
    ),
    _shot(
      'thr_x3',
      29,
      14,
      selection: CandidateSelection.excluded,
      shotPoints: 3,
      players: [t3],
    ),
    _shot(
      'thr_x4',
      31,
      5,
      selection: CandidateSelection.excluded,
      reviewed: false,
      shotPoints: 3,
      rimCheck: const {'status': 'rejected'},
      players: [t4],
    ),
    _shot(
      'thr_x5',
      33,
      40,
      selection: CandidateSelection.excluded,
      reviewed: false,
      shotPoints: 3,
      rimCheck: const {'status': 'rejected'},
    ),
    // 4 manually marked Non-Shot clips (restorable)
    _shot(
      'ns1',
      1,
      45,
      selection: CandidateSelection.excluded,
      priorSelection: CandidateSelection.included,
      reviewed: true,
      shotPoints: 3,
      nonShotAt: stamp,
      players: [t1],
    ),
    _shot(
      'ns2',
      10,
      15,
      selection: CandidateSelection.excluded,
      priorSelection: CandidateSelection.included,
      reviewed: false,
      nonShotAt: stamp,
    ),
    _shot(
      'ns3',
      15,
      5,
      selection: CandidateSelection.excluded,
      priorSelection: CandidateSelection.excluded,
      reviewed: true,
      shotPoints: 1,
      nonShotAt: stamp,
      players: [t2],
    ),
    _shot(
      'ns4',
      28,
      12,
      selection: CandidateSelection.excluded,
      priorSelection: CandidateSelection.included,
      reviewed: false,
      nonShotAt: stamp,
    ),
    // 3 auto-filtered never-near-rim clips
    _neverNearRim('nnr1', 6, 5),
    _neverNearRim('nnr2', 14, 55),
    _neverNearRim('nnr3', 30, 12),
  ];
}

Future<void> _loadFonts() async {
  const candidates = [
    '/System/Library/Fonts/PingFang.ttc',
    '/System/Library/Fonts/Hiragino Sans GB.ttc',
    '/System/Library/Fonts/STHeiti Medium.ttc',
    '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (!await file.exists()) continue;
    final bytes = await file.readAsBytes();
    final loader = FontLoader('Inter')
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
    break;
  }
  await (FontLoader('packages/lucide_icons_flutter/Lucide')..addFont(
        rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'),
      ))
      .load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final captureDir = Platform.environment['BHE_PHASE3_SCREENSHOT_DIR'];

  setUpAll(() async {
    if (captureDir == null || captureDir.isEmpty) return;
    await _loadFonts();
  });

  testWidgets('capture mobile review and export screens at requested sizes', (
    tester,
  ) async {
    if (captureDir == null || captureDir.isEmpty) return;

    final courtFramePath = _courtFramePath;
    final courtBytes = courtFramePath == null || courtFramePath.isEmpty
        ? null
        : await tester.runAsync(() async {
            final courtFile = File(courtFramePath);
            return await courtFile.exists() ? courtFile.readAsBytes() : null;
          });
    final previousVideo = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = _StageVideoPlatform(frameBytes: courtBytes);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);

    Future<void> saveShot(GlobalKey root, String filename) async {
      await tester.pump();
      await tester.runAsync(() async {
        final boundary =
            root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        final dir = Directory(captureDir);
        await dir.create(recursive: true);
        await File(
          '${dir.path}/$filename',
        ).writeAsBytes(data!.buffer.asUint8List(), flush: true);
      });
    }

    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 16)),
        );
        await tester.pump(const Duration(milliseconds: 80));
      }
      await tester.pump(const Duration(milliseconds: 950));
      await tester.pump(const Duration(milliseconds: 220));
    }

    try {
      await tester.binding.setSurfaceSize(const Size(390, 844));

      // --- 1. Dark Chinese suite ---
      final zhFixture = MobileVideoFixture();
      await tester.runAsync(zhFixture.init);
      try {
        tester.binding.platformDispatcher.localeTestValue = const Locale('zh');
        final video = await tester.runAsync(
          () => zhFixture.file('original.mp4', 'original'),
        );
        final baseZh = zhFixture.project(video!.path);
        zhFixture.state.project = baseZh.copyWith(
          name: '周六城南球场 5v5',
          video: VideoInfo(
            path: video.path,
            name: 'original.mp4',
            sizeBytes: 8,
            durationMs: 40 * 60 * 1000,
            width: 1920,
            height: 1080,
            sha256: 'original',
          ),
          players: const ['快攻', '底角接球', '干拔跳投', '关键球'],
          candidates: _sampleCandidates(english: false),
        );
        if (courtBytes != null && courtFramePath != null) {
          zhFixture.state.coverPaths = {
            zhFixture.state.project.id: courtFramePath,
          };
        }
        final root = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: root,
            child: BheMobileApp(appState: zhFixture.state),
          ),
        );
        await tester.pump();

        // Enter Review (37 active clips = 41 total - 4 manual non-shot)
        final l10nZh = BheLocalizations.of(
          tester.element(find.byType(Scaffold).first),
        );
        final reviewBtn = find.text(l10nZh.reviewCount(37));
        await tester.ensureVisible(reviewBtn);
        await tester.pump();
        await tester.tap(reviewBtn);
        await settle();
        await saveShot(root, '01-review-dark-zh-390x844.png');
        await tester.binding.setSurfaceSize(const Size(375, 667));
        await settle();
        await saveShot(root, '02-review-dark-zh-375x667.png');
        await tester.binding.setSurfaceSize(const Size(390, 844));
        await tester.pumpAndSettle();

        // Open More Actions bottom sheet
        await tester.tap(find.byKey(const ValueKey('review-more-actions')));
        await tester.pumpAndSettle();
        await saveShot(root, '04-more-sheet-dark-zh-390x844.png');

        // Close More sheet, switch to top Non-Shot tab and capture 08
        await tester.tap(find.byTooltip('关闭').last);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('review-filter-non_shot')));
        await settle();
        await saveShot(root, '08-review-nonshot-tab-dark-zh-390x844.png');

        // Switch back to Uncertain tab, then verify 20:9 tall screen (406x885) with hint dismissed -> 0 bottom gap
        await tester.tap(find.byKey(const Key('review-filter-uncertain')));
        await settle();
        await tester.binding.setSurfaceSize(const Size(406, 885));
        await tester.tap(
          find.byKey(const ValueKey('review-non-shot-hint-close')),
        );
        await settle();
        await saveShot(root, '07-review-dark-zh-406x885-no-hint.png');
        await tester.binding.setSurfaceSize(const Size(390, 844));
        await tester.pumpAndSettle();

        // Open Review Filter sheet with selected rim & tag chips (zero checkmarks, 1px semantic borders)
        await tester.tap(find.byKey(const Key('review-player-filter')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('review-rim-filter-made')));
        await tester.tap(
          find.byKey(const Key('review-player-option-player:底角接球')),
        );
        await tester.pumpAndSettle();
        await saveShot(root, '09-review-filter-sheet-dark-zh-390x844.png');
        await tester.tap(find.text('清除'));
        await tester.pumpAndSettle();

        // Open Export Settings (original framing, equal-height framing cards)
        await tester.tap(find.byTooltip('导出').first);
        await settleExportRoute(tester);
        await settle();
        await saveShot(root, '05-export-settings-dark-zh-390x844.png');

        // Select Portrait 9:16 framing -> capture 10 (compact desktop tip row)
        final portraitCard = find.byKey(
          const ValueKey('export-framing-portrait916'),
        );
        await tester.ensureVisible(portraitCard);
        await tester.pump();
        await tester.tap(portraitCard);
        await settle();
        final desktopTip = find.byKey(
          const ValueKey('export-portrait-desktop-tip'),
        );
        await tester.ensureVisible(desktopTip);
        await settle();
        await saveShot(root, '10-export-portrait-desktop-tip-dark-zh-390x844.png');

        // Open Desktop Companion sheet -> capture 11
        await tester.tap(
          find.byKey(const ValueKey('export-portrait-desktop-tip-action')),
        );
        await tester.pumpAndSettle();
        await saveShot(root, '11-desktop-companion-sheet-dark-zh-390x844.png');
        await tester.tap(find.text('知道了'));
        await tester.pumpAndSettle();

        // Open Game Stats page (dark, ZH)
        await openExportControl(tester, 'export-stats');
        await saveShot(root, '06-game-stats-dark-zh-390x844.png');

        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() => pumpEventQueue());
      } finally {
        await tester.runAsync(zhFixture.close);
      }

      // --- 2. Light English suite ---
      final enFixture = MobileVideoFixture();
      await tester.runAsync(enFixture.init);
      try {
        SharedPreferences.setMockInitialValues({});
        tester.binding.platformDispatcher.localeTestValue = const Locale('en');
        final video = await tester.runAsync(
          () => enFixture.file('original.mp4', 'original'),
        );
        final baseEn = enFixture.project(video!.path);
        enFixture.state.project = baseEn.copyWith(
          name: 'Saturday Court 5v5',
          video: VideoInfo(
            path: video.path,
            name: 'original.mp4',
            sizeBytes: 8,
            durationMs: 40 * 60 * 1000,
            width: 1920,
            height: 1080,
            sha256: 'original',
          ),
          players: const ['Fast Break', 'Corner 3', 'Pull-up', 'Clutch'],
          candidates: _sampleCandidates(english: true),
        );
        if (courtBytes != null && courtFramePath != null) {
          enFixture.state.coverPaths = {
            enFixture.state.project.id: courtFramePath,
          };
        }
        final root = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: root,
            child: BheMobileApp(appState: enFixture.state),
          ),
        );
        await tester.pump();

        // Switch theme to Light via TopBar menu
        tester
            .widget<PopupMenuButton<String>>(
              find.byType(PopupMenuButton<String>).first,
            )
            .onSelected!('theme');
        await tester.pumpAndSettle();

        // Enter Review (light, EN)
        final l10nEn = BheLocalizations.of(
          tester.element(find.byType(Scaffold).first),
        );
        final reviewBtn = find.text(l10nEn.reviewCount(37));
        await tester.ensureVisible(reviewBtn);
        await tester.pump();
        await tester.tap(reviewBtn);
        await settle();
        await saveShot(root, '03-review-light-en-390x844.png');

        // Open Export Settings -> Game Stats (light, EN)
        await tester.tap(find.byTooltip('Export').first);
        await settleExportRoute(tester);
        await openExportControl(tester, 'export-stats');

        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() => pumpEventQueue());
      } finally {
        await tester.runAsync(enFixture.close);
      }
    } finally {
      VideoPlayerPlatform.instance = previousVideo;
      tester.binding.platformDispatcher.clearLocaleTestValue();
      await tester.binding.setSurfaceSize(null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    }
  });
}
