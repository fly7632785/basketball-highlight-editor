part of '../../mobile_ui.dart';

class _GameStatsBody extends StatefulWidget {
  const _GameStatsBody({required this.stats});
  final GameStats stats;

  @override
  State<_GameStatsBody> createState() => _GameStatsBodyState();
}

class _GameStatsBodyState extends State<_GameStatsBody> {
  bool _showAllTags = false;
  GameStats get stats => widget.stats;

  static String _rateText(double? rate) =>
      rate == null ? '—' : '${(rate * 100).toStringAsFixed(1)}%';

  static String _tallySlash(ShotTally tally) =>
      tally.attempts == 0 ? '—' : '${tally.made}/${tally.attempts}';

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final secondaryColor = dark
        ? BhePalette.textSecondary
        : const Color(0xFF5A606B);
    final trackColor = dark ? BhePalette.surface3 : const Color(0xFFE5E7EB);
    final dividerColor = dark ? BhePalette.border : const Color(0xFFE5E7EB);
    final rate = stats.overallHitRate;
    final fgRate = stats.fieldGoalRate;
    final accentColor = BhePalette.orange;
    final totalNonShots =
        stats.manualNonShotCount + stats.autoFilteredNonShotCount;

    final tagRows = <GameStatsCsvGroup>[
      ...stats.tagStats,
      if (stats.tagStats.isNotEmpty &&
          stats.untaggedTagStats != null &&
          stats.untaggedTagStats!.overall.attempts > 0)
        GameStatsCsvGroup(
          name: l10n.statsUntagged,
          points: stats.untaggedTagStats!.points,
          overall: stats.untaggedTagStats!.overall,
          fieldGoal: stats.untaggedTagStats!.fieldGoal,
          freeThrow: stats.untaggedTagStats!.freeThrow,
          twoPoint: stats.untaggedTagStats!.twoPoint,
          threePoint: stats.untaggedTagStats!.threePoint,
        ),
    ];

    final maxBucket = stats.timeBuckets.isEmpty
        ? 0
        : stats.timeBuckets
              .map((item) => item.count)
              .reduce((a, b) => a > b ? a : b);

    final heroNumberStyle = theme.textTheme.headlineMedium?.copyWith(
      fontSize: 30,
      fontWeight: FontWeight.w700,
      height: 1.15,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. 顶部双列核心指标：总得分 | 总命中率
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.statsTotalPoints,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: secondaryColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${stats.totalPoints}',
                          key: const ValueKey('game-stats-points'),
                          style: heroNumberStyle,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          l10n.statsPointsUnit,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: secondaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.statsDefaultTwoHint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: secondaryColor,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.statsOverallHitRate,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: secondaryColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      _rateText(rate),
                      key: const ValueKey('game-stats-rate'),
                      style: heroNumberStyle,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    stats.attemptCount == 0
                        ? '0/0 · ${l10n.statsFieldGoalRate('—')}'
                        : '${stats.madeCount}/${stats.attemptCount} · ${l10n.statsFieldGoalRate(_rateText(fgRate))}',
                    key: const ValueKey('game-stats-fg-line'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: secondaryColor,
                      fontSize: 11,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // 2. 进球/未进进度条与分布说明
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: 5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: trackColor),
                if (rate != null && rate > 0)
                  FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: rate.clamp(0.0, 1.0),
                    child: ColoredBox(color: accentColor),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          runSpacing: 4,
          spacing: 12,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  l10n.statsMadeCount(stats.madeCount),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  ' · ',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: secondaryColor,
                  ),
                ),
                Text(
                  l10n.statsMissedCount(stats.missedCount),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: secondaryColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            Text(
              l10n.mobileStatsMissedSplit(
                stats.manuallyExcludedCount,
                stats.rimRejectedCount,
              ),
              key: const ValueKey('game-stats-missed-split'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: secondaryColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // 3. 固定三栏：罚球 (1分) / 两分 (默认) / 三分 (3分)
        Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: dividerColor),
              bottom: BorderSide(color: dividerColor),
            ),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _PointTierColumn(
                    key: const ValueKey('stats-card-ft'),
                    label: l10n.statsFreeThrowLabel,
                    tally: stats.freeThrowStats,
                    points: stats.freeThrowStats.made,
                    trackColor: trackColor,
                    secondaryColor: secondaryColor,
                  ),
                ),
                VerticalDivider(width: 1, thickness: 1, color: dividerColor),
                Expanded(
                  child: _PointTierColumn(
                    key: const ValueKey('stats-card-2pt'),
                    label: l10n.statsTwoPointLabel,
                    tally: stats.twoPointStats,
                    points: stats.twoPointStats.made * 2,
                    trackColor: trackColor,
                    secondaryColor: secondaryColor,
                  ),
                ),
                VerticalDivider(width: 1, thickness: 1, color: dividerColor),
                Expanded(
                  child: _PointTierColumn(
                    key: const ValueKey('stats-card-3pt'),
                    label: l10n.statsThreePointLabel,
                    tally: stats.threePointStats,
                    points: stats.threePointStats.made * 3,
                    trackColor: trackColor,
                    secondaryColor: secondaryColor,
                  ),
                ),
              ],
            ),
          ),
        ),
        // 4. 按标签统计（无标签时不渲染空表）
        if (tagRows.isNotEmpty) ...[
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.statsTableTagTitle,
                  key: const ValueKey('game-stats-tags-section'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                l10n.mobileStatsSortedByPoints,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: secondaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (
            var i = 0;
            i < (_showAllTags ? tagRows.length : math.min(3, tagRows.length));
            i++
          ) ...[
            if (i > 0) Divider(height: 1, color: dividerColor),
            _TagStatsRow(
              group: tagRows[i],
              secondaryColor: secondaryColor,
              accentColor: accentColor,
              tallySlash: _tallySlash,
              rateText: _rateText,
            ),
          ],
          if (tagRows.length > 3)
            Center(
              child: TextButton.icon(
                onPressed: () => setState(() => _showAllTags = !_showAllTags),
                icon: Icon(
                  _showAllTags
                      ? LucideIcons.chevronUp
                      : LucideIcons.chevronDown,
                  size: 16,
                ),
                label: Text(
                  _showAllTags
                      ? l10n.mobileStatsCollapseRows
                      : l10n.mobileStatsShowOtherRows(tagRows.length - 3),
                ),
              ),
            ),
          Divider(height: 1, color: dividerColor),
          const SizedBox(height: 8),
          Text(
            l10n.statsTableTagNote,
            style: theme.textTheme.bodySmall?.copyWith(
              color: secondaryColor,
              fontSize: 11,
            ),
          ),
        ],
        // 5. 每 10 分钟进球分布
        if (stats.timeBuckets.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text(
            stats.bucketMinutes == 10
                ? l10n.statsTimeBucketsTitle
                : l10n.mobileStatsTimeBucketsCustom(stats.bucketMinutes),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          for (final bucket in stats.timeBuckets)
            _GameStatsBar(
              label: l10n.statsBucketLabel(
                bucket.startMinute,
                bucket.endMinute,
              ),
              countText: l10n.statsBucketCount(bucket.count),
              count: bucket.count,
              max: maxBucket,
              trackColor: trackColor,
              secondaryColor: secondaryColor,
            ),
        ],
        // 6. 底部口径说明
        const SizedBox(height: 18),
        Divider(height: 1, color: dividerColor),
        const SizedBox(height: 12),
        if (stats.unreviewedCount > 0) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: BhePalette.warning,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.mobileStatsUnreviewedLine(stats.unreviewedCount),
                  key: const ValueKey('game-stats-unreviewed-note'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: secondaryColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        Text(
          l10n.statsFootnoteDefaultTwo,
          style: theme.textTheme.bodySmall?.copyWith(
            color: secondaryColor,
            fontSize: 11,
          ),
        ),
        if (totalNonShots > 0) ...[
          const SizedBox(height: 4),
          Text(
            l10n.statsFootnoteNonShots(
              totalNonShots,
              stats.manualNonShotCount,
              stats.autoFilteredNonShotCount,
            ),
            key: const ValueKey('game-stats-nonshot-note'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: secondaryColor,
              fontSize: 11,
            ),
          ),
        ],
      ],
    );
  }
}

class _PointTierColumn extends StatelessWidget {
  const _PointTierColumn({
    super.key,
    required this.label,
    required this.tally,
    required this.points,
    required this.trackColor,
    required this.secondaryColor,
  });

  final String label;
  final ShotTally tally;
  final int points;
  final Color trackColor;
  final Color secondaryColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rate = tally.rate;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              label,
              maxLines: 1,
              style: theme.textTheme.bodySmall?.copyWith(
                color: secondaryColor,
                fontSize: 11,
              ),
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              rate == null ? '—' : '${(rate * 100).toStringAsFixed(1)}%',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '${tally.made} / ${tally.attempts}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: secondaryColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            '$points ${BheLocalizations.of(context).statsPointsUnit}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(color: secondaryColor),
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: SizedBox(
              height: 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: trackColor),
                  if (rate != null && rate > 0)
                    FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: rate.clamp(0.0, 1.0),
                      child: const ColoredBox(color: BhePalette.orange),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TagStatsRow extends StatelessWidget {
  const _TagStatsRow({
    required this.group,
    required this.secondaryColor,
    required this.accentColor,
    required this.tallySlash,
    required this.rateText,
  });

  final GameStatsCsvGroup group;
  final Color secondaryColor;
  final Color accentColor;
  final String Function(ShotTally) tallySlash;
  final String Function(double?) rateText;

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context);
    final rate = group.overall.rate;
    final highRate = rate != null && rate >= 0.6;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  group.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${group.points} ${l10n.statsPointsUnit}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${group.overall.made}/${group.overall.attempts}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: secondaryColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 52,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    rateText(rate),
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface,
                      fontWeight: highRate ? FontWeight.w600 : FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${l10n.statsColTwoPt} ${tallySlash(group.twoPoint)}  ·  '
            '${l10n.statsColThreePt} ${tallySlash(group.threePoint)}  ·  '
            '${l10n.statsColFreeThrow} ${tallySlash(group.freeThrow)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: secondaryColor,
              fontSize: 11,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _GameStatsBar extends StatelessWidget {
  const _GameStatsBar({
    required this.label,
    required this.countText,
    required this.count,
    required this.max,
    required this.trackColor,
    required this.secondaryColor,
  });

  final String label;
  final String countText;
  final int count;
  final int max;
  final Color trackColor;
  final Color secondaryColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fraction = max <= 0 ? 0.0 : (count / max).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: secondaryColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 7,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: trackColor),
                    if (fraction > 0)
                      FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: fraction,
                        child: const ColoredBox(color: BhePalette.orange),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 44,
            child: Text(
              countText,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
