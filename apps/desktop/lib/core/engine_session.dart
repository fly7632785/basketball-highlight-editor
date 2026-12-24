typedef JsonMap = Map<String, dynamic>;

class AnalysisPrepareOptions {
  const AnalysisPrepareOptions({
    this.portraitFollow = false,
    this.shooterGrouping = false,
  });

  final bool portraitFollow;
  final bool shooterGrouping;

  bool get enabled => portraitFollow || shooterGrouping;

  JsonMap toJson() => {
    'portrait_follow': portraitFollow,
    'shooter_grouping': shooterGrouping,
  };
}

abstract interface class EngineTransport {
  Future<JsonMap> request(String command, JsonMap payload);
}

class EngineSession {
  EngineSession(this.client);

  final EngineTransport client;

  Future<JsonMap> hello() => client.request('hello', <String, dynamic>{});

  Future<JsonMap> createProject({
    required String name,
    required String rootPath,
    String? projectId,
    String language = 'zh-CN',
  }) {
    return client.request('create_project', <String, dynamic>{
      'name': name,
      'root_path': rootPath,
      'language': language,
      ...?_optionalEntry('project_id', projectId),
    });
  }

  Future<JsonMap> updateProjectSettings({
    required String projectRoot,
    String? name,
    String? themeMode,
  }) {
    return client.request('update_project_settings', <String, dynamic>{
      'project_root': projectRoot,
      ...?_optionalEntry('name', name),
      ...?_optionalEntry('theme_mode', themeMode),
    });
  }

  Future<JsonMap> getAnalysisMode({required String projectRoot}) {
    return client.request('get_analysis_mode', <String, dynamic>{
      'project_root': projectRoot,
    });
  }

  Future<JsonMap> setAnalysisMode({
    required String projectRoot,
    required String mode,
  }) {
    return client.request('set_analysis_mode', <String, dynamic>{
      'project_root': projectRoot,
      'mode': mode,
    });
  }

  Future<JsonMap> getWorkflowDraft({required String projectRoot}) {
    return client.request('get_workflow_draft', <String, dynamic>{
      'project_root': projectRoot,
    });
  }

  Future<JsonMap> saveWorkflowDraft({
    required String projectRoot,
    required JsonMap draft,
  }) {
    return client.request('save_workflow_draft', <String, dynamic>{
      'project_root': projectRoot,
      'draft': draft,
    });
  }

  Future<JsonMap> clearWorkflowDraft({required String projectRoot}) {
    return client.request('clear_workflow_draft', <String, dynamic>{
      'project_root': projectRoot,
    });
  }

  Future<JsonMap> openProject({required String projectRoot}) {
    return client.request('open_project', <String, dynamic>{
      'project_root': projectRoot,
    });
  }

  Future<JsonMap> deleteProject({required String projectRoot}) {
    return client.request('delete_project', <String, dynamic>{
      'project_root': projectRoot,
    });
  }

  Future<JsonMap> listRecentProjects({
    required List<String> roots,
    int limit = 20,
  }) {
    return client.request('list_recent_projects', <String, dynamic>{
      'roots': roots,
      'limit': limit,
    });
  }

  Future<JsonMap> listRecentProjectsInRoot({
    required String knownRoot,
    int limit = 20,
  }) {
    return listRecentProjects(roots: [knownRoot], limit: limit);
  }

  Future<JsonMap> inspectVideo({required String videoPath}) {
    return client.request('inspect_video', <String, dynamic>{
      'video_path': videoPath,
    });
  }

  Future<JsonMap> linkVideo({
    required String projectRoot,
    required String videoPath,
  }) {
    return client.request('link_video', <String, dynamic>{
      'project_root': projectRoot,
      'video_path': videoPath,
    });
  }

  Future<JsonMap> relinkVideo({
    required String projectRoot,
    required String videoId,
    required String videoPath,
  }) {
    return client.request('relink_video', <String, dynamic>{
      'project_root': projectRoot,
      'video_id': videoId,
      'video_path': videoPath,
    });
  }

  Future<JsonMap> relinkVideoSource({
    required String projectRoot,
    required String videoId,
    required String newPath,
  }) {
    return client.request('relink_video_source', <String, dynamic>{
      'project_root': projectRoot,
      'video_id': videoId,
      'new_path': newPath,
    });
  }

  Future<JsonMap> setVideoUserRotation({
    required String projectRoot,
    required String videoId,
    required int userRotation,
    bool clearAnalysis = false,
  }) {
    return client.request('set_video_user_rotation', <String, dynamic>{
      'project_root': projectRoot,
      'video_id': videoId,
      'user_rotation': userRotation,
      if (clearAnalysis) 'clear_analysis': true,
    });
  }

  Future<JsonMap> reorderVideos({
    required String projectRoot,
    required List<String> videoIds,
  }) {
    return client.request('reorder_videos', <String, dynamic>{
      'project_root': projectRoot,
      'video_ids': videoIds,
    });
  }

  Future<JsonMap> setAnalysisQueue({
    required String projectRoot,
    required List<String> videoIds,
    double beforeSeconds = 3,
    double afterSeconds = 1,
  }) {
    return client.request('set_analysis_queue', <String, dynamic>{
      'project_root': projectRoot,
      'video_ids': videoIds,
      'before_seconds': beforeSeconds,
      'after_seconds': afterSeconds,
    });
  }

  Future<JsonMap> extractPreview({
    required String projectRoot,
    required String videoId,
    int timeMs = 1000,
    bool shooterCover = false,
  }) {
    return client.request('extract_preview', <String, dynamic>{
      'project_root': projectRoot,
      'video_id': videoId,
      'time_ms': timeMs,
      if (shooterCover) 'shooter_cover': true,
    });
  }

  Future<JsonMap> setAnalysisRange({
    required String projectRoot,
    required String videoId,
    required int startMs,
    required int endMs,
  }) {
    return client.request('set_analysis_range', <String, dynamic>{
      'project_root': projectRoot,
      'video_id': videoId,
      'start_ms': startMs,
      'end_ms': endMs,
    });
  }

  Future<JsonMap> suggestRoi({
    required String projectRoot,
    required String videoId,
    String? modelPath,
    int? startMs,
    double? sampleFps,
    double? duration,
    int? maxSamples,
    double? confidence,
  }) {
    return client.request('suggest_roi', <String, dynamic>{
      'project_root': projectRoot,
      'video_id': videoId,
      ...?_optionalEntry('model_path', modelPath),
      ...?_optionalEntry('start_ms', startMs),
      ...?_optionalEntry('sample_fps', sampleFps),
      ...?_optionalEntry('duration', duration),
      ...?_optionalEntry('max_samples', maxSamples),
      ...?_optionalEntry('confidence', confidence),
    });
  }

  Future<JsonMap> saveRoi({
    required String projectRoot,
    required String videoId,
    required num x1,
    required num y1,
    required num x2,
    required num y2,
    String? name,
    JsonMap? calibration,
  }) {
    return client.request('save_roi', <String, dynamic>{
      'project_root': projectRoot,
      'video_id': videoId,
      'x1': x1,
      'y1': y1,
      'x2': x2,
      'y2': y2,
      ...?_optionalEntry('name', name),
      ...?_optionalEntry('calibration', calibration),
    });
  }

  Future<JsonMap> startAnalysis({
    required String projectRoot,
    required String videoId,
    double? sampleFps,
    double? windowSeconds,
    double? beforeSeconds,
    double? afterSeconds,
    int? proxyWidth,
    int? proxyHeight,
    double? proxyFps,
    String? modelPath,
    String? mode,
    AnalysisPrepareOptions prepareOptions = const AnalysisPrepareOptions(),
    List<String>? prepareVideoIds,
  }) {
    return client.request('start_analysis', <String, dynamic>{
      'project_root': projectRoot,
      'video_id': videoId,
      ...?_optionalEntry('sample_fps', sampleFps),
      ...?_optionalEntry('window_seconds', windowSeconds),
      ...?_optionalEntry('before_seconds', beforeSeconds),
      ...?_optionalEntry('after_seconds', afterSeconds),
      ...?_optionalEntry('proxy_width', proxyWidth),
      ...?_optionalEntry('proxy_height', proxyHeight),
      ...?_optionalEntry('proxy_fps', proxyFps),
      ...?_optionalEntry('model_path', modelPath),
      ...?_optionalEntry('mode', mode),
      if (prepareOptions.enabled) 'prepare_options': prepareOptions.toJson(),
      if (prepareOptions.enabled && prepareVideoIds != null)
        'prepare_video_ids': prepareVideoIds,
    });
  }

  Future<JsonMap> resumeAnalysisPrepare({
    required String projectRoot,
    required String jobId,
    String? stage,
  }) => client.request('resume_analysis_prepare', {
    'project_root': projectRoot,
    'job_id': jobId,
    ...?_optionalEntry('stage', stage),
  });

  Future<JsonMap> pauseAnalysisPrepare({
    required String projectRoot,
    required String jobId,
  }) => client.request('pause_analysis_prepare', {
    'project_root': projectRoot,
    'job_id': jobId,
  });

  Future<JsonMap> retryAnalysis({
    required String projectRoot,
    required String videoId,
    required String jobId,
    double? sampleFps,
    double? windowSeconds,
    double? beforeSeconds,
    double? afterSeconds,
    int? proxyWidth,
    int? proxyHeight,
    double? proxyFps,
    String? modelPath,
    String? mode,
  }) {
    return client.request('retry_analysis', <String, dynamic>{
      'project_root': projectRoot,
      'video_id': videoId,
      'job_id': jobId,
      ...?_optionalEntry('sample_fps', sampleFps),
      ...?_optionalEntry('window_seconds', windowSeconds),
      ...?_optionalEntry('before_seconds', beforeSeconds),
      ...?_optionalEntry('after_seconds', afterSeconds),
      ...?_optionalEntry('proxy_width', proxyWidth),
      ...?_optionalEntry('proxy_height', proxyHeight),
      ...?_optionalEntry('proxy_fps', proxyFps),
      ...?_optionalEntry('model_path', modelPath),
      ...?_optionalEntry('mode', mode),
    });
  }

  Future<JsonMap> retryExport({
    required String projectRoot,
    required String jobId,
    String? tempDir,
  }) {
    return client.request('retry_export', <String, dynamic>{
      'project_root': projectRoot,
      'job_id': jobId,
      ...?_optionalEntry('temp_dir', tempDir),
    });
  }

  Future<JsonMap> resumeExport({
    required String projectRoot,
    required String jobId,
    required int revision,
    required bool skip,
    String? tempDir,
  }) {
    return client.request('resume_export', <String, dynamic>{
      'project_root': projectRoot,
      'job_id': jobId,
      'revision': revision,
      if (skip) 'skip': true,
      ...?_optionalEntry('temp_dir', tempDir),
    });
  }

  Future<JsonMap> getJob({required String projectRoot, required String jobId}) {
    return client.request('get_job', <String, dynamic>{
      'project_root': projectRoot,
      'job_id': jobId,
    });
  }

  Future<JsonMap> getActiveJobs({
    required String projectRoot,
    String? videoId,
    String jobType = 'analysis',
  }) {
    return client.request('get_active_jobs', <String, dynamic>{
      'project_root': projectRoot,
      ...?_optionalEntry('job_type', jobType == 'analysis' ? null : jobType),
      ...?_optionalEntry('video_id', videoId),
    });
  }

  Future<JsonMap> getLatestJob({
    required String projectRoot,
    String? videoId,
    String jobType = 'analysis',
  }) {
    return client.request('get_latest_job', <String, dynamic>{
      'project_root': projectRoot,
      ...?_optionalEntry('job_type', jobType == 'analysis' ? null : jobType),
      ...?_optionalEntry('video_id', videoId),
    });
  }

  Future<JsonMap> cancelJob({
    required String projectRoot,
    required String jobId,
  }) {
    return client.request('cancel_job', <String, dynamic>{
      'project_root': projectRoot,
      'job_id': jobId,
    });
  }

  Stream<JsonMap> pollJob({
    required String projectRoot,
    required String jobId,
    Duration interval = const Duration(seconds: 1),
  }) async* {
    while (true) {
      final payload = await getJob(projectRoot: projectRoot, jobId: jobId);
      yield payload;
      if (_isTerminalJob(payload)) return;
      if (interval > Duration.zero) await Future<void>.delayed(interval);
    }
  }

  Future<JsonMap> waitForJob({
    required String projectRoot,
    required String jobId,
    Duration interval = const Duration(seconds: 1),
  }) async {
    JsonMap? latest;
    await for (final payload in pollJob(
      projectRoot: projectRoot,
      jobId: jobId,
      interval: interval,
    )) {
      latest = payload;
    }
    return latest ?? <String, dynamic>{};
  }

  /// 不按档位筛选时引擎默认连「非投篮」片段一起返回（带 `is_non_shot`），
  /// 传 [includeNonShot] 可以改。
  Future<JsonMap> listCandidates({
    required String projectRoot,
    String? videoId,
    bool? includeNonShot,
  }) {
    return client.request('list_candidates', <String, dynamic>{
      'project_root': projectRoot,
      ...?_optionalEntry('video_id', videoId),
      ...?_optionalEntry('include_non_shot', includeNonShot),
    });
  }

  /// 标记或恢复「非投篮」，只改标记，不动原来的审核结果、分值和标签。
  Future<JsonMap> setCandidatesNonShot({
    required String projectRoot,
    required List<String> candidateIds,
    required bool nonShot,
  }) {
    return client.request('set_candidates_non_shot', <String, dynamic>{
      'project_root': projectRoot,
      'candidate_ids': candidateIds,
      'non_shot': nonShot,
    });
  }

  /// [shotPoints] 只能是 1、2、3；传 null 清除，回到默认 2 分。
  Future<JsonMap> setCandidatesShotPoints({
    required String projectRoot,
    required List<String> candidateIds,
    required int? shotPoints,
  }) {
    return client.request('set_candidates_shot_points', <String, dynamic>{
      'project_root': projectRoot,
      'candidate_ids': candidateIds,
      'shot_points': shotPoints,
    });
  }

  Future<JsonMap> createManualCandidate({
    required String projectRoot,
    required String videoId,
    required int startMs,
    required int endMs,
    int? eventTimeMs,
  }) {
    return client.request('create_manual_candidate', <String, dynamic>{
      'project_root': projectRoot,
      'video_id': videoId,
      'start_ms': startMs,
      'end_ms': endMs,
      ...?_optionalEntry('event_time_ms', eventTimeMs),
    });
  }

  Future<JsonMap> listPlayers({required String projectRoot}) {
    return client.request('list_players', <String, dynamic>{
      'project_root': projectRoot,
    });
  }

  Future<JsonMap> createPlayer({
    required String projectRoot,
    required String name,
  }) {
    return client.request('create_player', <String, dynamic>{
      'project_root': projectRoot,
      'name': name,
    });
  }

  Future<JsonMap> deletePlayer({
    required String projectRoot,
    required String playerId,
  }) {
    return client.request('delete_player', <String, dynamic>{
      'project_root': projectRoot,
      'player_id': playerId,
    });
  }

  Future<JsonMap> setCandidatePlayer({
    required String projectRoot,
    required String candidateId,
    String? playerId,
  }) {
    return client.request('set_candidate_player', <String, dynamic>{
      'project_root': projectRoot,
      'candidate_id': candidateId,
      'player_id': playerId,
    });
  }

  Future<JsonMap> changeCandidateTags({
    required String projectRoot,
    required String candidateId,
    required String operation,
    List<String>? playerIds,
    String? playerId,
  }) => client.request(operation, {
    'project_root': projectRoot,
    'candidate_id': candidateId,
    ...?_optionalEntry('player_ids', playerIds),
    ...?_optionalEntry('player_id', playerId),
  });

  Future<JsonMap> setCandidatesPlayer({
    required String projectRoot,
    required List<String> candidateIds,
    String? playerId,
  }) {
    return client.request('set_candidates_player', <String, dynamic>{
      'project_root': projectRoot,
      'candidate_ids': candidateIds,
      'player_id': playerId,
    });
  }

  Future<JsonMap> listReviewHistory({
    required String projectRoot,
    required String candidateId,
  }) {
    return client.request('list_review_history', <String, dynamic>{
      'project_root': projectRoot,
      'candidate_id': candidateId,
    });
  }

  Future<JsonMap> startReview({
    required String projectRoot,
    required String candidateId,
    String? reviewStartedAt,
  }) {
    return client.request('start_review', <String, dynamic>{
      'project_root': projectRoot,
      'candidate_id': candidateId,
      ...?_optionalEntry('review_started_at', reviewStartedAt),
    });
  }

  Future<JsonMap> reviewCandidate({
    required String projectRoot,
    required String candidateId,
    required String status,
    String? note,
    String? reason,
  }) {
    return client.request('review_candidate', <String, dynamic>{
      'project_root': projectRoot,
      'candidate_id': candidateId,
      'status': status,
      ...?_optionalEntry('note', note),
      ...?_optionalEntry('reason', reason),
    });
  }

  Future<JsonMap> updateClipRange({
    required String projectRoot,
    required String candidateId,
    required int startMs,
    required int endMs,
  }) {
    return client.request('update_clip_range', <String, dynamic>{
      'project_root': projectRoot,
      'candidate_id': candidateId,
      'start_ms': startMs,
      'end_ms': endMs,
    });
  }

  Future<JsonMap> updateClipRanges({
    required String projectRoot,
    required List<String> candidateIds,
    required int beforeMs,
    required int afterMs,
    bool overwriteManual = false,
  }) {
    return client.request('update_clip_ranges', <String, dynamic>{
      'project_root': projectRoot,
      'candidate_ids': candidateIds,
      'before_ms': beforeMs,
      'after_ms': afterMs,
      'overwrite_manual': overwriteManual,
    });
  }

  Future<JsonMap> listShooters(String root) =>
      client.request('list_shooters', {'project_root': root});

  Future<JsonMap> editShooters(String root, JsonMap edit) =>
      client.request('edit_shooters', {...edit, 'project_root': root});

  Future<JsonMap> startShooterGrouping(
    String root, {
    String scope = 'goals',
    bool forceFull = false,
  }) => client.request('start_shooter_grouping', {
    'project_root': root,
    'scope': scope,
    if (forceFull) 'force_full': true,
  });

  Future<JsonMap> previewShooterExport(
    String root, {
    String mode = 'merge_by_player',
    List<String>? playerIds,
    Map<String, String>? playerDisplayNames,
    List<String>? tiers,
    List<String>? tags,
    bool? includeNonShot,
  }) => client.request('preview_shooter_export', {
    'project_root': root,
    'mode': mode,
    'player_scope': 'shooter',
    ...?_optionalEntry('player_ids', playerIds),
    if (playerDisplayNames != null && playerDisplayNames.isNotEmpty)
      'player_display_names': playerDisplayNames,
    ...?_optionalEntry('tiers', tiers),
    ...?_optionalEntry('tags', tags),
    ...?_optionalEntry('include_non_shot', includeNonShot),
  });

  Future<JsonMap> startExport({
    required String projectRoot,
    String? videoId,
    String mode = 'separate',
    String? outputDir,
    String? outputPath,
    String? tempDir,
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
  }) {
    return client.request('start_export', <String, dynamic>{
      'project_root': projectRoot,
      ...?_optionalEntry('video_id', videoId),
      'mode': mode,
      if (mode == 'separate' || mode == 'merge_by_player') 'resumable': true,
      ...?_optionalEntry('tiers', tiers),
      ...?_optionalEntry('exclude_candidate_ids', excludeCandidateIds),
      if (playerScope == 'shooter')
        ...?_optionalEntry('tags', tags)
      else if (tiers != null)
        'tags': tags,
      ...?_optionalEntry('output_dir', outputDir),
      ...?_optionalEntry('output_path', outputPath),
      ...?_optionalEntry('temp_dir', tempDir),
      ...?_optionalEntry('player_scope', playerScope),
      ...?_optionalEntry('player_ids', playerIds),
      if (playerDisplayNames != null && playerDisplayNames.isNotEmpty)
        'player_display_names': playerDisplayNames,
      ...?_optionalEntry('include_unassigned', includeUnassigned),
      ...?_optionalEntry('include_non_shot', includeNonShot),
      if (effect != 'none') 'effect': effect,
      if (framing != 'original') 'framing': framing,
    });
  }

  Future<JsonMap> listExports({required String projectRoot, int limit = 20}) {
    return client.request('list_exports', <String, dynamic>{
      'project_root': projectRoot,
      'limit': limit,
      'include_pending': true,
    });
  }

  Future<JsonMap> getStatistics({required String projectRoot}) {
    return client.request('get_statistics', <String, dynamic>{
      'project_root': projectRoot,
    });
  }

  Future<JsonMap> getProjectDetails({required String projectRoot}) {
    return client.request('get_project_details', <String, dynamic>{
      'project_root': projectRoot,
    });
  }

  Future<JsonMap> cleanupArtifacts({
    required String projectRoot,
    bool includeExports = false,
  }) {
    return client.request('cleanup_artifacts', <String, dynamic>{
      'project_root': projectRoot,
      'include_exports': includeExports,
    });
  }

  bool _isTerminalJob(JsonMap payload) {
    final job = payload['job'];
    if (job is! Map) return false;
    final state = job['state'];
    return state == 'completed' || state == 'failed' || state == 'cancelled';
  }

  JsonMap? _optionalEntry(String key, Object? value) {
    return value == null ? null : <String, dynamic>{key: value};
  }
}
