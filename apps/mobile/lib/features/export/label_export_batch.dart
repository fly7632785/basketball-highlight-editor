part of '../../mobile_app_state.dart';

extension MobileLabelExport on MobileAppState {
  Future<void> exportByLabels({
    ExportScope scope = ExportScope.all,
    ExportFraming framing = ExportFraming.original,
    MobileExportRequest? request,
  }) => _exportByLabels(scope: scope, framing: framing, request: request);

  Future<void> _exportByLabels({
    required ExportScope scope,
    required ExportFraming framing,
    MobileExportRequest? request,
    _MobileExportTask? task,
  }) async {
    final run = _beginExport(
      framing,
      scope,
      MobileOutputMode.labels,
      request: request,
      task: task,
    );
    if (run == null) return;
    final activeTask = _exportTask!;
    final groups = activeTask.request.groups;
    final pending = activeTask.pending;
    final initialCount = activeTask.outputs.length;
    _batchExport = true;
    final watch = Stopwatch()..start();
    final id = project.id, session = _projectSession;
    bool current() =>
        !_disposed &&
        project.id == id &&
        _projectSession == session &&
        _exportRun == run;
    bool eligible() => current() && !exportCancelled && !_batchStopRequested;
    var groupCommitted = false;
    var cleanupUncertain = false;
    int? outputIndex;
    Directory? batchDirectory;
    File? exportIntent;
    try {
      exportBatchTotal = groups.length;
      if (pending.isEmpty && groups.isNotEmpty) return;
      if (task != null && !activeTask.matchesSource(project.video)) {
        errorMessage = '请先重新选择原视频。';
        return;
      }
      if (!await _matchesProjectVideo(applyResult: eligible)) {
        if (eligible()) {
          errorMessage ??= '请先重新选择原视频。';
          _notifyLabelExport();
        }
        return;
      }
      if (!eligible()) return;
      await _mutations.drained;
      if (!eligible()) return;
      if (groups.isEmpty) {
        errorMessage = '没有可导出的片段';
        _notifyLabelExport();
        return;
      }
      _historyActiveMode = 'labels';
      _historyPlannedCount = groups.length;
      final parent = Directory(await _projectPath(id, area: 'exports'));
      await parent.create(recursive: true);
      final batch = await parent.createTemp('labels_');
      batchDirectory = batch;
      if (!eligible()) return;
      final engine = framing == ExportFraming.portrait916
          ? _portraitEngine
          : exportEngine;
      if (engine is NativeMediaExportEngine) {
        exportIntent = await _writeExportIntent(batch, activeTask);
        if (!eligible()) return;
      }
      _exportPreflight = false;
      Future<void> exportGroups() async {
        for (final index in pending) {
          if (!eligible()) break;
          outputIndex = index;
          final group = groups[index];
          final ordered = [...group.candidates]
            ..sort((a, b) => a.startMs.compareTo(b.startMs));
          final path = '${batch.path}/group_${index + 1}.mp4';
          groupCommitted = false;
          _mergeCommitted = false;
          var first = true;
          final updates = framing == ExportFraming.portrait916
              ? _portraitEngine.exportPortrait(
                  video: project.video!,
                  candidates: ordered,
                  rim: activeTask.rim,
                  outputDirectory: batch.path,
                  mergedPath: path,
                  batchGroup: index + 1,
                )
              : engine is NativeMediaExportEngine
              ? engine.mergeClipsInBatch(
                  video: project.video!,
                  candidates: ordered,
                  outputPath: path,
                  batchGroup: index + 1,
                )
              : engine.mergeClips(
                  video: project.video!,
                  candidates: ordered,
                  outputPath: path,
                );
          await for (final update in updates) {
            if (!current()) return;
            if (first && exportCancelled && !update.committed) {
              await exportEngine.cancel();
            }
            first = false;
            if (!current()) return;
            if (update.committed ||
                (update.outputPath != null && !exportCancelled)) {
              groupCommitted = true;
              _mergeCommitted = true;
              exportCancelled = false;
            }
            _applyPortraitProgress(update);
            exportAudioSkipped |= update.skippedAudioTracks.isNotEmpty;
            exportMergedOverlapCount =
                (exportMergedOverlapCount ?? 0) +
                (update.mergedOverlapCount ?? 0);
            progress = (index + update.progress.clamp(0, 1)) / groups.length;
            progressMessage =
                '正在合成标签 ${index + 1}/${groups.length}：${group.label}';
            if (update.outputPath != null &&
                !exportedPaths.contains(update.outputPath)) {
              activeTask.outputs[index] = LabelExportFile(
                group.label,
                update.outputPath!,
              );
              exportBatchFiles = activeTask.files;
              exportedPaths = exportBatchFiles
                  .map((file) => file.path)
                  .toList();
              await _checkpointExportTask(
                activeTask,
                watch.elapsedMilliseconds,
                run,
              );
              if (!current()) return;
            }
            _notifyLabelExport();
          }
          if (!current() || _batchStopRequested || exportCancelled) break;
        }
      }

      if (engine is NativeMediaExportEngine) {
        await engine.withMergeBatch(
          exportGroups,
          onWaiting: () {
            if (current()) {
              progressMessage = '正在结束上一次导出';
              _notifyLabelExport();
            }
          },
        );
      } else {
        await exportGroups();
      }
      if (!current()) return;
      if (activeTask.outputs.length > initialCount) {
        final saved = await _submitProjectChange(
          (p) => p.copyWith(lastExportDurationMs: watch.elapsedMilliseconds),
          inverse: (before) => _restoreOperationFields(before, {'export'}),
          operation: 'export',
        );
        if (saved) MobileDiagnostics.instance.event('operation.completed');
      }
      if (!current()) return;
      progressMessage = exportBatchFiles.length == exportBatchTotal
          ? '按标签合成完成'
          : '部分导出已完成';
      _notifyLabelExport();
    } on Object catch (error, stack) {
      if (error is ExportDrainTimeout) {
        cleanupUncertain = true;
        _markExportUncertain(error, stack);
      }
      if (current()) {
        if (error is ExportDrainTimeout && groupCommitted) {
          if (await _submitProjectChange(
            (p) => p.copyWith(lastExportDurationMs: watch.elapsedMilliseconds),
            inverse: (before) => _restoreOperationFields(before, {'export'}),
            operation: 'export',
          )) {
            MobileDiagnostics.instance.event('operation.completed');
          }
        } else if (!_batchStopRequested && !exportCancelled) {
          if (error is! ExportDrainTimeout &&
              outputIndex != null &&
              !activeTask.outputs.containsKey(outputIndex)) {
            activeTask.failedIndex = outputIndex;
          }
          recordDiagnosticFailure(error, stack, operation: 'export');
        }
        _notifyLabelExport();
      } else {
        MobileDiagnostics.instance.error(error, stack, operation: 'export');
      }
    } finally {
      watch.stop();
      if (current()) {
        final saved = exportedPaths.isEmpty ||
            await _checkpointExportTask(activeTask, watch.elapsedMilliseconds, run);
        await _clearExportIntent(
          exportIntent, activeTask, saved: saved && current(),
        );
      }
      if (batchDirectory != null && !cleanupUncertain) {
        try {
          if (await batchDirectory.exists() &&
              await batchDirectory.list().isEmpty) {
            await batchDirectory.delete();
          }
        } on Object catch (error, stack) {
          MobileDiagnostics.instance.error(
            error,
            stack,
            operation: 'export.cleanup',
          );
        }
      }
      if (current()) {
        _batchExport = false;
        _finishExport();
      }
    }
  }
}
