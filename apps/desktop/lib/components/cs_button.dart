// lib/components/cs_button.dart
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'cs_spinner.dart';
import '../theme/tokens.dart';

enum CsButtonVariant { primary, secondary, ghost, danger }

enum CsButtonSize { sm, md, lg }

class CsButton extends StatelessWidget {
  const CsButton({
    required this.label,
    this.onPressed,
    this.variant = CsButtonVariant.primary,
    this.size = CsButtonSize.md,
    this.icon,
    this.isLoading = false,
    this.disabledForegroundColor,
    super.key,
  });

  final VoidCallback? onPressed;
  final CsButtonVariant variant;
  final CsButtonSize size;
  final IconData? icon;
  final Widget label;
  final bool isLoading;

  /// When supplied, paint disabled content in this color without further dimming.
  final Color? disabledForegroundColor;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final enabled = onPressed != null && !isLoading;
    final disabledFg = enabled ? null : disabledForegroundColor;
    final fg = disabledFg ?? _foreground(c);
    final bg = _background(c);
    final padding = _padding();
    final fontSize = size == CsButtonSize.sm ? 13.0 : 14.0;

    return _Raw(
      background: bg,
      contentOpacity: !enabled && disabledFg == null ? 0.5 : 1,
      enabled: enabled,
      onTap: onPressed,
      child: Padding(
        padding: padding,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading)
              CsSpinner(size: size == CsButtonSize.sm ? 14 : 16, color: fg)
            else if (icon != null)
              Icon(
                icon,
                size: size == CsButtonSize.sm ? 15 : 17,
                color: disabledFg,
              ),
            if (isLoading || icon != null) const SizedBox(width: Spacing.sm),
            DefaultTextStyle.merge(
              style: TextStyle(
                color: fg,
                fontSize: fontSize,
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              child: label,
            ),
          ],
        ),
      ),
    );
  }

  EdgeInsetsGeometry _padding() {
    final h = size == CsButtonSize.lg
        ? 20.0
        : size == CsButtonSize.sm
        ? 12.0
        : 16.0;
    final v = size == CsButtonSize.lg
        ? 11.0
        : size == CsButtonSize.sm
        ? 7.0
        : 9.0;
    return EdgeInsets.symmetric(horizontal: h, vertical: v);
  }

  Color _foreground(AppColors c) => switch (variant) {
    CsButtonVariant.primary => c.onOrange,
    CsButtonVariant.danger => Colors.white,
    CsButtonVariant.secondary => c.textPrimary,
    CsButtonVariant.ghost => c.textSecondary,
  };
  Color _background(AppColors c) => switch (variant) {
    CsButtonVariant.primary => c.orangeFill,
    CsButtonVariant.danger => c.error,
    CsButtonVariant.secondary => Colors.transparent,
    CsButtonVariant.ghost => Colors.transparent,
  };
}

class _Raw extends StatefulWidget {
  const _Raw({
    required this.child,
    required this.background,
    required this.contentOpacity,
    required this.enabled,
    required this.onTap,
  });
  final Widget child;
  final Color background;
  final double contentOpacity;
  final bool enabled;
  final VoidCallback? onTap;
  @override
  State<_Raw> createState() => _RawState();
}

class _RawState extends State<_Raw> {
  bool _hover = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  void didUpdateWidget(_Raw oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _pressed = false;
  }

  void _clearPressed() {
    if (!_pressed) return;
    setState(() => _pressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    Color bg = widget.background;
    Color border = Colors.transparent;
    if (widget.background == Colors.transparent) {
      // secondary / ghost
      border = widget.onTap == null ? c.border : c.borderStrong;
      if (_pressed && widget.enabled) {
        bg = c.surface3;
      } else if (_hover && widget.enabled) {
        bg = c.surface2;
      }
    } else if (_pressed && widget.enabled) {
      bg = Color.alphaBlend(Colors.black.withValues(alpha: .16), bg);
    } else if (_hover && widget.enabled) {
      bg = Color.alphaBlend(
        Colors.white.withValues(alpha: 0.10),
        widget.background,
      );
    }
    final disabled = !widget.enabled;
    return Semantics(
      button: true,
      enabled: widget.enabled,
      child: FocusableActionDetector(
        enabled: widget.enabled,
        mouseCursor: widget.enabled
            ? SystemMouseCursors.click
            : MouseCursor.defer,
        onShowFocusHighlight: (focused) => setState(() => _focused = focused),
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: MouseRegion(
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            onTapDown: widget.enabled
                ? (_) => setState(() => _pressed = true)
                : null,
            onTapUp: widget.enabled ? (_) => _clearPressed() : null,
            onTapCancel: widget.enabled ? _clearPressed : null,
            onTap: widget.enabled ? widget.onTap : null,
            child: AnimatedContainer(
              duration: _pressed || MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : DurationD.fast,
              decoration: BoxDecoration(
                color: disabled ? c.surface3 : bg,
                borderRadius: BorderRadius.circular(CsRadius.md),
                border: border == Colors.transparent
                    ? null
                    : Border.all(color: border),
              ),
              foregroundDecoration: _focusRing(c),
              child: Opacity(
                opacity: widget.contentOpacity,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }

  ShapeDecoration _focusRing(AppColors c) => ShapeDecoration(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CsRadius.md),
      side: BorderSide(
        color: c.orange.withValues(alpha: _focused ? 0.9 : 0.0),
        width: 2,
      ),
    ),
  );
}
