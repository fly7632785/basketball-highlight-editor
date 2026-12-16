import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:bhe_mobile/mobile_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import '../../support/fake_video_platform.dart';
import '../../support/mobile_video_fixture.dart';
import '../../support/wait_project_writes.dart';

void main() {
  late MobileVideoFixture f;
  setUp(() async {
    f = MobileVideoFixture();
    await f.init();
  });
  tearDown(() => f.close());
  testWidgets('add and clear tags are saved as one edit each', (tester) async {
    final old = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = FakeVideoPlatform();
    tester.binding.platformDispatcher.localeTestValue = const Locale('zh');
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() async {
      VideoPlayerPlatform.instance = old;
      tester.binding.platformDispatcher.clearLocaleTestValue();
      await tester.binding.setSurfaceSize(null);
    });
    f.state.project = f
        .project('${f.root.path}/missing.mp4')
        .copyWith(players: ['Alice', 'Bob']);
    await tester.pumpWidget(BheMobileApp(appState: f.state));
    await tester.pump();
    final context = tester.element(find.byType(Scaffold).first);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations)!;
    await tester.ensureVisible(find.text(l10n.reviewCount(1)));
    await tester.pump();
    await tester.tap(find.text(l10n.reviewCount(1)));
    await tester.pump();
    await tester.tap(find.byKey(const Key('review-filter-included')));
    await tester.pump();
    Future<void> open(String player) async {
      await tester.tap(find.byTooltip(l10n.text('标签：$player')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> apply() async {
      final button = find.byKey(const ValueKey('apply-candidate-tags'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      await waitProjectWrites(tester, f.state.pendingProjectWrites);
      await tester.pump();
    }

    await open('Alice');
    await tester.tap(find.text(l10n.text('新建标签')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.enterText(find.byType(TextField).last, 'Carol');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await waitProjectWrites(tester, f.state.pendingProjectWrites);
    await tester.pumpAndSettle();
    expect(f.state.project.players, ['Alice', 'Bob', 'Carol']);
    expect(f.state.project.candidates.single.effectivePlayers, ['Alice']);
    await apply();
    expect(f.state.project.candidates.single.players, ['Alice', 'Carol']);
    await open('Alice, Carol');
    await tester.ensureVisible(find.text(l10n.text('清除标签')));
    await tester.tap(find.text(l10n.text('清除标签')));
    await tester.pump();
    expect(f.state.project.candidates.single.players, ['Alice', 'Carol']);
    await apply();
    expect(f.state.project.candidates.single.players, isEmpty);
    await tester.tap(find.byKey(const ValueKey('review-undo-bottom')));
    await tester.pump();
    await waitProjectWrites(tester, f.state.pendingProjectWrites);
    await tester.pumpAndSettle();
    expect(f.state.project.candidates.single.players, ['Alice', 'Carol']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'unchanged apply, duplicate new tag, and rapid multi-tag toggle never show false save error',
    (tester) async {
      final old = VideoPlayerPlatform.instance;
      VideoPlayerPlatform.instance = FakeVideoPlatform();
      tester.binding.platformDispatcher.localeTestValue = const Locale('zh');
      await tester.binding.setSurfaceSize(const Size(375, 667));
      addTearDown(() async {
        VideoPlayerPlatform.instance = old;
        tester.binding.platformDispatcher.clearLocaleTestValue();
        await tester.binding.setSurfaceSize(null);
      });
      f.state.project = f
          .project('${f.root.path}/missing.mp4')
          .copyWith(players: ['Alice', 'Bob', 'Carol']);
      await tester.pumpWidget(BheMobileApp(appState: f.state));
      await tester.pump();
      final context = tester.element(find.byType(Scaffold).first);
      final l10n = Localizations.of<BheLocalizations>(
        context,
        BheLocalizations,
      )!;
      await tester.ensureVisible(find.text(l10n.reviewCount(1)));
      await tester.pump();
      await tester.tap(find.text(l10n.reviewCount(1)));
      await tester.pump();
      await tester.tap(find.byKey(const Key('review-filter-included')));
      await tester.pump();

      // 1. Open tag sheet and tap Apply with unchanged selection -> no false error.
      await tester.tap(find.byTooltip(l10n.text('标签：Alice')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('apply-candidate-tags')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await waitProjectWrites(tester, f.state.pendingProjectWrites);
      await tester.pump();
      expect(find.text('保存失败，请重试'), findsNothing);
      expect(f.state.reviewHistory.allEntries, isEmpty);
      expect(f.state.project.candidates.single.effectivePlayers, ['Alice']);

      // 2. Duplicate new tag name -> selects existing tag cleanly, no false error.
      await tester.tap(find.byTooltip(l10n.text('标签：Alice')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text(l10n.text('新建标签')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.enterText(find.byType(TextField).last, 'Alice');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await waitProjectWrites(tester, f.state.pendingProjectWrites);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('保存失败，请重试'), findsNothing);
      expect(f.state.project.players, ['Alice', 'Bob', 'Carol']);
      await tester.tap(find.byKey(const ValueKey('apply-candidate-tags')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await waitProjectWrites(tester, f.state.pendingProjectWrites);
      expect(find.text('保存失败，请重试'), findsNothing);

      // 3. Rapid sequential quick-tag toggles save multi-tags cleanly without overwriting.
      final bobChip = find.widgetWithText(FilterChip, 'Bob');
      final carolChip = find.widgetWithText(FilterChip, 'Carol');
      await tester.ensureVisible(carolChip);
      await tester.pump();
      await tester.tap(bobChip);
      await tester.tap(carolChip);
      await tester.pump();
      await waitProjectWrites(tester, f.state.pendingProjectWrites);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('保存失败，请重试'), findsNothing);
      expect(f.state.project.candidates.single.effectivePlayers, [
        'Alice',
        'Bob',
        'Carol',
      ]);

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'typing new tag and tapping apply auto-creates it, and inline add supports consecutive tags',
    (tester) async {
      final old = VideoPlayerPlatform.instance;
      VideoPlayerPlatform.instance = FakeVideoPlatform();
      tester.binding.platformDispatcher.localeTestValue = const Locale('zh');
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() async {
        VideoPlayerPlatform.instance = old;
        tester.binding.platformDispatcher.clearLocaleTestValue();
        await tester.binding.setSurfaceSize(null);
      });
      f.state.project = f
          .project('${f.root.path}/missing.mp4')
          .copyWith(players: ['Alice']);
      await tester.pumpWidget(BheMobileApp(appState: f.state));
      await tester.pump();
      final context = tester.element(find.byType(Scaffold).first);
      final l10n = Localizations.of<BheLocalizations>(
        context,
        BheLocalizations,
      )!;
      await tester.ensureVisible(find.text(l10n.reviewCount(1)));
      await tester.pump();
      await tester.tap(find.text(l10n.reviewCount(1)));
      await tester.pump();
      await tester.tap(find.byKey(const Key('review-filter-included')));
      await tester.pump();

      // 1. Type a new tag without tapping "添加", tap "应用标签" directly -> auto-created & saved.
      await tester.tap(find.byTooltip(l10n.text('标签：Alice')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text(l10n.text('新建标签')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.enterText(find.byType(TextField).last, '扣篮');
      await tester.pump();
      expect(
        tester.widget(find.byKey(const ValueKey('add-new-tag-inline'))),
        isA<FilledButton>(),
      );
      await tester.tap(find.byKey(const ValueKey('apply-candidate-tags')));
      await tester.pump();
      await waitProjectWrites(tester, f.state.pendingProjectWrites);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('保存失败，请重试'), findsNothing);
      expect(f.state.project.players, ['Alice', '扣篮']);
      expect(f.state.project.candidates.single.effectivePlayers, [
        'Alice',
        '扣篮',
      ]);

      // 2. Continuously add two tags via inline "添加" without reopening "新建标签",
      //    plus type an existing tag and tap "应用标签" directly (silent reuse, zero error).
      await tester.tap(find.byTooltip(l10n.text('标签：Alice, 扣篮')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text(l10n.text('新建标签')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.enterText(find.byType(TextField).last, '后仰');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('add-new-tag-inline')));
      await tester.pump();
      await waitProjectWrites(tester, f.state.pendingProjectWrites);
      await tester.pump(const Duration(milliseconds: 250));

      // Input stays open and cleared for consecutive tag entry.
      expect(find.byType(TextField), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, '快攻');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('add-new-tag-inline')));
      await tester.pump();
      await waitProjectWrites(tester, f.state.pendingProjectWrites);
      await tester.pump(const Duration(milliseconds: 250));

      // Type duplicate existing tag name and tap Apply directly -> no error, no duplicate roster item.
      await tester.enterText(find.byType(TextField).last, 'Alice');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('apply-candidate-tags')));
      await tester.pump();
      await waitProjectWrites(tester, f.state.pendingProjectWrites);
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('保存失败，请重试'), findsNothing);
      expect(f.state.project.players, ['Alice', '扣篮', '后仰', '快攻']);
      expect(f.state.project.candidates.single.effectivePlayers, [
        'Alice',
        '扣篮',
        '后仰',
        '快攻',
      ]);

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
