// lib/components/cs_spinner.dart
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../theme/app_colors.dart';

/// 统一的不定进度圈；系统减少动态效果时换成静止图标。
class CsSpinner extends StatelessWidget {
  const CsSpinner({this.size = 16, this.color, super.key});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AppColors.of(context).orange;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return Icon(LucideIcons.loader, size: size, color: color);
    }
    return SizedBox.square(
      dimension: size,
      child: CircularProgressIndicator(
        strokeWidth: size >= 24 ? 2.5 : 2,
        strokeCap: StrokeCap.round,
        color: color,
      ),
    );
  }
}
