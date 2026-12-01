// lib/components/cs_banner.dart
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../providers/notice_provider.dart';
import '../theme/app_colors.dart';
import '../theme/tokens.dart';

/// 页内状态横幅：贴着受影响的内容，持续到条件解除；语气色与全局提示一致。
class CsBanner extends StatelessWidget {
  const CsBanner({
    required this.tone,
    required this.text,
    this.icon,
    this.action,
    super.key,
  });

  final NoticeSeverity tone;
  final String text;
  final IconData? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final (color, defaultIcon) = switch (tone) {
      NoticeSeverity.success => (c.success, LucideIcons.circleCheck),
      NoticeSeverity.error => (c.error, LucideIcons.circleAlert),
      NoticeSeverity.warning => (c.warning, LucideIcons.triangleAlert),
      NoticeSeverity.info => (c.orange, LucideIcons.info),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.sm + 4,
        vertical: Spacing.xs,
      ),
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withValues(alpha: 0.08), c.surface),
        borderRadius: BorderRadius.circular(CsRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(icon ?? defaultIcon, size: 16, color: color),
          const SizedBox(width: Spacing.sm),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: c.textPrimary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
          ),
          if (action != null) ...[const SizedBox(width: Spacing.sm), action!],
        ],
      ),
    );
  }
}
