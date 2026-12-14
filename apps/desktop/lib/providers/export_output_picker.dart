import 'package:file_selector/file_selector.dart';
import 'package:bhe_core/bhe_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/native_file_dialog.dart';

final exportOutputPickerProvider = Provider((ref) => ExportOutputPicker());

/// Keeps the native modal boundary replaceable in export regression tests.
class ExportOutputPicker {
  Future<String?> mergedPath({required String typeLabel, String projectName = 'Project'}) async {
    await prepareFileDialog();
    final location = await getSaveLocation(
      suggestedName: 'BHE-${safeFileName(projectName)}-highlights.mp4',
      acceptedTypeGroups: [
        XTypeGroup(label: typeLabel, extensions: ['mp4']),
      ],
    );
    return location?.path;
  }

  Future<String?> directory({required String confirmLabel}) async {
    await prepareFileDialog();
    return getDirectoryPath(confirmButtonText: confirmLabel);
  }

  Future<String?> statsCsvPath({
    required String typeLabel,
    String projectName = 'Project',
    bool english = false,
  }) async {
    await prepareFileDialog();
    final safe = safeFileName(projectName);
    final suggested = english ? '${safe}_game_stats.csv' : '${safe}_比赛数据.csv';
    final location = await getSaveLocation(
      suggestedName: suggested,
      acceptedTypeGroups: [
        XTypeGroup(label: typeLabel, extensions: ['csv']),
      ],
    );
    return location?.path;
  }
}
