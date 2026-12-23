part of '../../mobile_ui.dart';

class _ExportView extends StatefulWidget {
  const _ExportView({
    super.key,
    required this.state,
    required this.allowanceBuilder,
    required this.goalsOnly,
    required this.onBackToReview,
  });
  final MobileAppState state;
  final WidgetBuilder? allowanceBuilder;
  final bool goalsOnly;
  final VoidCallback onBackToReview;

  @override
  State<_ExportView> createState() => _ExportViewState();
}

class _ExportViewState extends State<_ExportView> {
  ExportScope scope = const ExportScope.anyTag(tiers: {MobileTier.goal});
  MobileOutputMode outputMode = MobileOutputMode.merged;
  late final _preferences = SharedPreferences.getInstance();

  static const _modeKey = 'bhe.export.mode';
  String get _tiersKey =>
      widget.goalsOnly ? 'bhe.export-goals.tiers' : 'bhe.export.tiers';

  @override
  void initState() {
    super.initState();
    unawaited(_restoreSettings());
  }

  Future<void> _restoreSettings() async {
    final preferences = await _preferences;
    if (!mounted) return;
    final tiers = preferences.getStringList(_tiersKey);
    final mode = preferences.getString(_modeKey);
    if (tiers == null && mode == null) return;
    setState(() {
      if (tiers != null) {
        scope = scope.withTiers(tiers.map(MobileTier.values.byName).toSet());
      }
      if (mode != null) outputMode = MobileOutputMode.values.byName(mode);
    });
  }

  ExportFraming _framing = ExportFraming.original;
  VideoInfo? _probedVideo;
  Future<bool?>? _hdrProbe;

  MobileAppState get state => widget.state;

  bool get _sourceAlreadyPortrait {
    final video = state.project.video;
    return video != null &&
        video.width > 0 &&
        video.height > 0 &&
        video.width * 16 <= video.height * 9;
  }

  ExportFraming get framing =>
      _sourceAlreadyPortrait ? ExportFraming.original : _framing;

  void _selectFraming(ExportFraming value) {
    final video = state.project.video;
    if (value == ExportFraming.portrait916 && !identical(video, _probedVideo)) {
      _probedVideo = video;
      _hdrProbe = video == null || video.isHdr != null
          ? null
          : readProjectVideoMetadata(video.path).then((data) => data.isHdr);
    }
    setState(() => _framing = value);
  }

  bool _openingTask = false;
  bool _reminding = false;

  Future<void> _startExport(MobileExportRequest request) async {
    if (_reminding) return;
    final untagged = _untaggedReminderCount(
      state,
      request.scope,
      request.mode,
      request.candidates,
    );
    if (untagged > 0) {
      _reminding = true;
      final choice = await _showUntaggedReminder(context, untagged);
      _reminding = false;
      if (!mounted) return;
      if (choice == _UntaggedChoice.backToReview) {
        widget.onBackToReview();
        return;
      }
      if (choice != _UntaggedChoice.exportAnyway) return;
    }
    unawaited(state.runExportRequest(request));
    if (state.exportInProgress) await _openTask();
  }

  Future<void> _openTask() async {
    if (_openingTask || !mounted || ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    _openingTask = true;
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => _ExportTaskPage(state: state)),
      );
    } finally {
      if (mounted) setState(() => _openingTask = false);
    }
  }

  Future<void> _chooseScope() async {
    final updated = await showModalBottomSheet<ExportScope>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ExportScopeSheet(
        project: state.project,
        initial: scope,
        mode: outputMode,
        likelyMissIds: state.likelyMissCandidateIds,
      ),
    );
    if (!mounted || updated == null) return;
    final tiersChanged =
        scope.tiers.length != updated.tiers.length ||
        !scope.tiers.containsAll(updated.tiers);
    setState(() => scope = updated);
    if (tiersChanged) {
      await (await _preferences).setStringList(
        _tiersKey,
        updated.tiers.map((tier) => tier.name).toList(),
      );
    }
  }

  Future<void> _chooseOutputMode() async {
    final l10n = _exportL10n(context);
    var selected = outputMode;
    final updated = await showModalBottomSheet<MobileOutputMode>(
      context: context,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(
        builder: (context, change) => _SheetFrame(
          title: context.bheText('输出方式'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final mode in MobileOutputMode.values)
                _ChoiceRow(
                  title: _exportModeLabel(_exportL10n(context), mode),
                  subtitle: switch (mode) {
                    MobileOutputMode.clips => l10n.mobileExportClipsDetail,
                    MobileOutputMode.merged => l10n.mobileExportMergedDetail,
                    MobileOutputMode.labels => l10n.mobileExportLabelsDetail,
                  },
                  selected: selected == mode,
                  onTap: () => change(() => selected = mode),
                ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pop(context, selected),
                child: Text(context.bheText('完成')),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || updated == null || updated == outputMode) return;
    setState(() => outputMode = updated);
    await (await _preferences).setString(_modeKey, updated.name);
  }

  @override
  Widget build(BuildContext context) {
    if (ModalRoute.isCurrentOf(context) == true &&
        state.exportResult != null &&
        !state.exportResultSeen &&
        !_openingTask) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (state.exportResult != null && !state.exportResultSeen) {
          unawaited(_openTask());
        }
      });
    }

    final l10n = _exportL10n(context);
    final candidates = state.project.candidates;
    final stats = candidates.isEmpty
        ? null
        : computeGameStats(
            candidates,
            state.project.players,
            videoDurationMs: state.project.video?.durationMs ?? 0,
          );
    final selected = scope.select(candidates, outputMode);
    final tagSummary = scope.active
        ? [
            for (final player in scope.players) _exportLabel(context, player),
            if (scope.includeUntagged) _exportLabel(context, null),
          ].join(' · ')
        : l10n.mobileAllTags;
    final selectedIds = selected.map((clip) => clip.id).toSet();
    final omittedCount = candidates
        .where((clip) => !clip.isNonShot && !selectedIds.contains(clip.id))
        .length;
    final nonShotCount = candidates.where((clip) => clip.isNonShot).length;
    final exportScopeDetails = [
      if (omittedCount > 0) l10n.mobileExportOmittedClips(omittedCount),
      if (nonShotCount > 0) l10n.mobileExportNonShotExcluded,
    ].join(' · ');
    final blocked = state.exportStartBlockReason != null;
    final running = state.exportInProgress;
    final duration = selected.fold<int>(
      0,
      (sum, clip) => sum + clip.duration.inMilliseconds,
    );
    final outputCount = switch (outputMode) {
      MobileOutputMode.clips => selected.length,
      MobileOutputMode.merged => selected.isEmpty ? 0 : 1,
      MobileOutputMode.labels => labelExportGroups(
        selected,
        scope: scope,
      ).length,
    };
    final plan = framing == ExportFraming.portrait916
        ? context.bheText('将导出 $outputCount 个竖屏视频')
        : outputMode == MobileOutputMode.clips
        ? l10n.mobileExportClipPlan(selected.length)
        : context.bheText('将导出 $outputCount 个视频 · 共 ${selected.length} 段');
    return _ExportLayout(
      body: ListView(
        key: const ValueKey('export-settings'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: [
          if (state.hasUncertainExport)
            _UncertainExportNotice(state: state, forExport: true),
          if (state.hasUncertainAnalysis) ...[
            _UncertainAnalysisNotice(state: state),
            const _InlineNotice(message: '上次分析还没完全停下，请先确认停止后再导出。'),
          ],
          if (state.exportStartBlockReason case final reason?
              when !running &&
                  !state.hasUncertainExport &&
                  !state.hasUncertainAnalysis)
            _InlineNotice(message: reason),
          if (state.videoSourceFailure != null || state.relinkingVideo)
            VideoSourceNotice(state: state),
          if (stats != null) ...[
            _ExportStatsEntryCard(
              key: const ValueKey('export-stats'),
              stats: stats,
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => _ExportStatsPage(state: state),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _ExportSettingsRow(
                  key: const ValueKey('export-scope'),
                  title: l10n.mobileWhatToExport,
                  subtitle: [
                    for (final tier in MobileTier.values)
                      if (scope.tiers.contains(tier))
                        context.bheText(tier.label),
                    if (state.project.players.isNotEmpty || scope.active)
                      tagSummary,
                  ].join(' · '),
                  detail: exportScopeDetails.isEmpty
                      ? null
                      : exportScopeDetails,
                  onTap: blocked ? null : _chooseScope,
                ),
                const Divider(height: 1),
                _ExportSettingsRow(
                  key: const ValueKey('export-mode'),
                  title: context.bheText('输出方式'),
                  subtitle: _exportModeLabel(l10n, outputMode),
                  detail: switch (outputMode) {
                    MobileOutputMode.clips => l10n.mobileExportClipsDetail,
                    MobileOutputMode.merged => l10n.mobileExportMergedDetail,
                    MobileOutputMode.labels => l10n.mobileExportLabelsDetail,
                  },
                  onTap: blocked ? null : _chooseOutputMode,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                context.bheText('画面'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              TextButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (context) => _ExportFramingGuide(
                    isHdr: state.project.video?.isHdr,
                    hdrProbe: identical(state.project.video, _probedVideo)
                        ? _hdrProbe
                        : null,
                  ),
                ),
                child: Text(l10n.mobileCropGuide, textAlign: TextAlign.end),
              ),
            ],
          ),
          LayoutBuilder(
            builder: (context, limits) {
              final tiles = [
                for (final value in ExportFraming.values)
                  _ExportFramingCard(
                    key: ValueKey('export-framing-${value.name}'),
                    value: value,
                    selected: framing == value,
                    coverPath: state.coverPaths[state.project.id],
                    subtitle: switch (value) {
                      ExportFraming.original =>
                        l10n.mobileExportOriginalShortDesc,
                      ExportFraming.portrait916 when _sourceAlreadyPortrait =>
                        _sourceAlreadyPortraitHint(context),
                      ExportFraming.portrait916 =>
                        l10n.mobileExportPortraitShortDesc,
                    },
                    onTap:
                        blocked ||
                            (value == ExportFraming.portrait916 &&
                                _sourceAlreadyPortrait)
                        ? null
                        : () => _selectFraming(value),
                  ),
              ];
              final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
              return limits.maxWidth >= 325 * math.max(1, textScale)
                  ? IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: tiles.first),
                          const SizedBox(width: 8),
                          Expanded(child: tiles.last),
                        ],
                      ),
                    )
                  : Column(
                      children: [
                        tiles.first,
                        const SizedBox(height: 8),
                        tiles.last,
                      ],
                    );
            },
          ),
          if (framing == ExportFraming.portrait916)
            _ExportPortraitDesktopTip(
              isHdr: state.project.video?.isHdr,
              hdrProbe: identical(state.project.video, _probedVideo)
                  ? _hdrProbe
                  : null,
            ),
          const SizedBox(height: 12),
          _ExportSettingsRow(
            key: const ValueKey('export-history'),
            title: context.bheText('导出历史'),
            inset: 0,
            onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => _ExportHistoryPage(state: state),
              ),
            ),
          ),
        ],
      ),
      actions: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.allowanceBuilder case final builder?) ...[
            Builder(builder: builder),
            const SizedBox(height: 8),
          ],
          Text(
            running
                ? '${context.bheText('导出中')} · ${(state.progress * 100).clamp(0, 100).round()}%'
                : selected.isEmpty
                ? context.bheText('没有可导出的片段')
                : '$plan · ${l10n.mobileClipsTotal(_formatMs(duration))}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: running
                ? _openTask
                : blocked || outputCount == 0
                ? null
                : () => unawaited(
                    _startExport(
                      MobileExportRequest(
                        scope: scope,
                        mode: outputMode,
                        framing: framing,
                        candidates: selected,
                      ),
                    ),
                  ),
            child: Text(
              running ? l10n.mobileViewProgress : context.bheText('开始导出'),
            ),
          ),
        ],
      ),
    );
  }
}

BheLocalizations _exportL10n(BuildContext context) =>
    BheLocalizations.of(context);

String _exportModeLabel(BheLocalizations l10n, MobileOutputMode mode) =>
    switch (mode) {
      MobileOutputMode.clips => l10n.mobileOnePerClip,
      MobileOutputMode.merged => l10n.mobileOneMerged,
      MobileOutputMode.labels => l10n.mobileOnePerTag,
    };

class _ExportLayout extends StatelessWidget {
  const _ExportLayout({required this.body, this.actions});
  final Widget body;
  final Widget? actions;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 950),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (actions == null) return body;
          final panel = Material(
            color: Theme.of(context).brightness == Brightness.dark
                ? BhePalette.surface
                : Theme.of(context).colorScheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: actions,
            ),
          );
          if (constraints.maxWidth >= 650 && constraints.maxHeight < 500) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: body),
                SizedBox(
                  width: (constraints.maxWidth * .35)
                      .clamp(250, 325)
                      .toDouble(),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Flexible(child: SingleChildScrollView(child: panel)),
                    ],
                  ),
                ),
              ],
            );
          }
          return Column(
            children: [
              Expanded(child: body),
              panel,
            ],
          );
        },
      ),
    ),
  );
}

class _ExportSettingsRow extends StatelessWidget {
  const _ExportSettingsRow({
    super.key,
    required this.title,
    this.inset = 16,
    this.subtitle,
    this.detail,
    required this.onTap,
  });
  final double inset;
  final String title;
  final String? subtitle;
  final String? detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: EdgeInsets.symmetric(horizontal: inset),
      title: Text(
        title,
        style: subtitle == null ? null : theme.textTheme.bodySmall,
      ),
      subtitle: subtitle == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(subtitle!, style: theme.textTheme.titleMedium),
                if (detail != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      detail!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
      trailing: const Icon(LucideIcons.chevronRight, size: 18),
      enabled: onTap != null,
      onTap: onTap,
    );
  }
}

class _ExportFramingCard extends StatelessWidget {
  const _ExportFramingCard({
    super.key,
    required this.value,
    required this.selected,
    required this.subtitle,
    required this.coverPath,
    required this.onTap,
  });

  final ExportFraming value;
  final bool selected;
  final String subtitle;
  final String? coverPath;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final disabledColor = onTap == null ? theme.disabledColor : null;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected
              ? theme.colorScheme.primary
              : theme.colorScheme.outlineVariant,
        ),
      ),
      child: Semantics(
        selected: selected,
        enabled: onTap != null,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExcludeSemantics(
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Builder(
                    builder: (_) {
                      final hasCover =
                          coverPath != null && File(coverPath!).existsSync();
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          if (hasCover)
                            Image.file(
                              File(coverPath!),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const SizedBox.shrink(),
                            )
                          else
                            CustomPaint(
                              painter: _PortraitFramingDiagram(
                                cropped: value == ExportFraming.portrait916,
                              ),
                            ),
                          if (hasCover && value == ExportFraming.portrait916)
                            Row(
                              children: [
                                Expanded(
                                  child: ColoredBox(
                                    color: Colors.black.withValues(alpha: .46),
                                  ),
                                ),
                                AspectRatio(
                                  aspectRatio: 9 / 16,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: BhePalette.orange,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: ColoredBox(
                                    color: Colors.black.withValues(alpha: .46),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          selected
                              ? LucideIcons.circleCheck
                              : LucideIcons.circle,
                          size: 16,
                          color: selected
                              ? theme.colorScheme.primary
                              : BhePalette.textTertiary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            context.bheText(
                              value == ExportFraming.portrait916
                                  ? '竖屏 9:16'
                                  : _framingLabel(value),
                            ),
                            semanticsLabel: context.bheText(
                              _framingLabel(value),
                            ),
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: disabledColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: disabledColor,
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

class _ExportScopeSheet extends StatefulWidget {
  const _ExportScopeSheet({
    required this.project,
    required this.initial,
    required this.mode,
    required this.likelyMissIds,
  });
  final ProjectSnapshot project;
  final ExportScope initial;
  final MobileOutputMode mode;
  final Set<String> likelyMissIds;

  @override
  State<_ExportScopeSheet> createState() => _ExportScopeSheetState();
}

class _ExportScopeSheetState extends State<_ExportScopeSheet> {
  late ExportScope scope = widget.initial;

  @override
  Widget build(BuildContext context) {
    final l10n = _exportL10n(context);
    final allCandidates = widget.project.candidates;
    final candidates = allCandidates.where((clip) => !clip.isNonShot).toList();
    final nonShotCount = allCandidates.length - candidates.length;
    final counts = {for (final tier in MobileTier.values) tier: 0};
    final labelCounts = {for (final label in widget.project.players) label: 0};
    var inTiers = 0;
    var untagged = 0;
    for (final clip in candidates) {
      final tier = mobileTier(clip);
      counts[tier] = counts[tier]! + 1;
      if (!scope.tiers.contains(tier)) continue;
      inTiers++;
      final labels = exportLabels(clip);
      if (labels.isEmpty) untagged++;
      for (final label in labels) {
        labelCounts.update(label, (value) => value + 1, ifAbsent: () => 1);
      }
    }
    final perTag = widget.mode == MobileOutputMode.labels;
    final selected = scope.select(candidates, widget.mode);
    final selectedIds = selected.map((clip) => clip.id).toSet();
    final omitted = {for (final tier in MobileTier.values) tier: 0};
    for (final clip in candidates) {
      if (!selectedIds.contains(clip.id)) {
        final tier = mobileTier(clip);
        omitted[tier] = omitted[tier]! + 1;
      }
    }
    final folded = selected
        .where((clip) => isFoldedCandidate(clip, widget.likelyMissIds))
        .length;
    final details = [
      if (omitted.values.any((count) => count > 0))
        '${context.bheText('不导出')}  ${[for (final entry in omitted.entries)
          if (entry.value > 0) context.bheText('${entry.key.label} ${entry.value}')].join(' · ')}',
      if (nonShotCount > 0) l10n.mobileExportNonShotExcluded,
      if (folded > 0) context.bheText('其中可能没进 $folded 段'),
      if (perTag && untagged > 0) context.bheText('没标签的 $untagged 段不导出'),
    ];
    return _SheetFrame(
      title: l10n.mobileWhatToExport,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.bheText('档位')),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final tier in MobileTier.values)
                Builder(
                  builder: (context) {
                    final theme = Theme.of(context);
                    final dark = theme.brightness == Brightness.dark;
                    final selected = scope.tiers.contains(tier);
                    final accent = theme.colorScheme.primary;
                    return FilterChip(
                      key: ValueKey('export-tier-${tier.name}'),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: dark
                          ? BhePalette.surface2
                          : const Color(0xFFF4F5F7),
                      selectedColor: accent.withValues(
                        alpha: dark ? 0.16 : 0.10,
                      ),
                      side: BorderSide(
                        color: selected
                            ? accent
                            : (dark
                                      ? BhePalette.borderStrong
                                      : const Color(0xFFD9DCE2))
                                  .withValues(alpha: dark ? 0.68 : 0.75),
                        width: 1.0,
                      ),
                      labelStyle: theme.textTheme.labelMedium?.copyWith(
                        color: selected
                            ? accent
                            : (dark
                                  ? BhePalette.text
                                  : const Color(0xFF15171C)),
                        fontWeight: FontWeight.w500,
                      ),
                      label: Text(
                        '${context.bheText(tier.label)} ${counts[tier]}',
                      ),
                      selected: selected,
                      onSelected: (on) => setState(() {
                        final next = {...scope.tiers};
                        on ? next.add(tier) : next.remove(tier);
                        scope = scope.withTiers(next);
                      }),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(context.bheText('标签')),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _ScopeChoiceChip(
                label: l10n.mobileAllTags,
                count: perTag ? inTiers - untagged : inTiers,
                selected: !scope.active,
                onSelected: (_) => setState(
                  () => scope = ExportScope.anyTag(tiers: scope.tiers),
                ),
              ),
              for (final entry in labelCounts.entries)
                _PlayerChoiceChip(
                  player: entry.key,
                  count: entry.value,
                  selected: scope.active && scope.players.contains(entry.key),
                  onSelected: (on) => setState(() {
                    final labels = {...scope.players};
                    on ? labels.add(entry.key) : labels.remove(entry.key);
                    scope = ExportScope.only(
                      labels,
                      includeUntagged: scope.active && scope.includeUntagged,
                      tiers: scope.tiers,
                    ).normalized;
                  }),
                ),
              if (!perTag &&
                  (untagged > 0 || scope.active && scope.includeUntagged))
                _ScopeChoiceChip(
                  label: context.bheText('未标记'),
                  count: untagged,
                  selected: scope.active && scope.includeUntagged,
                  onSelected: (on) => setState(() {
                    scope = ExportScope.only(
                      scope.players,
                      includeUntagged: on,
                      tiers: scope.tiers,
                    ).normalized;
                  }),
                ),
            ],
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              details.join('\n'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.pop(context, scope),
            child: Text(context.bheText('完成')),
          ),
        ],
      ),
    );
  }
}

class _ExportStatsEntryCard extends StatelessWidget {
  const _ExportStatsEntryCard({
    super.key,
    required this.stats,
    required this.onTap,
  });
  final GameStats stats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = _exportL10n(context);
    final theme = Theme.of(context);
    final rate = stats.overallHitRate;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    LucideIcons.chartColumn,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.statsTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.mobileStatsEntryAction,
                            maxLines: 1,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Icon(
                            LucideIcons.chevronRight,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _ExportStatValue(
                      label: l10n.statsTotalPoints,
                      value: '${stats.totalPoints}',
                      inlineSuffix: l10n.statsPointsUnit,
                    ),
                  ),
                  Expanded(
                    child: _ExportStatValue(
                      label: l10n.statsOverallHitRate,
                      value: rate == null
                          ? '—'
                          : '${(rate * 100).toStringAsFixed(1)}%',
                      subtitle: '${stats.madeCount}/${stats.attemptCount}',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExportStatValue extends StatelessWidget {
  const _ExportStatValue({
    required this.label,
    required this.value,
    this.inlineSuffix,
    this.subtitle,
  });
  final String label, value;
  final String? inlineSuffix, subtitle;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.bodySmall),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (inlineSuffix != null) ...[
                const SizedBox(width: 4),
                Text(inlineSuffix!, style: theme.textTheme.bodySmall),
              ],
            ],
          ),
        ),
        if (subtitle != null) Text(subtitle!, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _ExportStatsPage extends StatelessWidget {
  const _ExportStatsPage({required this.state});
  final MobileAppState state;

  Rect? _shareOrigin(BuildContext buttonContext) {
    final renderObject = buttonContext.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    final size = renderObject.size;
    if (size.width <= 0 || size.height <= 0) return null;
    return renderObject.localToGlobal(Offset.zero) & size;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _exportL10n(context);
    final locale = Localizations.localeOf(context);
    final english = BheLocale.isEnglish(locale) || BheLocale.isJapanese(locale);
    final theme = Theme.of(context);
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final project = state.project;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.statsTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (project.name.trim().isNotEmpty)
                  Text(
                    project.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: Builder(
                  builder: (buttonContext) => OutlinedButton.icon(
                    key: const ValueKey('stats-share-csv'),
                    onPressed: state.sharingStatsCsv
                        ? null
                        : () async {
                            final error = await state.shareGameStatsCsv(
                              english: english,
                              origin: _shareOrigin(buttonContext),
                            );
                            if (error != null && context.mounted) {
                              showBheToast(
                                context,
                                l10n.mobileStatsCsvShareFailed(error),
                              );
                            }
                          },
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    icon: state.sharingStatsCsv
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.arrowUpRight, size: 15),
                    label: Text(
                      l10n.mobileStatsShareCsv,
                      maxLines: 1,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: _ExportLayout(
              body: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  _GameStatsBody(
                    stats: computeGameStats(
                      project.candidates,
                      project.players,
                      videoDurationMs: project.video?.durationMs ?? 0,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
