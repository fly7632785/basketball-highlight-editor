import 'dart:io';

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/app_log.dart';
import '../../core/engine_client.dart';
import '../../theme/app_colors.dart';
import '../../theme/tokens.dart';
import '../export/open_export_directory.dart';
import 'project_name_dialog.dart';

/// 在系统文件管理器中打开目录，或高亮选中指定文件。
Future<void> revealProjectPath(
  BuildContext context,
  String path, {
  bool selectFile = false,
}) async {
  if (path.isEmpty) return;
  if (selectFile) {
    final parent = File(path).parent.path;
    await openExportDirectory(context, parent, targetPath: path);
  } else {
    await openExportDirectory(context, path);
  }
}

/// 统一的项目详情与空间管理弹窗。
///
/// 顶部「继续上次」`ⓘ` 与下方「最近项目」卡片 `··· → 项目详情` 共用此弹窗。
class ProjectInfoDialog extends StatefulWidget {
  const ProjectInfoDialog({
    super.key,
    required this.projectRoot,
    required this.initialName,
    required this.onLoadDetails,
    required this.onRename,
    required this.onCleanCache,
    required this.onRelinkVideo,
    this.isAnalyzing = false,
    this.initialDetails,
    this.onRevealPath,
    this.onPickVideoFile,
  });

  final String projectRoot;
  final String initialName;
  final Future<Map<String, dynamic>> Function() onLoadDetails;
  final Future<bool> Function(String name) onRename;
  final Future<Map<String, dynamic>> Function() onCleanCache;
  final Future<Map<String, dynamic>> Function(String videoId, String newPath)
  onRelinkVideo;
  final bool isAnalyzing;
  final Map<String, dynamic>? initialDetails;
  final Future<void> Function(String path, {bool selectFile})? onRevealPath;
  final Future<String?> Function()? onPickVideoFile;

  static Future<void> show(
    BuildContext context, {
    required String projectRoot,
    required String initialName,
    required Future<Map<String, dynamic>> Function() onLoadDetails,
    required Future<bool> Function(String name) onRename,
    required Future<Map<String, dynamic>> Function() onCleanCache,
    required Future<Map<String, dynamic>> Function(
      String videoId,
      String newPath,
    )
    onRelinkVideo,
    bool isAnalyzing = false,
    Map<String, dynamic>? initialDetails,
    Future<void> Function(String path, {bool selectFile})? onRevealPath,
    Future<String?> Function()? onPickVideoFile,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ProjectInfoDialog(
        projectRoot: projectRoot,
        initialName: initialName,
        onLoadDetails: onLoadDetails,
        onRename: onRename,
        onCleanCache: onCleanCache,
        onRelinkVideo: onRelinkVideo,
        isAnalyzing: isAnalyzing,
        initialDetails: initialDetails,
        onRevealPath: onRevealPath,
        onPickVideoFile: onPickVideoFile,
      ),
    );
  }

  @override
  State<ProjectInfoDialog> createState() => _ProjectInfoDialogState();
}

class _ProjectInfoDialogState extends State<ProjectInfoDialog> {
  Map<String, dynamic>? _details;
  late String _name = widget.initialName;
  bool _loading = false;
  bool _cleaning = false;
  String? _relinkingVideoId;
  bool _expandVideos = false;
  String? _loadError;
  String? _feedback;
  bool _feedbackIsError = false;

  @override
  void initState() {
    super.initState();
    _details = widget.initialDetails;
    if (_details == null) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final result = await widget.onLoadDetails();
      if (!mounted) return;
      final project = _map(result['project']);
      final fetchedName = project['name']?.toString();
      setState(() {
        _details = result;
        if (fetchedName != null && fetchedName.trim().isNotEmpty) {
          _name = fetchedName;
        }
        _loading = false;
      });
    } catch (error) {
      appLog('warn', 'project_info_dialog', '读取项目详情失败: $error');
      if (!mounted) return;
      setState(() {
        _loadError = '$error';
        _loading = false;
      });
    }
  }

  Future<void> _copyPath(String path, BheLocalizations? l10n) async {
    if (path.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: path));
    if (!mounted) return;
    setState(() {
      _feedback = l10n?.projectInfoCopied ?? '已复制路径';
      _feedbackIsError = false;
    });
  }

  Future<void> _reveal(String path, {bool selectFile = false}) async {
    if (path.isEmpty) return;
    final handler = widget.onRevealPath;
    if (handler != null) {
      await handler(path, selectFile: selectFile);
      return;
    }
    await revealProjectPath(context, path, selectFile: selectFile);
  }

  Future<void> _handleRename() async {
    final renamed = await showProjectNameDialog(
      context,
      initialName: _name,
      onSubmit: widget.onRename,
    );
    if (renamed != null && mounted) {
      setState(() => _name = renamed);
    }
  }

  Future<void> _handleRelink(String videoId, BheLocalizations? l10n) async {
    final picker = widget.onPickVideoFile;
    String? pickedPath;
    if (picker != null) {
      pickedPath = await picker();
    } else {
      final group = XTypeGroup(
        label: context.bheText('视频'),
        extensions: const ['mp4', 'mov', 'm4v', 'avi', 'mkv'],
      );
      final file = await openFile(acceptedTypeGroups: [group]);
      pickedPath = file?.path;
    }
    if (pickedPath == null || pickedPath.isEmpty || !mounted) return;
    setState(() {
      _relinkingVideoId = videoId;
      _feedback = null;
    });
    try {
      final updated = await widget.onRelinkVideo(videoId, pickedPath);
      if (!mounted) return;
      setState(() {
        if (updated.containsKey('videos') && updated.containsKey('storage')) {
          _details = updated;
        }
        _relinkingVideoId = null;
        _feedback = l10n?.projectInfoRelinkSuccess ?? '已重新定位原视频';
        _feedbackIsError = false;
      });
      if (!updated.containsKey('videos')) {
        await _load();
      }
    } catch (error) {
      appLog('warn', 'project_info_dialog', '重新定位失败: $error');
      if (!mounted) return;
      final isSourceChanged =
          (error is EngineException && error.code == 'VIDEO_SOURCE_CHANGED') ||
          error.toString().contains('VIDEO_SOURCE_CHANGED');
      setState(() {
        _relinkingVideoId = null;
        _feedback = isSourceChanged
            ? (l10n?.projectInfoRelinkSourceChanged ??
                  '所选文件不是该项目原来的视频，请重新选择原视频文件；如果要换新视频，请新建项目。')
            : (l10n?.projectInfoRelinkFailed('$error') ?? '重新定位失败：$error');
        _feedbackIsError = true;
      });
    }
  }

  Future<void> _confirmAndClean(
    BheLocalizations? l10n,
    int cleanableBytes,
    bool hasMissingVideo,
  ) async {
    final sizeText = formatStorageBytes(cleanableBytes);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final dc = AppColors.of(dialogContext);
        final dTheme = Theme.of(dialogContext);
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          title: Text(
            l10n?.projectInfoCleanConfirmTitle ?? '清理预览缓存？',
            style: dTheme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n?.projectInfoCleanConfirmBody(sizeText) ??
                      '将清理可释放的缓存文件（约 $sizeText），不会删除审核记录、投篮人分组和已导出成品。需要看预览时会自动重建。',
                  style: dTheme.textTheme.bodyMedium?.copyWith(
                    color: dc.textSecondary,
                    height: 1.5,
                  ),
                ),
                if (hasMissingVideo) ...[
                  const SizedBox(height: Spacing.md),
                  Container(
                    key: const Key('clean-cache-missing-warning'),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: dc.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: dc.warning.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          LucideIcons.triangleAlert,
                          size: 16,
                          color: dc.warning,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n?.projectInfoCleanConfirmMissingWarning ??
                                '检测到原视频已移位：清理本地预览后，在重新定位原视频前将无法回看缓存片段。',
                            style: dTheme.textTheme.bodySmall?.copyWith(
                              color: dc.warning,
                              fontWeight: FontWeight.w500,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l10n?.cancel ?? '取消'),
            ),
            FilledButton.tonal(
              key: const Key('confirm-clean-cache-btn'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l10n?.projectInfoCleanConfirmAction ?? '确认清理'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _cleaning = true;
      _feedback = null;
    });
    try {
      final result = await widget.onCleanCache();
      if (!mounted) return;
      final freed = _int(result['freed_bytes']);
      final nextStorage = result['storage'];
      setState(() {
        _cleaning = false;
        if (_details != null && nextStorage is Map) {
          _details = {
            ..._details!,
            'storage': nextStorage.cast<String, dynamic>(),
          };
        }
        _feedback =
            l10n?.projectInfoCleanSuccess(formatStorageBytes(freed)) ??
            '已清理预览缓存，释放 ${formatStorageBytes(freed)}';
        _feedbackIsError = false;
      });
    } catch (error) {
      appLog('warn', 'project_info_dialog', '清理缓存失败: $error');
      if (!mounted) return;
      setState(() {
        _cleaning = false;
        _feedback =
            l10n?.projectInfoCleanFailed('$error') ?? '清理缓存失败：$error';
        _feedbackIsError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final details = _details;
    final project = _map(details?['project']);
    final videos = _listOfMaps(details?['videos']);
    final analysis = _map(details?['analysis']);
    final candidates = _map(details?['candidates']);
    final shooter = _map(details?['shooter']);
    final storage = _map(details?['storage']);
    final exports = _listOfMaps(details?['recent_exports']);

    final hasMissingVideo = videos.any((v) => v['exists'] == false);
    final hdrLabel = _firstHdrLabel(videos, l10n);
    final createdAt = _parseDate(project['created_at']);
    final updatedAt = _parseDate(project['updated_at']);
    final totalBytes = _int(storage['total_bytes']);
    final isBusy = widget.isAnalyzing || storage['is_busy'] == true;

    final statusBadge = _resolveStatusBadge(
      l10n: l10n,
      c: c,
      isAnalyzing: widget.isAnalyzing || analysis['state'] == 'running',
      hasMissingVideo: hasMissingVideo,
      hasExports: exports.isNotEmpty,
      totalCandidates: _int(candidates['total']),
    );

    return Dialog(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: c.borderStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 740),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 顶栏
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 10, 10),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.border)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                _name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: Icon(
                                LucideIcons.pencil,
                                size: 14,
                                color: c.textTertiary,
                              ),
                              tooltip: l10n?.renameProject ?? '重命名项目',
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.all(4),
                              constraints: const BoxConstraints(
                                minWidth: 26,
                                minHeight: 26,
                              ),
                              onPressed: _handleRename,
                            ),
                            if (details != null) ...[
                              const SizedBox(width: 4),
                              _PillBadge(
                                label: statusBadge.$1,
                                color: statusBadge.$2,
                              ),
                            ],
                            if (hdrLabel != null) ...[
                              const SizedBox(width: 6),
                              _PillBadge(label: hdrLabel, color: c.amber),
                            ],
                          ],
                        ),
                        if (createdAt != null && updatedAt != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            '${l10n?.projectInfoMetaCreatedUpdated(_formatDateTime(createdAt), _formatDateTime(updatedAt)) ?? '创建于 ${_formatDateTime(createdAt)} · 更新于 ${_formatDateTime(updatedAt)}'}'
                            '${totalBytes > 0 ? ' · ${formatStorageBytes(totalBytes)}' : ''}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: c.textTertiary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(LucideIcons.x, size: 18, color: c.textTertiary),
                    tooltip: l10n?.close ?? '关闭',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // 内联操作反馈条
            if (_feedback != null)
              Container(
                key: const Key('project-info-feedback'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: (_feedbackIsError ? c.error : c.success).withValues(
                    alpha: 0.10,
                  ),
                  border: Border(bottom: BorderSide(color: c.border)),
                ),
                child: Row(
                  children: [
                    Icon(
                      _feedbackIsError
                          ? LucideIcons.circleAlert
                          : LucideIcons.circleCheck,
                      size: 15,
                      color: _feedbackIsError ? c.error : c.success,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _feedback!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: _feedbackIsError ? c.error : c.success,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // 主体可滚动内容
            Flexible(
              child: _loading && details == null
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 64),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(height: Spacing.md),
                            Text(
                              l10n?.projectInfoLoading ?? '正在读取项目详情…',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _loadError != null && details == null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n?.projectInfoLoadFailed(_loadError!) ??
                            '读取项目详情失败：$_loadError',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: c.error,
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSourceSection(context, c, theme, l10n, videos),
                          const SizedBox(height: 11),
                          _buildAnalysisSection(
                            context,
                            c,
                            theme,
                            l10n,
                            analysis,
                            candidates,
                            shooter,
                          ),
                          const SizedBox(height: 11),
                          _buildStorageSection(
                            context,
                            c,
                            theme,
                            l10n,
                            storage,
                            exports,
                            hasMissingVideo: hasMissingVideo,
                            isBusy: isBusy,
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSourceSection(
    BuildContext context,
    AppColors c,
    ThemeData theme,
    BheLocalizations? l10n,
    List<Map<String, dynamic>> videos,
  ) {
    final primary = videos.isNotEmpty ? videos.first : null;
    final primaryExists = primary?['exists'] != false;
    final title = videos.length > 1
        ? (l10n?.projectInfoSourceCount(videos.length) ??
              '原视频信息（共 ${videos.length} 段）')
        : (l10n?.projectInfoSourceSection ?? '原视频信息');
    final trailing = primary == null
        ? ''
        : primaryExists
        ? _videoSpecLine(primary, l10n)
        : (l10n?.projectInfoSourceMissingShort ?? '原路径未找到文件');

    final visibleVideos = _expandVideos || videos.length <= 1
        ? videos
        : [videos.first];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(title: title, trailing: trailing),
        const SizedBox(height: 5),
        Container(
          decoration: BoxDecoration(
            color: c.surface2.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: c.border),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < visibleVideos.length; i++) ...[
                if (i > 0) ...[
                  const SizedBox(height: 10),
                  Divider(height: 1, color: c.border),
                  const SizedBox(height: 10),
                ],
                _buildVideoEntry(
                  context,
                  c,
                  theme,
                  l10n,
                  visibleVideos[i],
                  showIndex: videos.length > 1 ? i + 1 : null,
                ),
              ],
              if (videos.length > 1) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () =>
                        setState(() => _expandVideos = !_expandVideos),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(
                      _expandVideos
                          ? LucideIcons.chevronUp
                          : LucideIcons.chevronDown,
                      size: 14,
                    ),
                    label: Text(
                      _expandVideos
                          ? (l10n?.projectInfoCollapseVideos ?? '收起')
                          : (l10n?.projectInfoExpandVideos(videos.length) ??
                                '展开查看全部 ${videos.length} 段'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: c.data,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVideoEntry(
    BuildContext context,
    AppColors c,
    ThemeData theme,
    BheLocalizations? l10n,
    Map<String, dynamic> video, {
    int? showIndex,
  }) {
    final videoId = video['id']?.toString() ?? '';
    final sourcePath = video['source_path']?.toString() ?? '';
    final exists = video['exists'] != false;
    final relinking = _relinkingVideoId == videoId;
    final codecLine = _codecAndColorLine(video, l10n);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!exists) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            margin: const EdgeInsets.only(bottom: 7),
            decoration: BoxDecoration(
              color: c.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: c.warning.withValues(alpha: 0.35)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.triangleAlert, size: 15, color: c.warning),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n?.projectInfoSourceMovedTitle ?? '原视频已移位',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: c.warning,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n?.projectInfoSourceMovedDesc ??
                            '原视频已被移动或删除；仍可查看已有分析记录，重新定位后即可恢复播放与导出。',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: c.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (showIndex != null) ...[
          Text(
            '#$showIndex · ${_videoSpecLine(video, l10n)}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: c.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
        ],
        _PathActionRow(
          path: sourcePath,
          missing: !exists,
          primaryLabel: exists
              ? (l10n?.projectInfoOpenLocation ?? '打开位置')
              : (l10n?.projectInfoRelink ?? '重新定位'),
          primaryHighlight: !exists,
          primaryBusy: relinking,
          onPrimary: sourcePath.isEmpty
              ? null
              : exists
              ? () => _reveal(sourcePath, selectFile: true)
              : () => _handleRelink(videoId, l10n),
          copyLabel: l10n?.projectInfoCopyPath ?? '复制路径',
          onCopy: sourcePath.isEmpty ? null : () => _copyPath(sourcePath, l10n),
        ),
        if (exists && codecLine != null) ...[
          const SizedBox(height: 6),
          Text(
            codecLine,
            style: theme.textTheme.labelSmall?.copyWith(color: c.textTertiary),
          ),
        ],
      ],
    );
  }

  Widget _buildAnalysisSection(
    BuildContext context,
    AppColors c,
    ThemeData theme,
    BheLocalizations? l10n,
    Map<String, dynamic> analysis,
    Map<String, dynamic> candidates,
    Map<String, dynamic> shooter,
  ) {
    final modeRaw = analysis['mode']?.toString() ?? 'standard';
    final modeLabel = modeRaw == 'fast'
        ? (l10n?.projectInfoAnalysisModeFast ?? '快速分析')
        : (l10n?.projectInfoAnalysisModeStandard ?? '标准分析');
    final elapsedMs = _nullableInt(analysis['elapsed_ms']);
    final finishedAt = _parseDate(analysis['finished_at']);
    final deviceRaw = analysis['device']?.toString().trim().toLowerCase();
    final accelerated = analysis['accelerated'];
    final isGpu =
        accelerated == true ||
        (deviceRaw != null &&
            const {'cuda', 'mps', 'dml', 'coreml'}.contains(deviceRaw));
    final isCpu = accelerated == false || deviceRaw == 'cpu';
    final deviceLabel = isGpu
        ? (l10n?.projectInfoGpuAccelerated ?? 'GPU 加速')
        : isCpu
        ? (l10n?.projectInfoCpuMode ?? 'CPU 模式')
        : (l10n?.projectInfoNotRecorded ?? '未记录');
    final deviceDisplay = isGpu && deviceRaw != null && deviceRaw.isNotEmpty
        ? '$deviceLabel (${deviceRaw.toUpperCase()})'
        : deviceLabel;

    final total = _int(candidates['total']);
    final must = _int(candidates['must']);
    final suspect = _int(candidates['suspect']);
    final excluded = _int(candidates['excluded']);
    final nonShot = _int(candidates['non_shot']);
    final reviewed = _int(candidates['reviewed']);

    final shooterHasRun = shooter['has_run'] == true;
    final shooterGroups = _int(shooter['group_count']);
    final shooterPending = _int(shooter['pending_count']);
    final shooterElapsed = _nullableInt(shooter['elapsed_ms']);
    final shooterSummary = !shooterHasRun && shooterGroups == 0
        ? (l10n?.projectInfoShooterNotRun ?? '尚未运行投篮人分组')
        : shooterElapsed != null && shooterElapsed > 0
        ? (l10n?.projectInfoShooterSummaryWithTime(
                shooterGroups,
                shooterPending,
                _formatDuration(shooterElapsed),
              ) ??
              '已分 $shooterGroups 组 · $shooterPending 段待辨认 · 用时 ${_formatDuration(shooterElapsed)}')
        : (l10n?.projectInfoShooterSummary(shooterGroups, shooterPending) ??
              '已分 $shooterGroups 组 · $shooterPending 段待辨认');
    final rosterName = shooter['roster_name']?.toString().trim();
    final rosterDisplay = (rosterName != null && rosterName.isNotEmpty)
        ? rosterName
        : (l10n?.projectInfoNoRoster ?? '未选名单');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: l10n?.projectInfoAnalysisSection ?? '分析与识别记录',
          trailingWidget: (isGpu || isCpu)
              ? _PillBadge(
                  label: deviceLabel,
                  color: isGpu ? c.data : c.textTertiary,
                )
              : null,
        ),
        const SizedBox(height: 5),
        Container(
          decoration: BoxDecoration(
            color: c.surface2.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: c.border),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _KvItem(
                      label: l10n?.projectInfoAnalysisModeLabel ?? '分析模式',
                      value: modeLabel,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _KvItem(
                      label: l10n?.projectInfoAnalysisDurationLabel ?? '分析耗时',
                      value: elapsedMs != null && elapsedMs > 0
                          ? _formatDuration(elapsedMs)
                          : (l10n?.projectInfoNotRecorded ?? '未记录'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  Expanded(
                    child: _KvItem(
                      label: l10n?.projectInfoAnalysisCompletedLabel ?? '完成时间',
                      value: finishedAt != null
                          ? _formatDateTime(finishedAt)
                          : (l10n?.projectInfoNotRecorded ?? '未记录'),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _KvItem(
                      label: l10n?.projectInfoAnalysisDeviceLabel ?? '加速设备',
                      value: deviceDisplay,
                      muted: !isGpu && !isCpu,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 5,
                children: [
                  _StatChip(
                    label: l10n?.projectInfoClipsTotal(total) ?? '共 $total 段',
                  ),
                  _StatChip(
                    label: l10n?.projectInfoClipsGoals(must) ?? '进球 $must',
                    accent: must > 0 ? c.goal : null,
                  ),
                  _StatChip(
                    label:
                        l10n?.projectInfoClipsSuspect(suspect) ?? '疑似 $suspect',
                    accent: suspect > 0 ? c.pending : null,
                  ),
                  _StatChip(
                    label:
                        l10n?.projectInfoClipsExcluded(excluded) ??
                        '未进 $excluded',
                  ),
                  if (nonShot > 0)
                    _StatChip(
                      label:
                          l10n?.projectInfoClipsNonShot(nonShot) ??
                          '非投篮 $nonShot',
                    ),
                  _StatChip(
                    label:
                        l10n?.projectInfoClipsReviewed(reviewed) ??
                        '已审 $reviewed',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Divider(height: 1, color: c.border),
              const SizedBox(height: 7),
              Row(
                children: [
                  Expanded(
                    child: _KvItem(
                      label: l10n?.projectInfoShooterLabel ?? '投篮人分组',
                      value: shooterSummary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _KvItem(
                      label: l10n?.projectInfoRosterLabel ?? '本场名单',
                      value: rosterDisplay,
                      muted: rosterName == null || rosterName.isEmpty,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStorageSection(
    BuildContext context,
    AppColors c,
    ThemeData theme,
    BheLocalizations? l10n,
    Map<String, dynamic> storage,
    List<Map<String, dynamic>> exports, {
    required bool hasMissingVideo,
    required bool isBusy,
  }) {
    final dataRoot = storage['project_root']?.toString().isNotEmpty == true
        ? storage['project_root'].toString()
        : widget.projectRoot;
    final cleanableBytes = _int(storage['cleanable_bytes']);
    final proxiesBytes = _int(storage['proxies']);
    final portraitBytes = _int(storage['portrait_previews']);
    final previewsBytes = _int(storage['previews']);
    final detectionsBytes = _int(storage['detections']);
    final dbBytes = _int(storage['project_db']);
    final shooterBytes = _int(storage['shooter_assets']);
    final exportsBytes = _int(storage['exports']);
    final retainedBytes = dbBytes + shooterBytes + exportsBytes;
    final canClean = !isBusy && cleanableBytes > 0 && !_cleaning;
    final latestExport = exports.isNotEmpty ? exports.first : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: l10n?.projectInfoStorageSection ?? '项目数据与空间占用',
          trailing: l10n?.projectInfoStorageNote ?? '不删除原视频',
        ),
        const SizedBox(height: 5),
        Container(
          decoration: BoxDecoration(
            color: c.surface2.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: c.border),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PathActionRow(
                path: dataRoot,
                missing: false,
                primaryLabel: l10n?.projectInfoOpenDataDir ?? '打开目录',
                onPrimary: dataRoot.isEmpty ? null : () => _reveal(dataRoot),
                copyLabel: l10n?.projectInfoCopyPath ?? '复制路径',
                onCopy: dataRoot.isEmpty
                    ? null
                    : () => _copyPath(dataRoot, l10n),
              ),
              const SizedBox(height: 7),
              // 可清理 vs 安全保留 对比
              _StorageBreakdownRow(
                label: l10n?.projectInfoCleanableLabel ?? '可清理缓存',
                total: formatStorageBytes(cleanableBytes),
                detail:
                    l10n?.projectInfoCleanableBreakdown(
                      formatStorageBytes(proxiesBytes),
                      formatStorageBytes(portraitBytes),
                      formatStorageBytes(previewsBytes),
                      formatStorageBytes(detectionsBytes),
                    ) ??
                    '代理视频 ${formatStorageBytes(proxiesBytes)} · '
                        '竖屏预览 ${formatStorageBytes(portraitBytes)} · '
                        '审核预览 ${formatStorageBytes(previewsBytes)} · '
                        '中间检测 ${formatStorageBytes(detectionsBytes)}',
                accent: cleanableBytes > 0 ? c.amber : c.textTertiary,
              ),
              const SizedBox(height: 5),
              _StorageBreakdownRow(
                label: l10n?.projectInfoRetainedLabel ?? '安全保留',
                total: formatStorageBytes(retainedBytes),
                detail:
                    l10n?.projectInfoRetainedBreakdown(
                      formatStorageBytes(dbBytes),
                      formatStorageBytes(shooterBytes),
                      formatStorageBytes(exportsBytes),
                    ) ??
                    '数据库 ${formatStorageBytes(dbBytes)} · '
                        '投篮人图 ${formatStorageBytes(shooterBytes)} · '
                        '已导出成品 ${formatStorageBytes(exportsBytes)}',
                accent: c.goal,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    key: const Key('clean-preview-cache-btn'),
                    onPressed: canClean
                        ? () => _confirmAndClean(
                            l10n,
                            cleanableBytes,
                            hasMissingVideo,
                          )
                        : null,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                      side: BorderSide(
                        color: canClean ? c.borderStrong : c.border,
                      ),
                    ),
                    icon: _cleaning
                        ? const SizedBox(
                            width: 13,
                            height: 13,
                            child: CircularProgressIndicator(strokeWidth: 1.8),
                          )
                        : const Icon(LucideIcons.trash2, size: 13),
                    label: Text(
                      l10n?.projectInfoCleanCacheButton(
                            formatStorageBytes(cleanableBytes),
                          ) ??
                          '清理预览缓存（可释放 ${formatStorageBytes(cleanableBytes)}）',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: canClean ? c.textPrimary : c.textTertiary,
                      ),
                    ),
                  ),
                  if (isBusy) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n?.projectInfoCleanCacheBusy ?? '任务运行中，暂不可清理',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: c.warning,
                        ),
                      ),
                    ),
                  ] else if (cleanableBytes == 0) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n?.projectInfoCleanCacheZero ?? '暂无可清理缓存',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: c.textTertiary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Divider(height: 1, color: c.border),
              const SizedBox(height: 6),
              if (latestExport != null)
                _buildLatestExportRow(c, theme, l10n, latestExport)
              else
                Text(
                  l10n?.projectInfoNoExports ?? '暂无导出记录',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: c.textTertiary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLatestExportRow(
    AppColors c,
    ThemeData theme,
    BheLocalizations? l10n,
    Map<String, dynamic> exportItem,
  ) {
    final mode = _exportModeLabel(exportItem, l10n);
    final count = _int(exportItem['candidate_count']);
    final size = formatStorageBytes(_int(exportItem['file_size_bytes']));
    final createdAt = _parseDate(exportItem['created_at']);
    final timeText = createdAt != null ? _formatShortDateTime(createdAt) : '—';
    final outPath = exportItem['output_path']?.toString() ?? '';
    final outExists = exportItem['output_exists'] != false && outPath.isNotEmpty;

    return Row(
      children: [
        Expanded(
          child: Text(
            l10n?.projectInfoRecentExport(mode, count, size, timeText) ??
                '最近导出：$mode · $count 段 · $size · $timeText',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: c.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(width: 8),
        _SmallButton(
          label: l10n?.projectInfoOpenLocation ?? '打开位置',
          onPressed: outExists
              ? () => _reveal(outPath, selectFile: true)
              : null,
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.trailing,
    this.trailingWidget,
  });

  final String title;
  final String? trailing;
  final Widget? trailingWidget;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    return Row(
      children: [
        Text(
          title,
          style: theme.textTheme.labelSmall?.copyWith(
            color: c.textTertiary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 12),
        if (trailingWidget != null)
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: trailingWidget!,
            ),
          )
        else if (trailing != null && trailing!.isNotEmpty)
          Expanded(
            child: Text(
              trailing!,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: c.textTertiary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
      ],
    );
  }
}

class _PathActionRow extends StatelessWidget {
  const _PathActionRow({
    required this.path,
    required this.missing,
    required this.primaryLabel,
    required this.onPrimary,
    required this.copyLabel,
    required this.onCopy,
    this.primaryHighlight = false,
    this.primaryBusy = false,
  });

  final String path;
  final bool missing;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String copyLabel;
  final VoidCallback? onCopy;
  final bool primaryHighlight;
  final bool primaryBusy;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Tooltip(
              message: path,
              child: Text(
                path.isEmpty ? '—' : path,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'Menlo',
                  fontFamilyFallback: const [
                    'SF Mono',
                    'Consolas',
                    'monospace',
                    'Inter',
                    'Roboto',
                  ],
                  fontSize: 11.5,
                  color: missing ? c.error : c.textSecondary,
                  decoration: missing ? TextDecoration.lineThrough : null,
                  decorationColor: missing ? c.error : null,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _SmallButton(
            label: primaryLabel,
            highlight: primaryHighlight,
            busy: primaryBusy,
            onPressed: onPrimary,
          ),
          const SizedBox(width: 5),
          _SmallButton(label: copyLabel, onPressed: onCopy),
        ],
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.label,
    required this.onPressed,
    this.highlight = false,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool highlight;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final disabled = onPressed == null || busy;
    final bg = highlight
        ? c.orange.withValues(alpha: 0.16)
        : c.surface2.withValues(alpha: 0.7);
    final border = highlight
        ? c.orange.withValues(alpha: 0.42)
        : c.borderStrong;
    final fg = disabled
        ? c.textTertiary
        : highlight
        ? c.orange
        : c.textPrimary;
    return Material(
      color: disabled ? c.surface2.withValues(alpha: 0.35) : bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(5),
        side: BorderSide(color: disabled ? c.border : border),
      ),
      child: InkWell(
        onTap: disabled ? null : onPressed,
        borderRadius: BorderRadius.circular(5),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: busy
              ? const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(strokeWidth: 1.5),
                )
              : Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: fg,
                  ),
                ),
        ),
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(CsRadius.xs),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _KvItem extends StatelessWidget {
  const _KvItem({required this.label, required this.value, this.muted = false});

  final String label;
  final String value;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(color: c.textTertiary),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: muted ? c.textTertiary : c.textPrimary,
            fontWeight: FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, this.accent});

  final String label;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: accent != null
            ? accent!.withValues(alpha: 0.12)
            : c.surface,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: accent != null ? accent!.withValues(alpha: 0.28) : c.border,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: accent ?? c.textSecondary,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _StorageBreakdownRow extends StatelessWidget {
  const _StorageBreakdownRow({
    required this.label,
    required this.total,
    required this.detail,
    required this.accent,
  });

  final String label;
  final String total;
  final String detail;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                total,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            detail,
            style: theme.textTheme.labelSmall?.copyWith(
              color: c.textTertiary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

(String, Color) _resolveStatusBadge({
  required BheLocalizations? l10n,
  required AppColors c,
  required bool isAnalyzing,
  required bool hasMissingVideo,
  required bool hasExports,
  required int totalCandidates,
}) {
  if (isAnalyzing) {
    return (l10n?.projectInfoStatusAnalyzing ?? '分析中', c.warning);
  }
  if (hasMissingVideo) {
    return (l10n?.projectInfoStatusMissing ?? '原视频缺失', c.warning);
  }
  if (hasExports) {
    return (l10n?.projectInfoStatusExported ?? '已导出', c.success);
  }
  if (totalCandidates > 0) {
    return (l10n?.projectInfoStatusPending ?? '待审核', c.goal);
  }
  return (l10n?.projectInfoStatusEmpty ?? '暂无片段', c.textTertiary);
}

String? _firstHdrLabel(
  List<Map<String, dynamic>> videos,
  BheLocalizations? l10n,
) {
  for (final video in videos) {
    final raw = video['hdr_label']?.toString().trim();
    if (raw == null || raw.isEmpty || raw == 'SDR') continue;
    return _localizeHdrLabel(raw, l10n);
  }
  return null;
}

String _localizeHdrLabel(String raw, BheLocalizations? l10n) {
  if (raw == '杜比视界') {
    return l10n?.projectInfoColorDolbyVision ?? '杜比视界';
  }
  return raw;
}

String _videoSpecLine(Map<String, dynamic> video, BheLocalizations? l10n) {
  final parts = <String>[];
  final w = _int(video['width']);
  final h = _int(video['height']);
  if (w > 0 && h > 0) {
    final orient = h > w
        ? (l10n?.projectInfoPortrait ?? '竖屏')
        : (l10n?.projectInfoLandscape ?? '横屏');
    parts.add('$w×$h $orient');
  }
  final userRotation = _int(video['user_rotation']);
  if (userRotation == 90 || userRotation == 180 || userRotation == 270) {
    parts.add(l10n?.projectInfoRotated(userRotation) ?? '旋转 $userRotation°');
  }
  final fps = video['fps'];
  if (fps is num && fps > 0) {
    final fpsText = (fps - fps.roundToDouble()).abs() < 0.05
        ? '${fps.round()}'
        : fps.toStringAsFixed(1);
    parts.add('$fpsText fps');
  }
  final durationMs = _int(video['duration_ms']);
  if (durationMs > 0) {
    parts.add(_formatDuration(durationMs));
  }
  final sizeBytes = _int(video['source_size_bytes']);
  if (sizeBytes > 0) {
    parts.add(formatStorageBytes(sizeBytes));
  }
  return parts.join(' · ');
}

String? _codecAndColorLine(Map<String, dynamic> video, BheLocalizations? l10n) {
  final codecRaw = video['video_codec']?.toString().trim().toLowerCase();
  final pixFmt = video['pix_fmt']?.toString().trim().toLowerCase() ?? '';
  final is10Bit = pixFmt.contains('10');
  final codec = switch (codecRaw) {
    'hevc' || 'h265' => is10Bit ? 'H.265 10bit' : 'H.265',
    'h264' || 'avc' => is10Bit ? 'H.264 10bit' : 'H.264',
    'av1' => is10Bit ? 'AV1 10bit' : 'AV1',
    null || '' => null,
    _ => codecRaw.toUpperCase(),
  };
  final hdrRaw = video['hdr_label']?.toString().trim();
  final color = (hdrRaw != null && hdrRaw.isNotEmpty)
      ? _localizeHdrLabel(hdrRaw, l10n)
      : null;
  if (codec != null && color != null) {
    return l10n?.projectInfoCodecColor(codec, color) ??
        '编码：$codec · 色彩：$color';
  }
  if (codec != null) {
    return l10n?.projectInfoCodecOnly(codec) ?? '编码：$codec';
  }
  return null;
}

String _exportModeLabel(Map<String, dynamic> item, BheLocalizations? l10n) {
  final mode = item['mode']?.toString();
  final scope = item['player_scope']?.toString();
  return switch (mode) {
    'merge' => l10n?.projectInfoExportModeMerge ?? '合并导出',
    'merge_by_player' when scope == 'shooter' =>
      l10n?.projectInfoExportModeByShooter ?? '按投篮人导出',
    'merge_by_player' => l10n?.projectInfoExportModeByTag ?? '按标签导出',
    _ => l10n?.projectInfoExportModeSeparate ?? '分别导出',
  };
}

String formatStorageBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(bytes < 10 * 1024 ? 1 : 0)} KB';
  }
  if (bytes < 1024 * 1024 * 1024) {
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(mb < 10 ? 1 : 0)} MB';
  }
  final gb = bytes / (1024 * 1024 * 1024);
  return '${gb.toStringAsFixed(2)} GB';
}

Map<String, dynamic> _map(Object? value) =>
    value is Map ? value.cast<String, dynamic>() : const <String, dynamic>{};

List<Map<String, dynamic>> _listOfMaps(Object? value) => value is List
    ? [
        for (final item in value)
          if (item is Map) item.cast<String, dynamic>(),
      ]
    : const <Map<String, dynamic>>[];

int _int(Object? value) => value is num
    ? value.toInt()
    : int.tryParse(value?.toString() ?? '') ?? 0;

int? _nullableInt(Object? value) => value is num
    ? value.toInt()
    : (value == null ? null : int.tryParse(value.toString()));

DateTime? _parseDate(Object? value) {
  final raw = value?.toString();
  if (raw == null || raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toLocal();
}

String _formatDateTime(DateTime value) =>
    '${value.year}-${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')} '
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';

String _formatShortDateTime(DateTime value) =>
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')} '
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';

String _formatDuration(int milliseconds) {
  if (milliseconds <= 0) return '00:00';
  final total = milliseconds ~/ 1000;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final seconds = total % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
}
