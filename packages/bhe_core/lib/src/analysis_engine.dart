import 'models.dart';

class AnalysisProgress {
  const AnalysisProgress({
    required this.stage,
    required this.progress,
    required this.message,
    this.processedFrames,
    this.totalFrames,
    this.eta,
    this.candidates = const [],
  });

  final AnalysisStage stage;
  final double progress;
  final String message;
  final int? processedFrames;
  final int? totalFrames;
  final Duration? eta;
  final List<Candidate> candidates;
}

class AnalysisFrame {
  const AnalysisFrame({
    required this.timeMs,
    required this.width,
    required this.height,
    required this.imageBytes,
  });

  final int timeMs;
  final int width;
  final int height;
  final List<int> imageBytes;
}

/// Non-native implementations are subscribed after the existing review is
/// cleared. A cancellable asynchronous preparation that must preserve reviews
/// needs an explicit preparation/start handshake; mobile state currently
/// implements that handshake for NativeAnalysisEngine.
abstract interface class MobileAnalysisEngine {
  Stream<AnalysisProgress> analyze({
    required VideoInfo video,
    required Roi hoopRoi,
    Roi? rimRoi,
    required Roi netRoi,
    required AnalysisSettings settings,
  });

  Future<Map<String, dynamic>?> suggestRoi({
    required VideoInfo video,
    required int startMs,
    required int modelSize,
  });

  Stream<AnalysisProgress> recoverAnalysis();

  Future<void> cancel();

  /// Saves one video frame as a small JPEG for the project cover. Returns
  /// false when the frame could not be read.
  Future<bool> extractCover({
    required String videoPath,
    required int timeMs,
    required String outputPath,
  });
}

class MobileAnalysisEngineUnavailable implements MobileAnalysisEngine {
  const MobileAnalysisEngineUnavailable();

  @override
  Stream<AnalysisProgress> analyze({
    required VideoInfo video,
    required Roi hoopRoi,
    Roi? rimRoi,
    required Roi netRoi,
    required AnalysisSettings settings,
  }) => Stream<AnalysisProgress>.error(
    const MobileAnalysisException('当前设备暂不支持本地分析，请升级或重装应用。'),
  );

  @override
  Future<void> cancel() async {}

  @override
  Future<bool> extractCover({
    required String videoPath,
    required int timeMs,
    required String outputPath,
  }) async => false;

  @override
  Future<Map<String, dynamic>?> suggestRoi({
    required VideoInfo video,
    required int startMs,
    required int modelSize,
  }) async => null;

  @override
  Stream<AnalysisProgress> recoverAnalysis() =>
      const Stream<AnalysisProgress>.empty();
}

class MobileAnalysisException implements Exception {
  const MobileAnalysisException(this.message);

  final String message;

  @override
  String toString() => message;
}
