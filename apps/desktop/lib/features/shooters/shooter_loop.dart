import 'dart:math' as math;

/// The score is timed in the original video's clock, independently of the
/// review trim and the earlier frame used to identify the shooter.
({int startMs, int endMs}) shooterLoopWindow(int eventMs, int? durationMs) {
  final goal = math.max(0, eventMs);
  final end = durationMs == null
      ? goal + 1000
      : math.min(goal + 1000, durationMs);
  return (startMs: math.max(0, math.min(goal, end) - 3000), endMs: end);
}

List<String> shooterLoopArguments(
  String source,
  int eventMs,
  int? durationMs, {
  required bool hardwareDecode,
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
    "scale='min(iw,1280)':-2",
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
