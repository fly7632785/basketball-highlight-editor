import 'dart:async';
import 'dart:io';

import 'package:desktop/features/export/portrait_preview_cache.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds a cache whose renders complete through [gates] (one per clip) and
/// record their ids. Real temp files are written inside [gate] handling.
PortraitPreviewCache _cache(
  PreviewQueue queue,
  List<String> renders,
  Map<String, Completer<void>> gates,
  Set<String> fail,
) {
  return PortraitPreviewCache(queue, const {}, () async {}, (payload, _) async {
    final id = payload['candidate_id'] as String;
    renders.add(id);
    final gate = gates.putIfAbsent(id, Completer<void>.new);
    await gate.future;
    if (fail.contains(id)) throw StateError('render failed');
    final dir = Directory(payload['preview_directory'] as String);
    final file = await File('${dir.path}/preview.mp4').writeAsBytes([1]);
    return {'path': file.path};
  });
}

void main() {
  late Map<String, Completer<void>> gates;
  late List<String> renders;

  setUp(() {
    gates = {};
    renders = [];
  });

  Future<void> run(
    Future<void> Function(Map<String, Completer<void>> open) body,
  ) async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    await binding.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
      final opened = gates;
      // Opening every gate lets the serial queue drain.
      unawaited(() async {
        while (true) {
          await Future<void>.delayed(const Duration(milliseconds: 1));
          for (final gate in opened.values) {
            if (!gate.isCompleted) gate.complete();
          }
        }
      }());
      await body(opened);
    });
  }

  test('full pass renders every clip and reports progress', () async {
    await run((open) async {
      final queue = PreviewQueue();
      final cache = _cache(queue, renders, open, {});
      addTearDown(cache.clear);
      final pass = cache.prepareAll(['a', 'b', 'c']);
      final seen = <int>[];
      pass.progress.listen((value) => seen.add(value.done));
      final status = await pass.status;
      expect(status.state, 'finished');
      expect(status.done, 3);
      expect(status.failed, 0);
      expect(renders, ['a', 'b', 'c']);
      expect(seen.last, 3);
      expect(pass.running, isFalse);
    });
  });

  test('pass reuses completed and in-flight window renders', () async {
    await run((open) async {
      final queue = PreviewQueue();
      final cache = _cache(queue, renders, open, {});
      addTearDown(cache.clear);
      // 'a' finishes through the window; 'b' is still in flight.
      final first = cache.plan(['a', 'b'])!;
      unawaited(first.result.catchError((_) => null));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(renders, ['a']);

      final pass = cache.prepareAll(['a', 'b', 'c']);
      final status = await pass.status;
      expect(status.state, 'finished');
      expect(renders, ['a', 'b', 'c']);
      expect(await cache.plan(['a'], playback: true)!.result, isNotNull);
    });
  });

  test('stopping the pass keeps finished renders and skips the rest', () async {
    await run((open) async {
      final queue = PreviewQueue();
      final cache = _cache(queue, renders, open, {});
      addTearDown(cache.clear);
      // Hold 'a' so the pass is mid-flight when stopped.
      open.remove('a');
      final holdA = gates['a'] = Completer<void>();
      final pass = cache.prepareAll(['a', 'b', 'c']);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(renders, ['a']);
      pass.stop();
      holdA.complete();
      final status = await pass.status;
      expect(status.state, 'cancelled');
      expect(status.done, 1);
      expect(renders, ['a']);
      expect(await cache.plan(['a'], playback: true)!.result, isNotNull);
    });
  });

  test('full pass survives surrounding window preloads', () async {
    await run((open) async {
      final queue = PreviewQueue();
      final cache = _cache(queue, renders, open, {});
      addTearDown(cache.clear);
      const ids = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];
      final pass = cache.prepareAll(ids);
      // Playback and later window moves must not cancel the idle pass.
      unawaited(cache.plan(ids, playback: true)!.result.catchError((_) => null));
      unawaited(
        cache.plan(ids.skip(1), playback: true)!.result.catchError((_) => null),
      );
      final status = await pass.status;
      expect(status.state, 'finished');
      expect(renders.toSet(), ids.toSet());
      for (final id in ids) {
        expect(await cache.plan([id], playback: true)!.result, isNotNull);
      }
    });
  });

  test('prepared clips survive window moves and capacity trimming', () async {
    await run((open) async {
      final queue = PreviewQueue();
      final cache = _cache(queue, renders, open, {});
      addTearDown(cache.clear);
      const ids = [
        'a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j', 'k', 'l', 'm',
      ];
      expect((await cache.prepareAll(ids).status).state, 'finished');
      expect(renders, ids);

      // Walk the whole playlist; the window keeps only a few files but every
      // prepared clip must stay playable without another render.
      for (var i = 0; i < ids.length; i++) {
        expect(
          await cache.plan(ids.skip(i), playback: true)!.result,
          isNotNull,
        );
      }
      expect(renders, ids);
      expect(await cache.plan(['a'], playback: true)!.result, isNotNull);
      expect(renders, ids);
    });
  });

  test('window preloads in flight are reused, not cancelled or repeated', () async {
    await run((open) async {
      final queue = PreviewQueue();
      final cache = _cache(queue, renders, open, {});
      addTearDown(cache.clear);
      const ids = ['a', 'b', 'c', 'd'];
      // Warm the window first; those renders are queued but not started.
      final warm = cache.plan(ids)!;
      unawaited(warm.result.catchError((_) => null));
      final pass = cache.prepareAll(ids);
      open['a']!.complete();
      open['b']!.complete();
      open['c']!.complete();
      open['d']!.complete();
      expect((await pass.status).state, 'finished');
      // Each clip was requested exactly once.
      expect(renders.length, ids.length);
      expect(renders.toSet(), ids.toSet());
    });
  });

  test('failures are counted and retry re-renders only that clip', () async {
    await run((open) async {
      final queue = PreviewQueue();
      final cache = _cache(queue, renders, open, {'b'});
      addTearDown(cache.clear);
      final status = await cache.prepareAll(['a', 'b', 'c']).status;
      expect(status.state, 'finished');
      expect(status.failed, 1);
      final retry = cache.plan(['b'], playback: true, retry: true)!;
      expect(await retry.result, isNotNull);
      expect(renders, ['a', 'b', 'c', 'b']);
    });
  });

  test('same ids return the running pass; page exit stops it', () async {
    await run((open) async {
      final queue = PreviewQueue();
      final cache = _cache(queue, renders, open, {});
      open.remove('a');
      final holdA = gates['a'] = Completer<void>();
      final first = cache.prepareAll(['a', 'b']);
      expect(cache.prepareAll(['a', 'b']), same(first));
      expect(cache.activePrepareAll, same(first));
      cache.clear();
      holdA.complete();
      final status = await first.status;
      expect(status.state, 'cancelled');
      expect(status.done, 0);
      expect(cache.activePrepareAll, isNull);
    });
  });
  test('a fully ready pass is returned unchanged and stops being actionable', () async {
    await run((open) async {
      final queue = PreviewQueue();
      final cache = _cache(queue, renders, open, {});
      addTearDown(cache.clear);
      const ids = ['a', 'b'];
      final first = cache.prepareAll(ids);
      await first.status;
      // Same ids: the finished pass comes back; no new render is queued.
      expect(cache.prepareAll(ids), same(first));
      expect(cache.activePrepareAll, same(first));
      expect(renders, ids);
      // Different ids start a fresh pass.
      final second = cache.prepareAll(['a', 'b', 'c']);
      expect(second, isNot(same(first)));
      await second.status;
      expect(renders, [...ids, 'c']);
    });
  });

  test('a finished pass with failures reports only playable clips as ready', () async {
    await run((open) async {
      final queue = PreviewQueue();
      final cache = _cache(queue, renders, open, {'b'});
      addTearDown(cache.clear);
      final first = cache.prepareAll(['a', 'b', 'c']);
      final seen = <PortraitPrepareProgress>[];
      first.progress.listen(seen.add);
      final status = await first.status;
      expect(status.state, 'finished');
      expect(status.failed, 1);
      expect(status.ready, 2);
      expect(seen.last.ready, 2);
      expect(seen.last.done, 3);
      // Retry: the failed clip re-renders, the ready ones are reused.
      final second = cache.prepareAll(['a', 'b', 'c']);
      expect(second, isNot(same(first)));
      final next = await second.status;
      expect(next.failed, 0);
      expect(next.ready, 3);
      expect(renders, ['a', 'b', 'c', 'b']);
    });
  });
}
