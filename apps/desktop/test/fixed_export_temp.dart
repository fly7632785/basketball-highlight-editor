import 'package:desktop/core/work_directory.dart';

/// Widget tests use fake transports, so only the RPC path needs a fixture.
class FixedExportTemp extends WorkDirectories {
  FixedExportTemp()
    : super(environment: const {}, executable: '', isWindows: false);

  static const path = '/synthetic/Temp';

  @override
  Future<String> exportTemp({bool usesTemp = true}) async => path;
}
