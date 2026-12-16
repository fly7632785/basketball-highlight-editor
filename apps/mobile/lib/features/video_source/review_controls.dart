part of '../../mobile_ui.dart';

class _ReviewPlaybackStrip extends StatelessWidget {
  const _ReviewPlaybackStrip({
    required this.candidate,
    required this.controller,
    required this.clipOnly,
    required this.speed,
    required this.onSeekTo,
    required this.onToggleSource,
    required this.onSpeed,
  });

  final Candidate candidate;
  final VideoPlayerController? controller;
  final bool clipOnly;
  final double speed;
  final ValueChanged<int> onSeekTo;
  final VoidCallback onToggleSource;
  final ValueChanged<double> onSpeed;

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final value = controller?.value;
    final fullDuration = value?.duration.inMilliseconds.toDouble() ?? 1;
    final minPosition = clipOnly ? candidate.startMs.toDouble() : 0.0;
    final duration = math.max(
      minPosition + 1,
      clipOnly ? candidate.endMs.toDouble() : fullDuration,
    );
    final position = (value?.position.inMilliseconds.toDouble() ?? minPosition)
        .clamp(minPosition, duration)
        .toDouble();
    final trackBg = dark ? BhePalette.border : const Color(0xFFD9DCE2);
    final pillBorder = dark ? BhePalette.borderStrong : const Color(0xFFD9DCE2);
    final pillBg = dark ? BhePalette.surface : Colors.white;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 22,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              activeTrackColor: accent,
              inactiveTrackColor: trackBg,
              thumbColor: accent,
              overlayColor: accent.withValues(alpha: 0.14),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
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
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: LayoutBuilder(
            builder: (context, limits) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: limits.maxWidth),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _ReviewModePill(
                      clipOnly: clipOnly,
                      reviewLabel: l10n.reviewMode,
                      originalLabel: l10n.originalVideo,
                      onToggleSource: onToggleSource,
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.clipTime(
                            _formatMs(candidate.endMs),
                            _formatMs(candidate.startMs),
                          ),
                          maxLines: 1,
                          softWrap: false,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 8),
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
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: pillBg,
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: pillBorder,
                                width: 0.75,
                              ),
                            ),
                            child: Text(
                              _formatSpeed(speed),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onSurface,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReviewModePill extends StatelessWidget {
  const _ReviewModePill({
    required this.clipOnly,
    required this.reviewLabel,
    required this.originalLabel,
    required this.onToggleSource,
  });

  final bool clipOnly;
  final String reviewLabel;
  final String originalLabel;
  final VoidCallback onToggleSource;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final outerBg = dark ? BhePalette.surface : const Color(0xFFECEDF0);
    final outerBorder = dark ? BhePalette.border : const Color(0xFFD9DCE2);
    final activeBg = dark ? const Color(0xFF282E3A) : Colors.white;
    final activeBorder = dark
        ? const Color(0xFF454C59)
        : const Color(0xFFCBD0D8);
    final activeFg = dark ? Colors.white : const Color(0xFF15171C);
    Widget segment(String label, bool selected, VoidCallback onTap) =>
        Semantics(
          button: true,
          selected: selected,
          label: label,
          child: Material(
            color: selected ? activeBg : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
              side: selected
                  ? BorderSide(color: activeBorder, width: 0.75)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: selected
                        ? activeFg
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: outerBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: outerBorder, width: 0.75),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          segment(reviewLabel, clipOnly, () {
            if (!clipOnly) onToggleSource();
          }),
          const SizedBox(width: 2),
          segment(originalLabel, !clipOnly, () {
            if (clipOnly) onToggleSource();
          }),
        ],
      ),
    );
  }
}

class _ReviewPointsAndTagsCard extends StatelessWidget {
  const _ReviewPointsAndTagsCard({
    required this.candidate,
    required this.players,
    required this.onShotPoints,
    required this.onTogglePlayer,
    required this.onPlayer,
  });

  final Candidate candidate;
  final List<String> players;
  final ValueChanged<int?> onShotPoints;
  final ValueChanged<String> onTogglePlayer;
  final VoidCallback onPlayer;

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final cardBg = dark ? BhePalette.surface : Colors.white;
    final cardBorder = dark ? BhePalette.border : const Color(0xFFD9DCE2);
    final chipBg = dark ? BhePalette.surface2 : const Color(0xFFF4F5F7);
    final chipBorder = dark ? BhePalette.borderStrong : const Color(0xFFD9DCE2);
    final chipSelectedBg = dark
        ? const Color(0xFF38BDF8).withValues(alpha: 0.12)
        : const Color(0xFF0284C7).withValues(alpha: 0.08);
    final chipSelectedBorder = dark
        ? const Color(0xFF38BDF8)
        : const Color(0xFF0284C7);
    final chipSelectedFg = dark
        ? const Color(0xFF38BDF8)
        : const Color(0xFF0284C7);
    final current = candidate.effectivePlayers.toSet();
    final orderedPlayers = <String>[
      for (final p in candidate.effectivePlayers)
        if (players.contains(p)) p,
      for (final p in players)
        if (!current.contains(p)) p,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 3, 12, 3),
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: cardBorder, width: 0.75),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: LayoutBuilder(
                builder: (context, limits) => FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: limits.maxWidth),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l10n.reviewPointsLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 10),
                            _ShotPointCapsule(
                              key: const ValueKey('review-points-1'),
                              label: l10n.reviewPointsOne,
                              selected: candidate.shotPoints == 1,
                              compact: true,
                              onTap: () => onShotPoints(
                                candidate.shotPoints == 1 ? null : 1,
                              ),
                            ),
                            const SizedBox(width: 6),
                            _ShotPointCapsule(
                              key: const ValueKey('review-points-3'),
                              label: l10n.reviewPointsThree,
                              selected: candidate.shotPoints == 3,
                              compact: true,
                              onTap: () => onShotPoints(
                                candidate.shotPoints == 3 ? null : 3,
                              ),
                            ),
                          ],
                        ),
                        if (candidate.shotPoints != 1 &&
                            candidate.shotPoints != 3) ...[
                          const SizedBox(width: 8),
                          Text(
                            l10n.mobileReviewPointsHint,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Divider(height: 1, color: cardBorder),
            SizedBox(
              height: 38,
              child: Row(
                children: [
                  const SizedBox(width: 10),
                  Text(
                    l10n.reviewTagsLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final player in orderedPlayers.take(5))
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Builder(
                              builder: (_) {
                                final isSelected = current.contains(player);
                                return FilterChip(
                                  showCheckmark: false,
                                  visualDensity: VisualDensity.compact,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  backgroundColor: chipBg,
                                  selectedColor: chipSelectedBg,
                                  side: BorderSide(
                                    color: isSelected
                                        ? chipSelectedBorder
                                        : chipBorder.withValues(
                                            alpha: dark ? 0.68 : 0.75,
                                          ),
                                    width: 1.0,
                                  ),
                                  labelStyle: theme.textTheme.labelMedium
                                      ?.copyWith(
                                        color: isSelected
                                            ? chipSelectedFg
                                            : theme.colorScheme.onSurface,
                                        fontWeight: FontWeight.w500,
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
                    padding: const EdgeInsets.only(right: 8),
                    child: Tooltip(
                      message: context.bheText(
                        candidate.effectivePlayers.isEmpty
                            ? '标签'
                            : '标签：${candidate.effectivePlayers.join(', ')}',
                      ),
                      child: ActionChip(
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        backgroundColor: Colors.transparent,
                        side: BorderSide(color: chipBorder, width: 0.75),
                        labelStyle: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                        label: Text(l10n.reviewAddTag),
                        onPressed: onPlayer,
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

class _ReviewBottomBar extends StatelessWidget {
  const _ReviewBottomBar({
    required this.canUndo,
    required this.highlightUndo,
    required this.isNonShot,
    required this.onUndo,
    required this.controller,
    required this.onToggle,
    required this.onNonShot,
    required this.onRestore,
    required this.onInclude,
    required this.onExclude,
    required this.onMore,
    required this.onPrevious,
    required this.onNext,
  });

  final bool canUndo, highlightUndo, isNonShot;
  final VoidCallback onUndo,
      onToggle,
      onNonShot,
      onRestore,
      onInclude,
      onMore,
      onPrevious,
      onNext;
  final VoidCallback? onExclude;
  final VideoPlayerController? controller;

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final playing = controller?.value.isPlaying == true;
    final playBg = dark ? const Color(0xFF2B313E) : const Color(0xFF232833);
    final playBorder = dark ? const Color(0xFF454C59) : Colors.transparent;
    return Material(
      color: dark ? BhePalette.surface : Colors.white,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: dark ? BhePalette.border : const Color(0xFFE5E7EB),
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 2, 8, 0),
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
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(LucideIcons.skipBack, size: 20),
                    ),
                    IconButton.filled(
                      onPressed: onToggle,
                      style: IconButton.styleFrom(
                        backgroundColor: playBg,
                        foregroundColor: Colors.white,
                        side: dark
                            ? BorderSide(color: playBorder, width: 1)
                            : BorderSide.none,
                      ),
                      tooltip: context.bheText(playing ? '暂停' : '播放'),
                      icon: Icon(
                        playing ? LucideIcons.pause : LucideIcons.play,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      onPressed: onNext,
                      tooltip: context.bheText('下一段'),
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(LucideIcons.skipForward, size: 20),
                    ),
                    IconButton(
                      key: const ValueKey('review-more-actions'),
                      onPressed: onMore,
                      tooltip: l10n.moreReviewActions,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(LucideIcons.ellipsis, size: 20),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
                child: isNonShot
                    ? Row(
                        children: [
                          Expanded(
                            flex: 10,
                            child: OutlinedButton(
                              key: const ValueKey('review-decision-missed'),
                              onPressed: onExclude,
                              style: OutlinedButton.styleFrom(
                                backgroundColor: dark
                                    ? BhePalette.background
                                    : Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 10,
                                ),
                                side: BorderSide(
                                  color: dark
                                      ? BhePalette.borderStrong
                                      : const Color(0xFFCBD0D8),
                                  width: 0.75,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(LucideIcons.x, size: 16),
                                    const SizedBox(width: 4),
                                    Text(
                                      l10n.mobileReviewMarkMissedButton,
                                      maxLines: 1,
                                      softWrap: false,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 10,
                            child: OutlinedButton(
                              key: const ValueKey('review-decision-goal'),
                              onPressed: onInclude,
                              style: OutlinedButton.styleFrom(
                                backgroundColor: dark
                                    ? BhePalette.background
                                    : Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 10,
                                ),
                                side: BorderSide(
                                  color: dark
                                      ? BhePalette.borderStrong
                                      : const Color(0xFFCBD0D8),
                                  width: 0.75,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(LucideIcons.check, size: 16),
                                    const SizedBox(width: 4),
                                    Text(
                                      l10n.mobileReviewMarkGoalButton,
                                      maxLines: 1,
                                      softWrap: false,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 13,
                            child: Tooltip(
                              message: l10n.reviewRestoreClipTooltip,
                              child: FilledButton(
                                key: const ValueKey('review-decision-restore'),
                                onPressed: onRestore,
                                style: FilledButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        LucideIcons.rotateCcw,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        l10n.mobileReviewRestoreOriginalButton,
                                        maxLines: 1,
                                        softWrap: false,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(
                            flex: 10,
                            child: Tooltip(
                              message: l10n.reviewMarkNonShotTooltip,
                              child: OutlinedButton(
                                key: const ValueKey('review-decision-non-shot'),
                                onPressed: onNonShot,
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: dark
                                      ? BhePalette.background
                                      : Colors.white,
                                  foregroundColor:
                                      theme.colorScheme.onSurfaceVariant,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 10,
                                  ),
                                  side: BorderSide(
                                    color: dark
                                        ? BhePalette.border
                                        : const Color(0xFFD9DCE2),
                                    width: 0.75,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        LucideIcons.archiveX,
                                        size: 15,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        l10n.reviewMarkNonShot,
                                        maxLines: 1,
                                        softWrap: false,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 11,
                            child: OutlinedButton(
                              key: const ValueKey('review-decision-missed'),
                              onPressed: onExclude,
                              style: OutlinedButton.styleFrom(
                                backgroundColor: dark
                                    ? BhePalette.background
                                    : Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 10,
                                ),
                                side: BorderSide(
                                  color: dark
                                      ? BhePalette.borderStrong
                                      : const Color(0xFFCBD0D8),
                                  width: 0.75,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(LucideIcons.x, size: 17),
                                    const SizedBox(width: 4),
                                    Text(
                                      onExclude == null
                                          ? l10n.mobileReviewMissedDone
                                          : l10n.reviewStatusMissed,
                                      maxLines: 1,
                                      softWrap: false,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 13,
                            child: FilledButton(
                              key: const ValueKey('review-decision-goal'),
                              onPressed: onInclude,
                              style: FilledButton.styleFrom(
                                backgroundColor: accent,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(LucideIcons.check, size: 17),
                                    const SizedBox(width: 4),
                                    Text(
                                      onExclude == null
                                          ? l10n.mobileReviewMarkGoalButton
                                          : l10n.mobileReviewGoalButton,
                                      maxLines: 1,
                                      softWrap: false,
                                    ),
                                  ],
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
    final borderColor = selected
        ? (dark ? const Color(0xFFF59E0B) : const Color(0xFFD97706))
        : (dark ? BhePalette.borderStrong : const Color(0xFFD9DCE2));
    final fillColor = selected
        ? (dark
              ? const Color(0xFFF59E0B).withValues(alpha: 0.12)
              : const Color(0xFFFFFBEB))
        : (dark ? BhePalette.surface2 : const Color(0xFFF4F5F7));
    final fgColor = selected
        ? (dark ? const Color(0xFFFBBF24) : const Color(0xFFB45309))
        : (dark ? BhePalette.text : const Color(0xFF15171C));
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: fillColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: selected
                ? borderColor
                : borderColor.withValues(alpha: dark ? 0.68 : 0.75),
            width: 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: compact ? 28 : 34,
              minWidth: compact ? 38 : 48,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 9 : 11,
                vertical: compact ? 4 : 6,
              ),
              child: Center(
                child: Text(
                  label,
                  maxLines: 1,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: fgColor,
                    fontWeight: FontWeight.w500,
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
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      key: const ValueKey('review-undo-bottom'),
      onPressed: onPressed,
      tooltip: context.bheText('撤销上一步'),
      style: highlighted
          ? IconButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: dark
                  ? const Color(0xFF2B313E)
                  : const Color(0xFF232833),
              side: dark
                  ? const BorderSide(color: Color(0xFF4B5364))
                  : BorderSide.none,
            )
          : null,
      icon: const Icon(LucideIcons.undo2, size: 19),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 40, height: 44),
    );
  }
}
