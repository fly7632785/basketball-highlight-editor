import 'dart:async';
import 'dart:io';

import 'package:bhe_core/bhe_core.dart';
import 'package:bhe_mobile/mobile_app_state.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_portrait_media.dart';
import '../../support/mobile_video_fixture.dart';

class ReceiptGate extends FakePortraitMedia {
  final published = Completer<String>();
  final returnReceipt = Completer<void>();
  final galleryEntered = Completer<void>();
  final releaseGallery = Completer<void>();
  final callsByNumber = <int>[];
  int? pauseNumber = 2;
  bool stopBeforePublish = false;

  @override
  Future<Object?> handle(MethodCall call) async {
    if (call.method == 'saveToLibrary') {
      galleryEntered.complete();
      await releaseGallery.future;
      return null;
    }
    if (!const [
      'exportClip',
      'exportPortraitClip',
      'mergeClips',
    ].contains(call.method)) {
      return super.handle(call);
    }
    final arguments = call.arguments as Map;
    final number = (arguments['clipIndex'] ?? arguments['batchGroup']) as int;
    callsByNumber.add(number);
    if (number == pauseNumber && stopBeforePublish) {
      final output = File(arguments['outputPath'] as String);
      final staging = File('${output.parent.path}/.unfinished.mp4')
        ..writeAsStringSync('partial');
      published.complete(staging.path);
      await returnReceipt.future;
      throw PlatformException(code: 'EXPORT_CANCELLED');
    }
    final result = await super.handle(call);
    if (number == pauseNumber) {
      published.complete((result as Map)['outputPath'] as String);
      await returnReceipt.future;
    }
    return result;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MobileVideoFixture fixture;
  late ReceiptGate media;
  setUp(() async {
    fixture = MobileVideoFixture();
    await fixture.init();
    media = ReceiptGate()..install();
    final original = await fixture.file('original.mp4', 'original');
    final project = fixture.project(original.path);
    fixture.state.project = project.copyWith(
      candidates: [
        ...project.candidates,
        const Candidate(
          id: 'second',
          startMs: 4000,
          endMs: 6000,
          eventMs: 4900,
          reviewed: true,
          player: 'Bob',
        ),
      ],
    );
    expect(await fixture.state.renameProject('Saved project'), isTrue);
  });
  tearDown(() async {
    if (!media.returnReceipt.isCompleted) media.returnReceipt.complete();
    if (!media.releaseGallery.isCompleted) media.releaseGallery.complete();
    await fixture.close();
    media.close();
  });

  for (final number in [1, 2]) {
    test(
      'restart after native delivery $number adopts its file without encoding',
      () async {
        media.pauseNumber = number;
        final before = fixture.state;
        final export = before.exportClips();
        final alreadyPublished = await media.published.future;
        expect(File(alreadyPublished).existsSync(), isTrue);
        before.dispose();
        media.returnReceipt.complete();
        await export;

        final after = fixture.state = MobileAppState(
          videoProbe: MobileVideoFixture.inspect,
        );
        await after.ready;
        final recovered = after.project.exportHistory.single;
        expect(
          recovered.files.map((file) => file.outputIndex),
          List.generate(number, (index) => index),
        );
        expect(
          await after.exportHistoryFilePath(recovered.files.last),
          await File(alreadyPublished).resolveSymbolicLinks(),
        );
        media.pauseNumber = null;
        expect(await after.resumeExportTask(recovered.id, 0), number == 1);
        while (after.exporting) {
          await pumpEventQueue();
        }
        expect(
          after.project.exportHistory.single.files.map(
            (file) => file.outputIndex,
          ),
          [0, 1],
        );
        expect(media.callsByNumber, [1, 2]);
      },
    );
  }

  test(
    'restart adopts a finalized tag group before its native receipt',
    () async {
      media.pauseNumber = 1;
      final before = fixture.state;
      final export = before.exportByLabels();
      final output = await media.published.future;
      before.dispose();
      media.returnReceipt.complete();
      await export;

      final after = fixture.state = MobileAppState(
        videoProbe: MobileVideoFixture.inspect,
      );
      await after.ready;
      final recovered = after.project.exportHistory.single;
      expect(recovered.mode, 'labels');
      expect(recovered.files.single.name, 'Alice');
      expect(
        await after.exportHistoryFilePath(recovered.files.single),
        await File(output).resolveSymbolicLinks(),
      );
      media.pauseNumber = null;
      expect(await after.resumeExportTask(recovered.id, 0), isTrue);
      while (after.exporting) {
        await pumpEventQueue();
      }
      expect(media.callsByNumber, [1, 2]);
      expect(after.project.exportHistory.single.files.map((f) => f.name), [
        'Alice',
        'Bob',
      ]);
    },
  );

  test('restart ignores an unfinished native temporary file', () async {
    media.pauseNumber = 1;
    media.stopBeforePublish = true;
    final before = fixture.state;
    final export = before.exportClips();
    final staging = await media.published.future;
    before.dispose();
    media.returnReceipt.complete();
    await export;

    final after = fixture.state = MobileAppState(
      videoProbe: MobileVideoFixture.inspect,
    );
    await after.ready;
    expect(await File(staging).exists(), isTrue);
    expect(after.project.exportHistory, isEmpty);
  });

  test(
    'a late gallery save is not recorded in the project switched to',
    () async {
      media.pauseNumber = null;
      final state = fixture.state;
      await state.exportClips();
      final firstProject = state.project.id;
      final save = state.saveExportedFiles(paths: [state.exportedPaths.first]);
      await media.galleryEntered.future;
      expect(state.projectManagementBlockReason, isNotNull);
      await state.createNewProject();
      media.releaseGallery.complete();
      await save;
      expect(state.project.id, isNot(firstProject));
      expect(state.project.exportHistory, isEmpty);
      expect(state.gallerySavedPaths, isEmpty);
    },
  );
}
