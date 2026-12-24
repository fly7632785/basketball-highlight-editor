import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/tokens.dart';

/// 从完整路径提取文件名（兼容 POSIX 与 Windows 分隔符）。
String? missingVideoBaseName(String? path) {
  if (path == null) return null;
  final trimmed = path.trim();
  if (trimmed.isEmpty) return null;
  final parts = trimmed.split(RegExp(r'[/\\]'));
  for (var i = parts.length - 1; i >= 0; i--) {
    if (parts[i].isNotEmpty) return parts[i];
  }
  return null;
}

/// 首页点击原视频缺失项目时，在弹系统文件选择器前给出明确说明。
/// 返回 `true` 表示用户选择立即定位原视频，`false` 表示暂不定位、先打开项目。
Future<bool> showMissingVideoLocateDialog(
  BuildContext context, {
  String? fileName,
}) async {
  final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
  final c = AppColors.of(context);
  final theme = Theme.of(context);
  final trimmedName = fileName?.trim();
  final body = (trimmedName != null && trimmedName.isNotEmpty)
      ? (l10n?.missingVideoLocateBodyWithName(trimmedName) ??
            '找不到原视频「$trimmedName」（可能已被移动或重命名）。选择原来的视频文件可保留全部审核记录、篮筐位置与投篮人分组；也可以先打开项目查看已有内容。')
      : (l10n?.missingVideoLocateBody ??
            '原视频文件可能已被移动或重命名。选择原来的视频文件可保留全部审核记录、篮筐位置与投篮人分组；也可以先打开项目查看已有内容。');
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const Key('missing-video-locate-dialog'),
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CsRadius.md),
        side: BorderSide(color: c.borderStrong),
      ),
      title: Text(
        l10n?.missingVideoLocateTitle ?? '找不到原视频文件',
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: c.textPrimary,
        ),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Text(
          body,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: c.textSecondary,
            height: 1.5,
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('missing-video-locate-skip'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n?.missingVideoOpenWithoutRelink ?? '先打开项目'),
        ),
        FilledButton(
          key: const Key('missing-video-locate-confirm'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n?.missingVideoLocateAction ?? '选择原视频'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// 指纹校验发现所选文件与原视频内容不一致时，二次确认是否清空当前视频的已有分析与审核数据。
Future<bool> showRelinkDifferentVideoConfirmDialog(BuildContext context) async {
  final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
  final c = AppColors.of(context);
  final theme = Theme.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const Key('relink-different-video-dialog'),
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CsRadius.md),
        side: BorderSide(color: c.borderStrong),
      ),
      title: Text(
        l10n?.relinkDifferentVideoConfirmTitle ?? '所选视频与原视频不一致，确认替换并清空？',
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: c.textPrimary,
        ),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Text(
          l10n?.relinkDifferentVideoConfirmBody ??
              '所选文件不是该项目原来的视频。继续替换会清空当前视频的候选片段、审核结果、篮筐位置、投篮人归属与本场保存的参考照，且无法撤销。如需保留已有记录，请取消并重新选择原视频文件。',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: c.textSecondary,
            height: 1.5,
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('relink-different-video-cancel'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n?.cancel ?? '取消'),
        ),
        FilledButton(
          key: const Key('relink-different-video-confirm'),
          style: FilledButton.styleFrom(
            backgroundColor: c.error,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n?.relinkDifferentVideoConfirmAction ?? '替换并清空'),
        ),
      ],
    ),
  );
  return confirmed == true;
}
