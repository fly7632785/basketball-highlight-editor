part of 'export_screen.dart';

class _ExportScope extends StatelessWidget {
  const _ExportScope({
    required this.state,
    required this.grouping,
    required this.byShooter,
    required this.selection,
    required this.setSelection,
    required this.setMode,
    required this.selectedPeople,
    required this.selectPerson,
    required this.preview,
    required this.clips,
    required this.durationMs,
    required this.retry,
    required this.review,
  });

  final ProjectState state;
  final ShooterGrouping grouping;
  final bool byShooter;
  final TierSelection selection;
  final ValueChanged<TierSelection> setSelection;
  final ValueChanged<bool> setMode;
  final Set<String>? selectedPeople;
  final ValueChanged<String?> selectPerson;
  final AsyncValue<List<Map<String, dynamic>>>? preview;
  final List<Map<String, dynamic>> clips;
  final int durationMs;
  final VoidCallback retry, review;

  @override
  Widget build(BuildContext context) {
    final strings = shooterStrings(context);
    final c = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final groups = grouping.groups;
    final ownerByClip = {
      for (final group in groups)
        for (final id in group['candidate_ids'] as List) id: group['id'],
    };
    final candidates = byShooter
        ? state.candidates.where(
            (clip) =>
                ownerByClip.containsKey(clip['id']) &&
                (selectedPeople == null ||
                    selectedPeople!.contains(ownerByClip[clip['id']])) &&
                shooterEligible(clip),
          )
        : state.candidates;
    final inTiers = candidates.where(
      (clip) => selection.tiers.contains(candidateTier(clip)),
    );
    final names = {
      for (final group in groups) group['id']: shooterName(context, group),
    };
    final owners = {
      ...ownerByClip,
      for (final entry in grouping.assignments)
        if (entry['shooter_id'] != null)
          entry['candidate_id']: entry['shooter_id'],
    };
    final hasOwnership = grouping.data.isNotEmpty && !grouping.needsReload;
    final assignedCount = clips
        .where((clip) => owners.containsKey(clip['id']))
        .length;
    final fileCount = clips
        .map((clip) => clip['shooter_id'])
        .nonNulls
        .toSet()
        .length;
    String selectedLabels(Iterable<String> labels) =>
        labels.isEmpty ? strings.exportScopeNoSelection : labels.join(', ');
    final filters = [
      if (byShooter)
        selectedPeople == null
            ? strings.shooterAll
            : strings.exportScopeFilterValue(
                strings.shooterTitle,
                selectedLabels(
                  names.entries
                      .where((entry) => selectedPeople!.contains(entry.key))
                      .map((entry) => entry.value),
                ),
              ),
      strings.exportScopeFilterValue(
        context.bheText('档位'),
        selectedLabels([
          for (final tier in tierLabels.entries)
            if (selection.tiers.contains(tier.key)) context.bheText(tier.value),
        ]),
      ),
      selection.tags == null
          ? strings.exportScopeAnyTag
          : strings.exportScopeFilterValue(
              context.bheText('标签'),
              selectedLabels([
                for (final tag in state.players)
                  if (selection.tags!.contains(tag['id']))
                    tag['name'] as String,
              ]),
            ),
    ];
    final clipList = _ExportClipList(
      clips: clips,
      state: state,
      nameOf: (clip) {
        if (byShooter) {
          return names[clip['shooter_id']] ?? clip['player_name'] as String?;
        }
        final owner = owners[clip['id']];
        return hasOwnership && owner == null
            ? strings.shooterPending
            : names[owner];
      },
    );
    final headerShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CsRadius.md),
    );
    final colors = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.disabled)) return c.surface;
      if (states.contains(WidgetState.pressed)) {
        return Color.alphaBlend(c.orange.withValues(alpha: .24), c.surface);
      }
      if (states.contains(WidgetState.selected)) {
        return Color.alphaBlend(c.orange.withValues(alpha: .13), c.surface);
      }
      if (states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.focused)) {
        return c.surface3;
      }
      return c.surface2;
    });
    final border = WidgetStateBorderSide.resolveWith(
      (states) => BorderSide(
        color: states.contains(WidgetState.focused)
            ? c.amber
            : states.contains(WidgetState.selected)
            ? c.orange
            : states.contains(WidgetState.hovered)
            ? c.textTertiary
            : c.borderStrong,
        width: states.contains(WidgetState.focused) ? 2 : 1,
      ),
    );
    return CsCard(
      child: Theme(
        data: Theme.of(context).copyWith(
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          chipTheme: ChipTheme.of(context).copyWith(
            labelStyle: text.labelMedium,
            color: colors,
            side: border,
            checkmarkColor: c.orange,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CsRadius.md),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            labelPadding: const EdgeInsets.symmetric(horizontal: 6),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.bheText('导出范围'), style: text.titleSmall),
            const SizedBox(height: 4),
            Text(
              byShooter
                  ? strings.shooterExportHint
                  : context.bheText('先勾档位，再按标签缩小（可不选）'),
              style: text.bodySmall?.copyWith(color: c.textSecondary),
            ),
            if (grouping.root != null) ...[
              const SizedBox(height: Spacing.md),
              _ScopeChoices(
                children: [
                  ChoiceChip(
                    label: Text(strings.shooterLegacy),
                    selected: !byShooter,
                    onSelected: (_) => setMode(false),
                  ),
                  ChoiceChip(
                    key: const Key('shooter-export-scope'),
                    label: Text(strings.shooterExport),
                    selected: byShooter,
                    onSelected: (_) => setMode(true),
                  ),
                ],
              ),
              const Divider(height: 28),
            ] else
              const SizedBox(height: Spacing.md),
            if (byShooter)
              _ScopeFilterRow(
                label: strings.shooterTitle,
                children: [
                  FilterChip(
                    label: Text(strings.shooterAll),
                    selected: selectedPeople == null,
                    onSelected: (_) => selectPerson(null),
                  ),
                  for (final group in groups)
                    FilterChip(
                      key: ValueKey('export-person-${group['id']}'),
                      label: Text(names[group['id']]!),
                      selected: selectedPeople?.contains(group['id']) == true,
                      onSelected: (_) => selectPerson(group['id'] as String),
                    ),
                ],
              ),
            if (byShooter) const SizedBox(height: 12),
            _ScopeFilterRow(
              label: context.bheText('档位'),
              children: [
                for (final tier in tierLabels.keys.where(
                  (tier) => !byShooter || tier != 'excluded',
                ))
                  Tooltip(
                    message: context.bheText(tierHelp[tier]!),
                    child: FilterChip(
                      key: Key('export-tier-$tier'),
                      selected: selection.tiers.contains(tier),
                      onSelected: (_) =>
                          setSelection(selection.toggleTier(tier)),
                      label: Text(
                        '${context.bheText(tierLabels[tier]!)} ${candidates.where((clip) => candidateTier(clip) == tier).length}',
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _ScopeFilterRow(
              label: context.bheText('标签'),
              children: [
                _TagChip(
                  label: context.bheText('不限'),
                  count: inTiers.length,
                  selected: selection.tags == null,
                  onSelected: () =>
                      setSelection(TierSelection(tiers: selection.tiers)),
                ),
                for (final (index, tag) in state.players.indexed)
                  _TagChip(
                    label: tag['name'] as String,
                    count: inTiers
                        .where(
                          (clip) => candidateTagIds(clip).contains(tag['id']),
                        )
                        .length,
                    selected: selection.tags?.contains(tag['id']) == true,
                    dot: c.player(index),
                    onSelected: () =>
                        setSelection(selection.toggleTag(tag['id'] as String)),
                  ),
              ],
            ),
            const Divider(height: 28),
            if (preview?.isLoading == true)
              Text(strings.shooterLoading)
            else if (preview?.hasError == true)
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(strings.shooterReadFailed),
                  TextButton(
                    onPressed: retry,
                    child: Text(strings.shooterRetry),
                  ),
                ],
              )
            else ...[
              _ScopeSummary(
                summary: Text(
                  context.bheText(
                    '将导出 ${clips.length} 段 · ${_formatMs(durationMs)}',
                  ),
                  key: const Key('export-selection-summary'),
                  style: text.titleMedium?.copyWith(
                    color: c.orange,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                review: TextButton(
                  key: const Key('export-review-selection'),
                  onPressed: review,
                  child: Text(context.bheText('去审核页看这 ${clips.length} 段 →')),
                ),
              ),
              if (grouping.root != null) ...[
                const SizedBox(height: Spacing.sm),
                Text(
                  [strings.currentFilter, ...filters].join(' · '),
                  style: text.bodySmall?.copyWith(color: c.textSecondary),
                ),
                if (byShooter || hasOwnership) ...[
                  const SizedBox(height: Spacing.xs),
                  Text(
                    byShooter
                        ? strings.exportScopeShooterFiles(fileCount)
                        : strings.exportScopeOwners(
                            assignedCount,
                            clips.length - assignedCount,
                          ),
                    style: text.bodyMedium,
                  ),
                ],
                if (byShooter) ...[
                  if (fileCount > 0)
                    Text(
                      strings.exportScopeFilename,
                      style: text.bodySmall?.copyWith(color: c.textSecondary),
                    ),
                  const SizedBox(height: Spacing.md),
                  Text(
                    strings.shooterPreviewCount(clips.length),
                    style: text.labelLarge,
                  ),
                  const SizedBox(height: Spacing.sm),
                  clipList,
                ] else ...[
                  const SizedBox(height: Spacing.sm),
                  Theme(
                    data: Theme.of(context).copyWith(
                      listTileTheme: ListTileTheme.of(
                        context,
                      ).copyWith(shape: headerShape, tileColor: c.surface2),
                      hoverColor: c.orange.withValues(alpha: .08),
                      highlightColor: c.orange.withValues(alpha: .22),
                      focusColor: c.amber.withValues(alpha: .20),
                    ),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                      minTileHeight: 44,
                      dense: true,
                      shape: headerShape,
                      collapsedShape: headerShape,
                      childrenPadding: const EdgeInsets.only(top: Spacing.sm),
                      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                      title: Text(
                        strings.shooterPreviewCount(clips.length),
                        style: text.labelLarge,
                      ),
                      children: [clipList],
                    ),
                  ),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _ExportClipList extends StatelessWidget {
  const _ExportClipList({
    required this.clips,
    required this.state,
    required this.nameOf,
  });
  final List<Map<String, dynamic>> clips;
  final ProjectState state;
  final String? Function(Map<String, dynamic>) nameOf;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = AppColors.of(context);
    if (clips.isEmpty) {
      return Text(
        shooterStrings(context).shooterNoClips,
        style: text.bodySmall,
      );
    }
    final sources = {
      for (final v in [if (state.video != null) state.video!, ...state.videos])
        if (v['source_path'] is String)
          v['id']: (v['source_path'] as String).split(RegExp(r'[/\\]')).last,
    };
    String? sourceLabel(Map<String, dynamic> clip) {
      final videoId = clip['video_id'] as String?;
      final segment = clip['segment'] ?? state.segmentOf(videoId);
      final source = sources[videoId];
      final parts = [
        if (segment != null) context.bheText('第 $segment 段'),
        if (source?.isNotEmpty ?? false) source!,
      ];
      return parts.isEmpty
          ? null
          : shooterStrings(context).exportScopeSource(parts.join(' · '));
    }

    final singleSource = clips.every(
      (clip) =>
          clip['video_id'] == clips.first['video_id'] &&
          clip['segment'] == clips.first['segment'],
    );
    final sourceStyle = text.bodySmall?.copyWith(color: c.textSecondary);
    final list = Container(
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: BorderRadius.circular(CsRadius.md),
        border: Border.all(color: c.border),
      ),
      constraints: const BoxConstraints(maxHeight: 180),
      child: ListView.separated(
        shrinkWrap: true,
        primary: false,
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
        itemCount: clips.length,
        separatorBuilder: (_, _) => Divider(color: c.border, height: 1),
        itemBuilder: (context, index) {
          final clip = clips[index];
          final time =
              clip['event_time_ms'] ??
              clip['review_start_ms'] ??
              clip['default_start_ms'];
          final source = singleSource ? null : sourceLabel(clip);
          final name = nameOf(clip);
          return Padding(
            key: ValueKey('export-clip-${clip['id']}'),
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (time is num)
                  Text(
                    _formatMs(time.toInt()),
                    style: text.labelMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                if (name != null && name.isNotEmpty)
                  Text(name, style: text.bodyMedium),
                if (source != null) Text(source, style: sourceStyle),
              ],
            ),
          );
        },
      ),
    );
    final sharedSource = singleSource ? sourceLabel(clips.first) : null;
    if (sharedSource == null) return list;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(sharedSource, style: sourceStyle),
        const SizedBox(height: Spacing.xs),
        list,
      ],
    );
  }
}

class _ScopeSummary extends StatelessWidget {
  const _ScopeSummary({required this.summary, required this.review});
  final Widget summary, review;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 420) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [summary, const SizedBox(height: 4), review],
        );
      }
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Row(
          children: [
            Flexible(flex: 3, child: summary),
            const SizedBox(width: 12),
            Flexible(flex: 2, child: review),
          ],
        ),
      );
    },
  );
}

class _ScopeChoices extends StatelessWidget {
  const _ScopeChoices({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final chip in children)
        Focus(
          key: chip.key == null ? null : ValueKey(chip.key),
          canRequestFocus: false,
          includeSemantics: false,
          onFocusChange: (focused) {
            // After wheel scrolling, the next chip may be off either edge,
            // independently of the direction of keyboard traversal.
            if (focused) {
              final target = FocusManager.instance.primaryFocus?.context
                  ?.findRenderObject();
              target?.showOnScreen(
                rect: target.paintBounds.inflate(Spacing.xs),
              );
            }
          },
          child: chip,
        ),
    ],
  );
}

class _ScopeFilterRow extends StatelessWidget {
  const _ScopeFilterRow({required this.label, required this.children});
  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final caption = Text(
      label,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: AppColors.of(context).textSecondary,
      ),
    );
    final choices = _ScopeChoices(children: children);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 380) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [caption, const SizedBox(height: 6), choices],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 82,
              child: Padding(
                padding: const EdgeInsets.only(top: 8, right: 6),
                child: caption,
              ),
            ),
            Expanded(child: choices),
          ],
        );
      },
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onSelected,
    this.dot,
  });
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onSelected;
  final Color? dot;

  @override
  Widget build(BuildContext context) => FilterChip(
    selected: selected,
    onSelected: count == 0 && !selected ? null : (_) => onSelected(),
    avatar: dot == null ? null : Icon(Icons.circle, size: 8, color: dot),
    label: Wrap(
      spacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(label),
        Text('$count', style: Theme.of(context).textTheme.labelSmall),
      ],
    ),
  );
}
