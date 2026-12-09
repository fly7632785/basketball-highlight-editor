import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/engine_session.dart';
import 'project_state.dart';
import '../features/review/tier_selection.dart';

List<JsonMap> shooterRows(Object? rows) => rows is List
    ? rows.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
    : [];

bool shooterEligible(JsonMap clip) =>
    candidateTier(clip) != 'excluded' &&
    clip['review_status'] != 'excluded' &&
    clip['tier_reason'] != 'never_near_rim';

bool _sameEligibility(List<JsonMap> before, List<JsonMap> after) {
  if (before.length != after.length) return false;
  for (var i = 0; i < before.length; i++) {
    if (before[i]['id'] != after[i]['id'] ||
        shooterEligible(before[i]) != shooterEligible(after[i])) {
      return false;
    }
  }
  return true;
}

final shooterGroupingProvider = ChangeNotifierProvider<ShooterGrouping>((ref) {
  ref.watch(
    projectProvider.select((s) {
      final checkpoint = s.analysisPrepare?['checkpoint'] as Map?;
      final phases = checkpoint?['stages'] as Map?;
      final grouping = phases?['shooter_grouping'] as Map?;
      final preparedBatch = s.analysisPrepare?['id'];
      return (
        s.reviewSessionRevision,
        s.analysisResultRevision,
        grouping?['state'] == 'completed' ? preparedBatch : null,
      );
    }),
  );
  final session = ref.watch(projectSessionProvider);
  final model = ShooterGrouping(session.engine, session.projectRoot);
  if (model.root != null) {
    unawaited(model.reload());
    final flush = ref.read(projectProvider.notifier).flushReviewQueue;
    ref.listen(projectProvider, (before, after) {
      // Session or analysis changes replace this model and load a new snapshot.
      if (before != null &&
          before.reviewSessionRevision == after.reviewSessionRevision &&
          before.analysisResultRevision == after.analysisResultRevision &&
          !identical(before.candidates, after.candidates) &&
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
  ShooterGrouping(this.engine, this.root);
  final EngineSession engine;
  final String? root;
  JsonMap data = {};
  JsonMap? job;
  Object? error;
  bool busy = false;
  bool needsReload = false;
  bool _closed = false;
  Timer? _timer;
  int _pollGeneration = 0;
  int revision = 0;
  Future<void> Function()? _pendingReview;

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
        if (!_closed) _snapshot(await engine.listShooters(root!));
      }),
    );
  }

  List<JsonMap> get groups => shooterRows(data['groups']);
  List<JsonMap> get assignments => shooterRows(data['assignments']);
  List<JsonMap> get orphans => shooterRows(data['orphans']);
  List<JsonMap> get rosters => shooterRows(data['rosters']);
  JsonMap? get roster =>
      rosters.where((r) => r['id'] == data['roster_id']).firstOrNull;
  List<JsonMap> get members => shooterRows(roster?['members']);
  bool get running =>
      job != null &&
      !const {'failed', 'completed', 'cancelled'}.contains(job!['state']);
  bool get hasResults =>
      groups.isNotEmpty ||
      job?['state'] == 'completed' ||
      assignments.any((a) => a['source'] == 'manual');
  bool get editable => !busy && !running && !needsReload && !_closed;

  Future<void> _action(Future<void> Function() run) async {
    if (_closed || busy || root == null) return;
    busy = true;
    error = null;
    _notify();
    try {
      await run();
    } catch (e) {
      error = e;
      needsReload = true;
    } finally {
      busy = false;
      _notify();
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

  Future<void> reload() => _action(() async {
    _pollGeneration++;
    _timer?.cancel();
    final latest = await engine.getLatestJob(
      projectRoot: root!,
      jobType: 'shooter_grouping',
    );
    job = (latest['job'] as Map?)?.cast<String, dynamic>();
    _snapshot(await engine.listShooters(root!));
    needsReload = false;
    if (running) _schedule();
  });

  Future<void> start(Future<void> Function() flushReview) async {
    if (!editable) return;
    await _action(() async {
      await flushReview();
      if (_closed) return;
      final reply = await engine.startShooterGrouping(root!);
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
      _snapshot(await engine.listShooters(root!));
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
    });
  }

  Future<void> edit(JsonMap edit) async {
    if (!editable) return;
    await _action(
      () async => _snapshot(await engine.editShooters(root!, edit)),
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

final shooterSelectionProvider = StateProvider<TierSelection>((ref) {
  ref.watch(projectProvider.select((s) => s.reviewSessionRevision));
  return TierSelection(tiers: const {'must', 'suspect'});
});

final shooterPreviewProvider = FutureProvider.autoDispose<List<JsonMap>>((
  ref,
) async {
  final ids = ref.watch(shooterExportScopeProvider.select((s) => s.ids));
  final selection = ref.watch(shooterSelectionProvider);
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
      playerIds: ids?.toList(),
      tiers: selection.tiers.toList(),
      tags: selection.tags?.toList(),
    ))['candidates'],
  );
});
