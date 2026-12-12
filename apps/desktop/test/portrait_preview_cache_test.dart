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
      final cache = PortraitPreviewCache(
        queue,
        {},
        () async {},
        (payload, _) async {
          requests[payload['candidate_id'] as String] =
              payload['exclude_candidate_ids'] as List;
          return {};
        },
        exclusions: exclusions,
      );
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
      final cache = PortraitPreviewCache(
        queue,
        {},
        () async {},
        (payload, _) async {
          requests.add([
            payload['candidate_id'],
            payload['exclude_candidate_ids'],
          ]);
          return {};
        },
        exclusions: exclusions,
      );
      addTearDown(cache.clear);
      cache.plan(['a', 'b'], playback: true);
      await queue.idle(() async {});
      expect(requests, [
        ['a', ['c']],
        ['b', ['a', 'c']],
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
}
