import 'dart:async';
import 'dart:io';

import 'package:desktop/features/export/portrait_preview_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'foreground and visible covers run before queued speculative work',
    () async {
      final queue = PreviewQueue();
      final order = <String>[];
      final background = queue.idle(() async => order.add('warm'));
      final cover = queue.cover(() async => order.add('cover'));
      final foreground = queue.render(() async => order.add('play'));
      await Future.wait([background, cover, foreground]);
      expect(order, ['play', 'cover', 'warm']);
    },
  );

  test(
    'warms ahead in order, reuses foreground and recent clips, bounds disk entries',
    () async {
      final queue = PreviewQueue();
      final directories = <String, Directory>{};
      final calls = <String>[];
      final cache = PortraitPreviewCache(
        queue,
        {'effect': 'replay'},
        () async {},
        (payload, _) async {
          expect(payload['effect'], 'replay');
          final id = payload['candidate_id'] as String;
          calls.add(id);
          final dir = directories[id] = Directory(
            payload['preview_directory'] as String,
          );
          final file = await File('${dir.path}/preview.mp4').writeAsBytes([1]);
          return {'path': file.path};
        },
      );
      addTearDown(cache.clear);
      const ids = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j'];
      final first = cache.plan(ids)!;
      await queue.idle(() async {});
      expect(calls, ids.take(PortraitPreviewCache.ahead));
      expect(cache.plan(ids, playback: true), same(first));
      first.retain();
      await queue.idle(() async {});
      expect(calls, ids.take(PortraitPreviewCache.ahead + 1));
      for (var i = 1; i <= 4; i++) {
        cache.plan(ids.skip(i), playback: true);
        await queue.idle(() async {});
      }
      expect(calls, ids.take(PortraitPreviewCache.ahead + 5));
      // Walking the whole playlist: 'a' is evicted by capacity but the
      // retained reader keeps its file on disk until release.
      for (var i = 5; i < ids.length; i++) {
        cache.plan(ids.skip(i), playback: true);
        await queue.idle(() async {});
      }
      expect(calls, ids);
      expect(await directories['a']!.exists(), isTrue);
      await first.release();
      expect(await directories['a']!.exists(), isFalse);
      final back = cache.plan(ids.skip(1), playback: true)!;
      expect(
        await File((await back.result)!['path'] as String).exists(),
        isTrue,
      );
      expect(calls, ids);
    },
  );

  test('jump and page exit cancel active work and skip queued clips', () async {
    final started = <String>[];
    final startA = Completer<void>();
    final startD = Completer<void>();
    final queue = PreviewQueue();
    final cache = PortraitPreviewCache(queue, {}, () async {}, (
      payload,
      cancelled,
    ) async {
      final id = payload['candidate_id'] as String;
      started.add(id);
      (id == 'a' ? startA : startD).complete();
      await cancelled;
      throw StateError('cancelled');
    });
    cache.plan(['a', 'b', 'c']);
    await startA.future;
    cache.plan(['d', 'e'], playback: true);
    await startD.future;
    cache.clear();
    await queue.idle(() async {});
    expect(started, ['a', 'd']);
  });

  test(
    'revisiting an excluded clip only includes it in its own preview',
    () async {
      final queue = PreviewQueue();
      final exclusions = ['a', 'c'];
      final requests = <String, List<dynamic>>{};
      final cache = PortraitPreviewCache(queue, {}, () async {}, (
        payload,
        _,
      ) async {
        requests[payload['candidate_id'] as String] =
            payload['exclude_candidate_ids'] as List;
        return {};
      }, exclusions: exclusions);
      addTearDown(cache.clear);
      cache.plan(['a', 'b'], playback: true);
      await queue.idle(() async {});
      expect(requests, {
        'a': ['c'],
        'b': ['a', 'c'],
      });
      expect(exclusions, ['a', 'c']);
    },
  );

  test(
    'checking a clip only changes later payloads, never the cache inputs',
    () async {
      final queue = PreviewQueue();
      final exclusions = <String>['a', 'c'];
      final requests = <List<dynamic>>[];
      final cache = PortraitPreviewCache(queue, {}, () async {}, (
        payload,
        _,
      ) async {
        requests.add([
          payload['candidate_id'],
          payload['exclude_candidate_ids'],
        ]);
        return {};
      }, exclusions: exclusions);
      addTearDown(cache.clear);
      cache.plan(['a', 'b'], playback: true);
      await queue.idle(() async {});
      expect(requests, [
        [
          'a',
          ['c'],
        ],
        [
          'b',
          ['a', 'c'],
        ],
      ]);
      // A toggle updates the shared list; the cache object is unchanged, so the
      // prepared previews survive. New requests carry the new exclusions.
      exclusions
        ..clear()
        ..add('b');
      requests.clear();
      cache.plan(['b'], playback: true, retry: true);
      await queue.idle(() async {});
      expect(requests, [
        ['b', <String>[]],
      ]);
    },
  );

  test('a late merged preview cannot replace the latest selection', () async {
    final excluded = <String>[];
    final started = Completer<void>();
    final release = Completer<void>();
    final calls = <int>[];
    final cache = PortraitPreviewCache(
      PreviewQueue(),
      {'mode': 'merge', 'effect': 'none'},
      () async {},
      (payload, _) async {
        final end =
            (payload['exclude_candidate_ids'] as List?)?.contains('B') == true
            ? 9000
            : 16000;
        calls.add(end);
        if (calls.length == 1) {
          started.complete();
          await release.future;
        }
        return {'end_ms': end};
      },
      exclusions: excluded,
    );
    addTearDown(cache.clear);
    final old = cache.plan(['A'], playback: true)!;
    await started.future;
    excluded.add('B');
    final latest = cache.plan(['A'], playback: true)!;
    release.complete();
    expect((await old.result)!['end_ms'], 16000);
    expect((await latest.result)!['end_ms'], 9000);
    expect(cache.plan(['A'], playback: true), same(latest));
    excluded.clear();
    expect((await cache.plan(['A'], playback: true)!.result)!['end_ms'], 16000);
    expect(calls, [16000, 9000, 16000]);
  });

  test(
    'a missing temporary unit is dropped on refresh and only that unit is retried',
    () async {
      final queue = PreviewQueue();
      final excluded = <String>[];
      final paths = <String, File>{};
      final calls = <String>[];
      final cache = PortraitPreviewCache(
        queue,
        {'mode': 'merge', 'effect': 'none'},
        () async {},
        (payload, _) async {
          final id = payload['candidate_id'] as String;
          calls.add(id);
          final file = File("${payload['preview_directory']}/preview.mp4");
          paths[id] = await file.writeAsBytes([1]);
          return {'path': file.path};
        },
        exclusions: excluded,
        check: (_) async => {
          'clips': <String, dynamic>{
            for (final id in ['A', 'B'])
              id: <String, dynamic>{'content_key': id},
          },
        },
      );
      addTearDown(cache.clear);
      const ids = ['A', 'B'];
      cache.plan(ids);
      await queue.idle(() async {});
      await queue.idle(() async {});
      expect(cache.ready(ids), 2);
      await paths['A']!.rename('${paths['A']!.path}.moved');
      excluded.add('B');
      cache.syncExclusions();
      await queue.idle(() async {});
      expect(cache.ready(ids), 1);
      expect((await cache.prepareAll(ids).status).ready, 2);
      expect(calls, ['A', 'B', 'A']);
    },
  );

  test(
    'switching groups renders the correct variant and retry replaces a failed entry',
    () async {
      final groups = <int>[];
      final cache = PortraitPreviewCache(PreviewQueue(), {}, () async {}, (
        payload,
        _,
      ) async {
        groups.add(payload['group_index'] as int);
        if (groups.length == 2) throw StateError('render failed');
        return {'group': groups.last};
      });
      addTearDown(cache.clear);
      final initial = cache.plan(['a'], playback: true)!;
      expect((await initial.result)!['group'], 0);
      final second = cache.plan(['a'], playback: true, group: 1)!;
      await expectLater(second.result, throwsStateError);
      final retry = cache.plan(['a'], playback: true, group: 1, retry: true)!;
      expect((await retry.result)!['group'], 1);
      expect(cache.plan(['a'], playback: true), same(initial));
      expect(groups, [0, 1, 1]);
    },
  );

  test(
    'persisted saved=true preview marks saved, cleans temp dir, and survives cache clear',
    () async {
      final projectDir = await Directory.systemTemp.createTemp(
        'bhe-saved-preview-test-',
      );
      addTearDown(() async {
        if (await projectDir.exists()) {
          await projectDir.delete(recursive: true);
        }
      });
      final persisted = File(
        '${projectDir.path}/artifacts/portrait_previews/key-a/preview.mp4',
      );
      await persisted.parent.create(recursive: true);
      await persisted.writeAsBytes([1, 2, 3, 4]);

      Directory? unusedTempDir;
      final queue = PreviewQueue();
      final cache = PortraitPreviewCache(
        queue,
        {'mode': 'merge', 'effect': 'none'},
        () async {},
        (payload, _) async {
          unusedTempDir = Directory(payload['preview_directory'] as String);
          return {'path': persisted.path, 'saved': true};
        },
        check: (_) async => {
          'clips': {
            'a': {'content_key': 'key-a'},
          },
        },
      );
      await queue.idle(() async {});
      final file = cache.plan(['a'], playback: true)!;
      final result = await file.result;
      expect(result?['path'], persisted.path);
      expect(file.saved, isTrue);
      expect(await file.missing, isFalse);
      // Unused temp directory is cleaned immediately when engine persisted into project.
      expect(unusedTempDir, isNotNull);
      expect(await unusedTempDir!.exists(), isFalse);
      // Leaving export page / disposing cache must never delete the persisted project file.
      cache.clear();
      await Future<void>.delayed(Duration.zero);
      expect(await persisted.exists(), isTrue);
      expect(await persisted.readAsBytes(), [1, 2, 3, 4]);
    },
  );
}
