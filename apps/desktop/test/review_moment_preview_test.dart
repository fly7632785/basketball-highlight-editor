import 'dart:convert';
import 'dart:io';
import 'package:desktop/features/review/review_screen.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'review_advance_playback_test.dart' show MemoryPlayback;
import 'tiers_ui_test.dart' as harness;

class _Playback extends MemoryPlayback {
  @override
  Future<void> open(Playable playable, {bool play = true}) async {
    await super.open(playable, play: play);
    durationController.add(state.duration);
  }

  @override
  Future<void> seek(Duration position) async {
    await super.seek(position);
    positionController.add(position);
  }
}

class _Project extends harness.FakeProject {
  @override
  Future<void> updateClipRange(String id, int startMs, int endMs) async {
    undo.add(state);
    undoIds.add(id);
    state = state.copyWith(
      candidates: [
        for (final c in state.candidates)
          if (c['id'] == id)
            {...c, 'review_start_ms': startMs, 'review_end_ms': endMs}
          else
            c,
      ],
    );
  }
}

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
      'courtside.sidebar_extended': false,
    }),
  );
  Future<({_Project project, _Playback player, File file})> launch(
    WidgetTester tester, {
    Locale locale = const Locale('zh'),
    Brightness brightness = Brightness.dark,
    Size size = const Size(1600, 1000),
    bool unreliable = false,
  }) async {
    final dir = Directory.systemTemp.createTempSync('bhe-moment-test-');
    final file = File('${dir.path}/synthetic.mp4')..writeAsBytesSync([0]);
    addTearDown(() => dir.deleteSync(recursive: true));
    final n = _Project();
    n.initial = harness.fixture().copyWith(
      statistics: const {
        'project': {'id': 'moment-demo', 'name': 'Review demo'},
      },
      players: const [],
      candidates: [
        for (final i in [3, 4, 5])
          {
            ...harness.fixture().candidates[i],
            'tags': <Map<String, dynamic>>[],
            'event_time_ms': i * 9000 + 3000,
            'default_end_ms': i * 9000 + 5000,
            'evidence_json': {
              'analysis_source': unreliable ? 'coarse' : 'refined',
            },
          },
      ],
      video: {'id': 'v1', 'source_path': file.path, 'duration_ms': 600000},
      videoPath: file.path,
      reviewVideoPath: file.path,
    );
    final p = _Playback();
    await harness.pump(
      tester,
      n,
      locale: locale,
      brightness: brightness,
      size: size,
      reviewScreen: ReviewScreen(playbackPlayer: Player(platformPlayer: p)),
    );
    return (project: n, player: p, file: file);
  }

  Future<void> shift(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'defaults to moment preview and both states persist across candidates',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final h = await launch(tester);
      final before = jsonEncode(h.project.current.candidates);
      // No local preference: the short window around the basket comes first.
      expect(h.player.state.position.inMilliseconds, 29200);
      expect(h.player.state.playing, isFalse);
      expect(find.byKey(const Key('review-moment-preview')), findsOneWidget);
      expect(find.byKey(const Key('review-full-clip')), findsOneWidget);
      final momentPill = find.descendant(
        of: find.byKey(const Key('review-moment-preview')),
        matching: find.byType(Material),
      );
      final fullPill = find.descendant(
        of: find.byKey(const Key('review-full-clip')),
        matching: find.byType(Material),
      );
      final active = AppColors.of(
        tester.element(find.byKey(const Key('review-moment-preview'))),
      ).orange.withValues(alpha: .92);
      expect(tester.widget<Material>(momentPill.first).color, active);
      expect(tester.widget<Material>(fullPill.first).color, isNot(active));

      // Choosing the complete clip persists, so the next candidate keeps it.
      await tester.tap(find.byKey(const Key('review-full-clip')));
      await tester.pumpAndSettle();
      expect(h.player.state.position.inMilliseconds, 27000);
      expect(h.player.state.playing, isTrue);
      expect(prefs.getBool('bhe.review.moment_preview_v1'), isFalse);
      expect(jsonEncode(h.project.current.candidates), before);
      expect(tester.widget<Material>(fullPill.first).color, active);
      expect(tester.widget<Material>(momentPill.first).color, isNot(active));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.pumpAndSettle();
      expect(h.player.state.position.inMilliseconds, 36000);

      // Shift+P switches the persistent preference back to the short window.
      await shift(tester, LogicalKeyboardKey.keyP);
      expect(h.player.state.position.inMilliseconds, 38200);
      expect(prefs.getBool('bhe.review.moment_preview_v1'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.pumpAndSettle();
      expect(h.player.state.position.inMilliseconds, 47200);

      // Shift+F returns to the complete clip and stores that choice.
      await shift(tester, LogicalKeyboardKey.keyF);
      expect(h.player.state.position.inMilliseconds, 45000);
      expect(prefs.getBool('bhe.review.moment_preview_v1'), isFalse);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('saved full-clip preference starts complete', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('bhe.review.moment_preview_v1', false);
    final h = await launch(tester);
    expect(h.player.state.position.inMilliseconds, 27000);
    expect(find.byKey(const Key('review-full-clip')), findsOneWidget);
    await tester.tap(find.byKey(const Key('review-moment-preview')));
    await tester.pumpAndSettle();
    expect(h.player.state.position.inMilliseconds, 29200);
    expect(prefs.getBool('bhe.review.moment_preview_v1'), isTrue);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'saved preference loads paused, loop uses short start and original source stays full',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('bhe.review.moment_preview_v1', true);
      final h = await launch(tester);
      expect(h.player.state.position.inMilliseconds, 29200);
      expect(h.player.state.playing, isFalse);
      await h.player.play();
      await h.player.seek(const Duration(milliseconds: 31200));
      await tester.pumpAndSettle();
      expect(h.player.state.position.inMilliseconds, 29200);
      expect(h.player.state.playing, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('unreliable anchor falls back quietly', (tester) async {
    final h = await launch(tester, unreliable: true);
    expect(find.byKey(const Key('review-moment-preview')), findsNothing);
    await shift(tester, LogicalKeyboardKey.keyP);
    expect(h.player.state.position.inMilliseconds, 27000);
    expect(find.byKey(const Key('review-full-clip')), findsNothing);
    expect(h.player.state.playing, isFalse);
    expect(
      (await SharedPreferences.getInstance()).getBool(
        'bhe.review.moment_preview_v1',
      ),
      isNot(true),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'range editing leaves short preview and undo keeps complete boundaries',
    (tester) async {
      final h = await launch(tester);
      await shift(tester, LogicalKeyboardKey.keyP);
      // The fake source is deliberately not decoded by the native range player.
      h.file.deleteSync();
      await tester.tap(find.byTooltip('调整片段范围'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      );
      expect(
        tester.widget<TextField>(fields.at(0)).controller!.text,
        startsWith('00:27'),
      );
      expect(
        tester.widget<TextField>(fields.at(1)).controller!.text,
        startsWith('00:32'),
      );
      // The dialog works on the complete adjusted range, but that view is
      // local to this candidate only.
      expect(find.byKey(const Key('review-full-clip')), findsOneWidget);
      await tester.enterText(fields.at(0), '00:28');
      await tester.enterText(fields.at(1), '00:31');
      await tester.pumpAndSettle();
      await tester.tap(find.text('应用'));
      await tester.pumpAndSettle();
      expect(h.project.current.candidates.first['review_start_ms'], 28000);
      expect(h.player.state.position.inMilliseconds, 28000);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(h.player.state.position.inMilliseconds, 27000);
      expect(h.project.current.candidates.first['review_start_ms'], isNull);
      // The complete view stays a one-candidate result of the range edit; the
      // stored preference still asks for the short window.
      expect(
        (await SharedPreferences.getInstance()).getBool(
          'bhe.review.moment_preview_v1',
        ),
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.pumpAndSettle();
      expect(h.player.state.position.inMilliseconds, 38200);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'original source ignores moment window and returning restores it',
    (tester) async {
      final h = await launch(tester);
      await shift(tester, LogicalKeyboardKey.keyP);
      await tester.tap(find.text('原视频'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('review-moment-preview')), findsNothing);
      expect(h.player.state.position.inMilliseconds, 27000);
      expect(h.player.state.playing, isFalse);
      await h.player.play();
      await h.player.seek(const Duration(milliseconds: 31200));
      await tester.pumpAndSettle();
      expect(h.player.state.position.inMilliseconds, 31200);
      expect(h.player.state.playing, isTrue);
      await tester.tap(find.text('单段预览'));
      await tester.pumpAndSettle();
      expect(h.player.state.position.inMilliseconds, 29200);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'disabling loop pauses at the short end, full clip loops at complete end',
    (tester) async {
      final h = await launch(tester);
      await shift(tester, LogicalKeyboardKey.keyP);
      await shift(tester, LogicalKeyboardKey.keyL);
      await h.player.play();
      await h.player.seek(const Duration(milliseconds: 31200));
      await tester.pumpAndSettle();
      expect(h.player.state.playing, isFalse);
      await shift(tester, LogicalKeyboardKey.keyF);
      expect(h.player.state.position.inMilliseconds, 27000);
      await shift(tester, LogicalKeyboardKey.keyL);
      await h.player.seek(const Duration(milliseconds: 32000));
      await tester.pumpAndSettle();
      expect(h.player.state.position.inMilliseconds, 27000);
      expect(h.player.state.playing, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('moment controls wrap at the minimum window without clipping', (tester) async {
    await launch(tester, size: const Size(1040, 760), locale: const Locale('en'));
    await shift(tester, LogicalKeyboardKey.keyP);
    final bounds = tester.getRect(find.byKey(const Key('review-video-controls-inset')));
    final toggle = tester.getRect(find.byKey(const Key('review-moment-preview')));
    final full = tester.getRect(find.byKey(const Key('review-full-clip')));
    expect(toggle.left, greaterThanOrEqualTo(bounds.left));
    expect(full.right, lessThanOrEqualTo(bounds.right));
    expect(tester.takeException(), isNull);
  });
  for (final english in [false, true]) {
    testWidgets(
      'review screenshot and layout ${english ? 'en-light' : 'zh-dark'}',
      (tester) async {
        await launch(
          tester,
          locale: Locale(english ? 'en' : 'zh'),
          brightness: english ? Brightness.light : Brightness.dark,
          size: const Size(1600, 1000),
        );
        // The short window is the default; switch to the complete clip for the
        // second look of the same candidate.
        expect(find.byKey(const Key('review-full-clip')), findsOneWidget);
        if (!english) await harness.screenshot(tester, 'moment-zh-dark-preview');
        await tester.tap(find.byKey(const Key('review-full-clip')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('review-moment-preview')), findsOneWidget);
        if (english) {
          for (final text in tester.widgetList<Text>(find.byType(Text))) {
            expect(
              text.data ?? text.textSpan?.toPlainText() ?? '',
              isNot(matches(RegExp(r'[\u3400-\u9fff]'))),
            );
          }
        }
        await harness.screenshot(
          tester,
          english ? 'moment-en-light-full' : 'moment-zh-dark-full',
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
