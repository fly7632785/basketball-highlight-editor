import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_colors.dart';
import '../../theme/tokens.dart';

/// 审核页的快捷键。键盘处理（review_screen 的 `_handleShortcut`）和新手引导、
/// 「快捷键一览」都读这一张表，改键只改这里。
enum ReviewShortcutAction {
  skip,
  playPause,
  seekBack,
  seekForward,
  previousCandidate,
  nextCandidate,
  include,
  exclude,
  markNonShot,
  toggleOnePoint,
  toggleThreePoint,
  clearShotPoints,
  undo,
  loop,
  annotations,
  momentPreview,
  fullClip,
  toggleMute,
  volumeDown,
  volumeUp,
}

class ReviewShortcut {
  const ReviewShortcut(this.action, this.label, this.keys, {this.note});

  final ReviewShortcutAction action;

  /// 中文原文，显示时经 `bheText` 翻译。
  final String label;
  final List<LogicalKeyboardKey> keys;

  /// 补充说明（中文原文），例如 Shift 的细调。
  final String? note;

  bool get needsShift =>
      action == ReviewShortcutAction.annotations ||
      action == ReviewShortcutAction.loop ||
      action == ReviewShortcutAction.momentPreview ||
      action == ReviewShortcutAction.fullClip;

  /// 需要同时按 Cmd（Mac）/ Ctrl（Windows）。
  bool get needsCommand =>
      action == ReviewShortcutAction.undo ||
      action == ReviewShortcutAction.toggleOnePoint ||
      action == ReviewShortcutAction.toggleThreePoint ||
      action == ReviewShortcutAction.clearShotPoints;
}

const List<ReviewShortcut> reviewShortcuts = [
  ReviewShortcut(ReviewShortcutAction.skip, '跳过（留在疑似）', [
    LogicalKeyboardKey.keyZ,
  ]),
  ReviewShortcut(ReviewShortcutAction.playPause, '播放 / 暂停', [
    LogicalKeyboardKey.space,
  ]),
  ReviewShortcut(
    ReviewShortcutAction.seekBack,
    '后退 2 秒',
    [LogicalKeyboardKey.arrowLeft],
    note: '加 Shift 后退 0.1 秒',
  ),
  ReviewShortcut(
    ReviewShortcutAction.seekForward,
    '前进 2 秒',
    [LogicalKeyboardKey.arrowRight],
    note: '加 Shift 前进 0.1 秒',
  ),
  ReviewShortcut(ReviewShortcutAction.previousCandidate, '上一段', [
    LogicalKeyboardKey.arrowUp,
  ]),
  ReviewShortcut(ReviewShortcutAction.nextCandidate, '下一段', [
    LogicalKeyboardKey.arrowDown,
  ]),
  ReviewShortcut(ReviewShortcutAction.include, '判为进球', [
    LogicalKeyboardKey.keyC,
    LogicalKeyboardKey.enter,
  ]),
  ReviewShortcut(ReviewShortcutAction.exclude, '标为未进', [
    LogicalKeyboardKey.keyX,
    LogicalKeyboardKey.backquote,
  ]),
  ReviewShortcut(ReviewShortcutAction.markNonShot, '标为非投篮', [
    LogicalKeyboardKey.backspace,
    LogicalKeyboardKey.delete,
  ]),
  ReviewShortcut(ReviewShortcutAction.toggleOnePoint, '标 1 分（罚球）', [
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.numpad1,
  ]),
  ReviewShortcut(ReviewShortcutAction.toggleThreePoint, '标 3 分', [
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.numpad3,
  ]),
  ReviewShortcut(ReviewShortcutAction.clearShotPoints, '清除分值（回默认 2 分）', [
    LogicalKeyboardKey.digit0,
    LogicalKeyboardKey.numpad0,
  ]),
  ReviewShortcut(ReviewShortcutAction.undo, '撤销上一步审核', [
    LogicalKeyboardKey.keyZ,
  ]),
  ReviewShortcut(ReviewShortcutAction.loop, '循环播放当前片段', [
    LogicalKeyboardKey.keyL,
  ]),
  ReviewShortcut(ReviewShortcutAction.annotations, '显示 / 隐藏球路标注', [
    LogicalKeyboardKey.keyA,
  ]),
  ReviewShortcut(ReviewShortcutAction.momentPreview, '先看进筐前后', [
    LogicalKeyboardKey.keyP,
  ]),
  ReviewShortcut(ReviewShortcutAction.fullClip, '看完整出手', [
    LogicalKeyboardKey.keyF,
  ]),
  ReviewShortcut(ReviewShortcutAction.toggleMute, '静音 / 取消静音', [
    LogicalKeyboardKey.keyM,
  ]),
  ReviewShortcut(ReviewShortcutAction.volumeDown, '音量 -10%', [
    LogicalKeyboardKey.minus,
  ]),
  ReviewShortcut(ReviewShortcutAction.volumeUp, '音量 +10%', [
    // 主键盘的 = （Shift 就是 +）和数字键盘的 + 都能用。
    LogicalKeyboardKey.equal,
    LogicalKeyboardKey.add,
  ]),
];

/// 按键对应的审核动作；不是快捷键返回 null。
/// 严禁绑定 Cmd/Ctrl+Backspace；非投篮绑定 Backspace（Mac 物理 delete）、Delete 与 Shift+X。
ReviewShortcutAction? reviewShortcutActionFor(
  LogicalKeyboardKey key, {
  required bool commandPressed,
  bool shiftPressed = false,
  PhysicalKeyboardKey? physicalKey,
}) {
  if (!commandPressed &&
      ((!shiftPressed &&
              (key == LogicalKeyboardKey.backspace ||
                  key == LogicalKeyboardKey.delete)) ||
          (shiftPressed && key == LogicalKeyboardKey.keyX))) {
    return ReviewShortcutAction.markNonShot;
  }
  if (commandPressed && !shiftPressed) {
    if (key == LogicalKeyboardKey.digit1 ||
        key == LogicalKeyboardKey.numpad1 ||
        physicalKey == PhysicalKeyboardKey.digit1 ||
        physicalKey == PhysicalKeyboardKey.numpad1) {
      return ReviewShortcutAction.toggleOnePoint;
    }
    if (key == LogicalKeyboardKey.digit3 ||
        key == LogicalKeyboardKey.numpad3 ||
        physicalKey == PhysicalKeyboardKey.digit3 ||
        physicalKey == PhysicalKeyboardKey.numpad3) {
      return ReviewShortcutAction.toggleThreePoint;
    }
    if (key == LogicalKeyboardKey.digit0 ||
        key == LogicalKeyboardKey.numpad0 ||
        physicalKey == PhysicalKeyboardKey.digit0 ||
        physicalKey == PhysicalKeyboardKey.numpad0) {
      return ReviewShortcutAction.clearShotPoints;
    }
  }
  for (final shortcut in reviewShortcuts) {
    if (shortcut.action == ReviewShortcutAction.markNonShot) continue;
    if (shortcut.needsCommand != commandPressed) continue;
    if (!shortcut.keys.contains(key)) continue;
    final shiftOptional =
        shortcut.action == ReviewShortcutAction.seekBack ||
        shortcut.action == ReviewShortcutAction.seekForward ||
        shortcut.action == ReviewShortcutAction.volumeUp;
    if (shiftOptional || shortcut.needsShift == shiftPressed) {
      return shortcut.action;
    }
  }
  return null;
}

/// 球员标签快捷键：第 0 项清除标签，其余按球员顺序选第 N 个。
const List<(LogicalKeyboardKey, LogicalKeyboardKey)> reviewPlayerKeys = [
  (LogicalKeyboardKey.digit0, LogicalKeyboardKey.numpad0),
  (LogicalKeyboardKey.digit1, LogicalKeyboardKey.numpad1),
  (LogicalKeyboardKey.digit2, LogicalKeyboardKey.numpad2),
  (LogicalKeyboardKey.digit3, LogicalKeyboardKey.numpad3),
  (LogicalKeyboardKey.digit4, LogicalKeyboardKey.numpad4),
  (LogicalKeyboardKey.digit5, LogicalKeyboardKey.numpad5),
  (LogicalKeyboardKey.digit6, LogicalKeyboardKey.numpad6),
  (LogicalKeyboardKey.digit7, LogicalKeyboardKey.numpad7),
  (LogicalKeyboardKey.digit8, LogicalKeyboardKey.numpad8),
  (LogicalKeyboardKey.digit9, LogicalKeyboardKey.numpad9),
  // 第 10 个以后用 Q 到 P 这一排字母。
  (LogicalKeyboardKey.keyQ, LogicalKeyboardKey.keyQ),
  (LogicalKeyboardKey.keyW, LogicalKeyboardKey.keyW),
  (LogicalKeyboardKey.keyE, LogicalKeyboardKey.keyE),
  (LogicalKeyboardKey.keyR, LogicalKeyboardKey.keyR),
  (LogicalKeyboardKey.keyT, LogicalKeyboardKey.keyT),
  (LogicalKeyboardKey.keyY, LogicalKeyboardKey.keyY),
  (LogicalKeyboardKey.keyU, LogicalKeyboardKey.keyU),
  (LogicalKeyboardKey.keyI, LogicalKeyboardKey.keyI),
  (LogicalKeyboardKey.keyO, LogicalKeyboardKey.keyO),
  (LogicalKeyboardKey.keyP, LogicalKeyboardKey.keyP),
];

/// 「调整范围」窗口里的快捷键（窗口自己处理，和审核页那张表不是一回事）。
const rangeSetStartKey = LogicalKeyboardKey.keyI;
const rangeSetEndKey = LogicalKeyboardKey.keyO;

String keyCapLabel(LogicalKeyboardKey key) {
  if (key == LogicalKeyboardKey.arrowUp) return '↑';
  if (key == LogicalKeyboardKey.arrowDown) return '↓';
  if (key == LogicalKeyboardKey.arrowLeft) return '←';
  if (key == LogicalKeyboardKey.arrowRight) return '→';
  if (key == LogicalKeyboardKey.space) return 'Space';
  if (key == LogicalKeyboardKey.enter) return 'Enter';
  if (key == LogicalKeyboardKey.backspace) return 'Backspace';
  if (key == LogicalKeyboardKey.delete) return 'Del';
  if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) {
    return '0';
  }
  if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) {
    return '1';
  }
  if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) {
    return '3';
  }
  return key.keyLabel.toUpperCase();
}

/// 一行快捷键的按键文字，例如「C / Enter」「⌘+Z」「⌫ / Shift+X」。
String shortcutKeysText(ReviewShortcut shortcut, {required bool isMac}) {
  if (shortcut.action == ReviewShortcutAction.markNonShot) {
    return isMac ? '⌫ / Shift+X' : 'Delete / Shift+X';
  }
  final mod = isMac ? '⌘' : 'Ctrl';
  if (shortcut.action == ReviewShortcutAction.toggleOnePoint) return '$mod+1';
  if (shortcut.action == ReviewShortcutAction.toggleThreePoint) return '$mod+3';
  if (shortcut.action == ReviewShortcutAction.clearShotPoints) return '$mod+0';
  final caps = [for (final key in shortcut.keys) keyCapLabel(key)];
  if (shortcut.needsCommand) {
    return '$mod+${caps.join(' / ')}';
  }
  if (shortcut.needsShift) return 'Shift+${caps.single}';
  return caps.join(' / ');
}

/// 球员标签快捷键的说明文字（按键范围从表里推出，不手写）。
String playerShortcutKeysText() {
  final digits = reviewPlayerKeys
      .skip(1)
      .take(9)
      .map((pair) => keyCapLabel(pair.$1))
      .toList();
  final letters = reviewPlayerKeys
      .skip(10)
      .map((pair) => keyCapLabel(pair.$1))
      .toList();
  return '${digits.first}–${digits.last}、${letters.first}–${letters.last}';
}

/// 「调整范围」窗口里的几个快捷键，和 [rangeSetStartKey] 等常量对应。
List<(String, String)> rangeEditorShortcutRows() => [
  ('Space', '播放 / 暂停'),
  (keyCapLabel(rangeSetStartKey), '把当前位置设为开始'),
  (keyCapLabel(rangeSetEndKey), '把当前位置设为结束'),
  ('← / →', '前后 1 秒'),
];

/// 一览里的每一行：(按键文字, 说明)，说明已按当前语言翻译。
List<(String, String)> reviewShortcutRows(BuildContext context, {bool? isMac}) {
  final mac = isMac ?? (Theme.of(context).platform == TargetPlatform.macOS);
  return [
    for (final shortcut in reviewShortcuts)
      (
        shortcutKeysText(shortcut, isMac: mac),
        shortcut.note == null
            ? context.bheText(shortcut.label)
            : '${context.bheText(shortcut.label)}（${context.bheText(shortcut.note!)}）',
      ),
    (
      'A S D F G H J K L',
      context
          .bheText('归属投篮人（按住 {modifier} 选第 10–18 位）')
          .replaceAll('{modifier}', mac ? 'Option' : 'Alt'),
    ),
    (playerShortcutKeysText(), context.bheText('打/取消第 N 个标签（Shift+数字单选）')),
    (keyCapLabel(reviewPlayerKeys.first.$1), context.bheText('清除标签')),
  ];
}

/// 新手引导里用的多行文字。
String reviewShortcutGuideText(BuildContext context, {bool? isMac}) => [
  for (final (keys, label) in reviewShortcutRows(context, isMac: isMac))
    '$keys   $label',
].join('\n');

BheLocalizations _l10nOf(BuildContext context) =>
    Localizations.of<BheLocalizations>(context, BheLocalizations) ??
    lookupBheLocalizations(const Locale('zh'));

Future<void> showReviewShortcutsDialog(
  BuildContext context, {
  int initialTab = 0,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => _ShortcutsModalDialog(initialTab: initialTab),
  );
}

class _ShortcutsModalDialog extends StatefulWidget {
  const _ShortcutsModalDialog({this.initialTab = 0});

  final int initialTab;

  @override
  State<_ShortcutsModalDialog> createState() => _ShortcutsModalDialogState();
}

class _ShortcutsModalDialogState extends State<_ShortcutsModalDialog> {
  late int _tab = widget.initialTab.clamp(0, 2);

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final s = _l10nOf(context);
    final isMac = theme.platform == TargetPlatform.macOS;
    final cmd = isMac ? '⌘' : 'Ctrl';
    final alt = isMac ? '⌥' : 'Alt';

    final tabs = [
      s.shortcutsTabReview,
      s.shortcutsTabShooters,
      s.shortcutsTabPortrait,
    ];

    Widget keyCap(String label) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: c.surface3,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: c.borderStrong),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: c.textPrimary,
          fontWeight: FontWeight.w600,
          fontSize: 11,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );

    Widget keyCombo(List<String> parts) => Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0)
            Text(
              '/',
              style: TextStyle(color: c.textTertiary, fontSize: 11),
            ),
          keyCap(parts[i]),
        ],
      ],
    );

    Widget shortcutRow(List<String> keys, String desc) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(width: 150, child: keyCombo(keys)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              desc,
              style: theme.textTheme.bodySmall?.copyWith(
                color: c.textPrimary,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );

    Widget groupTitle(String title) => Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(
        title,
        style: theme.textTheme.labelSmall?.copyWith(
          color: c.textTertiary,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );

    Widget reviewTabContent() => LayoutBuilder(
      builder: (context, constraints) {
        final twoColumn = constraints.maxWidth >= 620;
        final leftColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            groupTitle(s.shortcutsGroupDecision),
            shortcutRow(['C', 'Enter'], s.shortcutsReviewKeep),
            shortcutRow(['X', '`'], s.shortcutsReviewMissed),
            shortcutRow(
              isMac ? ['⌫', 'Shift + X'] : ['Delete', 'Shift + X'],
              s.shortcutsReviewNonShot,
            ),
            shortcutRow(['Z'], s.shortcutsReviewSkip),
            shortcutRow(['$cmd + Z'], s.shortcutsReviewUndo),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Divider(height: 1, color: c.border),
            ),
            groupTitle(s.shortcutsGroupPointsTags),
            shortcutRow(['$cmd + 1'], s.shortcutsReviewPointOne),
            shortcutRow(['$cmd + 3'], s.shortcutsReviewPointThree),
            shortcutRow(['$cmd + 0'], s.shortcutsReviewPointClear),
            shortcutRow(['1–9', 'Q–P'], s.shortcutsReviewTags),
            shortcutRow(['A–L', '$alt+A–L'], s.shortcutsReviewShooters),
          ],
        );

        final rightColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            groupTitle(s.shortcutsGroupPlayback),
            shortcutRow(['Space'], s.shortcutsReviewPlay),
            shortcutRow(['↑', '↓'], s.shortcutsReviewPrevNext),
            shortcutRow(['←', '→'], s.shortcutsReviewSeek),
            shortcutRow(['Shift + A'], s.shortcutsReviewAnnotations),
            shortcutRow(['Shift + L'], s.shortcutsReviewLoop),
            shortcutRow(['M', '-', '='], s.shortcutsReviewAudio),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Divider(height: 1, color: c.border),
            ),
            groupTitle(s.shortcutsGroupRange),
            for (final (keys, label) in rangeEditorShortcutRows())
              shortcutRow(keys.split(' / '), context.bheText(label)),
            const SizedBox(height: 8),
            groupTitle(s.shortcutsGroupFilterTip),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: BorderRadius.circular(CsRadius.sm),
                border: Border(
                  left: BorderSide(color: c.borderStrong, width: 2.5),
                ),
              ),
              child: Text(
                s.shortcutsFilterTipBody,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: c.textSecondary,
                  height: 1.4,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        );

        if (!twoColumn) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leftColumn,
              const SizedBox(height: 16),
              rightColumn,
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: leftColumn),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: VerticalDivider(width: 1, thickness: 1, color: c.border),
              ),
              Expanded(child: rightColumn),
            ],
          ),
        );
      },
    );

    Widget shootersTabContent() => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        shortcutRow(['↑', '↓', '←', '→'], s.shortcutsShooterMove),
        shortcutRow(['Space'], s.shortcutsShooterPlay),
        shortcutRow(['V'], s.shortcutsShooterOriginal),
        shortcutRow(['Enter'], s.shortcutsShooterConfirm),
        shortcutRow(['1–9', 'Q–P'], s.shortcutsShooterAssign),
        shortcutRow(
          isMac ? ['⌫', 'Shift + X'] : ['Delete', 'Shift + X'],
          s.shortcutsShooterNonShot,
        ),
        shortcutRow(['$cmd + A'], s.shortcutsShooterSelectAll),
        shortcutRow(['$cmd + Z'], s.shortcutsShooterUndo),
        shortcutRow(['Esc'], s.shortcutsShooterClear),
      ],
    );

    Widget portraitTabContent() => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        shortcutRow(['↑', '↓'], s.shortcutsPortraitPrevNext),
        shortcutRow(['Space'], s.shortcutsPortraitPlay),
        shortcutRow(['C'], s.shortcutsPortraitKeep),
        shortcutRow(['X'], s.shortcutsPortraitExclude),
      ],
    );

    final mediaSize = MediaQuery.sizeOf(context);
    final dialogWidth = (mediaSize.width - 56).clamp(320.0, 860.0);
    final dialogMaxHeight = (mediaSize.height - 32).clamp(320.0, 740.0);

    return Dialog(
      key: const Key('shortcuts-dialog'),
      backgroundColor: c.surface,
      constraints: BoxConstraints(minWidth: 280, maxWidth: dialogWidth),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CsRadius.lg),
        side: BorderSide(color: c.borderStrong),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
      child: SizedBox(
        width: dialogWidth,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: dialogMaxHeight),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          context.bheText('快捷键一览'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                        Text(
                          s.shortcutsModalSubtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: c.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: s.close,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, size: 18, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.border)),
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < tabs.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 20),
                        child: InkWell(
                          key: ValueKey('shortcuts-tab-$i'),
                          onTap: () => setState(() => _tab = i),
                          borderRadius: BorderRadius.circular(4),
                          child: Container(
                            padding: const EdgeInsets.only(bottom: 8, top: 2),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: _tab == i
                                      ? c.orange
                                      : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                            ),
                            child: Text(
                              tabs[i],
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: _tab == i
                                    ? c.textPrimary
                                    : c.textSecondary,
                                fontWeight: _tab == i
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
                child: switch (_tab) {
                  0 => reviewTabContent(),
                  1 => shootersTabContent(),
                  _ => portraitTabContent(),
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(24, 10, 20, 10),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      s.shortcutsPlatformNote,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: c.textTertiary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    key: const Key('shortcuts-dialog-close'),
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.textPrimary,
                      side: BorderSide(color: c.borderStrong),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                    ),
                    child: Text(s.shortcutsCloseEsc),
                  ),
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}
