part of '../../mobile_ui.dart';

bool _matchesReviewFilters(
  Candidate candidate, {
  required String rim,
  required String player,
}) {
  if (rim != 'all' && candidate.rimCheckStatus != rim) return false;
  final labels = candidate.effectivePlayers;
  return switch (player) {
    'all' => true,
    'tagged' => labels.isNotEmpty,
    'untagged' => labels.isEmpty,
    _ => labels.contains(player.substring('player:'.length)),
  };
}

Color _tierColor(MobileTier tier) => switch (tier) {
  MobileTier.goal => BhePalette.green,
  MobileTier.uncertain => BhePalette.warning,
  MobileTier.excluded => BhePalette.textTertiary,
};

({Map<MobileTier, int> counts, Map<String, int> numbers, int reviewed})
_computeTierStats(List<Candidate> allCandidates) {
  final counts = {for (final tier in MobileTier.values) tier: 0};
  final numbers = <String, int>{};
  var reviewed = 0;
  for (var index = 0; index < allCandidates.length; index++) {
    final candidate = allCandidates[index];
    final tier = mobileTier(candidate);
    counts[tier] = counts[tier]! + 1;
    numbers[candidate.id] = index + 1;
    if (candidate.reviewed) reviewed++;
  }
  return (counts: counts, numbers: numbers, reviewed: reviewed);
}

class _ReviewTierBar extends StatelessWidget {
  const _ReviewTierBar({
    required this.allCandidates,
    required this.tierCandidates,
    required this.players,
    required this.statusFilter,
    required this.rimFilter,
    required this.playerFilter,
    required this.foldedCount,
    required this.onTier,
    required this.onFilters,
    this.nonShotCount = 0,
    this.onOpenNonShotRestore,
  });

  final List<Candidate> allCandidates, tierCandidates;
  final List<String> players;
  final String statusFilter, rimFilter, playerFilter;
  final int foldedCount, nonShotCount;
  final ValueChanged<String> onTier;
  final void Function(String rim, String player) onFilters;
  final VoidCallback? onOpenNonShotRestore;

  bool get filtering => rimFilter != 'all' || playerFilter != 'all';

  @override
  Widget build(BuildContext context) {
    final stats = _computeTierStats(allCandidates);
    final uncertain = stats.counts[MobileTier.uncertain]! - foldedCount;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final filterBg = dark ? BhePalette.surface : Colors.white;
    final filterBorder = dark ? BhePalette.border : const Color(0xFFD9DCE2);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
      child: Row(
        children: [
          Expanded(
            child: _ReviewTierTabs(
              status: statusFilter,
              goals: stats.counts[MobileTier.goal]!,
              uncertain: uncertain,
              excluded: stats.counts[MobileTier.excluded]!,
              nonShots: nonShotCount,
              total: allCandidates.length,
              onTier: onTier,
              landscape: false,
            ),
          ),
          const SizedBox(width: 8),
          Badge(
            key: filtering ? const Key('review-filters-active') : null,
            isLabelVisible: filtering,
            backgroundColor: dark
                ? const Color(0xFFE6E8EE)
                : const Color(0xFF232833),
            textColor: dark ? const Color(0xFF15171C) : Colors.white,
            label: Text(
              '${(rimFilter == 'all' ? 0 : 1) + (playerFilter == 'all' ? 0 : 1)}',
            ),
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: filtering
                    ? (dark ? const Color(0xFF282E3A) : const Color(0xFF232833))
                    : filterBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: filtering
                      ? (dark
                            ? const Color(0xFF4B5364)
                            : const Color(0xFF232833))
                      : filterBorder,
                  width: filtering ? 1.0 : 0.75,
                ),
              ),
              child: IconButton(
                key: const Key('review-player-filter'),
                tooltip: context.bheText('筛选'),
                padding: EdgeInsets.zero,
                icon: Icon(
                  LucideIcons.listFilter,
                  size: 19,
                  color: filtering ? Colors.white : null,
                ),
                onPressed: () async {
                  final choice = await _showReviewFilterSheet(
                    context,
                    candidates: tierCandidates,
                    players: players,
                    rim: rimFilter,
                    player: playerFilter,
                    nonShotCount: nonShotCount,
                    onOpenNonShotRestore: onOpenNonShotRestore,
                  );
                  if (context.mounted && choice != null) {
                    onFilters(choice.rim, choice.player);
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewClipStrip extends StatelessWidget {
  const _ReviewClipStrip({
    required this.controller,
    required this.itemKeys,
    required this.candidates,
    required this.allCandidates,
    required this.statusFilter,
    required this.rimFilter,
    required this.playerFilter,
    required this.selectedIndex,
    required this.onSelect,
    required this.onAdd,
    required this.onBatchRange,
    required this.foldedCount,
    required this.foldedExpanded,
    required this.onToggleFold,
    required this.onMarkFolded,
    required this.batchNoticeCount,
  });

  final ScrollController? controller;
  final List<GlobalKey> itemKeys;
  final List<Candidate> candidates, allCandidates;
  final String statusFilter, rimFilter, playerFilter;
  final int selectedIndex, foldedCount, batchNoticeCount;
  final bool foldedExpanded;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd, onBatchRange, onToggleFold, onMarkFolded;

  bool get filtering => rimFilter != 'all' || playerFilter != 'all';

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final isNonShotTab = statusFilter == 'non_shot';
    final stats = _computeTierStats(allCandidates);
    final uncertain = stats.counts[MobileTier.uncertain]! - foldedCount;
    final reviewed = stats.reviewed;
    final progress = isNonShotTab
        ? l10n.reviewNonShotBanner(candidates.length)
        : uncertain == 0
        ? context.bheText('疑似审完了')
        : context.bheText('疑似剩 $uncertain · 已审 $reviewed');
    final textScale = math.max(
      1.0,
      MediaQuery.textScalerOf(context).scale(14) / 14,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            isNonShotTab ? 4 : 2,
            isNonShotTab ? 12 : 8,
            isNonShotTab ? 4 : 2,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        progress,
                        key: const Key('review-progress'),
                        maxLines: 1,
                        softWrap: false,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    if (!isNonShotTab) ...[
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: uncertain == 0
                              ? 1
                              : reviewed / (reviewed + uncertain),
                          minHeight: 2.5,
                          color: dark
                              ? const Color(0xFF7B8394)
                              : const Color(0xFF6B7280),
                          backgroundColor: dark
                              ? BhePalette.border
                              : const Color(0xFFD9DCE2),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (!isNonShotTab) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _CompactStripAction(
                          icon: LucideIcons.clock3,
                          label: context.bheText('时长'),
                          onPressed: onBatchRange,
                        ),
                        _CompactStripAction(
                          key: const ValueKey('review-add-manual'),
                          icon: LucideIcons.plus,
                          label: context.bheText('补漏'),
                          onPressed: onAdd,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        SizedBox(
          height: 78 * textScale,
          child: ListView.separated(
            controller: controller,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
            itemCount: candidates.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final candidate = candidates[index];
              return SizedBox(
                width: 156,
                child: _ReviewTierCandidateTile(
                  key: itemKeys[index],
                  candidate: candidate,
                  number: stats.numbers[candidate.id] ?? (index + 1),
                  active: index == selectedIndex,
                  compact: false,
                  onTap: () => onSelect(index),
                ),
              );
            },
          ),
        ),
        if (statusFilter == 'uncertain' &&
            foldedCount > 0 &&
            batchNoticeCount == 0)
          _ReviewFoldBar(
            count: foldedCount,
            expanded: foldedExpanded,
            offerToReview: candidates.isEmpty && !filtering,
            landscape: false,
            onToggle: onToggleFold,
            onMark: filtering ? null : onMarkFolded,
          ),
        if (batchNoticeCount > 0) _ReviewBatchNotice(count: batchNoticeCount),
      ],
    );
  }
}

class _CompactStripAction extends StatelessWidget {
  const _CompactStripAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12.5, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 3),
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CandidateRail extends StatelessWidget {
  const _CandidateRail({
    required this.controller,
    required this.itemKeys,
    required this.candidates,
    required this.allCandidates,
    required this.tierCandidates,
    required this.players,
    required this.statusFilter,
    required this.rimFilter,
    required this.playerFilter,
    required this.onTier,
    required this.onFilters,
    required this.selectedIndex,
    required this.onSelect,
    required this.onAdd,
    required this.onBatchRange,
    required this.onExportGoals,
    required this.landscape,
    required this.foldedCount,
    required this.foldedExpanded,
    required this.onToggleFold,
    required this.onMarkFolded,
    required this.batchNoticeCount,
    this.nonShotCount = 0,
    this.onOpenNonShotRestore,
  });

  final ScrollController? controller;
  final List<GlobalKey> itemKeys;
  final List<Candidate> candidates, allCandidates, tierCandidates;
  final List<String> players;
  final String statusFilter, rimFilter, playerFilter;
  final ValueChanged<String> onTier;
  final void Function(String rim, String player) onFilters;
  final int selectedIndex, foldedCount, batchNoticeCount, nonShotCount;
  final bool landscape, foldedExpanded;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd,
      onBatchRange,
      onToggleFold,
      onMarkFolded,
      onExportGoals;
  final VoidCallback? onOpenNonShotRestore;

  bool get filtering => rimFilter != 'all' || playerFilter != 'all';

  @override
  Widget build(BuildContext context) {
    final stats = _computeTierStats(allCandidates);
    final counts = stats.counts;
    final numbers = stats.numbers;
    final uncertain = counts[MobileTier.uncertain]! - foldedCount;
    final goals = counts[MobileTier.goal]!;
    return ColoredBox(
      color: Theme.of(context).cardTheme.color ?? BhePalette.surface,
      child: Column(
        children: [
          if (!landscape)
            _ReviewTierBar(
              allCandidates: allCandidates,
              tierCandidates: tierCandidates,
              players: players,
              statusFilter: statusFilter,
              rimFilter: rimFilter,
              playerFilter: playerFilter,
              foldedCount: foldedCount,
              nonShotCount: nonShotCount,
              onTier: onTier,
              onFilters: onFilters,
              onOpenNonShotRestore: onOpenNonShotRestore,
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
              child: _ReviewTierTabs(
                status: statusFilter,
                goals: goals,
                uncertain: uncertain,
                excluded: counts[MobileTier.excluded]!,
                nonShots: nonShotCount,
                total: allCandidates.length,
                onTier: onTier,
                landscape: true,
              ),
            ),
          Expanded(
            child: candidates.isEmpty
                ? _empty(context, uncertain: uncertain, goals: goals)
                : ListView.separated(
                    controller: controller,
                    scrollDirection: landscape
                        ? Axis.vertical
                        : Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
                    itemCount: candidates.length,
                    separatorBuilder: (_, _) => landscape
                        ? const SizedBox(height: 5)
                        : const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final candidate = candidates[index];
                      return SizedBox(
                        width: landscape ? null : 156,
                        child: _ReviewTierCandidateTile(
                          key: landscape
                              ? ValueKey(candidate.id)
                              : itemKeys[index],
                          candidate: candidate,
                          number: numbers[candidate.id] ?? (index + 1),
                          active: index == selectedIndex,
                          compact: landscape,
                          onTap: () => onSelect(index),
                        ),
                      );
                    },
                  ),
          ),
          if (statusFilter == 'uncertain' &&
              foldedCount > 0 &&
              (landscape || batchNoticeCount == 0))
            _ReviewFoldBar(
              count: foldedCount,
              expanded: foldedExpanded,
              offerToReview: candidates.isEmpty && !filtering,
              landscape: landscape,
              onToggle: onToggleFold,
              onMark: filtering ? null : onMarkFolded,
            ),
          if (!landscape && batchNoticeCount > 0)
            _ReviewBatchNotice(count: batchNoticeCount),
        ],
      ),
    );
  }

  Widget _empty(
    BuildContext context, {
    required int uncertain,
    required int goals,
  }) {
    final l10n = BheLocalizations.of(context);
    final (title, detail) = switch (statusFilter) {
      _ when filtering => (
        context.bheText('没有符合筛选的片段'),
        context.bheText(
          switch ((playerFilter != 'all', rimFilter != 'all')) {
            (true, true) => '已按标签和篮筐复核筛选',
            (true, false) => '已按标签筛选',
            _ => '已按篮筐复核筛选',
          },
        ),
      ),
      'non_shot' => (
        l10n.mobileReviewNonShotEmptyTitle,
        l10n.mobileReviewNonShotEmptyDetail,
      ),
      _ when allCandidates.isEmpty && nonShotCount > 0 => (
        l10n.mobileReviewAllNonShotEmpty,
        l10n.mobileReviewAllNonShotDetail(nonShotCount),
      ),
      'included' => (
        context.bheText('还没有进球'),
        context.bheText('这台手机的分析还不能自动确认进球。你在「疑似」里点「进球」的会出现在这里。'),
      ),
      'uncertain' => (context.bheText('疑似审完了'), null),
      _ => (context.bheText('没有片段'), null),
    };
    final actions = <Widget>[
      if (!filtering &&
          statusFilter != 'non_shot' &&
          allCandidates.isEmpty &&
          nonShotCount > 0)
        FilledButton.icon(
          key: const ValueKey('review-empty-non-shot-restore'),
          onPressed: () => onTier('non_shot'),
          icon: const Icon(LucideIcons.archiveRestore, size: 16),
          label: Text(l10n.mobileReviewViewNonShots(nonShotCount)),
        )
      else if (!filtering && statusFilter == 'uncertain' && goals > 0)
        FilledButton(
          onPressed: onExportGoals,
          child: Text(context.bheText('导出 $goals 段进球')),
        )
      else if (!filtering &&
          statusFilter == 'included' &&
          uncertain + foldedCount > 0)
        FilledButton(
          onPressed: () => onTier('uncertain'),
          child: Text(context.bheText('去审 $uncertain 段疑似')),
        ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Text(title, textAlign: TextAlign.center),
                    if (detail != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          detail,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    if (filtering) ...[
                      const SizedBox(height: 12),
                      FilledButton(
                        key: const Key('review-clear-filters'),
                        onPressed: () => onFilters('all', 'all'),
                        child: Text(context.bheText('清除筛选')),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Wrap(alignment: WrapAlignment.center, children: actions),
            ),
        ],
      ),
    );
  }
}

class _ReviewTierTabs extends StatelessWidget {
  const _ReviewTierTabs({
    required this.status,
    required this.goals,
    required this.uncertain,
    required this.excluded,
    required this.nonShots,
    required this.total,
    required this.onTier,
    required this.landscape,
  });

  final String status;
  final int goals, uncertain, excluded, nonShots, total;
  final ValueChanged<String> onTier;
  final bool landscape;

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final english = Localizations.localeOf(context).languageCode == 'en';
    final options = <(String, String, int, Color?, int)>[
      ('included', context.bheText('进球'), goals, BhePalette.green, english ? 11 : 10),
      ('uncertain', context.bheText('疑似'), uncertain, BhePalette.warning, english ? 16 : 10),
      ('excluded', context.bheText('未进'), excluded, BhePalette.textTertiary, english ? 12 : 10),
      ('non_shot', l10n.reviewMarkNonShot, nonShots, BhePalette.textTertiary, english ? 15 : 13),
      ('all', context.bheText('全部'), total, null, english ? 8 : 10),
    ];
    final outerBg = dark ? BhePalette.surface : const Color(0xFFECEDF0);
    final activeBg = dark ? const Color(0xFF282E3A) : Colors.white;
    final activeBorder = dark
        ? const Color(0xFF454C59)
        : const Color(0xFFCBD0D8);
    final activeFg = dark ? Colors.white : const Color(0xFF15171C);
    final inactiveCountFg = dark
        ? const Color(0xFFC9CDD6)
        : const Color(0xFF4B525E);

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: outerBg,
        borderRadius: BorderRadius.circular(10),
        border: dark
            ? Border.all(color: BhePalette.border, width: 0.75)
            : null,
      ),
      child: Row(
        children: [
          for (final (value, label, count, dotColor, flex) in options)
            Expanded(
              flex: flex,
              child: InkWell(
                key: Key('review-filter-$value'),
                borderRadius: BorderRadius.circular(7),
                onTap: () => onTier(value),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    color: value == status ? activeBg : null,
                    border: value == status
                        ? Border.all(color: activeBorder, width: 0.75)
                        : null,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$count',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: value == status
                                  ? activeFg
                                  : inactiveCountFg,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (dotColor != null) ...[
                                Icon(Icons.circle, size: 5, color: dotColor),
                                const SizedBox(width: 2.5),
                              ],
                              Text(
                                label,
                                maxLines: 1,
                                softWrap: false,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: value == status
                                      ? activeFg
                                      : theme.colorScheme.onSurfaceVariant,
                                  fontWeight: value == status
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  height: 1.15,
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
            ),
        ],
      ),
    );
  }
}

class _ReviewTierCandidateTile extends StatelessWidget {
  const _ReviewTierCandidateTile({
    super.key,
    required this.candidate,
    required this.number,
    required this.active,
    required this.compact,
    required this.onTap,
  });

  final Candidate candidate;
  final int number;
  final bool active, compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final tier = mobileTier(candidate);
    final players = candidate.effectivePlayers;
    final explicitPoints =
        candidate.shotPoints == 1 || candidate.shotPoints == 3
        ? candidate.shotPoints
        : null;
    final (status, statusDotColor, statusTextColor) = candidate.isNonShot
        ? (
            l10n.reviewStatusNonShot,
            BhePalette.textTertiary,
            theme.colorScheme.onSurfaceVariant,
          )
        : switch (tier) {
            MobileTier.goal => (
              context.bheText('已确认'),
              BhePalette.green,
              theme.colorScheme.onSurfaceVariant,
            ),
            MobileTier.excluded => (
              candidate.reviewed
                  ? l10n.mobileReviewTileManualMissed
                  : isNeverNearRimExcluded(candidate)
                  ? l10n.mobileReviewTileNotNearRim
                  : candidate.rimCheckStatus == 'rejected'
                  ? l10n.mobileReviewTileAutoMissed
                  : l10n.reviewStatusMissed,
              BhePalette.textTertiary,
              theme.colorScheme.onSurfaceVariant,
            ),
            MobileTier.uncertain => switch (candidate.rimCheckStatus) {
              'made' => (
                context.bheText('通过'),
                BhePalette.green,
                theme.colorScheme.onSurfaceVariant,
              ),
              'unsure' => (
                context.bheText('未确认'),
                BhePalette.warning,
                BhePalette.warning,
              ),
              _ => (
                null,
                _tierColor(tier),
                theme.colorScheme.onSurfaceVariant,
              ),
            },
          };
    final cardBg = active
        ? (dark ? const Color(0xFF222731) : Colors.white)
        : (dark ? BhePalette.surface : const Color(0xFFFAFAFB));
    final cardBorder = active
        ? (dark ? const Color(0xFFE6ECF5) : const Color(0xFF232833))
        : (dark ? BhePalette.border : const Color(0xFFD9DCE2));
    if (compact) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: cardBorder, width: active ? 1.0 : 0.75),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Icon(Icons.circle, color: statusDotColor, size: 5),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      spacing: 6,
                      children: [
                        Expanded(
                          child: Text(
                            '#$number  ${candidate.displayTime}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge,
                          ),
                        ),
                        if (explicitPoints != null)
                          _ShotPointBadge(
                            key: ValueKey(
                              'candidate-points-badge-${candidate.id}',
                            ),
                            points: explicitPoints,
                          ),
                        if (status != null)
                          Flexible(
                            child: Text(
                              status,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: statusTextColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (players.isNotEmpty) const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      spacing: 6,
                      children: [
                        Text(
                          _formatMs(candidate.duration.inMilliseconds),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                        if (players.isNotEmpty)
                          Expanded(
                            child: Tooltip(
                              message: players.join(', '),
                              child: Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 4,
                                  children: [
                                    for (final player in players.take(2))
                                      Flexible(
                                        child: _PlayerTagChip(
                                          player: player,
                                          neutral: true,
                                        ),
                                      ),
                                    if (players.length > 2)
                                      Text(
                                        '+${players.length - 2}',
                                        style: theme.textTheme.labelSmall,
                                      ),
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
            ],
          ),
        ),
      );
    }
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: cardBorder, width: active ? 1.0 : 0.75),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              spacing: 6,
              children: [
                Expanded(
                  child: Text(
                    '#$number  ${candidate.displayTime}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (explicitPoints != null)
                  _ShotPointBadge(
                    key: ValueKey('candidate-points-badge-${candidate.id}'),
                    points: explicitPoints,
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                Text(
                  _formatMs(candidate.duration.inMilliseconds),
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 5),
                Icon(Icons.circle, color: statusDotColor, size: 5),
                if (status != null) ...[
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: statusTextColor,
                        fontWeight: FontWeight.w500,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (players.isNotEmpty) ...[
              const SizedBox(height: 5),
              Tooltip(
                message: players.join(', '),
                child: Row(
                  children: [
                    Flexible(
                      child: _PlayerTagChip(
                        player: players.first,
                        neutral: true,
                      ),
                    ),
                    if (players.length > 1) ...[
                      const SizedBox(width: 4),
                      Text(
                        '+${players.length - 1}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReviewFoldBar extends StatelessWidget {
  const _ReviewFoldBar({
    required this.count,
    required this.expanded,
    required this.offerToReview,
    required this.landscape,
    required this.onToggle,
    required this.onMark,
  });

  final int count;
  final bool expanded, landscape, offerToReview;
  final VoidCallback onToggle;
  final VoidCallback? onMark;

  @override
  Widget build(BuildContext context) {
    final toggle = TextButton.icon(
      key: const Key('review-fold-toggle'),
      onPressed: onToggle,
      icon: Icon(
        expanded ? LucideIcons.chevronUp : LucideIcons.chevronRight,
        size: 16,
      ),
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(context.bheText('可能没进 $count 段')),
      ),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
    );
    final mark = TextButton(
      key: const Key('review-fold-mark-all'),
      onPressed: onMark,
      style: TextButton.styleFrom(
        foregroundColor: BhePalette.error,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(context.bheText('全部标为没进')),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
        child: landscape
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [toggle, if (expanded && onMark != null) mark],
              )
            : Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: toggle,
                    ),
                  ),
                  if (onMark != null) Expanded(child: mark),
                ],
              ),
      ),
    );
  }
}

class _ReviewBatchNotice extends StatelessWidget {
  const _ReviewBatchNotice({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Card(
    key: const Key('review-fold-notice'),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Text(context.bheText('$count 段已标为没进，点左下角可撤销')),
    ),
  );
}

Future<bool?> _confirmFoldedMisses(
  BuildContext context,
  int count, {
  required bool landscape,
}) {
  Widget description(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(context.bheText('只处理你还没判过的片段，标完进「未进」，点左下角撤销可以一次全部恢复。')),
      const SizedBox(height: 8),
      Text(
        context.bheText('折叠区约 5–15% 仍可能是真进球，建议先扫一眼。'),
        style: const TextStyle(color: BhePalette.warning),
      ),
    ],
  );
  Widget takeLook(BuildContext context) => FilledButton(
    onPressed: () => Navigator.pop(context, false),
    child: Text(context.bheText('先扫一眼')),
  );
  Widget mark(BuildContext context) => FilledButton(
    key: const Key('review-fold-confirm'),
    style: FilledButton.styleFrom(
      backgroundColor: Theme.of(context).colorScheme.error,
    ),
    onPressed: () => Navigator.pop(context, true),
    child: Text(context.bheText('全部标为没进')),
  );
  Widget cancel(BuildContext context) => TextButton(
    onPressed: () => Navigator.pop(context),
    child: Text(context.bheText('取消')),
  );
  final title = context.bheText('把 $count 段标为没进？');
  if (landscape) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: description(context)),
        actions: [cancel(context), mark(context), takeLook(context)],
      ),
    );
  }
  return showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => _SheetFrame(
      title: title,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          description(context),
          const SizedBox(height: 10),
          takeLook(context),
          mark(context),
          cancel(context),
        ],
      ),
    ),
  );
}

Future<({String rim, String player})?> _showReviewFilterSheet(
  BuildContext context, {
  required List<Candidate> candidates,
  required List<String> players,
  required String rim,
  required String player,
  int nonShotCount = 0,
  VoidCallback? onOpenNonShotRestore,
}) {
  var selectedRim = rim;
  var selectedPlayer = player;
  final labels = {
    ...players,
    for (final candidate in candidates) ...candidate.effectivePlayers,
    if (player.startsWith('player:')) player.substring('player:'.length),
  };
  return showModalBottomSheet<({String rim, String player})>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setSheetState) {
        final theme = Theme.of(context);
        final dark = theme.brightness == Brightness.dark;
        final idleBg = dark ? BhePalette.surface2 : const Color(0xFFF4F5F7);
        final idleBorder = dark
            ? BhePalette.borderStrong
            : const Color(0xFFD9DCE2);
        final idleFg = dark ? BhePalette.text : const Color(0xFF15171C);
        final rimSelectedBg = dark
            ? const Color(0xFF2A303D)
            : const Color(0xFF232833).withValues(alpha: 0.08);
        final rimSelectedBorder = dark
            ? const Color(0xFFC8D0DE)
            : const Color(0xFF232833);
        final rimSelectedFg = dark ? Colors.white : const Color(0xFF15171C);
        final tagSelectedBg = dark
            ? const Color(0xFF38BDF8).withValues(alpha: 0.12)
            : const Color(0xFF0284C7).withValues(alpha: 0.08);
        final tagSelectedBorder = dark
            ? const Color(0xFF38BDF8)
            : const Color(0xFF0284C7);
        final tagSelectedFg = dark
            ? const Color(0xFF38BDF8)
            : const Color(0xFF0284C7);
        final visible = candidates
            .where(
              (c) => _matchesReviewFilters(
                c,
                rim: selectedRim,
                player: selectedPlayer,
              ),
            )
            .length;
        return _SheetFrame(
          title: context.bheText('筛选'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.bheText('篮筐复核')),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (value, label) in [
                    ('all', '全部'),
                    ('made', '通过'),
                    ('unsure', '未确认'),
                    ('rejected', '未通过'),
                  ])
                    ChoiceChip(
                      key: Key('review-rim-filter-$value'),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: idleBg,
                      selectedColor: rimSelectedBg,
                      side: BorderSide(
                        color: selectedRim == value
                            ? rimSelectedBorder
                            : idleBorder.withValues(alpha: dark ? 0.68 : 0.75),
                        width: 1.0,
                      ),
                      labelStyle: theme.textTheme.labelMedium?.copyWith(
                        color: selectedRim == value ? rimSelectedFg : idleFg,
                        fontWeight: FontWeight.w500,
                      ),
                      label: Text(
                        '${context.bheText(label)} ${candidates.where((c) => _matchesReviewFilters(c, rim: value, player: 'all')).length}',
                      ),
                      selected: selectedRim == value,
                      onSelected: (_) =>
                          setSheetState(() => selectedRim = value),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(context.bheText('标签')),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (value, label) in [
                    ('all', context.bheText('不限')),
                    ('tagged', context.bheText('已标注')),
                    ('untagged', context.bheText('未标记')),
                    for (final name in labels) ('player:$name', name),
                  ])
                    ChoiceChip(
                      key: Key('review-player-option-$value'),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: idleBg,
                      selectedColor: tagSelectedBg,
                      side: BorderSide(
                        color: selectedPlayer == value
                            ? tagSelectedBorder
                            : idleBorder.withValues(alpha: dark ? 0.68 : 0.75),
                        width: 1.0,
                      ),
                      labelStyle: theme.textTheme.labelMedium?.copyWith(
                        color: selectedPlayer == value ? tagSelectedFg : idleFg,
                        fontWeight: FontWeight.w500,
                      ),
                      label: Text(
                        '$label ${candidates.where((c) => _matchesReviewFilters(c, rim: 'all', player: value)).length}',
                      ),
                      selected: selectedPlayer == value,
                      onSelected: (_) =>
                          setSheetState(() => selectedPlayer = value),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () =>
                          Navigator.pop(context, (rim: 'all', player: 'all')),
                      child: Text(context.bheText('清除')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      key: const Key('review-apply-filters'),
                      onPressed: () => Navigator.pop(context, (
                        rim: selectedRim,
                        player: selectedPlayer,
                      )),
                      child: Text(context.bheText('看 $visible 段')),
                    ),
                  ),
                ],
              ),
              if (nonShotCount > 0 && onOpenNonShotRestore != null) ...[
                const SizedBox(height: 12),
                const Divider(height: 1),
                InkWell(
                  key: const Key('review-filter-non-shot-restore'),
                  onTap: () {
                    Navigator.pop(context);
                    onOpenNonShotRestore();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.archiveRestore,
                          size: 16,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            BheLocalizations.of(
                              context,
                            ).mobileReviewViewNonShots(nonShotCount),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        Text(
                          BheLocalizations.of(context).mobileReviewGoRestore,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          LucideIcons.chevronRight,
                          size: 15,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}

class _ShotPointBadge extends StatelessWidget {
  const _ShotPointBadge({super.key, required this.points});

  final int points;

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final isThree = points == 3;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: dark
            ? const Color(0xFFF59E0B).withValues(alpha: 0.12)
            : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: dark
              ? const Color(0xFFF59E0B).withValues(alpha: 0.45)
              : const Color(0xFFD97706).withValues(alpha: 0.40),
          width: 0.75,
        ),
      ),
      child: Text(
        isThree ? l10n.reviewPointsThreeBadge : l10n.reviewPointsOneBadge,
        maxLines: 1,
        style: TextStyle(
          color: dark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
          fontSize: 10,
          fontWeight: FontWeight.w700,
          height: 1.2,
        ),
      ),
    );
  }
}
