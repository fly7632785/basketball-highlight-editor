import '../features/review/tier_selection.dart';
// lib/providers/project_state.dart
import '../core/app_diagnostics.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:bhe_core/bhe_core.dart';
import 'package:flutter/widgets.dart' show Rect;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/engine_session.dart';
import '../core/engine_client.dart';
import '../core/project_session.dart';
import '../core/roi_geometry.dart';
import '../core/video_orientation.dart';
import '../core/video_segments.dart';
import '../core/work_directory.dart';
import 'notice_provider.dart';
import 'session_provider.dart';
import 'sidebar_provider.dart';
import '../core/app_log.dart';
import '../core/draft_flush_registry.dart';

export '../core/work_directory.dart' show recentProjectRootsPrefsKey;
export '../core/engine_session.dart' show AnalysisPrepareOptions;

/// 项目显示名的长度上限。只约束数据库里的 name，不影响磁盘目录名。
const projectNameMaxLength = 60;

({String title, String? description}) userFacingNotice(Object error) {
  final raw = error.toString();
  if (raw.startsWith('WORK_DIRECTORY_UNAVAILABLE:')) {
    return (title: workDirectoryUnavailable, description: null);
  }
  for (final prefix in const [
    'PROJECT_HAS_NESTED_PROJECTS: ',
    'PROJECT_PATH_REDIRECTED: ',
  ]) {
    if (raw.startsWith(prefix)) {
      return (title: raw.substring(prefix.length), description: null);
    }
  }
  if (raw.contains('ROI_COORDINATES_INVALID')) {
    return (title: '检测区域无法保存', description: '请从左上向右下拖出一个有效矩形，再松开鼠标。');
  }
  if (raw.contains('ROI_OUT_OF_BOUNDS')) {
    return (title: '检测区域超出画面', description: '请把四个手柄拖回预览画面内。');
  }
  if (raw.contains('ROI_TOO_SMALL')) {
    return (title: '投篮分析区太小', description: '请扩大橙色区域，覆盖篮筐、篮网和球落下的位置。');
  }
  if (raw.contains('ENGINE_TIMEOUT')) {
    return (title: '处理时间较长', description: '请稍候查看任务状态，原始视频不会被修改。');
  }
  final missing = RegExp(r'FILE_NOT_FOUND: (.+)$').firstMatch(raw);
  if (missing != null) {
    return (
      title: '找不到文件或文件夹：${missing.group(1)}',
      description: '视频或项目文件夹可能被移动、改名或删除。请确认它还在原来的位置，必要时到导入页重新定位视频。',
    );
  }
  final denied = RegExp(r'FILE_ACCESS_DENIED: (.+)$').firstMatch(raw);
  if (denied != null) {
    return (
      title: '没有权限访问：${denied.group(1)}',
      description: '请确认文件没有被其它程序占用，或者换一个有读写权限的文件夹。',
    );
  }
  if (raw.contains('DISK_FULL') || raw.startsWith('DISK_SPACE_LOW:')) {
    return (title: '磁盘空间不足', description: '请清理磁盘空间后再试。');
  }
  return (title: raw, description: null);
}

/// 单进程内共享的 ProjectSession。封装 EngineSession(engineClientProvider)。
final Provider<ProjectSession> projectSessionProvider =
    Provider<ProjectSession>((ref) {
      return ProjectSession(EngineSession(ref.read(engineClientProvider)));
    });

/// 不可变项目会话状态。字段映射 app.dart:_BasketballHighlightAppState 的
/// 可观察字段(_themeMode/_section/_engineReady/_error 不在此处):
/// - _video/_videoPath/_reviewVideoPath/_previewPath
/// - _suggestedRoi/_roiSource/_roiConfidence/_roiSuggestionError
/// - _job/_exportJob/_statistics/_candidates/_recentProjects/_exportHistory
/// - _busy/_recentProjectsLoading/_recentProjectsError/_knownProjectsRoot
class ProjectState {
  const ProjectState({
    this.video,
    this.videoPath,
    this.reviewVideoPath,
    this.previewPath,
    this.previewTimeMs = 1000,
    this.analysisResultRevision = 0,
    this.reviewSessionRevision = 0,
    this.previewRefreshing = false,
    this.suggestedRoi,
    this.netRoi,
    this.hoopBbox,
    this.roiSource,
    this.roiConfidence,
    this.roiSuggestionError,
    this.roiDetecting = false,
    this.job,
    this.analysisPrepare,
    this.exportJob,
    this.statistics,
    this.candidates = const <JsonMap>[],
    this.players = const <JsonMap>[],
    this.recentProjects = const <JsonMap>[],
    this.exportHistory = const <JsonMap>[],
    this.hydrating = false,
    this.hydrateError,
    this.busy = false,
    this.busyMessage,
    this.recentLoading = false,
    this.recentError,
    this.knownProjectsRoot,
    this.workflowDraft,
    this.analysisMode = 'standard',
    this.videos = const <JsonMap>[],
    this.analysisQueue = const <String>[],
    this.queueBeforeSeconds = 3,
    this.queueAfterSeconds = 1,
    this.queuePaused = false,
    this.analysisQueueSettling = false,
    this.queueFinishedCount = 0,
    this.lastQueueAllCompleted = false,
    this.exportQueued = false,
    this.exportStartUnconfirmed = false,
  });

  final JsonMap? video;
  final String? videoPath;
  final String? reviewVideoPath;
  final String? previewPath;
  final int previewTimeMs;
  final bool previewRefreshing;
  final Rect? suggestedRoi;
  final Rect? netRoi;
  final Rect? hoopBbox;
  final String? roiSource;
  final double? roiConfidence;
  final String? roiSuggestionError;
  final bool roiDetecting;
  final int analysisResultRevision;
  /// Successful open/create/reset identity, including reopening the same project.
  final int reviewSessionRevision;
  final JsonMap? job;
  final JsonMap? analysisPrepare;
  final JsonMap? exportJob;
  final JsonMap? statistics;
  final List<JsonMap> candidates;
  final List<JsonMap> players;
  final List<JsonMap> recentProjects;
  final List<JsonMap> exportHistory;
  final bool hydrating;
  final String? hydrateError;
  final bool busy;
  final String? busyMessage;
  final bool recentLoading;
  final String? recentError;
  final String? knownProjectsRoot;
  final JsonMap? workflowDraft;
  final String analysisMode;

  /// 项目里按顺序排列的视频段；`video` 是当前正在操作的那一段。
  final List<JsonMap> videos;

  /// 等待依次分析的视频 id，第一个是正在分析或下一个要分析的。
  final List<String> analysisQueue;
  final double queueBeforeSeconds;
  final double queueAfterSeconds;
  final bool queuePaused;

  /// 队列里一段刚结束、下一段还没开始：读候选、刷新列表、推进队列都还在进行，
  /// 这段时间不能进入配置或重新排队。
  final bool analysisQueueSettling;

  /// 多段分析队列整体跑完的次数（只增不减），界面据此在分析全部结束后跳到审核页。
  final int queueFinishedCount;

  /// 最近一次队列跑完时，本次排队的每一段是否都分析成功（有失败/取消则为 false）。
  final bool lastQueueAllCompleted;

  /// 队列分析时点了导出：等当前这段分析完先导出，再继续排队。
  final bool exportQueued;
  final bool exportStartUnconfirmed;

  bool get multiVideo => videos.length > 1;

  bool get preparationActive =>
      const {'queued', 'running'}.contains(analysisPrepare?['state']);

  /// 视频在项目里的段号，从 1 开始；单段项目返回 null。
  int? segmentOf(String? videoId) {
    if (!multiVideo) return null;
    final index = videos.indexWhere((video) => video['id'] == videoId);
    return index < 0 ? null : index + 1;
  }

  /// 指定视频是否已有分析候选（无论当前列表是否加载完该视频候选）。
  bool hasCandidatesForVideo(String? videoId) {
    if (videoId == null || videoId.isEmpty) return false;
    if (candidates.any((item) => item['video_id']?.toString() == videoId)) {
      return true;
    }
    for (final item in videos) {
      if (item['id']?.toString() == videoId &&
          ((item['candidate_count'] as num?)?.toInt() ?? 0) > 0) {
        return true;
      }
    }
    return false;
  }

  bool get exportRunning {
    final jobState = exportJob?['state']?.toString();
    final recoveryState = exportJob?['recovery_state']?.toString();
    return (jobState == 'queued' || jobState == 'running') &&
        (recoveryState == null || recoveryState == 'worker_attached');
  }

  bool get analysisRunning {
    final jobState = job?['state']?.toString();
    final recoveryState = job?['recovery_state']?.toString();
    return (jobState == 'queued' || jobState == 'running') &&
        (recoveryState == null || recoveryState == 'worker_attached');
  }

  /// 可空字段使用 sentinel 区分"未传入"与"显式置 null"。
  /// 非空集合/布尔字段使用普通可选参数(默认保留旧值)。
  ProjectState copyWith({
    Object? video = _unset,
    Object? videoPath = _unset,
    Object? reviewVideoPath = _unset,
    Object? previewPath = _unset,
    int? previewTimeMs,
    int? analysisResultRevision,
    int? reviewSessionRevision,
    bool? previewRefreshing,
    Object? suggestedRoi = _unset,
    Object? netRoi = _unset,
    Object? hoopBbox = _unset,
    Object? roiSource = _unset,
    Object? roiConfidence = _unset,
    Object? roiSuggestionError = _unset,
    bool? roiDetecting,
    Object? job = _unset,
    Object? analysisPrepare = _unset,
    Object? exportJob = _unset,
    Object? statistics = _unset,
    Object? recentError = _unset,
    Object? knownProjectsRoot = _unset,
    Object? workflowDraft = _unset,
    Object? analysisMode = _unset,
    List<JsonMap>? videos,
    List<String>? analysisQueue,
    double? queueBeforeSeconds,
    double? queueAfterSeconds,
    bool? queuePaused,
    bool? analysisQueueSettling,
    int? queueFinishedCount,
    bool? lastQueueAllCompleted,
    bool? exportQueued,
    bool? exportStartUnconfirmed,
    List<JsonMap>? candidates,
    List<JsonMap>? players,
    List<JsonMap>? recentProjects,
    List<JsonMap>? exportHistory,
    bool? hydrating,
    Object? hydrateError = _unset,
    bool? busy,
    Object? busyMessage = _unset,
    bool? recentLoading,
  }) {
    return ProjectState(
      analysisPrepare: identical(analysisPrepare, _unset)
          ? this.analysisPrepare
          : analysisPrepare as JsonMap?,
      video: identical(video, _unset) ? this.video : video as JsonMap?,
      videoPath: identical(videoPath, _unset)
          ? this.videoPath
          : videoPath as String?,
      reviewVideoPath: identical(reviewVideoPath, _unset)
          ? this.reviewVideoPath
          : reviewVideoPath as String?,
      previewPath: identical(previewPath, _unset)
          ? this.previewPath
          : previewPath as String?,
      previewTimeMs: previewTimeMs ?? this.previewTimeMs,
      analysisResultRevision: analysisResultRevision ?? this.analysisResultRevision,
      reviewSessionRevision: reviewSessionRevision ?? this.reviewSessionRevision,
      previewRefreshing: previewRefreshing ?? this.previewRefreshing,
      suggestedRoi: identical(suggestedRoi, _unset)
          ? this.suggestedRoi
          : suggestedRoi as Rect?,
      netRoi: identical(netRoi, _unset) ? this.netRoi : netRoi as Rect?,
      hoopBbox: identical(hoopBbox, _unset) ? this.hoopBbox : hoopBbox as Rect?,
      roiSource: identical(roiSource, _unset)
          ? this.roiSource
          : roiSource as String?,
      roiConfidence: identical(roiConfidence, _unset)
          ? this.roiConfidence
          : roiConfidence as double?,
      roiSuggestionError: identical(roiSuggestionError, _unset)
          ? this.roiSuggestionError
          : roiSuggestionError as String?,
      roiDetecting: roiDetecting ?? this.roiDetecting,
      job: identical(job, _unset) ? this.job : job as JsonMap?,
      exportJob: identical(exportJob, _unset)
          ? this.exportJob
          : exportJob as JsonMap?,
      statistics: identical(statistics, _unset)
          ? this.statistics
          : statistics as JsonMap?,
      candidates: candidates ?? this.candidates,
      players: players ?? this.players,
      recentProjects: recentProjects ?? this.recentProjects,
      exportHistory: exportHistory ?? this.exportHistory,
      hydrating: hydrating ?? this.hydrating,
      hydrateError: identical(hydrateError, _unset)
          ? this.hydrateError
          : hydrateError as String?,
      busy: busy ?? this.busy,
      busyMessage: identical(busyMessage, _unset)
          ? this.busyMessage
          : busyMessage as String?,
      recentLoading: recentLoading ?? this.recentLoading,
      recentError: identical(recentError, _unset)
          ? this.recentError
          : recentError as String?,
      knownProjectsRoot: identical(knownProjectsRoot, _unset)
          ? this.knownProjectsRoot
          : knownProjectsRoot as String?,
      workflowDraft: identical(workflowDraft, _unset)
          ? this.workflowDraft
          : workflowDraft as JsonMap?,
      analysisMode: identical(analysisMode, _unset)
          ? this.analysisMode
          : analysisMode as String,
      videos: videos ?? this.videos,
      analysisQueue: analysisQueue ?? this.analysisQueue,
      queueBeforeSeconds: queueBeforeSeconds ?? this.queueBeforeSeconds,
      queueAfterSeconds: queueAfterSeconds ?? this.queueAfterSeconds,
      queuePaused: queuePaused ?? this.queuePaused,
      analysisQueueSettling:
          analysisQueueSettling ?? this.analysisQueueSettling,
      queueFinishedCount: queueFinishedCount ?? this.queueFinishedCount,
      lastQueueAllCompleted:
          lastQueueAllCompleted ?? this.lastQueueAllCompleted,
      exportQueued: exportQueued ?? this.exportQueued,
      exportStartUnconfirmed:
          exportStartUnconfirmed ?? this.exportStartUnconfirmed,
    );
  }
}

const Object _unset = Object();

enum _ReviewUndoKind { status, tags, nonShot, shotPoints }

/// 审核撤销快照(原 app.dart:_ReviewSnapshot)。Notifier 私有,不入 ProjectState。
class _ReviewSnapshot {
  const _ReviewSnapshot({
    required this.candidateId,
    required this.status,
    required this.reason,
    required this.note,
    this.kind = _ReviewUndoKind.status,
    this.tagIds,
    this.tier,
    this.tierSource,
    this.selectionStatus,
    this.isNonShot = false,
    this.nonShotAt,
    this.shotPoints,
  });

  factory _ReviewSnapshot.fromCandidate(
    JsonMap candidate, {
    _ReviewUndoKind kind = _ReviewUndoKind.status,
    List<String>? tagIds,
  }) => _ReviewSnapshot(
    candidateId: candidate['id'].toString(),
    status: candidate['review_status']?.toString() ?? 'pending',
    reason: candidate['review_reason']?.toString(),
    note: candidate['note']?.toString(),
    kind: tagIds != null ? _ReviewUndoKind.tags : kind,
    tagIds: tagIds,
    tier: candidate['tier']?.toString(),
    tierSource: candidate['tier_source']?.toString(),
    selectionStatus: candidate['selection_status']?.toString(),
    isNonShot: isCandidateNonShot(candidate),
    nonShotAt: candidate['non_shot_at']?.toString(),
    shotPoints: (candidate['shot_points'] as num?)?.toInt(),
  );

  final String candidateId;
  final String status;
  final String? reason;
  final String? note;
  final _ReviewUndoKind kind;
  final List<String>? tagIds;
  final String? tier, tierSource, selectionStatus;
  final bool isNonShot;
  final String? nonShotAt;
  final int? shotPoints;
}

/// 同一候选的排队请求共享保存基线，仅在引擎确认成功后推进。
class _ReviewBaseline {
  _ReviewBaseline(this.snapshot);

  _ReviewSnapshot? snapshot;
}

/// 迁移自 app.dart:_BasketballHighlightAppState 的全部业务方法。
///
/// - `_session` → `ref.read(projectSessionProvider)`
/// - `setState((){...})` → `state = state.copyWith(...)`
/// - `_ensureEngine()` → `ref.read(engineBootstrapProvider.notifier).ensure()`
/// - `_showNotice(msg)` → success notice;`_showNotice(msg, error:true)` → error notice
/// - `_section = AppSection.x` 不迁移(由 router 负责)
/// - `_error = ...` 不迁移(由 notice 替代)
class ProjectNotifier extends Notifier<ProjectState> {
  /// 本次排队里各视频段的分析结果（视频段 id → completed/failed/cancelled）。
  final Map<String, String> _queueOutcomes = <String, String>{};

  @override
  bool updateShouldNotify(ProjectState previous, ProjectState next) {
    // 换了当前视频就记一行它的规格，反馈时能看出是什么样的视频（分辨率、帧率、编码、时长）。
    final id = next.video?['id'];
    if (id != null && id != previous.video?['id']) {
      appLog('info', 'video', '当前视频 ${describeVideoForLog(next.video)}');
    }
    return super.updateShouldNotify(previous, next);
  }

  final _reviewHistory = <List<_ReviewSnapshot>>[];
  final Set<String> _pollingJobIds = <String>{};
  final _pollingExports = <String, Completer<void>>{};
  Future<void> _reviewQueue = Future<void>.value();
  Future<void> _playerQueue = Future<void>.value();
  Future<void> _busyOperation = Future<void>.value();
  bool _closingProject = false;
  final Map<String, int> _reviewRevisions = <String, int>{};
  final Map<
    String,
    ({
      int generation,
      String status,
      String? reason,
      Future<bool> result,
      _ReviewBaseline baseline,
      bool showNotice,
    })
  >
  _pendingReviews = {};
  Future<void>? _undoOperation;
  bool _disposed = false;
  int _projectLoadGeneration = 0;
  int _recentLoadGeneration = 0;
  int _noticeCounter = 0;
  int _preparationPoll = 0;

  /// 等价 app.dart:_selectVideo(228)。
  @override
  ProjectState build() {
    ref.onDispose(() {
      _disposed = true;
      _pollingJobIds.clear();
      _pollingExports.clear();
    });
    return const ProjectState();
  }

  Future<void> selectVideo(String path) async {
    appLog('info', 'import', '导入开始');
    await flushReviewQueue();
    var projectCreatedForRecent = false;
    await _runBusy(() async {
      final generation = ++_projectLoadGeneration;
      await ref.read(engineBootstrapProvider.notifier).ensure();
      if (_disposed || generation != _projectLoadGeneration) return;
      // 新建项目同样会换会话身份，先等导入页把当前草稿写给原项目。
      await flushDraftBeforeShutdown();
      if (_disposed || generation != _projectLoadGeneration) return;
      final session = ref.read(projectSessionProvider);
      final checkpoint = session.checkpoint();
      final source = File(path).absolute;
      JsonMap inspected = {};
      try {
        final payload = await session.inspectVideo(videoPath: path);
        inspected =
            (payload['video'] as Map?)?.cast<String, dynamic>() ?? payload;
      } on Object {
        // Optional capture-date metadata must not block importing a video.
      }
      final stem = defaultProjectName(
        fileName: source.uri.pathSegments.last,
        createdAt: DateTime.tryParse(
          inspected['recorded_at']?.toString() ?? '',
        ),
        locale: Platform.localeName,
        existingNames: state.recentProjects
            .map((project) => project['name']?.toString() ?? '')
            .toList(),
      );
      final directories = ref.read(workDirectoriesProvider);
      final location = await directories.resolve();
      if (_disposed || generation != _projectLoadGeneration) return;
      var knownRoot = location.projects;
      final folderName = '$stem-${DateTime.now().millisecondsSinceEpoch}';
      var projectRoot = '$knownRoot/$folderName';
      late final JsonMap linked;
      var projectCreated = false;
      try {
        final roots = [
          knownRoot,
          if (location.portable) directories.legacyProjects,
          if (location.automatic && knownRoot != directories.fallbackProjects)
            directories.fallbackProjects,
        ];
        for (final (index, root) in roots.indexed) {
          knownRoot = root;
          projectRoot = '$root/$folderName';
          try {
            if (location.root == null || root != location.projects) {
              await directories.checkProjectDestination(root);
              if (_disposed || generation != _projectLoadGeneration) return;
            }
            await session.createProject(name: stem, rootPath: projectRoot);
            break;
          } on FileSystemException catch (error) {
            appLog('warn', 'storage', '项目目录不可用 $root: $error');
            if (index == roots.length - 1) {
              throw const SessionStateException(workDirectoryUnavailable);
            }
          } on EngineException catch (error) {
            if (!const {'FILE_NOT_FOUND', 'FILE_ACCESS_DENIED'}.contains(error.code)) {
              rethrow;
            }
            if (location.manual) {
              throw const SessionStateException(workDirectoryUnavailable);
            }
            if (index == roots.length - 1) rethrow;
          }
        }
        if (knownRoot != location.projects) {
          if (knownRoot == directories.fallbackProjects) {
            directories.useSystemFallback();
          }
          _pushNotice(
            '无法在 ${location.projects} 新建项目，已改存到 $knownRoot',
            NoticeSeverity.warning,
          );
        }
        projectCreated = true;
        projectCreatedForRecent = true;
        if (_disposed || generation != _projectLoadGeneration) return;
        state = state.copyWith(knownProjectsRoot: knownRoot);
        if (!await _rememberProjectsRoot(knownRoot) && !_disposed) {
          _pushProjectPathNotice('无法记住项目目录', projectRoot);
        }
        if (_disposed || generation != _projectLoadGeneration) return;
        linked = await session.linkVideo(path);
      } catch (error) {
        final uncertain =
            error is EngineException &&
            const {
              'ENGINE_TIMEOUT',
              'ENGINE_EXITED',
              'ENGINE_NOT_RUNNING',
              'ENGINE_WRITE_FAILED',
              'ENGINE_DISPOSED',
            }.contains(error.code);
        if (_disposed || generation != _projectLoadGeneration) return;
        session.restore(checkpoint);
        if (projectCreated || uncertain) {
          projectCreatedForRecent = true;
          state = state.copyWith(knownProjectsRoot: knownRoot);
          if (!await _rememberProjectsRoot(knownRoot) && !_disposed) {
            _pushProjectPathNotice('无法记住项目目录', projectRoot);
          }
        }
        if (_disposed || generation != _projectLoadGeneration) return;
        if (uncertain) {
          _pushProjectPathNotice(
            projectCreated ? '导入未确认，项目已保留' : '项目可能已创建',
            projectRoot,
            uncertain: !projectCreated,
          );
          throw SessionStateException(
            projectCreated
                ? '导入未确认，项目已保留；稍后打开检查，请勿重复导入'
                : '项目可能已创建；稍后打开检查，请勿重复导入',
          );
        }
        if (projectCreated) {
          _pushProjectPathNotice('导入失败，项目已保留', projectRoot);
        }
        rethrow;
      }
      if (_disposed || generation != _projectLoadGeneration) return;
      final linkedVideo = (linked['video'] as Map?)?.cast<String, dynamic>();
      state = state.copyWith(
        reviewSessionRevision: generation,
        knownProjectsRoot: knownRoot,
        videoPath: _playbackVideoPath(linkedVideo) ?? path,
        reviewVideoPath: null,
        previewPath: null,
        previewTimeMs: 1000,
        previewRefreshing: false,
        suggestedRoi: null,
        netRoi: null,
        hoopBbox: null,
        roiSource: null,
        roiConfidence: null,
        roiSuggestionError: null,
        roiDetecting: true,
        video: linkedVideo,
        job: null,
        exportJob: null,
        exportStartUnconfirmed: false,
        statistics: null,
        candidates: const <JsonMap>[],
        players: const <JsonMap>[],
        exportHistory: const <JsonMap>[],
        workflowDraft: null,
      );
      ref.read(sidebarExtendedProvider.notifier).collapseForProjectCreation();
      state = state.copyWith(busyMessage: '正在生成视频预览…');
      final duration = (linkedVideo?['duration_ms'] as num?)?.toInt() ?? 1001;
      try {
        final preview = await session.extractPreview(
          timeMs: duration > 1000 ? 1000 : duration,
        );
        if (!_disposed && generation == _projectLoadGeneration) {
          state = state.copyWith(previewPath: preview['path']?.toString());
        }
      } catch (error) {
        if (!_disposed && generation == _projectLoadGeneration) {
          _pushNotice('视频预览加载失败：$error', NoticeSeverity.error);
        }
      }
      if (_disposed || generation != _projectLoadGeneration) return;
      state = state.copyWith(busyMessage: '正在识别篮筐区域…');
      final roiWatch = Stopwatch()..start();
      appLog('info', 'import', '自动识别篮筐 开始');
      Rect? suggestedRoi;
      Rect? hoopBbox;
      String? roiSource;
      var previewTimeMs = 1000;
      String? roiSuggestionError;
      double? roiConfidence;
      try {
        final suggestion = await session.suggestRoi(
          startMs: (linkedVideo?['analysis_start_ms'] as num?)?.toInt() ?? 0,
          duration: 20,
          sampleFps: 1,
          maxSamples: 12,
          confidence: 0.05,
        );
        final roi = (suggestion['roi'] as Map?)?.cast<String, dynamic>();
        if (roi != null && linkedVideo != null) {
          suggestedRoi = _normalizeRoi(roi, linkedVideo);
          final calibration = (suggestion['calibration'] as Map?)
              ?.cast<String, dynamic>();
          final rawHoopBbox = calibration?['hoop_bbox'];
          if (rawHoopBbox is List) {
            hoopBbox = _normalizeBbox(rawHoopBbox, linkedVideo);
          }
          // 自动建议只进入会话草稿，最终由 applyWorkflowDraft 写入生效配置。
          roiSource = 'auto';
          roiConfidence = (calibration?['confidence'] as num?)?.toDouble();
          previewTimeMs =
              ((suggestion['preview_time_ms'] as num?)?.toInt() ?? 1000)
                  .clamp(0, duration)
                  .toInt();
        }
      } catch (error) {
        // 自动 ROI 是便利功能,失败不应阻塞导入,用户可手动框选。
        roiSuggestionError = error.toString();
      }
      if (_disposed || generation != _projectLoadGeneration) return;
      if (previewTimeMs != 1000) {
        try {
          final preview = await session.extractPreview(timeMs: previewTimeMs);
          if (!_disposed && generation == _projectLoadGeneration) {
            state = state.copyWith(
              previewPath: preview['path']?.toString(),
              previewTimeMs: previewTimeMs,
            );
          }
        } catch (error) {
          if (!_disposed && generation == _projectLoadGeneration) {
            _pushNotice('自动切换标记画面失败：$error', NoticeSeverity.error);
          }
        }
      }
      if (_disposed || generation != _projectLoadGeneration) return;
      state = state.copyWith(
        previewTimeMs: previewTimeMs,
        suggestedRoi: suggestedRoi,
        hoopBbox: hoopBbox,
        roiSource: roiSource,
        roiConfidence: roiConfidence,
        roiSuggestionError: roiSuggestionError,
        roiDetecting: false,
        videos: const <JsonMap>[],
        analysisQueue: const <String>[],
        queuePaused: false,
        exportQueued: false,
      );
      appLog(
        roiSuggestionError == null ? 'info' : 'warn',
        'import',
        '自动识别篮筐 结果=${suggestedRoi == null ? '未识别' : '成功'} '
            '来源=${roiSource ?? 'manual'} '
            '置信度=${roiConfidence == null ? '-' : roiConfidence.toStringAsFixed(3)} '
            '用时=${roiWatch.elapsedMilliseconds}ms'
            '${roiSuggestionError == null ? '' : ' 错误=$roiSuggestionError'}',
      );
      _reviewHistory.clear();
      await refreshVideos();
      if (!_disposed && generation == _projectLoadGeneration) {
        _pushNotice('视频已加载，已优先尝试自动识别篮筐区域', NoticeSeverity.success);
      }
    }, busyMessage: '正在准备视频…');
    if (projectCreatedForRecent && !_disposed) {
      await loadRecentProjects();
    }
  }

  int _previewTimeForVideo(JsonMap? video) {
    final duration = (video?['duration_ms'] as num?)?.toInt();
    if (duration == null) return 1000;
    return duration.clamp(0, 1000).toInt();
  }

  Future<bool> refreshPreview() => refreshPreviewAt(state.previewTimeMs);

  /// 仅更新标记画面时间(检测区域步骤由播放器 seek 即时呈现),
  /// 不触发引擎抽帧。返回钳位后的时间。
  int setPreviewTimeOnly(int timeMs) {
    final video = state.video;
    final duration = (video?['duration_ms'] as num?)?.toInt() ?? 0;
    final target = timeMs.clamp(0, duration > 0 ? duration : 0).toInt();
    if (!_disposed) {
      state = state.copyWith(previewTimeMs: target);
    }
    return target;
  }

  Future<bool> refreshPreviewAt(int timeMs) async {
    final video = state.video;
    if (video == null || state.previewRefreshing) return false;
    final duration = (video['duration_ms'] as num?)?.toInt() ?? 1000;
    final target = timeMs.clamp(0, duration).toInt();
    final videoId = video['id']?.toString();
    state = state.copyWith(previewRefreshing: true);
    try {
      final preview = await ref
          .read(projectSessionProvider)
          .extractPreview(timeMs: target);
      if (!_disposed && state.video?['id']?.toString() == videoId) {
        state = state.copyWith(
          previewPath: preview['path']?.toString(),
          previewTimeMs: target,
        );
      }
      return true;
    } catch (error) {
      if (!_disposed && state.video?['id']?.toString() == videoId) {
        _pushNotice('标记画面切换失败：$error', NoticeSeverity.error);
      }
      return false;
    } finally {
      if (!_disposed) state = state.copyWith(previewRefreshing: false);
    }
  }

  Future<JsonMap?> loadWorkflowDraft() async {
    final session = ref.read(projectSessionProvider);
    if (session.projectRoot == null) return state.workflowDraft;
    final payload = await session.getWorkflowDraft();
    final draft = (payload['draft'] as Map?)?.cast<String, dynamic>();
    state = state.copyWith(workflowDraft: draft);
    return draft;
  }

  Future<void> saveWorkflowDraft(JsonMap draft) async {
    await ref.read(projectSessionProvider).saveWorkflowDraft(draft);
    state = state.copyWith(workflowDraft: draft);
  }

  Future<void> clearWorkflowDraft() async {
    await ref.read(projectSessionProvider).clearWorkflowDraft();
    state = state.copyWith(workflowDraft: null);
  }

  Future<bool> applyWorkflowDraft(JsonMap draft) async {
    var applied = false;
    await _runBusy(() async {
      final video = state.video;
      if (video == null) {
        throw const SessionStateException('请先选择视频');
      }
      final session = ref.read(projectSessionProvider);
      final roi = _draftRect(draft['roi']);
      if (roi == null) {
        throw const SessionStateException('请先设置投篮分析区');
      }
      final range = (draft['analysis_range'] as Map?)?.cast<String, dynamic>();
      final startMs = (range?['start_ms'] as num?)?.toInt() ?? 0;
      final endMs =
          (range?['end_ms'] as num?)?.toInt() ??
          (video['duration_ms'] as num?)?.toInt() ??
          0;
      final rangePayload = await session.setAnalysisRange(
        startMs: startMs,
        endMs: endMs,
      );
      final rangedVideo = (rangePayload['video'] as Map?)
          ?.cast<String, dynamic>();

      final net = _draftRect(draft['net_roi']);
      final hoop = _draftRect(draft['hoop_bbox']);
      final mappedRoi = roi;
      final mappedNet = net;
      final mappedHoop = hoop;
      final nextWidth = ((video['width'] as num?)?.toDouble() ?? 1).clamp(
        1,
        double.infinity,
      );
      final nextHeight = ((video['height'] as num?)?.toDouble() ?? 1).clamp(
        1,
        double.infinity,
      );
      final calibration = <String, dynamic>{'source': 'manual'};
      if (mappedHoop != null) {
        calibration['hoop_bbox'] = <double>[
          mappedHoop.left * nextWidth,
          mappedHoop.top * nextHeight,
          mappedHoop.right * nextWidth,
          mappedHoop.bottom * nextHeight,
        ];
      }
      if (mappedNet != null) {
        calibration['net_roi'] = <String, double>{
          'x1': mappedNet.left * nextWidth,
          'y1': mappedNet.top * nextHeight,
          'x2': mappedNet.right * nextWidth,
          'y2': mappedNet.bottom * nextHeight,
        };
      }
      await session.saveRoi(
        x1: mappedRoi.left * nextWidth,
        y1: mappedRoi.top * nextHeight,
        x2: mappedRoi.right * nextWidth,
        y2: mappedRoi.bottom * nextHeight,
        calibration: calibration,
      );
      await session.clearWorkflowDraft();
      final savedMode = draft['analysis_mode']?.toString();
      final mode = savedMode == 'fast' ? 'fast' : 'standard';
      await session.setAnalysisMode(mode);
      state = state.copyWith(
        video: rangedVideo ?? video,
        videoPath: state.videoPath,
        reviewVideoPath: null,
        previewPath: null,
        previewTimeMs: state.previewTimeMs,
        suggestedRoi: mappedRoi,
        hoopBbox: mappedHoop,
        netRoi: mappedNet,
        roiSource: 'manual',
        roiConfidence: null,
        roiSuggestionError: null,
        statistics: null,
        workflowDraft: null,
        analysisMode: mode,
      );
      applied = true;
    }, busyMessage: '正在保存配置…');
    return applied;
  }

  /// 等价 app.dart:_chooseOpenProject(297)。
  Future<bool> chooseOpenProject({
    String? openProjectButtonLabel,
    String? relinkVideoButtonLabel,
    String? videoTypeLabel,
    Future<bool> Function(String missingSourcePath)? confirmLocateMissingVideo,
    Future<bool> Function(String selectedPath)? confirmReplaceDifferentVideo,
  }) async {
    final root = await getDirectoryPath(
      confirmButtonText: openProjectButtonLabel ?? '打开项目',
    );
    if (root == null) return false;
    return openProject(
      root,
      relinkVideoButtonLabel: relinkVideoButtonLabel,
      videoTypeLabel: videoTypeLabel,
      confirmLocateMissingVideo: confirmLocateMissingVideo,
      confirmReplaceDifferentVideo: confirmReplaceDifferentVideo,
    );
  }

  Future<bool> relinkCurrentVideo(
    String path, {
    Future<bool> Function()? confirmReplaceDifferentVideo,
  }) async {
    final video = state.video;
    if (video == null) return false;
    var relinked = false;
    await _runBusy(() async {
      final generation = ++_projectLoadGeneration;
      await ref.read(engineBootstrapProvider.notifier).ensure();
      final session = ref.read(projectSessionProvider);
      JsonMap result;
      var invalidated = false;
      try {
        result = await session.relinkVideoSource(path);
      } on EngineException catch (error) {
        if (error.code != 'VIDEO_SOURCE_CHANGED') rethrow;
        final confirmed = confirmReplaceDifferentVideo == null
            ? false
            : await confirmReplaceDifferentVideo();
        if (!confirmed || _disposed || generation != _projectLoadGeneration) {
          return;
        }
        result = await session.relinkVideo(path);
        invalidated =
            (result['video'] as Map?)?['analysis_invalidated'] == true;
      }
      final nextVideo = (result['video'] as Map?)?.cast<String, dynamic>();
      if (nextVideo == null) {
        throw const SessionStateException('重新定位视频未返回视频信息');
      }
      if (_disposed || generation != _projectLoadGeneration) return;
      final normalizedNextVideo = <String, dynamic>{
        ...nextVideo,
        'source_exists': true,
        'source_status': 'linked',
      };
      state = state.copyWith(
        // 段列表里这一行同步引擎返回的原视频信息；篮筐和候选被清掉时也一起清。
        videos: [
          for (final row in state.videos)
            row['id'] == normalizedNextVideo['id']
                ? {
                    ...row,
                    ...normalizedNextVideo,
                    if (invalidated) 'roi': null,
                    if (invalidated) 'candidate_count': 0,
                  }
                : row,
        ],
        video: normalizedNextVideo,
        videoPath: _playbackVideoPath(normalizedNextVideo) ?? path,
        reviewVideoPath: null,
        previewPath: null,
        previewTimeMs: invalidated ? 1000 : state.previewTimeMs,
        suggestedRoi: invalidated ? null : state.suggestedRoi,
        netRoi: invalidated ? null : state.netRoi,
        hoopBbox: invalidated ? null : state.hoopBbox,
        roiSource: invalidated ? null : state.roiSource,
        roiConfidence: invalidated ? null : state.roiConfidence,
        roiSuggestionError: null,
        job: invalidated ? null : state.job,
        exportJob: invalidated ? null : state.exportJob,
        statistics: invalidated ? null : state.statistics,
        candidates: invalidated ? const <JsonMap>[] : state.candidates,
        exportHistory: invalidated ? const <JsonMap>[] : state.exportHistory,
        workflowDraft: invalidated ? null : state.workflowDraft,
        hydrateError: null,
      );
      try {
        final previewTimeMs = invalidated ? 1000 : state.previewTimeMs;
        final preview = await session.extractPreview(timeMs: previewTimeMs);
        if (!_disposed && generation == _projectLoadGeneration) {
          state = state.copyWith(
            previewPath: preview['path']?.toString(),
            previewTimeMs: previewTimeMs,
          );
        }
      } catch (error) {
        if (!_disposed && generation == _projectLoadGeneration) {
          _pushNotice('视频预览加载失败：$error', NoticeSeverity.error);
        }
      }
      relinked = true;
      // 再从引擎刷新整个段列表，同步其它元数据。
      await refreshVideos();
      if (!_disposed && generation == _projectLoadGeneration) {
        _pushNotice(
          invalidated
              ? '选中的视频和之前不是同一段，已清空旧片段和篮筐框选，请重新设置后再分析。'
              : '视频已重新定位',
          invalidated ? NoticeSeverity.info : NoticeSeverity.success,
        );
      }
    });
    return relinked;
  }

  Future<void> deleteProject(String root) async {
    final session = ref.read(projectSessionProvider);
    final normalizedRoot = canonicalProjectPath(root);
    final wasCurrentProject = session.projectRoot == normalizedRoot;
    final deletedId = state.recentProjects
        .map((project) => project['project_root']?.toString() ?? '')
        .where((path) => canonicalProjectPath(path) == normalizedRoot)
        .map(
          (path) => state.recentProjects
              .firstWhere(
                (project) =>
                    canonicalProjectPath(
                      project['project_root']?.toString() ?? '',
                    ) ==
                    normalizedRoot,
              )['id']
              ?.toString(),
        )
        .firstOrNull;
    appLog(
      'info',
      'project',
      '删除项目 id=${deletedId ?? '(未知)'} 当前项目=$wasCurrentProject',
    );
    if (wasCurrentProject) await flushReviewQueue();
    await _runBusy(() async {
      await session.deleteProject(root);
      final remaining = state.recentProjects
          .where(
            (project) =>
                canonicalProjectPath(
                  project['project_root']?.toString() ?? '',
                ) !=
                normalizedRoot,
          )
          .toList();
      if (wasCurrentProject) {
        _projectLoadGeneration++;
        _reviewHistory.clear();
        session.reset();
        state = ProjectState(
          reviewSessionRevision: _projectLoadGeneration,
          recentProjects: remaining,
          knownProjectsRoot: Directory(normalizedRoot).parent.path,
        );
      } else {
        state = state.copyWith(recentProjects: remaining);
      }
    }, successMessage: '项目已删除（原始视频未删除）');
  }

  /// 关闭当前项目但不删除磁盘上的项目数据和原始视频。
  void closeProject() {
    if (state.busy) return;
    _projectLoadGeneration++;
    _reviewHistory.clear();
    ref.read(projectSessionProvider).reset();
    state = ProjectState(
      reviewSessionRevision: _projectLoadGeneration,
      recentProjects: state.recentProjects,
      knownProjectsRoot: state.knownProjectsRoot,
    );
  }

  Future<void> flushReviewQueue() async {
    await _playerQueue;
    await _reviewQueue;
  }

  /// L194：带返回 id 的提示（用于延迟显示/主动撤销场景）。
  String _pushNoticeWithId(
    String title,
    NoticeSeverity severity, {
    Duration duration = const Duration(seconds: 4),
  }) {
    final id =
        'project-${DateTime.now().microsecondsSinceEpoch}-${_noticeCounter++}';
    if (_disposed) return id;
    appLog(
      switch (severity) {
        NoticeSeverity.error => 'error',
        NoticeSeverity.warning => 'warn',
        _ => 'info',
      },
      'notice',
      title,
    );
    ref
        .read(noticeProvider.notifier)
        .push(
          NoticeMessage(
            id: id,
            severity: severity,
            title: title,
            duration: duration,
          ),
        );
    return id;
  }

  void _dismissNotice(String id) {
    if (_disposed) return;
    ref.read(noticeProvider.notifier).dismiss(id);
  }

  Future<bool> closeProjectSafely() async {
    if (_closingProject || _disposed) return false;
    _closingProject = true;
    final generation = _projectLoadGeneration;
    // L194：关闭慢于 600ms 才显示提示，结束即撤销；快路径用户无感。
    String? pendingNoticeId;
    Timer? noticeTimer;
    void scheduleNotice() {
      noticeTimer = Timer(const Duration(milliseconds: 600), () {
        pendingNoticeId = _pushNoticeWithId(
          '正在保存修改并关闭项目…',
          NoticeSeverity.info,
          duration: const Duration(days: 1),
        );
      });
    }

    scheduleNotice();
    void dismissPending() {
      noticeTimer?.cancel();
      if (pendingNoticeId != null) _dismissNotice(pendingNoticeId!);
      pendingNoticeId = null;
    }

    try {
      try {
        await _busyOperation.timeout(const Duration(seconds: 30));
        await flushReviewQueue().timeout(const Duration(seconds: 30));
      } finally {
        dismissPending();
      }
      if (_disposed || generation != _projectLoadGeneration) return false;
      if (state.busy) {
        _pushNotice('请先等待当前操作结束或取消正在运行的任务', NoticeSeverity.info);
        return false;
      }
      closeProject();
      return true;
    } catch (error) {
      if (!_disposed) _pushNotice('关闭项目失败：$error', NoticeSeverity.error);
      return false;
    } finally {
      dismissPending();
      _closingProject = false;
    }
  }

  Future<bool> startNewProject() async {
    if (state.busy || state.analysisRunning || state.exportRunning) {
      _pushNotice('请先等待当前操作结束或取消正在运行的任务', NoticeSeverity.info);
      return false;
    }
    await flushReviewQueue();
    if (_disposed) return false;
    _projectLoadGeneration++;
    _reviewHistory.clear();
    ref.read(projectSessionProvider).reset();
    state = ProjectState(
      reviewSessionRevision: _projectLoadGeneration,
      recentProjects: state.recentProjects,
      knownProjectsRoot: state.knownProjectsRoot,
    );
    return true;
  }

  Future<bool> cancelTasksAndCloseProject() async {
    if (_closingProject || _disposed) return false;
    _closingProject = true;
    final generation = _projectLoadGeneration;
    _pushNotice('正在取消任务并关闭项目…', NoticeSeverity.info);
    try {
      await _busyOperation.timeout(const Duration(seconds: 30));
      await flushReviewQueue().timeout(const Duration(seconds: 30));
      if (_disposed || generation != _projectLoadGeneration) return false;
      if (state.busy) {
        _pushNotice('请先等待当前操作结束或取消正在运行的任务', NoticeSeverity.info);
        return false;
      }
      final scope = ref.read(projectSessionProvider).snapshot();
      final jobIds = <String>{
        if (state.preparationActive) state.analysisPrepare!['id'] as String,
        if (!state.preparationActive && _isActiveJob(state.job) && state.job?['id'] is String)
          state.job!['id'] as String,
        if (_isActiveJob(state.exportJob) && state.exportJob?['id'] is String)
          state.exportJob!['id'] as String,
      };
      state = state.copyWith(busy: true);
      for (final jobId in jobIds) {
        await scope.cancelJob(jobId: jobId);
      }
      for (final jobId in jobIds) {
        await scope
            .waitForJob(jobId: jobId)
            .timeout(const Duration(seconds: 15));
      }
      if (_disposed || generation != _projectLoadGeneration) return false;
      state = state.copyWith(busy: false);
      closeProject();
      return true;
    } catch (error) {
      if (!_disposed && generation == _projectLoadGeneration) {
        state = state.copyWith(busy: false);
        _pushNotice('关闭项目失败：$error', NoticeSeverity.error);
      }
      return false;
    } finally {
      _closingProject = false;
    }
  }

  Future<bool> prepareForShutdown() async {
    try {
      await _busyOperation.timeout(const Duration(seconds: 30));
    } catch (error) {
      if (!_disposed) {
        _pushNotice('当前操作尚未结束，暂时无法退出：$error', NoticeSeverity.error);
      }
      return false;
    }
    final session = ref.read(projectSessionProvider);
    if (session.projectRoot == null) return true;
    final generation = _projectLoadGeneration;
    final scope = session.snapshot();
    final jobIds = <String>{
      if (!state.preparationActive && _isActiveJob(state.job) && state.job?['id'] is String)
        state.job!['id'] as String,
      if (_isActiveJob(state.exportJob) && state.exportJob?['id'] is String)
        state.exportJob!['id'] as String,
    };
    try {
      await flushReviewQueue();
      for (final jobId in jobIds) {
        await scope.cancelJob(jobId: jobId);
      }
      for (final jobId in jobIds) {
        await scope
            .waitForJob(jobId: jobId)
            .timeout(const Duration(seconds: 15));
      }
      return !_disposed && generation == _projectLoadGeneration;
    } catch (error) {
      if (!_disposed) {
        _pushNotice('退出前保存项目失败：$error', NoticeSeverity.error);
      }
      return false;
    }
  }

  /// 等价 app.dart:_openProject(302)。
  Future<bool> openProject(
    String root, {
    String? relinkVideoButtonLabel,
    String? videoTypeLabel,
    bool rememberLibrary = true,
    Future<bool> Function(String missingSourcePath)? confirmLocateMissingVideo,
    Future<bool> Function(String selectedPath)? confirmReplaceDifferentVideo,
    Future<String?> Function()? pickReplacementVideo,
  }) async {
    var opened = false;
    final originLibrary = Directory(root).absolute.parent.path;
    appLog('info', 'project', '打开项目');
    // 会话身份一变，排在导入页队列里的草稿就成了过期写入；先等它写完（超时 2 秒放行）。
    await flushDraftBeforeShutdown();
    await flushReviewQueue();
    await _runBusy(() async {
      final generation = ++_projectLoadGeneration;
      await _loadUncertainExportStarts();
      await ref.read(engineBootstrapProvider.notifier).ensure();
      final session = ref.read(projectSessionProvider);
      // openProject 失败时不会修改会话，无需恢复旧快照。
      final payload = await session.openProject(root);
      if (generation != _projectLoadGeneration) return;
      var video = (payload['video'] as Map?)?.cast<String, dynamic>();
      var sourceMissing = false;
      var analysisInvalidated = false;
      if (video != null) {
        final sourcePath = video['source_path']?.toString();
        sourceMissing =
            sourcePath == null ||
            sourcePath.isEmpty ||
            video['source_exists'] == false ||
            !File(sourcePath).existsSync();
        if (sourceMissing) {
          final shouldLocate = confirmLocateMissingVideo == null
              ? true
              : await confirmLocateMissingVideo(sourcePath ?? '');
          if (_disposed || generation != _projectLoadGeneration) return;
          if (shouldLocate) {
            final replacement = pickReplacementVideo != null
                ? await pickReplacementVideo()
                : (await openFile(
                    confirmButtonText: relinkVideoButtonLabel ?? '重新定位视频',
                    acceptedTypeGroups: [
                      XTypeGroup(
                        label: videoTypeLabel ?? '视频',
                        extensions: ['mp4', 'mov', 'm4v', 'avi', 'mkv'],
                      ),
                    ],
                  ))?.path;
            if (_disposed || generation != _projectLoadGeneration) return;
            if (replacement != null && replacement.isNotEmpty) {
              try {
                final relinked = await session.relinkVideoSource(replacement);
                video = (relinked['video'] as Map?)?.cast<String, dynamic>();
                analysisInvalidated = false;
                sourceMissing = false;
              } on EngineException catch (error) {
                if (error.code != 'VIDEO_SOURCE_CHANGED') rethrow;
                final confirmed = confirmReplaceDifferentVideo == null
                    ? false
                    : await confirmReplaceDifferentVideo(replacement);
                if (_disposed || generation != _projectLoadGeneration) return;
                if (confirmed) {
                  final relinked = await session.relinkVideo(replacement);
                  video = (relinked['video'] as Map?)?.cast<String, dynamic>();
                  analysisInvalidated = video?['analysis_invalidated'] == true;
                  sourceMissing = false;
                }
              }
            }
          }
        }
      }
      if (generation != _projectLoadGeneration) return;
      final restoredRoi = analysisInvalidated
          ? null
          : (payload['roi'] as Map?)?.cast<String, dynamic>();
      final calibration = (restoredRoi?['calibration'] as Map?)
          ?.cast<String, dynamic>();
      final restoredRoiRect = video == null || restoredRoi == null
          ? null
          : _normalizeRoi(restoredRoi, video);
      final storedNetRoi = calibration?['net_roi'];
      final rawHoopBbox = calibration?['hoop_bbox'];
      final restoredHoopBbox = video == null || rawHoopBbox is! List
          ? null
          : _normalizeBbox(rawHoopBbox, video);
      final restoredNetRoi = video == null || storedNetRoi is! Map
          ? null
          : _normalizeRoi(storedNetRoi.cast<String, dynamic>(), video);
      final restoredRoiSource = calibration?['source']?.toString() ?? 'manual';
      _applyVideoContext(payload);
      if (video != null && !sourceMissing) {
        final relinkedVideo = video;
        state = state.copyWith(
          videos: [
            for (final row in state.videos)
              row['id'] == relinkedVideo['id']
                  ? {
                      ...row,
                      ...relinkedVideo,
                      'source_exists': true,
                      'source_status': 'linked',
                      if (analysisInvalidated) 'roi': null,
                      if (analysisInvalidated) 'candidate_count': 0,
                    }
                  : row,
          ],
        );
      }
      _queueOutcomes.clear();
      final openedVideos = state.videos;
      final missingSegments = <int>[
        for (final (index, item) in openedVideos.indexed)
          if (_segmentSourceMissing(item)) index + 1,
      ];
      // 单段项目缺源视频已有专门的重新定位流程，这里只管多段项目的各段。
      if (openedVideos.length > 1 && missingSegments.isNotEmpty) {
        _pushNotice(
          '第 ${missingSegments.join('、')} 段的原视频找不到，请在导入页重新定位',
          NoticeSeverity.warning,
        );
      }
      if (((payload['orientation_corrected'] as List?) ?? const [])
          .isNotEmpty) {
        ref
            .read(noticeProvider.notifier)
            .push(
              NoticeMessage(
                id: 'orientation-${DateTime.now().microsecondsSinceEpoch}',
                severity: NoticeSeverity.warning,
                title: '视频横竖方向已修正，篮筐和候选需要重新确认并分析',
              ),
            );
      }
      state = state.copyWith(
        reviewSessionRevision: generation,
        knownProjectsRoot: rememberLibrary
            ? originLibrary
            : state.knownProjectsRoot,
        video: video,
        videoPath: sourceMissing ? null : _playbackVideoPath(video),
        reviewVideoPath: null,
        previewPath: null,
        previewTimeMs: _previewTimeForVideo(video),
        previewRefreshing: false,
        suggestedRoi: restoredRoiRect,
        netRoi: restoredNetRoi,
        hoopBbox: restoredHoopBbox,
        roiSource: restoredRoiRect == null ? null : restoredRoiSource,
        roiConfidence: (calibration?['confidence'] as num?)?.toDouble(),
        roiSuggestionError: null,
        job: null,
        analysisPrepare: (payload['analysis_prepare'] as Map?)?.cast<String, dynamic>(),
        exportJob: null,
        exportStartUnconfirmed: _uncertainExportStarts.containsKey(
          _exportProjectKey(),
        ),
        candidates: const <JsonMap>[],
        exportHistory: const <JsonMap>[],
        hydrating: video != null && session.videoId != null,
        hydrateError: null,
        workflowDraft: (payload['workflow_draft'] as Map?)
            ?.cast<String, dynamic>(),
        analysisMode: payload['analysis_mode']?.toString() == 'fast'
            ? 'fast'
            : 'standard',
        exportQueued: false,
        // 重开项目时队列先暂停，正在跑的那段由下面的任务恢复接上后自动继续。
        queuePaused: state.analysisQueue.isNotEmpty,
        analysisQueueSettling: false,
      );
      if (rememberLibrary) await _rememberProjectsRoot(originLibrary);
      opened = true;
      _reviewHistory.clear();
      if (state.preparationActive && state.analysisPrepare?['recoverable'] != true) {
        unawaited(_pollPreparation(session.snapshot(), state.analysisPrepare!));
      }
      if (sourceMissing) {
        _pushNotice('原始视频已移动，请重新定位后再开始分析或导出。', NoticeSeverity.error);
      } else if (video != null && payload['video'] != null) {
        final originalPath = (payload['video'] as Map?)?['source_path']
            ?.toString();
        if (originalPath != video['source_path']) {
          _pushNotice(
            analysisInvalidated
                ? '选中的视频和之前不是同一段，已清空旧片段和篮筐框选，请重新设置后再分析。'
                : '视频已重新定位，项目数据和审核记录已保留',
            analysisInvalidated ? NoticeSeverity.info : NoticeSeverity.success,
          );
        }
      }
      if (video != null && session.videoId != null) {
        final scope = session.snapshot(requireVideo: true);
        unawaited(_hydrateOpenedProject(video, generation, scope));
      }
    });
    return opened;
  }

  Future<void> _hydrateOpenedProject(
    JsonMap video,
    int generation,
    ProjectSessionScope scope,
  ) async {
    final duration = (video['duration_ms'] as num?)?.toInt() ?? 1000;
    try {
      final modePayload = await scope.engine.getAnalysisMode(
        projectRoot: scope.projectRoot,
      );
      if (generation == _projectLoadGeneration) {
        state = state.copyWith(
          analysisMode: modePayload['mode']?.toString() == 'fast'
              ? 'fast'
              : 'standard',
        );
      }
    } catch (error) {
      appLog('warn', 'project_state', '_hydrateOpenedProject 忽略了错误: $error');
      // 旧项目没有模式记录时保持 standard。
    }
    try {
      final candidatePayload = await scope.listCandidates();
      final candidates =
          ((candidatePayload['candidates'] as List?) ?? const <dynamic>[])
              .whereType<Map>()
              .map((item) => item.cast<String, dynamic>())
              .toList();
      final reviewPath = candidatePayload['review_video_path']?.toString();
      if (generation != _projectLoadGeneration) return;
      state = state.copyWith(
        reviewVideoPath: reviewPath == null || reviewPath.isEmpty
            ? null
            : reviewPath,
        candidates: candidates,
        players: ((candidatePayload['players'] as List?) ?? const <dynamic>[])
            .whereType<Map>()
            .map((item) => item.cast<String, dynamic>())
            .toList(),
        hydrating: false,
        hydrateError: null,
      );
      unawaited(refreshStatistics(generation: generation, scope: scope));
    } catch (error) {
      if (!_disposed && generation == _projectLoadGeneration) {
        state = state.copyWith(
          hydrating: false,
          hydrateError: error.toString(),
        );
        _pushNotice('候选片段加载失败：$error', NoticeSeverity.error);
      }
    }
    try {
      final exports = await scope.listExports(limit: 5);
      if (!_disposed && generation == _projectLoadGeneration) {
        state = state.copyWith(exportHistory: exports);
      }
    } catch (error) {
      if (!_disposed && generation == _projectLoadGeneration) {
        _pushNotice('导出记录加载失败：$error', NoticeSeverity.error);
      }
    }
    try {
      final jobs = await Future.wait<dynamic>([
        scope.getActiveJobs(),
        scope.getActiveJobs(jobType: 'export'),
        scope.getLatestJob(),
        scope.getLatestJob(jobType: 'export'),
      ]);
      if (!_disposed && generation == _projectLoadGeneration) {
        final analysisJob = jobs[0].isEmpty ? null : jobs[0].last;
        final activeExportJob = jobs[1].isEmpty ? null : jobs[1].last;
        final latestAnalysisJob = jobs[2] as JsonMap?;
        final latestExportJob = jobs[3] as JsonMap?;
        state = state.copyWith(
          // 加载期间用户可能已经开始排队分析，不能用旧结果覆盖正在跑的任务。
          job: state.analysisRunning
              ? state.job
              : analysisJob ?? latestAnalysisJob,
          exportJob: activeExportJob ?? latestExportJob,
          exportStartUnconfirmed:
              _resolveUncertainExport(
                _exportProjectKey(),
                activeExportJob ?? latestExportJob,
              )
              ? false
              : state.exportStartUnconfirmed,
          analysisMode:
              _jobAnalysisMode(analysisJob ?? latestAnalysisJob) ??
              state.analysisMode,
        );
        final analysisId = analysisJob?['id'];
        if (!state.preparationActive && analysisJob?['recovery_state'] == 'worker_attached' &&
            analysisId is String) {
          if (analysisJob?['video_id'] == state.analysisQueue.firstOrNull) {
            state = state.copyWith(queuePaused: false);
          }
          unawaited(pollJob(analysisId, scope: scope));
        }
        final exportId = activeExportJob?['id'];
        if (activeExportJob?['recovery_state'] == 'worker_attached' &&
            exportId is String) {
          unawaited(pollExportJob(exportId, scope: scope));
        }
      }
    } catch (error) {
      if (!_disposed && generation == _projectLoadGeneration) {
        _pushNotice('任务状态加载失败：$error', NoticeSeverity.error);
      }
    }
    try {
      final previewTimeMs = duration > 1000 ? 1000 : duration;
      final preview = await scope.extractPreview(timeMs: previewTimeMs);
      if (generation == _projectLoadGeneration) {
        state = state.copyWith(
          previewPath: preview['path']?.toString(),
          previewTimeMs: previewTimeMs,
          previewRefreshing: false,
        );
      }
    } catch (error) {
      if (!_disposed && generation == _projectLoadGeneration) {
        _pushNotice('视频预览加载失败：$error', NoticeSeverity.error);
      }
    }
  }

  Future<void> retryProjectHydration() async {
    final video = state.video;
    final scope = _captureScope();
    if (video == null || scope == null || state.hydrating) return;
    state = state.copyWith(hydrating: true, hydrateError: null);
    await _hydrateOpenedProject(video, _projectLoadGeneration, scope);
  }

  /// 等价 app.dart:_loadRecentProjects(385)。
  Future<void> loadRecentProjects() async {
    final generation = ++_recentLoadGeneration;
    state = state.copyWith(recentLoading: true, recentError: null);
    try {
      await ref.read(engineBootstrapProvider.notifier).ensure();
      final directories = ref.read(workDirectoriesProvider);
      final workRoots = await directories.discoveryRoots();
      final remembered = directories.hasOverride
          ? null
          : await _recentProjectRoots();
      final trustedRoots = <String>{
        ...workRoots.trusted,
        ?state.knownProjectsRoot,
        ...?remembered?.trusted,
      };
      final roots = <String>{
        ...trustedRoots,
        ...workRoots.legacy,
        ...?remembered?.legacy,
      };
      final projectsByPath = <String, ({JsonMap project, int priority})>{};
      for (final root in roots) {
        List<JsonMap> projects;
        try {
          projects = await ref
              .read(projectSessionProvider)
              .loadRecentProjects(knownRoot: root);
        } catch (error) {
          appLog('warn', 'project_state', 'loadRecentProjects 忽略了错误: $error');
          continue;
        }
        for (final project in projects) {
          final projectRoot = project['project_root']?.toString();
          if (projectRoot == null || projectRoot.isEmpty) continue;
          final identity =
              project['canonical_project_root']?.toString() ??
              canonicalProjectPath(projectRoot);
          final key = Platform.isWindows ? identity.toLowerCase() : identity;
          // An old resolved history entry cannot prove independent discovery.
          final priority = project['project_path_redirected'] == true
              ? 1
              : (trustedRoots.contains(root) ? 2 : 0);
          final previous = projectsByPath[key];
          if (previous == null || priority > previous.priority) {
            projectsByPath[key] = (project: project, priority: priority);
          }
        }
        if (_disposed || generation != _recentLoadGeneration) return;
      }
      final projects = [
        for (final entry in projectsByPath.values)
          if (entry.priority == 0)
            {...entry.project, 'project_origin_unverified': true}
          else
            entry.project,
      ]..sort(
        (a, b) => (b['last_modified_at']?.toString() ?? '').compareTo(
          a['last_modified_at']?.toString() ?? '',
        ),
      );
      state = state.copyWith(recentProjects: projects.take(20).toList());
      appLog('info', 'home', '最近项目加载结束 共=${state.recentProjects.length}');
    } catch (error) {
      if (!_disposed && generation == _recentLoadGeneration) {
        state = state.copyWith(recentError: error.toString());
      }
      appLog('warn', 'home', '最近项目加载失败: $error');
    } finally {
      if (!_disposed && generation == _recentLoadGeneration) {
        state = state.copyWith(recentLoading: false);
      }
    }
  }

  static bool _segmentSourceMissing(Map item) {
    return item['source_exists'] == false;
  }

  void _applyVideoContext(JsonMap payload) {
    final queue = (payload['analysis_queue'] as Map?)?.cast<String, dynamic>();
    state = state.copyWith(
      videos: ((payload['videos'] as List?) ?? const <dynamic>[])
          .whereType<Map>()
          .map((item) => item.cast<String, dynamic>())
          .toList(),
      analysisQueue: [
        for (final id in (queue?['video_ids'] as List?) ?? const <dynamic>[])
          id.toString(),
      ],
      queueBeforeSeconds: (queue?['before_seconds'] as num?)?.toDouble() ?? 3,
      queueAfterSeconds: (queue?['after_seconds'] as num?)?.toDouble() ?? 1,
    );
  }

  /// 重新读取各段视频的篮筐、分析状态和排队记录，不改变当前操作的视频段。
  Future<void> refreshVideos() async {
    final session = ref.read(projectSessionProvider);
    final root = session.projectRoot;
    if (root == null) return;
    final generation = _projectLoadGeneration;
    final payload = await session.engine.openProject(projectRoot: root);
    if (_disposed || generation != _projectLoadGeneration) return;
    _applyVideoContext(payload);
  }

  /// 切换当前操作的视频段：导入页设置它的篮筐，审核页播放它的原视频。
  void activateVideo(String videoId) {
    if (state.video?['id']?.toString() == videoId) return;
    appLog('info', 'video', '切换视频 id=$videoId');
    final summary = state.videos.cast<JsonMap?>().firstWhere(
      (video) => video?['id']?.toString() == videoId,
      orElse: () => null,
    );
    if (summary == null) return;
    ref.read(projectSessionProvider).setActiveVideo(videoId);
    final video = <String, dynamic>{
      for (final entry in summary.entries)
        if (!const {
          'roi',
          'analysis_job',
          'candidate_count',
        }.contains(entry.key))
          entry.key: entry.value,
    };
    final roi = (summary['roi'] as Map?)?.cast<String, dynamic>();
    final calibration = (roi?['calibration'] as Map?)?.cast<String, dynamic>();
    final net = calibration?['net_roi'];
    final hoop = calibration?['hoop_bbox'];
    state = state.copyWith(
      video: video,
      videoPath: summary['source_exists'] == false
          ? null
          : _playbackVideoPath(video),
      reviewVideoPath: null,
      previewPath: null,
      previewTimeMs: _previewTimeForVideo(video),
      previewRefreshing: false,
      suggestedRoi: roi == null ? null : _normalizeRoi(roi, video),
      netRoi: net is Map
          ? _normalizeRoi(net.cast<String, dynamic>(), video)
          : null,
      hoopBbox: hoop is List ? _normalizeBbox(hoop, video) : null,
      roiSource: roi == null
          ? null
          : calibration?['source']?.toString() ?? 'manual',
      roiConfidence: (calibration?['confidence'] as num?)?.toDouble(),
      roiSuggestionError: null,
    );
  }

  /// 用多段视频新建一个项目：最早录制的一段建项目，其余按顺序追加。
  Future<void> createProjectFromVideos(List<String> paths) async {
    if (paths.length < 2) {
      if (paths.isNotEmpty) await selectVideo(paths.single);
      return;
    }
    final session = ref.read(projectSessionProvider);
    final inspected = <JsonMap>[];
    try {
      await ref.read(engineBootstrapProvider.notifier).ensure();
      for (final path in paths) {
        final payload = await session.inspectVideo(videoPath: path);
        inspected.add(
          (payload['video'] as Map?)?.cast<String, dynamic>() ?? payload,
        );
      }
    } catch (error) {
      _pushNotice(error.toString(), NoticeSeverity.error);
      return;
    }
    inspected.sort(compareByRecordingTime);
    final ordered = [
      for (final video in inspected) video['source_path'].toString(),
    ];
    final previousVideo = state.video;
    final previousGeneration = _projectLoadGeneration;
    await selectVideo(ordered.first);
    if (_projectLoadGeneration != previousGeneration + 1 ||
        identical(state.video, previousVideo) ||
        state.video?['source_path']?.toString() != ordered.first) {
      return;
    }
    final first = state.videos.firstOrNull;
    if (first == null) return;
    await _runBusy(() async {
      await _calibrateAddedVideo(first, null);
      await refreshVideos();
    }, busyMessage: '正在识别第 1 段的篮筐…');
    await addVideos(ordered.skip(1).toList());
  }

  /// 把多段视频追加到当前项目，按录制时间排序；每段自动设置篮筐：
  /// 和上一段连续录制的沿用上一段，否则自动识别，可信度不够的留给用户确认。
  Future<void> addVideos(List<String> paths) async {
    var added = 0;
    await _runBusy(() async {
      final session = ref.read(projectSessionProvider);
      final existing = {
        for (final video in state.videos) video['source_path']?.toString(),
      };
      final inspected = <JsonMap>[];
      for (final path in paths) {
        final payload = await session.inspectVideo(videoPath: path);
        final metadata =
            (payload['video'] as Map?)?.cast<String, dynamic>() ?? payload;
        final source = metadata['source_path']?.toString();
        if (existing.add(source)) inspected.add(metadata);
      }
      inspected.sort(compareByRecordingTime);
      for (final (index, metadata) in inspected.indexed) {
        state = state.copyWith(
          busyMessage: '正在添加第 ${index + 1}/${inspected.length} 段视频…',
        );
        final previous = state.videos.isEmpty ? null : state.videos.last;
        final linked = await session.addVideo(
          metadata['source_path'].toString(),
        );
        final video = (linked['video'] as Map).cast<String, dynamic>();
        await _calibrateAddedVideo(video, previous);
        await refreshVideos();
        added++;
      }
    }, busyMessage: '正在添加视频…');
    if (added > 0) _pushNotice('已添加 $added 段视频', NoticeSeverity.success);
  }

  Future<void> _calibrateAddedVideo(JsonMap video, JsonMap? previous) async {
    final session = ref.read(projectSessionProvider);
    final videoId = video['id'].toString();
    final previousRoi = (previous?['roi'] as Map?)?.cast<String, dynamic>();
    if (previous != null &&
        previousRoi != null &&
        continuesRecording(previous, video)) {
      await session.saveRoi(
        videoId: videoId,
        x1: previousRoi['x1'] as num,
        y1: previousRoi['y1'] as num,
        x2: previousRoi['x2'] as num,
        y2: previousRoi['y2'] as num,
        calibration: {
          ...?(previousRoi['calibration'] as Map?)?.cast<String, dynamic>(),
          'source': 'reused',
          'reused_from': previous['id'],
        },
      );
      return;
    }
    final JsonMap suggestion;
    try {
      suggestion = await session.suggestRoi(
        videoId: videoId,
        startMs: 0,
        duration: 20,
        sampleFps: 1,
        maxSamples: 12,
        confidence: 0.05,
      );
    } catch (error) {
      appLog('warn', 'project_state', '_calibrateAddedVideo 忽略了错误: $error');
      // 自动识别失败的段留给用户手动框选。
      return;
    }
    final roi = (suggestion['roi'] as Map?)?.cast<String, dynamic>();
    final calibration = (suggestion['calibration'] as Map?)
        ?.cast<String, dynamic>();
    if (roi == null || calibration == null) return;
    final width = (video['width'] as num?)?.toDouble() ?? 0;
    final height = (video['height'] as num?)?.toDouble() ?? 0;
    final hoop = calibration['hoop_bbox'];
    final net = recommendedNetRoi(
      _normalizeRoi(roi, video),
      hoop is List ? _normalizeBbox(hoop, video) : null,
    );
    await session.saveRoi(
      videoId: videoId,
      x1: roi['x1'] as num,
      y1: roi['y1'] as num,
      x2: roi['x2'] as num,
      y2: roi['y2'] as num,
      // 可信度不够的识别结果也先存下，打开确认时框已画好，但不参与排队。
      calibration: {
        ...calibration,
        'source': reliableRoiSuggestion(calibration) ? 'auto' : 'suggested',
        if (net != null)
          'net_roi': {
            'x1': net.left * width,
            'y1': net.top * height,
            'x2': net.right * width,
            'y2': net.bottom * height,
          },
      },
    );
  }

  /// 确认某段的篮筐后，后面连续录制、还没确认过的段沿用这一段的篮筐。
  Future<void> propagateHoopToFollowingParts(String videoId) async {
    await refreshVideos();
    final videos = state.videos;
    final index = videos.indexWhere((video) => video['id'] == videoId);
    if (index < 0) return;
    final session = ref.read(projectSessionProvider);
    var previous = videos[index];
    for (final next in videos.skip(index + 1)) {
      final source = ((next['roi'] as Map?)?['calibration'] as Map?)?['source'];
      final replaceable =
          next['roi'] == null || source == 'suggested' || source == 'reused';
      final roi = (previous['roi'] as Map?)?.cast<String, dynamic>();
      if (roi == null || !replaceable || !continuesRecording(previous, next)) {
        break;
      }
      final calibration = {
        ...?(roi['calibration'] as Map?)?.cast<String, dynamic>(),
        'source': 'reused',
        'reused_from': previous['id'],
      };
      await session.saveRoi(
        videoId: next['id'].toString(),
        x1: roi['x1'] as num,
        y1: roi['y1'] as num,
        x2: roi['x2'] as num,
        y2: roi['y2'] as num,
        calibration: calibration,
      );
      previous = {
        ...next,
        'roi': {...roi, 'calibration': calibration},
      };
    }
    await refreshVideos();
  }

  Future<void> reorderVideos(List<String> videoIds) async {
    await _runBusy(() async {
      final generation = _projectLoadGeneration;
      await ref.read(projectSessionProvider).reorderVideos(videoIds);
      await refreshVideos();
      await refreshCandidates(generation: generation);
    }, busyMessage: '正在调整视频顺序…');
  }

  /// 把篮筐已设置、还没分析完成的视频段按顺序排队，依次分析。
  Future<void> startAnalysisQueue({
    required double beforeSeconds,
    required double afterSeconds,
    AnalysisPrepareOptions prepareOptions = const AnalysisPrepareOptions(),
  }) async {
    if (state.analysisRunning || state.analysisQueueSettling || state.preparationActive) return;
    appLog(
      'info',
      'analysis',
      '开始排队分析多段视频 before=${beforeSeconds}s after=${afterSeconds}s',
    );
    _queueOutcomes.clear();
    final missingSegments = <int>[];
    final videoIds = <String>[];
    for (final (index, video) in state.videos.indexed) {
      switch (segmentQueueStatus(video)) {
        case SegmentQueueStatus.ready:
          videoIds.add(video['id'].toString());
        case SegmentQueueStatus.sourceMissing:
          missingSegments.add(index + 1);
        case SegmentQueueStatus.completed || SegmentQueueStatus.needsHoop:
          break;
      }
    }
    if (missingSegments.isNotEmpty) {
      _pushNotice(
        '第 ${missingSegments.join('、')} 段的原视频找不到，已跳过；请在导入页重新定位后再分析',
        NoticeSeverity.warning,
      );
    }
    if (videoIds.isEmpty) {
      if (missingSegments.isEmpty) {
        _pushNotice('没有需要分析的视频段', NoticeSeverity.info);
      }
      return;
    }
    if (prepareOptions.enabled) {
      await _runBusy(() async {
        await flushReviewQueue();
        await ref.read(engineBootstrapProvider.notifier).ensure();
        final session = ref.read(projectSessionProvider);
        final result = await session.startAnalysis(
          videoId: videoIds.first,
          mode: state.analysisMode,
          sampleFps: 10,
          beforeSeconds: beforeSeconds,
          afterSeconds: afterSeconds,
          prepareOptions: prepareOptions,
          prepareVideoIds: videoIds,
        );
        _trackPreparation(session.snapshot(), result);
      });
      return;
    }
    await _saveAnalysisQueue(
      videoIds,
      beforeSeconds: beforeSeconds,
      afterSeconds: afterSeconds,
    );
    state = state.copyWith(queuePaused: false);
    await _startNextQueued();
  }

  Future<void> pauseAnalysisQueue() async {
    appLog('info', 'analysis', '队列 暂停 剩余=${state.analysisQueue.length}');
    state = state.copyWith(queuePaused: true);
  }

  Future<void> resumeAnalysisQueue() async {
    appLog('info', 'analysis', '队列 继续 剩余=${state.analysisQueue.length}');
    state = state.copyWith(queuePaused: false);
    await _advanceAnalysisQueue();
  }

  /// 从队列移除还没开始的视频段；正在分析的那段需要先取消。
  Future<void> removeFromAnalysisQueue(String videoId) async {
    if (state.analysisRunning && state.analysisQueue.firstOrNull == videoId) {
      return;
    }
    appLog(
      'info',
      'analysis',
      '队列 移除 id=$videoId 剩余=${state.analysisQueue.length - 1}',
    );
    await _saveAnalysisQueue([
      for (final id in state.analysisQueue)
        if (id != videoId) id,
    ]);
  }

  Future<void> _saveAnalysisQueue(
    List<String> videoIds, {
    double? beforeSeconds,
    double? afterSeconds,
  }) async {
    final before = beforeSeconds ?? state.queueBeforeSeconds;
    final after = afterSeconds ?? state.queueAfterSeconds;
    final generation = _projectLoadGeneration;
    await ref
        .read(projectSessionProvider)
        .setAnalysisQueue(videoIds, beforeSeconds: before, afterSeconds: after);
    if (_disposed || generation != _projectLoadGeneration) return;
    state = state.copyWith(
      analysisQueue: videoIds,
      queueBeforeSeconds: before,
      queueAfterSeconds: after,
    );
  }

  Future<void> _startNextQueued() async {
    if (_disposed ||
        state.queuePaused ||
        state.analysisQueue.isEmpty ||
        state.analysisRunning ||
        _isActiveJob(state.exportJob)) {
      return;
    }
    final videoId = state.analysisQueue.first;
    final segment = state.segmentOf(videoId);
    var started = false;
    await _runBusy(() async {
      await ref.read(engineBootstrapProvider.notifier).ensure();
      final session = ref.read(projectSessionProvider);
      // 关掉应用再打开时，中断的那段只剩一条待恢复的任务，取消后重新开始。
      for (final job in await session.getActiveJobs()) {
        if (job['recovery_state'] == 'worker_attached') {
          state = state.copyWith(job: job);
          started = true;
          return;
        }
        await session.cancelJob(jobId: job['id'].toString());
      }
      final result = await session.startAnalysis(
        videoId: videoId,
        mode: state.analysisMode,
        sampleFps: 10,
        beforeSeconds: state.queueBeforeSeconds,
        afterSeconds: state.queueAfterSeconds,
      );
      state = state.copyWith(
        job: {
          ...?(result['job'] as Map?)?.cast<String, dynamic>(),
          'video_id': videoId,
        },
      );
      started = true;
    }, busyMessage: segment == null ? '正在启动分析…' : '正在启动第 $segment 段分析…');
    if (!started) {
      state = state.copyWith(queuePaused: true);
      return;
    }
    final jobId = state.job?['id'];
    if (jobId is String) unawaited(pollJob(jobId));
  }

  /// 换段与恢复共用一次出队：失败也出队，取消的段留在原处等待继续。
  Future<void> _advanceAnalysisQueue({JsonMap? terminalJob}) async {
    if (terminalJob == null &&
        (state.queuePaused ||
            state.analysisQueueSettling ||
            state.analysisRunning ||
            state.analysisQueue.isEmpty)) {
      return;
    }
    if (terminalJob != null) {
      _queueOutcomes[terminalJob['video_id'].toString()] =
          terminalJob['state'].toString();
      if (terminalJob['state'] == 'cancelled') {
        state = state.copyWith(queuePaused: true);
      }
    }
    // 重开时以各段保存的任务状态为准；当前会话里刚收到的终态比段列表新。
    final queued = state.analysisQueue.toSet();
    for (final video in state.videos) {
      final id = video['id'].toString();
      if (queued.contains(id) &&
          segmentQueueStatus(video) == SegmentQueueStatus.completed) {
        _queueOutcomes.putIfAbsent(id, () => 'completed');
      }
    }
    bool finished(String id) =>
        _queueOutcomes[id] == 'completed' || _queueOutcomes[id] == 'failed';
    final needsSave = queued.any(finished);
    if (terminalJob == null && !needsSave) {
      await _startNextQueued();
      return;
    }
    final generation = _projectLoadGeneration;
    bool stale() => _disposed || generation != _projectLoadGeneration;
    state = state.copyWith(analysisQueueSettling: true);
    try {
      if (needsSave) {
        await retryWhileProjectBusy(
          'set_analysis_queue',
          () => _saveAnalysisQueue([
            for (final id in state.analysisQueue)
              if (!finished(id)) id,
          ]),
          isCancelled: stale,
        );
      }
      if (stale()) return;
      try {
        await refreshVideos();
      } on EngineException catch (error) {
        if (error.code != 'PROJECT_BUSY' || !error.message.contains('正在导出')) {
          rethrow;
        }
        if (stale()) return;
        // 队列已经保存。等占用项目的导出结束，只补刷新，不重复出队。
        await _pollingExports[state.exportJob?['id']]?.future;
        if (stale()) return;
        await refreshVideos();
      }
      if (stale()) return;
      await _continueAfterQueueSave();
    } catch (error) {
      if (stale()) return;
      state = state.copyWith(queuePaused: true);
      _pushNotice(
        error is EngineException && error.code == 'PROJECT_BUSY'
            ? error.message
            : error,
        NoticeSeverity.error,
      );
    } finally {
      if (!stale()) _endQueueSettling();
    }
  }

  Future<void> _continueAfterQueueSave() async {
    if (state.exportQueued) {
      final export = _queuedExport;
      _queuedExport = null;
      state = state.copyWith(exportQueued: false);
      if (export != null) await export();
      return;
    }
    if (state.analysisQueue.isEmpty) {
      final allCompleted =
          _queueOutcomes.isNotEmpty &&
          _queueOutcomes.values.every((outcome) => outcome == 'completed');
      _queueOutcomes.clear();
      if (allCompleted &&
          state.videos.every(
            (video) =>
                (video['analysis_job'] as Map?)?['state'] == 'completed',
          )) {
        _pushNotice('全部视频段分析完成', NoticeSeverity.success);
      } else if (allCompleted) {
        _pushNotice('本轮分析完成，列表里还有没分析的段', NoticeSeverity.success);
      } else {
        _pushNotice('分析队列已结束，有视频段没有分析成功，请在列表里查看', NoticeSeverity.warning);
      }
      state = state.copyWith(
        queueFinishedCount: state.queueFinishedCount + 1,
        lastQueueAllCompleted: allCompleted,
      );
    }
    await _startNextQueued();
  }

  void _endQueueSettling() {
    if (!_disposed && state.analysisQueueSettling) {
      state = state.copyWith(analysisQueueSettling: false);
    }
  }

  Future<bool> saveRoi(
    Rect normalized, {
    Rect? netRoi,
    bool showNotice = true,
  }) async {
    var saved = false;
    await _runBusy(() async {
      final video = state.video;
      if (video == null) throw const SessionStateException('视频元数据尚未准备好');
      final width = (video['width'] as num?)?.toDouble() ?? 0;
      final height = (video['height'] as num?)?.toDouble() ?? 0;
      if (width <= 0 || height <= 0) {
        throw const SessionStateException('视频分辨率无效');
      }
      final calibration = <String, dynamic>{'source': 'manual'};
      final hoopBbox = state.hoopBbox;
      if (hoopBbox != null) {
        calibration['hoop_bbox'] = <double>[
          hoopBbox.left * width,
          hoopBbox.top * height,
          hoopBbox.right * width,
          hoopBbox.bottom * height,
        ];
      }
      if (netRoi != null) {
        calibration['net_roi'] = <String, double>{
          'x1': netRoi.left * width,
          'y1': netRoi.top * height,
          'x2': netRoi.right * width,
          'y2': netRoi.bottom * height,
        };
      }
      await ref
          .read(projectSessionProvider)
          .saveRoi(
            x1: normalized.left * width,
            y1: normalized.top * height,
            x2: normalized.right * width,
            y2: normalized.bottom * height,
            calibration: calibration,
          );
      state = state.copyWith(
        roiSource: 'manual',
        netRoi: netRoi,
        roiConfidence: null,
        roiSuggestionError: null,
      );
      saved = true;
    }, successMessage: showNotice ? '篮筐区域已保存' : null);
    return saved;
  }

  Future<bool> saveAnalysisRange(
    int startMs,
    int endMs, {
    bool showNotice = true,
  }) async {
    var saved = false;
    await _runBusy(() async {
      final result = await ref
          .read(projectSessionProvider)
          .setAnalysisRange(startMs: startMs, endMs: endMs);
      final video = (result['video'] as Map?)?.cast<String, dynamic>();
      if (video != null) {
        state = state.copyWith(video: video, statistics: null);
      }
      saved = true;
    }, successMessage: showNotice ? '分析范围已保存' : null);
    return saved;
  }

  /// 在后台静默刷新静帧预览（不影响实时播放器，不主动制造写锁冲突）。
  void refreshPreviewInBackground({String? videoId, int? timeMs}) {
    final targetVideoId = videoId ?? state.video?['id']?.toString();
    if (_disposed || targetVideoId == null || targetVideoId.isEmpty) return;
    final generation = _projectLoadGeneration;
    final session = ref.read(projectSessionProvider);
    final targetTimeMs = timeMs ?? state.previewTimeMs;
    unawaited(
      session
          .extractPreview(videoId: targetVideoId, timeMs: targetTimeMs)
          .then((preview) {
            if (_disposed ||
                generation != _projectLoadGeneration ||
                state.video?['id']?.toString() != targetVideoId) {
              return;
            }
            final path = preview['path']?.toString();
            if (path != null && path.isNotEmpty) {
              state = state.copyWith(previewPath: path);
            }
          })
          .catchError((Object error) {
            appLog('warn', 'import', '旋转后刷新静帧预览失败: $error');
          }),
    );
  }

  /// 按当前视频方向执行一次自动识别篮筐（不占用全局 busy，仅置 roiDetecting）。
  Future<bool> suggestRoiForCurrentVideo({int? startMs}) async {
    final video = state.video;
    final videoId = video?['id']?.toString();
    if (_disposed ||
        video == null ||
        videoId == null ||
        videoId.isEmpty ||
        state.roiDetecting ||
        state.busy ||
        state.analysisRunning ||
        state.exportRunning) {
      return false;
    }
    final generation = _projectLoadGeneration;
    final expectedRotation = videoUserRotation(video);
    final duration = (video['duration_ms'] as num?)?.toInt() ?? 1001;
    final effectiveStartMs =
        startMs ?? (video['analysis_start_ms'] as num?)?.toInt() ?? 0;
    state = state.copyWith(
      roiDetecting: true,
      roiSuggestionError: null,
      busyMessage: '正在识别篮筐区域…',
    );
    final roiWatch = Stopwatch()..start();
    appLog(
      'info',
      'import',
      '自动识别篮筐 开始 video=$videoId user_rotation=$expectedRotation',
    );
    Rect? suggestedRoi;
    Rect? hoopBbox;
    String? roiSource;
    var previewTimeMs = state.previewTimeMs;
    String? roiSuggestionError;
    double? roiConfidence;
    try {
      final session = ref.read(projectSessionProvider);
      final suggestion = await retryWhileProjectBusy(
        'suggest_roi',
        () => session.suggestRoi(
          videoId: videoId,
          startMs: effectiveStartMs,
          duration: 20,
          sampleFps: 1,
          maxSamples: 12,
          confidence: 0.05,
        ),
        delays: workflowDraftBusyRetryDelays,
        isCancelled: () =>
            _disposed ||
            generation != _projectLoadGeneration ||
            state.video?['id']?.toString() != videoId ||
            videoUserRotation(state.video) != expectedRotation,
      );
      if (_disposed ||
          generation != _projectLoadGeneration ||
          state.video?['id']?.toString() != videoId ||
          videoUserRotation(state.video) != expectedRotation) {
        return false;
      }
      final latestVideo = state.video ?? video;
      final roi = (suggestion['roi'] as Map?)?.cast<String, dynamic>();
      if (roi != null) {
        suggestedRoi = _normalizeRoi(roi, latestVideo);
        final calibration = (suggestion['calibration'] as Map?)
            ?.cast<String, dynamic>();
        final rawHoopBbox = calibration?['hoop_bbox'];
        if (rawHoopBbox is List) {
          hoopBbox = _normalizeBbox(rawHoopBbox, latestVideo);
        }
        roiSource = 'auto';
        roiConfidence = (calibration?['confidence'] as num?)?.toDouble();
        previewTimeMs =
            ((suggestion['preview_time_ms'] as num?)?.toInt() ?? previewTimeMs)
                .clamp(0, duration > 0 ? duration : 0)
                .toInt();
      }
    } catch (error) {
      roiSuggestionError = error.toString();
    } finally {
      if (!_disposed &&
          generation == _projectLoadGeneration &&
          state.video?['id']?.toString() == videoId) {
        state = state.copyWith(
          roiDetecting: false,
          busyMessage: state.busy ? state.busyMessage : null,
        );
      }
    }
    if (_disposed ||
        generation != _projectLoadGeneration ||
        state.video?['id']?.toString() != videoId ||
        videoUserRotation(state.video) != expectedRotation) {
      return false;
    }
    if (suggestedRoi != null) {
      state = state.copyWith(
        previewTimeMs: previewTimeMs,
        suggestedRoi: suggestedRoi,
        netRoi: null,
        hoopBbox: hoopBbox,
        roiSource: roiSource,
        roiConfidence: roiConfidence,
        roiSuggestionError: null,
      );
      refreshPreviewInBackground(videoId: videoId, timeMs: previewTimeMs);
    } else if (roiSuggestionError != null) {
      state = state.copyWith(roiSuggestionError: roiSuggestionError);
    }
    appLog(
      roiSuggestionError == null ? 'info' : 'warn',
      'import',
      '自动识别篮筐 结果=${suggestedRoi == null ? '未识别' : '成功'} '
          '来源=${roiSource ?? 'manual'} '
          '置信度=${roiConfidence == null ? '-' : roiConfidence.toStringAsFixed(3)} '
          '用时=${roiWatch.elapsedMilliseconds}ms'
          '${roiSuggestionError == null ? '' : ' 错误=$roiSuggestionError'}',
    );
    return suggestedRoi != null;
  }

  /// 顺时针旋转当前选中视频 90°（0°/90°/180°/270° 循环，不修改原视频文件）。
  Future<
    ({
      JsonMap video,
      int userRotation,
      bool roiCleared,
      int candidatesCleared,
    })?
  >
  rotateCurrentVideo({
    bool clearAnalysis = false,
    bool refreshPreview = true,
  }) async {
    final current = state.video;
    final videoId = current?['id']?.toString();
    if (current == null || videoId == null || videoId.isEmpty) return null;
    final nextRotation = nextUserRotation(videoUserRotation(current));
    final generation = _projectLoadGeneration;
    ({
      JsonMap video,
      int userRotation,
      bool roiCleared,
      int candidatesCleared,
    })?
    outcome;
    await _runBusy(() async {
      await flushReviewQueue();
      if (_disposed || generation != _projectLoadGeneration) return;
      final session = ref.read(projectSessionProvider);
      final result = await session.setVideoUserRotation(
        videoId: videoId,
        userRotation: nextRotation,
        clearAnalysis: clearAnalysis,
      );
      if (_disposed || generation != _projectLoadGeneration) return;
      final updated = (result['video'] as Map?)?.cast<String, dynamic>();
      if (updated == null) return;
      final roiCleared = result['roi_cleared'] == true;
      final candidatesCleared =
          (result['candidates_cleared'] as num?)?.toInt() ?? 0;
      final nextStats = (result['statistics'] as Map?)?.cast<String, dynamic>();
      final nextVideos = [
        for (final item in state.videos)
          if (item['id']?.toString() == videoId)
            <String, dynamic>{
              ...item,
              ...updated,
              'roi': null,
              if (candidatesCleared > 0) 'candidate_count': 0,
            }
          else
            item,
      ];
      final nextCandidates = candidatesCleared > 0
          ? state.candidates
                .where((item) => item['video_id']?.toString() != videoId)
                .toList()
          : state.candidates;
      final clearCurrentJob =
          candidatesCleared > 0 && state.job?['video_id']?.toString() == videoId;
      state = state.copyWith(
        video: updated,
        videos: nextVideos,
        suggestedRoi: null,
        netRoi: null,
        hoopBbox: null,
        roiSource: null,
        roiConfidence: null,
        roiSuggestionError: null,
        previewPath: null,
        candidates: nextCandidates,
        statistics: nextStats ?? state.statistics,
        job: clearCurrentJob ? null : state.job,
        analysisResultRevision: candidatesCleared > 0
            ? state.analysisResultRevision + 1
            : state.analysisResultRevision,
      );
      outcome = (
        video: updated,
        userRotation: videoUserRotation(updated),
        roiCleared: roiCleared,
        candidatesCleared: candidatesCleared,
      );
      if (refreshPreview) {
        refreshPreviewInBackground(videoId: videoId, timeMs: state.previewTimeMs);
      }
    });
    return outcome;
  }

  /// 等价 app.dart:_startAnalysis(445)。
  Future<bool> startAnalysis({
    bool replaceRecoverable = false,
    String? mode,
    double? beforeSeconds,
    double? afterSeconds,
    AnalysisPrepareOptions prepareOptions = const AnalysisPrepareOptions(),
  }) async {
    if (state.preparationActive) return false;
    var started = false;
    final requestedMode = mode == 'fast' || mode == 'standard'
        ? mode
        : state.analysisMode;
    appLog(
      'info',
      'analysis',
      '开始分析 mode=$requestedMode before=${beforeSeconds}s after=${afterSeconds}s '
          'video=${state.video?['width']}x${state.video?['height']} '
          'fps=${state.video?['fps']} duration_ms=${state.video?['duration_ms']}',
    );
    await _runBusy(() async {
      await flushReviewQueue();
      await ref.read(engineBootstrapProvider.notifier).ensure();
      final session = ref.read(projectSessionProvider);
      final activeJobs = await session.getActiveJobs();
      if (activeJobs.isNotEmpty) {
        final active = activeJobs.last;
        final activeId = active['id'];
        if (replaceRecoverable &&
            active['recoverable'] == true &&
            activeId is String) {
          final result = await session.retryAnalysis(
            jobId: activeId,
            mode: requestedMode,
            sampleFps: 10,
            beforeSeconds: beforeSeconds,
            afterSeconds: afterSeconds,
          );
          state = state.copyWith(
            job: (result['job'] as Map?)?.cast<String, dynamic>(),
            analysisMode: requestedMode,
          );
          started = true;
          _pushNotice('已重新开始分析', NoticeSeverity.success);
          final newJobId = state.job?['id'];
          if (newJobId is String) unawaited(pollJob(newJobId));
          return;
        }
        state = state.copyWith(job: active);
        started = true;
        if (active['recovery_state'] == 'worker_attached') {
          final jobId = active['id'];
          if (jobId is String) unawaited(pollJob(jobId));
        }
        return;
      }
      final result = await session.startAnalysis(
        mode: requestedMode,
        sampleFps: 10,
        beforeSeconds: beforeSeconds ?? 3,
        afterSeconds: afterSeconds ?? 1,
        prepareOptions: prepareOptions,
      );
      if (prepareOptions.enabled) {
        _trackPreparation(session.snapshot(), result);
        started = true;
        return;
      }
      state = state.copyWith(
        job: (result['job'] as Map?)?.cast<String, dynamic>(),
        analysisMode: requestedMode,
      );
      started = true;
      _pushNotice('分析已开始，完成后会显示候选片段', NoticeSeverity.success);
      final jobId = state.job?['id'];
      if (jobId is! String) return;
      unawaited(pollJob(jobId));
    }, busyMessage: '正在启动分析…');
    return started;
  }

  void _trackPreparation(ProjectSessionScope scope, JsonMap result) {
    final job = (result['job'] as Map).cast<String, dynamic>();
    state = state.copyWith(analysisPrepare: job);
    unawaited(_pollPreparation(scope, job));
  }

  Future<void> _pollPreparation(ProjectSessionScope scope, JsonMap initial) async {
    final poll = ++_preparationPoll;
    final generation = _projectLoadGeneration;
    final id = initial['id'] as String;
    bool stale() => _disposed || poll != _preparationPoll || generation != _projectLoadGeneration;
    int position(JsonMap job) => (job['checkpoint'] as Map?)?['video_index'] as int? ?? 0;
    var completedVideos = position(initial);
    try {
      await for (final result in scope.pollJob(jobId: id)) {
        if (stale()) return;
        final next = (result['job'] as Map).cast<String, dynamic>();
        final child = (next['child'] as Map?)?.cast<String, dynamic>();
        final terminal = !_isActiveJob(next);
        final analysisChanged = position(next) != completedVideos;
        final currentAnalysis = child?['type'] == 'analysis' ? child : null;
        state = state.copyWith(
          analysisPrepare: next,
          job: currentAnalysis ?? (state.analysisRunning ? null : state.job),
        );
        if (analysisChanged) {
          completedVideos = position(next);
          await refreshCandidates(generation: generation, scope: scope,
              pauseReviewAfterAnalysis: true);
          if (stale()) return;
        }
        if (analysisChanged || terminal) {
          await refreshVideos();
        }
        if (terminal || next['recoverable'] == true) return;
      }
    } catch (error) {
      if (stale()) return;
      state = state.copyWith(analysisPrepare: {...?state.analysisPrepare, 'recoverable': true});
      _pushNotice(error, NoticeSeverity.error);
    }
  }

  Future<void> updatePreparation(String action, {String? stage}) async {
    final id = state.analysisPrepare?['id'];
    final scope = _captureScope();
    if (id is! String || scope == null) return;
    final generation = _projectLoadGeneration;
    await _runBusy(() async {
      await flushReviewQueue();
      await ref.read(engineBootstrapProvider.notifier).ensure();
      final result = switch (action) {
        'cancel' => await scope.cancelJob(jobId: id),
        'pause' => await scope.engine.pauseAnalysisPrepare(projectRoot: scope.projectRoot, jobId: id),
        _ => await scope.engine.resumeAnalysisPrepare(projectRoot: scope.projectRoot, jobId: id, stage: stage),
      };
      if (_disposed || generation != _projectLoadGeneration) return;
      _trackPreparation(scope, result);
    });
  }

  Future<bool> _restoreAttachedAnalysis(
    ProjectSessionScope scope, {
    String? preferredJobId,
  }) async {
    final activeJobs = await scope.getActiveJobs();
    JsonMap? attached;
    for (final candidate in activeJobs) {
      if (candidate['recovery_state'] == 'worker_attached' &&
          (preferredJobId == null ||
              candidate['id']?.toString() == preferredJobId)) {
        attached = candidate;
        break;
      }
    }
    if (attached == null) return false;
    state = state.copyWith(job: attached);
    _pushNotice('分析任务仍在运行，已恢复状态监听', NoticeSeverity.info);
    return true;
  }

  /// 等价 app.dart:_pollJob(476)。Stream 监听逻辑原样迁移。
  Future<void> pollJob(String jobId, {ProjectSessionScope? scope}) async {
    if (_disposed || !_pollingJobIds.add(jobId)) return;
    final projectGeneration = _projectLoadGeneration;
    final requestScope = scope ?? _captureScope();
    if (requestScope == null) {
      _pollingJobIds.remove(jobId);
      return;
    }
    var resumedAfterTransportError = false;
    var settling = false;
    try {
      var refreshed = false;
      await for (final payload in requestScope.pollJob(jobId: jobId)) {
        if (_disposed || projectGeneration != _projectLoadGeneration) return;
        final nextJob = (payload['job'] as Map?)?.cast<String, dynamic>();
        final previousState = state.job?['state']?.toString();
        state = state.copyWith(job: nextJob);
        final nextState = nextJob?['state']?.toString();
        final terminal =
            nextState == 'completed' ||
            nextState == 'failed' ||
            nextState == 'cancelled';
        if (terminal &&
            nextState != previousState &&
            state.analysisQueue.isNotEmpty &&
            state.analysisQueue.firstOrNull ==
                nextJob?['video_id']?.toString()) {
          settling = true;
          state = state.copyWith(analysisQueueSettling: true);
        }
        if (terminal && !refreshed) {
          await refreshCandidates(
            generation: projectGeneration,
            scope: requestScope,
            pauseReviewAfterAnalysis: nextState == 'completed',
          );
          if (_disposed || projectGeneration != _projectLoadGeneration) return;
          await refreshStatistics(
            generation: projectGeneration,
            scope: requestScope,
          );
          refreshed = true;
        }
        if (_disposed || projectGeneration != _projectLoadGeneration) return;
        if (settling) {
          // 推进队列接手，由它在下一段开始或队列停下后清掉 analysisQueueSettling。
          settling = false;
          unawaited(_advanceAnalysisQueue(terminalJob: nextJob));
        }
        if (nextState != previousState) {
          appLog(
            nextState == 'failed' ? 'error' : 'info',
            'analysis',
            '分析任务状态 $previousState → $nextState job=$jobId '
                'stage=${nextJob?['stage']} code=${nextJob?['error_code']} '
                'msg=${nextJob?['error_message']}',
          );
          final segment = state.segmentOf(nextJob?['video_id']?.toString());
          if (nextState == 'completed') {
            // 界面侧汇总：引擎已经记了内部阶段耗时，这里只补用户看到的候选数与模式。
            appLog(
              'info',
              'analysis',
              '分析完成 候选=${state.candidates.length} 模式=${state.analysisMode} '
                  'job=$jobId segment=${segment ?? '-'}',
            );
          }
          if (nextState == 'completed' && segment != null) {
            _pushNotice('第 $segment 段分析完成', NoticeSeverity.success);
          } else if (nextState == 'completed') {
            _pushNotice('分析完成，候选片段已准备好', NoticeSeverity.success);
          } else if (nextState == 'cancelled') {
            _pushNotice('分析已取消', NoticeSeverity.success);
          } else if (nextState == 'failed') {
            _pushNotice(
              nextJob?['error_message']?.toString() ?? '分析失败',
              NoticeSeverity.error,
            );
          }
        }
      }
      if (_disposed || projectGeneration != _projectLoadGeneration) return;
      if (!refreshed) {
        await refreshCandidates(
          generation: projectGeneration,
          scope: requestScope,
        );
        if (_disposed || projectGeneration != _projectLoadGeneration) return;
        await refreshStatistics(
          generation: projectGeneration,
          scope: requestScope,
        );
      }
      if (_disposed || projectGeneration != _projectLoadGeneration) return;
      await refreshExportHistory(
        generation: projectGeneration,
        scope: requestScope,
      );
    } catch (error) {
      if (_disposed || projectGeneration != _projectLoadGeneration) return;
      if (error is EngineException &&
          const <String>{
            'ENGINE_TIMEOUT',
            'ENGINE_EXITED',
            'ENGINE_NOT_RUNNING',
            'ENGINE_WRITE_FAILED',
            'ENGINE_DISPOSED',
          }.contains(error.code)) {
        try {
          resumedAfterTransportError = await _restoreAttachedAnalysis(
            requestScope,
            preferredJobId: jobId,
          );
        } catch (error) {
          appLog('warn', 'project_state', 'pollJob 忽略了错误: $error');
        }
      }
      if (!resumedAfterTransportError) {
        _markEngineJobRecoverable(error, export: false);
        _pushNotice(error.toString(), NoticeSeverity.error);
      }
    } finally {
      _pollingJobIds.remove(jobId);
      if (settling && projectGeneration == _projectLoadGeneration) {
        _endQueueSettling();
      }
      if (resumedAfterTransportError && !_disposed) {
        final currentJobId = state.job?['id'];
        if (currentJobId is String) {
          unawaited(pollJob(currentJobId, scope: requestScope));
        }
      }
    }
  }

  /// 等价 app.dart:_restoreActiveJob(510)。
  Future<void> restoreActiveJob() async {
    final scope = _captureScope();
    if (scope == null) return;
    final jobs = await scope.getActiveJobs();
    if (jobs.isEmpty) return;
    final active = jobs.last;
    state = state.copyWith(job: active);
    if (active['recovery_state'] == 'worker_attached' &&
        active['id'] is String) {
      unawaited(pollJob(active['id'] as String, scope: scope));
    }
  }

  /// 等价 app.dart:_retryAnalysis(521)。
  Future<void> retryAnalysis({String? mode}) async {
    appLog('info', 'analysis', '重试分析 mode=$mode');
    final jobId = state.job?['id'];
    if (jobId is! String) return;
    final requestedMode = mode == 'fast' || mode == 'standard'
        ? mode
        : _jobAnalysisMode(state.job) ?? state.analysisMode;
    await _runBusy(() async {
      await ref.read(engineBootstrapProvider.notifier).ensure();
      try {
        final result = await ref
            .read(projectSessionProvider)
            .retryAnalysis(jobId: jobId, mode: requestedMode, sampleFps: 10);
        state = state.copyWith(
          job: (result['job'] as Map?)?.cast<String, dynamic>(),
          analysisMode: requestedMode,
        );
        _pushNotice('已重新开始分析', NoticeSeverity.success);
        final newJobId = state.job?['id'];
        if (newJobId is String) unawaited(pollJob(newJobId));
      } on EngineException catch (error) {
        if (error.code != 'JOB_ALREADY_RUNNING') rethrow;
        final scope = _captureScope();
        if (scope == null ||
            !await _restoreAttachedAnalysis(scope, preferredJobId: jobId)) {
          rethrow;
        }
        final activeJobId = state.job?['id'];
        if (activeJobId is String) {
          unawaited(pollJob(activeJobId, scope: scope));
        }
      }
    });
  }

  String? _jobAnalysisMode(JsonMap? job) =>
      _jobMode(job, const {'fast', 'standard'});

  String? _jobMode(JsonMap? job, Set<String> modes) {
    final checkpoint = job?['checkpoint'];
    if (checkpoint is Map) {
      final mode = checkpoint['mode']?.toString();
      if (modes.contains(mode)) return mode;
    }
    final raw = job?['checkpoint_json']?.toString();
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      final mode = decoded is Map ? decoded['mode']?.toString() : null;
      return modes.contains(mode) ? mode : null;
    } on FormatException {
      return null;
    }
  }

  /// 等价 app.dart:_cancelAnalysis(538)。
  Future<void> cancelAnalysis() async {
    appLog('info', 'analysis', '请求取消分析 job=${state.job?['id']}');
    final jobId = state.job?['id'];
    if (jobId is! String) return;
    final generation = _projectLoadGeneration;
    try {
      final result = await ref
          .read(projectSessionProvider)
          .cancelJob(jobId: jobId);
      if (_disposed ||
          generation != _projectLoadGeneration ||
          state.job?['id']?.toString() != jobId) {
        return;
      }
      state = state.copyWith(
        job: (result['job'] as Map?)?.cast<String, dynamic>(),
      );
      final nextState = state.job?['state']?.toString();
      if (nextState == 'cancelled') {
        _pushNotice('分析已取消', NoticeSeverity.success);
      } else {
        _pushNotice('正在取消分析…', NoticeSeverity.info);
        final scope = _captureScope();
        if (scope != null) unawaited(pollJob(jobId, scope: scope));
      }
    } catch (error) {
      _pushNotice(error.toString(), NoticeSeverity.error);
    }
  }

  /// 等价 app.dart:_refreshCandidates(552)。
  Future<void> refreshCandidates({
    bool pauseReviewAfterAnalysis = false,
    int? generation,
    ProjectSessionScope? scope,
  }) async {
    if (_disposed) return;
    final requestGeneration = generation ?? _projectLoadGeneration;
    final payload = scope == null
        ? await ref.read(projectSessionProvider).listCandidates()
        : await scope.listCandidates();
    if (_disposed || requestGeneration != _projectLoadGeneration) return;
    final reviewVideoPath = payload['review_video_path']?.toString();
    final reviewVideo = reviewVideoPath == null || reviewVideoPath.isEmpty
        ? null
        : reviewVideoPath;
    state = state.copyWith(
      analysisResultRevision: state.analysisResultRevision + (pauseReviewAfterAnalysis ? 1 : 0),
      candidates: ((payload['candidates'] as List?) ?? const <dynamic>[])
          .whereType<Map>()
          .map((item) => item.cast<String, dynamic>())
          .toList(),
      players: ((payload['players'] as List?) ?? const <dynamic>[])
          .whereType<Map>()
          .map((item) => item.cast<String, dynamic>())
          .toList(),
      reviewVideoPath: reviewVideo,
    );
  }

  Future<void> setAnalysisMode(String mode) async {
    if (mode != 'fast' && mode != 'standard') return;
    final result = await ref.read(projectSessionProvider).setAnalysisMode(mode);
    state = state.copyWith(
      analysisMode: result['mode']?.toString() == 'fast' ? 'fast' : 'standard',
    );
  }

  Future<String?> loadCandidatePreview(String candidateId, int timeMs) async {
    final candidate = state.candidates.cast<JsonMap?>().firstWhere(
      (candidate) => candidate?['id']?.toString() == candidateId,
      orElse: () => null,
    );
    final cachedPath = candidate?['preview_path']?.toString();
    // Stored candidate covers are taken at the scoring event. The grouping
    // page can request the earlier release frame from the same video.
    final eventMs = int.tryParse('${candidate?['event_time_ms']}') ?? 0;
    if (timeMs == eventMs &&
        cachedPath != null &&
        cachedPath.isNotEmpty &&
        File(cachedPath).existsSync()) {
      return cachedPath;
    }
    final preview = await ref
        .read(projectSessionProvider)
        .extractPreview(
          timeMs: timeMs,
          videoId: candidate?['video_id']?.toString(),
        );
    return preview['path']?.toString();
  }

  Future<void> refreshStatistics({
    int? generation,
    ProjectSessionScope? scope,
  }) async {
    if (_disposed) return;
    final requestGeneration = generation ?? _projectLoadGeneration;
    try {
      final payload = scope == null
          ? await ref.read(projectSessionProvider).getStatistics()
          : await scope.getStatistics();
      if (_disposed || requestGeneration != _projectLoadGeneration) return;
      final raw = payload['statistics'];
      state = state.copyWith(
        statistics: raw is Map
            ? Map<String, dynamic>.from(raw)
            : const <String, dynamic>{},
      );
    } catch (error) {
      appLog('warn', 'project_state', 'refreshStatistics 忽略了错误: $error');
      // 统计是辅助展示，旧版 Engine 不支持时不阻塞审核流程。
    }
  }

  /// 只读查询任意项目详情，不切换或污染当前已打开项目状态。
  Future<JsonMap> getProjectDetails({String? projectRoot}) async {
    await ref.read(engineBootstrapProvider.notifier).ensure();
    final session = ref.read(projectSessionProvider);
    final target = (projectRoot?.trim().isNotEmpty ?? false)
        ? projectRoot!.trim()
        : (session.projectRoot ?? '');
    if (target.isEmpty) {
      throw const SessionStateException('缺少项目路径');
    }
    return session.engine.getProjectDetails(projectRoot: target);
  }

  /// 安全清理指定项目的可重建预览/中间缓存（绝不删除数据库、投篮人素材与导出成品）。
  Future<JsonMap> cleanupProjectCache({String? projectRoot}) async {
    await ref.read(engineBootstrapProvider.notifier).ensure();
    final session = ref.read(projectSessionProvider);
    final target = (projectRoot?.trim().isNotEmpty ?? false)
        ? projectRoot!.trim()
        : (session.projectRoot ?? '');
    if (target.isEmpty) {
      throw const SessionStateException('缺少项目路径');
    }
    final result = await session.engine.cleanupArtifacts(
      projectRoot: target,
      includeExports: false,
    );
    final currentRoot = session.projectRoot;
    if (!_disposed &&
        currentRoot != null &&
        canonicalProjectPath(target) == canonicalProjectPath(currentRoot)) {
      // 仅清空内存中指向已删缓存的预览路径；审核标注/投篮人/导出记录保持不动。
      state = state.copyWith(previewPath: null, reviewVideoPath: null);
    }
    return result;
  }

  /// 仅更新移位原视频的 source_path，保留全部已有分析记录与审核结果。
  Future<JsonMap> relinkProjectVideoSource({
    required String videoId,
    required String newPath,
    String? projectRoot,
  }) async {
    await ref.read(engineBootstrapProvider.notifier).ensure();
    final session = ref.read(projectSessionProvider);
    final target = (projectRoot?.trim().isNotEmpty ?? false)
        ? projectRoot!.trim()
        : (session.projectRoot ?? '');
    if (target.isEmpty) {
      throw const SessionStateException('缺少项目路径');
    }
    final result = await session.engine.relinkVideoSource(
      projectRoot: target,
      videoId: videoId,
      newPath: newPath,
    );
    final updatedVideo = (result['video'] as Map?)?.cast<String, dynamic>();
    final details = (result['details'] as Map?)?.cast<String, dynamic>();
    if (!_disposed && updatedVideo != null) {
      final currentRoot = session.projectRoot;
      final isCurrent =
          currentRoot != null &&
          canonicalProjectPath(target) == canonicalProjectPath(currentRoot);
      final normalizedTarget = canonicalProjectPath(target);
      final nextRecent = [
        for (final item in state.recentProjects)
          canonicalProjectPath(item['project_root']?.toString() ?? '') ==
                  normalizedTarget
              ? {
                  ...item,
                  if ((item['video'] as Map?)?['id'] == videoId)
                    'video': {
                      ...?(item['video'] as Map?)?.cast<String, dynamic>(),
                      ...updatedVideo,
                      'source_exists': true,
                      'source_status': 'linked',
                    },
                  if (item['videos'] is List)
                    'videos': [
                      for (final raw in item['videos'] as List)
                        if (raw is Map && raw['id'] == videoId)
                          {
                            ...raw.cast<String, dynamic>(),
                            ...updatedVideo,
                            'source_exists': true,
                            'source_status': 'linked',
                          }
                        else
                          raw,
                    ],
                }
              : item,
      ];
      if (isCurrent) {
        final nextVideos = [
          for (final row in state.videos)
            row['id'] == videoId
                ? {
                    ...row,
                    ...updatedVideo,
                    'source_exists': true,
                    'source_status': 'linked',
                  }
                : row,
        ];
        final isPrimary = state.video?['id'] == videoId;
        state = state.copyWith(
          videos: nextVideos,
          video: isPrimary
              ? {
                  ...?state.video,
                  ...updatedVideo,
                  'source_exists': true,
                  'source_status': 'linked',
                }
              : state.video,
          videoPath: isPrimary
              ? updatedVideo['source_path']?.toString() ?? newPath
              : state.videoPath,
          recentProjects: nextRecent,
        );
      } else {
        state = state.copyWith(recentProjects: nextRecent);
      }
    }
    return details ?? result;
  }

  /// 改项目显示名。只改数据库里的 name，不动磁盘目录：
  /// 目录名被最近项目列表和导出路径引用，重命名会让已保存的路径失效。
  /// 返回 false 表示名字不合法或保存失败，未改动任何数据。
  ///
  /// [projectRoot] 为空时改当前打开的项目；首页最近项目卡片传入各自的 root。
  Future<bool> renameProject(String name, {String? projectRoot}) async {
    if (_disposed) return false;
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > projectNameMaxLength) {
      appLog('warn', 'home', '重命名项目被拒 名字为空或超长');
      return false;
    }
    final target = projectRoot?.trim() ?? '';
    final isCurrent =
        target.isEmpty ||
        target == ref.read(projectSessionProvider).projectRoot;
    if (isCurrent) {
      final current = (state.statistics?['project'] as Map?)?['name']
          ?.toString();
      if (current == trimmed) return true;
    }
    try {
      final engine = ref.read(projectSessionProvider).engine;
      await engine.updateProjectSettings(
        projectRoot: isCurrent
            ? ref.read(projectSessionProvider).projectRoot!
            : target,
        name: trimmed,
      );
      if (_disposed) return false;
      if (!isCurrent) {
        // 改的不是当前项目：同步最近项目列表里的名字，不必重开项目。
        String? renamedId;
        for (final item in state.recentProjects) {
          if (item['project_root']?.toString() == target) {
            renamedId = (item['project'] as Map?)?['id']?.toString();
          }
        }
        state = state.copyWith(
          recentProjects: [
            for (final item in state.recentProjects)
              if (item['project_root']?.toString() == target)
                {
                  ...item,
                  'project': {
                    ...?((item['project'] as Map?)?.cast<String, dynamic>()),
                    'name': trimmed,
                  },
                }
              else
                item,
          ],
        );
        appLog(
          'info',
          'home',
          '重命名项目结束 ok=true 范围=其他项目 id=${renamedId ?? '(未知)'}',
        );
        return true;
      }
      final statistics = state.statistics;
      if (statistics != null) {
        final project = statistics['project'];
        state = state.copyWith(
          statistics: {
            ...statistics,
            if (project is Map)
              'project': {...project, 'name': trimmed}
            else
              'project': {'name': trimmed},
          },
        );
      }
      unawaited(refreshStatistics());
      appLog(
        'info',
        'home',
        '重命名项目结束 ok=true 范围=当前项目 '
            'id=${ref.read(projectSessionProvider).projectId ?? '(未知)'}',
      );
      return true;
    } catch (error) {
      appLog('warn', 'home', '重命名项目失败: $error');
      if (!_disposed) _pushNotice('项目名称保存失败：$error', NoticeSeverity.error);
      return false;
    }
  }

  Future<void> startReview(String id) async {
    if (id.isEmpty) return;
    try {
      await ref.read(projectSessionProvider).startReview(id);
    } catch (error) {
      // 只是记录审核耗时，忙到重试用完也不该打断用户：只写日志，不弹通知。
      if (error is EngineException && error.code == 'PROJECT_BUSY') {
        appLog('warn', 'review', '开始记录审核耗时被跳过（项目忙）: $error');
        return;
      }
      _pushNotice('开始记录审核耗时失败：$error', NoticeSeverity.error);
    }
  }

  /// 等价 app.dart:_reviewCandidate(567)。
  Future<bool> reviewCandidate(
    String id,
    String status, {
    String? reason,
    bool showNotice = true,
  }) {
    if (_disposed) return Future<bool>.value(false);
    appLog(
      'info',
      'review',
      '标记候选 id=$id → $status${reason == null ? '' : ' reason=$reason'}',
    );
    final generation = _projectLoadGeneration;
    final engineStatus = status == 'included' ? 'goal' : status;
    final pending = _pendingReviews[id];
    if (pending != null &&
        pending.generation == generation &&
        pending.status == engineStatus &&
        pending.reason == reason) {
      if (showNotice && !pending.showNotice) {
        _pendingReviews[id] = (
          generation: pending.generation,
          status: pending.status,
          reason: pending.reason,
          result: pending.result,
          baseline: pending.baseline,
          showNotice: true,
        );
      }
      return pending.result;
    }
    final previous = state.candidates.cast<JsonMap?>().firstWhere(
      (item) => item?['id']?.toString() == id,
      orElse: () => null,
    );
    if ((pending == null || pending.generation != generation) &&
        previous != null &&
        // An automatic conclusion is not a saved human decision, even when
        // its legacy status already matches the requested status.
        previous['tier_source'] != 'algorithm' &&
        previous['review_reason'] != 'auto_rim_check' &&
        previous['review_status']?.toString() == engineStatus &&
        (reason == null || previous['review_reason']?.toString() == reason)) {
      return Future<bool>.value(true);
    }
    final result = Completer<bool>();
    final revision = (_reviewRevisions[id] ?? 0) + 1;
    _reviewRevisions[id] = revision;
    final baseline = pending != null && pending.generation == generation
        ? pending.baseline
        : _ReviewBaseline(
            previous == null
                ? null
                : _ReviewSnapshot.fromCandidate(previous),
          );
    _pendingReviews[id] = (
      generation: generation,
      status: engineStatus,
      reason: reason,
      result: result.future,
      baseline: baseline,
      showNotice: showNotice,
    );
    if (previous != null) {
      _setLocalReviewState({id}, engineStatus, reason: reason);
    }
    _reviewQueue = _reviewQueue.then((_) async {
      final snapshot = baseline.snapshot;
      try {
        if (_disposed || generation != _projectLoadGeneration) {
          result.complete(false);
          return;
        }
        await ref
            .read(projectSessionProvider)
            .reviewCandidate(
              id,
              status: engineStatus,
              reason: reason,
              note: snapshot?.note,
            );
        if (_disposed || generation != _projectLoadGeneration) {
          result.complete(false);
          return;
        }
        if (snapshot != null) _reviewHistory.add([snapshot]);
        baseline.snapshot = _ReviewSnapshot(
          candidateId: id,
          status: engineStatus,
          reason: reason,
          note: snapshot?.note,
          tier: engineStatus == 'goal'
              ? 'must'
              : engineStatus == 'excluded'
              ? 'excluded'
              : snapshot?.tier,
          tierSource: 'user',
          selectionStatus: engineStatus == 'excluded' ? 'excluded' : 'included',
        );
        unawaited(refreshStatistics(generation: generation));
        final record = _pendingReviews[id];
        final notify = identical(record?.result, result.future)
            ? record!.showNotice
            : showNotice;
        if (notify) {
          _pushNotice(switch (status) {
            'goal' || 'included' => '已判进球',
            'deferred' => '已暂缓审核',
            'second_review' => '已标记二次复核',
            'pending' => '已判进球',
            _ => '已判未进',
          }, NoticeSeverity.success);
        }
        result.complete(true);
      } catch (error) {
        if (!_disposed && generation == _projectLoadGeneration) {
          final current = state.candidates.cast<JsonMap?>().firstWhere(
            (item) => item?['id']?.toString() == id,
            orElse: () => null,
          );
          if (snapshot != null &&
              _reviewRevisions[id] == revision &&
              current?['review_status']?.toString() == engineStatus) {
            _setLocalReviewState(
              {id},
              snapshot.status,
              reason: snapshot.reason,
              note: snapshot.note,
            );
            state = state.copyWith(
              candidates: [
                for (final c in state.candidates)
                  if (c['id'].toString() == id)
                    {
                      ...c,
                      'tier': snapshot.tier,
                      'tier_source': snapshot.tierSource,
                    }
                  else
                    c,
              ],
            );
          }
          _pushNotice(error.toString(), NoticeSeverity.error);
        }
        result.complete(false);
      } finally {
        if (identical(_pendingReviews[id]?.result, result.future)) {
          _pendingReviews.remove(id);
        }
      }
    });
    return result.future;
  }

  Future<void> markLikelyMissesExcluded(Set<String> ids) async {
    final generation = _projectLoadGeneration;
    await _runBusy(() async {
      await flushReviewQueue();
      if (_disposed || generation != _projectLoadGeneration) return;
      final session = ref.read(projectSessionProvider);
      final saved = <_ReviewSnapshot>[];
      try {
        for (final candidate in state.candidates) {
          if (!ids.contains(candidate['id'].toString()) ||
              !canMarkLikelyMiss(candidate)) {
            continue;
          }
          final snapshot = _ReviewSnapshot.fromCandidate(candidate);
          await session.reviewCandidate(
            snapshot.candidateId,
            status: 'excluded',
            note: snapshot.note,
          );
          if (_disposed || generation != _projectLoadGeneration) return;
          saved.add(snapshot);
        }
      } finally {
        // Each engine write commits separately. A later error still leaves
        // the successful prefix visible and undoable as one action.
        if (!_disposed &&
            generation == _projectLoadGeneration &&
            saved.isNotEmpty) {
          _reviewHistory.add(saved);
          _setLocalReviewState(
            saved.map((snapshot) => snapshot.candidateId).toSet(),
            'excluded',
          );
          unawaited(refreshStatistics(generation: generation));
        }
      }
    });
  }

  void _setLocalReviewState(
    Set<String> ids,
    String status, {
    String? reason,
    String? note,
  }) {
    state = state.copyWith(
      candidates: [
        for (final candidate in state.candidates)
          if (ids.contains(candidate['id']?.toString()))
            <String, dynamic>{
              ...candidate,
              'review_status': status,
              'selection_status': status == 'excluded'
                  ? 'excluded'
                  : 'included',
              if (status == 'goal' || status == 'excluded')
                'tier': status == 'goal' ? 'must' : 'excluded',
              if (status == 'goal' || status == 'excluded')
                'tier_source': 'user',
              'review_reason': reason,
              'note': note ?? candidate['note'],
            }
          else
            candidate,
      ],
    );
  }

  /// 等价 app.dart:_updateCandidateNote(587)。
  Future<void> updateCandidateNote(String id, String note) async {
    await _runBusy(() async {
      await flushReviewQueue();
      final candidate = state.candidates.cast<JsonMap?>().firstWhere(
        (item) => item?['id']?.toString() == id,
        orElse: () => null,
      );
      final status = candidate?['review_status']?.toString() ?? 'pending';
      final reason = candidate?['review_reason']?.toString();
      await ref
          .read(projectSessionProvider)
          .reviewCandidate(id, status: status, reason: reason, note: note);
      await refreshCandidates();
    }, successMessage: '备注已保存');
  }

  Future<List<JsonMap>> loadReviewHistory(String id) async {
    final payload = await ref
        .read(projectSessionProvider)
        .listReviewHistory(id);
    return ((payload['history'] as List?) ?? const <dynamic>[])
        .whereType<Map>()
        .map((item) => item.cast<String, dynamic>())
        .toList();
  }

  /// The UI restores selection from the same undo history that restores status/tags.
  String? get undoCandidateId =>
      _reviewHistory.lastOrNull?.firstOrNull?.candidateId;
  int get reviewUndoDepth => _reviewHistory.length;

  Future<bool> setCandidatesNonShot(
    List<String> ids, {
    required bool nonShot,
    bool showNotice = true,
  }) async {
    if (_disposed || ids.isEmpty) return false;
    final generation = _projectLoadGeneration;
    var ok = false;
    await _runBusy(() async {
      await flushReviewQueue();
      if (_disposed || generation != _projectLoadGeneration) return;
      final uniqueIds = ids.toSet();
      final targets = <JsonMap>[
        for (final candidate in state.candidates)
          if (uniqueIds.contains(candidate['id']?.toString()) &&
              isCandidateNonShot(candidate) != nonShot)
            candidate,
      ];
      if (targets.isEmpty) {
        ok = true;
        return;
      }
      final snapshots = [
        for (final candidate in targets)
          _ReviewSnapshot.fromCandidate(
            candidate,
            kind: _ReviewUndoKind.nonShot,
          ),
      ];
      final targetIds = [for (final s in snapshots) s.candidateId];
      appLog(
        'info',
        'review',
        '设置非投篮 count=${targetIds.length} nonShot=$nonShot',
      );
      final reply = await ref
          .read(projectSessionProvider)
          .setCandidatesNonShot(candidateIds: targetIds, nonShot: nonShot);
      if (_disposed || generation != _projectLoadGeneration) return;
      final stamp = nonShot
          ? (reply['non_shot_at']?.toString() ??
                DateTime.now().toUtc().toIso8601String())
          : null;
      final targetIdSet = targetIds.toSet();
      state = state.copyWith(
        candidates: [
          for (final candidate in state.candidates)
            if (targetIdSet.contains(candidate['id']?.toString()))
              <String, dynamic>{
                ...candidate,
                'is_non_shot': nonShot,
                'non_shot_at': stamp,
              }
            else
              candidate,
        ],
      );
      _reviewHistory.add(snapshots);
      unawaited(refreshStatistics(generation: generation));
      if (showNotice) {
        _pushNotice(
          nonShot ? '已标为非投篮' : '已恢复片段',
          NoticeSeverity.success,
        );
      }
      ok = true;
    });
    return ok;
  }

  Future<bool> setCandidatesShotPoints(
    List<String> ids,
    int? shotPoints, {
    bool showNotice = false,
  }) async {
    if (_disposed || ids.isEmpty) return false;
    if (shotPoints != null && (shotPoints < 1 || shotPoints > 3)) return false;
    final generation = _projectLoadGeneration;
    var ok = false;
    await _runBusy(() async {
      await flushReviewQueue();
      if (_disposed || generation != _projectLoadGeneration) return;
      final uniqueIds = ids.toSet();
      final targets = <JsonMap>[
        for (final candidate in state.candidates)
          if (uniqueIds.contains(candidate['id']?.toString()) &&
              (candidate['shot_points'] as num?)?.toInt() != shotPoints)
            candidate,
      ];
      if (targets.isEmpty) {
        ok = true;
        return;
      }
      final snapshots = [
        for (final candidate in targets)
          _ReviewSnapshot.fromCandidate(
            candidate,
            kind: _ReviewUndoKind.shotPoints,
          ),
      ];
      final targetIds = [for (final s in snapshots) s.candidateId];
      final targetIdSet = targetIds.toSet();
      appLog(
        'info',
        'review',
        '设置分值 count=${targetIds.length} shotPoints=$shotPoints',
      );
      await ref
          .read(projectSessionProvider)
          .setCandidatesShotPoints(
            candidateIds: targetIds,
            shotPoints: shotPoints,
          );
      if (_disposed || generation != _projectLoadGeneration) return;
      state = state.copyWith(
        candidates: [
          for (final candidate in state.candidates)
            if (targetIdSet.contains(candidate['id']?.toString()))
              <String, dynamic>{...candidate, 'shot_points': shotPoints}
            else
              candidate,
        ],
      );
      _reviewHistory.add(snapshots);
      unawaited(refreshStatistics(generation: generation));
      if (showNotice) {
        _pushNotice(
          shotPoints == 1
              ? '标 1 分（罚球）'
              : shotPoints == 3
              ? '标 3 分'
              : '清除分值（回默认 2 分）',
          NoticeSeverity.success,
        );
      }
      ok = true;
    });
    return ok;
  }

  /// 等价 app.dart:_undoReview(599)。
  Future<void> undoReview() {
    appLog('info', 'review', '撤销上一步审核');
    final pending = _undoOperation;
    if (pending != null) return pending;
    final generation = _projectLoadGeneration;
    late final Future<void> operation;
    operation =
        _runBusy(() async {
          await flushReviewQueue();
          if (_disposed ||
              generation != _projectLoadGeneration ||
              _reviewHistory.isEmpty) {
            return;
          }
          final group = _reviewHistory.last;
          final session = ref.read(projectSessionProvider);
          final restored = <String, _ReviewSnapshot>{};
          try {
            if (group.isNotEmpty &&
                group.every((s) => s.kind == _ReviewUndoKind.nonShot) &&
                group.map((s) => s.isNonShot).toSet().length == 1) {
              final targetNonShot = group.first.isNonShot;
              final ids = [for (final s in group) s.candidateId];
              await session.setCandidatesNonShot(
                candidateIds: ids,
                nonShot: targetNonShot,
              );
              if (_disposed || generation != _projectLoadGeneration) return;
              for (final s in group) {
                restored[s.candidateId] = s;
              }
              group.clear();
            } else if (group.isNotEmpty &&
                group.every((s) => s.kind == _ReviewUndoKind.shotPoints) &&
                group.map((s) => s.shotPoints).toSet().length == 1) {
              final targetPoints = group.first.shotPoints;
              final ids = [for (final s in group) s.candidateId];
              await session.setCandidatesShotPoints(
                candidateIds: ids,
                shotPoints: targetPoints,
              );
              if (_disposed || generation != _projectLoadGeneration) return;
              for (final s in group) {
                restored[s.candidateId] = s;
              }
              group.clear();
            } else {
              while (group.isNotEmpty) {
                final snapshot = group.last;
                switch (snapshot.kind) {
                  case _ReviewUndoKind.tags:
                    await session.changeCandidateTags(
                      candidateId: snapshot.candidateId,
                      operation: 'set_candidate_players',
                      playerIds: snapshot.tagIds,
                    );
                  case _ReviewUndoKind.nonShot:
                    await session.setCandidatesNonShot(
                      candidateIds: [snapshot.candidateId],
                      nonShot: snapshot.isNonShot,
                    );
                    restored[snapshot.candidateId] = snapshot;
                  case _ReviewUndoKind.shotPoints:
                    await session.setCandidatesShotPoints(
                      candidateIds: [snapshot.candidateId],
                      shotPoints: snapshot.shotPoints,
                    );
                    restored[snapshot.candidateId] = snapshot;
                  case _ReviewUndoKind.status:
                    await session.reviewCandidate(
                      snapshot.candidateId,
                      status: snapshot.status,
                      reason: snapshot.reason,
                      note: snapshot.note,
                    );
                    restored[snapshot.candidateId] = snapshot;
                }
                if (_disposed || generation != _projectLoadGeneration) return;
                group.removeLast();
              }
            }
          } finally {
            if (!_disposed && generation == _projectLoadGeneration) {
              if (group.isEmpty) _reviewHistory.remove(group);
              if (restored.isNotEmpty) {
                state = state.copyWith(
                  candidates: state.candidates.map((candidate) {
                    final snapshot = restored[candidate['id']?.toString()];
                    if (snapshot == null) return candidate;
                    return switch (snapshot.kind) {
                      _ReviewUndoKind.nonShot => <String, dynamic>{
                        ...candidate,
                        'is_non_shot': snapshot.isNonShot,
                        'non_shot_at': snapshot.nonShotAt,
                      },
                      _ReviewUndoKind.shotPoints => <String, dynamic>{
                        ...candidate,
                        'shot_points': snapshot.shotPoints,
                      },
                      _ReviewUndoKind.status => <String, dynamic>{
                        ...candidate,
                        'review_status': snapshot.status,
                        'selection_status': snapshot.selectionStatus,
                        'review_reason': snapshot.reason,
                        'note': snapshot.note,
                        'tier': snapshot.tier,
                        'tier_source': snapshot.tierSource,
                      },
                      _ReviewUndoKind.tags => candidate,
                    };
                  }).toList(),
                );
              }
            }
          }
          await refreshCandidates(generation: generation);
          if (_disposed || generation != _projectLoadGeneration) return;
          _pushNotice('已撤销上一次审核', NoticeSeverity.success);
        }).whenComplete(() {
          if (identical(_undoOperation, operation)) _undoOperation = null;
        });
    _undoOperation = operation;
    return operation;
  }

  /// 等价 app.dart:_updateClipRange(612)。
  Future<void> updateClipRange(String id, int startMs, int endMs) async {
    appLog('info', 'review', '调整范围 id=$id start=${startMs}ms end=${endMs}ms');
    await _runBusy(() async {
      await ref
          .read(projectSessionProvider)
          .updateClipRange(candidateId: id, startMs: startMs, endMs: endMs);
      await refreshCandidates();
    }, successMessage: '片段范围已更新');
  }

  Future<JsonMap?> updateClipRanges({
    required List<String> candidateIds,
    required int beforeMs,
    required int afterMs,
    bool overwriteManual = false,
  }) async {
    if (candidateIds.isEmpty) return null;
    JsonMap? result;
    String? message;
    await _runBusy(() async {
      result = await ref
          .read(projectSessionProvider)
          .updateClipRanges(
            candidateIds: candidateIds,
            beforeMs: beforeMs,
            afterMs: afterMs,
            overwriteManual: overwriteManual,
          );
      await refreshCandidates();
      final skipped = (result?['skipped_invalid'] as num?)?.toInt() ?? 0;
      message = skipped > 0 ? '已更新片段时长，$skipped 个片段靠近视频结尾未调整' : '已更新片段时长';
    });
    if (message != null) _pushNotice(message!, NoticeSeverity.success);
    return result;
  }

  Future<JsonMap?> createManualCandidate({
    required int startMs,
    required int endMs,
    int? eventTimeMs,
  }) async {
    JsonMap? created;
    appLog(
      'info',
      'review',
      '补漏候选 start=${startMs}ms end=${endMs}ms event=${eventTimeMs}ms',
    );
    await _runBusy(() async {
      final payload = await ref
          .read(projectSessionProvider)
          .createManualCandidate(
            startMs: startMs,
            endMs: endMs,
            eventTimeMs: eventTimeMs,
          );
      final raw = payload['candidate'];
      if (raw is Map) created = Map<String, dynamic>.from(raw);
      await refreshCandidates();
    }, successMessage: '补漏片段已加入候选');
    return created;
  }

  Future<String?> createPlayer(
    String name, {
    List<String> candidateIds = const <String>[],
  }) async {
    String? playerId;
    await _runPlayerChange(
      (generation) async {
        final session = ref.read(projectSessionProvider);
        final created = await session.createPlayer(name);
        if (_disposed || generation != _projectLoadGeneration) return;
        final player = Map<String, dynamic>.from(created['player'] as Map);
        final id = player['id'] as String;
        state = state.copyWith(players: [...state.players, player]);
        if (candidateIds.isNotEmpty) {
          await session.setCandidatesPlayer(
            candidateIds: candidateIds,
            playerId: id,
          );
          if (_disposed || generation != _projectLoadGeneration) return;
          _setLocalCandidatePlayer(candidateIds, id);
        }
        playerId = id;
      },
      successMessage: '标签已添加',
      busyMessage: '正在添加标签…',
    );
    return playerId;
  }

  Future<void> importPlayers(List<String> names) async {
    await _runPlayerChange(
      (generation) async {
        final session = ref.read(projectSessionProvider);
        for (final name in names) {
          if (state.players.any((player) => player['name'] == name)) continue;
          final created = await session.createPlayer(name);
          if (_disposed || generation != _projectLoadGeneration) return;
          state = state.copyWith(
            players: [
              ...state.players,
              Map<String, dynamic>.from(created['player'] as Map),
            ],
          );
        }
      },
      successMessage: '标签已导入',
      busyMessage: '正在导入标签…',
    );
  }

  Future<bool> deletePlayer(String playerId) async {
    var deleted = false;
    await _runPlayerChange(
      (generation) async {
        await ref.read(projectSessionProvider).deletePlayer(playerId);
        if (_disposed || generation != _projectLoadGeneration) return;
        state = state.copyWith(
          candidates: state.candidates.map((candidate) {
            final ids = candidateTagIds(candidate);
            if (!ids.contains(playerId)) return candidate;
            final tags = <JsonMap>[
              for (final id in ids)
                if (id != playerId)
                  {
                    'id': id,
                    'name':
                        state.players
                            .where((p) => p['id'].toString() == id)
                            .firstOrNull?['name'] ??
                        id,
                  },
            ];
            return <String, dynamic>{
              ...candidate,
              'tags': tags,
              'players': tags,
              'player_id': tags.firstOrNull?['id'],
              'player_name': tags.firstOrNull?['name'],
            };
          }).toList(),
          players: [
            for (final p in state.players)
              if (p['id'].toString() != playerId) p,
          ],
        );
        deleted = true;
      },
      successMessage: '标签已删除',
      busyMessage: '正在删除标签…',
    );
    return deleted;
  }

  Future<void> changeCandidateTags(
    String id, {
    String? toggleId,
    List<String>? replaceIds,
  }) async {
    await _runPlayerChange((generation) async {
      await _reviewQueue;
      final candidate = state.candidates.firstWhere(
        (c) => c['id'].toString() == id,
      );
      final oldTags = candidateTagIds(candidate);
      final removing = toggleId != null && oldTags.contains(toggleId);
      await ref
          .read(projectSessionProvider)
          .changeCandidateTags(
            candidateId: id,
            operation: toggleId == null
                ? 'set_candidate_players'
                : removing
                ? 'remove_candidate_player'
                : 'add_candidate_player',
            playerIds: toggleId == null ? replaceIds ?? [] : null,
            playerId: toggleId,
          );
      if (_disposed || generation != _projectLoadGeneration) return;
      _reviewHistory.add([
        _ReviewSnapshot.fromCandidate(candidate, tagIds: oldTags),
      ]);
      await refreshCandidates(generation: generation);
    }, busyMessage: '正在保存标签…');
  }

  Future<void> setCandidatePlayer(String candidateId, String? playerId) async {
    appLog(
      'info',
      'review',
      '设置标签 id=$candidateId tag=${playerId ?? '(清除)'}',
    );
    await _runPlayerChange((generation) async {
      await ref
          .read(projectSessionProvider)
          .setCandidatePlayer(candidateId: candidateId, playerId: playerId);
      if (_disposed || generation != _projectLoadGeneration) return;
      _setLocalCandidatePlayer([candidateId], playerId, keepOtherTags: true);
    }, busyMessage: '正在保存标签…');
  }

  Future<void> _runPlayerChange(
    Future<void> Function(int generation) action, {
    String? successMessage,
    required String busyMessage,
  }) {
    if (_disposed) return Future<void>.value();
    if (_closingProject) {
      // L194：关闭期间不再推同文案提示（closeProjectSafely 自己管理延迟提示）。
      return Future<void>.value();
    }
    final generation = _projectLoadGeneration;
    // Serialize tag writes instead of silently dropping clicks while the
    // previous player operation owns the global busy flag.
    _playerQueue = _playerQueue.then((_) async {
      if (_disposed || generation != _projectLoadGeneration) return;
      if (state.busy) {
        _pushNotice('请先等待当前操作结束或取消正在运行的任务', NoticeSeverity.info);
        return;
      }
      await _runBusy(
        () => action(generation),
        successMessage: successMessage,
        busyMessage: busyMessage,
      );
    });
    return _playerQueue;
  }

  String? _playerName(String playerId) => state.players
      .cast<JsonMap?>()
      .firstWhere(
        (player) => player?['id']?.toString() == playerId,
        orElse: () => null,
      )?['name']
      ?.toString();

  /// 局部更新片段标签。[keepOtherTags] 对应引擎的单标签归属：新标签排到最前成为
  /// 主标签，原有的其他标签保留（一段可挂多个标签）。
  void _setLocalCandidatePlayer(
    List<String> candidateIds,
    String? playerId, {
    bool keepOtherTags = false,
  }) {
    final selectedIds = candidateIds.toSet();
    final playerName = playerId == null ? null : _playerName(playerId);
    state = state.copyWith(
      candidates: [
        for (final candidate in state.candidates)
          selectedIds.contains(candidate['id']?.toString())
              ? <String, dynamic>{
                  ...candidate,
                  'player_id': playerId,
                  'player_name': playerName,
                  'tags': [
                    if (playerId != null) {'id': playerId, 'name': playerName},
                    if (keepOtherTags && playerId != null)
                      for (final tag in candidateTagIds(candidate))
                        if (tag != playerId)
                          {'id': tag, 'name': _playerName(tag)},
                  ],
                  'players': [
                    if (playerId != null) {'id': playerId, 'name': playerName},
                    if (keepOtherTags && playerId != null)
                      for (final tag in candidateTagIds(candidate))
                        if (tag != playerId)
                          {'id': tag, 'name': _playerName(tag)},
                  ],
                }
              : candidate,
      ],
    );
  }

  /// 等价 app.dart:_export(623)。
  Future<void> Function()? _queuedExport;
  final Map<String, ({DateTime startedAt, String? previousId})>
  _uncertainExportStarts = {};
  static const _uncertainExportPrefsKey = 'bhe.desktop.uncertain_export_starts';
  Future<void>? _uncertainLoad;
  Future<void> _uncertainWrites = Future.value();

  bool _uncertainLoadWarned = false;

  Future<void> _loadUncertainExportStarts() {
    final existing = _uncertainLoad;
    if (existing != null) return existing;
    final completer = Completer<void>();
    _uncertainLoad = completer.future;
    () async {
      var failed = false;
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(_uncertainExportPrefsKey);
        if (raw != null) {
          final decoded = jsonDecode(raw);
          if (decoded is! Map) {
            throw const FormatException('Invalid export state');
          }
          for (final entry in decoded.entries) {
            if (entry.key is! String || entry.value is! Map) {
              failed = true;
              continue;
            }
            final record = entry.value as Map;
            final rawStarted = record['startedAt'];
            final previousId = record['previousId'];
            final started = rawStarted is String
                ? DateTime.tryParse(rawStarted)
                : null;
            if (started == null ||
                !record.containsKey('previousId') ||
                (previousId != null && previousId is! String)) {
              failed = true;
              continue;
            }
            _uncertainExportStarts.putIfAbsent(
              entry.key as String,
              () => (
                startedAt: started.toUtc(),
                previousId: previousId as String?,
              ),
            );
          }
        }
      } catch (error) {
        appLog(
          'warn',
          'project_state',
          '_loadUncertainExportStarts 忽略了错误: $error',
        );
        failed = true;
      }
      if (failed) {
        // 无法读取时按无标记处理，无法保证防止重复导出；联调时需验证。
        _uncertainLoad = null;
        if (!_uncertainLoadWarned && !_disposed) {
          _uncertainLoadWarned = true;
          _pushNotice('导出状态读取异常，请自行确认输出文件', NoticeSeverity.warning);
        }
      }
      completer.complete();
    }();
    return completer.future;
  }

  Future<void> _saveUncertainExportStarts() {
    final write = _uncertainWrites.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode({
        for (final entry in _uncertainExportStarts.entries)
          entry.key: {
            'startedAt': entry.value.startedAt.toIso8601String(),
            'previousId': entry.value.previousId,
          },
      });
      if (!await prefs.setString(_uncertainExportPrefsKey, encoded)) {
        throw StateError('Could not save export state');
      }
    });
    _uncertainWrites = write.catchError((_) {});
    return write;
  }

  void _persistResolvedExportStart() {
    unawaited(
      _saveUncertainExportStarts().catchError((_) {
        if (!_disposed) {
          _pushNotice('导出任务状态无法保存，请下次打开项目时重新检查。', NoticeSeverity.warning);
        }
      }),
    );
  }

  String _exportProjectKey() {
    final session = ref.read(projectSessionProvider);
    final root = session.projectRoot;
    return root == null
        ? '__unknown_project__'
        : '${canonicalProjectPath(root)}\u0000${session.projectId ?? ''}';
  }

  bool _resolveUncertainExport(String key, JsonMap? job) {
    final pending = _uncertainExportStarts[key];
    if (pending == null ||
        job == null ||
        job['id'] == null ||
        job['id'] == pending.previousId) {
      return false;
    }
    final created = DateTime.tryParse(job['created_at']?.toString() ?? '');
    if (created == null ||
        created.toUtc().isBefore(
          pending.startedAt.subtract(const Duration(milliseconds: 1)),
        )) {
      return false;
    }
    _uncertainExportStarts.remove(key);
    _persistResolvedExportStart();
    return true;
  }

  Future<void> checkUnconfirmedExport() async {
    if (_disposed || !state.exportStartUnconfirmed || state.busy) return;
    final key = _exportProjectKey();
    final generation = _projectLoadGeneration;
    state = state.copyWith(busy: true);
    try {
      await ref.read(engineBootstrapProvider.notifier).ensure();
      final scope = ref.read(projectSessionProvider).snapshot();
      final active = await scope.getActiveJobs(jobType: 'export');
      final latest = await scope.getLatestJob(jobType: 'export');
      if (_disposed ||
          generation != _projectLoadGeneration ||
          key != _exportProjectKey()) {
        return;
      }
      final found = active.isNotEmpty ? active.last : latest;
      if (_resolveUncertainExport(key, found)) {
        state = state.copyWith(exportStartUnconfirmed: false, exportJob: found);
        if (found?['recovery_state'] == 'worker_attached' &&
            found?['id'] is String) {
          unawaited(pollExportJob(found!['id'] as String, scope: scope));
        }
      } else {
        _pushNotice('未找到可确认的导出任务，请检查后再决定是否允许重新导出。', NoticeSeverity.warning);
      }
    } catch (error) {
      if (!_disposed && generation == _projectLoadGeneration) {
        _pushNotice('任务状态加载失败：$error', NoticeSeverity.error);
      }
    } finally {
      if (!_disposed && generation == _projectLoadGeneration) {
        state = state.copyWith(busy: false);
      }
    }
  }

  void confirmUncertainExportChecked() {
    if (_disposed || state.busy || !state.exportStartUnconfirmed) return;
    _uncertainExportStarts.remove(_exportProjectKey());
    _persistResolvedExportStart();
    state = state.copyWith(exportStartUnconfirmed: false);
  }

  /// 导出耗时：用任务创建时间到现在的差值，取不到就算 0（只为日志可读性）。
  int _exportElapsedMs(String jobId) {
    final createdAt = state.exportJob?['created_at']?.toString();
    final started = createdAt == null ? null : DateTime.tryParse(createdAt);
    if (started == null) return 0;
    return DateTime.now().toUtc().difference(started.toUtc()).inMilliseconds;
  }

  Future<void> export(
    String mode, {
    String? outputDir,
    String? outputPath,
    String? playerScope,
    List<String>? playerIds,
    Map<String, String>? playerDisplayNames,
    List<String>? tiers,
    List<String>? tags,
    List<String>? excludeCandidateIds,
    bool? includeUnassigned,
    bool? includeNonShot,
    String effect = 'none',
    String framing = 'original',
  }) async {
    if (state.preparationActive) return;
    if (state.exportStartUnconfirmed) {
      _pushNotice('上次导出状态没确认，请先检查是否还在跑', NoticeSeverity.warning);
      return;
    }
    if (state.busy || _isActiveJob(state.exportJob)) return;
    if (state.analysisRunning && state.analysisQueue.isNotEmpty) {
      _queuedExport = () => export(
        mode,
        outputDir: outputDir,
        outputPath: outputPath,
        playerScope: playerScope,
        playerIds: playerIds,
        playerDisplayNames: playerDisplayNames,
        tiers: tiers,
        tags: tags,
        excludeCandidateIds: excludeCandidateIds,
        includeUnassigned: includeUnassigned,
        includeNonShot: includeNonShot,
        effect: effect,
        framing: framing,
      );
      state = state.copyWith(exportQueued: true);
      _pushNotice('导出会在当前这段分析完成后开始，之后继续排队', NoticeSeverity.info);
      return;
    }
    final generation = _projectLoadGeneration;
    final scope = _captureScope();
    final projectKey = _exportProjectKey();
    final startedAt = DateTime.now().toUtc();
    final previousId = state.exportJob?['id']?.toString();
    var guardSaved = false;
    var requestSent = false;
    state = state.copyWith(busy: true);
    final kept = state.candidates
        .where((item) => item['selection_status'] != 'excluded')
        .where(
          (item) =>
              playerIds == null ||
              playerIds.contains(item['player_id']?.toString()),
        )
        .length;
    appLog(
      'info',
      'export',
      '开始导出 mode=$mode effect=$effect 候选=${state.candidates.length} '
          '按球员过滤后=$kept 球员过滤=${playerIds == null ? '无' : '有'} '
          '含未分配=${includeUnassigned ?? false}',
    );
    try {
      await _loadUncertainExportStarts();
      if (_disposed || generation != _projectLoadGeneration) return;
      if (_uncertainExportStarts.containsKey(projectKey)) {
        state = state.copyWith(busy: false, exportStartUnconfirmed: true);
        _pushNotice('上次导出状态没确认，请先检查是否还在跑', NoticeSeverity.warning);
        return;
      }
      await flushReviewQueue();
      if (_disposed || generation != _projectLoadGeneration) return;
      final tempDir = await ref.read(workDirectoriesProvider).exportTemp(
        usesTemp: mode != 'separate',
      );
      if (_disposed || generation != _projectLoadGeneration) return;
      _uncertainExportStarts[projectKey] = (
        startedAt: startedAt,
        previousId: previousId,
      );
      try {
        await _saveUncertainExportStarts();
        guardSaved = true;
      } catch (error) {
        appLog('warn', 'project_state', 'export 忽略了错误: $error');
        _uncertainExportStarts.remove(projectKey);
        throw const SessionStateException('导出状态保存失败，本次未开始，请重试。');
      }
      if (_disposed || generation != _projectLoadGeneration) {
        _uncertainExportStarts.remove(projectKey);
        _persistResolvedExportStart();
        return;
      }
      requestSent = true;
      final result = await ref
          .read(projectSessionProvider)
          .startExport(
            mode: mode,
            outputDir: outputDir,
            outputPath: outputPath,
            tempDir: tempDir,
            playerScope: playerScope,
            playerIds: playerIds,
            playerDisplayNames: playerDisplayNames,
            tiers: tiers,
            tags: tags,
            excludeCandidateIds: excludeCandidateIds,
            includeUnassigned: includeUnassigned,
            includeNonShot: includeNonShot,
            effect: effect,
            framing: framing,
          );
      if (_disposed || generation != _projectLoadGeneration) return;
      final job = (result['job'] as Map?)?.cast<String, dynamic>();
      state = state.copyWith(exportJob: job);
      final jobId = job?['id'];
      if (jobId is! String) {
        throw const SessionStateException('导出任务未返回 id');
      }
      _uncertainExportStarts.remove(projectKey);
      _persistResolvedExportStart();
      // 只锁定“启动导出”这一小段时间；实际编码在后台轮询，审核仍可继续。
      state = state.copyWith(busy: false);
      unawaited(pollExportJob(jobId, scope: scope));
    } catch (error) {
      appLog('error', 'export', '导出启动失败: $error');
      if (_disposed || generation != _projectLoadGeneration) return;
      if ((error is EngineException &&
              const {
                'ENGINE_TIMEOUT',
                'ENGINE_EXITED',
                'ENGINE_NOT_RUNNING',
                'ENGINE_WRITE_FAILED',
                'ENGINE_DISPOSED',
              }.contains(error.code)) ||
          (requestSent &&
              error is SessionStateException &&
              error.message == '导出任务未返回 id')) {
        _uncertainExportStarts[projectKey] = (
          startedAt: startedAt,
          previousId: previousId,
        );
        state = state.copyWith(exportStartUnconfirmed: true);
        try {
          await _saveUncertainExportStarts();
        } catch (error) {
          appLog('warn', 'project_state', 'export 忽略了错误: $error');
          _pushNotice('导出任务状态无法保存，请下次打开项目时重新检查。', NoticeSeverity.warning);
        }
        _pushNotice('上次导出状态没确认，请先检查是否还在跑', NoticeSeverity.warning);
      } else {
        if (guardSaved) {
          _uncertainExportStarts.remove(projectKey);
          _persistResolvedExportStart();
        }
        _pushNotice(error.toString(), NoticeSeverity.error);
      }
      state = state.copyWith(busy: false);
    }
  }

  /// 等价 app.dart:_pollExportJob(644)。Stream 监听逻辑原样迁移。
  Future<void> pollExportJob(String jobId, {ProjectSessionScope? scope}) async {
    if (_disposed || _pollingExports.containsKey(jobId)) return;
    final projectGeneration = _projectLoadGeneration;
    final requestScope = scope ?? _captureScope();
    if (requestScope == null) return;
    final done = _pollingExports[jobId] = Completer<void>();
    try {
      await for (final payload in requestScope.pollJob(jobId: jobId)) {
        if (_disposed || projectGeneration != _projectLoadGeneration) return;
        state = state.copyWith(
          exportJob: (payload['job'] as Map?)?.cast<String, dynamic>(),
        );
      }
      if (_disposed || projectGeneration != _projectLoadGeneration) return;
      await refreshExportHistory(
        generation: projectGeneration,
        scope: requestScope,
      );
      if (_disposed || projectGeneration != _projectLoadGeneration) return;
      await refreshStatistics(
        generation: projectGeneration,
        scope: requestScope,
      );
      final jobState = state.exportJob?['state']?.toString();
      final exportedFiles =
          (state.exportJob?['result_files'] as List?)?.length ??
          (state.exportJob?['files'] as List?)?.length;
      final exportedDurationMs =
          (state.exportJob?['duration_ms'] as num?)?.toInt() ??
          (state.exportJob?['result_duration_ms'] as num?)?.toInt();
      appLog(
        jobState == 'failed' ? 'error' : 'info',
        'export',
        '导出结束 state=$jobState job=$jobId 文件数=${exportedFiles ?? '-'} '
            '总时长=${exportedDurationMs == null ? '-' : '${exportedDurationMs}ms'} '
            '耗时=${_exportElapsedMs(jobId)}ms',
      );
      unawaited(_advanceAnalysisQueue());
      if (jobState == 'completed') {
        _pushNotice('导出完成', NoticeSeverity.success);
      } else if (jobState == 'cancelled') {
        _pushNotice('导出已取消', NoticeSeverity.success);
      } else if (jobState == 'failed') {
        _pushNotice(
          state.exportJob?['error_message']?.toString() ?? '导出失败',
          NoticeSeverity.error,
        );
      }
    } catch (error) {
      appLog('error', 'export', '导出轮询出错 job=$jobId: $error');
      if (_disposed || projectGeneration != _projectLoadGeneration) return;
      _markEngineJobRecoverable(error, export: true);
      _pushNotice(error.toString(), NoticeSeverity.error);
    } finally {
      _pollingExports.remove(jobId);
      done.complete();
    }
  }

  /// 等价 app.dart:_cancelExport(670)。
  Future<void> cancelExport() async {
    final jobId = state.exportJob?['id'];
    if (jobId is! String) return;
    appLog('info', 'export', '请求取消导出 job=$jobId');
    final generation = _projectLoadGeneration;
    try {
      final result = await ref
          .read(projectSessionProvider)
          .cancelJob(jobId: jobId);
      if (_disposed ||
          generation != _projectLoadGeneration ||
          state.exportJob?['id']?.toString() != jobId) {
        return;
      }
      state = state.copyWith(
        exportJob: (result['job'] as Map?)?.cast<String, dynamic>(),
      );
      final nextState = state.exportJob?['state']?.toString();
      if (nextState == 'cancelled') {
        _pushNotice('导出已取消', NoticeSeverity.success);
      } else {
        _pushNotice('正在取消导出…', NoticeSeverity.info);
        final scope = _captureScope();
        if (scope != null) unawaited(pollExportJob(jobId, scope: scope));
      }
    } catch (error) {
      _pushNotice(error.toString(), NoticeSeverity.error);
    }
  }

  Future<void> retryExport() async {
    if (state.preparationActive) return;
    final jobId = state.exportJob?['id'];
    if (jobId is! String || state.busy || _isActiveJob(state.exportJob)) return;
    final generation = _projectLoadGeneration;
    state = state.copyWith(busy: true);
    try {
      await ref.read(engineBootstrapProvider.notifier).ensure();
      final tempDir = await ref.read(workDirectoriesProvider).exportTemp(
        usesTemp: _exportMode(jobId) != 'separate',
      );
      if (_disposed || generation != _projectLoadGeneration) return;
      final result = await ref
          .read(projectSessionProvider)
          .retryExport(jobId: jobId, tempDir: tempDir);
      if (_disposed || generation != _projectLoadGeneration) return;
      state = state.copyWith(
        exportJob: (result['job'] as Map?)?.cast<String, dynamic>(),
      );
      final newJobId = state.exportJob?['id'];
      state = state.copyWith(busy: false);
      if (newJobId is String) unawaited(pollExportJob(newJobId));
    } catch (error) {
      if (_disposed || generation != _projectLoadGeneration) return;
      _pushNotice(error.toString(), NoticeSeverity.error);
      state = state.copyWith(busy: false);
    }
  }

  Future<void> resumeExport(
    String jobId,
    int revision, {
    bool skip = false,
  }) async {
    if (state.busy ||
        state.exportRunning ||
        state.analysisRunning ||
        state.preparationActive ||
        state.exportStartUnconfirmed) {
      return;
    }
    final generation = _projectLoadGeneration;
    final session = ref.read(projectSessionProvider);
    final scope = _captureScope();
    if (scope == null) return;
    state = state.copyWith(busy: true);
    try {
      await ref.read(engineBootstrapProvider.notifier).ensure();
      final tempDir = await ref.read(workDirectoriesProvider).exportTemp(
        usesTemp: _exportMode(jobId) != 'separate',
      );
      if (_disposed || generation != _projectLoadGeneration) return;
      final result = await session.resumeExport(
        jobId: jobId,
        revision: revision,
        skip: skip,
        tempDir: tempDir,
      );
      if (_disposed || generation != _projectLoadGeneration) return;
      state = state.copyWith(
        exportJob: (result['job'] as Map?)?.cast<String, dynamic>(),
      );
      if (state.exportRunning) {
        unawaited(pollExportJob(jobId, scope: scope));
      } else {
        await refreshExportHistory(generation: generation, scope: scope);
      }
    } catch (error) {
      if (!_disposed && generation == _projectLoadGeneration) {
        _pushNotice(error.toString(), NoticeSeverity.error);
      }
    } finally {
      if (!_disposed && generation == _projectLoadGeneration) {
        state = state.copyWith(busy: false);
      }
    }
  }

  String? _exportMode(String jobId) {
    if (state.exportJob?['id'] == jobId) {
      final mode = _jobMode(state.exportJob, const {'separate', 'merge', 'merge_by_player'});
      if (mode != null) return mode;
    }
    final delivered = state.exportHistory.where((item) {
      final metadata = item['metadata'];
      return metadata is Map && metadata['task_id'] == jobId;
    }).firstOrNull;
    return delivered?['mode']?.toString();
  }

  /// 等价 app.dart:_refreshExportHistory(686)。
  Future<void> refreshExportHistory({
    int? generation,
    ProjectSessionScope? scope,
  }) async {
    if (_disposed) return;
    final requestGeneration = generation ?? _projectLoadGeneration;
    final history = scope == null
        ? await ref.read(projectSessionProvider).listExports(limit: 5)
        : await scope.listExports(limit: 5);
    if (_disposed || requestGeneration != _projectLoadGeneration) return;
    state = state.copyWith(exportHistory: history);
  }

  ProjectSessionScope? _captureScope() {
    if (_disposed) return null;
    try {
      return ref.read(projectSessionProvider).snapshot(requireVideo: true);
    } on SessionStateException {
      return null;
    }
  }

  /// 等价 app.dart:_runBusy(718)。busy=true → await action → busy=false。
  /// 错误改走 notice(原 _error/setState 已废)。
  Future<void> _runBusy(
    Future<void> Function() action, {
    String? successMessage,
    String? busyMessage,
  }) async {
    if (_disposed) return;
    if (state.busy) return;
    state = state.copyWith(busy: true, busyMessage: busyMessage);
    final completer = Completer<void>();
    _busyOperation = completer.future;
    try {
      await action();
      if (_disposed) return;
      if (successMessage != null) {
        _pushNotice(successMessage, NoticeSeverity.success);
      }
    } catch (error) {
      appLog('error', 'project', '操作失败: $error');
      if (_disposed) return;
      _pushNotice(error.toString(), NoticeSeverity.error);
    } finally {
      if (!completer.isCompleted) completer.complete();
      if (!_disposed) state = state.copyWith(busy: false, busyMessage: null);
    }
  }

  /// 等价 app.dart:_showNotice(691)。原 SnackBar → noticeProvider.push。
  void _pushNotice(Object error, NoticeSeverity severity) {
    final content = userFacingNotice(error);
    if (_disposed || content.title.trim().isEmpty) return;
    // 用户看到的每条提示都留一行：反馈时对照日志就知道他当时看到了什么。
    appLog(
      switch (severity) {
        NoticeSeverity.error => 'error',
        NoticeSeverity.warning => 'warn',
        _ => 'info',
      },
      'notice',
      '${content.title}${content.description == null ? '' : ' | ${content.description}'}',
    );
    ref
        .read(noticeProvider.notifier)
        .push(
          NoticeMessage(
            id: 'project-${DateTime.now().microsecondsSinceEpoch}-${_noticeCounter++}',
            severity: severity,
            title: content.title,
            description: content.description,
          ),
        );
  }

  void _pushProjectPathNotice(
    String title,
    String path, {
    bool uncertain = false,
  }) {
    if (_disposed) return;
    ref
        .read(noticeProvider.notifier)
        .push(
          NoticeMessage(
            id: 'project-path-${DateTime.now().microsecondsSinceEpoch}-${_noticeCounter++}',
            severity: NoticeSeverity.warning,
            title: title,
            description: uncertain
                ? '项目可能保存在：$path，可在首页「打开项目」选择该文件夹。'
                : '项目保存在：$path，可在首页「打开项目」选择该文件夹。',
            actionLabel: '复制项目路径',
            action: () => Clipboard.setData(ClipboardData(text: path)),
            duration: const Duration(seconds: 30),
          ),
        );
  }

  Future<({List<String> trusted, List<String> legacy})> _recentProjectRoots() async {
    try {
      final preferences = await SharedPreferences.getInstance().timeout(
        const Duration(milliseconds: 250),
      );
      return (
        trusted: preferences.getStringList(recentProjectOriginsPrefsKey) ?? [],
        legacy: preferences.getStringList(recentProjectRootsPrefsKey) ?? [],
      );
    } catch (error) {
      appLog('warn', 'project_state', '_recentProjectRoots 忽略了错误: $error');
      return (trusted: <String>[], legacy: <String>[]);
    }
  }

  Future<bool> _rememberProjectsRoot(String root) async {
    try {
      final preferences = await SharedPreferences.getInstance().timeout(
        const Duration(milliseconds: 250),
      );
      return await rememberProjectRoot(preferences, root);
    } catch (error) {
      appLog('warn', 'project_state', '_rememberProjectsRoot 忽略了错误: $error');
      return false;
    }
  }

  bool _isActiveJob(JsonMap? job) {
    final jobState = job?['state']?.toString();
    final recoveryState = job?['recovery_state']?.toString();
    return (jobState == 'queued' || jobState == 'running') &&
        (recoveryState == null || recoveryState == 'worker_attached');
  }

  void _markEngineJobRecoverable(Object error, {required bool export}) {
    if (error is! EngineException ||
        !const <String>{
          'ENGINE_EXITED',
          'ENGINE_NOT_RUNNING',
          'ENGINE_TIMEOUT',
          'ENGINE_WRITE_FAILED',
          'ENGINE_DISPOSED',
        }.contains(error.code)) {
      return;
    }
    ref.read(engineBootstrapProvider.notifier).markUnavailable(error);
    final current = export ? state.exportJob : state.job;
    if (current == null) return;
    final recoverable = <String, dynamic>{
      ...current,
      'state': 'failed',
      'recovery_state': 'stale_recoverable',
      'recoverable': true,
      'error_code': error.code,
      'error_message': error.message,
    };
    state = export
        ? state.copyWith(exportJob: recoverable)
        : state.copyWith(job: recoverable);
  }

  Rect? _draftRect(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.cast<String, dynamic>();
    final x1 = (map['x1'] as num?)?.toDouble();
    final y1 = (map['y1'] as num?)?.toDouble();
    final x2 = (map['x2'] as num?)?.toDouble();
    final y2 = (map['y2'] as num?)?.toDouble();
    if ([x1, y1, x2, y2].any((value) => value == null)) return null;
    return Rect.fromLTRB(x1!, y1!, x2!, y2!);
  }

  /// 等价 app.dart:_normalizeRoi(430)。原始像素坐标 → 归一化 [0,1]。
  Rect _normalizeRoi(Map<String, dynamic> roi, Map<String, dynamic> video) {
    final width = (video['width'] as num?)?.toDouble() ?? 1;
    final height = (video['height'] as num?)?.toDouble() ?? 1;
    final x1 = (roi['x1'] as num?)?.toDouble() ?? 0;
    final y1 = (roi['y1'] as num?)?.toDouble() ?? 0;
    final x2 = (roi['x2'] as num?)?.toDouble() ?? width;
    final y2 = (roi['y2'] as num?)?.toDouble() ?? height;
    return Rect.fromLTRB(
      (x1 / width).clamp(0.0, 1.0).toDouble(),
      (y1 / height).clamp(0.0, 1.0).toDouble(),
      (x2 / width).clamp(0.0, 1.0).toDouble(),
      (y2 / height).clamp(0.0, 1.0).toDouble(),
    );
  }

  Rect? _normalizeBbox(List<dynamic> bbox, Map<String, dynamic> video) {
    if (bbox.length != 4 || bbox.any((value) => value is! num)) return null;
    final width = (video['width'] as num?)?.toDouble() ?? 0;
    final height = (video['height'] as num?)?.toDouble() ?? 0;
    if (width <= 0 || height <= 0) return null;
    final x1 = (bbox[0] as num).toDouble();
    final y1 = (bbox[1] as num).toDouble();
    final x2 = (bbox[2] as num).toDouble();
    final y2 = (bbox[3] as num).toDouble();
    if (x2 <= x1 || y2 <= y1) return null;
    return Rect.fromLTRB(
      (x1 / width).clamp(0.0, 1.0).toDouble(),
      (y1 / height).clamp(0.0, 1.0).toDouble(),
      (x2 / width).clamp(0.0, 1.0).toDouble(),
      (y2 / height).clamp(0.0, 1.0).toDouble(),
    );
  }
}

final NotifierProvider<ProjectNotifier, ProjectState> projectProvider =
    NotifierProvider<ProjectNotifier, ProjectState>(ProjectNotifier.new);

String? _playbackVideoPath(JsonMap? video) => video?['source_path']?.toString();
