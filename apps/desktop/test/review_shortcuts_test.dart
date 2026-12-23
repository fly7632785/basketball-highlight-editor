import 'package:desktop/features/review/review_shortcuts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('每个审核动作在表里恰好出现一次，按键不重复', () {
    final actions = reviewShortcuts.map((item) => item.action).toList();
    expect(actions.toSet().length, actions.length);
    expect(actions.toSet(), ReviewShortcutAction.values.toSet());
    final bindings = [
      for (final item in reviewShortcuts)
        for (final key in item.keys) (key, item.needsCommand, item.needsShift),
    ];
    expect(bindings.toSet().length, bindings.length);
  });

  test('按键查表得到的动作就是键盘处理会执行的动作', () {
    ReviewShortcutAction? of(
      LogicalKeyboardKey key, {
      bool command = false,
      bool shift = false,
      PhysicalKeyboardKey? physical,
    }) => reviewShortcutActionFor(
      key,
      commandPressed: command,
      shiftPressed: shift,
      physicalKey: physical,
    );
    expect(of(LogicalKeyboardKey.space), ReviewShortcutAction.playPause);
    expect(
      of(LogicalKeyboardKey.arrowUp),
      ReviewShortcutAction.previousCandidate,
    );
    expect(
      of(LogicalKeyboardKey.arrowDown),
      ReviewShortcutAction.nextCandidate,
    );
    expect(of(LogicalKeyboardKey.arrowLeft), ReviewShortcutAction.seekBack);
    expect(of(LogicalKeyboardKey.arrowRight), ReviewShortcutAction.seekForward);
    expect(of(LogicalKeyboardKey.keyC), ReviewShortcutAction.include);
    expect(of(LogicalKeyboardKey.enter), ReviewShortcutAction.include);
    expect(of(LogicalKeyboardKey.keyX), ReviewShortcutAction.exclude);
    expect(of(LogicalKeyboardKey.backquote), ReviewShortcutAction.exclude);
    // 非投篮：Backspace（Mac 物理 delete）、Delete 与 Shift+X；严禁绑定 Cmd/Ctrl+Backspace。
    expect(of(LogicalKeyboardKey.backspace), ReviewShortcutAction.markNonShot);
    expect(of(LogicalKeyboardKey.delete), ReviewShortcutAction.markNonShot);
    expect(of(LogicalKeyboardKey.keyV), ReviewShortcutAction.markNonShot);
    expect(
      of(LogicalKeyboardKey.keyX, shift: true),
      ReviewShortcutAction.markNonShot,
    );
    expect(of(LogicalKeyboardKey.backspace, command: true), isNull);
    expect(of(LogicalKeyboardKey.delete, command: true), isNull);
    // 分值：Cmd/Ctrl + 1 / 3 / 0；不绑定 Cmd/Ctrl + 2。
    expect(
      of(LogicalKeyboardKey.digit1, command: true),
      ReviewShortcutAction.toggleOnePoint,
    );
    expect(
      of(LogicalKeyboardKey.numpad1, command: true),
      ReviewShortcutAction.toggleOnePoint,
    );
    expect(
      of(LogicalKeyboardKey.digit3, command: true),
      ReviewShortcutAction.toggleThreePoint,
    );
    expect(
      of(LogicalKeyboardKey.digit0, command: true),
      ReviewShortcutAction.clearShotPoints,
    );
    expect(of(LogicalKeyboardKey.digit2, command: true), isNull);
    expect(of(LogicalKeyboardKey.keyL, shift: true), ReviewShortcutAction.loop);
    expect(
      of(LogicalKeyboardKey.keyA, shift: true),
      ReviewShortcutAction.annotations,
    );
    // 音量：M 静音，- / =（含数字键盘 +/-）调音量；方向键仍归候选翻页。
    expect(of(LogicalKeyboardKey.keyM), ReviewShortcutAction.toggleMute);
    expect(of(LogicalKeyboardKey.minus), ReviewShortcutAction.volumeDown);
    expect(of(LogicalKeyboardKey.equal), ReviewShortcutAction.volumeUp);
    expect(of(LogicalKeyboardKey.add), ReviewShortcutAction.volumeUp);
    // 撤销必须带 Cmd/Ctrl；单按 Z 跳过。
    expect(
      of(LogicalKeyboardKey.keyZ, command: true),
      ReviewShortcutAction.undo,
    );
    expect(of(LogicalKeyboardKey.keyZ), ReviewShortcutAction.skip);
    expect(of(LogicalKeyboardKey.keyL), isNull);
    expect(of(LogicalKeyboardKey.keyA), isNull);
    expect(of(LogicalKeyboardKey.keyC, command: true), isNull);
    // 球员标签键不在这张表里，由单独的键位表处理。
    expect(of(LogicalKeyboardKey.digit1), isNull);
  });

  test('Mac 显示 ⌘，Windows 显示 Ctrl', () {
    final undo = reviewShortcuts.firstWhere(
      (item) => item.action == ReviewShortcutAction.undo,
    );
    expect(shortcutKeysText(undo, isMac: true), '⌘+Z');
    expect(shortcutKeysText(undo, isMac: false), 'Ctrl+Z');
    final nonShot = reviewShortcuts.firstWhere(
      (item) => item.action == ReviewShortcutAction.markNonShot,
    );
    expect(shortcutKeysText(nonShot, isMac: true), 'V / ⌫ / Shift+X');
    expect(shortcutKeysText(nonShot, isMac: false), 'V / Delete / Shift+X');
    final onePt = reviewShortcuts.firstWhere(
      (item) => item.action == ReviewShortcutAction.toggleOnePoint,
    );
    expect(shortcutKeysText(onePt, isMac: true), '⌘+1');
    expect(shortcutKeysText(onePt, isMac: false), 'Ctrl+1');
    final threePt = reviewShortcuts.firstWhere(
      (item) => item.action == ReviewShortcutAction.toggleThreePoint,
    );
    expect(shortcutKeysText(threePt, isMac: true), '⌘+3');
    expect(shortcutKeysText(threePt, isMac: false), 'Ctrl+3');
    final include = reviewShortcuts.firstWhere(
      (item) => item.action == ReviewShortcutAction.include,
    );
    expect(shortcutKeysText(include, isMac: true), 'C / Enter');
    // 新增的音量键在 Mac / Windows 上显示一致（没有修饰键）。
    final volumeUp = reviewShortcuts.firstWhere(
      (item) => item.action == ReviewShortcutAction.volumeUp,
    );
    expect(shortcutKeysText(volumeUp, isMac: true), '= / +');
    expect(shortcutKeysText(volumeUp, isMac: false), '= / +');
    final mute = reviewShortcuts.firstWhere(
      (item) => item.action == ReviewShortcutAction.toggleMute,
    );
    expect(shortcutKeysText(mute, isMac: true), 'M');
    expect(shortcutKeysText(mute, isMac: false), 'M');
  });

  test('球员标签键位说明来自键位表', () {
    expect(playerShortcutKeysText(), '1–9');
    expect(reviewPlayerKeys.length, 10);
  });

  test('调整范围窗口的快捷键常量就是文字里写的 I / O', () {
    expect(keyCapLabel(rangeSetStartKey), 'I');
    expect(keyCapLabel(rangeSetEndKey), 'O');
  });

  testWidgets('快捷键一览列出分组快捷键、非投篮与 1/3 分，且无虚构 ? 提示', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.macOS),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showReviewShortcutsDialog(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shortcuts-dialog')), findsOneWidget);
    expect(find.text('⌫'), findsOneWidget);
    expect(find.text('Shift + X'), findsOneWidget);
    expect(find.text('Backspace'), findsNothing);
    expect(find.text('⌘ + 1'), findsOneWidget);
    expect(find.text('⌘ + 3'), findsOneWidget);
    expect(find.text('1–9'), findsOneWidget);
    expect(find.text('A–G'), findsOneWidget);
    expect(find.text('Q–T'), findsOneWidget);
    expect(find.text('H–L'), findsOneWidget);
    expect(find.text('Y–O'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('把当前位置设为开始'), findsOneWidget);
    expect(find.textContaining('随时按 ?'), findsNothing);
    // 切换「投篮人整理」和「9:16 竖屏挑选」页签
    await tester.tap(find.byKey(const ValueKey('shortcuts-tab-1')));
    await tester.pumpAndSettle();
    expect(find.text('⌫'), findsOneWidget);
    expect(find.text('Shift + X'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('shortcuts-tab-2')));
    await tester.pumpAndSettle();
    expect(find.text('导出这个片段'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
