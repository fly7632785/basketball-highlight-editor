import '../shooters/shooter_controls.dart';
import '../../providers/shooter_grouping.dart';
import '../review/review_filter_help.dart';
import '../review/tier_selection.dart';
import 'dart:io';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bhe_l10n/bhe_l10n.dart';

import '../../components/cs_banner.dart';
import '../../components/cs_button.dart';
import '../../components/cs_card.dart';
import '../../components/cs_empty_state.dart';
import '../../components/cs_progress_track.dart';
import '../../components/onboarding_guide.dart';
import '../../components/recover_save_window_button.dart';
import '../../providers/onboarding_provider.dart';
import '../../core/app_log.dart';
import '../../providers/notice_provider.dart';
import '../../providers/project_state.dart';
import '../../providers/playback_coordinator.dart';
import '../../providers/export_output_picker.dart';
import '../../theme/app_colors.dart';
import '../../theme/tokens.dart';
import 'game_stats.dart';
import 'open_export_directory.dart';

@visibleForTesting
final exportDialogLogProvider = Provider<void Function(String, String, String)>(
  (ref) => appLog,
);

/// Export 屏:汇总当前保留片段 + 合并/分别导出 CTA + 历史。
///
/// 数据来自 [projectProvider];导出走 `ProjectNotifier.export(mode:)`,
/// 返回审核用 `context.go('/review')`。
class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  bool _showFastRisk = true;
  bool _choosingOutput = false;
  final _guideModeKey = GlobalKey();
  final _guideTagModeKey = GlobalKey();
  final _guideStartKey = GlobalKey();
  String _mode = 'merge';
  String _effect = 'none';
  String _framing = 'original';

  static const _effectKey = 'export_goal_effect';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      final saved = prefs.getString(_effectKey);
      if (mounted &&
          saved != null &&
          saved != _effect &&
          _kEffects.contains(saved)) {
        setState(() => _effect = saved);
      }
    });
  }

  void _setEffect(String value) {
    appLog('info', 'export', '选择效果 $value');
    setState(() => _effect = value);
    SharedPreferences.getInstance().then(
      (prefs) => prefs.setString(_effectKey, value),
    );
  }

  void _setSelection(TierSelection value) {
    ref.read(exportSelectionProvider.notifier).state = value;
    appLogThrottled(
      'export-selection',
      'info',
      'export',
      '导出筛选变化 档位=${value.tiers.join(',')} 标签数=${value.tags?.length ?? 0} 不限=${value.tags == null}',
    );
  }

  void _selectMode(String mode) {
    if (_mode != mode) appLog('info', 'export', '选择输出方式 $mode');
    setState(() => _mode = mode);
  }

  Future<void> _confirmUncertainExport(ProjectNotifier notifier) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.bheText('允许再次导出？')),
        content: Text(context.bheText('请先检查导出任务和已生成的文件。上一次导出可能仍在运行或已经完成。')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.bheText('取消')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(context.bheText('已检查，允许再次导出')),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) notifier.confirmUncertainExportChecked();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(projectProvider);
    final selection = ref.watch(exportSelectionProvider);
    final notifier = ref.read(projectProvider.notifier);
    final theme = Theme.of(context);
    final c = AppColors.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);

    // 标签全删了以后，「按标签导出」的卡片不再显示，回到合并导出。
    final mode = state.players.isEmpty && _mode == 'merge_by_player'
        ? 'merge'
        : _mode;
    final grouping = ref.watch(shooterGroupingProvider);
    final scope = ref.watch(shooterExportScopeProvider);
    final byShooter = scope.active && grouping.root != null;
    final strings = shooterStrings(context);
    final preview = byShooter ? ref.watch(shooterPreviewProvider(scope.id)) : null;
    final includedCandidates = byShooter
        ? preview?.asData?.value ?? <Map<String, dynamic>>[]
        : selection.apply(state.candidates);
    final includedCount = includedCandidates.length;
    final durationMs = includedCandidates.fold<int>(
      0,
      (total, item) => _effectDuration(total, item, _effect),
    );
    final exportRunning = state.exportRunning;
    final hasPartialExport = state.exportHistory.any(
      (item) => ((item['metadata'] as Map?)?['remaining'] as int? ?? 0) > 0,
    );
    final activeRecovery = state.exportHistory.any(
      (item) =>
          (item['metadata'] as Map?)?['task_id'] == state.exportJob?['id'] &&
          (item['metadata'] as Map?)?['task_id'] != null,
    );
    final exportRecoverable =
        state.exportJob?['recoverable'] == true &&
        !exportRunning &&
        !activeRecovery;
    final busy =
        _choosingOutput ||
        grouping.running ||
        state.busy ||
        exportRunning ||
        state.analysisRunning ||
        state.hydrating;

    final modes = [
      _ExportChoice(
        'merge',
        l10n?.exportMergeTitle ?? '合并成一个视频',
        context.bheText('拼成一个 MP4，适合直接分享'),
        details: l10n?.exportMergeDescription ?? '按时间顺序拼接为一个 MP4，适合直接分享。',
      ),
      _ExportChoice(
        'separate',
        l10n?.exportSeparateTitle ?? '每个片段单独导出',
        context.bheText('每段一个文件，适合二次剪辑'),
        details: l10n?.exportSeparateDescription ?? '每段一个文件，放进同一个文件夹，适合二次剪辑。',
      ),
      if (state.players.isNotEmpty)
        _ExportChoice(
          'merge_by_player',
          context.bheText('每个标签各合成一个视频'),
          context.bheText('每个标签一个 MP4'),
          details: context.bheText('只导出选中的标签，每个标签一个 MP4，文件名就是标签名，放进同一个文件夹。'),
        ),
    ];
    final replayNotice = _framing == 'portrait_916' && _effect == 'replay'
        ? context.bheText('竖屏下回放沿用跟球画面，不再单独放大篮筐。')
        : null;
    final codec = l10n?.outputCodec ?? '输出编码';
    final processing = l10n?.processingValue ?? '硬件编码优先，软件回退';

    final settings = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 32,
                    child: Text(
                      l10n?.exportHighlights ?? '导出集锦',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: Spacing.xs),
                  SizedBox(
                    height: 22,
                    child: Text(
                      context.bheText('勾选档位和标签决定导哪些；想细调，就去审核页看着视频改。'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            CsButton(
              label: Text(l10n?.text('返回审核') ?? '返回审核'),
              icon: LucideIcons.arrowLeft,
              variant: CsButtonVariant.ghost,
              size: CsButtonSize.sm,
              onPressed: () => context.go('/review'),
            ),
          ],
        ),
        const SizedBox(height: Spacing.lg),
        _ExportSection(
          title: context.bheText('导出范围'),
          hint: byShooter ? strings.shooterExportHint : context.bheText('先勾档位，再按标签缩小（可不选）'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (grouping.root != null)
                Wrap(spacing: 8, children: [
                  ChoiceChip(
                    label: Text(strings.shooterLegacy),
                    selected: !byShooter,
                    onSelected: (_) => ref.read(shooterExportScopeProvider.notifier).state = (active:false, id:scope.id),
                  ),
                  ChoiceChip(
                    key: const Key('shooter-export-scope'),
                    label: Text(strings.shooterExport),
                    selected: byShooter,
                    onSelected: (_) => ref.read(shooterExportScopeProvider.notifier).state = (active:true, id:scope.id),
                  ),
                ]),
              if (byShooter)
                _ShooterPreview(
                  grouping: grouping,
                  preview: preview!,
                  selectedId: scope.id,
                  select: (id) => ref.read(shooterExportScopeProvider.notifier).state = (active:true, id:id),
                  retry: () => ref.invalidate(shooterPreviewProvider(scope.id)),
                )
              else ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(context.bheText('档位')),
                    for (final tier in tierLabels.keys)
                      Tooltip(message: context.bheText(tierHelp[tier]!), child: FilterChip(
                        key: Key('export-tier-$tier'),
                        selected: selection.tiers.contains(tier),
                        selectedColor: c.orange.withValues(alpha: .1),
                        side: BorderSide(
                          color: selection.tiers.contains(tier)
                              ? c.orange
                              : c.borderStrong,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        onSelected: (_) =>
                            _setSelection(selection.toggleTier(tier)),
                        label: Text(
                          '${context.bheText(tierLabels[tier]!)} ${state.candidates.where((c) => candidateTier(c) == tier).length}',
                          style: theme.textTheme.labelMedium,
                        ),
                      )),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(context.bheText('标签')),
                    _ScopeChip(
                      label: context.bheText('不限'),
                      count: state.candidates
                          .where(
                            (c) => selection.tiers.contains(candidateTier(c)),
                          )
                          .length,
                      selected: selection.tags == null,
                      onSelected: (_) =>
                          _setSelection(TierSelection(tiers: selection.tiers)),
                    ),
                    for (final (index, player) in state.players.indexed)
                      _ScopeChip(
                        label: player['name']?.toString() ?? '',
                        count: state.candidates
                            .where(
                              (c) =>
                                  selection.tiers.contains(candidateTier(c)) &&
                                  candidateTagIds(
                                    c,
                                  ).contains(player['id'].toString()),
                            )
                            .length,
                        selected:
                            selection.tags?.contains(player['id'].toString()) ??
                            false,
                        dot: c.player(index),
                        onSelected: (_) => _setSelection(
                          selection.toggleTag(player['id'].toString()),
                        ),
                      ),
                  ],
                ),
                const Divider(height: 24),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        context.bheText(
                          '将导出 $includedCount 段 · ${_formatMs(durationMs)}',
                        ),
                        key: const Key('export-selection-summary'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: c.orange,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: Spacing.sm),
                    Flexible(
                      child: TextButton(
                        key: const Key('export-review-selection'),
                        onPressed: () {
                          ref
                              .read(exportReviewProvider.notifier)
                              .state = TierSelection(
                            tiers: selection.tiers,
                            tags: selection.tags,
                          );
                          context.go('/review');
                        },
                        child: Text(
                          context.bheText('去审核页看这 $includedCount 段 →'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Spacing.md),
        Row(
          children: [
            Expanded(
              child: KeyedSubtree(
                key: _guideModeKey,
                child: KeyedSubtree(
                  key: state.players.isNotEmpty ? _guideTagModeKey : null,
                  child: _ExportSetting(
                    id: 'mode',
                    title: l10n?.exportOutputMode ?? '输出方式',
                    icon: LucideIcons.columns2,
                    choices: byShooter
                        ? [_ExportChoice('shooter', strings.shooterExport, strings.shooterExportHint)]
                        : modes,
                    value: byShooter ? 'shooter' : mode,
                    onSelected: byShooter ? null : _selectMode,
                  ),
                ),
              ),
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: _ExportSetting(
                id: 'framing',
                title: context.bheText('画面'),
                icon: LucideIcons.smartphone,
                choices: [
                  _ExportChoice(
                    'original',
                    context.bheText('原比例'),
                    context.bheText('保持原视频画面'),
                  ),
                  _ExportChoice(
                    'portrait_916',
                    context.bheText('竖屏 9:16（跟球）'),
                    context.bheText('裁成竖屏，镜头跟着球走'),
                  ),
                ],
                value: _framing,
                onSelected: busy
                    ? null
                    : (value) => setState(() => _framing = value),
                selectedNotice: replayNotice,
              ),
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: _ExportSetting(
                id: 'effect',
                title: context.bheText('进球效果'),
                icon: LucideIcons.sparkles,
                choices: _effectOptions(context),
                value: _effect,
                onSelected: busy ? null : _setEffect,
                hint: context.bheText('画面和进球效果可以任意搭配'),
                selectedNotice: replayNotice,
                alignEnd: true,
              ),
            ),
          ],
        ),
        if (state.analysisRunning) ...[
          const SizedBox(height: Spacing.sm),
          CsBanner(
            tone: NoticeSeverity.warning,
            text: l10n?.analysisStillRunning ?? '视频仍在分析，分析完成后才能导出新的候选结果。',
          ),
        ],
        if (state.analysisMode == 'fast' && _showFastRisk) ...[
          const SizedBox(height: Spacing.sm),
          CsBanner(
            key: const Key('fast-analysis-export-risk'),
            tone: NoticeSeverity.warning,
            text:
                l10n?.fastAnalysisRisk ??
                '当前结果来自快速分析，可能漏检；如需更完整结果，建议先用标准模式重新分析。',
            action: IconButton(
              tooltip: l10n?.dismissHint ?? '关闭提示',
              onPressed: () => setState(() => _showFastRisk = false),
              icon: const Icon(Icons.close, size: 16),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
        if (exportRecoverable) ...[
          const SizedBox(height: Spacing.sm),
          CsBanner(
            tone: NoticeSeverity.warning,
            text: l10n?.exportInterrupted ?? '上次导出已中断，可以从原设置重新导出。',
            action: CsButton(
              label: Text(l10n?.text('重试导出') ?? '重试导出'),
              icon: LucideIcons.refreshCw,
              size: CsButtonSize.sm,
              onPressed: busy
                  ? null
                  : () {
                      appLog('info', 'export', '导出历史 重新导出');
                      notifier.retryExport();
                    },
            ),
          ),
        ],
        if (grouping.running) Text(strings.shooterWaitExport),
        if (state.exportStartUnconfirmed) ...[
          const SizedBox(height: Spacing.sm),
          CsBanner(
            tone: NoticeSeverity.warning,
            text: context.bheText('上一次导出启动结果未确认，请先查看导出任务'),
          ),
          Wrap(
            spacing: Spacing.sm,
            children: [
              TextButton(
                key: const Key('export-check-unknown'),
                onPressed: state.busy ? null : notifier.checkUnconfirmedExport,
                child: Text(context.bheText('查看导出任务')),
              ),
              TextButton(
                onPressed: state.busy
                    ? null
                    : () => _confirmUncertainExport(notifier),
                child: Text(context.bheText('已检查，允许再次导出')),
              ),
            ],
          ),
        ],
        const SizedBox(height: Spacing.lg),
        Wrap(
          spacing: Spacing.md,
          runSpacing: Spacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            KeyedSubtree(
              key: _guideStartKey,
              child: CsButton(
                key: const Key('export-start'),
                label: Text(
                  hasPartialExport
                      ? l10n?.exportStartNew ?? '开始新的导出'
                      : l10n?.exportStartButton(includedCount) ??
                            '导出 $includedCount 个片段',
                ),
                icon: LucideIcons.download,
                size: CsButtonSize.lg,
                isLoading: busy,
                onPressed:
                    includedCount > 0 && !busy && !state.exportStartUnconfirmed
                    ? () => _chooseOutput(notifier, mode: byShooter ? 'merge_by_player' : mode, byShooter: byShooter)
                    : null,
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Text(
                _choosingOutput
                    ? context.bheText('请在弹出的窗口中选择保存位置')
                    : exportRunning
                    ? l10n?.text('导出任务在后台运行，返回审核后仍可继续修改候选。') ??
                          '导出任务在后台运行，返回审核后仍可继续修改候选。'
                    : context.bheText('下一步选择保存位置。'),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: c.textSecondary,
                ),
              ),
            ),
            if (_choosingOutput && Platform.isMacOS)
              RecoverSaveWindowButton(visible: _choosingOutput),
          ],
        ),
        const SizedBox(height: Spacing.sm),
        MenuAnchor(
          style: _exportMenuStyle(c),
          alignmentOffset: const Offset(0, Spacing.xs),
          menuChildren: [
            Padding(
              padding: const EdgeInsets.all(Spacing.sm),
              child: Text(
                '$codec · H.264 / AAC\n${l10n?.processingMethod ?? '处理方式'} · $processing',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
          builder: (context, controller, _) => InkWell(
            key: const Key('export-setting-codec'),
            onTap: () =>
                controller.isOpen ? controller.close() : controller.open(),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.info, size: 14, color: c.textSecondary),
                  const SizedBox(width: Spacing.xs),
                  Flexible(
                    child: Text(
                      '$codec H.264 / AAC · $processing',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (state.candidates.isNotEmpty) ...[
          const SizedBox(height: Spacing.xl),
          _GameStatsSection(
            stats: computeGameStats(state.candidates, state.players),
          ),
        ],
      ],
    );

    final history = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              l10n?.exportRecent ?? '最近导出',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: Spacing.xs),
            Text(
              '${state.exportHistory.length}',
              style: theme.textTheme.labelMedium?.copyWith(
                color: c.textTertiary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.sm),
        if (exportRunning) ...[
          _RunningExportCard(
            job: state.exportJob,
            onCancel: state.busy ? null : () => notifier.cancelExport(),
          ),
          const SizedBox(height: Spacing.sm),
        ],
        if (state.exportHistory.isNotEmpty)
          for (final item in state.exportHistory)
            Padding(
              padding: const EdgeInsets.only(bottom: Spacing.sm),
              child: _ExportHistoryCard(
                item: item,
                onRecovery: busy || state.exportStartUnconfirmed
                    ? null
                    : notifier.resumeExport,
              ),
            )
        else if (!exportRunning)
          Padding(
            padding: const EdgeInsets.only(top: Spacing.xl),
            child: CsEmptyState(
              icon: LucideIcons.history,
              title: l10n?.text('还没有导出记录') ?? '还没有导出记录',
              description:
                  l10n?.text('完成一次导出后，历史记录会出现在这里。') ?? '完成一次导出后，历史记录会出现在这里。',
            ),
          ),
      ],
    );

    return OnboardingGuide(
      page: onboardingExportPage,
      ready: includedCount > 0 && !state.hydrating,
      steps: [
        OnboardingStep(
          id: 'export.mode',
          title: '先选输出方式',
          body: '合并成一个视频，或每个片段单独导出；有球员标签时还能按标签各出一个。',
          target: _guideModeKey,
        ),
        OnboardingStep(
          id: 'export.tag',
          title: '按球员标签各出一个视频',
          body: '给候选打过球员标签后，这里会多出「每个标签各合成一个视频」：每个标签一个 MP4，文件名就是标签名。',
          target: _guideTagModeKey,
        ),
        OnboardingStep(
          id: 'export.start',
          title: '点这里导出',
          body: '接着选保存位置，已排除的片段不会进入输出。导出在后台进行，期间可以回审核继续看；原视频不会被修改。',
          target: _guideStartKey,
        ),
      ],
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 1000;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(Spacing.xl),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1240),
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: settings),
                          const SizedBox(width: Spacing.xl),
                          Expanded(flex: 5, child: history),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          settings,
                          const SizedBox(height: Spacing.xxl),
                          history,
                        ],
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _chooseOutput(
    ProjectNotifier notifier, {
    required String mode,
    bool byShooter = false,
  }) async {
    final merge = mode == 'merge';
    if (_choosingOutput) return;
    setState(() => _choosingOutput = true);
    final chooseWatch = Stopwatch()..start();
    try {
      void log(String level, String message) {
        try {
          ref.read(exportDialogLogProvider)(level, 'export', message);
        } catch (_) {
          // Diagnostics are best effort and must not block the picker.
        }
      }

      log('info', '选择输出位置开始 mode=$mode');
      final revision = ref.read(projectProvider).reviewSessionRevision;
      final shooterId = ref.read(shooterExportScopeProvider).id;
      final videoId = ref.read(projectProvider).video?['id'];
      final selection = ref.read(exportSelectionProvider);
      final picker = ref.read(exportOutputPickerProvider);
      final path = await ref
          .read(playbackCoordinatorProvider)
          .withNativeDialog(
            () async {
              if (!mounted || !TickerMode.valuesOf(context).enabled) {
                return null;
              }
              return merge
                  ? picker.mergedPath(
                      typeLabel: context.bheText('视频'),
                      projectName:
                          ref
                              .read(projectProvider)
                              .statistics?['project']?['name']
                              ?.toString() ??
                          'Project',
                    )
                  : picker.directory(confirmLabel: context.bheText('选择输出目录'));
            },
            onPrepareTimeout: () {
              log('warn', '准备阶段超过时限，直接弹出选择框');
              if (!mounted) return;
              ref.read(noticeProvider.notifier).push(
                const NoticeMessage(
                  id: 'export-prepare-slow',
                  severity: NoticeSeverity.info,
                  title: '视频画面准备较慢，已直接打开选择窗口',
                ),
              );
            },
          );
      if (!mounted ||
          path == null ||
          ref.read(projectProvider).reviewSessionRevision != revision ||
          ref.read(projectProvider).video?['id'] != videoId) {
        return;
      }
      await notifier.export(
        mode,
        effect: _effect,
        framing: _framing,
        outputPath: merge ? path : null,
        outputDir: merge ? null : path,
        playerScope: byShooter ? 'shooter' : null,
        playerIds: byShooter && shooterId != null ? [shooterId] : null,
        tiers: byShooter ? null : selection.tiers.toList(),
        tags: byShooter ? null : selection.tags?.toList(),
      );
    } catch (error) {
      try {
        ref.read(exportDialogLogProvider)(
          'error',
          'export',
          '选择输出位置失败: $error',
        );
      } catch (_) {}
      if (mounted) {
        ref.read(noticeProvider.notifier).push(
          NoticeMessage(
            id: 'export-pick-output-failed',
            severity: NoticeSeverity.error,
            title: '选择输出位置失败：$error',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _choosingOutput = false);
      try {
        ref.read(exportDialogLogProvider)(
          'info',
          'export',
          '选择输出位置结束 耗时${chooseWatch.elapsedMilliseconds}ms',
        );
      } catch (_) {}
    }
  }
}

class _ExportSection extends StatelessWidget {
  const _ExportSection({
    required this.title,
    required this.hint,
    required this.child,
  });

  final String title;
  final String hint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = AppColors.of(context);
    return CsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 20,
            child: Row(
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(width: Spacing.sm),
                Flexible(
                  child: Text(
                    hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: c.textTertiary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.sm),
          child,
        ],
      ),
    );
  }
}

class _GameStatsSection extends StatelessWidget {
  const _GameStatsSection({required this.stats});

  final GameStats stats;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final hitRate = stats.estimatedHitRate;
    final playerRows = [
      for (final item in stats.playerCounts)
        (label: item.name, count: item.count, color: c.player(item.index)),
      if (stats.unassignedCount > 0)
        (
          label: context.bheText('未标记'),
          count: stats.unassignedCount,
          color: c.textTertiary,
        ),
    ];
    final timeRows = [
      for (final bucket in stats.timeBuckets)
        (
          label: context.bheText(
            bucket.segment == null
                ? '${bucket.startMinute}–${bucket.endMinute} 分钟'
                : '第 ${bucket.segment} 段 ${bucket.startMinute}–${bucket.endMinute} 分钟',
          ),
          count: bucket.count,
          color: c.orange,
        ),
    ];
    return _ExportSection(
      title: context.bheText('比赛数据'),
      hint: context.bheText('按当前审核结果统计'),
      child: Column(
        key: const Key('export-game-stats'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _ExportStat(
                  label: context.bheText('候选'),
                  value: '${stats.candidateCount}',
                ),
              ),
              Expanded(
                child: _ExportStat(
                  label: context.bheText('进球（保留）'),
                  value: '${stats.madeCount}',
                ),
              ),
              Expanded(
                child: _ExportStat(
                  label: context.bheText('其中未审核'),
                  value: '${stats.unreviewedCount}',
                ),
              ),
              Expanded(
                child: _ExportStat(
                  label: context.bheText('你排除的'),
                  value: '${stats.manuallyExcludedCount}',
                ),
              ),
              Expanded(
                child: _ExportStat(
                  label: context.bheText('复核判定没进'),
                  value: '${stats.rimRejectedCount}',
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.md),
          _ExportStat(
            label: context.bheText('命中率（估算）'),
            value: hitRate == null
                ? '—'
                : '${(hitRate * 100).round()}%  ·  ${stats.madeCount} / ${stats.candidateCount}',
          ),
          const SizedBox(height: 4),
          Text(
            context.bheText(
              '保留的进球 ÷ 全部疑似片段。疑似片段里也有不是投篮的，没碰到篮筐的投篮也不在里面，只是粗略估算。',
            ),
            style: theme.textTheme.labelSmall?.copyWith(color: c.textTertiary),
          ),
          if (playerRows.isNotEmpty) ...[
            const SizedBox(height: Spacing.md),
            Text(context.bheText('每人进球'), style: theme.textTheme.labelMedium),
            const SizedBox(height: Spacing.xs),
            _CountBars(rows: playerRows),
          ],
          if (timeRows.isNotEmpty) ...[
            const SizedBox(height: Spacing.md),
            Text(context.bheText('进球时间分布'), style: theme.textTheme.labelMedium),
            const SizedBox(height: Spacing.xs),
            _CountBars(rows: timeRows),
          ],
        ],
      ),
    );
  }
}

class _CountBars extends StatelessWidget {
  const _CountBars({required this.rows});

  final List<({String label, int count, Color color})> rows;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final most = rows.fold<int>(
      1,
      (value, row) => row.count > value ? row.count : value,
    );
    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 140,
                  child: Text(
                    row.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: row.count / most,
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: row.color.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(CsRadius.full),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: Text(
                    '${row.count}',
                    textAlign: TextAlign.right,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: c.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ScopeChip extends StatelessWidget {
  const _ScopeChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onSelected,
    this.dot,
  });

  final String label;
  final int count;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: FilterChip(
        showCheckmark: false,
        selected: selected,
        onSelected: count == 0 && !selected ? null : onSelected,
        backgroundColor: Colors.transparent,
        selectedColor: c.surface3,
        side: BorderSide(color: selected ? c.borderStrong : c.border),
        shape: const StadiumBorder(),
        visualDensity: VisualDensity.compact,
        avatar: dot == null
            ? null
            : Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: Theme.of(
                    context,
                  ).textTheme.labelMedium?.fontFamily,
                  color: selected ? c.textPrimary : c.textSecondary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: TextStyle(
                fontFamily: Theme.of(context).textTheme.labelMedium?.fontFamily,
                color: c.textTertiary,
                fontSize: 11,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

MenuStyle _exportMenuStyle(
  AppColors colors, {
  double? width,
  bool alignEnd = false,
}) => MenuStyle(
  alignment: alignEnd ? Alignment.bottomRight : Alignment.bottomLeft,
  fixedSize: width == null
      ? null
      : WidgetStatePropertyAll(Size(width, double.infinity)),
  backgroundColor: WidgetStatePropertyAll(colors.surface2),
  surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
  padding: const WidgetStatePropertyAll(EdgeInsets.all(Spacing.sm)),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CsRadius.md),
      side: BorderSide(color: colors.borderStrong),
    ),
  ),
  elevation: const WidgetStatePropertyAll(8),
);

class _ExportSetting extends StatelessWidget {
  const _ExportSetting({
    required this.id,
    required this.title,
    required this.icon,
    required this.choices,
    required this.value,
    required this.onSelected,
    this.hint,
    this.selectedNotice,
    this.alignEnd = false,
  });

  static const _menuWidth = 400.0;

  final String id;
  final String title;
  final IconData icon;
  final List<_ExportChoice> choices;
  final String value;
  final ValueChanged<String>? onSelected;
  final String? hint;
  final String? selectedNotice;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final selected = choices.firstWhere((choice) => choice.value == value);
    final caption = text.labelSmall?.copyWith(color: c.textSecondary);

    return MenuAnchor(
      crossAxisUnconstrained: false,
      style: _exportMenuStyle(c, width: _menuWidth, alignEnd: alignEnd),
      alignmentOffset: Offset(alignEnd ? -_menuWidth : 0, Spacing.xs),
      menuChildren: [
        SizedBox(
          width: _menuWidth - 2 * Spacing.sm,
          child: Padding(
            key: Key('export-menu-$id'),
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.sm,
              vertical: Spacing.xs,
            ),
            child: Row(
              children: [
                Text(title, style: caption),
                if (hint != null) ...[
                  const SizedBox(width: Spacing.sm),
                  Expanded(
                    child: Text(
                      hint!,
                      textAlign: TextAlign.end,
                      style: caption,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        for (final choice in choices)
          Semantics(
            selected: choice.value == value,
            child: MenuItemButton(
              key: Key(
                choice.value == 'merge_by_player'
                    ? 'export-mode-by-player'
                    : 'export-$id-${choice.value}',
              ),
              closeOnActivate: false,
              style: MenuItemButton.styleFrom(
                padding: const EdgeInsets.all(Spacing.sm),
                backgroundColor: choice.value == value ? c.surface3 : null,
              ),
              onPressed: onSelected == null
                  ? null
                  : () => onSelected!(choice.value),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    choice.value == value
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: choice.value == value ? c.orange : c.textTertiary,
                  ),
                  const SizedBox(width: Spacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          choice.title,
                          style: text.labelLarge?.copyWith(
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(choice.summary, style: caption),
                        if (choice.value == value &&
                            selectedNotice != null) ...[
                          const SizedBox(height: Spacing.xs),
                          CsBanner(
                            tone: NoticeSeverity.warning,
                            text: selectedNotice!,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (choice.details != null) ...[
                    const SizedBox(width: Spacing.sm),
                    Tooltip(
                      message: choice.details!,
                      constraints: const BoxConstraints(maxWidth: 282),
                      padding: const EdgeInsets.all(Spacing.sm),
                      textStyle: text.bodySmall?.copyWith(
                        color: c.textPrimary,
                        height: 1.4,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface3,
                        borderRadius: BorderRadius.circular(CsRadius.sm),
                        border: Border.all(color: c.borderStrong),
                      ),
                      positionDelegate: (bounds) {
                        const margin = 8.0;
                        final right =
                            bounds.target.dx + bounds.targetSize.width / 2 + 16;
                        return Offset(
                          right.clamp(
                            margin,
                            bounds.overlaySize.width -
                                bounds.tooltipSize.width -
                                margin,
                          ),
                          (bounds.target.dy - bounds.tooltipSize.height / 2)
                              .clamp(
                                margin,
                                bounds.overlaySize.height -
                                    bounds.tooltipSize.height -
                                    margin,
                              ),
                        );
                      },
                      child: Icon(
                        LucideIcons.info,
                        size: 15,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
      builder: (context, controller, _) {
        final open = controller.isOpen;
        final shape = RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CsRadius.md),
          side: BorderSide(
            color: open ? c.orange.withValues(alpha: .55) : c.borderStrong,
          ),
        );
        return Semantics(
          button: true,
          expanded: open,
          child: Material(
            color: open
                ? Color.alphaBlend(c.orange.withValues(alpha: .07), c.surface)
                : c.surface,
            shape: shape,
            child: InkWell(
              key: Key('export-setting-$id'),
              customBorder: shape,
              onTap: () => open ? controller.close() : controller.open(),
              child: SizedBox(
                height: 70,
                child: Padding(
                  padding: const EdgeInsets.all(Spacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(icon, size: 13, color: c.textSecondary),
                          const SizedBox(width: Spacing.xs),
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: caption,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              selected.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: text.labelLarge?.copyWith(height: 1.15),
                            ),
                          ),
                          const SizedBox(width: Spacing.xs),
                          Icon(
                            open
                                ? LucideIcons.chevronUp
                                : LucideIcons.chevronDown,
                            size: 15,
                            color: open ? c.orange : c.textSecondary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ExportStat extends StatelessWidget {
  const _ExportStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(color: c.textTertiary),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _RunningExportCard extends StatefulWidget {
  const _RunningExportCard({required this.job, required this.onCancel});

  final Map<String, dynamic>? job;
  final VoidCallback? onCancel;

  @override
  State<_RunningExportCard> createState() => _RunningExportCardState();
}

class _RunningExportCardState extends State<_RunningExportCard> {
  late DateTime _started;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _started =
        DateTime.tryParse(widget.job?['started_at']?.toString() ?? '') ??
        DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(_RunningExportCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.job?['id'] != widget.job?['id']) {
      _started =
          DateTime.tryParse(widget.job?['started_at']?.toString() ?? '') ??
          DateTime.now();
    } else {
      _started =
          DateTime.tryParse(widget.job?['started_at']?.toString() ?? '') ??
          _started;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final onCancel = widget.onCancel;
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final progress = ((job?['progress'] as num?)?.toDouble() ?? 0).clamp(
      0.0,
      1.0,
    );
    final stageKey = job?['stage']?.toString() ?? '';
    final stage = _exportStageLabel(stageKey);
    final verifying =
        stageKey == 'validate_source' ||
        stageKey == 'verify_source' ||
        stageKey == 'cancelling';
    final elapsed = _formatMs(
      DateTime.now().difference(_started).inMilliseconds.clamp(0, 1 << 40),
    );
    return Container(
      key: const Key('export-running'),
      padding: const EdgeInsets.all(Spacing.md),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(CsRadius.md),
        border: Border.all(color: c.orange.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: c.orange,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Text(
                  '${l10n?.exportRunningTitle ?? '正在导出'} · '
                  '${l10n?.text(stage) ?? stage}${verifying ? '' : ' · ${(progress * 100).round()}%'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              CsButton(
                label: Text(l10n?.cancelExport ?? '取消导出'),
                icon: LucideIcons.circleStop,
                variant: CsButtonVariant.secondary,
                size: CsButtonSize.sm,
                onPressed: onCancel,
              ),
            ],
          ),
          const SizedBox(height: Spacing.sm),
          CsProgressTrack(value: progress, indeterminate: verifying),
          if (verifying)
            Text(
              context.bheText('已用 $elapsed'),
              key: const Key('export-elapsed'),
            ),
          const SizedBox(height: Spacing.sm),
          Text(
            l10n?.text('本次输出使用启动导出时的片段列表，之后的审核修改用于下一次导出。') ??
                '本次输出使用启动导出时的片段列表，之后的审核修改用于下一次导出。',
            style: theme.textTheme.labelSmall?.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _ShooterPreview extends StatelessWidget {
  const _ShooterPreview({
    required this.grouping,
    required this.preview,
    required this.selectedId,
    required this.select,
    required this.retry,
  });

  final ShooterGrouping grouping;
  final AsyncValue<List<Map<String, dynamic>>> preview;
  final String? selectedId;
  final ValueChanged<String?> select;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    final strings = shooterStrings(context);
    final groups = grouping.groups;
    final names = {for (final group in groups) group['id']: shooterName(context, group)};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 6, children: [
          ChoiceChip(
            label: Text(strings.shooterAll),
            selected: selectedId == null,
            onSelected: (_) => select(null),
          ),
          for (final group in groups)
            ChoiceChip(
              label: Text(names[group['id']]!),
              selected: selectedId == group['id'],
              onSelected: (_) => select(group['id'] as String),
            ),
        ]),
        if (preview.isLoading)
          Text(strings.shooterLoading)
        else if (preview.hasError) ...[
          Text(context.bheText('${preview.error}')),
          TextButton(onPressed: retry, child: Text(strings.shooterRetry)),
        ] else if (preview.asData case final data?) ...[
          Text(strings.shooterPreviewCount(data.value.length)),
          if (data.value.isEmpty)
            Text(strings.shooterNoClips)
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 160),
              child: ListView.builder(
                shrinkWrap: true,
                primary: false,
                itemCount: data.value.length,
                itemBuilder: (context, i) {
                  final clip = data.value[i];
                  final name = names[clip['shooter_id']] ?? clip['player_name'];
                  return Text('$name · ${clipLabel(clip)}');
                },
              ),
            ),
        ],
      ],
    );
  }
}

class _ExportHistoryCard extends StatelessWidget {
  const _ExportHistoryCard({required this.item, this.onRecovery});

  final Map<String, dynamic> item;
  final Future<void> Function(String, int, {bool skip})? onRecovery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = AppColors.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final mode = switch (item['mode']) {
      'merge' => '合并导出',
      'merge_by_player' when (item['metadata'] as Map?)?['player_scope'] == 'shooter' => shooterStrings(context).shooterExport,
      'merge_by_player' => '按标签导出',
      _ => '分别导出',
    };
    final count = (item['candidate_count'] as num?)?.toInt() ?? 0;
    final duration = (item['duration_ms'] as num?)?.toInt() ?? 0;
    final mergedOverlapCount =
        ((item['metadata'] as Map?)?['merged_overlap_count'] as num?)
            ?.toInt() ??
        0;
    final colorWarnings =
        ((item['metadata'] as Map?)?['color_warnings'] as List?)
            ?.whereType<String>()
            .toList() ??
        const <String>[];
    final processing = (item['processing_ms'] as num?)?.toInt() ?? 0;
    final fileSize = (item['file_size_bytes'] as num?)?.toInt() ?? 0;
    final width = (item['width'] as num?)?.toInt();
    final height = (item['height'] as num?)?.toInt();
    final videoCodec = item['video_codec']?.toString();
    final audioCodec = item['audio_codec']?.toString();
    final metadata = item['metadata'] as Map?;
    final taskId = metadata?['task_id'];
    final revision = metadata?['revision'];
    final canRecover =
        taskId is String &&
        revision is int &&
        (metadata?['remaining'] as int? ?? 0) > 0;
    final failed = metadata?['failed'] as int? ?? 0;
    final skipped = metadata?['skipped'] as int? ?? 0;
    final failedNumber = metadata?['failed_number'];
    final failedLabel = metadata?['failed_label'] as String?;
    final path = item['output_path']?.toString() ?? '';
    final directory = _exportDirectoryPath(item);
    final createdAt = DateTime.tryParse(
      item['created_at']?.toString() ?? '',
    )?.toLocal();
    final time = createdAt == null
        ? ''
        : '${createdAt.month.toString().padLeft(2, '0')}-'
              '${createdAt.day.toString().padLeft(2, '0')} '
              '${createdAt.hour.toString().padLeft(2, '0')}:'
              '${createdAt.minute.toString().padLeft(2, '0')}';

    final meta = [
      _formatMs(duration),
      _formatBytes(fileSize),
      if (width != null && height != null) '$width×$height',
      if (videoCodec != null && videoCodec.isNotEmpty) videoCodec,
      if (audioCodec != null && audioCodec.isNotEmpty) audioCodec,
    ].join(' · ');
    return CsCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(
                      canRecover || skipped > 0
                          ? LucideIcons.circleAlert
                          : Icons.check_rounded,
                      size: 16,
                      color: canRecover || skipped > 0 ? c.warning : c.goal,
                    ),
                    const SizedBox(width: Spacing.xs),
                    Flexible(
                      child: Text(
                        l10n?.text('$mode · $count 个片段') ??
                            '$mode · $count 个片段',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    if (time.isNotEmpty) ...[
                      const SizedBox(width: Spacing.sm),
                      Text(
                        time,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: c.textTertiary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: Spacing.xs),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: c.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (taskId != null)
                  Text(
                    l10n?.exportRecoveryCounts(
                          metadata?['succeeded'] as int? ?? 0,
                          failed,
                          skipped,
                        ) ??
                        '成功 ${metadata?['succeeded']} · 失败 $failed · 跳过 ${metadata?['skipped']}',
                  ),
                if (failedNumber is int)
                  Text(
                    [
                      l10n?.exportRecoveryFailedItem(failedNumber) ??
                          '第 $failedNumber 项导出失败',
                      if (failedLabel != null && failedLabel.isNotEmpty)
                        failedLabel,
                    ].join(' · '),
                  ),
                if (canRecover)
                  Wrap(
                    spacing: Spacing.sm,
                    children: [
                      TextButton(
                        key: ValueKey('export-continue-$taskId'),
                        onPressed: onRecovery == null
                            ? null
                            : () => onRecovery!(taskId, revision),
                        child: Text(l10n?.exportContinue ?? '继续导出'),
                      ),
                      if (failed > 0)
                        TextButton(
                          key: ValueKey('export-skip-$taskId'),
                          onPressed: onRecovery == null
                              ? null
                              : () => onRecovery!(taskId, revision, skip: true),
                          child: Text(l10n?.exportSkip ?? '跳过此项并继续'),
                        ),
                    ],
                  ),
                if (mergedOverlapCount > 0)
                  Text(
                    context.bheText('有 $mergedOverlapCount 个重叠片段已合并为一段'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                if (((item['metadata'] as Map?)?['source_unverified']) == true)
                  Text(
                    context.bheText('原项目没有视频指纹，无法比对原视频内容。'),
                    key: const Key('export-source-unverified'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: c.warning,
                    ),
                  ),
                for (final warning in colorWarnings)
                  Text(
                    l10n?.localeName.startsWith('en') == true
                        ? (warning == 'HDR 色调映射不可用，画面可能偏亮'
                              ? 'HDR tone mapping is unavailable; the video may look too bright.'
                              : 'Video color information is incomplete; HDR tone mapping was not applied.')
                        : warning,
                    key: const Key('export-color-warning'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: c.warning,
                    ),
                  ),
                const SizedBox(height: 2),
                SelectableText(
                  path,
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: c.textTertiary,
                  ),
                ),
                Text(
                  l10n?.text('处理 ${_formatMs(processing)}') ??
                      '处理 ${_formatMs(processing)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: c.textTertiary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: Spacing.md),
          CsButton(
            label: Text(l10n?.text('打开目录') ?? '打开目录'),
            icon: LucideIcons.folderOpen,
            variant: CsButtonVariant.secondary,
            size: CsButtonSize.sm,
            onPressed: directory == null
                ? null
                : () => openExportDirectory(context, directory, targetPath: path),
          ),
        ],
      ),
    );
  }
}

String? _exportDirectoryPath(Map<String, dynamic> item) {
  final metadata = item['metadata'];
  if (metadata is Map) {
    final files = metadata['files'];
    if (files is List) {
      for (final file in files) {
        final filePath = file?.toString().trim() ?? '';
        if (filePath.isNotEmpty) return File(filePath).parent.path;
      }
    }
  }

  final outputPath = item['output_path']?.toString().trim() ?? '';
  if (outputPath.isEmpty) return null;
  if (FileSystemEntity.typeSync(outputPath, followLinks: true) ==
      FileSystemEntityType.directory) {
    return outputPath;
  }
  return File(outputPath).parent.path;
}

String _formatBytes(int bytes) {
  if (bytes <= 0) return '-';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final digits = value >= 100 || unit == 0 ? 0 : 1;
  return '${value.toStringAsFixed(digits)} ${units[unit]}';
}

int _clipDuration(int total, Map<String, dynamic> item) {
  final start =
      (item['review_start_ms'] as num?)?.toInt() ??
      (item['default_start_ms'] as num?)?.toInt() ??
      0;
  final end =
      (item['review_end_ms'] as num?)?.toInt() ??
      (item['default_end_ms'] as num?)?.toInt() ??
      0;
  return total + (end > start ? end - start : 0);
}

const _kEffects = ['none', 'approach', 'replay'];

class _ExportChoice {
  const _ExportChoice(this.value, this.title, this.summary, {this.details});

  final String value;
  final String title;
  final String summary;
  final String? details;
}

List<_ExportChoice> _effectOptions(BuildContext context) => [
  _ExportChoice(
    'none',
    context.bheText('不加效果'),
    context.bheText('原样导出'),
    details: context.bheText('每个片段原样导出。'),
  ),
  _ExportChoice(
    'approach',
    context.bheText('临门慢动作'),
    context.bheText('进球前 1 秒半速 · 每球多约 1.3 秒'),
    details: context.bheText(
      '进球前 1 秒放慢到一半速度，球进框后正常速度。人和球都在原画面里，像电影里的慢镜头。每个进球多约 1.3 秒。',
    ),
  ),
  _ExportChoice(
    'replay',
    context.bheText('慢放特写回放'),
    context.bheText('片段后重播进框瞬间 · 每球多约 1.6 秒'),
    details: context.bheText(
      '片段播完后，重播入框前后约 0.8 秒的画面：放慢一倍，取景框住篮筐和球的飞行路线，方便看清球进没进。每个进球多约 1.6 秒。',
    ),
  ),
];

/// 导出总时长，和引擎一致：手动片段不加效果；取不到的片段按原样计。
int _effectDuration(int total, Map<String, dynamic> item, String effect) {
  if (effect == 'none') return _clipDuration(total, item);
  final base = _clipDuration(total, item);
  if (item['detector_version']?.toString().startsWith('manual') == true) {
    return base;
  }
  final event = (item['event_time_ms'] as num?)?.toInt();
  if (event == null) return base;
  final start =
      (item['review_start_ms'] as num?)?.toInt() ??
      (item['default_start_ms'] as num?)?.toInt() ??
      0;
  final end =
      (item['review_end_ms'] as num?)?.toInt() ??
      (item['default_end_ms'] as num?)?.toInt() ??
      0;
  if (effect == 'approach') {
    final window =
        (end < event + 300 ? end : event + 300) -
        (start > event - 1000 ? start : event - 1000);
    return window >= 300 ? base + window : base;
  }
  final window =
      (end < event + 300 ? end : event + 300) -
      (start > event - 500 ? start : event - 500);
  return window >= 300 ? base + window * 2 : base;
}

String _formatMs(int milliseconds) {
  final seconds = milliseconds ~/ 1000;
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final remaining = seconds % 60;
  return hours > 0
      ? '$hours:${minutes.toString().padLeft(2, '0')}:${remaining.toString().padLeft(2, '0')}'
      : '${minutes.toString().padLeft(2, '0')}:${remaining.toString().padLeft(2, '0')}';
}

String _exportStageLabel(String stage) =>
    const <String, String>{
      'validate_input': '准备导出',
      'validate_source': '校验原视频',
      'verify_source': '复核原视频',
      'cancelling': '正在取消导出…',
      'export_clips': '生成片段',
      'merge_clips': '合并片段',
      'persist_export': '保存导出记录',
    }[stage] ??
    '正在导出';
