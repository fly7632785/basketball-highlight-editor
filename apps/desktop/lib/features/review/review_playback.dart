import 'dart:convert';

import 'package:media_kit/media_kit.dart';

/// Position analysis results without starting playback, including empty results.
Future<void> positionPausedReview(Player player, Duration? position) async {
  await player.pause();
  if (position != null) await player.seek(position);
}

const reviewMomentPreviewPrefsKey = 'bhe.review.moment_preview_v1';

/// A playback-only window. Never write this range back to a candidate or export.
class MomentPreviewWindow {
  const MomentPreviewWindow(this.startMs, this.endMs);
  final int startMs;
  final int endMs;
}

/// Only fine-scan evidence supplies an event anchor suitable for a short preview.
/// Null means use the complete, user-adjusted clip.
MomentPreviewWindow? momentPreviewWindow(Map<String, dynamic> candidate) {
  int? milliseconds(Object? value) {
    final number = value is num ? value : num.tryParse('$value');
    return number != null && number.isFinite ? number.toInt() : null;
  }

  if (candidate['manual'] == true ||
      '${candidate['detector_version'] ?? ''}'.startsWith('manual')) {
    return null;
  }
  final raw = candidate['evidence_json'] ?? candidate['evidence'];
  Object? evidence = raw;
  if (raw is String) {
    try {
      evidence = jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }
  if (evidence is! Map || evidence['analysis_source'] != 'refined') return null;
  final clipStart = milliseconds(
    candidate['review_start_ms'] ?? candidate['default_start_ms'],
  );
  final clipEnd = milliseconds(
    candidate['review_end_ms'] ?? candidate['default_end_ms'],
  );
  final event = milliseconds(candidate['event_time_ms']);
  if (clipStart == null ||
      clipEnd == null ||
      event == null ||
      clipStart < 0 ||
      clipEnd - clipStart < 1200 ||
      event < clipStart ||
      event > clipEnd) {
    return null;
  }
  var start = (event - 800).clamp(clipStart, clipEnd);
  var end = (event + 1200).clamp(clipStart, clipEnd);
  // An anchor near the clip end needs more lead-in to keep a useful window.
  if (end - start < 1200) {
    start = (end - 1200).clamp(clipStart, start);
    end = (start + 1200).clamp(end, clipEnd);
  }
  return MomentPreviewWindow(start, end);
}
