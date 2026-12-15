import 'models.dart';

class SkippedAudioTrack {
  const SkippedAudioTrack({required this.index, required this.mime});
  final int index;
  final String mime;
}

class ExportProgress {
  const ExportProgress({
    required this.progress,
    required this.message,
    this.outputPath,
    this.skippedAudioTracks = const [],
    this.mergedOverlapCount,
    this.committed = false,
  });

  final double progress;
  final String message;
  final String? outputPath;
  final List<SkippedAudioTrack> skippedAudioTracks;
  final int? mergedOverlapCount;
  final bool committed;
}

abstract interface class MobileExportEngine {
  Stream<ExportProgress> exportClips({
    required VideoInfo video,
    required List<Candidate> candidates,
    required String outputDirectory,
    String projectName = 'Project',
  });

  Stream<ExportProgress> mergeClips({
    required VideoInfo video,
    required List<Candidate> candidates,
    required String outputPath,
  });

  Future<void> cancel();

  Future<void> saveToLibrary(String path);
}

class MobileExportEngineUnavailable implements MobileExportEngine {
  const MobileExportEngineUnavailable();

  @override
  Stream<ExportProgress> exportClips({
    required VideoInfo video,
    required List<Candidate> candidates,
    required String outputDirectory,
    String projectName = 'Project',
  }) => Stream<ExportProgress>.error(
    const MobileExportException('当前设备暂不支持导出，请重装应用后重试。'),
  );

  @override
  Stream<ExportProgress> mergeClips({
    required VideoInfo video,
    required List<Candidate> candidates,
    required String outputPath,
  }) => Stream<ExportProgress>.error(
    const MobileExportException('当前设备暂不支持导出，请重装应用后重试。'),
  );

  @override
  Future<void> cancel() async {}

  @override
  Future<void> saveToLibrary(String path) async {
    throw const MobileExportException('当前设备暂不支持保存到相册，请重装应用后重试。');
  }
}

class MobileExportException implements Exception {
  const MobileExportException(this.message);
  final String message;
  @override
  String toString() => message;
}
