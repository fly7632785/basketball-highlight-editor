import 'dart:async';
import 'dart:io';

import 'package:bhe_core/bhe_core.dart';
import 'package:bhe_mobile/mobile_app_state.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/mobile_video_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const provider = MethodChannel('plugins.flutter.io/path_provider');
  const media = MethodChannel('com.bhe.bhe/mobile_media');

  for (final (newestFirst, failRecoveryWrite) in [
    (false, false),
    (true, false),
    (true, true),
  ]) {
    test(
      'merges deliveries with newestFirst=$newestFirst and failedWrite=$failRecoveryWrite',
      () async {
        final fixture = MobileVideoFixture();
        await fixture.init();
        final before = fixture.state;
        final delivered = Completer<File>();
        final reply = Completer<void>();

        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        addTearDown(() async {
          if (!reply.isCompleted) reply.complete();
          messenger.setMockMethodCallHandler(media, null);
          await fixture.close();
        });
        final source = await fixture.file('source.mp4', 'original');
        final initial = fixture.project(source.path);
        before.project = initial.copyWith(
          candidates: [
            ...initial.candidates,
            const Candidate(
              id: 'second',
              startMs: 4000,
              endMs: 6000,
              eventMs: 4900,
              reviewed: true,
            ),
          ],
        );
        expect(await before.renameProject('Saved project'), isTrue);
        var failHistory = true;
        messenger.setMockMethodCallHandler(provider, (_) async {
          if (failHistory && before.project.exportHistory.isNotEmpty) {
            throw PlatformException(code: 'HISTORY_IO');
          }
          return fixture.root.path;
        });
        var attempt = 0;
        final numbers = <int>[];
        late File first;
        messenger.setMockMethodCallHandler(media, (call) async {
          if (call.method != 'exportClip') return null;
          final args = call.arguments as Map;
          final index = args['clipIndex'] as int;
          numbers.add(index);
          if (attempt == 0 && index == 2) {
            throw PlatformException(code: 'ENCODER_IO');
          }
          final file = File(args['outputPath'] as String);
          await file.writeAsString('movie number $index, attempt $attempt');
          if (attempt == 0) first = file;
          if (attempt == 1) {
            delivered.complete(file);
            await reply.future;
          }
          return {'outputPath': file.path};
        });

        await before.exportClips();
        final result = before.exportResult!;
        expect(result.failedIndex, 1);
        expect(result.files.single.path, first.path);
        expect(before.project.exportHistory, isEmpty);
        expect(before.exportHistoryWarning, isNotNull);
        failHistory = false;
        attempt = 1;
        expect(
          await before.resumeExportTask(result.taskId!, result.revision),
          isTrue,
        );
        final second = await delivered.future;
        expect(numbers, [1, 2, 2]);
        expect(
          File('${first.parent.path}/.bhe-export.json').existsSync(),
          isTrue,
        );
        expect(
          File('${second.parent.path}/.bhe-export.json').existsSync(),
          isTrue,
        );

        before.dispose();
        reply.complete();
        await pumpEventQueue(times: 50);
        final root = first.parent.parent;
        final dirs = root.listSync().whereType<Directory>().toList();
        expect(dirs, hasLength(2));
        final old = first.parent;
        final newer = second.parent;
        var originalFile = first;
        var resumedFile = second;
        final wasNewestFirst = dirs.first.path == newer.path;
        if (wasNewestFirst != newestFirst) {
          // A directory scan can return either order. Switch the contents
          // (valid intent plus its movie) to force the requested enumeration.
          // Neither movie was persisted in the project's history.
          final exchange = await Directory.systemTemp.createTemp(
            'bhe_exchange_',
          );
          addTearDown(() => exchange.delete(recursive: true));
          for (final entry in old.listSync()) {
            entry.renameSync('${exchange.path}/${entry.uri.pathSegments.last}');
          }
          for (final entry in newer.listSync()) {
            entry.renameSync('${old.path}/${entry.uri.pathSegments.last}');
          }
          for (final entry in exchange.listSync()) {
            entry.renameSync('${newer.path}/${entry.uri.pathSegments.last}');
          }
          originalFile = File('${newer.path}/${first.uri.pathSegments.last}');
          resumedFile = File('${old.path}/${second.uri.pathSegments.last}');
        }
        expect(
          root.listSync().first.path == resumedFile.parent.path,
          newestFirst,
        );
        File intentFor(File movie) =>
            File('${movie.parent.path}/.bhe-export.json');
        MobileAppState reopen() => fixture.state = MobileAppState(
          videoProbe: MobileVideoFixture.inspect,
        );
        if (failRecoveryWrite) {
          var blockWrite = true;
          messenger.setMockMethodCallHandler(provider, (_) async {
            if (blockWrite && fixture.state.project.exportHistory.isNotEmpty) {
              throw PlatformException(code: "RECOVERY_HISTORY_IO");
            }
            return fixture.root.path;
          });
          final failed = reopen();
          await failed.ready;
          expect(failed.project.exportHistory, isEmpty);
          expect(intentFor(originalFile).existsSync(), isTrue);
          expect(intentFor(resumedFile).existsSync(), isTrue);
          blockWrite = false;
          failed.dispose();
        }
        final after = reopen();
        await after.ready;
        final recovered = after.project.exportHistory.single;
        expect(recovered.id, result.taskId);
        expect(recovered.recovery?["revision"], 1);
        expect(recovered.files.map((file) => file.outputIndex), [0, 1]);
        expect(
          await after.exportHistoryFilePath(recovered.files.first),
          await originalFile.resolveSymbolicLinks(),
        );
        expect(
          await after.exportHistoryFilePath(recovered.files.last),
          await resumedFile.resolveSymbolicLinks(),
        );
        expect(originalFile.readAsStringSync(), "movie number 1, attempt 0");
        expect(resumedFile.readAsStringSync(), "movie number 2, attempt 1");
        expect(intentFor(originalFile).existsSync(), isFalse);
        expect(intentFor(resumedFile).existsSync(), isFalse);
        expect(await after.resumeExportTask(recovered.id, 1), isFalse);
        expect(numbers, [1, 2, 2]);
      },
      timeout: const Timeout(Duration(seconds: 20)),
    );
  }
}
