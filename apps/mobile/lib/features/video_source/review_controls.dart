part of '../../mobile_ui.dart';

class _ReviewActionBar extends StatelessWidget {
  const _ReviewActionBar({
    required this.candidate,
    required this.canUndo,
    required this.highlightUndo,
    required this.onUndo,
    required this.controller,
    required this.clipOnly,
    required this.speed,
    required this.onToggle,
    required this.onSeekTo,
    required this.onToggleSource,
    required this.onSpeed,
    required this.onInclude,
    required this.onExclude,
    required this.onShotPoints,
    required this.onMore,
    required this.onPlayer,
    required this.onPrevious,
    required this.onNext,
    required this.players,
    required this.onTogglePlayer,
  });
  final Candidate candidate;
  final bool canUndo, highlightUndo, clipOnly;
  final VoidCallback onUndo,
      onToggle,
      onToggleSource,
      onInclude,
      onMore,
      onPlayer;
  final VoidCallback? onExclude;
  final VoidCallback onPrevious, onNext;
  final VideoPlayerController? controller;
  final double speed;
  final ValueChanged<int> onSeekTo;
  final ValueChanged<double> onSpeed;
  final ValueChanged<int?> onShotPoints;
  final List<String> players;
  final ValueChanged<String> onTogglePlayer;

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final chipBg = dark ? BhePalette.surface2 : const Color(0xFFF4F5F7);
    final chipBorder = dark ? BhePalette.borderStrong : const Color(0xFFD9DCE2);
    final chipSelectedBg = accent.withValues(alpha: dark ? 0.14 : 0.12);
    final value = controller?.value;
    final fullDuration = value?.duration.inMilliseconds.toDouble() ?? 1;
    final minPosition = clipOnly ? candidate.startMs.toDouble() : 0.0;
    final duration = clipOnly ? candidate.endMs.toDouble() : fullDuration;
    final position = (value?.position.inMilliseconds.toDouble() ?? minPosition)
        .clamp(minPosition, duration)
        .toDouble();
    final current = candidate.effectivePlayers.toSet();
    return Material(
      color: theme.cardTheme.color,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 24,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 6,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 10,
                  ),
                ),
                child: Slider(
                  min: minPosition,
                  value: position,
                  max: duration,
                  onChanged: controller == null
                      ? null
                      : (v) => onSeekTo(v.round()),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(
                          value: true,
                          label: Text(
                            l10n.reviewMode,
                            maxLines: 1,
                            softWrap: false,
                          ),
                        ),
                        ButtonSegment(
                          value: false,
                          label: Text(
                            l10n.originalVideo,
                            maxLines: 1,
                            softWrap: false,
                          ),
                        ),
                      ],
                      selected: {clipOnly},
                      onSelectionChanged: (v) {
                        if (v.single != clipOnly) onToggleSource();
                      },
                      showSelectedIcon: false,
                      style: ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                        ),
                        backgroundColor: WidgetStateProperty.resolveWith((
                          states,
                        ) {
                          if (states.contains(WidgetState.selected)) {
                            return chipSelectedBg;
                          }
                          return dark ? BhePalette.surface : Colors.white;
                        }),
                        foregroundColor: WidgetStateProperty.resolveWith((
                          states,
                        ) {
                          if (states.contains(WidgetState.selected)) {
                            return accent;
                          }
                          return theme.colorScheme.onSurfaceVariant;
                        }),
                        side: WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.selected)) {
                            return BorderSide(
                              color: accent.withValues(alpha: dark ? 0.72 : 0.8),
                            );
                          }
                          return BorderSide(color: chipBorder);
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l10n.clipTime(
                        _formatMs(candidate.endMs),
                        _formatMs(candidate.startMs),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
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
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(_formatSpeed(speed)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 0),
              child: Row(
                children: [
                  Text(
                    l10n.reviewPointsLabel,
                    style: theme.textTheme.labelSmall,
                  ),
                  const SizedBox(width: 8),
                  _ShotPointCapsule(
                    key: const ValueKey('review-points-1'),
                    label: l10n.reviewPointsOne,
                    selected: candidate.shotPoints == 1,
                    compact: true,
                    onTap: () =>
                        onShotPoints(candidate.shotPoints == 1 ? null : 1),
                  ),
                  const SizedBox(width: 6),
                  _ShotPointCapsule(
                    key: const ValueKey('review-points-3'),
                    label: l10n.reviewPointsThree,
                    selected: candidate.shotPoints == 3,
                    compact: true,
                    onTap: () =>
                        onShotPoints(candidate.shotPoints == 3 ? null : 3),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        candidate.shotPoints == 1 || candidate.shotPoints == 3
                            ? ''
                            : l10n.mobileReviewPointsHint,
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 38,
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Text(
                    l10n.reviewFrequentTags,
                    style: theme.textTheme.labelSmall,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final player in players.take(5))
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Builder(
                              builder: (_) {
                                final isSelected = current.contains(player);
                                return FilterChip(
                                  visualDensity: VisualDensity.compact,
                                  backgroundColor: chipBg,
                                  selectedColor: chipSelectedBg,
                                  checkmarkColor: accent,
                                  side: BorderSide(
                                    color: isSelected ? accent : chipBorder,
                                  ),
                                  labelStyle: theme.textTheme.labelMedium
                                      ?.copyWith(
                                        color: isSelected
                                            ? accent
                                            : theme.colorScheme.onSurface,
                                        fontWeight: isSelected
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                      ),
                                  label: Text(
                                    player,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  selected: isSelected,
                                  onSelected: (_) => onTogglePlayer(player),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Tooltip(
                      message: context.bheText(
                        candidate.effectivePlayers.isEmpty
                            ? '标签'
                            : '标签：${candidate.effectivePlayers.join(', ')}',
                      ),
                      child: ActionChip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: chipBg,
                        side: BorderSide(color: chipBorder),
                        label: Text(l10n.reviewAddTag),
                        onPressed: onPlayer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _ReviewUndoButton(
                    onPressed: canUndo ? onUndo : null,
                    highlighted: highlightUndo,
                  ),
                  IconButton(
                    onPressed: onPrevious,
                    tooltip: context.bheText('上一段'),
                    icon: const Icon(LucideIcons.skipBack, size: 20),
                  ),
                  IconButton.filled(
                    onPressed: onToggle,
                    style: IconButton.styleFrom(
                      backgroundColor: theme.colorScheme.primary.withValues(
                        alpha: .16,
                      ),
                      foregroundColor: theme.colorScheme.primary,
                    ),
                    tooltip: context.bheText(
                      value?.isPlaying == true ? '暂停' : '播放',
                    ),
                    icon: Icon(
                      value?.isPlaying == true
                          ? LucideIcons.pause
                          : LucideIcons.play,
                    ),
                  ),
                  IconButton(
                    onPressed: onNext,
                    tooltip: context.bheText('下一段'),
                    icon: const Icon(LucideIcons.skipForward, size: 20),
                  ),
                  IconButton(
                    key: const ValueKey('review-more-actions'),
                    onPressed: onMore,
                    tooltip: l10n.moreReviewActions,
                    icon: const Icon(LucideIcons.ellipsis, size: 20),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
              child: Row(
                children: [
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
                        backgroundColor: theme.colorScheme.primary,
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
    style: highlighted
        ? IconButton.styleFrom(
            foregroundColor: BhePalette.orange,
            backgroundColor: BhePalette.orange.withValues(alpha: .15),
          )
        : null,
    icon: const Icon(LucideIcons.undo2, size: 19),
    visualDensity: VisualDensity.compact,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 40, height: 48),
  );
}
