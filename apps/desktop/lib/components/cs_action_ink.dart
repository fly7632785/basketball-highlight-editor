import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/tokens.dart';

/// A quiet, bounded highlight for desktop navigation and list actions.
class CsActionInk extends StatelessWidget {
  const CsActionInk({required this.onTap, required this.child, super.key});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tint = AppColors.of(context).orange;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CsRadius.sm),
      hoverColor: tint.withValues(alpha: .09),
      focusColor: tint.withValues(alpha: .20),
      highlightColor: tint.withValues(alpha: .18),
      splashFactory: NoSplash.splashFactory,
      child: child,
    );
  }
}
