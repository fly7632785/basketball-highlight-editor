import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/tokens.dart';

const shooterActionRadius = BorderRadius.all(Radius.circular(CsRadius.sm));

/// Keep feedback on the whole button, including padding and image margins.
ButtonStyle shooterActionStyle(
  BuildContext context, {
  bool filled = false,
  EdgeInsetsGeometry? padding,
}) {
  final colors = AppColors.of(context);
  return ButtonStyle(
    padding: padding == null ? null : WidgetStatePropertyAll(padding),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    shape: const WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: shooterActionRadius),
    ),
    splashFactory: NoSplash.splashFactory,
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    backgroundBuilder: (_, states, child) {
      final pressed = states.contains(WidgetState.pressed);
      final hover = states.contains(WidgetState.hovered);
      final focused = states.contains(WidgetState.focused);
      final tint = filled ? colors.onOrange : colors.orange;
      final alpha = pressed
          ? .26
          : hover
          ? .12
          : 0.0;
      return AnimatedContainer(
        duration: pressed || MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 80),
        foregroundDecoration: BoxDecoration(
          color: tint.withValues(alpha: alpha),
          borderRadius: shooterActionRadius,
          border: Border.all(
            width: 2,
            color: focused ? tint : Colors.transparent,
          ),
        ),
        child: child,
      );
    },
  );
}
