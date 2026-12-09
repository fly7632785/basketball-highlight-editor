// lib/components/cs_bottom_nav.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:bhe_l10n/bhe_l10n.dart';

import '../theme/app_colors.dart';

/// 移动/窄窗底栏:`< md(900)` 时由 CsScaffold 渲染。
///
/// M3 `NavigationBar`,4 destination(项目/导入/审核/导出 + Lucide 图标)。
/// `onDestinationSelected` → `shell.goBranch(index)`。selected 图标与指示器
/// 用橙色;unselected 用 textSecondary。
class CsBottomNav extends StatelessWidget {
  const CsBottomNav({required this.shell, this.exportLocked = false, super.key});

  final StatefulNavigationShell shell;
  final bool exportLocked;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    return NavigationBar(
      selectedIndex: shell.currentIndex,
      onDestinationSelected: (i) => shell.goBranch(i),
      backgroundColor: c.surface,
      indicatorColor: c.orange.withValues(alpha: 0.16),
      destinations: <NavigationDestination>[
        NavigationDestination(
          icon: Icon(LucideIcons.home, color: c.textSecondary),
          selectedIcon: Icon(LucideIcons.home, color: c.orange),
          label: l10n?.navProject ?? '项目',
        ),
        NavigationDestination(
          icon: Icon(LucideIcons.upload, color: c.textSecondary),
          selectedIcon: Icon(LucideIcons.upload, color: c.orange),
          label: l10n?.navImport ?? '导入',
        ),
        NavigationDestination(
          icon: Icon(LucideIcons.folderCheck, color: c.textSecondary),
          selectedIcon: Icon(LucideIcons.folderCheck, color: c.orange),
          label: l10n?.navReview ?? '审核',
        ),
        NavigationDestination(
          icon: Icon(LucideIcons.download, color: c.textSecondary),
          selectedIcon: Icon(LucideIcons.download, color: c.orange),
          label: l10n?.navExport ?? '导出',
          enabled: !exportLocked,
        ),
      ],
    );
  }
}
