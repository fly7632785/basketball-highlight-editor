import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'app_diagnostics.dart' show isHdrVideoForPlayer;
import 'app_log.dart';
import 'engine_session.dart' show JsonMap;

/// 播放器画面的方向修正。
///
/// 手机视频把转正角度写在容器里（`rotation` side data）。Windows 上关了硬件加速，
/// mpv 的软件渲染**不处理旋转**：90/270 度时 media_kit 按转正后的尺寸分配缓冲区，
/// mpv 却按未转的画面裁剪，越界后画面错位、左右重复、带绿边；180 度则原样不转
/// （头下脚上）。用随包 libmpv 的软件渲染在 Mac 上复现过。
///
/// 做法：打开带旋转角的源之前让 mpv 按编码方向输出（[matchPlayerToSourceRotation]），
/// 再由本组件转正：
/// 1. 90/270 度时子组件按编码方向排版（外框宽高互换），外层 [RotatedBox] 转到显示方向；
/// 2. 不强制宽高比：media_kit 把纹理宽、高各自截到 1920×1080 内，竖的 720×1512 会变成
///    带左右黑边的 720×1080，调用方传 `BoxFit.cover` 把黑边裁掉（和 4:3 横拍同一个做法）。
/// 弹原生对话框期间为 true：所有 [OrientedVideo] 换成占位，不再显示视频纹理。
final ValueNotifier<bool> videoSurfaceHidden = ValueNotifier<bool>(false);

int _videoSurfaceHolds = 0;

/// 测试用：清掉没归还的占位计数，免得上一个用例漏还影响下一个。
@visibleForTesting
void resetVideoSurfaceHoldsForTest() {
  _videoSurfaceHolds = 0;
  videoSurfaceHidden.value = false;
}

/// 把视频画面换成占位。引导遮罩、保存窗口等各自占一份，互不覆盖；
/// 返回的函数只能用一次，用来归还自己那一份，全部归还后画面才恢复。
VoidCallback holdVideoSurfaceHidden() {
  _videoSurfaceHolds++;
  videoSurfaceHidden.value = true;
  var released = false;
  return () {
    if (released) return;
    released = true;
    _videoSurfaceHolds--;
    videoSurfaceHidden.value = _videoSurfaceHolds > 0;
  };
}

class OrientedVideo extends StatelessWidget {
  const OrientedVideo({
    super.key,
    required this.controller,
    required this.rotation,
    this.fit = BoxFit.contain,
  });

  final VideoController? controller;

  /// 源文件声明的旋转角度（引擎 `inspect_video` 返回的 `rotation`），按 ffmpeg 显示矩阵
  /// 的约定是**逆时针**角度：90 表示显示时要把编码画面逆时针转 90°。
  final int rotation;

  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: videoSurfaceHidden,
      builder: (context, hidden, _) => hidden && controller != null
          ? const ColoredBox(color: Colors.black)
          : _buildVideo(),
    );
  }

  Widget _buildVideo() {
    final c = controller;
    if (c == null) {
      return const SizedBox.shrink();
    }
    final turns = rotationQuarterTurns(rotation);
    final child = Video(controller: c, fit: fit, controls: NoVideoControls);
    // 统一子树结构，避免 0°→90°→180°→270° 实时切换时卸载重建 Video 纹理。
    return LayoutBuilder(
      builder: (context, constraints) {
        final hasBounds =
            constraints.hasBoundedWidth && constraints.hasBoundedHeight;
        final swapped = turns.isOdd;
        final sized = hasBounds
            ? SizedBox(
                width: swapped ? constraints.maxHeight : constraints.maxWidth,
                height: swapped ? constraints.maxWidth : constraints.maxHeight,
                child: child,
              )
            : child;
        return RotatedBox(quarterTurns: turns, child: sized);
      },
    );
  }
}

/// 规范化用户手动旋转角度（顺时针 0/90/180/270），非法值当 0。
int normalizeUserRotation(int? rotation) {
  switch (rotation) {
    case 90:
    case 180:
    case 270:
      return rotation!;
    default:
      return 0;
  }
}

/// 顺时针旋转一次（0 → 90 → 180 → 270 → 0）。
int nextUserRotation(int? current) => (normalizeUserRotation(current) + 90) % 360;

/// 读取视频容器声明的旋转角（逆时针角度）。
int videoSourceRotation(JsonMap? video) =>
    (video?['rotation'] as num?)?.toInt() ?? 0;

/// 读取用户手动旋转角（顺时针 0/90/180/270）。
int videoUserRotation(JsonMap? video) =>
    normalizeUserRotation((video?['user_rotation'] as num?)?.toInt());

/// 合成容器旋转（逆时针）与用户手动旋转（顺时针），返回等价逆时针角度（0/90/180/270）。
int effectiveVideoRotation({
  required int sourceRotation,
  int userRotation = 0,
}) {
  final user = normalizeUserRotation(userRotation);
  return ((sourceRotation - user) % 360 + 360) % 360;
}

/// 读取视频合成旋转角（逆时针角度）。
int videoEffectiveRotation(JsonMap? video) => effectiveVideoRotation(
  sourceRotation: videoSourceRotation(video),
  userRotation: videoUserRotation(video),
);

/// 把逆时针的 [rotation] 换成 [RotatedBox] 用的顺时针四分之一圈数（0/1/2/3），非法值当 0。
int rotationQuarterTurns(int rotation) {
  final normalized = ((-rotation % 360) + 360) % 360;
  switch (normalized) {
    case 90:
      return 1;
    case 180:
      return 2;
    case 270:
      return 3;
    default:
      return 0;
  }
}

/// 调试用：`--dart-define=BHE_SOFTWARE_VIDEO=true`（或 `=1` / 环境变量 `BHE_SOFTWARE_VIDEO=1`）
/// 强制所有视频（含 Windows HDR）走软件渲染 + [OrientedVideo] 转正。
const _forceSoftwareVideoDefine = String.fromEnvironment('BHE_SOFTWARE_VIDEO');

bool _isTruthyFlag(String? value) {
  final normalized = value?.trim().toLowerCase();
  return normalized == '1' || normalized == 'true';
}

/// 是否显式强制走软件渲染。
bool isForceSoftwareVideo({String? dartDefine, String? envValue}) {
  final define = dartDefine ?? _forceSoftwareVideoDefine;
  if (_isTruthyFlag(define)) return true;
  final env = envValue ?? Platform.environment['BHE_SOFTWARE_VIDEO'];
  return _isTruthyFlag(env);
}

/// 默认播放器是否走软件渲染：Windows 普通/SDR 视频走软件渲染，非 Windows 走硬件渲染。
bool useSoftwareVideo() => Platform.isWindows || isForceSoftwareVideo();

/// 按当前打开视频决定是否走软件渲染：
/// - 若显式设置了 `BHE_SOFTWARE_VIDEO=1/true`：始终软渲；
/// - Windows 普通 SDR 维持软渲（零回归），Windows HDR 原片（PQ/HLG + 10bit + BT.2020）
///   改走硬件渲染以启用 mpv GPU 色调映射；
/// - 非 Windows 平台维持硬件渲染。
bool useSoftwareVideoFor(
  JsonMap? video, {
  bool? isWindows,
  bool? forceSoftware,
}) {
  if (forceSoftware ?? isForceSoftwareVideo()) return true;
  if (!(isWindows ?? Platform.isWindows)) return false;
  return !isHdrVideoForPlayer(video);
}

/// 播放器是否已经把画面转正。
///
/// 软件渲染下 mpv 不处理旋转，要由 [OrientedVideo] 转正（见
/// [matchPlayerToSourceRotation]）；硬件渲染交给播放器 GPU 管线自己处理。
bool playerAppliesRotation({bool? useSoftware}) =>
    !(useSoftware ?? useSoftwareVideo());

/// 传给 [OrientedVideo] 的旋转角（逆时针角度）：
/// - 软件渲染：mpv 按编码方向输出（`video-rotate=no`），由 [OrientedVideo] 一次性应用
///   容器旋转与用户手动旋转的合成角度；
/// - 硬件渲染：mpv GPU 已按容器旋转元数据转正，[OrientedVideo] 只需再叠加用户手动旋转，
///   避免二次旋转容器角度，且点击旋转可即时生效。
int orientedVideoRotationFor({
  required int rotation,
  int userRotation = 0,
  required bool useSoftware,
}) {
  final user = normalizeUserRotation(userRotation);
  if (useSoftware) {
    return effectiveVideoRotation(
      sourceRotation: rotation,
      userRotation: user,
    );
  }
  return ((-user) % 360 + 360) % 360;
}

/// 传给 mpv `video-rotate` 的属性值：
/// - 硬件渲染：`'0'`（mpv 按容器旋转元数据自动转正）；
/// - 软件渲染：有旋转角时 `'no'`（按编码方向输出交给 [OrientedVideo] 转正），无旋转角时 `'0'`。
String videoRotatePropertyFor({
  required int rotation,
  required bool useSoftware,
}) {
  if (!useSoftware) return '0';
  return rotationQuarterTurns(rotation) == 0 ? '0' : 'no';
}

/// 打开视频之前调用（播放器会在片源之间复用，每次 open 前都要调）：按当前实际生效的
/// [useSoftware] 设置 mpv `video-rotate`，保证软/硬渲切换后旋转状态闭环。
Future<void> matchPlayerToSourceRotation(
  Player player, {
  required int rotation,
  bool? useSoftware,
}) async {
  final software = useSoftware ?? useSoftwareVideo();
  final native = player.platform;
  if (native is! NativePlayer) return;
  await native.setProperty(
    'video-rotate',
    videoRotatePropertyFor(rotation: rotation, useSoftware: software),
  );
}

typedef VideoControllerFactory =
    VideoController Function(
      Player player, {
      required bool enableHardwareAcceleration,
    });

typedef VideoControllerReadyWaiter =
    Future<void> Function(VideoController controller);

class ConfiguredVideoController {
  const ConfiguredVideoController({
    required this.controller,
    required this.useSoftware,
  });

  final VideoController controller;
  final bool useSoftware;
}

/// 创建 [VideoController]，按 [video] 决定是否启用硬件渲染；若硬件渲染创建或
/// 初始化抛错，记 warn 日志后自动回退软件渲染，避免闪退。
Future<ConfiguredVideoController> createVideoControllerForVideo(
  Player player, {
  required String where,
  required JsonMap? video,
  bool? isWindows,
  bool? forceSoftware,
  VideoControllerFactory? factory,
  VideoControllerReadyWaiter? waitReady,
}) async {
  final build =
      factory ??
      (p, {required bool enableHardwareAcceleration}) => VideoController(
        p,
        configuration: VideoControllerConfiguration(
          enableHardwareAcceleration: enableHardwareAcceleration,
        ),
      );
  final wantSoftware = useSoftwareVideoFor(
    video,
    isWindows: isWindows,
    forceSoftware: forceSoftware,
  );
  if (wantSoftware) {
    return ConfiguredVideoController(
      controller: build(player, enableHardwareAcceleration: false),
      useSoftware: true,
    );
  }
  try {
    final controller = build(player, enableHardwareAcceleration: true);
    if (waitReady != null) {
      await waitReady(controller);
    } else if (factory == null) {
      await controller.platform.future;
    }
    return ConfiguredVideoController(
      controller: controller,
      useSoftware: false,
    );
  } catch (error) {
    appLog('warn', 'player', '$where 硬件渲染初始化失败，自动回退软件渲染: $error');
    final fallback = build(player, enableHardwareAcceleration: false);
    if (factory == null) {
      unawaited(fallback.platform.future.then<void>((_) {}, onError: (_) {}));
    }
    return ConfiguredVideoController(
      controller: fallback,
      useSoftware: true,
    );
  }
}
