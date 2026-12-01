part of '../../mobile_app_state.dart';

class MobileExportRequest {
  MobileExportRequest({
    required ExportScope scope,
    required this.mode,
    required this.framing,
    required Iterable<Candidate> candidates,
  }) : scope = scope.active
           ? ExportScope.only(
               Set.unmodifiable(scope.players),
               includeUntagged: scope.includeUntagged,
               tiers: Set.unmodifiable(scope.tiers),
             )
           : ExportScope.anyTag(tiers: Set.unmodifiable(scope.tiers)),
       candidates = List.unmodifiable(
         candidates.map(
           (clip) =>
               clip.copyWith(players: List.unmodifiable(clip.effectivePlayers)),
         ),
       );

  final ExportScope scope;
  final MobileOutputMode mode;
  final ExportFraming framing;
  final List<Candidate> candidates;

  late final List<LabelExportGroup> groups = labelExportGroups(
    candidates,
    scope: scope,
  );

  int get outputCount => switch (mode) {
    MobileOutputMode.clips => candidates.length,
    MobileOutputMode.merged => candidates.isEmpty ? 0 : 1,
    MobileOutputMode.labels => groups.length,
  };

  MobileExportRequest withFraming(ExportFraming value) => MobileExportRequest(
    scope: scope,
    mode: mode,
    framing: value,
    candidates: candidates,
  );

  Map<String, dynamic> toJson() => {
    'mode': mode.name,
    'framing': framing.name,
    'candidates': candidates.map((candidate) => candidate.toJson()).toList(),
    'tiers': scope.tiers.map((tier) => tier.name).toList(),
    if (scope.active) 'players': scope.players.toList(),
    'include_untagged': scope.includeUntagged,
  };

  factory MobileExportRequest.fromJson(Map<String, dynamic> data) {
    final tiers = (data['tiers'] as List)
        .map((value) => MobileTier.values.byName(value as String))
        .toSet();
    final players = data['players'] as List?;
    return MobileExportRequest(
      scope: players != null
          ? ExportScope.only(
              players.cast<String>().toSet(),
              includeUntagged: data['include_untagged'] == true,
              tiers: tiers,
            )
          : ExportScope.anyTag(tiers: tiers),
      mode: MobileOutputMode.values.byName(data['mode'] as String),
      framing: ExportFraming.values.byName(data['framing'] as String),
      candidates: (data['candidates'] as List).map(
        (value) => Candidate.fromJson(value as Map<String, dynamic>),
      ),
    );
  }
}

extension MobileExportRecovery on MobileAppState {
  static const _exportIntentName = '.bhe-export.json';

  // Native encoders publish the final filename atomically. Save the task
  // before calling them so that a lost response can be recovered from disk.
  Future<File> _writeExportIntent(Directory directory, _MobileExportTask task) =>
      File(path.join(directory.path, _exportIntentName)).writeAsString(
        jsonEncode(
          ExportHistoryEntry(
            id: task.id,
            createdAt: task.createdAt,
            mode: task.request.mode.name,
            plannedCount: task.request.outputCount,
            durationMs: task.priorDurationMs,
            files: const [],
            recovery: task.toJson(),
          ).toJson(),
        ),
        flush: true,
      );

  Future<void> _clearExportIntent(
    File? intent,
    _MobileExportTask task, {
    required bool saved,
  }) async {
    if (intent == null || !saved || hasUncertainExport) return;
    try {
      final known = task.files.map((file) => file.path).toSet();
      final unrecorded = await intent.parent.list(followLinks: false).any(
        (file) => file is File &&
            path.extension(file.path) == '.mp4' &&
            !path.basename(file.path).startsWith('.') &&
            !known.contains(file.path),
      );
      if (unrecorded) return;
      await intent.delete();
    } on FileSystemException catch (error, stack) {
      MobileDiagnostics.instance.error(
        error, stack, operation: 'export.history.recovery',
      );
    }
  }

  Future<void> _recoverPublishedExports() async {
    final id = project.id, session = _projectSession, run = _exportRun;
    bool current() =>
        !_disposed &&
        project.id == id &&
        _projectSession == session &&
        _exportRun == run;
    final root = Directory(await _projectPath(id, area: 'exports'));
    if (!current() || !await root.exists()) return;
    final byTask = <String, List<_ExportIntent>>{};
    await for (final dir in root.list(followLinks: false)) {
      if (!current()) return;
      if (dir is! Directory) continue;
      final intent = File(path.join(dir.path, _exportIntentName));
      if (!await intent.exists()) continue;
      try {
        final saved = ExportHistoryEntry.fromJson(
          jsonDecode(await intent.readAsString()),
          allowEmpty: true,
        );
        final revision = saved?.recovery?['revision'];
        if (saved == null || revision is! int) continue;
        (byTask[saved.id] ??= []).add((
          file: intent,
          entry: saved,
          revision: revision,
        ));
      } on Object catch (error, stack) {
        MobileDiagnostics.instance.error(
          error,
          stack,
          operation: 'export.history.recovery',
        );
      }
    }
    for (final rounds in byTask.values) {
      if (!current()) return;
      try {
        await _recoverExportRounds(rounds, root.path, id, run, current);
      } on Object catch (error, stack) {
        MobileDiagnostics.instance.error(
          error,
          stack,
          operation: 'export.history.recovery',
        );
      }
    }
  }

  Future<void> _recoverExportRounds(
    List<_ExportIntent> rounds,
    String root,
    String projectId,
    int run,
    bool Function() current,
  ) async {
    rounds.sort((a, b) {
      final revision = a.revision.compareTo(b.revision);
      return revision == 0 ? a.file.path.compareTo(b.file.path) : revision;
    });
    final newest = rounds.last;
    final previous = project.exportHistory
        .where((entry) => entry.id == newest.entry.id)
        .firstOrNull;
    final recordedRevision = previous?.recovery?['revision'];
    var snapshot = newest.entry.copyWith(files: previous?.files);
    if (previous != null &&
        recordedRevision is int &&
        recordedRevision >= newest.revision) {
      // A completed history entry omits the frozen request. The intent still
      // has it, along with the filenames needed to verify cleanup.
      snapshot = ExportHistoryEntry(
        id: previous.id,
        createdAt: previous.createdAt,
        mode: previous.mode,
        plannedCount: previous.plannedCount,
        durationMs: previous.durationMs,
        files: previous.files,
        recovery: {...?newest.entry.recovery, ...?previous.recovery},
      );
    }
    final task = await _restoreExportTask(snapshot, projectId);
    if (task == null || !current()) return;
    final request = task.request;
    final labels = request.mode == MobileOutputMode.labels;
    final indicesByName = {
      for (var index = 0; index < request.outputCount; index++)
        (labels
                ? 'group_${index + 1}.mp4'
                : clipFileName(
                    index + 1,
                    request.candidates[index],
                    projectName: task.projectName,
                  )):
            index,
    };
    final originalCount = task.outputs.length;
    final delivered = <_ExportIntent, Map<int, String>>{};
    for (final round in rounds) {
      if (round.entry.mode != request.mode.name ||
          round.entry.plannedCount != request.outputCount) {
        continue;
      }
      final files = delivered[round] = {};
      await for (final file in round.file.parent.list(followLinks: false)) {
        if (!current()) return;
        final index = indicesByName[path.basename(file.path)];
        if (index == null || file is! File || await file.length() <= 0) {
          continue;
        }
        files[index] = file.path;
        // Keep an already recorded path, or the earliest delivered copy.
        task.outputs.putIfAbsent(
          index,
          () => LabelExportFile(
            labels ? request.groups[index].label : null,
            file.path,
          ),
        );
        task.skipped.remove(index);
        if (task.failedIndex == index) task.failedIndex = null;
      }
    }
    if (!current()) return;
    if (task.outputs.length > originalCount &&
        !await _checkpointExportTask(task, 0, run, recovering: true)) {
      return;
    }
    if (!current()) return;
    final recorded = project.exportHistory
        .where((entry) => entry.id == task.id)
        .firstOrNull;
    final recordedPaths = {
      for (final file in recorded?.files ?? const <ExportHistoryFile>[])
        file.outputIndex: path.normalize(path.join(root, file.relativePath)),
    };
    for (final item in delivered.entries) {
      if (!current()) return;
      if (item.value.isNotEmpty &&
          (item.key.revision < task.revision || task.pending.isEmpty) &&
          item.value.entries.every(
            (file) => recordedPaths[file.key] == file.value,
          )) {
        await _clearExportIntent(item.key.file, task, saved: true);
      }
    }
  }

  Future<bool> resumeExportTask(
    String taskId,
    int revision, {
    bool skip = false,
  }) async {
    if (projectTransitioning ||
        exportStartBlockReason != null ||
        hasUncertainExport) {
      return false;
    }
    final session = _projectSession, projectId = project.id;
    final entry = project.exportHistory
        .where((item) => item.id == taskId)
        .firstOrNull;
    final task = _exportTask?.id == taskId
        ? _exportTask
        : entry == null
        ? null
        : await _restoreExportTask(entry, projectId);
    if (_disposed ||
        _projectSession != session ||
        projectTransitioning ||
        exportStartBlockReason != null ||
        hasUncertainExport ||
        task == null ||
        task.revision != revision ||
        task.outputs.isEmpty ||
        task.pending.isEmpty ||
        (skip && task.failedIndex == null)) {
      return false;
    }
    // A concurrently recovered task may have replaced the snapshot we read.
    final currentRevision = _exportTask?.id == taskId
        ? _exportTask!.revision
        : project.exportHistory
              .where((item) => item.id == taskId)
              .firstOrNull
              ?.recovery?['revision'];
    if (currentRevision != revision) return false;
    if (entry != null) {
      for (final file in entry.files) {
        if (task.outputs[file.outputIndex] case final output?
            when file.savedToGallery) {
          gallerySavedPaths.add(output.path);
        }
      }
    }
    final next = task.resume(skip: skip, durationMs: entry?.durationMs ?? 0);
    unawaited(_runExportRequest(next.request, task: next));
    return true;
  }

  Future<_MobileExportTask?> _restoreExportTask(
    ExportHistoryEntry entry,
    String projectId,
  ) async {
    final recovery = entry.recovery;
    if (recovery == null) return null;
    try {
      final root = await _projectPath(projectId, area: 'exports');
      final request = MobileExportRequest.fromJson(
        recovery['request'] as Map<String, dynamic>,
      );
      if (request.outputCount != entry.plannedCount ||
          request.mode.name != entry.mode ||
          request.mode == MobileOutputMode.merged) {
        return null;
      }
      final skipped = (recovery['skipped'] as List).cast<int>().toSet();
      final outputs = <int, LabelExportFile>{};
      for (final file in entry.files) {
        final index = file.outputIndex;
        final output = path.normalize(path.join(root, file.relativePath));
        if (index == null ||
            index < 0 ||
            index >= entry.plannedCount ||
            path.isAbsolute(file.relativePath) ||
            !path.isWithin(root, output) ||
            outputs.containsKey(index) ||
            skipped.contains(index)) {
          return null;
        }
        outputs[index] = LabelExportFile(
          request.mode == MobileOutputMode.labels
              ? request.groups[index].label
              : null,
          output,
        );
      }
      final failedIndex = recovery['failed_index'] as int?;
      if (skipped.any((index) => index < 0 || index >= entry.plannedCount) ||
          (failedIndex != null &&
              (failedIndex < 0 ||
                  failedIndex >= entry.plannedCount ||
                  skipped.contains(failedIndex) ||
                  outputs.containsKey(failedIndex)))) {
        return null;
      }
      final rim = recovery['rim'] as Map<String, dynamic>?;
      return _MobileExportTask(
        id: entry.id,
        createdAt: entry.createdAt,
        request: request,
        source: VideoInfo.fromJson(recovery['source'] as Map<String, dynamic>),
        projectName: recovery['project_name'] as String,
        rim: rim == null ? null : Roi.fromJson(rim),
        revision: recovery['revision'] as int,
        priorDurationMs: entry.durationMs,
        outputs: outputs,
        skipped: skipped,
        failedIndex: failedIndex,
      );
    } on Object catch (error, stack) {
      MobileDiagnostics.instance.error(
        error,
        stack,
        operation: 'export.history.recovery',
      );
      return null;
    }
  }
}

typedef _ExportIntent = ({File file, ExportHistoryEntry entry, int revision});

class _MobileExportTask {
  _MobileExportTask({
    required this.id,
    required this.createdAt,
    required this.request,
    required this.source,
    required this.projectName,
    required this.rim,
    this.revision = 0,
    this.priorDurationMs = 0,
    Map<int, LabelExportFile>? outputs,
    Set<int>? skipped,
    this.failedIndex,
  }) : outputs = {...?outputs},
       skipped = {...?skipped};

  final String id;
  final DateTime createdAt;
  final MobileExportRequest request;
  final VideoInfo? source;
  final String projectName;
  final Roi? rim;
  final int revision;
  final int priorDurationMs;
  final Map<int, LabelExportFile> outputs;
  final Set<int> skipped;
  int? failedIndex;

  List<int> get pending => [
    for (var index = 0; index < request.outputCount; index++)
      if (!outputs.containsKey(index) && !skipped.contains(index)) index,
  ];

  List<LabelExportFile> get files => [
    for (final index in (outputs.keys.toList()..sort())) outputs[index]!,
  ];

  bool matchesSource(VideoInfo? video) =>
      source != null &&
      video != null &&
      source!.sizeBytes == video.sizeBytes &&
      (source!.sha256 == null
          ? source!.path == video.path
          : source!.sha256 == video.sha256);

  _MobileExportTask resume({required bool skip, required int durationMs}) =>
      _MobileExportTask(
        id: id,
        createdAt: createdAt,
        request: request,
        source: source,
        projectName: projectName,
        rim: rim,
        revision: revision + 1,
        priorDurationMs: durationMs,
        outputs: outputs,
        skipped: {...skipped, if (skip) failedIndex!},
      );

  Map<String, dynamic> toJson() => {
    if (pending.isNotEmpty) ...{
      'request': request.toJson(),
      'source': source?.toJson(),
      'project_name': projectName,
      'rim': rim?.toJson(),
    },
    'revision': revision,
    'skipped': skipped.toList(),
    if (failedIndex != null) 'failed_index': failedIndex,
    if (failedIndex != null && request.mode == MobileOutputMode.labels)
      'failed_label': request.groups[failedIndex!].label,
  };
}

typedef MobileExportFailure = ({
  String message,
  DiagnosticErrorRecord? diagnostic,
});

class MobileExportResult {
  const MobileExportResult({
    required this.request,
    required this.files,
    required this.cancelled,
    required this.failure,
    required this.portraitProgress,
    required this.audioSkipped,
    required this.mergedOverlapCount,
    required this.noBallCount,
    this.taskId,
    this.revision = 0,
    this.skippedCount = 0,
    this.failedIndex,
  });

  final MobileExportRequest request;
  final List<LabelExportFile> files;
  final bool cancelled;
  final MobileExportFailure? failure;
  final PortraitExportProgress? portraitProgress;
  final bool audioSkipped;
  final int? mergedOverlapCount;
  final int noBallCount;
  final String? taskId;
  final int revision;
  final int skippedCount;
  final int? failedIndex;
}
