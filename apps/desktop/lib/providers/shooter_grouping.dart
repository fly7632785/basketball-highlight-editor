import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/engine_client.dart';
import '../core/engine_session.dart';
import '../core/project_session.dart';
import 'project_state.dart';
import '../features/review/tier_selection.dart';

List<JsonMap> shooterRows(Object? rows) => rows is List
    ? rows.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
    : [];

bool shooterEligible(
  JsonMap clip, {
  bool includeExcluded = false,
  bool? includeLikelyMiss,
  String? scope,
}) {
  if (isCandidateNonShot(clip)) return false;
  if (!includeExcluded &&
      (candidateTier(clip) == 'excluded' ||
          clip['review_status'] == 'excluded')) {
    return false;
  }
  if (clip['tier_reason'] == 'never_near_rim') return false;
  final effectiveLikelyMiss =
      includeLikelyMiss ?? (includeExcluded || scope == 'all_eligible');
  if (!effectiveLikelyMiss && candidateLikelyMiss(clip)) return false;
  if (!includeExcluded && scope == 'goals' && candidateTier(clip) != 'must') {
    return false;
  }
  return true;
}

/// 审核页手动归属投篮人放开给「未进」与非投篮片段，仅排除自动未近筐。
bool shooterManualAssignable(JsonMap clip) => !candidateNeverNearRim(clip);

bool _sameEligibility(List<JsonMap> before, List<JsonMap> after) {
  if (before.length != after.length) return false;
  for (var i = 0; i < before.length; i++) {
    if (before[i]['id'] != after[i]['id'] ||
        shooterEligible(before[i]) != shooterEligible(after[i]) ||
        candidateTier(before[i]) != candidateTier(after[i])) {
      return false;
    }
  }
  return true;
}

bool shooterProjectTaskRunning(ProjectState state) =>
    state.exportRunning ||
    (state.preparationActive
        ? (state.analysisPrepare?['recoverable'] != true)
        : state.analysisRunning);

Object? _completedGrouping(ProjectState state) {
  final checkpoint = state.analysisPrepare?['checkpoint'] as Map?;
  final phases = checkpoint?['stages'] as Map?;
  final grouping = phases?['shooter_grouping'] as Map?;
  return grouping?['state'] == 'completed'
      ? (state.analysisPrepare?['id'])
      : null;
}

final shooterGroupingProvider = ChangeNotifierProvider<ShooterGrouping>((ref) {
  ref.watch(
    projectProvider.select(
      (s) => (s.reviewSessionRevision, s.analysisResultRevision),
    ),
  );
  final session = ref.watch(projectSessionProvider);
  final model = ShooterGrouping(
    session.engine,
    session.projectRoot,
    shooterProjectTaskRunning(ref.read(projectProvider)),
  );
  if (model.root != null) {
    unawaited(model.reload());
    final flush = ref.read(projectProvider.notifier).flushReviewQueue;
    ref.listen(projectProvider, (before, after) {
      // Session or analysis changes replace this model and load a new snapshot.
      if (before == null ||
          before.reviewSessionRevision != after.reviewSessionRevision ||
          before.analysisResultRevision != after.analysisResultRevision) {
        return;
      }
      final completed = _completedGrouping(after);
      model._updateProjectTask(
        shooterProjectTaskRunning(after),
        groupingCompleted:
            completed != null && completed != _completedGrouping(before),
      );
      if (!identical(before.candidates, after.candidates) &&
          !_sameEligibility(before.candidates, after.candidates)) {
        model.refreshAfterReview(flush);
      }
    });
  }
  return model;
});

/// This state belongs to the project, independently of the current video,
/// review filters, and playhead. The engine persists all identity decisions.
class ShooterGrouping extends ChangeNotifier {
  ShooterGrouping(this.engine, this.root, this._projectTaskRunning);
  final EngineSession engine;
  final String? root;
  JsonMap data = {};
  JsonMap? job;
  Object? error;
  bool busy = false;
  bool needsReload = false;
  bool get waitingForProject => _waitingForProject;
  bool _waitingForProject = false;
  bool _projectTaskRunning;
  bool _reloadAfterTask = false;
  bool _closed = false;
  Timer? _timer;
  int _pollGeneration = 0;
  int revision = 0;
  Future<void> Function()? _pendingReview;

  void _updateProjectTask(bool running, {required bool groupingCompleted}) {
    final finished = _projectTaskRunning && !running;
    _projectTaskRunning = running;
    _reloadAfterTask |= groupingCompleted;
    if (finished || groupingCompleted) scheduleMicrotask(_reloadWhenReady);
  }

  void _reloadWhenReady() {
    if (!_reloadAfterTask || _closed || busy || _projectTaskRunning) return;
    _reloadAfterTask = false;
    unawaited(_reload(afterTask: true));
  }

  Future<T> _read<T>(
    Future<T> Function() fetch, {
    bool afterTask = false,
  }) async {
    final startedDuringTask = _projectTaskRunning;
    try {
      // Preparation status can reach its final state before the existing
      // openProject refresh finishes reading the same project.
      final result = afterTask
          ? await retryWhileProjectBusy(
              'list_shooters',
              fetch,
              isCancelled: () => _closed || _projectTaskRunning,
            )
          : await fetch();
      _waitingForProject = false;
      return result;
    } catch (error) {
      _waitingForProject =
          error is EngineException &&
          error.code == 'PROJECT_BUSY' &&
          (_projectTaskRunning || (startedDuringTask && !afterTask));
      _reloadAfterTask |= _waitingForProject;
      rethrow;
    }
  }

  // Review updates are optimistic. Read after the project has queued and
  // persisted them, coalescing changes that arrive during another operation.
  void refreshAfterReview(Future<void> Function() flush) {
    _pendingReview = flush;
    scheduleMicrotask(_refreshWhenIdle);
  }

  void _refreshWhenIdle() {
    final flush = _pendingReview;
    if (flush == null || _closed || busy || running || needsReload) return;
    _pendingReview = null;
    unawaited(
      _action(() async {
        await flush();
        if (!_closed) _snapshot(await _read(() => engine.listShooters(root!)));
      }),
    );
  }

  List<JsonMap> get groups => shooterRows(data['groups']);
  List<JsonMap> get assignments => shooterRows(data['assignments']);
  List<JsonMap> get orphans => shooterRows(data['orphans']);
  List<JsonMap> get rosters => shooterRows(data['rosters']);
  String get scope {
    final raw = data['scope'];
    if (raw == 'goals' || raw == 'goals_and_suspect' || raw == 'all_eligible') {
      return raw as String;
    }
    return 'goals_and_suspect';
  }
  JsonMap? get roster =>
      rosters.where((r) => r['id'] == data['roster_id']).firstOrNull;
  List<JsonMap> get members => shooterRows(roster?['members']);

  /// Named players of this game that the selected roster does not know yet.
  List<JsonMap> get unsyncedMembers =>
      roster == null ? const [] : shooterRows(data['unsynced_members']);
  bool get running =>
      job != null &&
      !const {'failed', 'completed', 'cancelled'}.contains(job!['state']);
  bool get hasResults =>
      groups.isNotEmpty ||
      job?['state'] == 'completed' ||
      assignments.any((a) => a['source'] == 'manual');
  bool get editable => !busy && !running && !needsReload && !_closed;

  /// Manual clip marking stays available while a grouping run is in flight:
  /// the engine keeps manual overrides and their pinned previews.
  bool get manualEditable => !busy && !needsReload && !_closed;

  static bool _isValidationError(Object error) =>
      error is EngineException &&
      (error.code == 'ROSTER_NAME_CONFLICT' ||
          error.code == 'INVALID_REQUEST');

  void clearError() {
    if (error == null) return;
    error = null;
    _notify();
  }

  Future<void> _action(
    Future<void> Function() run, {
    bool Function(Object error)? shouldReloadOnError,
  }) async {
    if (_closed || busy || root == null) return;
    busy = true;
    error = null;
    _notify();
    try {
      await run();
    } catch (e) {
      error = e;
      if (shouldReloadOnError?.call(e) ?? true) {
        needsReload = true;
      }
    } finally {
      busy = false;
      _notify();
      _reloadWhenReady();
      _refreshWhenIdle();
    }
  }

  void _notify() {
    if (!_closed) notifyListeners();
  }

  void _snapshot(JsonMap value) {
    data = value;
    revision++;
  }

  Future<void> reload() => _reload();

  Future<void> _reload({bool afterTask = false}) => _action(() async {
    _pollGeneration++;
    _timer?.cancel();
    await _read(() async {
      final latest = await engine.getLatestJob(
        projectRoot: root!,
        jobType: 'shooter_grouping',
      );
      job = (latest['job'] as Map?)?.cast<String, dynamic>();
      _snapshot(await engine.listShooters(root!));
    }, afterTask: afterTask);
    needsReload = false;
    if (running) _schedule();
  });

  Future<void> start(
    Future<void> Function() flushReview, {
    String scope = 'goals_and_suspect',
    bool forceFull = false,
  }) async {
    if (!editable) return;
    await _action(() async {
      await flushReview();
      if (_closed) return;
      final reply = await engine.startShooterGrouping(
        root!,
        scope: scope,
        forceFull: forceFull,
      );
      await _jobUpdate(reply);
    });
  }

  Future<void> cancel() async {
    if (!running) return;
    await _action(() async {
      _pollGeneration++;
      _timer?.cancel();
      await engine.cancelJob(projectRoot: root!, jobId: job!['id'] as String);
      await _poll();
    });
  }

  Future<void> _jobUpdate(JsonMap reply) async {
    final next = (reply['job'] as Map?)?.cast<String, dynamic>();
    if (next?['id'] is! String || next?['state'] is! String) {
      throw const FormatException('Invalid shooter grouping job');
    }
    job = next;
    if (running) {
      _schedule();
    } else {
      _snapshot(await _read(() => engine.listShooters(root!)));
    }
  }

  void _schedule() {
    if (_closed) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 750), () async {
      if (busy) {
        _schedule();
        return;
      }
      // Polling must not disable unrelated review actions.
      try {
        await _poll();
      } catch (e) {
        error = e;
        needsReload = true;
      }
      _notify();
      _reloadWhenReady();
      _refreshWhenIdle();
    });
  }

  Future<void> _poll() async {
    final generation = _pollGeneration;
    final id = job!['id'] as String;
    final result = await engine.getJob(projectRoot: root!, jobId: id);
    if (_closed || generation != _pollGeneration || job?['id'] != id) return;
    await _jobUpdate(result);
  }

  Future<void> assignClip(String candidateId, String? shooterId) async {
    // Confirming an automatic match is an edit even when the person is the same.
    if (shooterId != null &&
        assignments.any(
          (row) =>
              row['candidate_id'] == candidateId &&
              row['source'] == 'manual' &&
              row['shooter_id'] == shooterId &&
              row['can_confirm_reference'] != true &&
              row['needs_recheck'] != true,
        )) {
      return;
    }
    await edit({
      'op': 'assign',
      'candidate_ids': [candidateId],
      'shooter_id': shooterId,
    }, allowWhileRunning: true);
  }

  Future<void> edit(JsonMap edit, {bool allowWhileRunning = false}) async {
    if (!(allowWhileRunning ? manualEditable : editable)) return;
    await _action(
      () async => _snapshot(await engine.editShooters(root!, edit)),
      shouldReloadOnError: (error) => !_isValidationError(error),
    );
  }

  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    super.dispose();
  }
}

// The group browser and the export page select the same project-scoped range.
final shooterExportScopeProvider =
    StateProvider<({bool active, Set<String>? ids})>((ref) {
      ref.watch(projectProvider.select((s) => s.reviewSessionRevision));
      return (active: false, ids: null);
    });

final shooterExportModeProvider = StateProvider<String>(
  (ref) => 'merge_by_player',
);

final shooterIncludeNonShotProvider = StateProvider<bool>((ref) {
  ref.watch(projectProvider.select((s) => s.reviewSessionRevision));
  return false;
});

// Same default as the filter export: confirmed goals only.
final shooterSelectionProvider = StateProvider<TierSelection>((ref) {
  ref.watch(projectProvider.select((s) => s.reviewSessionRevision));
  return TierSelection();
});

/// Set by pages outside the review screen (the export page) to ask the review
/// toolbar to open the group workspace as soon as it is on screen.
final shooterOpenWorkspaceProvider = StateProvider<bool>((ref) => false);

final shooterPreviewProvider = FutureProvider.autoDispose<List<JsonMap>>((
  ref,
) async {
  final ids = ref.watch(shooterExportScopeProvider.select((s) => s.ids));
  final selection = ref.watch(shooterSelectionProvider);
  final mode = ref.watch(shooterExportModeProvider);
  final includeNonShot = ref.watch(shooterIncludeNonShotProvider);
  final scope = ref.watch(
    shooterGroupingProvider.select((s) => (s.engine, s.root, s.revision)),
  );
  ref.watch(projectProvider.select((s) => s.candidates));
  if (scope.$2 == null) return [];
  // A queued review write can change which assigned clips are exportable.
  await ref.read(projectProvider.notifier).flushReviewQueue();
  return shooterRows(
    (await scope.$1.previewShooterExport(
      scope.$2!,
      mode: mode,
      playerIds: ids?.toList(),
      tiers: selection.tiers.toList(),
      tags: selection.tags?.toList(),
      includeNonShot: includeNonShot ? true : null,
    ))['candidates'],
  );
});
