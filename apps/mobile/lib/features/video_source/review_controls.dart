part of '../../mobile_ui.dart';

class _ReviewActionBar extends StatelessWidget {
  const _ReviewActionBar({
    required this.candidate,
    required this.canUndo,
    required this.highlightUndo,
    required this.onUndo,
    required this.controller,
    required this.annotations,
    required this.autoReplay,
    required this.clipOnly,
    required this.speed,
    required this.onToggle,
    required this.onReplay,
    required this.onSeekBack,
    required this.onSeekForward,
    required this.onSeekTo,
    required this.onToggleAnnotations,
    required this.onToggleAutoReplay,
    required this.onToggleSource,
    required this.onSpeed,
    required this.onInclude,
    required this.onExclude,
    required this.onShotPoints,
    required this.onMore,
    required this.nonShotCount,
    required this.onPlayer,
    required this.onShortcuts,
  });
  final Candidate candidate;
  final bool canUndo;
  final bool highlightUndo;
  final VoidCallback onUndo;
  final VideoPlayerController? controller;
  final bool annotations;
  final bool autoReplay;
  final bool clipOnly;
  final double speed;
  final VoidCallback onToggle;
  final VoidCallback onReplay;
  final VoidCallback onSeekBack;
  final VoidCallback onSeekForward;
  final ValueChanged<int> onSeekTo;
  final VoidCallback onToggleAnnotations;
  final VoidCallback onToggleAutoReplay;
  final VoidCallback onToggleSource;
  final ValueChanged<double> onSpeed;
  final VoidCallback onInclude;
  final VoidCallback? onExclude;
  final ValueChanged<int?> onShotPoints;
  final VoidCallback onMore;
  final int nonShotCount;
  final VoidCallback onPlayer;
  final VoidCallback onShortcuts;

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final value = controller?.value;
    final fullDuration = value?.duration.inMilliseconds.toDouble() ?? 1;
    final minPosition = clipOnly ? candidate.startMs.toDouble() : 0.0;
    final duration = clipOnly ? candidate.endMs.toDouble() : fullDuration;
    final position = (value?.position.inMilliseconds.toDouble() ?? minPosition)
        .clamp(minPosition, duration)
        .toDouble();
    final goalBg = dark ? const Color(0xFF2EA043) : const Color(0xFF15803D);
    return Material(
      color: theme.cardTheme.color,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            SizedBox(
              height: 26,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 7,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 13,
                  ),
                ),
                child: Slider(
                  min: minPosition,
                  value: position,
                  max: duration,
                  onChanged: controller == null
                      ? null
                      : (value) => onSeekTo(value.round()),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 2),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    l10n.currentTime(_formatMs(position.round())),
                    style: theme.textTheme.bodySmall,
                  ),
                  Builder(
                    builder: (context) {
                      // 旧版本项目数据可能遗留 startMs > endMs，显示时统一按先小后大。
                      final startMs = candidate.startMs < candidate.endMs
                          ? candidate.startMs
                          : candidate.endMs;
                      final endMs = candidate.startMs < candidate.endMs
                          ? candidate.endMs
                          : candidate.startMs;
                      return Text(
                        clipOnly
                            ? l10n.clipTime(
                                _formatMs(endMs),
                                _formatMs(startMs),
                              )
                            : l10n.fullVideoTime(
                                _formatMs(fullDuration.round()),
                              ),
                        style: theme.textTheme.bodySmall,
                      );
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IntrinsicWidth(
                      child: SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(
                          value: true,
                          label: Text(l10n.reviewMode),
                        ),
                        ButtonSegment(
                          value: false,
                          label: Text(l10n.originalVideo),
                        ),
                      ],
                      selected: {clipOnly},
                      onSelectionChanged: (selection) {
                        if (selection.single != clipOnly) onToggleSource();
                      },
                      showSelectedIcon: false,
                      style: ButtonStyle(
                        side: const WidgetStatePropertyAll(BorderSide.none),
                        shape: WidgetStatePropertyAll(
                          RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                        backgroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.selected)
                              ? theme.colorScheme.primary.withValues(alpha: .12)
                              : theme.colorScheme.onSurface.withValues(
                                  alpha: .04,
                                ),
                        ),
                        foregroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.selected)
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        textStyle: WidgetStatePropertyAll(
                          theme.textTheme.labelMedium?.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        padding: const WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: onToggleAnnotations,
                    isSelected: annotations,
                    icon: const Icon(LucideIcons.scanLine, size: 19),
                    tooltip: annotations
                        ? l10n.hideTrajectory
                        : l10n.showTrajectory,
                    style: IconButton.styleFrom(
                      foregroundColor: annotations
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                      backgroundColor: annotations
                          ? theme.colorScheme.primary.withValues(alpha: .10)
                          : Colors.transparent,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: const Size(40, 36),
                      padding: EdgeInsets.zero,
                      side: BorderSide(
                        color: theme.colorScheme.primary.withValues(
                          alpha: annotations ? .35 : .18,
                        ),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    onPressed: onShortcuts,
                    icon: const Icon(LucideIcons.info, size: 19),
                    tooltip: l10n.shortcuts,
                    style: IconButton.styleFrom(
                      foregroundColor: theme.colorScheme.onSurfaceVariant,
                      backgroundColor: theme.colorScheme.onSurface.withValues(
                        alpha: .04,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: const Size(40, 36),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Badge(
                    isLabelVisible: nonShotCount > 0,
                    smallSize: 7,
                    backgroundColor: theme.colorScheme.primary,
                    child: IconButton(
                      key: const ValueKey('review-more-actions'),
                      onPressed: onMore,
                      tooltip: l10n.moreReviewActions,
                      icon: const Icon(LucideIcons.ellipsis, size: 19),
                      style: IconButton.styleFrom(
                        foregroundColor: theme.colorScheme.onSurfaceVariant,
                        backgroundColor: theme.colorScheme.onSurface.withValues(
                          alpha: .04,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        minimumSize: const Size(40, 36),
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                  IconButton(
                    onPressed: onReplay,
                    icon: const Icon(LucideIcons.refreshCw, size: 18),
                    tooltip: l10n.replay,
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(width: 2),
                  IconButton(
                    onPressed: onToggleAutoReplay,
                    icon: Icon(
                      autoReplay ? LucideIcons.repeat2 : LucideIcons.repeatOff,
                      size: 18,
                      color: autoReplay ? theme.colorScheme.primary : null,
                    ),
                    tooltip: autoReplay
                        ? l10n.closeAutoReplay
                        : l10n.openAutoReplay,
                    visualDensity: VisualDensity.compact,
                  ),
                  PopupMenuButton<double>(
                    tooltip: l10n.playbackSpeed,
                    initialValue: speed,
                    onSelected: onSpeed,
                    itemBuilder: (_) => [
                      for (final rate in [.5, .75, 1.0, 1.5, 2.0])
                        CheckedPopupMenuItem(
                          value: rate,
                          checked: rate == speed,
                          child: Text(_formatSpeed(rate)),
                        ),
                    ],
                    child: SizedBox(
                      width: 52,
                      height: 38,
                      child: Center(child: Text(_formatSpeed(speed))),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: onSeekBack,
                    icon: const Icon(LucideIcons.rotateCcw, size: 18),
                    tooltip:
                        '${context.bheText('后退')} 1.5 ${context.bheText('秒')}',
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(width: 2),
                  IconButton.filled(
                    onPressed: onToggle,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      value?.isPlaying == true
                          ? LucideIcons.pause
                          : LucideIcons.play,
                      size: 18,
                    ),
                    tooltip: context.bheText(
                      value?.isPlaying == true ? '暂停' : '播放',
                    ),
                  ),
                  const SizedBox(width: 2),
                  IconButton(
                    onPressed: onSeekForward,
                    icon: const Icon(LucideIcons.rotateCw, size: 18),
                    tooltip:
                        '${context.bheText('前进')} 1.5 ${context.bheText('秒')}',
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      candidate.shotPoints == 1 || candidate.shotPoints == 3
                          ? l10n.reviewPointsLabel
                          : '${l10n.reviewPointsLabel} · ${l10n.mobileReviewPointsHint}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _ShotPointCapsule(
                    key: const ValueKey('review-points-1'),
                    label: l10n.reviewPointsOne,
                    selected: candidate.shotPoints == 1,
                    onTap: () =>
                        onShotPoints(candidate.shotPoints == 1 ? null : 1),
                  ),
                  const SizedBox(width: 8),
                  _ShotPointCapsule(
                    key: const ValueKey('review-points-3'),
                    label: l10n.reviewPointsThree,
                    selected: candidate.shotPoints == 3,
                    onTap: () =>
                        onShotPoints(candidate.shotPoints == 3 ? null : 3),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Row(
                children: [
                  _ReviewUndoButton(
                    onPressed: canUndo ? onUndo : null,
                    highlighted: highlightUndo,
                  ),
                  IconButton(
                    onPressed: onPlayer,
                    tooltip: context.bheText(
                      candidate.player == null
                          ? '球员标签'
                          : '球员：${candidate.effectivePlayers.join(', ')}',
                    ),
                    icon: Icon(
                      LucideIcons.tag,
                      color: candidate.player == null
                          ? BhePalette.textSecondary
                          : _playerTagColor(candidate.player!),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('review-decision-missed'),
                      onPressed: onExclude,
                      icon: const Icon(LucideIcons.x, size: 18),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          onExclude == null
                              ? l10n.mobileReviewMissedDone
                              : l10n.reviewStatusMissed,
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('review-decision-goal'),
                      onPressed: onInclude,
                      style: FilledButton.styleFrom(
                        backgroundColor: goalBg,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(LucideIcons.check, size: 18),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          onExclude == null
                              ? l10n.mobileReviewMarkGoalButton
                              : l10n.mobileReviewGoalButton,
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShotPointCapsule extends StatelessWidget {
  const _ShotPointCapsule({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final borderColor = selected
        ? accent
        : (dark ? BhePalette.borderStrong : const Color(0xFFCBD0D8));
    final fillColor = selected
        ? accent.withValues(alpha: dark ? .20 : .12)
        : (dark
              ? BhePalette.surface2.withValues(alpha: .65)
              : const Color(0xFFF4F5F7));
    final fgColor = selected
        ? accent
        : (dark ? BhePalette.text : const Color(0xFF15171C));
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: fillColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: borderColor, width: selected ? 1.3 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: compact ? 30 : 34,
              minWidth: compact ? 38 : 48,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 8 : 11,
                vertical: compact ? 4 : 6,
              ),
              child: Center(
                child: Text(
                  label,
                  maxLines: 1,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: fgColor,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReviewUndoButton extends StatelessWidget {
  const _ReviewUndoButton({required this.onPressed, this.highlighted = false});

  final VoidCallback? onPressed;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => IconButton(
    key: const ValueKey('review-undo-bottom'),
    onPressed: onPressed,
    tooltip: context.bheText('撤销上一步'),
    style: highlighted ? IconButton.styleFrom(
      foregroundColor: BhePalette.orange,
      backgroundColor: BhePalette.orange.withValues(alpha: .15),
    ) : null,
    icon: const Icon(LucideIcons.undo2, size: 19),
    visualDensity: VisualDensity.compact,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 40, height: 48),
  );
}
