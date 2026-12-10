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
  final _result = Completer<JsonMap?>();
  final _cancel = Completer<void>();
  Directory? _directory;
  bool _started = false;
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
    JsonMap payload,
  ) async {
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

  Future<void> _clean() async {
    if (!_result.isCompleted || !_cancel.isCompleted || _readers != 0) return;
    final directory = _directory;
    _directory = null;
    try {
      await directory?.delete(recursive: true);
    } on FileSystemException catch (error) {
      appLog('warn', 'export preview', 'preview cleanup failed: $error');
    }
  }
}

/// One export page and one immutable set of render inputs. Three upcoming
/// clips cover sequential review without tracking a whole unused playlist.
class PortraitPreviewCache {
  PortraitPreviewCache(this.queue, this.options, this.flush, this.request);
  static const ahead = 3;
  // In addition to the active window, retain two recently visited clips for backtracking.
  static const capacity = 1 + ahead + 2;
  final PreviewQueue queue;
  final JsonMap options;
  final Future<void> Function() flush;
  final Future<JsonMap> Function(JsonMap, Future<void>) request;
  final _files = <(String, int), PreviewFile>{};

  PreviewFile? plan(
    Iterable<String> ids, {
    bool playback = false,
    int group = 0,
    bool retry = false,
  }) {
    final keys = [
      for (final (i, id) in ids.take(playback ? ahead + 1 : ahead).indexed)
        (id, i == 0 ? group : 0),
    ];
    final first = keys.firstOrNull;
    final selected = _files[first];
    final needsRender = playback && selected?._result.isCompleted != true;
    final exclusions = options['exclude_candidate_ids'] as List?;
    for (final key in _files.keys.toList()) {
      final file = _files[key]!;
      if ((!keys.contains(key) && !file._result.isCompleted) ||
          (retry && key == first) ||
          (needsRender &&
              key != first &&
              file._started &&
              !file._result.isCompleted)) {
        _files.remove(key)!._retire();
      }
    }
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
      unawaited(
        schedule(
          () => file._load(flush, request, {
            ...options,
            // An unchecked clip can be revisited without changing the export draft.
            if (foreground && exclusions?.contains(key.$1) == true)
              'exclude_candidate_ids': exclusions!
                  .where((id) => id != key.$1)
                  .toList(),
            'candidate_id': key.$1,
            'group_index': key.$2,
          }),
        ),
      );
    }
    while (_files.length > capacity) {
      _files.remove(_files.keys.first)!._retire();
    }
    return _files[first];
  }

  void clear() {
    for (final file in _files.values) {
      file._retire();
    }
    _files.clear();
  }
}
