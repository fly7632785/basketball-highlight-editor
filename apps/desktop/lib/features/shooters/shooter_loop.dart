import 'dart:math' as math;

import '../../core/video_orientation.dart';

/// The score is timed in the original video's clock, independently of the
/// review trim and the earlier frame used to identify the shooter.
({int startMs, int endMs}) shooterLoopWindow(int eventMs, int? durationMs) {
  final goal = math.max(0, eventMs);
  final end = durationMs == null
      ? goal + 1000
      : math.min(goal + 1000, durationMs);
  return (startMs: math.max(0, math.min(goal, end) - 3000), endMs: end);
}

/// FFmpeg filter applying clockwise manual user rotation (0/90/180/270)
/// on top of FFmpeg's default container autorotate.
String? shooterLoopRotationFilter(int userRotation) {
  switch (normalizeUserRotation(userRotation)) {
    case 90:
      return 'transpose=1';
    case 180:
      return 'transpose=1,transpose=1';
    case 270:
      return 'transpose=2';
    default:
      return null;
  }
}

/// Video filter chain for shooter hover loops: rotate before scaling so the
/// 1280px width cap applies to the displayed orientation.
String shooterLoopVideoFilter({int userRotation = 0}) {
  const scale = "scale='min(iw,1280)':-2";
  final rotate = shooterLoopRotationFilter(userRotation);
  return rotate == null ? scale : '$rotate,$scale';
}

/// Local cache key for hover loop frames; includes [userRotation] so a
/// re-rotated video never reuses stale frames from a previous orientation.
String shooterLoopCacheKey({
  required String clipId,
  required String sourcePath,
  required int eventMs,
  required int? durationMs,
  int userRotation = 0,
}) =>
    '$clipId|$sourcePath|$eventMs|${durationMs ?? ''}|${normalizeUserRotation(userRotation)}';

List<String> shooterLoopArguments(
  String source,
  int eventMs,
  int? durationMs, {
  required bool hardwareDecode,
  int userRotation = 0,
}) {
  final window = shooterLoopWindow(eventMs, durationMs);
  return [
    '-nostdin',
    '-loglevel',
    'error',
    if (hardwareDecode) ...['-hwaccel', 'auto'],
    '-ss',
    (window.startMs / 1000).toString(),
    '-i',
    source,
    '-t',
    ((window.endMs - window.startMs) / 1000).toString(),
    '-map',
    '0:v:0',
    '-an',
    '-vf',
    shooterLoopVideoFilter(userRotation: userRotation),
    '-fpsmax',
    '30',
    '-c:v',
    'mjpeg',
    '-q:v',
    '5',
    '-f',
    'mpjpeg',
    'pipe:1',
  ];
}
