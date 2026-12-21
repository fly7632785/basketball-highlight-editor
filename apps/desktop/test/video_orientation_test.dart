import 'dart:io';

import 'package:desktop/core/app_diagnostics.dart';
import 'package:desktop/core/app_log.dart';
import 'package:desktop/core/video_orientation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'review_advance_playback_test.dart' show MemoryPlayback;

class _FakeVideoController extends Fake implements VideoController {
  _FakeVideoController({required this.hardware});

  final bool hardware;
}

void main() {
  const sdrVideo = <String, dynamic>{
    'pix_fmt': 'yuv420p',
    'color_transfer': 'bt709',
    'color_primaries': 'bt709',
    'color_space': 'bt709',
  };

  const hlgHdrVideo = <String, dynamic>{
    'pix_fmt': 'yuv420p10le',
    'color_transfer': 'arib-std-b67',
    'color_primaries': 'bt2020',
    'color_space': 'bt2020nc',
  };

  const pqHdrVideo = <String, dynamic>{
    'pix_fmt': 'p010le',
    'color_transfer': 'smpte2084',
    'color_primaries': 'bt2020',
    'color_space': 'bt2020nc',
  };

  group('rotationQuarterTurns', () {
    test('0 度不旋转', () {
      expect(rotationQuarterTurns(0), 0);
    });

    test('360 度等于不旋转', () {
      expect(rotationQuarterTurns(360), 0);
    });

    // rotation 是逆时针角度，RotatedBox 按顺时针转。
    test('逆时针 90 度要顺时针转四分之三圈', () {
      expect(rotationQuarterTurns(90), 3);
    });

    test('180 度转半圈', () {
      expect(rotationQuarterTurns(180), 2);
    });

    test('逆时针 270 度要顺时针转四分之一圈', () {
      expect(rotationQuarterTurns(270), 1);
    });

    test('手机竖拍常见的 -90（顺时针 90 度）转四分之一圈', () {
      expect(rotationQuarterTurns(-90), 1);
    });

    test('超过 360 的角度归一化（450 等价于 90）', () {
      expect(rotationQuarterTurns(450), 3);
    });

    test('无法识别的角度当不旋转处理', () {
      expect(rotationQuarterTurns(37), 0);
    });
  });

  group('Windows HDR 硬件渲染与旋转闭环（事项 373 方案 2）', () {
    test('Windows + SDR 维持软件渲染与 OrientedVideo 旋转', () async {
      expect(
        useSoftwareVideoFor(sdrVideo, isWindows: true, forceSoftware: false),
        isTrue,
      );
      expect(
        useSoftwareVideoFor(null, isWindows: true, forceSoftware: false),
        isTrue,
      );

      final requests = <bool>[];
      final player = Player(platformPlayer: MemoryPlayback());
      addTearDown(player.dispose);
      final configured = await createVideoControllerForVideo(
        player,
        where: '测试',
        video: sdrVideo,
        isWindows: true,
        forceSoftware: false,
        factory: (_, {required enableHardwareAcceleration}) {
          requests.add(enableHardwareAcceleration);
          return _FakeVideoController(hardware: enableHardwareAcceleration);
        },
      );

      expect(requests, [false]);
      expect(configured.useSoftware, isTrue);
      expect(playerAppliesRotation(useSoftware: configured.useSoftware), isFalse);
      expect(
        videoRotatePropertyFor(rotation: 0, useSoftware: configured.useSoftware),
        '0',
      );
      expect(
        videoRotatePropertyFor(rotation: 90, useSoftware: configured.useSoftware),
        'no',
      );
      expect(
        videoRotatePropertyFor(rotation: 270, useSoftware: configured.useSoftware),
        'no',
      );
      expect(
        orientedVideoRotationFor(
          rotation: 90,
          useSoftware: configured.useSoftware,
        ),
        90,
      );
      expect(
        orientedVideoRotationFor(
          rotation: 270,
          useSoftware: configured.useSoftware,
        ),
        270,
      );
    });

    test('Windows + HDR（HLG/PQ）横屏与竖屏 90°/270° 切硬件渲染且无二次旋转', () async {
      for (final hdr in [hlgHdrVideo, pqHdrVideo]) {
        expect(
          useSoftwareVideoFor(hdr, isWindows: true, forceSoftware: false),
          isFalse,
        );
        final requests = <bool>[];
        final player = Player(platformPlayer: MemoryPlayback());
        addTearDown(player.dispose);
        final configured = await createVideoControllerForVideo(
          player,
          where: '测试',
          video: hdr,
          isWindows: true,
          forceSoftware: false,
          factory: (_, {required enableHardwareAcceleration}) {
            requests.add(enableHardwareAcceleration);
            return _FakeVideoController(hardware: enableHardwareAcceleration);
          },
        );

        expect(requests, [true]);
        expect(configured.useSoftware, isFalse);
        expect(
          playerAppliesRotation(useSoftware: configured.useSoftware),
          isTrue,
        );
        for (final rotation in [0, 90, 270]) {
          expect(
            videoRotatePropertyFor(
              rotation: rotation,
              useSoftware: configured.useSoftware,
            ),
            '0',
          );
          expect(
            orientedVideoRotationFor(
              rotation: rotation,
              useSoftware: configured.useSoftware,
            ),
            0,
          );
        }

        final toneCalls = <List<String>>[];
        final applied = await applyToneMappingStep(
          alreadyApplied: false,
          video: hdr,
          where: '测试',
          setProperty: (k, v) async => toneCalls.add([k, v]),
        );
        expect(applied, isTrue);
        expect(
          Map.fromEntries(toneCalls.map((e) => MapEntry(e[0], e[1]))),
          hdrToneMappingProperties,
        );
      }
    });

    test('Windows 上 HDR 切回 SDR 时切换渲染模式并复位色调映射', () async {
      final player = Player(platformPlayer: MemoryPlayback());
      addTearDown(player.dispose);
      final hdrConfigured = await createVideoControllerForVideo(
        player,
        where: '测试',
        video: hlgHdrVideo,
        isWindows: true,
        forceSoftware: false,
        factory: (_, {required enableHardwareAcceleration}) =>
            _FakeVideoController(hardware: enableHardwareAcceleration),
      );
      final sdrConfigured = await createVideoControllerForVideo(
        player,
        where: '测试',
        video: sdrVideo,
        isWindows: true,
        forceSoftware: false,
        factory: (_, {required enableHardwareAcceleration}) =>
            _FakeVideoController(hardware: enableHardwareAcceleration),
      );
      expect(hdrConfigured.useSoftware, isFalse);
      expect(sdrConfigured.useSoftware, isTrue);

      final calls = <List<String>>[];
      var applied = await applyToneMappingStep(
        alreadyApplied: false,
        video: hlgHdrVideo,
        where: '测试',
        setProperty: (k, v) async => calls.add([k, v]),
      );
      expect(applied, isTrue);
      applied = await applyToneMappingStep(
        alreadyApplied: applied,
        video: sdrVideo,
        where: '测试',
        setProperty: (k, v) async => calls.add([k, v]),
      );
      expect(applied, isFalse);
      expect(calls.skip(4).every((c) => c[1] == 'auto'), isTrue);
    });

    test('BHE_SOFTWARE_VIDEO=1 或 true 强制覆盖 Windows HDR 走软渲', () async {
      expect(isForceSoftwareVideo(dartDefine: '1', envValue: ''), isTrue);
      expect(isForceSoftwareVideo(dartDefine: 'true', envValue: ''), isTrue);
      expect(isForceSoftwareVideo(dartDefine: '', envValue: '1'), isTrue);
      expect(isForceSoftwareVideo(dartDefine: '', envValue: 'TRUE'), isTrue);
      expect(isForceSoftwareVideo(dartDefine: '', envValue: '0'), isFalse);

      expect(
        useSoftwareVideoFor(hlgHdrVideo, isWindows: true, forceSoftware: true),
        isTrue,
      );
      final requests = <bool>[];
      final player = Player(platformPlayer: MemoryPlayback());
      addTearDown(player.dispose);
      final configured = await createVideoControllerForVideo(
        player,
        where: '测试',
        video: hlgHdrVideo,
        isWindows: true,
        forceSoftware: true,
        factory: (_, {required enableHardwareAcceleration}) {
          requests.add(enableHardwareAcceleration);
          return _FakeVideoController(hardware: enableHardwareAcceleration);
        },
      );
      expect(requests, [false]);
      expect(configured.useSoftware, isTrue);
      expect(
        videoRotatePropertyFor(rotation: 90, useSoftware: configured.useSoftware),
        'no',
      );
      expect(
        orientedVideoRotationFor(
          rotation: 90,
          useSoftware: configured.useSoftware,
        ),
        90,
      );
    });

    test('硬件 VideoController 同步或异步初始化抛错时记录日志并自动回退软渲', () async {
      final dir = Directory.systemTemp.createTempSync('bhe-video-orient-');
      appLogFileOverride = File('${dir.path}/engine.log');
      addTearDown(() {
        appLogFileOverride = null;
        dir.deleteSync(recursive: true);
      });
      final player = Player(platformPlayer: MemoryPlayback());
      addTearDown(player.dispose);

      // 1) 同步抛错自动回退软渲
      final syncRequests = <bool>[];
      final syncFallback = await createVideoControllerForVideo(
        player,
        where: '审核页',
        video: hlgHdrVideo,
        isWindows: true,
        forceSoftware: false,
        factory: (_, {required enableHardwareAcceleration}) {
          syncRequests.add(enableHardwareAcceleration);
          if (enableHardwareAcceleration) {
            throw StateError('ANGLE init failed');
          }
          return _FakeVideoController(hardware: false);
        },
      );
      expect(syncRequests, [true, false]);
      expect(syncFallback.useSoftware, isTrue);
      expect((syncFallback.controller as _FakeVideoController).hardware, isFalse);
      expect(lastAppLogLine, contains('硬件渲染初始化失败，自动回退软件渲染'));
      expect(
        orientedVideoRotationFor(
          rotation: 270,
          useSoftware: syncFallback.useSoftware,
        ),
        270,
      );

      // 2) 异步初始化（platform.future）抛错自动回退软渲
      final asyncRequests = <bool>[];
      final asyncFallback = await createVideoControllerForVideo(
        player,
        where: '导入页',
        video: pqHdrVideo,
        isWindows: true,
        forceSoftware: false,
        factory: (_, {required enableHardwareAcceleration}) {
          asyncRequests.add(enableHardwareAcceleration);
          return _FakeVideoController(hardware: enableHardwareAcceleration);
        },
        waitReady: (controller) async {
          if ((controller as _FakeVideoController).hardware) {
            throw StateError('d3d11va surface creation failed');
          }
        },
      );
      expect(asyncRequests, [true, false]);
      expect(asyncFallback.useSoftware, isTrue);
      expect(
        (asyncFallback.controller as _FakeVideoController).hardware,
        isFalse,
      );
      expect(
        videoRotatePropertyFor(
          rotation: 270,
          useSoftware: asyncFallback.useSoftware,
        ),
        'no',
      );
    });
  });
}
