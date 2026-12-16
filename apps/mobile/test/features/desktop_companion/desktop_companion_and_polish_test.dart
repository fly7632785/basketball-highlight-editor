import 'package:bhe_core/bhe_core.dart';
import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:bhe_mobile/mobile_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../../support/export_settings_actions.dart';
import '../../support/fake_video_platform.dart';
import '../../support/mobile_video_fixture.dart';

Candidate _cand(
  String id,
  int sec, {
  CandidateSelection selection = CandidateSelection.included,
  bool reviewed = true,
  DateTime? nonShotAt,
  List<String> players = const [],
}) => Candidate(
  id: id,
  startMs: sec * 1000,
  endMs: (sec + 4) * 1000,
  eventMs: (sec + 2) * 1000,
  selection: selection,
  reviewed: reviewed,
  nonShotAt: nonShotAt,
  players: players,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MobileVideoFixture fixture;
  late VideoPlayerPlatform previousVideo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    previousVideo = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = FakeVideoPlatform();
    fixture = MobileVideoFixture();
    await fixture.init();
    final source = await fixture.file('game.mp4', 'video');
    final stamp = DateTime.utc(2026, 12, 16, 10);
    fixture.state.project = fixture
        .project(source.path)
        .copyWith(
          name: '测试比赛',
          video: VideoInfo(
            path: source.path,
            name: 'game.mp4',
            sizeBytes: 1024,
            durationMs: 180000,
            width: 1920,
            height: 1080,
            sha256: 'game',
          ),
          players: const ['快攻', '底角接球'],
          candidates: [
            _cand('g1', 10, players: const ['快攻']),
            _cand('u1', 30, reviewed: false, players: const ['底角接球']),
            _cand(
              'ns1',
              50,
              selection: CandidateSelection.excluded,
              nonShotAt: stamp,
            ),
          ],
        );
  });

  tearDown(() async {
    VideoPlayerPlatform.instance = previousVideo;
    await fixture.close();
  });

  testWidgets('review filter sheet omits duplicate non-shot restore row', (
    tester,
  ) async {
    tester.binding.platformDispatcher.localeTestValue = const Locale('zh');
    addTearDown(tester.binding.platformDispatcher.clearLocaleTestValue);

    await tester.pumpWidget(BheMobileApp(appState: fixture.state));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final l10n = BheLocalizations.of(
      tester.element(find.byType(Scaffold).first),
    );
    await tester.ensureVisible(find.text(l10n.reviewCount(2)));
    await tester.pump();
    await tester.tap(find.text(l10n.reviewCount(2)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.byKey(const Key('review-player-filter')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const Key('review-filter-non-shot-restore')), findsNothing);
    expect(find.textContaining('查看非投篮片段'), findsNothing);
    expect(find.byKey(const Key('review-apply-filters')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'export framing cards match height within 0.5px and portrait shows desktop tip',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final locale in const [Locale('zh'), Locale('en')]) {
        tester.binding.platformDispatcher.localeTestValue = locale;
        await tester.pumpWidget(BheMobileApp(appState: fixture.state));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        final l10n = BheLocalizations.of(
          tester.element(find.byType(Scaffold).first),
        );
        await tester.tap(find.byTooltip(l10n.navExport).first);
        await settleExportRoute(tester);

        final originalFinder = find.byKey(
          const ValueKey('export-framing-original'),
        );
        final portraitFinder = find.byKey(
          const ValueKey('export-framing-portrait916'),
        );
        await tester.ensureVisible(originalFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final originalSize = tester.getSize(originalFinder);
        final portraitSize = tester.getSize(portraitFinder);
        expect(
          (originalSize.height - portraitSize.height).abs(),
          lessThan(0.5),
          reason: 'Framing cards must match height for locale=$locale',
        );

        expect(
          find.byKey(const ValueKey('export-portrait-desktop-tip')),
          findsNothing,
        );
        await tester.tap(portraitFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final tipAction = find.byKey(
          const ValueKey('export-portrait-desktop-tip-action'),
        );
        expect(
          find.byKey(const ValueKey('export-portrait-desktop-tip')),
          findsOneWidget,
        );
        await tester.ensureVisible(tipAction);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(tipAction);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          find.byKey(const ValueKey('desktop-companion-sheet')),
          findsOneWidget,
        );

        if (isMobileStoreBuild) {
          expect(
            find.byKey(const ValueKey('desktop-companion-store-guide')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('desktop-companion-copy-url')),
            findsNothing,
          );
          for (final text in tester.widgetList<Text>(find.byType(Text))) {
            final data = text.data ?? '';
            expect(data.toLowerCase(), isNot(contains('http')));
            expect(data.toLowerCase(), isNot(contains('bhe.jafir.top')));
          }
        } else {
          expect(
            find.byKey(const ValueKey('desktop-companion-open-site')),
            findsOneWidget,
          );
          expect(find.text(mobileDesktopWebsiteUrl), findsOneWidget);
        }

        await tester.pumpWidget(const SizedBox());
      }
      tester.binding.platformDispatcher.clearLocaleTestValue();
    },
  );

  testWidgets(
    'desktop companion sheet enforces store zero-URL compliance and open-channel URL copy',
    (tester) async {
      final copied = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copied.add((call.arguments as Map)['text'] as String);
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      final chinese = RegExp(r'[\u4E00-\u9FFF]');

      // 1. Store mode (ZH & EN): zero URLs, zero copy button, zero Chinese in EN
      for (final locale in const [Locale('zh'), Locale('en')]) {
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            supportedLocales: BheLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    key: const ValueKey('open-store-sheet'),
                    onPressed: () =>
                        showDesktopCompanionSheet(context, storeBuild: true),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('open-store-sheet')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('desktop-companion-store-guide')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('desktop-companion-open-site')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('desktop-companion-copy-url')),
          findsNothing,
        );
        for (final text in tester.widgetList<Text>(
          find.descendant(
            of: find.byKey(const ValueKey('desktop-companion-sheet')),
            matching: find.byType(Text),
          ),
        )) {
          final data = text.data ?? '';
          expect(data.toLowerCase(), isNot(contains('http')));
          expect(data.toLowerCase(), isNot(contains('bhe.jafir.top')));
          expect(data.toLowerCase(), isNot(contains('.top')));
          if (locale.languageCode == 'en') {
            expect(data, isNot(matches(chinese)));
          }
        }
        await tester.pumpWidget(const SizedBox());
      }

      // 2. Non-store mode: shows website URL and copies to clipboard
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: BheLocalizations.localizationsDelegates,
          supportedLocales: BheLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  key: const ValueKey('open-open-sheet'),
                  onPressed: () =>
                      showDesktopCompanionSheet(context, storeBuild: false),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-open-sheet')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('desktop-companion-open-site')),
        findsOneWidget,
      );
      expect(find.text(mobileDesktopWebsiteUrl), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('desktop-companion-copy-url')));
      await tester.pumpAndSettle();
      expect(copied, [mobileDesktopWebsiteUrl]);
    },
  );

  testWidgets(
    'project list desktop tip persists dismissal while top-right menu entry remains',
    (tester) async {
      tester.binding.platformDispatcher.localeTestValue = const Locale('zh');
      addTearDown(tester.binding.platformDispatcher.clearLocaleTestValue);

      await tester.pumpWidget(BheMobileApp(appState: fixture.state));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Open Project List page from project header sheet
      await tester.tap(find.byKey(const ValueKey('project-name-rename')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('project-action-projects')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byKey(const ValueKey('project-list-more-menu')),
        findsOneWidget,
      );

      // Tip is visible on Project List page
      final tipFinder = find.byKey(const ValueKey('project-list-desktop-tip'));
      await tester.ensureVisible(tipFinder);
      await tester.pump();
      expect(tipFinder, findsOneWidget);

      // Dismiss via X button
      await tester.tap(
        find.byKey(const ValueKey('project-list-desktop-tip-close')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tipFinder, findsNothing);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(kDesktopTipDismissedPrefKey), isTrue);

      // Top-right ... menu still exposes permanent desktop entry
      await tester.tap(find.byKey(const ValueKey('project-list-more-menu')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(
        find.byKey(const ValueKey('project-list-desktop-companion')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byKey(const ValueKey('desktop-companion-sheet')),
        findsOneWidget,
      );
      await tester.tap(find.text('知道了'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Rebuild app with persisted preferences: tip remains permanently hidden
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(BheMobileApp(appState: fixture.state));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('project-list-desktop-tip')), findsNothing);

      await tester.pumpWidget(const SizedBox());
    },
  );
}
