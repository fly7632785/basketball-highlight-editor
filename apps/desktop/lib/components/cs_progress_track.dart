// lib/components/cs_progress_track.dart
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/tokens.dart';

/// 统一的进度条：圆头细条；不定进度在系统减少动态效果时只留静止底轨。
class CsProgressTrack extends StatelessWidget {
  const CsProgressTrack({
    this.value,
    this.indeterminate = false,
    this.height = 4,
    this.color,
    super.key,
  });
  final double? value;
  final bool indeterminate;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final unknown = indeterminate || value == null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(CsRadius.full),
      child: LinearProgressIndicator(
        value: unknown ? (reduceMotion ? 0 : null) : value!.clamp(0.0, 1.0),
        minHeight: height,
        backgroundColor: c.surface3,
        valueColor: AlwaysStoppedAnimation<Color>(color ?? c.orangeFill),
      ),
    );
  }
}
