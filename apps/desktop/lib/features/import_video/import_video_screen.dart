import '../../core/app_diagnostics.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:bhe_filming_guide/bhe_filming_guide.dart';
import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../components/cs_button.dart';
import '../../components/onboarding_guide.dart';
import '../home/relink_video_dialogs.dart';
import 'hoop_example.dart';
import '../../providers/onboarding_provider.dart';
import '../../components/cs_empty_state.dart';
import '../../core/engine_session.dart';
import '../../core/project_session.dart';
import '../../core/roi_geometry.dart';
import '../../core/video_orientation.dart';
import '../../core/video_segments.dart';
import '../../providers/notice_provider.dart';
import '../../providers/pending_import_provider.dart';
import '../../providers/player_groups_provider.dart';
import '../../providers/project_state.dart';
import '../../providers/shooter_grouping.dart';
import '../../providers/playback_coordinator.dart';
import '../../components/cs_banner.dart';
import '../../components/cs_progress_track.dart';
import '../../components/cs_spinner.dart';
import '../../theme/app_colors.dart';
import '../../theme/tokens.dart';
import '../review/media_readiness.dart';
import 'player_roster_picker.dart';
import '../../core/app_log.dart';
import '../../core/draft_flush_registry.dart';
import '../analysis_prepare.dart';

const _beforeSecondOptions = <int>[0, 1, 2, 3, 4, 5, 6, 8, 10, 12, 15];
const _afterSecondOptions = <int>[1, 2, 3, 4, 5, 6, 8, 10, 12, 15];

/// 全页面配置向导：视频 → 分析范围 → 检测区域 → 确认并开始分析。
///
/// 所有编辑先写入 workflowDraft，只有最后一步才写入项目生效配置并启动分析。
final _importGuideStepperKey = GlobalKey(debugLabel: 'import-guide-stepper');
final _importGuideBodyKey = GlobalKey(debugLabel: 'import-guide-body');
final _importGuideFooterKey = GlobalKey(debugLabel: 'import-guide-footer');
final _importGuideRoiKey = GlobalKey(debugLabel: 'import-guide-roi');
final _importGuideRegionKey = GlobalKey(debugLabel: 'import-guide-region');
final _importGuideModeKey = GlobalKey(debugLabel: 'import-guide-mode');
final _importGuideClipKey = GlobalKey(debugLabel: 'import-guide-clip');

class ImportVideoScreen extends ConsumerStatefulWidget {
  const ImportVideoScreen({super.key});

  @override
  ConsumerState<ImportVideoScreen> createState() => _ImportVideoScreenState();
}

class _ImportVideoScreenState extends ConsumerState<ImportVideoScreen> {
  static const _stepCount = 4;
  static const _fastAnalysisEnabled = bool.fromEnvironment(
    'ENABLE_FAST_ANALYSIS',
    defaultValue: true,
  );

  int _step = 0;
  bool _jumpToReviewWhenQueueDone = false;
  bool _draftLoaded = false;
  bool _applying = false;
  bool _rotating = false;
  bool _needsAutoRoiOnEnterDetection = false;
  bool _showExistingDraft = false;
  Timer? _rotatePreviewTimer;
  Rect? _roi;
  Rect? _netRoi;
  Rect? _hoopBbox;
  Rect? _autoRoi;
  Rect? _autoNetRoi;
  Rect? _autoHoopBbox;
  bool _netUserEdited = false;
  bool _editingNet = false;
  int _analysisStartMs = 0;
  bool _rangeTouched = false;
  int _analysisEndMs = 0;
  int _beforeSeconds = 3;
  int _afterSeconds = 1;
  String _analysisMode = 'standard';
  AnalysisPrepareOptions _prepare = const AnalysisPrepareOptions();
  Timer? _previewPlaybackTimer;
  bool _previewPlaying = false;
  PlayerRosterSelection? _roster;

  @override
  void initState() {
    super.initState();
    registerDraftFlush(_flushDraftForShutdown);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _restoreDraft();
      _takePendingImport();
    });
  }

  void _takePendingImport() {
    if (!mounted || ref.read(pendingImportProvider) == null) return;
    final paths = ref.read(pendingImportProvider.notifier).take();
    if (paths == null || paths.isEmpty) return;
    unawaited(
      paths.length == 1
          ? _importVideoPath(paths.single)
          : _importVideoPaths(paths),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.valuesOf(context).enabled) {
      _previewPlaybackTimer?.cancel();
      _previewPlaybackTimer = null;
      _previewPlaying = false;
    }
  }

  Future<void> _restoreDraft() async {
    if (!mounted || _draftLoaded) return;
    final state = ref.read(projectProvider);
    JsonMap? draft;
    try {
      draft =
          state.workflowDraft ??
          await ref.read(projectProvider.notifier).loadWorkflowDraft();
    } catch (error) {
      if (mounted) {
        ref
            .read(noticeProvider.notifier)
            .push(
              NoticeMessage(
                id: 'import-draft-${DateTime.now().microsecondsSinceEpoch}',
                severity: NoticeSeverity.error,
                title: '上次配置读取失败',
                description: context.bheText(error.toString()),
              ),
            );
      }
    }
    if (!mounted) return;
    _draftLoaded = true;
    final currentState = ref.read(projectProvider);
    if (currentState.video != null) {
      _syncFromState(currentState);
    }
    final draftVideoId = draft?['video_id']?.toString();
    if (draft != null &&
        draft.isNotEmpty &&
        currentState.video != null &&
        (draftVideoId == null ||
            draftVideoId == currentState.video?['id']?.toString())) {
      _applyDraftLocally(draft);
      appLog('info', 'import', '草稿 恢复 step=${draft['step'] ?? 0}');
      setState(() => _showExistingDraft = true);
      return;
    }
  }

  void _syncFromState(ProjectState state) {
    final video = state.video;
    if (video == null) return;
    final autoRoi = state.suggestedRoi;
    final autoHoopBbox = state.hoopBbox;
    final autoNetRoi = recommendedNetRoi(autoRoi, autoHoopBbox);
    if (autoRoi != null) {
      _autoRoi = autoRoi;
      _autoNetRoi = autoNetRoi;
      _autoHoopBbox = autoHoopBbox;
    }
    _roi = state.suggestedRoi;
    _netRoi = state.netRoi ?? recommendedNetRoi(_roi, state.hoopBbox);
    _netUserEdited = state.netRoi != null;
    _hoopBbox = state.hoopBbox;
    _editingNet = false;
    // 导入流程(含自动识别)在后台 await 期间用户可能已调整分析范围,
    // 完成后的状态同步不得覆盖用户手选的范围。
    if (!_rangeTouched) {
      _analysisStartMs = _analysisStart(state);
      _analysisEndMs = _analysisEnd(state);
    }
    _beforeSeconds = 3;
    _afterSeconds = 1;
    _analysisMode = state.analysisMode;
    if (_step == 0 && !state.multiVideo) _step = 1;
  }

  void _applyDraftLocally(JsonMap draft) {
    final roi = _rectFromJson(draft['roi']);
    final net = _rectFromJson(draft['net_roi']);
    final hoop = _rectFromJson(draft['hoop_bbox']);
    final autoRoi = _rectFromJson(draft['auto_roi']);
    final autoNetRoi = _rectFromJson(draft['auto_net_roi']);
    final autoHoopBbox = _rectFromJson(draft['auto_hoop_bbox']);
    final range = (draft['analysis_range'] as Map?)?.cast<String, dynamic>();
    final savedStep = (draft['step'] as num?)?.toInt() ?? 0;
    setState(() {
      _step = savedStep.clamp(0, _stepCount - 1);
      _roi = roi ?? _roi;
      _netRoi = net ?? _netRoi;
      _hoopBbox = hoop ?? _hoopBbox;
      _autoRoi = autoRoi ?? _autoRoi;
      _autoNetRoi = autoNetRoi ?? _autoNetRoi;
      _autoHoopBbox = autoHoopBbox ?? _autoHoopBbox;
      _analysisStartMs =
          (range?['start_ms'] as num?)?.toInt() ?? _analysisStartMs;
      _analysisEndMs = (range?['end_ms'] as num?)?.toInt() ?? _analysisEndMs;
      _beforeSeconds = _selectedSeconds(
        draft['before_seconds'],
        fallback: 6,
        options: _beforeSecondOptions,
      );
      _afterSeconds = _selectedSeconds(
        draft['after_seconds'],
        fallback: 3,
        options: _afterSecondOptions,
      );
      final mode = draft['analysis_mode']?.toString();
      _analysisMode = mode == 'fast' ? 'fast' : 'standard';
      final netSource = draft['net_roi_source']?.toString();
      _netUserEdited = netSource == null ? net != null : netSource == 'manual';
      // 草稿范围成为新基线,用户之后的调整重新生效。
      _rangeTouched = range?['start_ms'] != null || range?['end_ms'] != null;
    });
  }

  JsonMap _draft({int? step}) => {
    'version': 4,
    'video_id': ref.read(projectProvider).video?['id'],
    'step': step ?? _step,
    'analysis_range': {'start_ms': _analysisStartMs, 'end_ms': _analysisEndMs},
    'analysis_mode': _analysisMode,
    'before_seconds': _beforeSeconds,
    'after_seconds': _afterSeconds,
    'net_roi_source': _netUserEdited ? 'manual' : 'auto',
    ...?_rectMap('roi', _roi),
    ...?_rectMap('net_roi', _netRoi),
    ...?_rectMap('hoop_bbox', _hoopBbox),
    ...?_rectMap('auto_roi', _autoRoi),
    ...?_rectMap('auto_net_roi', _autoNetRoi),
    ...?_rectMap('auto_hoop_bbox', _autoHoopBbox),
  };

  JsonMap _backendDraft({int? step}) {
    return {
      'version': 4,
      'video_id': ref.read(projectProvider).video?['id'],
      'step': step ?? _step,
      'analysis_range': {
        'start_ms': _analysisStartMs,
        'end_ms': _analysisEndMs,
      },
      'analysis_mode': _analysisMode,
      'before_seconds': _beforeSeconds,
      'after_seconds': _afterSeconds,
      'net_roi_source': _netUserEdited ? 'manual' : 'auto',
      ...?_rectMap('roi', _roi),
      ...?_rectMap('net_roi', _netRoi),
      ...?_rectMap('hoop_bbox', _hoopBbox),
      ...?_rectMap('auto_roi', _autoRoi),
      ...?_rectMap('auto_net_roi', _autoNetRoi),
      ...?_rectMap('auto_hoop_bbox', _autoHoopBbox),
    };
  }

  /// 区域只记画布比例（两位小数），不记画面内容。
  static String _rectLog(Rect rect) =>
      'x=${(rect.left * 100).toStringAsFixed(1)}% y=${(rect.top * 100).toStringAsFixed(1)}% '
      'w=${(rect.width * 100).toStringAsFixed(1)}% h=${(rect.height * 100).toStringAsFixed(1)}%';

  String _roiLogSummary() =>
      '篮筐=${_roi == null ? '(未设置)' : _rectLog(_roi!)} 篮网=${_netRoi == null ? '(未设置)' : _rectLog(_netRoi!)}';

  Future<void> _persistDraft({int? step}) async {
    if (!mounted) return;
    if (ref.read(projectProvider).video == null) return;
    try {
      await ref
          .read(projectProvider.notifier)
          .saveWorkflowDraft(_draft(step: step));
    } catch (error) {
      if (!mounted) return;
      ref
          .read(noticeProvider.notifier)
          .push(
            NoticeMessage(
              id: 'import-draft-save-${DateTime.now().microsecondsSinceEpoch}',
              severity: NoticeSeverity.error,
              title: '配置保存失败',
                description: context.bheText(error.toString()),
            ),
          );
    }
  }

  /// 拖动中的草稿保存：停手 400ms 才发一次，且同一时刻只有一个保存在途。
  /// 保存在途时又有新变更，只记脏，等这次完成后接着保存最新内容。
  static const _draftDebounce = Duration(milliseconds: 400);
  Timer? _draftDebounceTimer;
  bool _draftDirty = false;
  int? _draftPendingStep;
  // 草稿只属于某个项目的某段视频：记下调度（或离页入队）时的身份，
  // 真正执行时若会话已经换了项目/换过视频，这次写入直接丢弃。
  ProjectSession? _draftSession;
  ({String? projectId, String? videoId})? _draftTarget;
  Future<void> _draftChain = Future<void>.value();
  String _leaveDraftFailureText = '离开导入页时未能保存这次改动';

  static ({String? projectId, String? videoId}) _draftTargetOf(
    ProjectSession session,
  ) => (projectId: session.projectId, videoId: session.videoId);

  /// 记脏时一并记住当前项目与视频的身份。
  void _markDraftDirty({int? step}) {
    _draftDirty = true;
    final session = ref.read(projectSessionProvider);
    _draftSession = session;
    _draftTarget = _draftTargetOf(session);
    if (step != null) _draftPendingStep = step;
  }

  void _clearDraftIdentity() {
    _draftTarget = null;
    _draftSession = null;
  }

  /// 排队的写入是否还属于当前会话；会话对象是活的，切项目/切视频都会更新它。
  bool _draftTargetStillCurrent(
    ProjectSession session,
    ({String? projectId, String? videoId}) target,
  ) {
    final now = _draftTargetOf(session);
    final same = now == target;
    if (!same) {
      appLog(
        'info',
        'import',
        '草稿 跳过过期写入 调度时项目=${target.projectId} 视频=${target.videoId} '
            '当前项目=${now.projectId} 视频=${now.videoId ?? '(无)'}',
      );
    }
    return same;
  }

  void _scheduleDraftSave() {
    _markDraftDirty();
    _draftDebounceTimer?.cancel();
    _draftDebounceTimer = Timer(_draftDebounce, () {
      _draftDebounceTimer = null;
      unawaited(_flushDraft());
    });
  }

  /// 立即保存待写内容（不等去抖），并等它完成；没有待写内容时不发请求。
  Future<void> _saveDraftNow({int? step}) {
    _markDraftDirty(step: step);
    return _flushDraft();
  }

  Future<void> _flushDraft() {
    _draftDebounceTimer?.cancel();
    _draftDebounceTimer = null;
    final session = _draftSession;
    final target = _draftTarget;
    _draftChain = _draftChain.then((_) async {
      if (!_draftDirty) return;
      final step = _draftPendingStep;
      _draftDirty = false;
      _draftPendingStep = null;
      _clearDraftIdentity();
      // 调度之后已经换了项目/视频：这次写入属于上一个会话，丢弃。
      if (session != null &&
          target != null &&
          !_draftTargetStillCurrent(session, target)) {
        return;
      }
      await _persistDraft(step: step);
    });
    return _draftChain;
  }

  /// apply / 清除草稿之前先把待写内容落盘，否则稍后到点的定时器会把
  /// 已经应用并清除的旧草稿又写回去。
  Future<void> _settleDraftBefore() async {
    _draftDebounceTimer?.cancel();
    _draftDebounceTimer = null;
    // 即使当前没有待写内容也要等在途保存结束，否则 apply/清除会和它交叉。
    await (_draftDirty ? _flushDraft() : _draftChain);
    _draftDirty = false;
    _draftPendingStep = null;
    _clearDraftIdentity();
  }

  /// 关闭应用前的最后一次写入：只把还没写的内容发出去，不等去抖。
  Future<void> _flushDraftForShutdown() => _flushDraft();

  Future<void> _selectVideo() async {
    final existingState = ref.read(projectProvider);
    final existingVideo = existingState.video;
    if (existingVideo != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(context.bheText('更换当前视频？')),
          content: Text(context.bheText('更换视频会创建一个新的分析项目，当前项目和审核记录会保留。')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(context.bheText('取消')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(context.bheText('继续选择')),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    final group = XTypeGroup(
      label: context.bheText('视频'),
      extensions: ['mp4', 'mov', 'm4v', 'avi', 'mkv'],
      mimeTypes: [
        'video/*',
        'video/mp4',
        'video/quicktime',
        'video/x-m4v',
        'video/x-msvideo',
        'video/x-matroska',
      ],
      uniformTypeIdentifiers: [
        'public.movie',
        'public.mpeg-4',
        'com.apple.quicktime-movie',
      ],
    );
    final pickWatch = Stopwatch()..start();
    appLog('info', 'import', '打开选择视频对话框');
    if (existingVideo == null) {
      final files = await openFiles(acceptedTypeGroups: [group]);
      appLog('info', 'import', '选择视频对话框结束 选了 ${files.length} 个 用时 ${pickWatch.elapsedMilliseconds}ms');
      if (files.isEmpty || !mounted) return;
      if (files.length > 1) {
        await _importVideoPaths([for (final file in files) file.path]);
      } else {
        await _importVideoPath(files.single.path);
      }
      return;
    }
    final file = await openFile(acceptedTypeGroups: [group]);
    appLog('info', 'import', '选择视频对话框结束 选了 ${file == null ? 0 : 1} 个 用时 ${pickWatch.elapsedMilliseconds}ms');
    if (file == null || !mounted) return;
    await _importVideoPath(file.path);
  }

  /// 同一场比赛的多段视频建成一个项目，导入后停在视频列表。
  Future<void> _importVideoPaths(List<String> paths) async {
    setState(() {
      _step = 0;
      _showExistingDraft = false;
    });
    _rangeTouched = false;
    await ref.read(projectProvider.notifier).createProjectFromVideos(paths);
    if (!mounted) return;
    _draftLoaded = true;
    setState(() => _step = 0);
  }

  Future<void> _addVideos() async {
    appLog('info', 'import', '打开添加视频对话框');
    final files = await openFiles(
      acceptedTypeGroups: [
        XTypeGroup(
          label: context.bheText('视频'),
          extensions: ['mp4', 'mov', 'm4v', 'avi', 'mkv'],
          mimeTypes: ['video/*'],
          uniformTypeIdentifiers: ['public.movie'],
        ),
      ],
    );
    appLog('info', 'import', '添加视频对话框结束 选了 ${files.length} 个');
    if (files.isEmpty || !mounted) return;
    await ref
        .read(projectProvider.notifier)
        .addVideos([for (final file in files) file.path]);
    if (mounted) setState(() => _step = 0);
  }

  String? _editingVideoId;

  void _editSegment(String videoId) async {
    _stopPreviewPlayback();
    _editingVideoId = videoId;
    if (ref.read(projectProvider).video?['id']?.toString() == videoId) {
      _syncFromState(ref.read(projectProvider));
      setState(() => _step = 1);
      return;
    }
    await _settleDraftBefore();
    ref.read(projectProvider.notifier).activateVideo(videoId);
  }

  void _moveSegment(String videoId, int offset) {
    final ids = [
      for (final video in ref.read(projectProvider).videos)
        video['id'].toString(),
    ];
    final index = ids.indexOf(videoId);
    final target = index + offset;
    if (index < 0 || target < 0 || target >= ids.length) return;
    ids
      ..removeAt(index)
      ..insert(target, videoId);
    appLog('info', 'import', '多段 调整顺序 id=$videoId $index→$target 共=${ids.length}');
    unawaited(ref.read(projectProvider.notifier).reorderVideos(ids));
  }

  /// 多段项目在最后一步只保存这一段的范围和篮筐，统一在视频列表排队分析。
  Future<void> _saveSegment() async {
    if (_roi == null || _applying) return;
    setState(() => _applying = true);
    try {
      await _settleDraftBefore();
      final notifier = ref.read(projectProvider.notifier);
      final applied = await notifier.applyWorkflowDraft(
        _backendDraft(step: _step),
      );
      if (!mounted || !applied) return;
      await _settleDraftBefore();
      final videoId = ref.read(projectProvider).video?['id']?.toString();
      appLog('info', 'import', '保存这一段设置 id=$videoId '
          '范围=$_analysisStartMs-$_analysisEndMs ms ${_roiLogSummary()}');
      if (videoId != null) {
        await notifier.propagateHoopToFollowingParts(videoId);
      }
      if (mounted) setState(() => _step = 0);
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  Future<void> _startQueue() async {
    if (_applying) return;
    final prepare = _prepare;
    setState(() => _applying = true);
    try {
      if (!await _importSelectedRoster()) return;
      final queueState = ref.read(projectProvider);
      appLog(
        'info',
        'import',
        '分析全部 段数=${queueState.videos.length} 待分析='
            '${queueState.videos.where((video) => segmentQueueStatus(video) == SegmentQueueStatus.ready).length}',
      );
      await ref.read(projectProvider.notifier).startAnalysisQueue(
            beforeSeconds: _beforeSeconds.toDouble(),
            afterSeconds: _afterSeconds.toDouble(),
            prepareOptions: prepare,
          );
      if (prepare.enabled && ref.read(projectProvider).preparationActive) {
        if (mounted) {
          setState(() => _prepare = const AnalysisPrepareOptions());
          context.go('/review');
        }
        return;
      }
      // 队列真的排上了，全部分析完要自动去审核页（单段分析启动后就直接去了）。
      _jumpToReviewWhenQueueDone =
          ref.read(projectProvider).analysisQueue.isNotEmpty;
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  Future<bool> _importSelectedRoster() async {
    final before = ref.read(projectProvider);
    final selection = _roster;
    if (selection == null || before.players.isNotEmpty && !selection.explicit) {
      return true;
    }
    final group = ref.read(playerGroupsProvider)
        .where((group) => group.name == selection.groupName)
        .firstOrNull;
    if (group == null) return true;
    final names = [
      for (final name in group.players)
        if (selection.players.contains(name)) name,
    ];
    if (names.isEmpty) return true;
    await ref.read(projectProvider.notifier).importPlayers(names);
    if (!mounted) return false;
    final after = ref.read(projectProvider);
    if (before.video?['id'] != after.video?['id'] ||
        before.videoPath != after.videoPath) {
      return false;
    }
    if (names.every((name) => after.players.any((player) => player['name'] == name))) {
      return true;
    }
    ref.read(noticeProvider.notifier).push(
      NoticeMessage(
        id: 'roster-import',
        severity: NoticeSeverity.error,
        title: '标签未完整导入',
        description: '请重试导入后再开始分析。',
      ),
    );
    return false;
  }

  /// Runs the import after a path is chosen, from the picker or a drop.
  Future<void> _importVideoPath(String path) async {
    final existingState = ref.read(projectProvider);
    setState(() {
      _step = 1;
      _showExistingDraft = false;
    });
    try {
      final metadata = await ref
          .read(projectSessionProvider)
          .inspectVideo(videoPath: path);
      final video =
          (metadata['video'] as Map?)?.cast<String, dynamic>() ?? metadata;
      final advice = _videoProcessingAdvice(video);
      if (advice.heavy || _isElevatedVideo(video)) {
        if (!mounted) return;
        final proceed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            scrollable: true,
            title: Text(context.bheText('这个视频可能需要较长时间')),
            content: Text(
              '${context.bheText(advice.importDetail)}\n\n${context.bheText('如果方便，建议先用剪辑工具压缩后再导入。也可以继续，原视频不会被修改。')}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(context.bheText('先取消')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(context.bheText('继续导入')),
              ),
            ],
          ),
        );
        if (proceed != true || !mounted) {
          if (mounted) {
            setState(() {
              _step = 0;
            });
          }
          return;
        }
      }
    } catch (error) {
      appLog('warn', 'import_video_screen', '_importVideoPath 忽略了错误: $error');
      // 元数据预检失败时仍交给正式导入流程处理。
    }
    final previousVideoId = existingState.video?['id']?.toString();
    _rangeTouched = false;
    await _settleDraftBefore();
    await ref.read(projectProvider.notifier).selectVideo(path);
    if (!mounted) return;
    final importedState = ref.read(projectProvider);
    final importedVideoId = importedState.video?['id']?.toString();
    if (importedVideoId == null || importedVideoId == previousVideoId) {
      setState(() {
        _step = 0;
        _showExistingDraft = false;
      });
      return;
    }
    _draftLoaded = true;
    _syncFromState(importedState);
    setState(() {
      _step = 1;
      _showExistingDraft = false;
    });
    await _saveDraftNow(step: 1);
  }

  Future<void> _relinkSegment(String videoId) async {
    final notifier = ref.read(projectProvider.notifier);
    await _settleDraftBefore();
    if (ref.read(projectProvider).video?['id']?.toString() != videoId) {
      notifier.activateVideo(videoId);
    }
    await _relinkMissingVideo();
  }

  Future<void> _relinkMissingVideo() async {
    await _settleDraftBefore();
    if (!mounted) return;
    final group = XTypeGroup(
      label: context.bheText('视频'),
      extensions: ['mp4', 'mov', 'm4v', 'avi', 'mkv'],
      mimeTypes: ['video/*'],
      uniformTypeIdentifiers: ['public.movie'],
    );
    final file = await openFile(acceptedTypeGroups: [group]);
    if (file == null || !mounted) return;
    final relinked = await ref
        .read(projectProvider.notifier)
        .relinkCurrentVideo(
          file.path,
          confirmReplaceDifferentVideo: () async {
            if (!mounted) return false;
            return showRelinkDifferentVideoConfirmDialog(context);
          },
        );
    if (!mounted || !relinked) return;
    _draftLoaded = true;
    _syncFromState(ref.read(projectProvider));
    setState(() => _step = 1);
    await _saveDraftNow(step: 1);
  }

  /// 离开导入页时把还没写的草稿写出去。
  ///
  /// 放在 deactivate 里是因为 dispose 阶段已经不能再用 ref；这里仍然接在
  /// 同一个串行队列后面，顺序和内容都与页面内保存一致。失败用全局通知告知，
  /// 因为此时页面已经不可见。
  @override
  void deactivate() {
    if (_draftDirty && ref.read(projectProvider).video != null) {
      final draft = _draft(step: _draftPendingStep);
      final session = ref.read(projectSessionProvider);
      final target = _draftTargetOf(session);
      _draftDirty = false;
      _draftPendingStep = null;
      _clearDraftIdentity();
      final notifier = ref.read(projectProvider.notifier);
      final notices = ref.read(noticeProvider.notifier);
      _draftChain = _draftChain.then((_) async {
        if (!_draftTargetStillCurrent(session, target)) return;
        try {
          await notifier.saveWorkflowDraft(draft);
        } catch (error) {
          appLog('warn', 'import', '离开导入页保存草稿失败: $error');
          notices.push(
            NoticeMessage(
              id:
                  'import-draft-leave-${DateTime.now().microsecondsSinceEpoch}',
              severity: NoticeSeverity.error,
              title: '配置保存失败',
              description: _leaveDraftFailureText,
            ),
          );
        }
      });
    }
    super.deactivate();
  }

  @override
  void dispose() {
    _previewPlaybackTimer?.cancel();
    _rotatePreviewTimer?.cancel();
    _rotatePreviewTimer = null;
    retainPendingDraftWrite(_draftChain);
    unregisterDraftFlush(_flushDraftForShutdown);
    _draftDebounceTimer?.cancel();
    _draftDebounceTimer = null;
    super.dispose();
  }

  void _stopPreviewPlayback() {
    _previewPlaybackTimer?.cancel();
    _previewPlaybackTimer = null;
    if (mounted) {
      setState(() => _previewPlaying = false);
    } else {
      _previewPlaying = false;
    }
  }

  Future<void> _refreshPreviewAt(int timeMs) async {
    final refreshed = await ref
        .read(projectProvider.notifier)
        .refreshPreviewAt(timeMs);
    if (!refreshed && mounted) _stopPreviewPlayback();
  }

  void _togglePreviewPlayback() {
    final state = ref.read(projectProvider);
    final duration = (state.video?['duration_ms'] as num?)?.toInt() ?? 0;
    if (_previewPlaying) {
      _stopPreviewPlayback();
      return;
    }
    if (duration <= 0 ||
        state.previewTimeMs >= duration ||
        state.previewRefreshing) {
      return;
    }
    setState(() => _previewPlaying = true);
    _previewPlaybackTimer = Timer.periodic(const Duration(milliseconds: 500), (
      _,
    ) {
      final current = ref.read(projectProvider);
      if (current.previewRefreshing || current.busy) return;
      final next = current.previewTimeMs + 500;
      if (next >= duration) {
        _stopPreviewPlayback();
        return;
      }
      unawaited(_refreshPreviewAt(next));
    });
  }

  /// 导入页阶段（0 视频 / 1 分析范围 / 2 检测区域 / 3 确认）切换只在一个地方记。
  void _logStep(int from, String trigger) {
    if (from == _step) return;
    appLog('info', 'import', '导入 阶段 $from→$_step ($trigger)');
  }

  Future<void> _next() async {
    await _goToStep(math.min(_step + 1, _stepCount - 1), trigger: '下一步');
  }

  Future<void> _back() async {
    if (_step == 0) return;
    final next = _step - 1;
    if (_step == 2 && next != 2) _stopPreviewPlayback();
    final from = _step;
    setState(() => _step = next);
    _logStep(from, '上一步');
    await _saveDraftNow(step: next);
  }

  bool _canLeaveStep(int step) {
    final state = ref.read(projectProvider);
    if (step == 0) return state.video != null;
    if (step == 2) return _roi != null;
    return true;
  }

  Future<void> _applyAndAnalyze() async {
    final state = ref.read(projectProvider);
    if (state.video == null || _roi == null || _applying) return;
    final prepare = _prepare;
    if (state.candidates.isNotEmpty && mounted) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(context.bheText('应用新配置？')),
          content: Text(
            context.bheText(
              '当前已有 ${state.candidates.length} 个片段。重新分析后会替换现有结果，原视频不变。',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(context.bheText('取消')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(context.bheText('应用并重新分析')),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    appLog('info', 'import', '确认并开始分析 mode=$_analysisMode '
        '范围=$_analysisStartMs-$_analysisEndMs ms before=$_beforeSeconds s '
        'after=${_afterSeconds}s 已有候选=${state.candidates.length} $_roiLogSummary()');
    setState(() => _applying = true);
    try {
      await _settleDraftBefore();
      final applied = await ref
          .read(projectProvider.notifier)
          .applyWorkflowDraft(_backendDraft(step: _step));
      if (!mounted || !applied) return;
      if (state.video?['id'] != ref.read(projectProvider).video?['id'] ||
          state.videoPath != ref.read(projectProvider).videoPath) {
        return;
      }
      if (!await _importSelectedRoster()) return;
      final started = await ref
          .read(projectProvider.notifier)
          .startAnalysis(
            beforeSeconds: _beforeSeconds.toDouble(),
            afterSeconds: _afterSeconds.toDouble(),
            prepareOptions: prepare,
          );
      if (mounted && started) {
        setState(() => _prepare = const AnalysisPrepareOptions());
        context.go('/review');
      }
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    _leaveDraftFailureText = context.bheText('离开导入页时未能保存这次改动');
    final state = ref.watch(projectProvider);
    ref.listen(projectProvider.select((value) => value.reviewSessionRevision), (previous, next) {
      if (previous != null && previous != next) {
        setState(() => _prepare = const AnalysisPrepareOptions());
      }
    });
    ref.listen<ProjectState>(projectProvider, (previous, next) {
      if (!_jumpToReviewWhenQueueDone ||
          previous == null ||
          next.queueFinishedCount <= previous.queueFinishedCount) {
        return;
      }
      _jumpToReviewWhenQueueDone = false;
      // 本次排队的每一段都成功才自动去审核；有失败就留在这里让用户看错误。
      // 只在用户还停在导入页、且没有弹窗挡着时跳，已经去别处看了或在操作弹窗就不打断。
      final canJump =
          mounted &&
          TickerMode.valuesOf(context).enabled &&
          !Navigator.of(context, rootNavigator: true).canPop();
      if (next.lastQueueAllCompleted && canJump) {
        context.go('/review');
      }
    });
    ref.listen<List<String>?>(pendingImportProvider, (_, next) {
      if (next == null) return;
      // Let the project-change handling below settle before importing.
      WidgetsBinding.instance.addPostFrameCallback((_) => _takePendingImport());
    });
    ref.listen<ProjectState>(projectProvider, (previous, next) {
      final previousVideoId = previous?.video?['id']?.toString();
      final nextVideoId = next.video?['id']?.toString();
      final projectChanged =
          previousVideoId != nextVideoId ||
          previous?.videoPath != next.videoPath;
      if (!projectChanged) return;
      final sameProjectSegments =
          previous?.multiVideo == true && next.multiVideo &&
          next.videos.any((video) => video['id'] == previousVideoId) &&
          previous!.videos.any((video) => video['id'] == nextVideoId);
      if (!sameProjectSegments) _roster = null;
      _stopPreviewPlayback();
      _rotatePreviewTimer?.cancel();
      _rotatePreviewTimer = null;
      _needsAutoRoiOnEnterDetection = false;
      if (next.video == null) {
        setState(() {
          _draftLoaded = false;
          _showExistingDraft = false;
          _step = 0;
          _roi = null;
          _netRoi = null;
          _hoopBbox = null;
          _autoRoi = null;
          _autoNetRoi = null;
          _autoHoopBbox = null;
          _netUserEdited = false;
          _editingNet = false;
          _analysisStartMs = 0;
          _analysisEndMs = 0;
        });
        return;
      }
      _draftLoaded = true;
      _showExistingDraft = false;
      _autoRoi = null;
      _autoNetRoi = null;
      _autoHoopBbox = null;
      _netUserEdited = false;
      _editingNet = false;
      _rangeTouched = false;
      _syncFromState(next);
      final editing = _editingVideoId == nextVideoId;
      _editingVideoId = null;
      setState(() => _step = next.multiVideo && !editing ? 0 : 1);
    });
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final hasVideo = state.video != null;
    final preparationRunning = state.preparationActive && state.analysisPrepare?['recoverable'] != true;
    final busy = state.busy || state.analysisRunning || state.exportRunning ||
        preparationRunning || _applying;
    final steps = <_ImportStep>[
      (
        title: l10n?.selectVideo ?? '选择视频',
        completed: hasVideo,
      ),
      (
        title: l10n?.analysisRange ?? '分析范围',
        completed: hasVideo,
      ),
      (
        title: l10n?.detectRegionStep ?? '篮筐区域',
        completed: _roi != null,
      ),
      (
        title: l10n?.importConfirmStep ?? '确认并分析',
        completed: false,
      ),
    ];

    final stepSummaries = <String?>[
      hasVideo
          ? (state.video!['source_path']?.toString() ?? '')
                .split(RegExp(r'[/\\]'))
                .last
          : null,
      hasVideo && _analysisEndMs > _analysisStartMs
          ? '${_formatDuration(_analysisStartMs)} – ${_formatDuration(_analysisEndMs)}'
          : null,
      _roi == null ? null : context.bheText('已设置'),
      _step == _stepCount - 1
          ? context.bheText(_analysisMode == 'fast' ? '快速分析' : '标准分析')
          : null,
    ];
    final replacesCandidates = state.candidates.isNotEmpty && !state.multiVideo;
    final queueStatuses = [
      for (final video in state.videos) segmentQueueStatus(video),
    ];
    final readySegments = queueStatuses
        .where((status) => status == SegmentQueueStatus.ready)
        .length;
    final segmentsHeldBack = queueStatuses.any(
      (status) =>
          status == SegmentQueueStatus.needsHoop ||
          status == SegmentQueueStatus.sourceMissing,
    );

    final content = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.xl,
            Spacing.lg,
            Spacing.xl,
            0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n?.configureProject ?? '配置分析项目',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontSize: 17,
                                height: 1.3,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              hasVideo
                                  ? (l10n?.confirmProjectSteps ??
                                        '按步骤确认视频、分析范围和篮筐区域，最后再开始分析。')
                                  : (l10n?.chooseVideoLastStep ??
                                        '先选一段固定机位比赛录像，配好范围和篮筐就能开始分析。'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 12,
                                height: 1.45,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (hasVideo &&
                          (!state.multiVideo ||
                              state.videoPath == null ||
                              state.videoPath!.isEmpty))
                        TextButton.icon(
                          onPressed: busy
                              ? null
                              : state.videoPath == null ||
                                    state.videoPath!.isEmpty
                              ? _relinkMissingVideo
                              : _selectVideo,
                          icon: Icon(
                            state.videoPath == null || state.videoPath!.isEmpty
                                ? Icons.link_rounded
                                : Icons.swap_horiz_rounded,
                            size: 17,
                          ),
                          label: Text(
                            state.videoPath == null || state.videoPath!.isEmpty
                                ? (l10n?.relinkVideo ?? '重新定位视频')
                                : (l10n?.replaceVideo ?? '更换视频'),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
KeyedSubtree(
            key: _importGuideStepperKey,
            child:                   _ImportStepper(
                    steps: steps,
                    summaries: stepSummaries,
                    current: _step,
                    canGoToStep: _canGoToStep,
                    onStepTap: busy ? null : _goToStep,
                  ),
          ),
                  if (_showExistingDraft) ...[
                    const SizedBox(height: 12),
                    _DraftBanner(
                      onContinue: () {
                        appLog('info', 'import', '草稿 继续编辑');
                        setState(() => _showExistingDraft = false);
                      },
                      onDiscard: () async {
                        appLog('info', 'import', '草稿 丢弃');
                        await _settleDraftBefore();
                        await ref
                            .read(projectProvider.notifier)
                            .clearWorkflowDraft();
                        await _settleDraftBefore();
                        if (!mounted) return;
                        _syncFromState(ref.read(projectProvider));
                        setState(() {
                          _step = 1;
                          _showExistingDraft = false;
                        });
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.xl,
              vertical: Spacing.md,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1240),
                child: KeyedSubtree(
                  key: _importGuideBodyKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (state.preparationActive || state.analysisPrepare?['state'] == 'failed')
                        AnalysisPrepareStatus(state: state, notifier: ref.read(projectProvider.notifier)),
                      AnimatedSwitcher(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                        child: _buildStep(context, state, busy),
                      ),
                      if (state.multiVideo && _step == 0 && state.analysisQueue.isEmpty &&
                          !state.preparationActive && readySegments > 0) ...[
                        const SizedBox(height: Spacing.md),
                        _prepareCard(busy),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        KeyedSubtree(
          key: _importGuideFooterKey,
          child: Container(
          key: const Key('import-footer'),
          decoration: BoxDecoration(
            color: c.background,
            border: Border(top: _hairline(c)),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.xl,
            vertical: 10,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Row(
                children: [
                  CsButton(
                    key: const Key('import-filming-guide'),
                    label: Flexible(
                      child: Text(l10n?.filmingGuideButton ?? '拍摄指南'),
                    ),
                    icon: LucideIcons.camera,
                    variant: CsButtonVariant.secondary,
                    onPressed: busy
                        ? null
                        : () => showDesktopFilmingGuide(context),
                  ),
                  const SizedBox(width: Spacing.sm),
                  if (_step > 0)
                    CsButton(
                      label: Flexible(
                        child: Text(
                          l10n?.returnAction ?? '上一步',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      icon: LucideIcons.arrowLeft,
                      variant: CsButtonVariant.secondary,
                      onPressed: busy ? null : _back,
                    ),
                  const SizedBox(width: Spacing.md),
                  Expanded(
                    child: state.busyMessage != null
                        ? Row(
                            children: [
                              const CsSpinner(size: 13),
                              const SizedBox(width: Spacing.sm),
                              Flexible(
                                child: Text(
                                  context.bheText(state.busyMessage!),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: c.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : _step == _stepCount - 1 && replacesCandidates
                        ? Text(
                            l10n?.importReplacesCandidates ??
                                '重新分析后会替换现有片段',
                            textAlign: TextAlign.right,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: c.textSecondary,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(width: Spacing.md),
                  if (state.multiVideo &&
                      _step == 0 &&
                      (state.analysisQueue.isNotEmpty ||
                          state.analysisQueueSettling))
                    // 队列进行中、暂停或这一轮正在收尾时，这里显示状态而不是一个灰掉的主按钮。
                    Flexible(
                      flex: 2,
                      child: Row(
                        key: const Key('import-queue-status'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            state.queuePaused
                                ? LucideIcons.pauseCircle
                                : LucideIcons.loader,
                            size: 16,
                            color: state.queuePaused ? c.warning : c.orange,
                          ),
                          const SizedBox(width: Spacing.sm),
                          Flexible(
                            child: Text(
                              context.bheText(
                                state.queuePaused
                                    ? '队列已暂停'
                                    : state.analysisQueue.isEmpty
                                    ? '分析中'
                                    : '正在排队分析',
                              ),
                              maxLines: 2,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (state.multiVideo && _step == 0)
                    Flexible(
                      flex: 2,
                      child: CsButton(
                        key: const Key('import-analyze-all'),
                        label: Flexible(
                          child: Text(
                            segmentsHeldBack && readySegments > 0
                                ? l10n?.importQueueAnalyzeReady(readySegments) ??
                                      '分析已就绪的 $readySegments 段'
                                : '${context.bheText('分析全部')}（$readySegments）',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        icon: LucideIcons.play,
                        onPressed:
                            busy ||
                                state.preparationActive ||
                                state.analysisQueueSettling ||
                                readySegments == 0
                            ? null
                            : _startQueue,
                      ),
                    )
                  else if (state.multiVideo && _step == _stepCount - 1)
                    Flexible(
                      flex: 2,
                      child: CsButton(
                        key: const Key('import-save-segment'),
                        label: Flexible(
                          child: Text(
                            context.bheText('保存这一段的设置'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        icon: LucideIcons.check,
                        isLoading: _applying,
                        onPressed: state.busy || _roi == null
                            ? null
                            : _saveSegment,
                      ),
                    )
                  else if (_step < _stepCount - 1)
                    Flexible(
                      flex: 2,
                      child: CsButton(
                      label: Flexible(
                        child: Text(
                          _nextStepLabel(l10n) ?? (l10n?.nextStep ?? '下一步'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      icon: LucideIcons.arrowRight,
                      onPressed: busy || !_canLeaveStep(_step) ? null : _next,
                    ),
                    )
                  else
                    Flexible(
                      flex: 2,
                      child: CsButton(
                      label: Flexible(
                        child: Text(
                          l10n?.confirmAndStartAnalysis ?? '确认配置并开始分析',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      icon: LucideIcons.play,
                      isLoading: _applying,
                      onPressed: busy || state.preparationActive || _roi == null
                          ? null
                          : _applyAndAnalyze,
                    ),
                    ),
                ],
              ),
            ),
          ),
        ),
        ),
      ],
    );
    return OnboardingGuide(
      key: ValueKey('import-guide-$_step'),
      page: onboardingImportPage,
      ready: _step == 0 || hasVideo,
      hideVideo: _step == 1 || _step == 2,
      steps: _guideSteps(_step),
      child: content,
    );
  }

  /// 导入页每个阶段的引导；目标控件当前不存在的步骤（例如没有快速分析选项）会被跳过。
  List<OnboardingStep> _guideSteps(int stage) => switch (stage) {
    0 => [
      OnboardingStep(
        id: 'import.steps',
        title: '导入分四步',
        body: '选视频 → 定分析范围 → 设篮筐区域 → 开始分析。上面的步骤条可以点回已经完成的步骤，设置会自动保存。',
        target: _importGuideStepperKey,
      ),
      OnboardingStep(
        id: 'import.pick',
        title: '先选原视频',
        body: '支持 MP4、MOV、M4V、AVI、MKV。同一场的多段视频可以一起选，会建成一个项目。原视频不会被修改或上传。',
        target: _importGuideBodyKey,
      ),
    ],
    1 => [
      OnboardingStep(
        id: 'range.window',
        title: '只分析需要的一段',
        body: '拖动时间轴两端，选出要分析的范围，比如跳过赛前热身；不确定就保持整段。范围越短，分析越快。',
        target: _importGuideBodyKey,
      ),
    ],
    2 => [
      OnboardingStep(
        id: 'calibrate.shootzone',
        title: '先框投篮区（橙色）',
        body:
            '橙框包住篮筐及球飞进、落网的上下范围（比篮圈大一圈，别框进球员和地面）。自动识别不准可直接拖动，篮筐被挡就换一帧。',
        target: _importGuideRoiKey,
        // 示例默认就显示在侧栏里，想放大再看仍可点「看示例」。
        extra: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const HoopExampleList(examples: shotExamples),
            TextButton.icon(
              key: const Key('onboarding-examples'),
              onPressed: () => showHoopExampleDialog(context),
              icon: const Icon(Icons.image_outlined),
              label: Text(context.bheText('看示例')),
            ),
          ],
        ),
        width: 360,
        sidePanel: true,
        extraHeight: 100,
      ),
      OnboardingStep(
        id: 'calibrate.netzone',
        title: '再框篮网区（白色）',
        body:
            '点「篮网区（白色）」切换到白色框，只覆盖篮圈下沿到网底的篮网摆动范围，用来判断球有没有穿网。别框进篮板、球员或地面；改动会自动保存。',
        target: _importGuideRegionKey,
        extra: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const HoopExampleList(examples: netExamples),
            TextButton.icon(
              key: const Key('onboarding-examples'),
              onPressed: () => showHoopExampleDialog(context),
              icon: const Icon(Icons.image_outlined),
              label: Text(context.bheText('看示例')),
            ),
          ],
        ),
        width: 360,
        sidePanel: true,
        extraHeight: 100,
      ),
    ],
    _ => [
      OnboardingStep(
        id: 'analysis.clip',
        title: '每个进球留多长',
        body: '设置进球前、后各保留几秒。后面审核时，每个片段还能单独调整。',
        target: _importGuideClipKey,
      ),
      OnboardingStep(
        id: 'analysis.mode',
        title: '标准还是快速',
        body: '标准分析更完整、漏检少，推荐；快速分析更快，但可能漏掉少量片段。',
        target: _importGuideModeKey,
      ),
      OnboardingStep(
        id: 'analysis.start',
        title: '开始分析',
        body: '点右下角的按钮开始（多段视频先保存这一段的设置，再在列表里「分析全部」）。分析在后台进行，结束后到「审核」页逐个确认片段。',
        target: _importGuideFooterKey,
      ),
    ],
  };

  String? _nextStepLabel(BheLocalizations? l10n) => switch (_step) {
    0 => l10n?.importNextTo(l10n.analysisRange),
    1 => l10n?.importNextTo(l10n.detectRegionStep),
    2 => l10n?.importNextTo(l10n.importConfirmStep),
    _ => null,
  };

  bool _canGoToStep(int index) {
    if (index < 0 || index >= _stepCount || index == _step) return false;
    if (index < _step) return true;
    // 已保存的配置也能直接跳转；每个前置步骤仍走「下一步」的校验。
    for (var step = 0; step < index; step++) {
      if (!_canLeaveStep(step)) return false;
    }
    return true;
  }

  Future<void> _goToStep(int index, {String trigger = '点步骤条'}) async {
    if (!_canGoToStep(index)) return;
    if (_step == 2 && index != 2) _stopPreviewPlayback();
    final from = _step;
    setState(() => _step = index);
    _logStep(from, trigger);
    await _saveDraftNow(step: index);
    if (!mounted) return;
    // 跳转和逐步前进都把标记画面放回所选分析范围。
    if (index == 2) {
      final state = ref.read(projectProvider);
      final preview = state.previewTimeMs;
      if (preview < _analysisStartMs ||
          (_analysisEndMs > _analysisStartMs && preview > _analysisEndMs)) {
        ref.read(projectProvider.notifier).setPreviewTimeOnly(_analysisStartMs);
      }
      if (_needsAutoRoiOnEnterDetection &&
          _roi == null &&
          !state.roiDetecting &&
          state.video != null) {
        _needsAutoRoiOnEnterDetection = false;
        unawaited(_runAutoDetectRoi());
      }
    }
  }

  Future<void> _runAutoDetectRoi() async {
    final state = ref.read(projectProvider);
    final video = state.video;
    final videoId = video?['id']?.toString();
    if (!mounted ||
        video == null ||
        videoId == null ||
        videoId.isEmpty ||
        state.roiDetecting) {
      return;
    }
    _rotatePreviewTimer?.cancel();
    _rotatePreviewTimer = null;
    final expectedRotation = videoUserRotation(video);
    final found = await ref
        .read(projectProvider.notifier)
        .suggestRoiForCurrentVideo(startMs: _analysisStartMs);
    if (!mounted) return;
    final after = ref.read(projectProvider);
    if (after.video?['id']?.toString() != videoId ||
        videoUserRotation(after.video) != expectedRotation) {
      return;
    }
    if (found && after.suggestedRoi != null && _roi == null) {
      final autoRoi = after.suggestedRoi!;
      final autoHoop = after.hoopBbox;
      final autoNet = recommendedNetRoi(autoRoi, autoHoop);
      setState(() {
        _autoRoi = autoRoi;
        _autoHoopBbox = autoHoop;
        _autoNetRoi = autoNet;
        _roi = autoRoi;
        _hoopBbox = autoHoop;
        _netRoi = autoNet;
        _netUserEdited = false;
      });
      await _saveDraftNow();
    } else if (!found) {
      final l10n = Localizations.of<BheLocalizations>(
        context,
        BheLocalizations,
      );
      ref
          .read(noticeProvider.notifier)
          .push(
            NoticeMessage(
              id:
                  'auto-detect-roi-not-found-${DateTime.now().microsecondsSinceEpoch}',
              severity: NoticeSeverity.info,
              title:
                  l10n?.importAutoDetectRoiNotFound ??
                  '未自动识别到篮筐，请在画面上直接拖框选出篮筐区域',
            ),
          );
    }
  }

  String? _rotateDisabledTooltip(
    BheLocalizations? l10n,
    ProjectState state,
    bool busy,
  ) {
    if (state.roiDetecting) {
      return l10n?.videoRotateDisabledDetectingRoi ?? '正在识别篮筐，完成后可旋转';
    }
    if (busy || _rotating) {
      return l10n?.videoRotateDisabledBusy ?? '当前有任务进行中，完成后可旋转';
    }
    return null;
  }

  Future<bool> _confirmRotateClearAnalysis() async {
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('rotate-clear-analysis-dialog'),
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CsRadius.md),
          side: BorderSide(color: c.borderStrong),
        ),
        title: Text(
          l10n?.videoRotateConfirmTitle ?? '旋转画面并清空当前分析结果？',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
          ),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Text(
            l10n?.videoRotateConfirmBody ??
                '旋转视频方向后，当前视频已有的候选片段、已审结果、篮筐位置、投篮人归属与本场保存的参考照会一并清除，需要重新分析。原始视频文件不会被修改。',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: c.textSecondary,
              height: 1.5,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n?.cancel ?? '取消'),
          ),
          FilledButton(
            key: const Key('confirm-rotate-clear-btn'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n?.videoRotateConfirmAction ?? '旋转并清空'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _rotateCurrentVideo() async {
    final state = ref.read(projectProvider);
    final video = state.video;
    final videoId = video?['id']?.toString();
    if (video == null ||
        videoId == null ||
        videoId.isEmpty ||
        _rotating ||
        _applying ||
        state.busy ||
        state.roiDetecting ||
        state.analysisRunning ||
        state.exportRunning) {
      return;
    }
    final hasAnalysis = state.hasCandidatesForVideo(videoId);
    if (hasAnalysis) {
      final confirmed = await _confirmRotateClearAnalysis();
      if (!confirmed || !mounted) return;
    }
    final hadRoi =
        _roi != null || _netRoi != null || state.suggestedRoi != null;
    _rotatePreviewTimer?.cancel();
    _rotatePreviewTimer = null;
    setState(() => _rotating = true);
    try {
      // 取消尚未发出的旧草稿定时写入并等在途保存结束，避免与旋转/新草稿交叉。
      _draftDebounceTimer?.cancel();
      _draftDebounceTimer = null;
      _draftDirty = false;
      _draftPendingStep = null;
      _clearDraftIdentity();
      await _draftChain;
      if (!mounted) return;
      final result = await ref
          .read(projectProvider.notifier)
          .rotateCurrentVideo(
            clearAnalysis: hasAnalysis,
            refreshPreview: false,
          );
      if (!mounted || result == null) return;
      setState(() {
        _roi = null;
        _netRoi = null;
        _hoopBbox = null;
        _autoRoi = null;
        _autoNetRoi = null;
        _autoHoopBbox = null;
        _netUserEdited = false;
        _editingNet = false;
        // 在分析范围页旋转时只记标记，等用户点「下一步」进入篮筐区域再按最终方向自动识别一次，
        // 避免连点 90°→180°→270° 被 28 秒自动找篮筐锁死。
        _needsAutoRoiOnEnterDetection = _step == 1;
      });
      final l10n = Localizations.of<BheLocalizations>(
        context,
        BheLocalizations,
      );
      final angle = result.userRotation;
      final needConfirmRoi = hadRoi || result.roiCleared;
      final message = needConfirmRoi
          ? (angle == 0
                ? (l10n?.videoRotateNoticeResetWithRoi ?? '已恢复原方向，请重新确认篮筐位置')
                : (l10n?.videoRotateNoticeWithRoi(angle) ??
                      '画面已旋转至 $angle°，请重新确认篮筐位置'))
          : (angle == 0
                ? (l10n?.videoRotateNoticeReset ?? '已恢复原方向')
                : (l10n?.videoRotateNoticeAngle(angle) ?? '画面已旋转至 $angle°'));
      ref
          .read(noticeProvider.notifier)
          .push(
            NoticeMessage(
              id: 'video-rotate-${DateTime.now().microsecondsSinceEpoch}',
              severity: NoticeSeverity.info,
              title: message,
            ),
          );
      // 先同步落盘新草稿，再延迟触发后台静帧预览刷新，不主动制造 PROJECT_BUSY 锁冲突。
      await _saveDraftNow();
      if (!mounted) return;
      _rotatePreviewTimer?.cancel();
      _rotatePreviewTimer = Timer(const Duration(milliseconds: 500), () {
        _rotatePreviewTimer = null;
        if (!mounted) return;
        final active = ref.read(projectProvider);
        if (active.video?['id']?.toString() != videoId || active.roiDetecting) {
          return;
        }
        ref
            .read(projectProvider.notifier)
            .refreshPreviewInBackground(videoId: videoId);
      });
    } finally {
      if (mounted) setState(() => _rotating = false);
    }
  }

  Widget _buildStep(BuildContext context, ProjectState state, bool busy) {
    switch (_step) {
      case 0:
        if (state.multiVideo) {
          return _VideoSegmentList(
            state: state,
            busy: state.busy || (state.preparationActive && state.analysisPrepare?['recoverable'] != true) || _applying,
            beforeSeconds: _beforeSeconds,
            afterSeconds: _afterSeconds,
            onBeforeChanged: (seconds) => setState(() => _beforeSeconds = seconds),
            onAfterChanged: (seconds) => setState(() => _afterSeconds = seconds),
            onAddVideos: state.busy ? null : _addVideos,
            onEdit: _editSegment,
            onRelink: _relinkSegment,
            onMove: _moveSegment,
            onRemoveFromQueue: (videoId) => unawaited(
              ref.read(projectProvider.notifier).removeFromAnalysisQueue(videoId),
            ),
            onPauseQueue: () =>
                unawaited(ref.read(projectProvider.notifier).pauseAnalysisQueue()),
            onResumeQueue: () =>
                unawaited(ref.read(projectProvider.notifier).resumeAnalysisQueue()),
          );
        }
        return _VideoStep(
          video: state.video,
          onSelect: busy ? null : _selectVideo,
          onAddVideos: busy ? null : _addVideos,
        );
      case 1:
        final l10n = Localizations.of<BheLocalizations>(
          context,
          BheLocalizations,
        );
        final duration = (state.video?['duration_ms'] as num?)?.toInt() ?? 0;
        final videoWidth = (state.video?['width'] as num?)?.toDouble() ?? 16;
        final videoHeight = (state.video?['height'] as num?)?.toDouble() ?? 9;
        return _AnalysisStep(
          videoPath: state.video?['source_path']?.toString(),
          durationMs: duration,
          aspectRatio: videoWidth > 0 && videoHeight > 0
              ? videoWidth / videoHeight
              : 16 / 9,
          rotation: videoSourceRotation(state.video),
          userRotation: videoUserRotation(state.video),
          startMs: _analysisStartMs,
          endMs: _analysisEndMs,
          enabled:
              (!busy || state.roiDetecting) &&
              !state.analysisRunning &&
              !state.exportRunning,
          onRotate:
              !busy &&
                  !state.roiDetecting &&
                  !_rotating &&
                  !state.analysisRunning &&
                  !state.exportRunning &&
                  state.video != null
              ? () => unawaited(_rotateCurrentVideo())
              : null,
          rotateDisabledTooltip: _rotateDisabledTooltip(l10n, state, busy),
          onChanged: (start, end) {
            setState(() {
              _analysisStartMs = start;
              _analysisEndMs = end;
              _rangeTouched = true;
            });
            appLogThrottled(
              'import-range',
              'info',
              'import',
              '调整分析范围 $start-$end ms',
            );
            _scheduleDraftSave();
          },
        );
      case 2:
        final l10n = Localizations.of<BheLocalizations>(
          context,
          BheLocalizations,
        );
        final sourceWidth = (state.video?['width'] as num?)?.toDouble() ?? 16;
        final sourceHeight = (state.video?['height'] as num?)?.toDouble() ?? 9;
        final hoopBbox = _hoopBbox;
        return _DetectionStep(
          state: state,
          hoopBbox: hoopBbox,
          roi: _roi,
          netRoi: _netRoi,
          editingNet: _editingNet,
          enabled: state.video != null && !busy,
          aspectRatio: sourceWidth / sourceHeight,
          rotation: videoSourceRotation(state.video),
          userRotation: videoUserRotation(state.video),
          onRotate:
              state.video != null &&
                  !busy &&
                  !state.roiDetecting &&
                  !_rotating &&
                  !state.analysisRunning &&
                  !state.exportRunning
              ? () => unawaited(_rotateCurrentVideo())
              : null,
          rotateDisabledTooltip: _rotateDisabledTooltip(l10n, state, busy),
          showAutoDetectRoi: _autoRoi == null && !_editingNet,
          onAutoDetectRoi:
              state.video != null &&
                  !busy &&
                  !state.roiDetecting &&
                  !_rotating &&
                  !state.analysisRunning &&
                  !state.exportRunning
              ? () => unawaited(_runAutoDetectRoi())
              : null,
          onEditNetChanged: (value) => setState(() => _editingNet = value),
          onPreviewTimeChanged: (timeMs) {
            // 检测区域步骤由播放器即时 seek 呈现,这里只同步时间到
            // 状态与草稿,不再触发引擎抽帧(大视频上每次抽帧 1-2 秒)。
            ref.read(projectProvider.notifier).setPreviewTimeOnly(timeMs);
          },
          onRefreshPreview: () =>
              unawaited(_refreshPreviewAt(state.previewTimeMs)),
          onPreviewPlaybackToggled: _togglePreviewPlayback,
          previewPlaying: _previewPlaying,
          onChanged: (value) {
            setState(() {
              _needsAutoRoiOnEnterDetection = false;
              if (_editingNet) {
                _netRoi = value;
                _netUserEdited = true;
              } else {
                _roi = value;
                if (!_netUserEdited) {
                  _netRoi = recommendedNetRoi(value, hoopBbox);
                }
              }
            });
            // 拖动中每帧都会回调，这里按 1 秒节流，只记区域大小比例，不记画面。
            appLogThrottled(
              'import-roi-${_editingNet ? 'net' : 'hoop'}',
              'info',
              'import',
              '修改${_editingNet ? '篮网' : '篮筐'}区域 ${_rectLog(value)} 已经用户编辑=${_editingNet || _netUserEdited}',
            );
            _scheduleDraftSave();
          },
          onResetCurrent: () {
            setState(() {
              if (_editingNet) {
                _netRoi =
                    _autoNetRoi ??
                    recommendedNetRoi(
                      _autoRoi ?? _roi,
                      _autoHoopBbox ?? state.hoopBbox,
                    ) ??
                    recommendedNetRoi(_roi, state.hoopBbox);
                _netUserEdited = false;
              } else if (_autoRoi != null) {
                _roi = _autoRoi;
                _hoopBbox = _autoHoopBbox;
                if (!_netUserEdited) {
                  _netRoi =
                      _autoNetRoi ??
                      recommendedNetRoi(_autoRoi, _autoHoopBbox);
                }
              }
            });
            _scheduleDraftSave();
          },
        );
      case 3:
        return _SummaryStep(
          state: state,
          startMs: _analysisStartMs,
          endMs: _analysisEndMs,
          roi: _roi,
          netRoi: _netRoi,
          analysisMode: _analysisMode,
          beforeSeconds: _beforeSeconds,
          afterSeconds: _afterSeconds,
          fastModeEnabled: _fastAnalysisEnabled,
          roster: PlayerRosterPicker(
            key: ValueKey('roster-${state.video?['id']}'),
            initialSelection: _roster,
            hasExistingPlayers: state.players.isNotEmpty,
            enabled: !busy,
            onChanged: (selection) => _roster = selection,
          ),
          onAnalysisModeChanged: (mode) {
            setState(() => _analysisMode = mode);
            appLog('info', 'import', '选择分析模式 $mode');
            _scheduleDraftSave();
          },
          onBeforeSecondsChanged: (seconds) {
            setState(() => _beforeSeconds = seconds);
            _scheduleDraftSave();
          },
          onAfterSecondsChanged: (seconds) {
            setState(() => _afterSeconds = seconds);
            _scheduleDraftSave();
          },
          onEditStep: busy ? null : _goToStep,
          prepare: state.multiVideo ? null : _prepareCard(busy),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _prepareCard(bool busy) {
    final members = _prepare.shooterGrouping
        ? ref.watch(shooterGroupingProvider).members
        : const <JsonMap>[];
    return _ImportCard(
      child: AnalysisPrepareChoices(
        options: _prepare,
        rosterNames: [for (final member in members) '${member['name']}'],
        rosterPhotoCount: members.where((member) =>
            (member['reference_count'] as int? ?? (member['reference_path'] == null ? 0 : 1)) > 0).length,
        onChanged: busy ? null : (value) => setState(() => _prepare = value),
      ),
    );
  }
}

typedef _ImportStep = ({String title, bool completed});

class _ImportStepper extends StatelessWidget {
  const _ImportStepper({
    required this.steps,
    required this.summaries,
    required this.current,
    required this.canGoToStep,
    required this.onStepTap,
  });

  final List<_ImportStep> steps;
  final List<String?> summaries;
  final int current;
  final bool Function(int) canGoToStep;
  final ValueChanged<int>? onStepTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final light = theme.brightness == Brightness.light;
    return Row(
      children: [
        for (var index = 0; index < steps.length; index++) ...[
          if (index > 0) const SizedBox(width: Spacing.sm),
          Expanded(
            child: Builder(
              builder: (context) {
                final step = steps[index];
                final active = index == current;
                final done = index < current && step.completed;
                final tappable = onStepTap != null && canGoToStep(index);
                return Semantics(
                  button: tappable,
                  selected: active,
                  child: _ImportTile(
                    key: ValueKey('import-step-$index'),
                    color: active ? c.surface : Colors.transparent,
                    hoverColor: _fill(context),
                    side: active
                        ? _hairline(c)
                        : const BorderSide(color: Colors.transparent, width: .5),
                    radius: 10,
                    shadows: active && light ? _softShadow : null,
                    onTap: tappable ? () => onStepTap!(index) : null,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: Spacing.xs,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: done
                                    ? c.goal.withValues(alpha: 0.16)
                                    : active
                                    ? c.orangeFill
                                    : Colors.transparent,
                                border: done || active
                                    ? null
                                    : Border.all(color: c.borderStrong),
                              ),
                              child: done
                                  ? Icon(
                                      Icons.check_rounded,
                                      size: 13,
                                      color: c.goal,
                                    )
                                  : Text(
                                      '${index + 1}',
                                      style: TextStyle(
                                        color: active
                                            ? c.onOrange
                                            : c.textSecondary,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    step.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: active || done || tappable
                                          ? c.textPrimary
                                          : c.textSecondary,
                                      fontWeight: FontWeight.w600,
                                      height: 1.25,
                                    ),
                                  ),
                                  if (summaries[index] != null)
                                    Text(
                                      summaries[index]!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w400,
                                            color: c.textSecondary,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _DraftBanner extends StatelessWidget {
  const _DraftBanner({required this.onContinue, required this.onDiscard});
  final VoidCallback onContinue;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return CsBanner(
      tone: NoticeSeverity.info,
      icon: Icons.restore_rounded,
      text: context.bheText('发现上次未完成的配置。'),
      action: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: onDiscard,
            style: _compactTextButtonStyle(context),
            child: Text(context.bheText('放弃上次配置')),
          ),
          const SizedBox(width: Spacing.xs),
          FilledButton(
            onPressed: onContinue,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(CsRadius.md),
              ),
            ).copyWith(side: _focusRingSide(c, null)),
            child: Text(context.bheText('继续配置')),
          ),
        ],
      ),
    );
  }
}

class _VideoStep extends StatelessWidget {
  const _VideoStep({
    required this.video,
    required this.onSelect,
    required this.onAddVideos,
  });
  final JsonMap? video;
  final VoidCallback? onSelect;
  final VoidCallback? onAddVideos;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    if (video == null) {
      return _ImportCard(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.lg,
          vertical: 40,
        ),
        child: Column(
          children: [
            Icon(LucideIcons.fileVideo, size: 34, color: c.orange),
            const SizedBox(height: Spacing.md),
            Text(
              context.bheText('选择原视频'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontSize: 17,
                height: 1.3,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              context.bheText('支持 MP4、MOV、M4V、AVI、MKV。同一场比赛的多段视频可以一起选，会建成一个项目。原视频不会被修改或上传。'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12,
                height: 1.45,
                color: c.textSecondary,
              ),
            ),
            const SizedBox(height: Spacing.md + 2),
            CsButton(
              label: Text(context.bheText('选择视频')),
              icon: LucideIcons.folderOpen,
              onPressed: onSelect,
            ),
          ],
        ),
      );
    }
    return _InfoPanel(
      title: context.bheText('视频已准备好'),
      icon: LucideIcons.checkCircle2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _videoSummary(video!, noAudio: context.bheText('无音频')),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: Spacing.md),
          _VideoProcessingHint(video: video!),
          const SizedBox(height: Spacing.md),
          CsButton(
            label: Text(context.bheText('添加同一场的其他视频')),
            icon: LucideIcons.plus,
            variant: CsButtonVariant.secondary,
            onPressed: onAddVideos,
          ),
        ],
      ),
    );
  }
}

class _VideoProcessingHint extends StatelessWidget {
  const _VideoProcessingHint({required this.video});

  final JsonMap video;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final advice = _videoProcessingAdvice(video);
    final color = advice.heavy ? c.warning : c.textSecondary;
    final background = advice.heavy
        ? c.warning.withValues(alpha: .09)
        : c.surface2;
    final border = advice.heavy
        ? c.warning.withValues(alpha: .35)
        : c.borderStrong;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.md,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(CsRadius.md),
        border: Border.all(color: border, width: .5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            advice.heavy ? Icons.schedule_rounded : Icons.info_outline_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: Spacing.sm),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: context.bheText(advice.title),
                    style: TextStyle(
                      color: advice.heavy ? c.textPrimary : color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextSpan(
                    text: '\n${context.bheText(advice.importDetail)}',
                    style: TextStyle(color: color, fontSize: 12, height: 1.45),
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

class _VideoProcessingAdvice {
  const _VideoProcessingAdvice({
    required this.heavy,
    required this.title,
    required this.importDetail,
  });

  final bool heavy;
  final String title;
  final String importDetail;
}

_VideoProcessingAdvice _videoProcessingAdvice(JsonMap video) {
  const gib = 1024 * 1024 * 1024;
  final sizeBytes = (video['source_size_bytes'] as num?)?.toInt() ?? 0;
  final durationMs = (video['duration_ms'] as num?)?.toInt() ?? 0;
  final width = (video['width'] as num?)?.toInt() ?? 0;
  final height = (video['height'] as num?)?.toInt() ?? 0;
  final durationSeconds = durationMs / 1000;
  final bitrateMbps = durationSeconds > 0
      ? sizeBytes * 8 / durationSeconds / 1000000
      : 0.0;
  final highResolution = width >= 3840 || height >= 2160;
  final heavy =
      sizeBytes >= 8 * gib ||
      highResolution ||
      bitrateMbps >= 80 ||
      durationMs >= const Duration(minutes: 45).inMilliseconds;
  final elevated =
      sizeBytes >= 2 * gib ||
      width >= 2560 ||
      height >= 1440 ||
      bitrateMbps >= 45 ||
      durationMs >= const Duration(minutes: 20).inMilliseconds;
  final sizeLabel = _formatBytes(sizeBytes);
  final videoLabel =
      '$sizeLabel · ${width > 0 && height > 0 ? '$width×$height' : '分辨率未知'}';

  if (heavy) {
    return _VideoProcessingAdvice(
      heavy: true,
      title: '视频较大，分析会久一些',
      importDetail: '$videoLabel。想更快可先转成 1080p MP4 再导入；分析期间不要关闭应用。',
    );
  }
  if (elevated) {
    return _VideoProcessingAdvice(
      heavy: false,
      title: '视频偏大，分析时间会比普通视频长一些',
      importDetail: '$videoLabel。建议保持电源和磁盘空间充足，想更快可先转成 1080p 再导入。',
    );
  }
  return const _VideoProcessingAdvice(
    heavy: false,
    title: '视频已就绪',
    importDetail: '全程本机分析，耗时取决于视频时长和清晰度。',
  );
}

bool _isElevatedVideo(JsonMap video) {
  const gib = 1024 * 1024 * 1024;
  final sizeBytes = (video['source_size_bytes'] as num?)?.toInt() ?? 0;
  final durationMs = (video['duration_ms'] as num?)?.toInt() ?? 0;
  final width = (video['width'] as num?)?.toInt() ?? 0;
  final height = (video['height'] as num?)?.toInt() ?? 0;
  return sizeBytes >= 2 * gib ||
      width >= 2560 ||
      height >= 1440 ||
      durationMs >= const Duration(minutes: 20).inMilliseconds;
}

String _formatBytes(int bytes) {
  if (bytes <= 0) return '文件大小未知';
  if (bytes >= 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(0)} MB';
  }
  return '${(bytes / 1024).toStringAsFixed(0)} KB';
}

/// 临时诊断层：显示播放器上报的媒体显示尺寸（不是原生纹理缓冲的尺寸），用来排查竖拍视频的方向。
///
/// 只在 `--dart-define BHE_DEBUG_VIDEO=true` 构建时出现。
class _VideoProbe extends StatelessWidget {
  const _VideoProbe({
    required this.controller,
    required this.rotation,
    required this.aspectRatio,
  });

  final VideoController? controller;
  final int rotation;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c == null) return const SizedBox.shrink();
    return StreamBuilder<int?>(
      stream: c.player.stream.width,
      builder: (context, widthSnapshot) {
        return StreamBuilder<int?>(
          stream: c.player.stream.height,
          builder: (context, heightSnapshot) {
            final width = widthSnapshot.data ?? 0;
            final height = heightSnapshot.data ?? 0;
            final ratio = height == 0 ? 0.0 : width / height;
            return DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Text(
                  'media ${width}x$height  rot=$rotation  '
                  'mediaAR=${ratio.toStringAsFixed(2)}  '
                  'frameAR=${aspectRatio.toStringAsFixed(2)}',
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _RotateVideoButton extends StatelessWidget {
  const _RotateVideoButton({
    required this.userRotation,
    required this.onPressed,
    this.disabledTooltip,
  });

  final int userRotation;
  final VoidCallback? onPressed;
  final String? disabledTooltip;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final label = l10n?.videoRotate90 ?? '旋转 90°';
    final tooltip =
        onPressed == null &&
            disabledTooltip != null &&
            disabledTooltip!.isNotEmpty
        ? disabledTooltip!
        : (l10n?.videoRotateTooltip ?? '顺时针旋转 90°（不修改原视频文件）');
    return Tooltip(
      key: const Key('import-rotate-video-tooltip'),
      message: tooltip,
      child: TextButton.icon(
        key: const Key('import-rotate-video-button'),
        onPressed: onPressed,
        style: _compactTextButtonStyle(context),
        icon: const Icon(LucideIcons.rotateCw, size: 15),
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label),
            if (userRotation != 0) ...[
              const SizedBox(width: 5),
              Container(
                key: const Key('import-rotate-angle-badge'),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: c.orange.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(CsRadius.sm),
                  border: Border.all(
                    color: c.orange.withValues(alpha: 0.35),
                    width: 0.5,
                  ),
                ),
                child: Text(
                  '$userRotation°',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: c.orange,
                    height: 1.2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AnalysisStep extends StatelessWidget {
  const _AnalysisStep({
    required this.videoPath,
    required this.durationMs,
    required this.aspectRatio,
    required this.startMs,
    required this.endMs,
    required this.enabled,
    required this.onChanged,
    this.rotation = 0,
    this.userRotation = 0,
    this.onRotate,
    this.rotateDisabledTooltip,
  });
  final String? videoPath;
  final int durationMs;
  final double aspectRatio;
  final int startMs;
  final int endMs;
  final bool enabled;
  final void Function(int startMs, int endMs) onChanged;
  final int rotation;
  final int userRotation;
  final VoidCallback? onRotate;
  final String? rotateDisabledTooltip;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final analyzed = (endMs - startMs).clamp(0, durationMs).toInt();
    final percent = durationMs <= 0 ? 0 : (analyzed * 100 / durationMs).round();
    final editor = _ImportCard(
      child: _AnalysisRangeEditor(
        videoPath: videoPath,
        durationMs: durationMs,
        aspectRatio: aspectRatio,
        rotation: rotation,
        userRotation: userRotation,
        onRotate: onRotate,
        rotateDisabledTooltip: rotateDisabledTooltip,
        startMs: startMs,
        endMs: endMs,
        enabled: enabled,
        onChanged: onChanged,
        onCommit: (_, _) async {},
      ),
    );
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ImportCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.bheText('分析范围'),
                style: _sectionTitleStyle(context),
              ),
              const SizedBox(height: Spacing.sm),
              Text(
                context.bheText('默认分析全片。拖动范围手柄跳过热身、暂停或比赛结束部分，修改会自动保存。'),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: c.textSecondary,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.md),
        _ImportCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _RangeStat(
                      label: l10n?.importRangeAnalyzed ?? '分析时长',
                      value: _formatDuration(analyzed),
                    ),
                  ),
                  Expanded(
                    child: _RangeStat(
                      label: l10n?.importRangeExcluded ?? '跳过时长',
                      value: _formatDuration(durationMs - analyzed),
                      muted: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              CsProgressTrack(
                value: durationMs <= 0 ? 0 : analyzed / durationMs,
                height: 5,
              ),
              const SizedBox(height: Spacing.sm),
              Text(
                l10n?.importRangeCoverage(
                      _formatDuration(durationMs),
                      percent,
                    ) ??
                    '全片 ${_formatDuration(durationMs)} · 分析其中 $percent%',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w400,
                  color: c.textTertiary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1000) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: editor),
              const SizedBox(width: Spacing.lg),
              SizedBox(width: 300, child: info),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [editor, const SizedBox(height: Spacing.md), info],
        );
      },
    );
  }
}

class _RangeStat extends StatelessWidget {
  const _RangeStat({
    required this.label,
    required this.value,
    this.muted = false,
  });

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
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: c.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.titleLarge?.copyWith(
            fontSize: 20,
            color: muted ? c.textSecondary : c.textPrimary,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _DetectionStep extends ConsumerStatefulWidget {
  const _DetectionStep({
    required this.state,
    required this.hoopBbox,
    required this.roi,
    required this.netRoi,
    required this.editingNet,
    required this.enabled,
    required this.aspectRatio,
    required this.onEditNetChanged,
    required this.onPreviewTimeChanged,
    required this.onPreviewPlaybackToggled,
    required this.onRefreshPreview,
    required this.previewPlaying,
    required this.onChanged,
    required this.onResetCurrent,
    this.rotation = 0,
    this.userRotation = 0,
    this.onRotate,
    this.rotateDisabledTooltip,
    this.showAutoDetectRoi = false,
    this.onAutoDetectRoi,
  });
  final ProjectState state;
  final Rect? hoopBbox;
  final Rect? roi;
  final Rect? netRoi;
  final bool editingNet;
  final bool enabled;
  final double aspectRatio;
  final int rotation;
  final int userRotation;
  final VoidCallback? onRotate;
  final String? rotateDisabledTooltip;
  final bool showAutoDetectRoi;
  final VoidCallback? onAutoDetectRoi;
  final ValueChanged<bool> onEditNetChanged;
  final ValueChanged<int> onPreviewTimeChanged;
  final VoidCallback onPreviewPlaybackToggled;
  final VoidCallback onRefreshPreview;
  final bool previewPlaying;
  final ValueChanged<Rect> onChanged;
  final VoidCallback onResetCurrent;

  @override
  ConsumerState<_DetectionStep> createState() => _DetectionStepState();
}

class _DetectionStepState extends ConsumerState<_DetectionStep> {
  Timer? _readyWatch;
  late final _playback = ref.read(playbackCoordinatorProvider);
  bool _routeActive = true;

  Future<void> _pauseForDialog() async {
    _playingRequested = false;
    await _player?.pause();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeActive = TickerMode.valuesOf(context).enabled;
    if (!_routeActive) {
      unawaited(
        _pauseForDialog().catchError((Object error) {
          debugPrint('Hidden detection preview pause failed: $error');
        }),
      );
    }
  }

  Player? _player;
  VideoController? _controller;
  bool _useSoftware = useSoftwareVideo();
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<bool>? _playingSubscription;
  bool _playerReady = false;
  bool _playing = false;
  bool _playingRequested = false;
  int _lastSyncedMs = -1;

  String? get _videoPath => widget.state.video?['source_path']?.toString();

  @override
  void initState() {
    super.initState();
    unawaited(_openVideo());
  }

  @override
  void dispose() {
    _readyWatch?.cancel();
    // 组件卸载后纹理不再渲染,此时销毁是安全的(见 review 页同类处理)。
    unawaited(_positionSubscription?.cancel());
    unawaited(_playingSubscription?.cancel());
    final player = _player;
    _player = null;
    _controller = null;
    unawaited(() async {
      if (player == null) return;
      try {
        await player.stop();
      } catch (error) { appLog('warn', 'import_video_screen', 'dispose 忽略了错误: $error'); }
      try {
        await disposeLoggedPlayer(player, '导入页');
      } catch (error) { appLog('warn', 'import_video_screen', 'dispose 忽略了错误: $error'); }
    }());
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _DetectionStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.video?['source_path']?.toString() != _videoPath) {
      unawaited(_openVideo());
      return;
    }
    // 外部(进入步骤/自动识别)更新了标记画面时间时,播放器跟随 seek。
    final previewMs = widget.state.previewTimeMs;
    if (_playerReady && previewMs != _lastSyncedMs) {
      _lastSyncedMs = previewMs;
      unawaited(_player!.seek(Duration(milliseconds: previewMs)));
    }
    if (widget.previewPlaying != oldWidget.previewPlaying) {
      _syncPlaying(widget.previewPlaying);
    }
  }

  Future<void> _openVideo() async {
    final path = _videoPath;
    await _positionSubscription?.cancel();
    await _playingSubscription?.cancel();
    if (!mounted) return;
    setState(() => _playerReady = false);
    if (path == null || path.isEmpty || !File(path).existsSync()) return;
    try {
      final project = ref.read(projectProvider);
      final video =
          videoMetadataForOpenedPath(
            path,
            currentVideo: project.video,
            videos: project.videos,
          ) ??
          project.video;
      final wantSoftware = useSoftwareVideoFor(video);
      if (_player != null && _controller != null && _useSoftware != wantSoftware) {
        final oldPlayer = _player!;
        _player = null;
        _controller = null;
        if (mounted) {
          setState(() => _playerReady = false);
          await WidgetsBinding.instance.endOfFrame;
        }
        try {
          await oldPlayer.stop();
        } catch (_) {}
        try {
          await disposeLoggedPlayer(oldPlayer, '导入页');
        } catch (_) {}
        if (!mounted) return;
      }
      if (_player == null || _controller == null) {
        final player = createLoggedPlayer('导入页');
        final configured = await createVideoControllerForVideo(
          player,
          where: '导入页',
          video: video,
        );
        if (!mounted) {
          unawaited(disposeLoggedPlayer(player, '导入页'));
          return;
        }
        _player = player;
        _controller = configured.controller;
        _useSoftware = configured.useSoftware;
      }
      _positionSubscription = _player!.stream.position.listen((position) {
        if (!mounted || !_playing) return;
        _lastSyncedMs = position.inMilliseconds;
        widget.onPreviewTimeChanged(position.inMilliseconds);
      });
      _playingSubscription = _player!.stream.playing.listen((playing) {
        if (!mounted) return;
        // 防自动播放闸:media_kit 偶尔在 open/seek 后意外触发播放,
        // 造成"界面没在播放却有声音"。未经用户请求的播放立即暂停。
        if (playing && !_playingRequested) {
          unawaited(_player!.pause());
          return;
        }
        setState(() => _playing = playing);
      });
      await matchPlayerToSourceRotation(
        _player!,
        rotation: widget.rotation,
        useSoftware: _useSoftware,
      );
      await openLoggedMedia(
        _player!,
        '导入页',
        path,
        video: video,
      );
      final readyWatch = _readyWatch = watchPlayerReadyTimeout('导入页');
      try {
        await waitForPlayableDuration(
          current: _player!.state.duration,
          updates: _player!.stream.duration,
        );
      } finally {
        readyWatch.cancel();
        if (identical(_readyWatch, readyWatch)) _readyWatch = null;
      }
      final target = widget.state.previewTimeMs;
      if (target > 0) {
        try {
          await _player!.seek(Duration(milliseconds: target));
        } catch (error) {
          appLog('error', 'player', '导入页 seek 失败 target=${target}ms: $error');
          rethrow;
        }
      }
      _lastSyncedMs = target;
      if (mounted) setState(() => _playerReady = true);
    } catch (error) {
      appLog('warn', 'import_video_screen', '_openVideo 忽略了错误: $error');
      // 打开失败或等媒体就绪超时，回退到引擎抽帧预览。保留播放器实例：重新打开时
      // 复用，组件卸载时由 dispose() 释放；直接置空会让这个实例永远不被释放。
      if (mounted) setState(() => _playerReady = false);
    }
  }

  void _syncPlaying(bool playing) {
    if (playing && (!_routeActive || _playback.dialogActive)) return;
    final player = _player;
    if (player == null) return;
    if (playing) {
      unawaited(player.play());
    } else {
      unawaited(player.pause());
    }
  }

  void _seekTo(int timeMs) {
    final player = _player;
    if (player == null) return;
    _lastSyncedMs = timeMs;
    unawaited(player.seek(Duration(milliseconds: timeMs)));
    widget.onPreviewTimeChanged(timeMs);
  }

  void _togglePlaying() {
    if (!_routeActive || _playback.dialogActive) return;
    final player = _player;
    if (player == null || !_playerReady) return;
    if (_playing) {
      _playingRequested = false;
      unawaited(player.pause());
    } else {
      final duration =
          (widget.state.video?['duration_ms'] as num?)?.toInt() ?? 0;
      if (duration > 0 && widget.state.previewTimeMs >= duration) {
        _lastSyncedMs = 0;
        unawaited(player.seek(Duration.zero));
      }
      _playingRequested = true;
      unawaited(player.play());
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final state = widget.state;
    return _InfoPanel(
      title: context.bheText('篮筐区域'),
      icon: LucideIcons.target,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KeyedSubtree(
            key: _importGuideRegionKey,
            child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: _fill(context, strong: true),
                  borderRadius: BorderRadius.circular(CsRadius.md),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _CalibrationTargetButton(
                      key: const ValueKey('region-target-shot'),
                      index: '1',
                      label: context.bheText('投篮区（橙色）'),
                      color: c.orange,
                      selected: !widget.editingNet,
                      onPressed: widget.enabled
                          ? () => widget.onEditNetChanged(false)
                          : null,
                    ),
                    const SizedBox(width: 2),
                    _CalibrationTargetButton(
                      key: const ValueKey('region-target-net'),
                      index: '2',
                      label: context.bheText('篮网区（白色）'),
                      color: Colors.white,
                      selected: widget.editingNet,
                      onPressed: widget.enabled
                          ? () => widget.onEditNetChanged(true)
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _RotateVideoButton(
                      userRotation: widget.userRotation,
                      onPressed: widget.onRotate,
                      disabledTooltip: widget.rotateDisabledTooltip,
                    ),
                    TextButton.icon(
                      key: const Key('hoop-example-open'),
                      onPressed: () => showHoopExampleDialog(context),
                      style: _compactTextButtonStyle(context),
                      icon: const Icon(Icons.image_outlined, size: 15),
                      label: Text(context.bheText('看示例')),
                    ),
                    if (widget.showAutoDetectRoi)
                      TextButton.icon(
                        key: const Key('import-redetect-roi-button'),
                        onPressed: widget.onAutoDetectRoi,
                        style: _compactTextButtonStyle(context),
                        icon: const Icon(LucideIcons.scanSearch, size: 15),
                        label: Text(
                          Localizations.of<BheLocalizations>(
                                context,
                                BheLocalizations,
                              )?.videoRotateRedetectRoi ??
                              '自动识别篮筐',
                        ),
                      )
                    else
                      TextButton.icon(
                        onPressed: widget.enabled
                            ? widget.onResetCurrent
                            : null,
                        style: _compactTextButtonStyle(context),
                        icon: const Icon(Icons.restart_alt_rounded, size: 15),
                        label: Text(
                          context.bheText(
                            widget.editingNet ? '恢复篮网区' : '恢复投篮区',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.editingNet
                ? context.bheText(
                    '当前编辑白色篮网区：覆盖篮圈下方到网底，尽量不要包含篮板、球员或地面。',
                  )
                : context.bheText(
                    '当前编辑橙色投篮区：覆盖来球路线、篮圈和篮网下方的落球范围。',
                  ),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 12,
              color: c.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          if (state.roiSource == 'auto') ...[
            Text(
              context.bheText(
                '已自动挑好 ${_formatPreviewTime(state.previewTimeMs)} 的画面用来框篮筐',
              ),
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              context.bheText('当前能看清篮筐；如果被挡住，拖进度条换一帧就行。'),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: Spacing.sm),
          ],
KeyedSubtree(
            key: _importGuideRoiKey,
            child: ValueListenableBuilder<bool>(
              valueListenable: videoSurfaceHidden,
              builder: (context, hidden, _) => Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: hidden ? 600 : double.infinity),
                  child: _RoiCanvas(
            enabled: widget.enabled && !state.previewRefreshing,
            videoController: _playerReady ? _controller : null,
            useSoftwareVideo: _useSoftware,
            previewPath: state.previewPath,
            aspectRatio: widget.aspectRatio,
            rotation: widget.rotation,
            userRotation: widget.userRotation,
            roi: widget.editingNet ? widget.netRoi : widget.roi,
            secondaryRoi: widget.editingNet ? widget.roi : widget.netRoi,
            activeColor: widget.editingNet ? Colors.white : c.orange,
            secondaryColor: widget.editingNet ? c.orange : Colors.white,
            activeLabel: context.bheText(widget.editingNet ? '篮网区' : '投篮区'),
            secondaryLabel: context.bheText(
              widget.editingNet ? '投篮区' : '篮网区',
            ),
            onRefreshPreview: widget.onRefreshPreview,
            onChanged: widget.onChanged,
            onEditComplete: () {},
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _PreviewTimeControls(
            timeMs: state.previewTimeMs,
            durationMs: (state.video?['duration_ms'] as num?)?.toInt() ?? 0,
            enabled:
                widget.enabled &&
                !state.roiDetecting &&
                !state.previewRefreshing,
            playing: _playing,
            onStep: _playerReady
                ? _seekTo
                : (timeMs) => widget.onPreviewTimeChanged(timeMs),
            onTogglePlayback: _playerReady
                ? _togglePlaying
                : widget.onPreviewPlaybackToggled,
          ),
          if (state.previewRefreshing) ...[
            const SizedBox(height: Spacing.xs),
            Row(
              children: [
                const CsSpinner(size: 13),
                const SizedBox(width: Spacing.xs),
                Text(
                  context.bheText('正在切换框选画面…'),
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Text(
            context.bheText(
              '系统会先自动识别篮筐。橙色框住投篮区，白色框住篮网摆动范围；拖动或缩放后会自动保存。',
            ),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 12,
              color: c.textSecondary,
              height: 1.45,
            ),
          ),
          if (state.roiDetecting) ...[
            const SizedBox(height: Spacing.sm),
            const CsProgressTrack(indeterminate: true, height: 2),
            const SizedBox(height: Spacing.xs),
            Text(
              context.bheText('正在自动识别篮筐区域…'),
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: c.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

class _ClipWindowSelector extends StatelessWidget {
  const _ClipWindowSelector({
    required this.beforeSeconds,
    required this.afterSeconds,
    required this.onBeforeChanged,
    required this.onAfterChanged,
  });

  final int beforeSeconds;
  final int afterSeconds;
  final ValueChanged<int> onBeforeChanged;
  final ValueChanged<int> onAfterChanged;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final totalSeconds = beforeSeconds + afterSeconds;
    final dark = theme.brightness == Brightness.dark;
    final segmentText = theme.textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.w600,
      color: c.orange,
    );
    return _ImportCard(
      transparent: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: Spacing.sm,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(
                context.bheText('片段时长'),
                style: _sectionTitleStyle(context),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 1),
                child: Text(
                  l10n?.importClipLengthHint ?? '审核时仍可单独调整每个片段',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w400,
                    color: c.textTertiary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _SecondSelector(
                  key: const Key('clip-before'),
                  label: context.bheText('进球前'),
                  value: beforeSeconds,
                  options: _beforeSecondOptions,
                  onChanged: onBeforeChanged,
                ),
              ),
              const SizedBox(width: Spacing.md),
              Expanded(
                child: _SecondSelector(
                  key: const Key('clip-after'),
                  label: context.bheText('进球后'),
                  value: afterSeconds,
                  options: _afterSecondOptions,
                  onChanged: onAfterChanged,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(CsRadius.sm),
            child: SizedBox(
              height: 22,
              child: Row(
                children: [
                  if (beforeSeconds > 0)
                    Expanded(
                      flex: beforeSeconds,
                      child: ColoredBox(
                        color: c.orangeFill.withValues(alpha: dark ? .14 : .12),
                        child: Center(
                          child: Text(
                            '${context.bheText('进球前')} $beforeSeconds ${context.bheText('秒')}',
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            style: segmentText,
                          ),
                        ),
                      ),
                    ),
                  Container(width: 2, color: c.orangeFill),
                  Expanded(
                    flex: afterSeconds,
                    child: ColoredBox(
                      color: c.orangeFill.withValues(alpha: .06),
                      child: Center(
                        child: Text(
                          '${context.bheText('进球后')} $afterSeconds ${context.bheText('秒')}',
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: segmentText,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              l10n?.importClipTotal(totalSeconds) ?? '每段 $totalSeconds 秒',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Steps through the allowed second options so the value never leaves them.
class _SecondSelector extends StatelessWidget {
  const _SecondSelector({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    super.key,
  });

  final String label;
  final int value;
  final List<int> options;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final index = options.indexOf(value);
    final dark = theme.brightness == Brightness.dark;
    const buttonSize = BoxConstraints.tightFor(width: 40, height: 36);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: c.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 36,
          decoration: BoxDecoration(
            color: dark ? _fill(context) : c.surface,
            borderRadius: BorderRadius.circular(CsRadius.md),
            border: Border.fromBorderSide(_hairline(c)),
          ),
          child: Row(
            children: [
              IconButton(
                key: const ValueKey('decrease'),
                tooltip: '−',
                onPressed: index > 0 ? () => onChanged(options[index - 1]) : null,
                icon: const Icon(Icons.remove, size: 16),
                color: c.textSecondary,
                constraints: buttonSize,
                padding: EdgeInsets.zero,
              ),
              Expanded(
                child: Text(
                  '$value ${context.bheText('秒')}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('increase'),
                tooltip: '+',
                onPressed: index >= 0 && index < options.length - 1
                    ? () => onChanged(options[index + 1])
                    : null,
                icon: const Icon(Icons.add, size: 16),
                color: c.textSecondary,
                constraints: buttonSize,
                padding: EdgeInsets.zero,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

int _selectedSeconds(
  Object? raw, {
  required int fallback,
  required List<int> options,
}) {
  final value = (raw as num?)?.round();
  return value != null && options.contains(value) ? value : fallback;
}

class _SummaryStep extends StatelessWidget {
  const _SummaryStep({
    required this.state,
    required this.startMs,
    required this.endMs,
    required this.roi,
    required this.netRoi,
    required this.analysisMode,
    required this.beforeSeconds,
    required this.afterSeconds,
    required this.fastModeEnabled,
    required this.onAnalysisModeChanged,
    required this.onBeforeSecondsChanged,
    required this.onAfterSecondsChanged,
    required this.onEditStep,
    required this.roster,
    this.prepare,
  });
  final ProjectState state;
  final int startMs;
  final int endMs;
  final Rect? roi;
  final Rect? netRoi;
  final String analysisMode;
  final int beforeSeconds;
  final int afterSeconds;
  final bool fastModeEnabled;
  final ValueChanged<String> onAnalysisModeChanged;
  final ValueChanged<int> onBeforeSecondsChanged;
  final ValueChanged<int> onAfterSecondsChanged;
  final ValueChanged<int>? onEditStep;
  final Widget roster;
  final Widget? prepare;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final durationMs = (state.video?['duration_ms'] as num?)?.toInt() ?? 0;
    final analyzed = (endMs - startMs).clamp(0, durationMs).toInt();
    final estimate = estimateAnalysisDuration(
      startMs: startMs,
      endMs: endMs,
      width: (state.video?['width'] as num?)?.toInt() ?? 0,
      height: (state.video?['height'] as num?)?.toInt() ?? 0,
      mode: analysisMode,
    );
    Widget regionLine(String label, String value, Color border, bool ok) =>
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  border: Border.all(color: border, width: 1.5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 13),
                ),
              ),
              const SizedBox(width: Spacing.xs),
              Text(
                value,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  color: ok ? c.goal : c.warning,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );

    final summary = _ImportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n?.importSummaryTitle ?? '配置摘要',
            style: _sectionTitleStyle(context),
          ),
          const SizedBox(height: Spacing.xs),
          _SummaryRow(
            label: context.bheText('视频'),
            onEdit: onEditStep == null ? null : () => onEditStep!(0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.video?['source_path']
                          ?.toString()
                          .split(RegExp(r'[/\\]'))
                          .last ??
                      '-',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (state.video != null)
                  Text(
                    _videoSummary(
                      state.video!,
                      noAudio: context.bheText('无音频'),
                    ),
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w400,
                      color: c.textTertiary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
          _SummaryRow(
            label: context.bheText('分析范围'),
            onEdit: onEditStep == null ? null : () => onEditStep!(1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_formatDuration(startMs)} – ${_formatDuration(endMs)}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  '${l10n?.importRangeAnalyzed ?? '分析时长'} ${_formatDuration(analyzed)} · '
                  '${l10n?.importRangeExcluded ?? '跳过时长'} ${_formatDuration(durationMs - analyzed)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w400,
                    color: c.textTertiary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          _SummaryRow(
            label: context.bheText('篮筐区域'),
            onEdit: onEditStep == null ? null : () => onEditStep!(2),
            last: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                regionLine(
                  context.bheText('投篮区（橙色）'),
                  roi == null ? context.bheText('未设置') : context.bheText('已设置'),
                  c.orange,
                  roi != null,
                ),
                regionLine(
                  context.bheText('篮网区（白色）'),
                  netRoi == null
                      ? context.bheText('自动推荐')
                      : context.bheText('已设置'),
                  c.textPrimary,
                  true,
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final settings = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        roster,
        const SizedBox(height: Spacing.lg),
        if (fastModeEnabled) ...[
          Text(
            l10n?.importAnalysisMode ?? '分析模式',
            style: _sectionTitleStyle(context),
          ),
          const SizedBox(height: 10),
          KeyedSubtree(
            key: _importGuideModeKey,
            child: Row(
            children: [
              Expanded(
                child: _AnalysisModeOption(
                  key: const Key('analysis-mode-standard'),
                  title: context.bheText('标准分析'),
                  badge: l10n?.importRecommended ?? '推荐',
                  description:
                      l10n?.importStandardDescription ?? '完整检测，漏检更少。',
                  selected: analysisMode != 'fast',
                  onTap: () => onAnalysisModeChanged('standard'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _AnalysisModeOption(
                  key: const Key('analysis-mode-fast'),
                  title: context.bheText('快速分析'),
                  description:
                      l10n?.importFastDescription ??
                      '降低画质快速扫描，耗时更短，但可能漏掉少量进球。',
                  selected: analysisMode == 'fast',
                  onTap: () => onAnalysisModeChanged('fast'),
                ),
              ),
            ],
          ),
          ),
          const SizedBox(height: Spacing.md),
        ],
KeyedSubtree(
            key: _importGuideClipKey,
            child:         _ClipWindowSelector(
          beforeSeconds: beforeSeconds,
          afterSeconds: afterSeconds,
          onBeforeChanged: onBeforeSecondsChanged,
          onAfterChanged: onAfterSecondsChanged,
        ),
          ),
        const SizedBox(height: Spacing.md),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.md,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: _fill(context),
            borderRadius: BorderRadius.circular(CsRadius.md),
            border: Border.fromBorderSide(_hairline(c)),
          ),
          child: Row(
            children: [
              Icon(Icons.schedule_outlined, size: 15, color: c.textSecondary),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Text(
                  l10n?.importEstimate(context.bheText(estimate.label)) ??
                      '预计耗时 ${estimate.label}（实际受视频清晰度和电脑性能影响）',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    color: c.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final summaryColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [summary, if (prepare != null) ...[const SizedBox(height: Spacing.md), prepare!]],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1000) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 10, child: summaryColumn),
              const SizedBox(width: Spacing.lg),
              Expanded(flex: 11, child: settings),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [summaryColumn, const SizedBox(height: Spacing.md), settings],
        );
      },
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.child,
    required this.onEdit,
    this.last = false,
  });

  final String label;
  final Widget child;
  final VoidCallback? onEdit;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: _softHairline(c)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Padding(
              padding: const EdgeInsets.only(top: 2, right: Spacing.sm),
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: c.textSecondary,
                ),
              ),
            ),
          ),
          Expanded(child: child),
          TextButton(
            onPressed: onEdit,
            style: _compactTextButtonStyle(context),
            child: Text(l10n?.importEdit ?? '修改'),
          ),
        ],
      ),
    );
  }
}

class _AnalysisModeOption extends StatelessWidget {
  const _AnalysisModeOption({
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
    this.badge,
    super.key,
  });

  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Semantics(
      button: true,
      selected: selected,
      child: _ImportTile(
        color: selected
            ? Color.alphaBlend(c.orangeFill.withValues(alpha: .07), c.surface)
            : dark
            ? _fill(context)
            : c.surface,
        side: selected
            ? BorderSide(color: c.orangeFill)
            : _hairline(c),
        radius: 10,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 16,
                height: 16,
                margin: const EdgeInsets.only(top: 1),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? c.orangeFill : c.textTertiary,
                    width: 1.5,
                  ),
                ),
                child: selected
                    ? Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.orangeFill,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (badge != null)
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: c.orangeFill.withValues(
                                alpha: dark ? .14 : .12,
                              ),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              child: Text(
                                badge!,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.orange,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        height: 1.45,
                        color: c.textSecondary,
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

class AnalysisDurationEstimate {
  const AnalysisDurationEstimate({
    required this.minimum,
    required this.maximum,
    required this.label,
  });

  final Duration minimum;
  final Duration maximum;
  final String label;
}

/// Gives a deliberately broad preflight estimate rather than pretending to
/// predict the exact runtime before the engine has run on this device.
AnalysisDurationEstimate estimateAnalysisDuration({
  required int startMs,
  required int endMs,
  required int width,
  required int height,
  required String mode,
}) {
  final durationSeconds = ((endMs - startMs).clamp(0, 1 << 31) / 1000)
      .toDouble();
  if (durationSeconds <= 0) {
    return const AnalysisDurationEstimate(
      minimum: Duration.zero,
      maximum: Duration.zero,
      label: '暂无法估算',
    );
  }
  final resolutionFactor = width >= 3840 || height >= 2160
      ? 1.8
      : width >= 2560 || height >= 1440
      ? 1.35
      : width > 0 && height > 0 && width <= 1280
      ? 0.85
      : 1.0;
  final fast = mode == 'fast';
  final minimumSeconds =
      durationSeconds * (fast ? 0.06 : 0.12) * resolutionFactor;
  final maximumSeconds =
      durationSeconds * (fast ? 0.18 : 0.28) * resolutionFactor;
  final minimum = Duration(seconds: minimumSeconds.ceil());
  final maximum = Duration(seconds: maximumSeconds.ceil());
  final minimumMinutes = _formatEstimateMinutes(minimum);
  final maximumMinutes = _formatEstimateMinutes(maximum);
  return AnalysisDurationEstimate(
    minimum: minimum,
    maximum: maximum,
    label: minimumMinutes == maximumMinutes
        ? '约 $minimumMinutes 分钟'
        : '约 $minimumMinutes–$maximumMinutes 分钟',
  );
}

String _formatEstimateMinutes(Duration duration) {
  final minutes = (duration.inSeconds / 60).ceil();
  return '${minutes <= 1 ? 1 : minutes}';
}

class _InfoPanel extends StatelessWidget {
  const _InfoPanel({
    required this.title,
    required this.icon,
    required this.child,
    this.subtitle,
  });
  final String title;
  final IconData icon;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    return _ImportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: c.textSecondary),
              const SizedBox(width: Spacing.sm),
              Flexible(child: Text(title, style: _sectionTitleStyle(context))),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: Spacing.xs),
            Text(
              subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12,
                color: c.textSecondary,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

Map<String, double>? _rectJson(Rect? rect) => rect == null
    ? null
    : <String, double>{
        'x1': rect.left,
        'y1': rect.top,
        'x2': rect.right,
        'y2': rect.bottom,
      };

Map<String, dynamic>? _rectMap(String key, Rect? rect) =>
    rect == null ? null : <String, dynamic>{key: _rectJson(rect)};

Rect? _rectFromJson(Object? raw) {
  if (raw is! Map) return null;
  final map = raw.cast<String, dynamic>();
  final x1 = (map['x1'] as num?)?.toDouble();
  final y1 = (map['y1'] as num?)?.toDouble();
  final x2 = (map['x2'] as num?)?.toDouble();
  final y2 = (map['y2'] as num?)?.toDouble();
  if ([x1, y1, x2, y2].any((value) => value == null)) return null;
  return Rect.fromLTRB(x1!, y1!, x2!, y2!);
}

String _videoSummary(JsonMap video, {required String noAudio}) {
  final w = video['width'] ?? '-';
  final h = video['height'] ?? '-';
  final fps = (video['fps'] as num?)?.toStringAsFixed(2) ?? '-';
  final duration = (video['duration_ms'] as num?)?.toInt() ?? 0;
  final codec = video['video_codec'] ?? '-';
  final audio = video['audio_codec'] ?? noAudio;
  return '$w×$h · $fps fps · ${_formatDuration(duration)} · $codec / $audio';
}

int _analysisStart(ProjectState state) =>
    (state.video?['analysis_start_ms'] as num?)?.toInt() ?? 0;

int _analysisEnd(ProjectState state) =>
    (state.video?['analysis_end_ms'] as num?)?.toInt() ??
    ((state.video?['duration_ms'] as num?)?.toInt() ?? 0);

String _formatPreviewTime(int milliseconds) {
  final safe = milliseconds.clamp(0, 24 * 60 * 60 * 1000).toInt();
  final seconds = safe ~/ 1000;
  final tenths = (safe % 1000) ~/ 100;
  final minutes = seconds ~/ 60;
  final remaining = seconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:'
      '${remaining.toString().padLeft(2, '0')}.$tenths';
}

String _formatDuration(int milliseconds) {
  final seconds = milliseconds ~/ 1000;
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final remaining = seconds % 60;
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:'
        '${remaining.toString().padLeft(2, '0')}';
  }
  return '${minutes.toString().padLeft(2, '0')}:'
      '${remaining.toString().padLeft(2, '0')}';
}

class _AnalysisRangeEditor extends ConsumerStatefulWidget {
  const _AnalysisRangeEditor({
    required this.videoPath,
    required this.durationMs,
    required this.aspectRatio,
    required this.startMs,
    required this.endMs,
    required this.enabled,
    required this.onChanged,
    required this.onCommit,
    this.rotation = 0,
    this.userRotation = 0,
    this.onRotate,
    this.rotateDisabledTooltip,
  });

  final String? videoPath;
  final int durationMs;
  final double aspectRatio;
  final int rotation;
  final int userRotation;
  final VoidCallback? onRotate;
  final String? rotateDisabledTooltip;
  final int startMs;
  final int endMs;
  final bool enabled;
  final void Function(int startMs, int endMs) onChanged;
  final Future<void> Function(int startMs, int endMs) onCommit;

  @override
  ConsumerState<_AnalysisRangeEditor> createState() =>
      _AnalysisRangeEditorState();
}

class _AnalysisRangeEditorState extends ConsumerState<_AnalysisRangeEditor> {
  late final _playback = ref.read(playbackCoordinatorProvider);
  bool _routeActive = true;

  Future<void> _pauseForDialog() async {
    _playbackRequested = false;
    await _player?.pause();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeActive = TickerMode.valuesOf(context).enabled;
    if (!_routeActive) {
      unawaited(
        _pauseForDialog().catchError((Object error) {
          debugPrint('Hidden range preview pause failed: $error');
        }),
      );
    }
  }

  Player? _player;
  VideoController? _controller;
  bool _useSoftware = useSoftwareVideo();
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<bool>? _playingSubscription;
  late int _startMs = widget.startMs;
  late int _endMs = widget.endMs;
  int _positionMs = 0;
  bool _playing = false;
  bool _playbackRequested = false;
  bool _ready = false;
  String? _error;
  bool _saving = false;
  int _mediaGeneration = 0;

  @override
  void initState() {
    super.initState();
    _openVideo();
  }

  @override
  void didUpdateWidget(covariant _AnalysisRangeEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoPath != widget.videoPath) {
      _openVideo();
    } else {
      if (oldWidget.startMs != widget.startMs) _startMs = widget.startMs;
      if (oldWidget.endMs != widget.endMs) _endMs = widget.endMs;
    }
  }

  Future<void> _openVideo() async {
    final generation = ++_mediaGeneration;
    final path = widget.videoPath;
    await _positionSubscription?.cancel();
    await _playingSubscription?.cancel();
    final project = ref.read(projectProvider);
    final video = path == null || path.isEmpty
        ? null
        : (videoMetadataForOpenedPath(
                path,
                currentVideo: project.video,
                videos: project.videos,
              ) ??
              project.video);
    final wantSoftware = useSoftwareVideoFor(video);
    if (mounted) {
      setState(() {
        _ready = false;
        _playing = false;
        _playbackRequested = false;
        _error = null;
      });
    }
    if (path == null || path.isEmpty || !File(path).existsSync()) return;
    if (_player != null && _controller != null && _useSoftware != wantSoftware) {
      final oldPlayer = _player!;
      _player = null;
      _controller = null;
      if (mounted) {
        setState(() {});
        await WidgetsBinding.instance.endOfFrame;
      }
      try {
        await oldPlayer.stop();
      } catch (_) {}
      try {
        await disposeLoggedPlayer(oldPlayer, '导入页');
      } catch (_) {}
      if (!mounted || generation != _mediaGeneration) return;
    }
    // 同渲染模式复用已存在的 Player/VideoController，避免切换片源时与光栅线程死锁。
    if (_player == null || _controller == null) {
      final created = createLoggedPlayer('导入页');
      final configured = await createVideoControllerForVideo(
        created,
        where: '导入页',
        video: video,
      );
      if (!mounted || generation != _mediaGeneration) {
        unawaited(disposeLoggedPlayer(created, '导入页'));
        return;
      }
      _player = created;
      _controller = configured.controller;
      _useSoftware = configured.useSoftware;
    }
    final player = _player!;
    _positionSubscription = player.stream.position.listen((position) {
      if (!mounted || generation != _mediaGeneration) return;
      final value = position.inMilliseconds;
      if ((value - _positionMs).abs() >= 100) {
        setState(() => _positionMs = value.clamp(0, widget.durationMs));
      }
    });
    _playingSubscription = player.stream.playing.listen((playing) {
      if (playing && !_playbackRequested) {
        unawaited(player.pause());
        return;
      }
      if (mounted && generation == _mediaGeneration) {
        setState(() => _playing = playing);
      }
    });
    try {
      await matchPlayerToSourceRotation(
        player,
        rotation: widget.rotation,
        useSoftware: _useSoftware,
      );
      await openLoggedMedia(
        player,
        '导入页',
        path,
        video: video,
      );
      _playbackRequested = false;
      await player.pause();
      if (mounted &&
          generation == _mediaGeneration &&
          identical(player, _player)) {
        setState(() {
          _ready = true;
          _error = null;
          _playing = player.state.playing;
        });
      }
    } catch (error) {
      if (mounted &&
          generation == _mediaGeneration &&
          identical(player, _player)) {
        setState(() {
          _ready = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  void dispose() {
    _mediaGeneration++;
    unawaited(_positionSubscription?.cancel());
    unawaited(_playingSubscription?.cancel());
    final player = _player;
    _player = null;
    _controller = null;
    unawaited(() async {
      if (player == null) return;
      try {
        await player.stop();
      } catch (error) { appLog('warn', 'import_video_screen', 'dispose 忽略了错误: $error'); }
      try {
        await disposeLoggedPlayer(player, '导入页');
      } catch (error) { appLog('warn', 'import_video_screen', 'dispose 忽略了错误: $error'); }
    }());
    super.dispose();
  }

  Future<void> _seek(int value) async {
    final target = value.clamp(0, widget.durationMs).toInt();
    if (mounted) setState(() => _positionMs = target);
    await _player?.seek(Duration(milliseconds: target));
  }

  Future<void> _togglePlayback() async {
    if (!_routeActive || _playback.dialogActive) return;
    final player = _player;
    if (player == null) return;
    if (player.state.playing) {
      _playbackRequested = false;
      await player.pause();
    } else {
      _playbackRequested = true;
      await player.play();
    }
  }

  Future<void> _commitRange(int startMs, int endMs) async {
    if (_saving) return;
    _saving = true;
    try {
      await widget.onCommit(startMs, endMs);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.durationMs <= 1000) return const SizedBox.shrink();
    final c = AppColors.of(context);
    final start = _startMs.clamp(0, widget.durationMs - 1000).toInt();
    final end = _endMs.clamp(start + 1000, widget.durationMs).toInt();
    final fullRange = start == 0 && end == widget.durationMs;
    final controller = _controller;
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            key: const Key('analysis-range-toolbar'),
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  fullRange
                      ? context.bheText(
                          '默认扫描完整视频。播放视频后设定起点和终点，可排除热身或结束部分。',
                        )
                      : context.bheText(
                          '仅扫描 ${_formatDuration(start)} - ${_formatDuration(end)}。',
                        ),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: c.textSecondary,
                    height: 1.45,
                  ),
                ),
              ),
              const SizedBox(width: Spacing.sm),
              _RotateVideoButton(
                userRotation: widget.userRotation,
                onPressed: widget.onRotate,
                disabledTooltip: widget.rotateDisabledTooltip,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            // Keep the timeline and footer on screen for tall sources.
            constraints: const BoxConstraints(maxHeight: 440),
            child: Center(
              child: AspectRatio(
                key: const Key('analysis-range-video-frame'),
            aspectRatio: widget.aspectRatio,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(CsRadius.md),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(CsRadius.md),
                child: _error != null
                  ? Center(
                      child: Text(
                        context.bheText('视频加载失败，请重新进入此步骤。'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: c.error, fontSize: 12),
                      ),
                    )
                  : controller == null || !_ready
                  ? const Center(child: CsSpinner(size: 20))
                  : Stack(
                      children: [
                        Positioned.fill(
                          child: IgnorePointer(
                            // 框已是视频的显示比例。Windows 软件渲染的纹理比例
                            // 可能不对、里面带黑边,cover 正好把黑边裁掉;带
                            // rotation 的源在 Windows 上不会自动转正,交给
                            // OrientedVideo 处理。
                            child: OrientedVideo(
                              controller: controller,
                              rotation: orientedVideoRotationFor(
                                rotation: widget.rotation,
                                userRotation: widget.userRotation,
                                useSoftware: _useSoftware,
                              ),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        if (const bool.fromEnvironment('BHE_DEBUG_VIDEO'))
                          Positioned(
                            left: 8,
                            top: 8,
                            child: _VideoProbe(
                              controller: controller,
                              rotation: widget.rotation,
                              aspectRatio: widget.aspectRatio,
                            ),
                          ),
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _ready
                                ? () => unawaited(_togglePlayback())
                                : null,
                            child: AnimatedOpacity(
                              opacity: _playing ? 0 : 1,
                              duration: const Duration(milliseconds: 160),
                              child: Center(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.62),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Padding(
                                    padding: EdgeInsets.all(14),
                                    child: Icon(
                                      Icons.play_arrow_rounded,
                                      color: Colors.white,
                                      size: 28,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: Spacing.xs,
                          right: Spacing.xs,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xD912141A),
                              borderRadius: BorderRadius.circular(CsRadius.sm),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: .12),
                                width: .5,
                              ),
                            ),
                            child: Text(
                              _formatDuration(_positionMs),
                              style: const TextStyle(
                                color: Color(0xFFEEF0F4),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
              ),
            ),
          ),
            ),
          ),
          const SizedBox(height: Spacing.sm),
          Row(
            children: [
              IconButton(
                tooltip: context.bheText('播放/暂停'),
                onPressed: _ready ? () => unawaited(_togglePlayback()) : null,
                icon: Icon(
                  _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
              ),
              const SizedBox(width: Spacing.xs),
              Expanded(
                child: Text(
                  context.bheText('拖动下方两个手柄，视频会跳到正在调整的位置。'),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: c.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          _AnalysisTimeline(
            durationMs: widget.durationMs,
            positionMs: _positionMs,
            startMs: start,
            endMs: end,
            enabled: widget.enabled,
            onSeek: (value) => unawaited(_seek(value)),
            onRangeChanged: (nextStart, nextEnd, seekTarget) {
              setState(() {
                _startMs = nextStart;
                _endMs = nextEnd;
              });
              widget.onChanged(nextStart, nextEnd);
              unawaited(_seek(seekTarget));
            },
            onRangeCommit: (nextStart, nextEnd) =>
                unawaited(_commitRange(nextStart, nextEnd)),
          ),
          const SizedBox(height: Spacing.sm),
          Wrap(
            spacing: Spacing.lg,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              _RangeHandleControls(
                keyPrefix: 'analysis-start',
                label: context.bheText('起点 ${_formatDuration(start)}'),
                setLabel:
                    Localizations.of<BheLocalizations>(
                      context,
                      BheLocalizations,
                    )?.importSetStart ??
                    '设为起点',
                enabled: widget.enabled,
                onNudge: (delta) =>
                    _applyRange(start + delta, end, start + delta),
                onSetHere: _ready
                    ? () => _applyRange(_positionMs, end, _positionMs)
                    : null,
              ),
              _RangeHandleControls(
                keyPrefix: 'analysis-end',
                label: context.bheText('终点 ${_formatDuration(end)}'),
                setLabel:
                    Localizations.of<BheLocalizations>(
                      context,
                      BheLocalizations,
                    )?.importSetEnd ??
                    '设为终点',
                enabled: widget.enabled,
                onNudge: (delta) => _applyRange(start, end + delta, end + delta),
                onSetHere: _ready
                    ? () => _applyRange(start, _positionMs, _positionMs)
                    : null,
              ),
              TextButton.icon(
                onPressed: widget.enabled && !fullRange
                    ? () => _applyRange(0, widget.durationMs, 0)
                    : null,
                style: _compactTextButtonStyle(context),
                icon: const Icon(Icons.unfold_more_rounded, size: 15),
                label: Text(context.bheText('使用全片')),
              ),
            ],
          ),
        ],
    );
  }

  void _applyRange(int startMs, int endMs, int seekTarget) {
    if (!widget.enabled) return;
    final start = startMs.clamp(0, widget.durationMs - 1000).toInt();
    final end = endMs.clamp(start + 1000, widget.durationMs).toInt();
    final adjustedStart = start.clamp(0, end - 1000).toInt();
    setState(() {
      _startMs = adjustedStart;
      _endMs = end;
    });
    widget.onChanged(adjustedStart, end);
    unawaited(_commitRange(adjustedStart, end));
    unawaited(_seek(seekTarget.clamp(0, widget.durationMs).toInt()));
  }
}

class _RangeHandleControls extends StatelessWidget {
  const _RangeHandleControls({
    required this.keyPrefix,
    required this.label,
    required this.setLabel,
    required this.enabled,
    required this.onNudge,
    required this.onSetHere,
  });

  final String keyPrefix;
  final String label;
  final String setLabel;
  final bool enabled;
  final ValueChanged<int> onNudge;
  final VoidCallback? onSetHere;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final compact = _compactButtonStyle(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: c.textPrimary,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedButton(
              key: ValueKey('$keyPrefix-minus'),
              style: compact,
              onPressed: enabled ? () => onNudge(-5000) : null,
              child: Text(context.bheText('−5 秒')),
            ),
            const SizedBox(width: 6),
            OutlinedButton(
              key: ValueKey('$keyPrefix-plus'),
              style: compact,
              onPressed: enabled ? () => onNudge(5000) : null,
              child: Text(context.bheText('+5 秒')),
            ),
            const SizedBox(width: 6),
            OutlinedButton.icon(
              key: ValueKey('$keyPrefix-set'),
              style: _compactButtonStyle(context, strong: true),
              onPressed: enabled ? onSetHere : null,
              icon: const Icon(Icons.my_location_rounded, size: 14),
              label: Text(setLabel),
            ),
          ],
        ),
      ],
    );
  }
}

class _AnalysisTimeline extends StatefulWidget {
  const _AnalysisTimeline({
    required this.durationMs,
    required this.positionMs,
    required this.startMs,
    required this.endMs,
    required this.enabled,
    required this.onSeek,
    required this.onRangeChanged,
    required this.onRangeCommit,
  });

  final int durationMs;
  final int positionMs;
  final int startMs;
  final int endMs;
  final bool enabled;
  final ValueChanged<int> onSeek;
  final void Function(int startMs, int endMs, int seekTarget) onRangeChanged;
  final void Function(int startMs, int endMs) onRangeCommit;

  @override
  State<_AnalysisTimeline> createState() => _AnalysisTimelineState();
}

class _AnalysisTimelineState extends State<_AnalysisTimeline> {
  int _dragTarget = -1;
  int _lastStartMs = 0;
  int _lastEndMs = 0;

  int _valueFor(double x, double width) {
    if (width <= 0 || widget.durationMs <= 0) return 0;
    return (x.clamp(0.0, width) / width * widget.durationMs).round();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return SizedBox(
      height: 92,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 0.0;
          double xFor(int value) =>
              (value / widget.durationMs * width).clamp(0.0, width).toDouble();
          final positionX = xFor(widget.positionMs);
          final common = _AnalysisTimelineStyle(
            rangeColor: c.orangeFill,
            trackColor: c.surface3,
            outsideColor: c.background.withValues(alpha: .58),
            handleColor: Colors.white,
            playheadColor: c.textPrimary,
          );
          return Column(
            children: [
              Row(
                children: [
                  Text(
                    context.bheText('播放进度'),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _formatDuration(widget.positionMs),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w400,
                      color: c.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Text(
                    context.bheText('分析范围'),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_formatDuration(widget.startMs)} - ${_formatDuration(widget.endMs)}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w400,
                      color: c.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              SizedBox(
                width: double.infinity,
                height: 42,
                child: MouseRegion(
                  cursor: widget.enabled
                      ? (_dragTarget >= 0
                            ? SystemMouseCursors.resizeLeftRight
                            : SystemMouseCursors.click)
                      : SystemMouseCursors.basic,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: widget.enabled
                        ? (details) => widget.onSeek(
                            _valueFor(details.localPosition.dx, width),
                          )
                        : null,
                    onPanStart: widget.enabled
                        ? (details) {
                            final startX = xFor(widget.startMs);
                            final endX = xFor(widget.endMs);
                            final x = details.localPosition.dx;
                            final startDistance = (x - startX).abs();
                            final endDistance = (x - endX).abs();
                            const handleHitSize = 30.0;
                            if (startDistance <= handleHitSize ||
                                endDistance <= handleHitSize) {
                              _dragTarget = startDistance <= endDistance
                                  ? 0
                                  : 1;
                            } else {
                              _dragTarget = -1;
                            }
                            _lastStartMs = widget.startMs;
                            _lastEndMs = widget.endMs;
                          }
                        : null,
                    onPanUpdate: widget.enabled
                        ? (details) {
                            final value = _valueFor(
                              details.localPosition.dx,
                              width,
                            );
                            if (_dragTarget == 0) {
                              final nextStart = value
                                  .clamp(0, widget.endMs - 1000)
                                  .toInt();
                              _lastStartMs = nextStart;
                              widget.onRangeChanged(
                                nextStart,
                                widget.endMs,
                                nextStart,
                              );
                            } else if (_dragTarget == 1) {
                              final nextEnd = value
                                  .clamp(
                                    widget.startMs + 1000,
                                    widget.durationMs,
                                  )
                                  .toInt();
                              _lastEndMs = nextEnd;
                              widget.onRangeChanged(
                                widget.startMs,
                                nextEnd,
                                nextEnd,
                              );
                            } else {
                              widget.onSeek(value);
                            }
                          }
                        : null,
                    onPanEnd: widget.enabled
                        ? (_) {
                            final target = _dragTarget;
                            _dragTarget = -1;
                            if (target == 0 || target == 1) {
                              widget.onRangeCommit(_lastStartMs, _lastEndMs);
                            }
                          }
                        : null,
                    onPanCancel: widget.enabled
                        ? () => setState(() => _dragTarget = -1)
                        : null,
                    child: CustomPaint(
                      size: Size(width, 42),
                      painter: _UnifiedTimelinePainter(
                        positionX: positionX,
                        startX: xFor(widget.startMs),
                        endX: xFor(widget.endMs),
                        style: common,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AnalysisTimelineStyle {
  const _AnalysisTimelineStyle({
    required this.rangeColor,
    required this.trackColor,
    required this.outsideColor,
    required this.handleColor,
    required this.playheadColor,
  });

  final Color rangeColor;
  final Color trackColor;
  final Color outsideColor;
  final Color handleColor;
  final Color playheadColor;
}

class _UnifiedTimelinePainter extends CustomPainter {
  const _UnifiedTimelinePainter({
    required this.positionX,
    required this.startX,
    required this.endX,
    required this.style,
  });

  final double positionX;
  final double startX;
  final double endX;
  final _AnalysisTimelineStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2 + 1;
    final trackLeft = 9.0;
    final trackRight = size.width - 9.0;
    final trackWidth = (trackRight - trackLeft).clamp(0.0, size.width);
    final start = trackLeft + (startX / size.width * trackWidth);
    final end = trackLeft + (endX / size.width * trackWidth);
    final position = trackLeft + (positionX / size.width * trackWidth);
    final track = RRect.fromRectAndRadius(
      Rect.fromLTWH(trackLeft, y - 2, trackWidth, 4),
      const Radius.circular(2),
    );
    canvas.drawRRect(track, Paint()..color = style.trackColor);
    canvas.drawRect(
      Rect.fromLTRB(trackLeft, y - 2, start, y + 2),
      Paint()..color = style.outsideColor,
    );
    canvas.drawRect(
      Rect.fromLTRB(end, y - 2, trackRight, y + 2),
      Paint()..color = style.outsideColor,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(start, y - 2, end, y + 2),
        const Radius.circular(2),
      ),
      Paint()..color = style.rangeColor,
    );
    final playhead = Paint()
      ..color = style.playheadColor
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(position, y - 16),
      Offset(position, y + 16),
      playhead,
    );
    for (final x in [start, end]) {
      final handle = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x, y), width: 12, height: 24),
        const Radius.circular(4),
      );
      canvas.drawRRect(
        handle.shift(const Offset(0, 1)),
        Paint()
          ..color = const Color(0x59000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
      );
      canvas.drawRRect(handle, Paint()..color = style.handleColor);
      canvas.drawRRect(
        handle,
        Paint()
          ..color = const Color(0x4D000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .5,
      );
      canvas.drawLine(
        Offset(x, y - 6),
        Offset(x, y + 6),
        Paint()
          ..color = style.rangeColor
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _UnifiedTimelinePainter oldDelegate) =>
      oldDelegate.positionX != positionX ||
      oldDelegate.startX != startX ||
      oldDelegate.endX != endX ||
      oldDelegate.style.rangeColor != style.rangeColor ||
      oldDelegate.style.trackColor != style.trackColor ||
      oldDelegate.style.playheadColor != style.playheadColor;
}

class _PreviewTimeControls extends StatelessWidget {
  const _PreviewTimeControls({
    required this.timeMs,
    required this.durationMs,
    required this.enabled,
    required this.playing,
    required this.onStep,
    required this.onTogglePlayback,
  });

  final int timeMs;
  final int durationMs;
  final bool enabled;
  final bool playing;
  final ValueChanged<int> onStep;
  final VoidCallback onTogglePlayback;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final step = (timeMs + 5000).clamp(0, durationMs).toInt();
    final back = (timeMs - 5000).clamp(0, durationMs).toInt();
    final compact = _compactButtonStyle(context);
    return Row(
      children: [
        Text(
          context.bheText('框选画面'),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: Spacing.sm),
        Text(
          _formatPreviewTime(timeMs),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: c.orange,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const Spacer(),
        OutlinedButton(
          style: compact,
          onPressed: enabled && timeMs > 0 ? () => onStep(back) : null,
          child: Text(context.bheText('−5 秒')),
        ),
        const SizedBox(width: 6),
        OutlinedButton.icon(
          style: _compactButtonStyle(context, strong: true),
          onPressed: enabled && (playing || timeMs < durationMs)
              ? onTogglePlayback
              : null,
          icon: Icon(
            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            size: 15,
          ),
          label: Text(context.bheText(playing ? '暂停' : '播放')),
        ),
        const SizedBox(width: 6),
        OutlinedButton(
          style: compact,
          onPressed: enabled && timeMs < durationMs ? () => onStep(step) : null,
          child: Text(context.bheText('+5 秒')),
        ),
      ],
    );
  }
}

class _CalibrationTargetButton extends StatelessWidget {
  const _CalibrationTargetButton({
    required this.index,
    required this.label,
    required this.color,
    required this.selected,
    required this.onPressed,
    super.key,
  });

  final String index;
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: selected ? c.textPrimary : c.textSecondary,
        backgroundColor: selected
            ? (dark ? c.surface3 : c.surface)
            : Colors.transparent,
        elevation: 0,
        minimumSize: const Size(0, 30),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        visualDensity: VisualDensity.compact,
        textStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CsRadius.sm),
        ),
      ).copyWith(
        side: _focusRingSide(
          c,
          selected
              ? _hairline(c)
              : const BorderSide(color: Colors.transparent, width: .5),
        ),
      ),
      child: Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 16,
            height: 16,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color == Colors.white ? Colors.white : c.orangeFill,
              borderRadius: BorderRadius.circular(4),
              border: color == Colors.white
                  ? Border.all(color: c.borderStrong, width: .5)
                  : null,
            ),
            child: Text(
              index,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color == Colors.white ? Colors.black : c.onOrange,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(label),
        ],
      ),
      ),
    );
  }
}

/// ROI 拖拽画布。pan 逻辑迁移自 3700bbc(原样),仅视觉精致化:
/// 边框 `border` → 激活 `orange`,选区 `orange` 18% + 2px + 四角手柄。
class _RoiCanvas extends StatefulWidget {
  const _RoiCanvas({
    required this.enabled,
    required this.previewPath,
    required this.aspectRatio,
    required this.roi,
    required this.secondaryRoi,
    required this.activeColor,
    required this.secondaryColor,
    required this.activeLabel,
    required this.secondaryLabel,
    required this.onRefreshPreview,
    required this.onChanged,
    required this.onEditComplete,
    this.videoController,
    this.useSoftwareVideo = false,
    this.rotation = 0,
    this.userRotation = 0,
  });

  final bool enabled;
  final String? previewPath;
  final VideoController? videoController;
  final bool useSoftwareVideo;
  final double aspectRatio;
  final int rotation;
  final int userRotation;
  final Rect? roi;
  final Rect? secondaryRoi;
  final Color activeColor;
  final Color secondaryColor;
  final String activeLabel;
  final String secondaryLabel;
  final VoidCallback? onRefreshPreview;
  final ValueChanged<Rect> onChanged;
  final VoidCallback onEditComplete;

  @override
  State<_RoiCanvas> createState() => _RoiCanvasState();
}

class _RoiCanvasState extends State<_RoiCanvas> {
  Offset? _start;
  Rect? _initialRect;
  _RoiDragMode? _dragMode;
  double _zoom = 1;
  Alignment _focus = Alignment.center;
  final FocusNode _focusNode = FocusNode(debugLabel: 'roi-canvas');
  bool _changedSinceDrag = false;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _RoiCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeLabel != widget.activeLabel) {
      _zoom = 1;
      _focus = _alignmentFor(widget.roi);
    }
  }

  Alignment _alignmentFor(Rect? roi) {
    final center = roi?.center ?? const Offset(0.5, 0.5);
    return Alignment(center.dx * 2 - 1, center.dy * 2 - 1);
  }

  void _changeZoom(double delta) {
    setState(() {
      _zoom = (_zoom + delta).clamp(1.0, 4.0);
      _focus = _alignmentFor(widget.roi);
    });
  }

  void _resetZoom() {
    setState(() {
      _zoom = 1;
      _focus = Alignment.center;
    });
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (!widget.enabled ||
        !_focusNode.hasFocus ||
        event is! PointerScrollEvent) {
      return;
    }
    final direction = event.scrollDelta.dy.sign;
    if (direction == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (mounted) _changeZoom(-direction * 0.25);
    });
  }

  Offset _toCanvasPoint(Offset point, Size size) {
    if (_zoom == 1) return point;
    final anchor = Offset(
      ((_focus.x + 1) / 2) * size.width,
      ((_focus.y + 1) / 2) * size.height,
    );
    return Offset(
      anchor.dx + (point.dx - anchor.dx) / _zoom,
      anchor.dy + (point.dy - anchor.dy) / _zoom,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // 竖拍源按宽撑满会超出可视区：限高后 AspectRatio 以高度为准缩小宽度，
        // 框的归一化坐标不变，画面仍与检测框对齐。
        final maxHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : 620.0;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: AspectRatio(
              key: const Key('roi-canvas-frame'),
              aspectRatio: widget.aspectRatio,
              child: _buildCanvas(context, c),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCanvas(BuildContext context, AppColors c) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return DecoratedBox(
            decoration: BoxDecoration(
              color: widget.enabled ? c.surface2 : c.surface3,
              borderRadius: BorderRadius.circular(CsRadius.md),
              border: Border.all(
                color: widget.enabled ? c.orange : c.border,
                width: widget.enabled ? 1.5 : 1,
              ),
            ),
            child: Stack(
              children: [
                Focus(
                  focusNode: _focusNode,
                  child: Listener(
                    onPointerSignal: _handlePointerSignal,
                    child: ClipRect(
                      child: Transform.scale(
                        alignment: _focus,
                        scale: _zoom,
                        transformHitTests: false,
                        child: GestureDetector(
                          onTapDown: widget.enabled
                              ? (_) => _focusNode.requestFocus()
                              : null,
                          onPanStart: widget.enabled
                              ? (details) => _beginDrag(
                                  _toCanvasPoint(
                                    details.localPosition,
                                    constraints.biggest,
                                  ),
                                  constraints.biggest,
                                )
                              : null,
                          onPanUpdate:
                              widget.enabled &&
                                  _start != null &&
                                  _dragMode != null
                              ? (details) => _updateDrag(
                                  _toCanvasPoint(
                                    details.localPosition,
                                    constraints.biggest,
                                  ),
                                  constraints.biggest,
                                )
                              : null,
                          onPanEnd: widget.enabled
                              ? (_) {
                                  final changed = _changedSinceDrag;
                                  setState(() {
                                    _start = null;
                                    _initialRect = null;
                                    _dragMode = null;
                                    _changedSinceDrag = false;
                                  });
                                  if (changed) widget.onEditComplete();
                                }
                              : null,
                          child: Stack(
                            children: [
                              if (widget.videoController != null &&
                                  !(videoSurfaceHidden.value && widget.previewPath != null && File(widget.previewPath!).existsSync()))
                                Positioned.fill(
                                  // 框已是视频比例。Windows 软件渲染的纹理比例
                                  // 可能不对、里面带黑边,cover 正好把黑边裁掉,
                                  // 画面才和检测框对齐;带 rotation 的源在
                                  // Windows 上不会自动转正,交给 OrientedVideo。
                                  child: OrientedVideo(
                                    controller: widget.videoController,
                                    rotation: orientedVideoRotationFor(
                                      rotation: widget.rotation,
                                      userRotation: widget.userRotation,
                                      useSoftware: widget.useSoftwareVideo,
                                    ),
                                    fit: BoxFit.cover,
                                  ),
                                )
                              else if (widget.previewPath != null &&
                                  File(widget.previewPath!).existsSync())
                                Positioned.fill(
                                  child: Image.file(
                                    File(widget.previewPath!),
                                    // 引擎抽帧时已按显示方向转正,这里再 fill
                                    // 会把画面拉变形,用 contain 保持等比。
                                    fit: BoxFit.contain,
                                    errorBuilder: (context, error, _) => Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(
                                          Spacing.md,
                                        ),
                                        child: Text(
                                          context.bheText('预览加载失败，请重新生成。'),
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: c.error,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              else if (!widget.enabled)
                                Center(
                                  child: CsEmptyState(
                                    icon: LucideIcons.lock,
                                    title: context.bheText('请先选择视频'),
                                    description: context.bheText(
                                      '选择原视频后即可框选篮筐区域。',
                                    ),
                                  ),
                                )
                              else if (widget.previewPath != null)
                                Center(
                                  child: CsEmptyState(
                                    icon: LucideIcons.circleAlert,
                                    title: context.bheText('画面暂不可用'),
                                    description: context.bheText(
                                      '视频信息已读取，点重新生成画面后即可框选篮筐。',
                                    ),
                                    action: widget.onRefreshPreview == null
                                        ? null
                                        : CsButton(
                                            label: Text(
                                              context.bheText('重新生成画面'),
                                            ),
                                            icon: LucideIcons.refreshCw,
                                            variant: CsButtonVariant.secondary,
                                            size: CsButtonSize.sm,
                                            onPressed: widget.onRefreshPreview,
                                          ),
                                  ),
                                )
                              else
                                Center(
                                  child: CsEmptyState(
                                    icon: LucideIcons.film,
                                    title: context.bheText('正在准备视频预览'),
                                    description: context.bheText(
                                      '预览准备好后即可拖拽框选篮筐区域。',
                                    ),
                                    action: widget.onRefreshPreview == null
                                        ? null
                                        : CsButton(
                                            label: Text(
                                              context.bheText('生成预览'),
                                            ),
                                            icon: LucideIcons.refreshCw,
                                            variant: CsButtonVariant.secondary,
                                            size: CsButtonSize.sm,
                                            onPressed: widget.onRefreshPreview,
                                          ),
                                  ),
                                ),
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _RoiPainter(
                                    roi: widget.secondaryRoi,
                                    color: widget.secondaryColor,
                                    label: widget.secondaryLabel,
                                    viewportScale: _zoom,
                                    active: false,
                                  ),
                                ),
                              ),
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _RoiPainter(
                                    roi: widget.roi,
                                    color: widget.activeColor,
                                    label: widget.activeLabel,
                                    viewportScale: _zoom,
                                    active: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: Spacing.sm,
                  left: Spacing.sm,
                  child: Material(
                    color: const Color(0xE012141A),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(CsRadius.md),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: .12),
                        width: .5,
                      ),
                    ),
                    child: IconTheme.merge(
                      data: const IconThemeData(color: Color(0xFFEEF0F4)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: context.bheText('缩小'),
                              onPressed: _zoom > 1
                                  ? () => _changeZoom(-0.5)
                                  : null,
                              icon: const Icon(Icons.remove_rounded, size: 16),
                              color: const Color(0xFFEEF0F4),
                              disabledColor: Colors.white38,
                              constraints: const BoxConstraints.tightFor(
                                width: 30,
                                height: 30,
                              ),
                              padding: EdgeInsets.zero,
                            ),
                            ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 36),
                              child: Text(
                                '${(_zoom * 100).round()}%',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFFEEF0F4),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: context.bheText('放大'),
                              onPressed: _zoom < 4
                                  ? () => _changeZoom(0.5)
                                  : null,
                              icon: const Icon(Icons.add_rounded, size: 16),
                              color: const Color(0xFFEEF0F4),
                              disabledColor: Colors.white38,
                              constraints: const BoxConstraints.tightFor(
                                width: 30,
                                height: 30,
                              ),
                              padding: EdgeInsets.zero,
                            ),
                            IconButton(
                              tooltip: context.bheText('适应画面'),
                              onPressed: _zoom > 1 ? _resetZoom : null,
                              icon: const Icon(
                                Icons.fit_screen_outlined,
                                size: 15,
                              ),
                              color: const Color(0xFFEEF0F4),
                              disabledColor: Colors.white38,
                              constraints: const BoxConstraints.tightFor(
                                width: 30,
                                height: 30,
                              ),
                              padding: EdgeInsets.zero,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
    );
  }

  /// 像素坐标 → 归一化 [0,1]。迁移自 3700bbc(逻辑层不动)。
  Rect _normalizedRect(Offset start, Offset end, Size size) {
    final left =
        (start.dx < end.dx ? start.dx : end.dx).clamp(0.0, size.width) /
        size.width;
    final top =
        (start.dy < end.dy ? start.dy : end.dy).clamp(0.0, size.height) /
        size.height;
    final right =
        (start.dx > end.dx ? start.dx : end.dx).clamp(0.0, size.width) /
        size.width;
    final bottom =
        (start.dy > end.dy ? start.dy : end.dy).clamp(0.0, size.height) /
        size.height;
    return Rect.fromLTRB(left, top, right, bottom);
  }

  void _beginDrag(Offset point, Size size) {
    final current = widget.roi;
    _RoiDragMode mode = _RoiDragMode.create;
    if (current != null) {
      final rect = Rect.fromLTRB(
        current.left * size.width,
        current.top * size.height,
        current.right * size.width,
        current.bottom * size.height,
      );
      const handleRadius = 14.0;
      if ((point - rect.topLeft).distance <= handleRadius) {
        mode = _RoiDragMode.topLeft;
      } else if ((point - rect.topRight).distance <= handleRadius) {
        mode = _RoiDragMode.topRight;
      } else if ((point - rect.bottomLeft).distance <= handleRadius) {
        mode = _RoiDragMode.bottomLeft;
      } else if ((point - rect.bottomRight).distance <= handleRadius) {
        mode = _RoiDragMode.bottomRight;
      } else if (rect.contains(point)) {
        mode = _RoiDragMode.move;
      }
    }
    setState(() {
      _start = point;
      _initialRect = current;
      _dragMode = mode;
      _changedSinceDrag = false;
    });
  }

  void _updateDrag(Offset point, Size size) {
    final start = _start;
    final mode = _dragMode;
    if (start == null || mode == null) return;
    final base = _initialRect;
    _changedSinceDrag = true;
    if (mode == _RoiDragMode.create || base == null) {
      widget.onChanged(_normalizedRect(start, point, size));
      return;
    }
    final normalized = Offset(
      (point.dx / size.width).clamp(0.0, 1.0),
      (point.dy / size.height).clamp(0.0, 1.0),
    );
    const minimum = 0.03;
    if (mode == _RoiDragMode.move) {
      final dx = (point.dx - start.dx) / size.width;
      final dy = (point.dy - start.dy) / size.height;
      final left = (base.left + dx).clamp(0.0, 1.0 - base.width);
      final top = (base.top + dy).clamp(0.0, 1.0 - base.height);
      widget.onChanged(Rect.fromLTWH(left, top, base.width, base.height));
      return;
    }
    var left = base.left;
    var top = base.top;
    var right = base.right;
    var bottom = base.bottom;
    switch (mode) {
      case _RoiDragMode.topLeft:
        left = normalized.dx.clamp(0.0, right - minimum);
        top = normalized.dy.clamp(0.0, bottom - minimum);
        break;
      case _RoiDragMode.topRight:
        right = normalized.dx.clamp(left + minimum, 1.0);
        top = normalized.dy.clamp(0.0, bottom - minimum);
        break;
      case _RoiDragMode.bottomLeft:
        left = normalized.dx.clamp(0.0, right - minimum);
        bottom = normalized.dy.clamp(top + minimum, 1.0);
        break;
      case _RoiDragMode.bottomRight:
        right = normalized.dx.clamp(left + minimum, 1.0);
        bottom = normalized.dy.clamp(top + minimum, 1.0);
        break;
      case _RoiDragMode.create:
      case _RoiDragMode.move:
        break;
    }
    widget.onChanged(Rect.fromLTRB(left, top, right, bottom));
  }
}

enum _RoiDragMode { create, move, topLeft, topRight, bottomLeft, bottomRight }

/// ROI 选区绘制：正在编辑的区域实色描边 + 四角手柄；另一个区域淡显、无手柄。
class _RoiPainter extends CustomPainter {
  const _RoiPainter({
    required this.roi,
    required this.color,
    required this.label,
    required this.viewportScale,
    required this.active,
  });

  final Rect? roi;
  final Color color;
  final String label;
  final double viewportScale;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final value = roi;
    if (value == null) return;
    final rect = Rect.fromLTRB(
      value.left * size.width,
      value.top * size.height,
      value.right * size.width,
      value.bottom * size.height,
    );
    final inverseScale = 1 / viewportScale;
    final stroke = active ? color : color.withValues(alpha: .55);
    canvas.drawRect(
      rect,
      Paint()..color = color.withValues(alpha: active ? .18 : .06),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..color = stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = (active ? 2 : 1) * inverseScale,
    );
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: (color == Colors.white ? Colors.black : Colors.white)
              .withValues(alpha: active ? 1 : .8),
          fontSize: 11 * inverseScale,
          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final padding = 4 * inverseScale;
    final labelWidth = textPainter.width + padding * 2;
    final labelHeight = textPainter.height + padding;
    final preferredTop = rect.top - labelHeight - padding;
    final labelRect = Rect.fromLTWH(
      rect.left.clamp(0.0, size.width - labelWidth),
      preferredTop >= 0
          ? preferredTop
          : (rect.bottom + padding).clamp(0.0, size.height - labelHeight),
      labelWidth,
      labelHeight,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(labelRect, const Radius.circular(3)),
      Paint()..color = active ? color : color.withValues(alpha: .6),
    );
    textPainter.paint(canvas, labelRect.topLeft + Offset(padding, padding / 2));
    if (!active) return;
    // 只有正在编辑的区域显示四角手柄。
    final handle = 8 * inverseScale;
    final fill = Paint()..color = color;
    final outline = Paint()
      ..color = Colors.black.withValues(alpha: .45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = inverseScale;
    for (final corner in [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ]) {
      final box = Rect.fromCenter(center: corner, width: handle, height: handle);
      canvas.drawRect(box, fill);
      canvas.drawRect(box, outline);
    }
  }

  @override
  bool shouldRepaint(covariant _RoiPainter oldDelegate) =>
      oldDelegate.roi != roi ||
      oldDelegate.color != color ||
      oldDelegate.label != label ||
      oldDelegate.viewportScale != viewportScale ||
      oldDelegate.active != active;
}

/// 一个项目里多段视频的列表：逐段确认篮筐、调整顺序、看排队分析进度。
class _VideoSegmentList extends StatelessWidget {
  const _VideoSegmentList({
    required this.state,
    required this.busy,
    required this.beforeSeconds,
    required this.afterSeconds,
    required this.onBeforeChanged,
    required this.onAfterChanged,
    required this.onAddVideos,
    required this.onEdit,
    required this.onRelink,
    required this.onMove,
    required this.onRemoveFromQueue,
    required this.onPauseQueue,
    required this.onResumeQueue,
  });

  final ProjectState state;
  final bool busy;
  final int beforeSeconds;
  final int afterSeconds;
  final ValueChanged<int> onBeforeChanged;
  final ValueChanged<int> onAfterChanged;
  final VoidCallback? onAddVideos;
  final ValueChanged<String> onEdit;
  final ValueChanged<String>? onRelink;
  final void Function(String videoId, int offset) onMove;
  final ValueChanged<String> onRemoveFromQueue;
  final VoidCallback onPauseQueue;
  final VoidCallback onResumeQueue;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final videos = state.videos;
    final totalMs = videos.fold<int>(
      0,
      (sum, video) => sum + ((video['duration_ms'] as num?)?.toInt() ?? 0),
    );
    final queueActive = state.analysisQueue.isNotEmpty;
    final reorderLocked = busy || state.analysisRunning;
    // 分析或导出进行中，配置步骤的「下一步/返回」都不可用，先不让进入某一段的配置。
    final configLocked =
        state.analysisRunning ||
        state.analysisQueueSettling ||
        state.exportRunning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InfoPanel(
          title:
              '${context.bheText('这场比赛的视频')} · ${videos.length} · ${_formatDuration(totalMs)}',
          icon: LucideIcons.listVideo,
          subtitle: context.bheText(
            '设好篮筐的段会按顺序分析，先完的可以直接去审核。',
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, video) in videos.indexed) ...[
                if (index > 0)
                  Divider(height: 1, thickness: .5, color: c.border),
                _VideoSegmentRow(
                  key: ValueKey('video-segment-${video['id']}'),
                  segment: index + 1,
                  video: video,
                  state: state,
                  active: video['id'] == state.video?['id'],
                  onEdit: busy || configLocked
                      ? null
                      : () => onEdit(video['id'].toString()),
                  onRelink:
                      (video['source_exists'] == false) && !busy && !configLocked
                      ? onRelink
                      : null,
                  onMoveUp: reorderLocked || index == 0
                      ? null
                      : () => onMove(video['id'].toString(), -1),
                  onMoveDown: reorderLocked || index == videos.length - 1
                      ? null
                      : () => onMove(video['id'].toString(), 1),
                  onRemoveFromQueue: () =>
                      onRemoveFromQueue(video['id'].toString()),
                ),
              ],
              _QueueReadinessNote(
                state: state,
                onEdit: busy ? null : onEdit,
                onRelink: busy ? null : onRelink,
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: CsButton(
                  label: Text(context.bheText('添加视频')),
                  icon: LucideIcons.plus,
                  variant: CsButtonVariant.secondary,
                  onPressed: onAddVideos,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.md),
        _InfoPanel(
          title: context.bheText('分析设置'),
          icon: LucideIcons.slidersHorizontal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ClipWindowSelector(
                beforeSeconds: beforeSeconds,
                afterSeconds: afterSeconds,
                onBeforeChanged: onBeforeChanged,
                onAfterChanged: onAfterChanged,
              ),
              if (queueActive) ...[
                const SizedBox(height: Spacing.md),
                Row(
                  children: [
                    Icon(
                      state.queuePaused
                          ? LucideIcons.pauseCircle
                          : LucideIcons.loader,
                      size: 16,
                      color: state.queuePaused ? c.warning : c.orange,
                    ),
                    const SizedBox(width: Spacing.sm),
                    Expanded(
                      child: Text(
                        state.queuePaused
                            ? '${context.bheText('队列已暂停')} · ${context.bheText('还有')} ${state.analysisQueue.length} ${context.bheText('段待分析')}'
                            : '${context.bheText('正在排队分析')} · ${context.bheText('还有')} ${state.analysisQueue.length} ${context.bheText('段待分析')}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                    if (state.exportQueued)
                      Padding(
                        padding: const EdgeInsets.only(right: Spacing.sm),
                        child: Text(
                          context.bheText('导出排在这段之后'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 12,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                    CsButton(
                      label: Text(
                        context.bheText(state.queuePaused ? '继续排队' : '暂停队列'),
                      ),
                      icon: state.queuePaused
                          ? LucideIcons.play
                          : LucideIcons.pause,
                      variant: CsButtonVariant.secondary,
                      onPressed: busy
                          ? null
                          : state.queuePaused
                          ? onResumeQueue
                          : onPauseQueue,
                    ),
                  ],
                ),
                if (!state.queuePaused)
                  Padding(
                    padding: const EdgeInsets.only(top: Spacing.xs),
                    child: Text(
                      context.bheText('暂停后，正在分析的这段会继续完成，之后不再开始新的一段。'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w400,
                        color: c.textTertiary,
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
}

/// 「分析全部」不会排上的段：说清是哪几段、为什么，并给出处理第一段的入口。
class _QueueReadinessNote extends StatelessWidget {
  const _QueueReadinessNote({
    required this.state,
    required this.onEdit,
    required this.onRelink,
  });

  final ProjectState state;
  final ValueChanged<String>? onEdit;
  final ValueChanged<String>? onRelink;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final needsHoop = <(int, String)>[];
    final missing = <(int, String)>[];
    (int, String, bool)? first;
    var ready = 0;
    for (final (index, video) in state.videos.indexed) {
      final entry = (index + 1, video['id'].toString());
      final status = segmentQueueStatus(video);
      if (status == SegmentQueueStatus.ready) ready++;
      if (status == SegmentQueueStatus.completed ||
          status == SegmentQueueStatus.ready) {
        continue;
      }
      // 同一段既缺原视频又待确认篮筐时两条原因都列出，入口先去重新定位。
      final sourceMissing = video['source_exists'] == false;
      if (sourceMissing) missing.add(entry);
      if (needsHoopConfirmation(video)) needsHoop.add(entry);
      first ??= (entry.$1, entry.$2, sourceMissing);
    }
    final queueActive =
        state.analysisQueue.isNotEmpty || state.analysisQueueSettling;
    final heldBack = needsHoop.isNotEmpty || missing.isNotEmpty;
    if (!heldBack && (ready > 0 || queueActive)) return const SizedBox.shrink();

    final separator = l10n?.importSegmentSeparator ?? '、';
    String numbers(List<(int, String)> items) =>
        items.map((item) => item.$1).join(separator);
    final title = queueActive
        ? null
        : ready > 0
        ? l10n?.importQueueReadyCount(ready) ?? '$ready 段已就绪'
        : heldBack
        ? l10n?.importQueueNoneReady ?? '暂时没有可分析的段'
        : l10n?.importQueueAllCompleted ?? '所有视频段都已分析完成';
    final reasons = [
      if (needsHoop.isNotEmpty)
        l10n?.importQueueNeedsHoop(needsHoop.length, numbers(needsHoop)) ??
            '第 ${numbers(needsHoop)} 段待确认篮筐，本次暂不分析',
      if (missing.isNotEmpty)
        l10n?.importQueueSourceMissing(missing.length, numbers(missing)) ??
            '第 ${numbers(missing)} 段原视频找不到，本次暂不分析',
    ];
    final firstSegment = first?.$1 ?? 0;
    final relinkFirst = first?.$3 ?? false;
    // 分析或导出进行中，进入配置后「下一步/返回」都不可用；只说明什么时候能处理。
    final String? waitHint = first == null
        ? null
        : state.analysisRunning || state.analysisQueueSettling
        ? relinkFirst
              ? l10n?.importQueueRelinkAfterAnalysis(firstSegment) ??
                    '本轮分析结束后可重新定位第 $firstSegment 段'
              : l10n?.importQueueConfirmAfterAnalysis(firstSegment) ??
                    '本轮分析结束后可确认第 $firstSegment 段'
        : state.exportRunning
        ? relinkFirst
              ? l10n?.importQueueRelinkAfterExport(firstSegment) ??
                    '导出结束后可重新定位第 $firstSegment 段'
              : l10n?.importQueueConfirmAfterExport(firstSegment) ??
                    '导出结束后可确认第 $firstSegment 段'
        : null;
    final (String, VoidCallback?)? action = first == null || waitHint != null
        ? null
        : relinkFirst
        ? (
            l10n?.importQueueRelink(firstSegment) ?? '重新定位第 $firstSegment 段',
            onRelink == null ? null : () => onRelink!(first!.$2),
          )
        : (
            l10n?.importQueueConfirmHoop(firstSegment) ??
                '确认第 $firstSegment 段篮筐',
            onEdit == null ? null : () => onEdit!(first!.$2),
          );
    final textStyle = theme.textTheme.bodySmall?.copyWith(
      fontSize: 12,
      height: 1.45,
      color: c.textSecondary,
    );
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.sm),
      child: Container(
        key: const Key('import-queue-readiness'),
        decoration: BoxDecoration(
          color: _fill(context),
          borderRadius: BorderRadius.circular(CsRadius.md),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                heldBack ? LucideIcons.circleAlert : LucideIcons.circleCheck,
                size: 15,
                color: heldBack ? c.warning : c.success,
              ),
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Text(
                      title,
                      style: textStyle?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  for (final reason in reasons) Text(reason, style: textStyle),
                  if (waitHint != null)
                    Text(
                      waitHint,
                      key: const Key('import-queue-readiness-wait'),
                      style: textStyle?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: c.textPrimary,
                      ),
                    ),
                ],
              ),
            ),
            if (action != null) ...[
              const SizedBox(width: Spacing.sm),
              OutlinedButton(
                key: const Key('import-queue-readiness-action'),
                onPressed: action.$2,
                style: _compactButtonStyle(context, strong: true),
                child: Text(action.$1),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VideoSegmentRow extends StatelessWidget {
  const _VideoSegmentRow({
    required this.segment,
    required this.video,
    required this.state,
    required this.active,
    required this.onEdit,
    required this.onRelink,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemoveFromQueue,
    super.key,
  });

  final int segment;
  final JsonMap video;
  final ProjectState state;
  final bool active;
  final VoidCallback? onEdit;
  final ValueChanged<String>? onRelink;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onRemoveFromQueue;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final id = video['id']?.toString();
    final name = (video['source_path']?.toString() ?? '')
        .split(RegExp(r'[/\\]'))
        .last;
    final roi = (video['roi'] as Map?)?.cast<String, dynamic>();
    final roiSource = (roi?['calibration'] as Map?)?['source']?.toString();
    final needsConfirmation = needsHoopConfirmation(video);
    final (roiLabel, roiColor) = roi == null
        ? ('需要设置篮筐', c.warning)
        : switch (roiSource) {
            'suggested' => ('请确认自动识别的篮筐', c.warning),
            'reused' => ('沿用上一段的篮筐', c.success),
            'auto' => ('自动识别篮筐', c.success),
            _ => ('篮筐已设置', c.success),
          };
    final job = (video['analysis_job'] as Map?)?.cast<String, dynamic>();
    final liveJob = state.job?['video_id'] == id ? state.job : job;
    final jobState = liveJob?['state']?.toString();
    final prepareSkipped = (state.analysisPrepare?['checkpoint'] as Map?)?['skipped'];
    Map? skippedEntry;
    if (prepareSkipped is List) {
      for (final entry in prepareSkipped) {
        if (entry is Map && entry['video_id']?.toString() == id) {
          skippedEntry = entry;
        }
      }
    }
    final skippedMessage = skippedEntry?['message']?.toString();
    final queueIndex = state.analysisQueue.indexOf(id ?? '');
    final running =
        state.analysisRunning && state.job?['video_id'] == id;
    final progress = ((liveJob?['progress'] as num?)?.toDouble() ?? 0)
        .clamp(0.0, 1.0);
    final candidateCount = (video['candidate_count'] as num?)?.toInt() ?? 0;
    final String analysisLabel;
    final Color analysisColor;
    if (running) {
      analysisLabel = '${context.bheText('分析中')} ${(progress * 100).round()}%';
      analysisColor = c.orange;
    } else if (queueIndex >= 0) {
      analysisLabel = context.bheText('排队中');
      analysisColor = c.textSecondary;
    } else if (jobState == 'completed') {
      analysisLabel =
          '${context.bheText('已完成')} · $candidateCount ${context.bheText('个片段')}';
      analysisColor = c.success;
    } else if (skippedMessage != null) {
      analysisLabel = context.bheText(skippedMessage);
      analysisColor = c.warning;
    } else if (jobState == 'failed') {
      analysisLabel = context.bheText('分析失败');
      analysisColor = c.error;
    } else if (jobState == 'cancelled') {
      analysisLabel = context.bheText('已取消');
      analysisColor = c.textSecondary;
    } else {
      analysisLabel = context.bheText('未分析');
      analysisColor = c.textTertiary;
    }
    final missing = video['source_exists'] == false;
    final meta = theme.textTheme.labelSmall?.copyWith(
      fontSize: 11.5,
      fontWeight: FontWeight.w400,
    );
    return Container(
      decoration: BoxDecoration(
        color: active ? _fill(context) : Colors.transparent,
        borderRadius: BorderRadius.circular(CsRadius.md),
      ),
      padding: const EdgeInsets.symmetric(horizontal: Spacing.sm, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _fill(context, strong: true),
              borderRadius: BorderRadius.circular(CsRadius.sm),
            ),
            child: Text(
              '$segment',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: c.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: 13.5,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 14,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      _formatDuration(
                        (video['duration_ms'] as num?)?.toInt() ?? 0,
                      ),
                      style: meta?.copyWith(
                        color: c.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (missing)
                      Text(
                        context.bheText('原视频已移动'),
                        style: meta?.copyWith(color: c.error),
                      ),
                    if (onRelink != null)
                      TextButton.icon(
                        key: ValueKey('video-segment-relink-$id'),
                        onPressed: () => onRelink!(video['id'].toString()),
                        icon: const Icon(Icons.link_rounded, size: 14),
                        label: Text(context.bheText('重新定位')),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 28),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(CsRadius.md),
                          ),
                        ).copyWith(side: _focusRingSide(c, null)),
                      ),
                    Text(
                      context.bheText(roiLabel),
                      style: meta?.copyWith(color: roiColor),
                    ),
                    Text(
                      analysisLabel,
                      style: meta?.copyWith(
                        color: analysisColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                if (jobState == 'failed' &&
                    !running &&
                    skippedMessage == null &&
                    liveJob?['error_message'] != null)
                  Text(
                    context.bheText(liveJob!['error_message'].toString()),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: meta?.copyWith(color: c.textSecondary),
                  ),
                if (running) ...[
                  const SizedBox(height: 6),
                  CsProgressTrack(value: progress.toDouble()),
                ],
              ],
            ),
          ),
          const SizedBox(width: Spacing.sm),
          if (queueIndex >= 0 && !running)
            IconButton(
              tooltip: context.bheText('移出队列'),
              onPressed: onRemoveFromQueue,
              icon: const Icon(LucideIcons.x, size: 15),
              color: c.textSecondary,
              visualDensity: VisualDensity.compact,
            ),
          IconButton(
            tooltip: context.bheText('上移'),
            onPressed: onMoveUp,
            icon: const Icon(LucideIcons.arrowUp, size: 15),
            color: c.textSecondary,
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            tooltip: context.bheText('下移'),
            onPressed: onMoveDown,
            icon: const Icon(LucideIcons.arrowDown, size: 15),
            color: c.textSecondary,
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: Spacing.xs),
          CsButton(
            key: ValueKey('video-segment-edit-$id'),
            label: Text(
              context.bheText(
                roi == null ? '设置篮筐' : needsConfirmation ? '确认篮筐' : '调整',
              ),
            ),
            icon: needsConfirmation ? LucideIcons.target : LucideIcons.pencil,
            variant: needsConfirmation
                ? CsButtonVariant.primary
                : CsButtonVariant.secondary,
            size: CsButtonSize.sm,
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }
}

// 导入页本地的表面与交互样式（#121 精修稿：发丝线、表面层次、焦点环、按下反馈），
// 只用于导入页，不改共享组件和全局主题。

BorderSide _hairline(AppColors c) => BorderSide(color: c.borderStrong, width: .5);

BorderSide _softHairline(AppColors c) => BorderSide(color: c.border, width: .5);

Color _fill(BuildContext context, {bool strong = false}) =>
    Theme.of(context).brightness == Brightness.dark
    ? Colors.white.withValues(alpha: strong ? .09 : .055)
    : const Color(0xFF141820).withValues(alpha: strong ? .07 : .04);

const _softShadow = [
  BoxShadow(color: Color(0x0F141820), blurRadius: 2, offset: Offset(0, 1)),
];

WidgetStateProperty<BorderSide?> _focusRingSide(AppColors c, BorderSide? side) =>
    WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(color: c.orangeFill, width: 2)
          : side,
    );

ButtonStyle _compactButtonStyle(BuildContext context, {bool strong = false}) {
  final c = AppColors.of(context);
  final dark = Theme.of(context).brightness == Brightness.dark;
  return OutlinedButton.styleFrom(
    foregroundColor: strong ? c.textPrimary : c.textSecondary,
    backgroundColor: dark ? _fill(context) : c.surface,
    minimumSize: const Size(0, 28),
    padding: const EdgeInsets.symmetric(horizontal: 10),
    visualDensity: VisualDensity.compact,
    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CsRadius.md),
    ),
  ).copyWith(side: _focusRingSide(c, _hairline(c)));
}

ButtonStyle _compactTextButtonStyle(BuildContext context) {
  final c = AppColors.of(context);
  return TextButton.styleFrom(
    minimumSize: const Size(0, 28),
    padding: const EdgeInsets.symmetric(horizontal: 10),
    visualDensity: VisualDensity.compact,
    textStyle:
        Theme.of(context).textTheme.labelMedium?.copyWith(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
        ) ??
        const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CsRadius.md),
    ),
  ).copyWith(side: _focusRingSide(c, null));
}

/// 实色卡片：12 圆角、0.5 发丝边，浅色主题加一层很轻的阴影。
class _ImportCard extends StatelessWidget {
  const _ImportCard({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
    this.transparent = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool transparent;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final light = Theme.of(context).brightness == Brightness.light;
    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: transparent ? Colors.transparent : c.surface,
          borderRadius: BorderRadius.circular(CsRadius.lg),
          border: Border.fromBorderSide(_hairline(c)),
          boxShadow: light && !transparent ? _softShadow : null,
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// 可点的选项块：键盘聚焦时 2 px 橙色焦点环，按下时缩到 98%；减少动态效果时不缩放。
class _ImportTile extends StatefulWidget {
  const _ImportTile({
    required this.child,
    required this.onTap,
    required this.color,
    required this.side,
    this.hoverColor,
    this.radius = 10,
    this.shadows,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final Color? hoverColor;
  final BorderSide side;
  final double radius;
  final List<BoxShadow>? shadows;

  @override
  State<_ImportTile> createState() => _ImportTileState();
}

class _ImportTileState extends State<_ImportTile> {
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(widget.radius);
    return AnimatedScale(
      scale: _pressed && !reduceMotion ? .98 : 1,
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 80),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: widget.shadows,
        ),
        child: Material(
          color: widget.color,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: _focused
                ? BorderSide(color: c.orangeFill, width: 2)
                : widget.side,
          ),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: radius,
            hoverColor: widget.hoverColor,
            onFocusChange: (focused) => setState(
              () => _focused =
                  focused &&
                  FocusManager.instance.highlightMode ==
                      FocusHighlightMode.traditional,
            ),
            onHighlightChanged: (pressed) =>
                setState(() => _pressed = pressed),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

TextStyle? _sectionTitleStyle(BuildContext context) =>
    Theme.of(context).textTheme.titleMedium?.copyWith(
      fontSize: 15,
      height: 1.3,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.1,
    );
