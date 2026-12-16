import 'dart:convert';
import 'package:desktop/features/review/review_playback.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> candidate({
  int start = 10000,
  int end = 15000,
  Object? event = 13000,
}) => {
  'default_start_ms': start,
  'default_end_ms': end,
  'event_time_ms': event,
  'evidence_json': jsonEncode({'analysis_source': 'refined'}),
};

void main() {
  test(
    'preview is event minus 800 to plus 1200 without changing export data',
    () {
      final clip = {
        ...candidate(),
        'start_ms': 10000,
        'end_ms': 15000,
        'trim': {'start': 10000, 'end': 15000},
      };
      final before = jsonEncode(clip);
      final window = momentPreviewWindow(clip)!;
      expect((window.startMs, window.endMs), (12200, 14200));
      expect(jsonEncode(clip), before);
    },
  );
  test('clamps to adjusted clip and expands at edges to at least 1200ms', () {
    for (final event in [10000, 10100, 14900, 15000]) {
      final window = momentPreviewWindow(candidate(event: event))!;
      expect(window.startMs, greaterThanOrEqualTo(10000));
      expect(window.endMs, lessThanOrEqualTo(15000));
      expect(window.endMs - window.startMs, greaterThanOrEqualTo(1200));
      expect(event, inInclusiveRange(window.startMs, window.endMs));
    }
    final window = momentPreviewWindow({
      ...candidate(),
      'review_start_ms': 12800,
      'review_end_ms': 14500,
    })!;
    expect((window.startMs, window.endMs), (12800, 14200));
  });
  test('unreliable anchors and clips shorter than 1200ms use full clip', () {
    for (final clip in [
      candidate(event: null),
      candidate(event: 'bad'),
      candidate(event: double.nan),
      candidate(event: 9999),
      candidate(event: 15001),
      candidate(end: 11000, event: 10500),
      {...candidate(), 'manual': true},
      {...candidate(), 'detector_version': 'manual:v1'},
      {
        ...candidate(),
        'evidence_json': {'analysis_source': 'manual'},
      },
      {
        ...candidate(),
        'evidence_json': {'analysis_source': 'coarse'},
      },
      {...candidate(), 'evidence_json': '{invalid'},
      {...candidate(), 'evidence_json': null},
    ]) {
      expect(momentPreviewWindow(clip), isNull, reason: clip.toString());
    }
  });
}
