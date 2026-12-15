import 'dart:io';

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/material.dart';

import '../../core/app_log.dart';
import '../../core/windows_shell_reveal.dart';

Future<void> openExportDirectory(
  BuildContext context,
  String directory, {
  String? targetPath,
}) async {
  final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
  try {
    if (Platform.isMacOS) {
      final String? target =
          targetPath == null || !File(targetPath).existsSync()
          ? null
          : targetPath;
      await Process.start(
        'open',
        target == null ? <String>[directory] : <String>['-R', target],
        mode: ProcessStartMode.detached,
      );
    } else if (Platform.isWindows) {
      // 不在界面线程做任何存在性检查:NAS 掉线时 File(...).existsSync()
      // 会同步阻塞到网络超时,界面会冻住。targetPath 原样交给后台
      // isolate,由 windows_shell_reveal.dart 在 isolate 内判断,文件
      // 不存在时仅打开目录;正斜杠路径在内部归一化为反斜杠;失败时抛
      // 异常走统一提示。
      await openInWindowsExplorer(directory: directory, select: targetPath);
    } else if (Platform.isLinux) {
      await Process.start('xdg-open', <String>[
        directory,
      ], mode: ProcessStartMode.detached);
    } else {
      throw UnsupportedError('当前平台不支持打开文件目录');
    }
  } catch (error) {
    final detail = error is ShellRevealException
        ? (error.detail ?? error.message)
        : '$error';
    appLog('warn', 'export', '打开目录失败 dir=$directory error=$detail');
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(l10n?.text('无法打开目录') ?? '无法打开目录'),
        content: SelectableText(
          '$directory\n\n${context.bheText(error.toString())}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n?.text('知道了') ?? '知道了'),
          ),
        ],
      ),
    );
  }
}
