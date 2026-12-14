import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// A quiet, bounded neutral highlight for desktop navigation and list actions.
class CsActionInk extends StatelessWidget {
  const CsActionInk({
    required this.onTap,
    required this.child,
    this.borderRadius = CsRadius.sm,
    this.hoverColor,
    super.key,
  });

  final VoidCallback? onTap;
  final Widget child;
  final double borderRadius;
  final Color? hoverColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? Colors.white : Colors.black;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(borderRadius),
      hoverColor: hoverColor ?? base.withValues(alpha: isDark ? 0.06 : 0.045),
      focusColor: base.withValues(alpha: isDark ? 0.09 : 0.07),
      highlightColor: base.withValues(alpha: isDark ? 0.10 : 0.08),
      splashFactory: NoSplash.splashFactory,
      child: child,
    );
  }
}
