import '../shooters/shooter_controls.dart';
import '../../providers/shooter_grouping.dart';
import '../review/review_filter_help.dart';
import '../review/tier_selection.dart';
import 'dart:io';
import 'dart:convert';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bhe_core/bhe_core.dart' show ShotTally, encodeGameStatsCsv;
import 'package:bhe_l10n/bhe_l10n.dart';

import '../../components/cs_action_ink.dart';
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
import 'portrait_export_picker.dart';
import 'portrait_preview_cache.dart';

part 'export_scope.dart';

@visibleForTesting
final exportDialogLogProvider = Provider<void Function(String, String, String)>(
  (ref) => appLog,
);

final _exportDraftProvider =
    StateProvider<({Set<String> excluded, bool confirmed})>((ref) {
      ref.watch(
        projectProvider.select(
          (state) => (
            state.reviewSessionRevision,
            state.statistics?['project']?['id'],
          ),
        ),
      );
      return const (excluded: <String>{}, confirmed: false);
    });

/// Export 屏:汇总当前保留片段 + 合并/分别导出 CTA + 历史。
///
/// 数据来自 [projectProvider];导出走 `ProjectNotifier.export(mode:)`,
/// 返回审核用 `context.go('/review')`。
class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({
    super.key,
    this.fromShooterGroups = false,
    this.initialTab = 0,
  });
  final bool fromShooterGroups;
  final int initialTab;

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  late int _activeTab = widget.initialTab.clamp(0, 1);
  bool _showFastRisk = true;
  bool _choosingOutput = false;
  bool _exportingCsv = false;
  final _guideModeKey = GlobalKey();
  final _guideTagModeKey = GlobalKey();
  final _guidePortraitKey = GlobalKey();
  final _guideStartKey = GlobalKey();
  String _mode = 'merge';
  String _effect = 'none';
  String _framing = 'original';
  Object? _previewProject;
  PortraitPreviewCache? _previewCache;
  String? _previewInputs;

  void _clearPreviews() {
    _previewCache?.clear();
    _previewCache = null;
    _previewInputs = null;
  }

  @override
  void dispose() {
    _clearPreviews();
    super.dispose();
  }

  static const _effectKey = 'export_goal_effect';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The shell keeps the export route mounted when another tab is selected.
    if (!TickerMode.valuesOf(context).enabled) _previewProject = null;
  }

  @override
  void initState() {
    super.initState();
    if (widget.fromShooterGroups) {
      _mode = 'merge_by_player';
      ref.read(shooterExportModeProvider.notifier).state = _mode;
    }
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

  void _setSelection(TierSelection value, {required bool byShooter}) {
    final provider = byShooter
        ? shooterSelectionProvider
        : exportSelectionProvider;
    ref.read(provider.notifier).state = value;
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
    ref.read(shooterExportModeProvider.notifier).state = mode;
  }

  void _setShooterScope(bool active, Set<String>? ids) {
    ref.read(shooterExportScopeProvider.notifier).state = (
      active: active,
      ids: ids,
    );
    _selectMode(active ? 'merge_by_player' : 'merge');
  }

  Future<void> _confirmUncertainExport(ProjectNotifier notifier) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.bheText('确认重新导出？')),
        content: Text(context.bheText('上次导出可能还在进行或已完成，请先看看输出文件夹。')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.bheText('取消')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(context.bheText('确认，重新导出')),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) notifier.confirmUncertainExportChecked();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(projectProvider);
    final notifier = ref.read(projectProvider.notifier);
    final theme = Theme.of(context);
    final c = AppColors.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);

    final grouping = ref.watch(shooterGroupingProvider);
    final scope = ref.watch(shooterExportScopeProvider);
    final byShooter = scope.active && grouping.root != null;
    // 标签全删了以后，「按标签导出」的卡片不再显示，回到合并导出。
    // 按投篮人导出仍保留每人一个视频，即使项目没有自定义标签。
    final mode =
        !byShooter && state.players.isEmpty && _mode == 'merge_by_player'
        ? 'merge'
        : _mode;
    final strings = shooterStrings(context);
    final selection = ref.watch(
      byShooter ? shooterSelectionProvider : exportSelectionProvider,
    );
    final includeNonShot =
        byShooter && ref.watch(shooterIncludeNonShotProvider);
    final preview = byShooter ? ref.watch(shooterPreviewProvider) : null;
    final scopeCandidates = preview == null
        ? selection.apply(state.candidates)
        : preview.isLoading
        ? <Map<String, dynamic>>[]
        : preview.asData?.value ?? <Map<String, dynamic>>[];
    final draft = ref.watch(_exportDraftProvider);
    final exclusions = draft.excluded;
    final includedCandidates = scopeCandidates
        .where((clip) => !exclusions.contains(clip['id']))
        .toList();
    final includedCount = includedCandidates.length;
    final outputMode = mode;
    final plan = _summarizeExport(
      state,
      includedCandidates,
      outputMode,
      _effect,
      selection.tags,
    );
    final projectKey = (
      state.reviewSessionRevision,
      state.statistics?['project']?['id'],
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
        state.preparationActive ||
        state.hydrating;

    final canStart =
        includedCount > 0 && !busy && !state.exportStartUnconfirmed;
    final canPreview = _framing == 'portrait_916' && scopeCandidates.isNotEmpty;
    final picking = _previewProject == projectKey && canPreview;
    if (canPreview && !busy && TickerMode.valuesOf(context).enabled) {
      final options = {
        'project_root': ref.read(projectSessionProvider).projectRoot,
        'mode': outputMode,
        'framing': _framing,
        'effect': _effect,
        'tiers': selection.tiers.toList(),
        'tags': selection.tags?.toList(),
        if (byShooter) 'player_scope': 'shooter',
        if (byShooter && scope.ids != null) 'player_ids': scope.ids!.toList(),
        if (includeNonShot) 'include_non_shot': true,
      };
      // A neighbour's reviewed interval or group can change the merged clip.
      // Keep the cache across checkbox changes and recheck merged members.
      final inputs = jsonEncode([
        projectKey.$1,
        projectKey.$2,
        options,
        scopeCandidates,
        state.video,
        state.videos,
        state.players,
      ]);
      if (_previewInputs != inputs || (picking && _previewCache == null)) {
        _clearPreviews();
        _previewInputs = inputs;
        _previewCache = PortraitPreviewCache(
          ref.read(exportPreviewQueueProvider),
          options,
          notifier.flushReviewQueue,
          ref.read(exportPreviewRequestProvider),
          exclusions: exclusions.toList()..sort(),
          check: ref.read(exportPreviewStatusProvider),
        );
      }
      final cache = _previewCache;
      if (picking && cache != null) {
        return PortraitExportPicker(
          key: ValueKey(projectKey),
          clips: scopeCandidates,
          state: state,
          cache: cache,
          excluded: exclusions,
          onExcludedChanged: (value) =>
              ref.read(_exportDraftProvider.notifier).state = (
                excluded: value,
                confirmed: draft.confirmed,
              ),
          onDone: () {
            // Keep the input signature so Done stops speculative work until
            // settings change, the picker reopens, or the export tab is left.
            cache.clear();
            _previewCache = null;
            final draftState = ref.read(_exportDraftProvider.notifier);
            draftState.state = (
              excluded: draftState.state.excluded,
              confirmed: true,
            );
            setState(() => _previewProject = null);
          },
        );
      }
      cache?.plan(includedCandidates.map((clip) => clip['id'] as String));
    } else {
      _clearPreviews();
    }
    final String? actionHint;
    if (_choosingOutput) {
      actionHint = context.bheText('请在弹出的窗口中选择保存位置');
    } else if (state.preparationActive) {
      actionHint = l10n?.prepareExportLocked;
    } else if (exportRunning) {
      actionHint = context.bheText('导出在后台进行，你可以回审核页继续看。');
    } else if (grouping.running) {
      actionHint = strings.shooterWaitExport;
    } else {
      actionHint = canStart ? context.bheText('下一步选择保存位置。') : null;
    }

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
      if (state.players.isNotEmpty || byShooter)
        _ExportChoice(
          'merge_by_player',
          byShooter
              ? context.bheText('每人各合成一个视频（按投篮人）')
              : context.bheText('每个标签各合成一个视频'),
          byShooter
              ? context.bheText('每位投篮人一个 MP4')
              : context.bheText('每个标签一个 MP4'),
          details: byShooter
              ? context.bheText('按投篮人分别合成视频，文件名使用投篮人姓名。')
              : context.bheText('只导出选中的标签，每个标签一个 MP4，文件名就是标签名，放进同一个文件夹。'),
        ),
    ];
    final replayNotice = _framing == 'portrait_916' && _effect == 'replay'
        ? context.bheText('竖屏下回放沿用跟球画面，不再单独放大篮筐。')
        : null;
    final codec = l10n?.outputCodec ?? '视频格式';
    final processing = l10n?.processingValue ?? '自动硬件加速';

    final settings = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 22,
          child: Text(
            context.bheText('勾好分类和标签就能导出；想逐段调整可去审核页。'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(color: c.textSecondary),
          ),
        ),
        const SizedBox(height: Spacing.md),
        _ExportScope(
          state: state,
          grouping: grouping,
          byShooter: byShooter,
          selection: selection,
          setSelection: (value) => _setSelection(value, byShooter: byShooter),
          includeNonShot: includeNonShot,
          setIncludeNonShot: (value) =>
              ref.read(shooterIncludeNonShotProvider.notifier).state = value,
          selectedPeople: scope.ids,
          outputMode: outputMode,
          setMode: (active) => _setShooterScope(active, scope.ids),
          selectPerson: (id) {
            final ids = {...?scope.ids};
            if (id != null && !ids.remove(id)) ids.add(id);
            ref.read(shooterExportScopeProvider.notifier).state = (
              active: true,
              ids: id == null ? null : ids,
            );
          },
          preview: preview,
          clips: includedCandidates,
          reviewCount: scopeCandidates.length,
          durationMs: plan.durationMs,
          fileCount: plan.fileCount,
          retry: () => ref.invalidate(shooterPreviewProvider),
          organize: () {
            if (widget.fromShooterGroups) {
              Navigator.pop(context);
              return;
            }
            ref.read(shooterOpenWorkspaceProvider.notifier).state = true;
            context.go('/review');
          },
          review: () {
            ref
                .read(exportReviewProvider.notifier)
                .state = ExportReviewSelection(
              selection,
              candidateIds: byShooter
                  ? {for (final clip in scopeCandidates) clip['id'] as String}
                  : null,
              includeNonShot: byShooter && includeNonShot,
            );
            context.go('/review');
          },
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
                    choices: modes,
                    value: outputMode,
                    onSelected: busy ? null : _selectMode,
                  ),
                ),
              ),
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: KeyedSubtree(
                key: _guidePortraitKey,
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
        if (state.exportStartUnconfirmed) ...[
          const SizedBox(height: Spacing.sm),
          CsBanner(
            tone: NoticeSeverity.warning,
            text: context.bheText('上次导出状态没确认，请先检查是否还在跑'),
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
                child: Text(context.bheText('确认，重新导出')),
              ),
            ],
          ),
        ],
        const SizedBox(height: Spacing.lg),
        Wrap(
          spacing: Spacing.md,
          runSpacing: Spacing.sm,
          crossAxisAlignment: WrapCrossAlignment.start,
          children: [
            KeyedSubtree(
              key: _guideStartKey,
              child: CsButton(
                key: const Key('export-start'),
                disabledForegroundColor: c.textTertiary,
                label: Text(
                  hasPartialExport
                      ? l10n?.exportStartNew ?? '开始新的导出'
                      : l10n?.exportStartButton(includedCount) ??
                            '导出 $includedCount 个片段',
                ),
                icon: LucideIcons.download,
                size: CsButtonSize.lg,
                isLoading: busy,
                onPressed: canStart
                    ? () => _chooseOutput(
                        notifier,
                        mode: outputMode,
                        byShooter: byShooter,
                      )
                    : null,
              ),
            ),
            if (canPreview)
              CsButton(
                key: const Key('export-preview-select'),
                label: Text(l10n?.exportPreviewChoose ?? '预览并挑选片段'),
                icon: LucideIcons.listVideo,
                size: CsButtonSize.lg,
                variant: CsButtonVariant.secondary,
                onPressed: busy
                    ? null
                    : () => setState(() => _previewProject = projectKey),
              ),
            if (actionHint != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Padding(
                  padding: const EdgeInsets.only(top: 11),
                  child: Text(
                    actionHint,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                ),
              ),
            if (_choosingOutput && Platform.isMacOS)
              RecoverSaveWindowButton(visible: _choosingOutput),
          ],
        ),
        const SizedBox(height: Spacing.sm),
        MenuAnchor(
          style: _exportMenuStyle(c, brightness: theme.brightness),
          alignmentOffset: const Offset(0, Spacing.xs),
          menuChildren: [
            Padding(
              padding: const EdgeInsets.all(Spacing.sm),
              child: Text(
                '$codec · MP4 (H.264)\n${l10n?.processingMethod ?? '导出方式'} · $processing',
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
                      '$codec · MP4 (H.264) · $processing',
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
      ],
    );

    final shooterModel = ref.watch(shooterGroupingProvider);
    final shooterNames = <String, String>{
      for (final g in shooterModel.groups)
        if (g['id'] is String)
          g['id'] as String: shooterName(context, g, shooterModel.groups),
      for (final m in shooterModel.members)
        if (m['id'] is String &&
            !shooterModel.groups.any((g) => g['id'] == m['id']))
          m['id'] as String: shooterName(context, m, shooterModel.groups),
    };
    final shooterAssignments = <String, String?>{
      for (final row in shooterModel.assignments)
        if (row['candidate_id'] != null)
          row['candidate_id'].toString(): row['shooter_id']?.toString(),
    };
    final gameStats = state.candidates.isEmpty
        ? null
        : computeGameStats(
            state.candidates,
            state.players,
            shooterAssignments: shooterAssignments,
            shooterNames: shooterNames,
          );
    final projectName =
        state.statistics?['project']?['name']?.toString().trim().isNotEmpty ==
            true
        ? state.statistics!['project']['name'].toString()
        : 'Project';
    final gameStatsWidget = gameStats == null
        ? null
        : _GameStatsSection(
            stats: gameStats,
            exportingCsv: _exportingCsv,
            onExportCsv: _exportingCsv
                ? null
                : () => unawaited(
                    _exportStatsCsv(
                      projectName: projectName,
                      stats: gameStats,
                      candidates: state.candidates,
                      players: state.players,
                      shooterAssignments: shooterAssignments,
                      shooterNames: shooterNames,
                    ),
                  ),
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

    final l10nSafe = l10n ?? lookupBheLocalizations(const Locale('zh'));

    Widget tabButton({
      required Key key,
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return CsActionInk(
        onTap: onTap,
        borderRadius: CsRadius.sm,
        child: Container(
          key: key,
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? c.orange : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Text(
            label,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? c.textPrimary : c.textSecondary,
            ),
          ),
        ),
      );
    }

    final topTabBar = Container(
      padding: const EdgeInsets.only(bottom: 0),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          tabButton(
            key: const Key('export-tab-clips'),
            label: l10nSafe.exportTabClips,
            selected: _activeTab == 0,
            onTap: () => setState(() => _activeTab = 0),
          ),
          const SizedBox(width: Spacing.lg),
          tabButton(
            key: const Key('export-tab-stats'),
            label: l10nSafe.exportTabStats,
            selected: _activeTab == 1,
            onTap: () => setState(() => _activeTab = 1),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: CsButton(
              label: Text(
                widget.fromShooterGroups
                    ? strings.shooterBackToGroups
                    : l10n?.text('返回审核') ?? '返回审核',
              ),
              icon: LucideIcons.arrowLeft,
              variant: CsButtonVariant.ghost,
              size: CsButtonSize.sm,
              onPressed: widget.fromShooterGroups
                  ? () => Navigator.pop(context)
                  : () => context.go('/review'),
            ),
          ),
        ],
      ),
    );

    final Widget? statsSummaryStrip = gameStats == null
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.md,
              vertical: Spacing.sm,
            ),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(CsRadius.md),
              border: Border.all(color: c.border),
            ),
            child: Wrap(
              spacing: Spacing.md,
              runSpacing: Spacing.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: Spacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      l10nSafe.exportTabStats,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: c.textTertiary,
                      ),
                    ),
                    Text(
                      '${gameStats.totalPoints} ${l10nSafe.statsPointsUnit}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text('·', style: TextStyle(color: c.textTertiary)),
                    Text(
                      '${l10nSafe.statsColHitRate} ${gameStats.overallHitRate == null ? '—' : '${(gameStats.overallHitRate! * 100).toStringAsFixed(1)}%'} (${gameStats.madeCount}/${gameStats.attemptCount})',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: c.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                TextButton(
                  key: const Key('export-open-stats-tab'),
                  onPressed: () => setState(() => _activeTab = 1),
                  style: TextButton.styleFrom(
                    foregroundColor: c.orange,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10nSafe.exportViewFullStats,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(LucideIcons.arrowRight, size: 13),
                    ],
                  ),
                ),
              ],
            ),
          );

    return OnboardingGuide(
      page: onboardingExportPage,
      ready: _activeTab == 0 && includedCount > 0 && !state.hydrating,
      steps: [
        OnboardingStep(
          id: 'export.mode',
          title: '先选输出方式',
          body: l10nSafe.exportModeGuide,
          target: _guideModeKey,
        ),
        OnboardingStep(
          id: 'export.portrait',
          title: context.bheText('竖屏 9:16 跟球'),
          body: l10nSafe.exportPortraitGuide,
          target: _guidePortraitKey,
        ),
        OnboardingStep(
          id: 'export.tag',
          title: '按标签各出一个视频',
          body: '给片段打过标签后，这里会多出「每个标签各合成一个视频」：每个标签一个 MP4，文件名就是标签名。',
          target: _guideTagModeKey,
        ),
        OnboardingStep(
          id: 'export.start',
          title: '点这里导出',
          body: '接着选保存位置，未选中的片段不会导出。导出在后台进行，期间可以回审核继续看；原视频不会被修改。',
          target: _guideStartKey,
        ),
      ],
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 1000;
          return SingleChildScrollView(
            key: const PageStorageKey('export-settings-scroll'),
            padding: const EdgeInsets.fromLTRB(
              Spacing.xl,
              Spacing.lg,
              Spacing.xl,
              Spacing.xl,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1240),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    topTabBar,
                    const SizedBox(height: Spacing.lg),
                    if (_activeTab == 0) ...[
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 6, child: settings),
                            const SizedBox(width: Spacing.xl),
                            Expanded(flex: 5, child: history),
                          ],
                        )
                      else ...[
                        settings,
                        const SizedBox(height: Spacing.xxl),
                        history,
                      ],
                      if (statsSummaryStrip != null) ...[
                        const SizedBox(height: Spacing.xl),
                        statsSummaryStrip,
                      ],
                    ] else if (gameStatsWidget != null)
                      gameStatsWidget
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: Spacing.xxl,
                        ),
                        child: CsEmptyState(
                          icon: LucideIcons.barChart3,
                          title: l10nSafe.exportStatsEmptyTitle,
                          description: l10nSafe.exportStatsEmptyBody,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _exportStatsCsv({
    required String projectName,
    required GameStats stats,
    required List<Map<String, dynamic>> candidates,
    required List<Map<String, dynamic>> players,
    required Map<String, String?> shooterAssignments,
    required Map<String, String> shooterNames,
  }) async {
    if (_exportingCsv) return;
    setState(() => _exportingCsv = true);
    final l10n =
        Localizations.of<BheLocalizations>(context, BheLocalizations) ??
        lookupBheLocalizations(const Locale('zh'));
    final locale = Localizations.localeOf(context);
    final english = BheLocale.isEnglish(locale) || BheLocale.isJapanese(locale);
    try {
      final picker = ref.read(exportOutputPickerProvider);
      final chosen = await ref
          .read(playbackCoordinatorProvider)
          .withNativeDialog(() async {
            if (!mounted || !TickerMode.valuesOf(context).enabled) return null;
            return picker.statsCsvPath(
              typeLabel: l10n.statsCsvTypeLabel,
              projectName: projectName,
              english: english,
            );
          });
      if (!mounted || chosen == null || chosen.trim().isEmpty) return;
      final finalPath = chosen.toLowerCase().endsWith('.csv')
          ? chosen
          : '$chosen.csv';
      final csvData = buildGameStatsCsvData(
        projectName: projectName,
        stats: stats,
        candidates: candidates,
        players: players,
        shooterAssignments: shooterAssignments,
        shooterNames: shooterNames,
        english: english,
      );
      final bytes = encodeGameStatsCsv(csvData, english: english);
      final targetFile = File(finalPath);
      final parentDir = targetFile.parent;
      if (!parentDir.existsSync()) {
        await parentDir.create(recursive: true);
      }
      final tempFile = File(
        '${parentDir.path}${Platform.pathSeparator}.bhe-stats-${DateTime.now().microsecondsSinceEpoch}.part.csv',
      );
      try {
        await tempFile.writeAsBytes(bytes, flush: true);
        if (targetFile.existsSync()) {
          await targetFile.delete();
        }
        await tempFile.rename(finalPath);
      } catch (_) {
        if (tempFile.existsSync()) {
          try {
            await tempFile.delete();
          } catch (_) {}
        }
        rethrow;
      }
      if (!mounted) return;
      ref
          .read(noticeProvider.notifier)
          .push(
            NoticeMessage(
              id: 'export-stats-csv-done',
              severity: NoticeSeverity.success,
              title: l10n.statsCsvExported,
              description: finalPath,
              actionLabel: l10n.openFolder,
              action: () {
                if (!mounted) return;
                unawaited(
                  openExportDirectory(
                    context,
                    parentDir.path,
                    targetPath: finalPath,
                  ),
                );
              },
            ),
          );
    } catch (error) {
      if (!mounted) return;
      ref
          .read(noticeProvider.notifier)
          .push(
            NoticeMessage(
              id: 'export-stats-csv-failed',
              severity: NoticeSeverity.error,
              title: l10n.statsCsvExportFailed(error.toString()),
            ),
          );
    } finally {
      if (mounted) setState(() => _exportingCsv = false);
    }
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
      final previousJobId = ref.read(projectProvider).exportJob?['id'];
      final draft = ref.read(_exportDraftProvider);
      final effect = _effect;
      final framing = _framing;
      final shooterIds = ref.read(shooterExportScopeProvider).ids;
      final videoId = ref.read(projectProvider).video?['id'];
      final selection = ref.read(
        byShooter ? shooterSelectionProvider : exportSelectionProvider,
      );
      final includeNonShot =
          byShooter && ref.read(shooterIncludeNonShotProvider);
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
              ref
                  .read(noticeProvider.notifier)
                  .push(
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
      final shooterModel = byShooter ? ref.read(shooterGroupingProvider) : null;
      final playerDisplayNames = byShooter && shooterModel != null
          ? <String, String>{
              for (final g in shooterModel.groups)
                if (g['id'] is String && g['anonymous'] == true)
                  g['id'] as String: shooterName(
                    context,
                    g,
                    shooterModel.groups,
                  ),
            }
          : null;
      await notifier.export(
        mode,
        effect: effect,
        framing: framing,
        outputPath: merge ? path : null,
        outputDir: merge ? null : path,
        playerScope: byShooter ? 'shooter' : null,
        playerIds: byShooter ? shooterIds?.toList() : null,
        playerDisplayNames:
            playerDisplayNames != null && playerDisplayNames.isNotEmpty
            ? playerDisplayNames
            : null,
        tiers: selection.tiers.toList(),
        tags: selection.tags?.toList(),
        includeNonShot: includeNonShot ? true : null,
        excludeCandidateIds: draft.confirmed || draft.excluded.isNotEmpty
            ? draft.excluded.toList()
            : null,
      );
      if (mounted &&
          ref.read(projectProvider).reviewSessionRevision == revision) {
        final id = ref.read(projectProvider).exportJob?['id'];
        if (id != null && id != previousJobId) {
          ref.invalidate(_exportDraftProvider);
        }
      }
    } catch (error) {
      try {
        ref.read(exportDialogLogProvider)(
          'error',
          'export',
          '选择输出位置失败: $error',
        );
      } catch (_) {}
      if (mounted) {
        ref
            .read(noticeProvider.notifier)
            .push(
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

class _GameStatsSection extends StatefulWidget {
  const _GameStatsSection({
    required this.stats,
    this.exportingCsv = false,
    this.onExportCsv,
  });

  final GameStats stats;
  final bool exportingCsv;
  final VoidCallback? onExportCsv;

  @override
  State<_GameStatsSection> createState() => _GameStatsSectionState();
}

class _GameStatsSectionState extends State<_GameStatsSection> {
  bool _preferTag = false;

  String _formatRate(double? rate) =>
      rate == null ? '—' : '${(rate * 100).toStringAsFixed(1)}%';

  String _formatTallyPair(ShotTally tally) =>
      tally.attempts == 0 ? '—' : '${tally.made}/${tally.attempts}';

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final s =
        Localizations.of<BheLocalizations>(context, BheLocalizations) ??
        lookupBheLocalizations(const Locale('zh'));
    final stats = widget.stats;
    final hasShooters = stats.shooterStats.isNotEmpty;
    final hasTags = stats.tagStats.isNotEmpty;
    final showSwitch = hasShooters && hasTags;
    final showTagTable = hasTags && (!hasShooters || _preferTag);
    final activeRows = showTagTable ? stats.tagStats : stats.shooterStats;
    final hitRate = stats.overallHitRate;
    final fgRate = stats.fieldGoalRate;
    final nonShotTotal =
        stats.manualNonShotCount + stats.autoFilteredNonShotCount;

    Widget segmentButton({
      required Key key,
      required String label,
      required bool active,
      required VoidCallback onTap,
    }) => InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(CsRadius.sm),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active ? c.surface3 : Colors.transparent,
          borderRadius: BorderRadius.circular(CsRadius.sm),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: active ? c.textPrimary : c.textSecondary,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );

    Widget shotSplitCell(String label, ShotTally tally) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(color: c.textTertiary),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              flex: 0,
              child: Text(
                _formatRate(tally.rate),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '·  ${tally.made} / ${tally.attempts}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: c.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        CsProgressTrack(
          value: tally.rate ?? 0,
          height: 3,
          color: tally.attempts == 0 ? c.borderStrong : c.textPrimary,
        ),
      ],
    );

    String formatSharePct(double? ratio) {
      if (ratio == null) return '0%';
      final pct = ratio * 100;
      if (pct > 0 && pct < 1) return '<1%';
      return '${pct.round()}%';
    }

    String formatHighlightClock(int ms) {
      final totalSeconds = (ms / 1000).floor().clamp(0, 1 << 30);
      final minutes = totalSeconds ~/ 60;
      final seconds = totalSeconds % 60;
      return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }

    Widget buildBreakdownTable() {
      const mono = TextStyle(
        fontFeatures: [FontFeature.tabularFigures()],
        fontSize: 12,
      );
      final headerStyle = theme.textTheme.labelSmall?.copyWith(
        color: c.textTertiary,
        fontSize: 11,
      );
      final hasUnassignedMissed =
          !showTagTable && stats.unassignedMissedCount > 0;

      Widget cell(
        String text, {
        int flex = 2,
        TextAlign align = TextAlign.right,
        Color? color,
        FontWeight? weight,
      }) => Expanded(
        flex: flex,
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: align,
          style: mono.copyWith(
            color: color ?? c.textPrimary,
            fontWeight: weight,
          ),
        ),
      );

      Widget buildHitRateHelp() {
        final isDark = theme.brightness == Brightness.dark;
        final hoverBg = (isDark ? Colors.white : Colors.black).withValues(
          alpha: isDark ? 0.08 : 0.06,
        );
        return MenuAnchor(
          crossAxisUnconstrained: false,
          alignmentOffset: const Offset(-280, 8),
          style: MenuStyle(
            backgroundColor: WidgetStatePropertyAll(c.surface2),
            surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
            shadowColor: WidgetStatePropertyAll(
              Colors.black.withValues(alpha: isDark ? 0.42 : 0.16),
            ),
            elevation: const WidgetStatePropertyAll(8),
            padding: const WidgetStatePropertyAll(EdgeInsets.all(14)),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(CsRadius.md),
                side: BorderSide(color: c.borderStrong),
              ),
            ),
          ),
          menuChildren: [
            SizedBox(
              width: 332,
              child: Text(
                s.statsHitRateHelpBody,
                key: const Key('stats-hit-rate-help-popover'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: c.textPrimary,
                  height: 1.55,
                ),
              ),
            ),
          ],
          builder: (context, controller, _) => Tooltip(
            message: s.statsHitRateHelpBody,
            constraints: const BoxConstraints(maxWidth: 340),
            padding: const EdgeInsets.all(12),
            textStyle: theme.textTheme.bodySmall?.copyWith(
              color: c.textPrimary,
              height: 1.5,
            ),
            decoration: BoxDecoration(
              color: c.surface2,
              borderRadius: BorderRadius.circular(CsRadius.md),
              border: Border.all(color: c.borderStrong),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.14),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: InkWell(
              key: const Key('stats-hit-rate-help'),
              borderRadius: BorderRadius.circular(CsRadius.full),
              hoverColor: hoverBg,
              highlightColor: hoverBg,
              splashFactory: NoSplash.splashFactory,
              onTap: () =>
                  controller.isOpen ? controller.close() : controller.open(),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(
                  LucideIcons.circleHelp,
                  size: 13,
                  color: controller.isOpen ? c.orange : c.textTertiary,
                ),
              ),
            ),
          ),
        );
      }

      return Column(
        key: Key(showTagTable ? 'stats-table-tag' : 'stats-table-shooter'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                showTagTable ? s.statsTableTagTitle : s.statsTableShooterTitle,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: c.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (showTagTable) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.statsTableTagNote,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: c.textTertiary,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (hasUnassignedMissed) ...[
            const SizedBox(height: 4),
            Text(
              s.statsShooterUnassignedMissNotice,
              key: const Key('stats-shooter-miss-notice'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: c.textTertiary,
                fontSize: 11,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    showTagTable ? s.statsColTag : s.statsColShooter,
                    style: headerStyle,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    s.statsColPoints,
                    textAlign: TextAlign.right,
                    style: headerStyle,
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    s.statsColMadeAttempts,
                    textAlign: TextAlign.right,
                    style: headerStyle,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: hasUnassignedMissed
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                s.statsColHitRate,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: headerStyle,
                              ),
                            ),
                            const SizedBox(width: 3),
                            buildHitRateHelp(),
                          ],
                        )
                      : Text(
                          s.statsColHitRate,
                          textAlign: TextAlign.right,
                          style: headerStyle,
                        ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    s.statsColTwoPt,
                    textAlign: TextAlign.right,
                    style: headerStyle,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    s.statsColThreePt,
                    textAlign: TextAlign.right,
                    style: headerStyle,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    s.statsColFreeThrow,
                    textAlign: TextAlign.right,
                    style: headerStyle,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: c.border),
          for (final row in activeRows)
            Builder(
              builder: (context) {
                final hideRate =
                    !showTagTable &&
                    row.hideIndividualHitRate(
                      unassignedMissed: stats.unassignedMissedCount,
                    );
                final madeCellText = hideRate
                    ? (row.overall.made == 0
                          ? s.statsMadeOnlyZero
                          : s.statsMadeWithShare(
                              row.overall.made,
                              formatSharePct(row.madeShare),
                            ))
                    : '${row.overall.made} / ${row.overall.attempts}';
                final rateCellText = hideRate
                    ? '—'
                    : _formatRate(row.overall.rate);
                final isHighRate =
                    !hideRate &&
                    row.overall.rate != null &&
                    row.overall.rate! >= 0.60;
                String splitText(ShotTally tally) {
                  if (hideRate) {
                    return tally.made == 0 ? '—' : '${tally.made}';
                  }
                  return _formatTallyPair(tally);
                }

                return Container(
                  key: Key(
                    row.unassigned
                        ? 'stats-row-unassigned'
                        : 'stats-row-${row.id}',
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: c.border)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          row.unassigned
                              ? (showTagTable
                                    ? s.statsUntagged
                                    : s.statsUnassignedShooter)
                              : row.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: row.unassigned
                                ? c.textTertiary
                                : c.textPrimary,
                            fontWeight: row.unassigned
                                ? FontWeight.w400
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                      cell(
                        '${row.points}',
                        color: row.unassigned ? c.textSecondary : c.textPrimary,
                        weight: row.unassigned
                            ? FontWeight.w400
                            : FontWeight.w600,
                      ),
                      cell(
                        madeCellText,
                        flex: 3,
                        color: row.unassigned ? c.textSecondary : c.textPrimary,
                      ),
                      cell(
                        rateCellText,
                        color: hideRate
                            ? c.textTertiary
                            : isHighRate
                            ? c.goal
                            : row.unassigned
                            ? c.textSecondary
                            : c.textPrimary,
                        weight: isHighRate ? FontWeight.w600 : FontWeight.w400,
                      ),
                      cell(
                        splitText(row.twoPoint),
                        color:
                            (hideRate
                                ? row.twoPoint.made == 0
                                : row.twoPoint.attempts == 0)
                            ? c.textTertiary
                            : c.textSecondary,
                      ),
                      cell(
                        splitText(row.threePoint),
                        color:
                            (hideRate
                                ? row.threePoint.made == 0
                                : row.threePoint.attempts == 0)
                            ? c.textTertiary
                            : c.textSecondary,
                      ),
                      cell(
                        splitText(row.freeThrow),
                        color:
                            (hideRate
                                ? row.freeThrow.made == 0
                                : row.freeThrow.attempts == 0)
                            ? c.textTertiary
                            : c.textSecondary,
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      );
    }

    final highlights = stats.highlights;
    final showScoringMix = stats.shooterStats.isEmpty && stats.totalPoints > 0;
    final hasHighlights = !highlights.isEmpty || showScoringMix;

    Widget buildHighlightItem({
      required Key key,
      required IconData icon,
      required Color iconColor,
      required String label,
      required String primary,
      String? detail,
    }) {
      return Padding(
        key: key,
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(CsRadius.sm),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 14, color: iconColor),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: c.textTertiary,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    primary,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (detail != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: c.textSecondary,
                        fontSize: 11,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget buildHighlightsCard() {
      final items = <Widget>[];
      final leader = highlights.scoringLeader;
      if (leader != null) {
        items.add(
          buildHighlightItem(
            key: const Key('stats-highlight-scoring-leader'),
            icon: LucideIcons.trophy,
            iconColor: c.orange,
            label: s.statsHighlightScoringLeader,
            primary: leader.name,
            detail: s.statsHighlightScoringLeaderDetail(
              leader.points,
              leader.made,
              formatSharePct(leader.madeShare),
            ),
          ),
        );
      }
      final streak = highlights.longestStreak;
      if (streak != null) {
        final range =
            '${formatHighlightClock(streak.startMs)}–${formatHighlightClock(streak.endMs)}';
        final timeDetail = streak.segment == null
            ? range
            : s.statsHighlightStreakSegment(streak.segment!, range);
        items.add(
          buildHighlightItem(
            key: const Key('stats-highlight-streak'),
            icon: LucideIcons.flame,
            iconColor: c.goal,
            label: s.statsHighlightLongestStreak,
            primary: s.statsHighlightStreakValue(streak.count),
            detail: timeDetail,
          ),
        );
      }
      final hot = highlights.hottestPeriod;
      if (hot != null) {
        final periodLabel = hot.segment == null
            ? s.statsBucketLabel(hot.startMinute, hot.endMinute)
            : s.statsBucketSegmentLabel(
                hot.segment!,
                hot.startMinute,
                hot.endMinute,
              );
        items.add(
          buildHighlightItem(
            key: const Key('stats-highlight-hot-period'),
            icon: LucideIcons.zap,
            iconColor: c.amber,
            label: s.statsHighlightHottestPeriod,
            primary: s.statsHighlightPeriodValue(periodLabel, hot.count),
          ),
        );
      }
      final threeLeader = highlights.threePointLeader;
      if (threeLeader != null) {
        items.add(
          buildHighlightItem(
            key: const Key('stats-highlight-three-leader'),
            icon: LucideIcons.target,
            iconColor: c.orange,
            label: s.statsHighlightThreePointLeader,
            primary: s.statsHighlightThreePointValue(
              threeLeader.name,
              threeLeader.made,
            ),
          ),
        );
      }
      final ftLeader = highlights.freeThrowLeader;
      if (ftLeader != null) {
        items.add(
          buildHighlightItem(
            key: const Key('stats-highlight-ft-leader'),
            icon: LucideIcons.award,
            iconColor: c.goal,
            label: s.statsHighlightFreeThrowLeader,
            primary: s.statsHighlightFreeThrowValue(
              ftLeader.name,
              ftLeader.made,
            ),
          ),
        );
      }
      if (showScoringMix) {
        final total = stats.totalPoints;
        final twoShare = formatSharePct((stats.twoPointStats.made * 2) / total);
        final threeShare = formatSharePct(
          (stats.threePointStats.made * 3) / total,
        );
        final ftShare = formatSharePct(stats.freeThrowStats.made / total);
        items.add(
          buildHighlightItem(
            key: const Key('stats-highlight-scoring-mix'),
            icon: LucideIcons.pieChart,
            iconColor: c.orange,
            label: s.statsHighlightScoringMix,
            primary: s.statsHighlightScoringMixValue(
              twoShare,
              threeShare,
              ftShare,
            ),
          ),
        );
      }

      return Container(
        key: const Key('stats-highlights-card'),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: BorderRadius.circular(CsRadius.md),
          border: Border.all(color: c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.sparkles, size: 14, color: c.orange),
                const SizedBox(width: 6),
                Text(
                  s.statsHighlightsTitle,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: c.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) Divider(height: 1, color: c.border),
              items[i],
            ],
          ],
        ),
      );
    }

    return CsCard(
      child: Column(
        key: const Key('export-game-stats'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 顶栏：标题 + 按投篮人/按标签分段切换 + 导出表格 (CSV)
          Row(
            children: [
              Text(
                s.statsTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (showSwitch) ...[
                const SizedBox(width: 14),
                Container(
                  key: const Key('stats-group-switch'),
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(CsRadius.md),
                    border: Border.all(color: c.borderStrong),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      segmentButton(
                        key: const Key('stats-group-by-shooter'),
                        label: s.statsByShooter,
                        active: !showTagTable,
                        onTap: () => setState(() => _preferTag = false),
                      ),
                      const SizedBox(width: 2),
                      segmentButton(
                        key: const Key('stats-group-by-tag'),
                        label: s.statsByTag,
                        active: showTagTable,
                        onTap: () => setState(() => _preferTag = true),
                      ),
                    ],
                  ),
                ),
              ],
              const Spacer(),
              OutlinedButton.icon(
                key: const Key('export-stats-csv'),
                onPressed: widget.onExportCsv,
                icon: const Icon(LucideIcons.table, size: 14),
                label: Text(s.statsExportCsv),
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.textPrimary,
                  side: BorderSide(color: c.borderStrong),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: theme.textTheme.labelMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.lg),
          // 汇总指标三列：总得分 | 总命中率 | 有效出手分布
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.statsTotalPoints,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: c.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '${stats.totalPoints}',
                            key: const Key('stats-total-points-value'),
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            s.statsPointsUnit,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s.statsDefaultTwoHint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: c.textTertiary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: VerticalDivider(width: 1, color: c.border),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.statsOverallHitRate,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: c.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _formatRate(hitRate),
                        key: const Key('stats-overall-hit-rate'),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        fgRate != null
                            ? '${s.statsEffectiveAttempts(stats.madeCount, stats.attemptCount)} · ${s.statsFieldGoalRate(_formatRate(fgRate))}'
                            : s.statsEffectiveAttempts(
                                stats.madeCount,
                                stats.attemptCount,
                              ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: c.textTertiary,
                          fontSize: 11,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: VerticalDivider(width: 1, color: c.border),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.statsShotBreakdown,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: c.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            s.statsMadeCount(stats.madeCount),
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: c.goal,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Text(
                            s.statsMissedCount(stats.missedCount),
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: c.textSecondary,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s.statsMissedSplit(
                          stats.manuallyExcludedCount,
                          stats.rimRejectedCount,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: c.textTertiary,
                          fontSize: 11,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.md),
          CsProgressTrack(
            value: hitRate ?? 0,
            height: 4,
            color: hitRate == null ? c.borderStrong : c.goal,
          ),
          const SizedBox(height: Spacing.lg),
          Divider(height: 1, color: c.border),
          const SizedBox(height: Spacing.md),
          // 固定三栏分项：罚球 (1分) | 两分 (默认) | 三分 (3分)
          Row(
            children: [
              Expanded(
                child: shotSplitCell(
                  s.statsFreeThrowLabel,
                  stats.freeThrowStats,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: shotSplitCell(s.statsTwoPointLabel, stats.twoPointStats),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: shotSplitCell(
                  s.statsThreePointLabel,
                  stats.threePointStats,
                ),
              ),
            ],
          ),
          if (activeRows.isNotEmpty || hasHighlights) ...[
            const SizedBox(height: Spacing.lg),
            Divider(height: 1, color: c.border),
            const SizedBox(height: Spacing.lg),
            LayoutBuilder(
              builder: (context, constraints) {
                final sideBySide =
                    constraints.maxWidth >= 700 &&
                    activeRows.isNotEmpty &&
                    hasHighlights;
                if (sideBySide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 7, child: buildBreakdownTable()),
                      const SizedBox(width: 24),
                      Expanded(flex: 4, child: buildHighlightsCard()),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (activeRows.isNotEmpty) buildBreakdownTable(),
                    if (activeRows.isNotEmpty && hasHighlights)
                      const SizedBox(height: Spacing.lg),
                    if (hasHighlights) buildHighlightsCard(),
                  ],
                );
              },
            ),
          ],
          const SizedBox(height: Spacing.md),
          Divider(height: 1, color: c.border),
          const SizedBox(height: Spacing.sm),
          // 底部口径说明
          Wrap(
            spacing: 16,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (stats.unreviewedCount > 0) ...[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: c.warning,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      stats.unreviewedCount > 0
                          ? s.statsFootnoteWithUnreviewed(stats.unreviewedCount)
                          : s.statsFootnoteDefaultTwo,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: c.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              if (nonShotTotal > 0)
                Text(
                  s.statsFootnoteNonShots(
                    nonShotTotal,
                    stats.manualNonShotCount,
                    stats.autoFilteredNonShotCount,
                  ),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: c.textTertiary,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

MenuStyle _exportMenuStyle(
  AppColors colors, {
  Brightness brightness = Brightness.dark,
  double? width,
  bool alignEnd = false,
}) => MenuStyle(
  alignment: alignEnd ? Alignment.bottomRight : Alignment.bottomLeft,
  fixedSize: width == null
      ? null
      : WidgetStatePropertyAll(Size(width, double.infinity)),
  backgroundColor: WidgetStatePropertyAll(colors.surface2),
  surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
  shadowColor: WidgetStatePropertyAll(
    Colors.black.withValues(alpha: brightness == Brightness.dark ? 0.36 : 0.14),
  ),
  padding: const WidgetStatePropertyAll(EdgeInsets.all(8)),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CsRadius.md),
      side: BorderSide(color: colors.borderStrong),
    ),
  ),
  elevation: const WidgetStatePropertyAll(6),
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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final text = theme.textTheme;
    final selected = choices.firstWhere((choice) => choice.value == value);
    final caption = text.labelSmall?.copyWith(
      color: c.textSecondary,
      height: 1.25,
      leadingDistribution: TextLeadingDistribution.even,
    );
    final titleTextStyle = text.labelLarge?.copyWith(
      color: c.textPrimary,
      height: 1.25,
      leadingDistribution: TextLeadingDistribution.even,
    );
    final neutralHover = (isDark ? Colors.white : Colors.black).withValues(
      alpha: isDark ? 0.055 : 0.04,
    );
    final neutralPress = (isDark ? Colors.white : Colors.black).withValues(
      alpha: isDark ? 0.09 : 0.07,
    );

    return MenuAnchor(
      crossAxisUnconstrained: false,
      style: _exportMenuStyle(
        c,
        brightness: theme.brightness,
        width: _menuWidth,
        alignEnd: alignEnd,
      ),
      alignmentOffset: Offset(alignEnd ? -_menuWidth : 0, 8),
      menuChildren: [
        SizedBox(
          width: _menuWidth - 16,
          child: Padding(
            key: Key('export-menu-$id'),
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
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
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Divider(height: 1, thickness: 1, color: c.border),
        ),
        for (var i = 0; i < choices.length; i++)
          Builder(
            builder: (context) {
              final choice = choices[i];
              final isSelected = choice.value == value;
              return Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 4),
                child: Semantics(
                  selected: isSelected,
                  child: MenuItemButton(
                    key: Key(
                      choice.value == 'merge_by_player'
                          ? 'export-mode-by-player'
                          : 'export-$id-${choice.value}',
                    ),
                    closeOnActivate: true,
                    style: ButtonStyle(
                      padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                      minimumSize: const WidgetStatePropertyAll(Size.zero),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.standard,
                      splashFactory: NoSplash.splashFactory,
                      overlayColor: const WidgetStatePropertyAll(
                        Colors.transparent,
                      ),
                      shape: WidgetStatePropertyAll(
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(CsRadius.sm),
                          side: BorderSide(
                            color: isSelected
                                ? c.orange.withValues(alpha: 0.42)
                                : Colors.transparent,
                          ),
                        ),
                      ),
                      backgroundColor: WidgetStateProperty.resolveWith<Color?>((
                        states,
                      ) {
                        if (isSelected) {
                          return isDark
                              ? c.surface3
                              : Color.alphaBlend(
                                  c.orange.withValues(alpha: 0.06),
                                  c.surface,
                                );
                        }
                        if (states.contains(WidgetState.pressed)) {
                          return neutralPress;
                        }
                        if (states.contains(WidgetState.hovered) ||
                            states.contains(WidgetState.focused)) {
                          return neutralHover;
                        }
                        return Colors.transparent;
                      }),
                    ),
                    onPressed: onSelected == null
                        ? null
                        : () => onSelected!(choice.value),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Icon(
                                isSelected
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                size: 18,
                                color: isSelected ? c.orange : c.textTertiary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(choice.title, style: titleTextStyle),
                                    const SizedBox(height: 3),
                                    Text(choice.summary, style: caption),
                                  ],
                                ),
                              ),
                              if (choice.details != null) ...[
                                const SizedBox(width: 10),
                                Tooltip(
                                  message: choice.details!,
                                  constraints: const BoxConstraints(
                                    maxWidth: 282,
                                  ),
                                  padding: const EdgeInsets.all(Spacing.sm),
                                  textStyle: text.bodySmall?.copyWith(
                                    color: c.textPrimary,
                                    height: 1.4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.surface3,
                                    borderRadius: BorderRadius.circular(
                                      CsRadius.sm,
                                    ),
                                    border: Border.all(color: c.borderStrong),
                                  ),
                                  positionDelegate: (bounds) {
                                    const margin = 8.0;
                                    final right =
                                        bounds.target.dx +
                                        bounds.targetSize.width / 2 +
                                        16;
                                    return Offset(
                                      right.clamp(
                                        margin,
                                        bounds.overlaySize.width -
                                            bounds.tooltipSize.width -
                                            margin,
                                      ),
                                      (bounds.target.dy -
                                              bounds.tooltipSize.height / 2)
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
                          if (isSelected && selectedNotice != null) ...[
                            const SizedBox(height: Spacing.xs),
                            CsBanner(
                              tone: NoticeSeverity.warning,
                              text: selectedNotice!,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
      builder: (context, controller, _) {
        final open = controller.isOpen;
        final shape = RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CsRadius.md),
          side: BorderSide(
            color: open ? c.orange.withValues(alpha: .65) : c.borderStrong,
          ),
        );
        return Semantics(
          button: true,
          expanded: open,
          child: Material(
            color: open ? c.surface3 : c.surface,
            shape: shape,
            child: InkWell(
              key: Key('export-setting-$id'),
              customBorder: shape,
              hoverColor: neutralHover,
              highlightColor: neutralPress,
              focusColor: neutralHover,
              splashFactory: NoSplash.splashFactory,
              onTap: () => open ? controller.close() : controller.open(),
              child: SizedBox(
                height: 70,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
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
                            const SizedBox(height: 4),
                            Text(
                              selected.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: titleTextStyle,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Icon(
                        open ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                        size: 15,
                        color: open ? c.orange : c.textSecondary,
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
            l10n?.text('本次按开始导出时的勾选来导出，之后的修改会在下次导出生效。') ??
                '本次按开始导出时的勾选来导出，之后的修改会在下次导出生效。',
            style: theme.textTheme.labelSmall?.copyWith(color: c.textSecondary),
          ),
        ],
      ),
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
      'merge_by_player'
          when (item['metadata'] as Map?)?['player_scope'] == 'shooter' =>
        '按投篮人导出',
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
                          '第 $failedNumber 段导出失败',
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
                    context.bheText('旧版项目缺少校验信息，无法确认原视频是否被改动。'),
                    key: const Key('export-source-unverified'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: c.warning,
                    ),
                  ),
                for (final warning in colorWarnings)
                  Text(
                    BheLocale.isSimplifiedChinese(
                      Localizations.localeOf(context),
                    )
                        ? warning
                        : context.bheText(
                            warning == '无法自动转换 HDR 色彩，导出画面可能偏亮或发灰' ||
                                    warning == 'HDR 色调映射不可用，画面可能偏亮'
                                ? '无法自动转换 HDR 色彩，导出画面可能偏亮或发灰'
                                : '原视频色彩信息不完整，HDR 画面可能偏亮',
                          ),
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
                : () =>
                      openExportDirectory(context, directory, targetPath: path),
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
    details: context.bheText('进球前 1 秒半速慢放，进筐后恢复原速（每球多约 1.3 秒）。'),
  ),
  _ExportChoice(
    'replay',
    context.bheText('慢放特写回放'),
    context.bheText('片段后重播进筐瞬间 · 每球多约 1.6 秒'),
    details: context.bheText('片段播完后，半速特写回放进筐瞬间（每球多约 1.6 秒）。'),
  ),
];

/// 导出总时长，和引擎一致：手动片段不加效果；取不到的片段按原样计。
int _effectDuration(int total, Map<String, dynamic> item, String effect) {
  if (effect == 'none') return _clipDuration(total, item);
  final base = _clipDuration(total, item);
  if (item['manual'] == true ||
      item['detector_version']?.toString().startsWith('manual') == true) {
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

({int durationMs, int fileCount}) _summarizeExport(
  ProjectState state,
  List<Map<String, dynamic>> clips,
  String mode,
  String effect,
  Set<String>? tags,
) {
  if (clips.isEmpty) return (durationMs: 0, fileCount: 0);
  if (mode == 'separate') {
    return (
      durationMs: clips.fold(
        0,
        (total, clip) => _effectDuration(total, clip, effect),
      ),
      fileCount: clips.length,
    );
  }
  final groups = <String, List<Map<String, dynamic>>>{};
  if (mode == 'merge') {
    groups[''] = clips;
  } else {
    final tagNames = {
      for (final tag in state.players) '${tag['id']}': '${tag['name']}',
    };
    for (final clip in clips) {
      final shooter = clip['shooter_id'];
      final labels = shooter is String
          ? {shooter}
          : candidateTagIds(clip)
                .where((id) => tags == null || tags.contains(id))
                .map((id) => tagNames[id] ?? id)
                .toSet();
      for (final label in labels.isEmpty ? {''} : labels) {
        groups.putIfAbsent(label, () => []).add(clip);
      }
    }
  }
  final sources = {
    for (final video in state.videos)
      video['id']: video['source_path'] ?? video['id'],
  };
  var durationMs = 0;
  for (final group in groups.values) {
    if (effect != 'none') {
      durationMs = group.fold(
        durationMs,
        (total, clip) => _effectDuration(total, clip, effect),
      );
      continue;
    }
    // The encoder joins time windows per source and per output file.
    final ends = <Object?, int>{};
    final ordered =
        group
            .map(
              (clip) => (
                start:
                    (clip['review_start_ms'] ?? clip['default_start_ms'] ?? 0)
                        as int,
                end:
                    (clip['review_end_ms'] ?? clip['default_end_ms'] ?? 0)
                        as int,
                source: sources[clip['video_id']] ?? clip['video_id'],
              ),
            )
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));
    for (final range in ordered) {
      final covered = ends[range.source] ?? 0;
      if (range.end <= covered || range.end <= range.start) continue;
      durationMs += range.end - (covered > range.start ? covered : range.start);
      ends[range.source] = range.end;
    }
  }
  return (durationMs: durationMs, fileCount: groups.length);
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
