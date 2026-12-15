import 'dart:async';
import 'dart:collection';
import 'dart:io';

import '../../core/app_log.dart';
import '../../core/engine_session.dart';

/// Foreground playback passes queued covers and speculative renders. Already
/// running engine calls finish (or acknowledge cancellation) before the next.
class PreviewQueue {
  final _renders = Queue<Future<void> Function()>();
  final _covers = Queue<Future<void> Function()>();
  final _idle = Queue<Future<void> Function()>();
  bool _running = false;

  Future<T> render<T>(Future<T> Function() load) => _enqueue(_renders, load);
  Future<T> cover<T>(Future<T> Function() load) => _enqueue(_covers, load);
  Future<T> idle<T>(Future<T> Function() load) => _enqueue(_idle, load);

  Future<T> _enqueue<T>(
    Queue<Future<void> Function()> queue,
    Future<T> Function() load,
  ) {
    final result = Completer<T>();
    queue.add(() async {
      try {
        result.complete(await load());
      } catch (error, stack) {
        result.completeError(error, stack);
      }
    });
    if (!_running) {
      _running = true;
      scheduleMicrotask(_drain);
    }
    return result.future;
  }

  Future<void> _drain() async {
    while (_renders.isNotEmpty || _covers.isNotEmpty || _idle.isNotEmpty) {
      final queue = _renders.isNotEmpty
          ? _renders
          : _covers.isNotEmpty
          ? _covers
          : _idle;
      await queue.removeFirst()();
    }
    _running = false;
  }
}

class PreviewFile {
  PreviewFile();
  PreviewFile.saved(JsonMap value) {
    _started = true;
    _saved = true;
    _ready = true;
    _result.complete(value);
  }
  bool _saved = false;
  bool get saved => _saved;
  File? _temporary;

  static Future<bool> _isMissingFile(File file) async {
    try {
      return await file.length() == 0;
    } on FileSystemException {
      return true;
    }
  }

  Future<bool> get missing async {
    final file = _temporary;
    if (file == null) return false;
    return _isMissingFile(file);
  }

  bool _ready = false;
  bool _playbackFailed = false;

  final _result = Completer<JsonMap?>();
  final _cancel = Completer<void>();
  Directory? _directory;
  bool _started = false;
  // A failed window preload must count in the first pass. Only a subsequent
  // explicit retry should replace the failed render.
  bool _failedPreparation = false;
  bool _foregroundQueued = false;
  int _readers = 0;

  Future<JsonMap?> get result => _result.future;

  // Keep an evicted file until the native player closes it (Windows).
  void retain() => _readers++;
  Future<void> release() async {
    _readers--;
    await _clean();
  }

  Future<void> _load(
    Future<void> Function() flush,
    Future<JsonMap> Function(JsonMap, Future<void>) request,
    JsonMap payload, {
    required bool verifyFile,
  }) async {
    if (_started) return;
    _started = true;
    try {
      if (!_cancel.isCompleted) await flush();
      if (!_cancel.isCompleted) {
        _directory = await Directory.systemTemp.createTemp(
          'bhe-export-preview-',
        );
      }
      final result = _cancel.isCompleted
          ? null
          : await request({
              ...payload,
              'preview_directory': _directory!.path,
            }, _cancel.future);
      final isSaved = result != null && result['saved'] == true;
      if (verifyFile && result != null) {
        final file = File(result['path'] as String);
        if (await _isMissingFile(file)) {
          throw FileSystemException('Missing or empty preview', result['path']);
        }
        if (!isSaved) {
          _temporary = file;
        }
      }
      if (isSaved) {
        _saved = true;
        _temporary = null;
        await _deleteDirectory();
      }
      _ready = result != null;
      _result.complete(result);
    } catch (error, stack) {
      _result.completeError(error, stack);
    } finally {
      await _clean();
    }
  }

  void _retire() {
    if (!_cancel.isCompleted) _cancel.complete();
    unawaited(_clean());
  }

  Future<void> _deleteDirectory() async {
    final directory = _directory;
    _directory = null;
    try {
      await directory?.delete(recursive: true);
    } on FileSystemException catch (error) {
      appLog('warn', 'export preview', 'preview cleanup failed: $error');
    }
  }

  Future<void> _clean() async {
    if (!_result.isCompleted || !_cancel.isCompleted || _readers != 0) return;
    await _deleteDirectory();
  }
}

/// One export page and one immutable set of render inputs. The upcoming
/// window covers sequential review, and a full-preparation pass can render
/// the whole playlist on the idle channel behind foreground work.
class PortraitPreviewCache {
  PortraitPreviewCache(
    this.queue,
    this.options,
    this.flush,
    this.request, {
    this.exclusions = const [],
    this.check,
  }) : _previousExclusions = exclusions.toSet() {
    if (check != null) _refresh();
  }
  // Six upcoming clips (plus the current one) let fast keyboard review stay
  // ahead of a ~5s render; the pass from [prepareAll] covers long jumps.
  static const ahead = 6;
  // In addition to the active window, retain two recently visited clips for backtracking.
  static const capacity = 1 + ahead + 2;
  final PreviewQueue queue;
  final JsonMap options;
  final Future<void> Function() flush;
  final Future<JsonMap> Function(JsonMap, Future<void>) request;
  final List<String> exclusions;
  final Set<String> _previousExclusions;
  final Future<JsonMap> Function(JsonMap)? check;
  final _changes = StreamController<void>.broadcast();
  Stream<void> get changes => _changes.stream;
  int _revision = 0;
  bool checking = false;
  JsonMap _clips = {};
  List<String> _warm = [];
  final _unplayable = <String>{};

  // Group zero is what opens by default. Different cards sharing a merged
  // interval use one file, but each contributes to the count.
  String _key(String id) => _clips[id]?['content_key'] as String? ?? id;
  List<String>? groupNames(String id) =>
      (_clips[id]?['group_names'] as List?)?.cast<String>();
  int ready(Iterable<String> ids) =>
      ids.where((id) => _files[(_key(id), 0)]?._ready == true).length;
  bool get preloading => _files.values.any((file) => !file._result.isCompleted);
  bool get playbackFailed => _files.values.any((file) => file._playbackFailed);

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  void failPlayback(PreviewFile file) {
    if (!file._ready) return;
    file._ready = false;
    file._playbackFailed = true;
    for (final entry in _files.entries) {
      if (entry.value == file) _unplayable.add(entry.key.$1);
    }
    _notify();
  }

  void _refresh() {
    final revision = ++_revision;
    checking = true;
    final payload = {
      ...options,
      'exclude_candidate_ids': [...exclusions],
    };
    unawaited(
      queue.render<void>(() async {
        if (revision != _revision) return;
        JsonMap clips = {};
        try {
          await flush();
          if (revision != _revision) return;
          final response = await check!(payload);
          clips = response['clips'] as JsonMap;
        } catch (error) {
          appLog('warn', 'export preview', 'read preview status: $error');
        }
        if (revision != _revision) return;
        // Recheck the files created since the last engine snapshot. Saved
        // files are validated by the engine as part of the batch lookup.
        final lost = <PreviewFile>{};
        await Future.wait(
          _files.values.where((f) => f._ready && !f._saved).map((file) async {
            if (await file.missing) lost.add(file);
          }),
        );
        if (revision != _revision) return;
        final previous = _clips;
        _clips = clips;
        checking = false;
        final keys = clips.keys.map(_key).toSet();
        final changed = previous.keys.any(
          (id) => previous[id]['content_key'] != clips[id]?['content_key'],
        );
        for (final key in _files.keys.toList()) {
          final file = _files[key]!;
          if (file._saved ||
              lost.contains(file) ||
              !keys.contains(key.$1) ||
              key.$2 != 0) {
            _files.remove(key)!._retire();
          }
        }
        for (final id in clips.keys) {
          final info = clips[id] as JsonMap;
          final key = _key(id);
          if (info['path'] != null && !_unplayable.contains(key)) {
            _files.putIfAbsent((key, 0), () => PreviewFile.saved(info));
          }
        }
        _prepared.retainWhere(keys.contains);
        if (changed) _restartPass();
        if (_warm.isNotEmpty) {
          final ids = _warm;
          _warm = [];
          plan(ids);
        }
        _notify();
      }),
    );
  }

  final _files = <(String, int), PreviewFile>{};
  PortraitPrepareAll? _prepareAll;
  // Clips a full-preparation pass rendered (or is rendering). The window and
  // its capacity bound must not cancel or delete them; the pass keeps them
  // until [clear] or a new pass.
  final _prepared = <String>{};

  /// The latest full-preparation pass, if any; kept after it ends so a
  /// reopened picker can still show the ready state.
  PortraitPrepareAll? get activePrepareAll => _prepareAll;

  // A preview always includes its own clip. Toggling it can change the
  // merged content of its neighbours, including an unchecked current card.
  void syncExclusions() {
    final next = exclusions.toSet();
    final changed = {
      ..._previousExclusions.difference(next),
      ...next.difference(_previousExclusions),
    };
    if (changed.isEmpty) return;
    _previousExclusions
      ..clear()
      ..addAll(next);
    if (check != null) {
      _refresh();
      return;
    }
    if (options['mode'] == 'separate' || options['effect'] != 'none') return;
    for (final key in _files.keys.toList()) {
      if (changed.any((id) => id != key.$1)) _files.remove(key)!._retire();
    }
    _restartPass();
  }

  void _restartPass() {
    final pass = _prepareAll;
    if (pass == null) return;
    _prepareAll = null;
    if (!pass._cancel.isCompleted) {
      pass.stop();
      _startPass(pass._ids, retryFailures: false);
    }
  }

  bool isCurrent(String id, int group, PreviewFile file) =>
      identical(_files[(group == 0 ? _key(id) : id, group)], file);

  /// Queues every clip in [ids] on the idle channel so flipping through the
  /// picker plays back already-rendered files. Foreground playback and list
  /// covers keep priority: the idle queue drains behind them.
  ///
  /// Calling again with the same ids returns the running pass — or a fully
  /// finished one, so the ready state stays and the button is inert. A
  /// finished pass with failures starts a fresh pass that only re-renders
  /// the clips that are not playable yet. Window preloads from [plan] keep
  /// working and outrank the pass; only [clear], a rebuilt cache (new
  /// inputs) or the pass itself stops it.
  PortraitPrepareAll prepareAll(Iterable<String> ids) {
    syncExclusions();
    final list = ids.toList();
    final current = _prepareAll;
    if (current != null && current._idsEquals(list)) {
      if (current.running) return current;
      final status = current.last;
      if (status != null && ready(list) == list.length) return current;
    }
    current?.stop();
    _prepared.retainWhere(list.map(_key).toSet().contains);
    return _startPass(list);
  }

  PortraitPrepareAll _startPass(
    List<String> list, {
    bool retryFailures = true,
  }) {
    if (retryFailures) {
      for (final id in list) {
        final key = (_key(id), 0);
        if (_files[key]?._failedPreparation == true ||
            _files[key]?._playbackFailed == true) {
          _files.remove(key)!._retire();
        }
      }
    }
    final next = _prepareAll = PortraitPrepareAll._(this, list);
    unawaited(next._run().whenComplete(_notify));
    return next;
  }

  /// Queues [id] at idle priority for the full-preparation pass, reusing any
  /// render already in flight or finished for it.
  PreviewFile _prepareClip(String id) {
    final key = (_key(id), 0);
    _prepared.add(key.$1);
    final existing = _files.remove(key);
    if (existing != null) {
      _files[key] = existing;
      return existing;
    }
    final file = _files[key] = PreviewFile()..result.ignore();
    final payload = _payload(id);
    unawaited(queue.idle<void>(() => _load(file, payload)));
    return file;
  }

  Future<void> _load(PreviewFile file, JsonMap payload) async {
    await file._load(flush, request, payload, verifyFile: check != null);
    _notify();
  }

  /// One preview request. Unchecked clips ride along as `exclude_candidate_ids`
  /// (an unchecked clip can be revisited without changing the export draft),
  /// and the clip being previewed never excludes itself.
  JsonMap _payload(String id, {int group = 0}) => {
    ...options,
    if (exclusions.isNotEmpty)
      'exclude_candidate_ids': [
        for (final excluded in exclusions)
          if (excluded != id) excluded,
      ],
    if (_unplayable.contains(group == 0 ? _key(id) : id)) 'skip_saved': true,
    'candidate_id': id,
    'group_index': group,
  };

  PreviewFile? plan(
    Iterable<String> ids, {
    bool playback = false,
    int group = 0,
    bool retry = false,
  }) {
    syncExclusions();
    if (checking) {
      _warm = ids.take(ahead).toList();
      return null;
    }
    final window = <(String, int), String>{};
    for (final (i, id) in ids.take(playback ? ahead + 1 : ahead).indexed) {
      final variant = i == 0 ? group : 0;
      window.putIfAbsent((variant == 0 ? _key(id) : id, variant), () => id);
    }
    final keys = window.keys;
    final first = keys.firstOrNull;
    final selected = _files[first];
    final needsRender = playback && selected?._result.isCompleted != true;
    for (final key in _files.keys.toList()) {
      final file = _files[key]!;
      // Prepared clips outlive window moves; the record pass owns them.
      if (_prepared.contains(key.$1) && !(retry && key == first)) continue;
      if ((!keys.contains(key) && !file._result.isCompleted) ||
          (retry && key == first) ||
          (needsRender &&
              key != first &&
              file._started &&
              !file._result.isCompleted)) {
        _files.remove(key)!._retire();
      }
    }
    var scheduled = false;
    for (final key in keys) {
      final foreground = playback && key == first;
      // Move the active window to the newest end of the insertion-ordered map.
      final existing = _files.remove(key);
      if (existing != null) _files[key] = existing;
      if (existing != null &&
          (!foreground || existing._started || existing._foregroundQueued)) {
        continue;
      }
      final file = _files[key] ??= PreviewFile();
      // A speculative render may fail before anyone clicks.
      file.result.ignore();
      if (foreground) file._foregroundQueued = true;
      final schedule = foreground ? queue.render<void> : queue.idle<void>;
      // Capture the selection paired with this content key, even if the
      // queue only starts after another checkbox change.
      final payload = _payload(window[key]!, group: key.$2);
      unawaited(schedule(() => _load(file, payload)));
      scheduled = true;
    }
    if (scheduled) _notify();
    // The window bound only trims clips no preparation pass is keeping.
    var kept = 0;
    for (final key in _files.keys.toList().reversed) {
      if (_prepared.contains(key.$1) || _files[key]!._saved) continue;
      if (++kept <= capacity) continue;
      _files.remove(key)!._retire();
    }
    return _files[first];
  }

  void clear() {
    _revision++;
    _changes.close();
    _prepareAll?.stop();
    _prepareAll = null;
    _prepared.clear();
    for (final file in _files.values) {
      file._retire();
    }
    _files.clear();
  }
}

/// Progress and control surface for one full-preparation pass.
/// [progress] fires with done/total after each clip settles; [status]
/// completes when the pass ends — all clips, [stop], or page exit.
class PortraitPrepareAll {
  PortraitPrepareAll._(this._cache, this._ids);

  final PortraitPreviewCache _cache;
  final List<String> _ids;
  final _cancel = Completer<void>();
  final _progress = StreamController<PortraitPrepareProgress>.broadcast();
  final _status = Completer<PortraitPrepareStatus>();
  int _done = 0;
  int _failed = 0;
  PortraitPrepareProgress? _last;

  Stream<PortraitPrepareProgress> get progress => _progress.stream;
  Future<PortraitPrepareStatus> get status => _status.future;
  PortraitPrepareProgress? get last => _last;
  bool get running => !_status.isCompleted;

  bool _idsEquals(Iterable<String> ids) {
    final list = ids.toList();
    return list.length == _ids.length &&
        list.length == _ids.where((id) => list.contains(id)).length;
  }

  /// Stops the pass after the in-flight render; already-rendered clips stay.
  void stop() {
    if (!_cancel.isCompleted) _cancel.complete();
  }

  Future<void> _run() async {
    _report();
    try {
      for (final id in _ids) {
        if (_cancel.isCompleted) break;
        // Render at idle priority through the shared cache so a window
        // preload already in flight for this clip is reused, never repeated.
        final file = _cache._prepareClip(id);
        final failed = await file.result.then(
          (value) => value == null,
          onError: (_) => true,
        );
        if (_cancel.isCompleted) break;
        if (failed) {
          file._failedPreparation = true;
          _failed++;
        }
        _done++;
        _report();
      }
      _status.complete(
        _cancel.isCompleted
            ? PortraitPrepareStatus.cancelled(_done, _ids.length, _failed)
            : PortraitPrepareStatus.finished(_ids.length, _failed),
      );
    } catch (error, stack) {
      _status.completeError(error, stack);
    } finally {
      _progress.close();
    }
  }

  void _report() {
    final value = PortraitPrepareProgress(
      done: _done,
      ready: _done - _failed,
      total: _ids.length,
    );
    _last = value;
    _progress.add(value);
  }
}

class PortraitPrepareProgress {
  const PortraitPrepareProgress({
    required this.done,
    this.ready = 0,
    required this.total,
  });
  final int done;

  /// Clips that actually rendered and are playable (failures excluded).
  final int ready;
  final int total;
}

class PortraitPrepareStatus {
  const PortraitPrepareStatus._(
    this.state,
    this.done,
    this.ready,
    this.total,
    this.failed,
  );
  const PortraitPrepareStatus.finished(int total, int failed)
    : this._('finished', total, total - failed, total, failed);
  const PortraitPrepareStatus.cancelled(int done, int total, int failed)
    : this._('cancelled', done, done - failed, total, failed);
  final String state;
  final int done;

  /// Clips that actually rendered and are playable (failures excluded).
  final int ready;
  final int total;
  final int failed;
}
