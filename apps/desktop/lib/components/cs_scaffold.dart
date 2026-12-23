// lib/components/cs_scaffold.dart
import '../features/review/review_shortcuts.dart';
import '../providers/onboarding_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:bhe_l10n/bhe_l10n.dart';

import '../core/app_log.dart';
import 'dart:async';

import '../features/update/update_dialog.dart';
import '../providers/update_provider.dart';
import '../providers/session_provider.dart';
import '../providers/notice_provider.dart';
import '../providers/project_state.dart';
import '../providers/locale_provider.dart';
import '../providers/sidebar_provider.dart';
import '../providers/theme_provider.dart';
import '../theme/app_colors.dart';
import '../theme/tokens.dart';
import '../features/about/about_dialog.dart';
import '../features/settings/work_directory_dialog.dart';
import '../features/feedback/feedback_dialog.dart';
import '../features/feedback/feedback_guide.dart';
import 'cs_bottom_nav.dart';
import 'cs_sidebar_shell.dart';

/// 自适应 shell:宽窗(≥ md)侧栏 + 内容;窄窗内容 + 底栏。
///
/// LayoutBuilder 切换两种布局。两种布局均在内容顶部保留 CsTopBar。侧栏状态会持久化，创建项目后默认收缩。
class CsScaffold extends ConsumerStatefulWidget {
  const CsScaffold({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<CsScaffold> createState() => _CsScaffoldState();
}

class _CsScaffoldState extends ConsumerState<CsScaffold> {
  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final exportLocked = ref.watch(projectProvider.select((s) => s.preparationActive));
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= Breakpoints.md;
        if (wide) {
          final sidebarExtended = ref.watch(sidebarExtendedProvider);
          return Scaffold(
            body: FeedbackGuideHost(
              child: Row(
                children: <Widget>[
                  CsSidebarShell(
                    shell: shell,
                    extended: sidebarExtended,
                    exportLocked: exportLocked,
                    onToggle: () =>
                        ref.read(sidebarExtendedProvider.notifier).toggle(),
                  ),
                  Expanded(
                    child: Column(
                      children: <Widget>[
                        CsTopBar(shell: shell),
                        Expanded(child: shell),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return Scaffold(
          body: FeedbackGuideHost(
            child: Column(
              children: <Widget>[
                CsTopBar(shell: shell, compact: true),
                Expanded(child: shell),
              ],
            ),
          ),
          bottomNavigationBar: CsBottomNav(shell: shell, exportLocked: exportLocked),
        );
      },
    );
  }
}

/// 顶部条：页名 + 关闭项目 + Engine 状态；右侧最近报错、本地处理与「更多」。
///
/// 语言、主题、引导、快捷键、反馈、检查更新和关于都收进「更多」三组菜单。
class CsTopBar extends ConsumerWidget {
  const CsTopBar({required this.shell, this.compact = false, super.key});

  final StatefulNavigationShell shell;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AppColors.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final title = switch (shell.currentIndex) {
      0 => l10n?.navProject ?? '项目',
      1 => l10n?.navImport ?? '导入',
      2 => l10n?.navReview ?? '审核',
      _ => l10n?.navExport ?? '导出',
    };
    final engineAsync = ref.watch(engineBootstrapProvider);

    return Container(
      height: 40,
      padding: const EdgeInsets.only(left: Spacing.md, right: Spacing.sm),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        children: <Widget>[
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (shell.currentIndex != 0)
            IconButton(
              tooltip: l10n?.closeProject ?? '关闭项目',
              visualDensity: VisualDensity.compact,
              icon: Icon(LucideIcons.folderX, size: 16, color: c.textSecondary),
              onPressed: () => _confirmCloseProject(context, ref, shell),
            ),
          const SizedBox(width: Spacing.sm),
          _EngineStatusChip(async: engineAsync),
          const Spacer(),
          const _RecentErrorsButton(),
          if (!compact) ...<Widget>[
            Icon(LucideIcons.shield, size: 12, color: c.textSecondary),
            const SizedBox(width: Spacing.xs),
            Text(
              l10n?.localProcessing ?? '本地处理',
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: c.textSecondary),
            ),
            const SizedBox(width: Spacing.sm),
          ],
          _MoreMenu(pageIndex: shell.currentIndex),
        ],
      ),
    );
  }
}

MenuStyle _menuStyle(AppColors c) => MenuStyle(
  backgroundColor: WidgetStatePropertyAll(c.surface2),
  surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
  elevation: const WidgetStatePropertyAll(6),
  shadowColor: WidgetStatePropertyAll(Colors.black.withValues(alpha: 0.24)),
  padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CsRadius.md),
      side: BorderSide(color: c.borderStrong),
    ),
  ),
);

ButtonStyle _menuItemStyle(AppColors c, {bool weak = false}) =>
    MenuItemButton.styleFrom(
      foregroundColor: weak ? c.textTertiary : c.textPrimary,
      iconColor: weak ? c.textTertiary : c.textSecondary,
      disabledForegroundColor: c.textTertiary,
      minimumSize: const Size(232, 34),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CsRadius.sm),
      ),
    );

class _MenuGroupLabel extends StatelessWidget {
  const _MenuGroupLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return ExcludeFocus(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
        child: Text(
          context.bheText(label),
          style: TextStyle(
            color: c.textTertiary,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _MoreMenu extends ConsumerStatefulWidget {
  const _MoreMenu({required this.pageIndex});

  final int pageIndex;

  @override
  ConsumerState<_MoreMenu> createState() => _MoreMenuState();
}

class _MoreMenuState extends ConsumerState<_MoreMenu> {
  // 打开后焦点停在「更多」上：↓ / Tab 进入菜单，Esc 逐级收起。
  final _controller = MenuController();
  final _buttonFocus = FocusNode(debugLabel: 'more-menu-button');
  final _firstItem = FocusNode(debugLabel: 'more-menu-first');

  @override
  void dispose() {
    _buttonFocus.dispose();
    _firstItem.dispose();
    super.dispose();
  }

  void _run(Future<void> Function() action) {
    unawaited(action());
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final themeMode = ref.watch(themeModeProvider);
    final updateStatus = ref.watch(updateProvider).status;
    final updateActive = switch (updateStatus) {
      UpdateStatus.downloading ||
      UpdateStatus.ready ||
      UpdateStatus.installing => true,
      _ => false,
    };
    final localePreference = ref.watch(appLocalePreferenceProvider);
    final currentLocale = Localizations.localeOf(context);
    final currentLocaleLabel = BheLocale.isSystemPreference(localePreference)
        ? context.bheText('跟随系统')
        : BheLocale.nativeLabel(currentLocale);
    final themeLabel = switch (themeMode) {
      ThemeMode.system => '跟随系统',
      ThemeMode.light => '浅色',
      ThemeMode.dark => '深色',
    };
    final guidePage = switch (widget.pageIndex) {
      1 => onboardingImportPage,
      2 => onboardingReviewPage,
      3 => onboardingExportPage,
      _ => null,
    };
    final item = _menuItemStyle(c);
    Widget value(String text) =>
        Text(text, style: TextStyle(color: c.textSecondary, fontSize: 12));
    Widget check(bool on) => Icon(
      LucideIcons.check,
      size: 15,
      color: on ? c.orange : Colors.transparent,
    );

    return _MenuKeyboard(
      controller: _controller,
      trigger: _buttonFocus,
      firstItem: _firstItem,
      child: MenuAnchor(
        controller: _controller,
        childFocusNode: _buttonFocus,
        onOpen: _buttonFocus.requestFocus,
        style: _menuStyle(c),
        alignmentOffset: const Offset(0, 6),
        menuChildren: [
          const _MenuGroupLabel('偏好设置'),
          SubmenuButton(
            focusNode: _firstItem,
            style: item,
            menuStyle: _menuStyle(c),
            leadingIcon: const Icon(LucideIcons.languages, size: 15),
            trailingIcon: value(currentLocaleLabel),
            menuChildren: [
              MenuItemButton(
                style: item,
                leadingIcon: check(
                  BheLocale.isSystemPreference(localePreference),
                ),
                onPressed: () =>
                    ref.read(appLocaleProvider.notifier).setSystem(),
                child: Text(context.bheText('跟随系统')),
              ),
              for (final (target, label) in const [
                (BheLocale.zh, '简体中文'),
                (BheLocale.zhHant, '繁體中文'),
                (BheLocale.en, 'English'),
                (BheLocale.ja, '日本語'),
              ])
                MenuItemButton(
                  style: item,
                  leadingIcon: check(
                    !BheLocale.isSystemPreference(localePreference) &&
                        localePreference == BheLocale.storageTag(target),
                  ),
                  onPressed: () =>
                      ref.read(appLocaleProvider.notifier).set(target),
                  child: Text(label),
                ),
            ],
            child: Text(context.bheText('语言')),
          ),
          SubmenuButton(
            style: item,
            menuStyle: _menuStyle(c),
            leadingIcon: Icon(
              themeMode == ThemeMode.dark
                  ? LucideIcons.moon
                  : themeMode == ThemeMode.light
                  ? LucideIcons.sun
                  : LucideIcons.monitor,
              size: 15,
            ),
            trailingIcon: value(context.bheText(themeLabel)),
            menuChildren: [
              for (final (mode, label) in const [
                (ThemeMode.system, '跟随系统'),
                (ThemeMode.light, '浅色'),
                (ThemeMode.dark, '深色'),
              ])
                MenuItemButton(
                  style: item,
                  leadingIcon: check(themeMode == mode),
                  onPressed: () =>
                      ref.read(themeModeProvider.notifier).set(mode),
                  child: Text(context.bheText(label)),
                ),
            ],
            child: Text(context.bheText('主题')),
          ),
          MenuItemButton(
            key: const Key('work-directory-settings'),
            style: item,
            leadingIcon: const Icon(LucideIcons.folder, size: 15),
            onPressed: () => _run(() => showWorkDirectoryDialog(context)),
            child: Text(l10n?.workDirectory ?? '工作目录'),
          ),
          const Divider(height: 9, indent: 12, endIndent: 12),
          const _MenuGroupLabel('帮助'),
          MenuItemButton(
            key: const Key('onboarding-help'),
            style: item,
            leadingIcon: const Icon(LucideIcons.helpCircle, size: 15),
            onPressed: guidePage == null
                ? null
                : () => ref.read(onboardingProvider.notifier).replay(guidePage),
            child: guidePage == null
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.bheText('重播本页引导')),
                      Text(
                        context.bheText('在导入、审核或导出页可用'),
                        style: TextStyle(
                          color: c.textTertiary,
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  )
                : Text(context.bheText('重播本页引导')),
          ),
          MenuItemButton(
            style: item,
            leadingIcon: const Icon(LucideIcons.keyboard, size: 15),
            onPressed: () => _run(() async {
              appLog('info', 'settings', '打开快捷键一览');
              await showReviewShortcutsDialog(context);
            }),
            child: Text(context.bheText('快捷键一览')),
          ),
          MenuItemButton(
            style: _menuItemStyle(c, weak: true),
            leadingIcon: const Icon(LucideIcons.rotateCcw, size: 15),
            onPressed: () => _run(() async {
              appLog('info', 'settings', '重置新手引导');
              await ref.read(onboardingProvider.notifier).reset();
              ref
                  .read(noticeProvider.notifier)
                  .push(
                    const NoticeMessage(
                      id: 'onboarding-reset',
                      severity: NoticeSeverity.success,
                      title: '已重置，下次进入审核页和导出页会再次显示新手引导',
                    ),
                  );
            }),
            child: Text(context.bheText('重置新手引导')),
          ),
          const Divider(height: 9, indent: 12, endIndent: 12),
          const _MenuGroupLabel('反馈与版本'),
          MenuItemButton(
            style: item,
            leadingIcon: const Icon(LucideIcons.messageCircle, size: 15),
            onPressed: () => _run(() async {
              appLog('info', 'feedback', '打开反馈');
              await showFeedbackDialog(context);
            }),
            child: Text(l10n?.feedback ?? '反馈'),
          ),
          MenuItemButton(
            style: item,
            leadingIcon: const Icon(LucideIcons.circleArrowUp, size: 15),
            onPressed: () => _run(() => showUpdateDialog(context)),
            child: Text(context.bheText(updateActive ? '查看更新状态' : '检查更新')),
          ),
          MenuItemButton(
            style: item,
            leadingIcon: const Icon(LucideIcons.info, size: 15),
            onPressed: () => _run(() async {
              appLog('info', 'settings', '打开关于');
              await showCourtsideAboutDialog(context);
            }),
            child: Text(l10n?.about ?? '关于 BHE'),
          ),
        ],
        // 按钮上的 ↓ 会先被 MenuAnchor 自己处理，所以触发按钮外再套一层。
        builder: (context, controller, _) => _MenuKeyboard(
          controller: controller,
          trigger: _buttonFocus,
          firstItem: _firstItem,
          child: Tooltip(
            message: l10n?.more ?? '更多',
            child: TextButton.icon(
              key: feedbackMenuKey,
              focusNode: _buttonFocus,
              onPressed: () =>
                  controller.isOpen ? controller.close() : controller.open(),
              style: TextButton.styleFrom(
                foregroundColor: controller.isOpen ? c.orange : c.textSecondary,
                minimumSize: const Size(0, 30),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(CsRadius.sm),
                  side: BorderSide(
                    color: controller.isOpen ? c.orange : c.borderStrong,
                  ),
                ),
              ),
              icon: const Icon(LucideIcons.moreHorizontal, size: 16),
              label: Text(l10n?.more ?? '更多'),
            ),
          ),
        ),
      ),
    );
  }
}

/// 报错短提示消失后的持久入口：列出最近的报错，可带着错误内容去反馈。
class _RecentErrorsButton extends ConsumerStatefulWidget {
  const _RecentErrorsButton();

  @override
  ConsumerState<_RecentErrorsButton> createState() =>
      _RecentErrorsButtonState();
}

class _RecentErrorsButtonState extends ConsumerState<_RecentErrorsButton> {
  final _controller = MenuController();
  final _buttonFocus = FocusNode(debugLabel: 'recent-errors-button');
  final _firstItem = FocusNode(debugLabel: 'recent-errors-first');

  @override
  void dispose() {
    _buttonFocus.dispose();
    _firstItem.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final errors = ref.watch(recentErrorsProvider);
    if (errors.isEmpty) return const SizedBox.shrink();
    final c = AppColors.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final item = _menuItemStyle(c);
    return Padding(
      padding: const EdgeInsets.only(right: Spacing.sm),
      child: _MenuKeyboard(
        controller: _controller,
        trigger: _buttonFocus,
        firstItem: _firstItem,
        child: MenuAnchor(
          controller: _controller,
          childFocusNode: _buttonFocus,
          onOpen: _buttonFocus.requestFocus,
          style: _menuStyle(c),
          alignmentOffset: const Offset(0, 6),
          menuChildren: [
            const _MenuGroupLabel('最近的报错'),
            for (final (i, error) in errors.indexed)
              MenuItemButton(
                focusNode: i == 0 ? _firstItem : null,
                style: item.copyWith(
                  minimumSize: const WidgetStatePropertyAll(Size(280, 40)),
                ),
                leadingIcon: Icon(
                  LucideIcons.circleX,
                  size: 15,
                  color: c.error,
                ),
                onPressed: () => showFeedbackDialog(
                  context,
                  error: [
                    error.title,
                    error.description,
                  ].whereType<String>().join('\n'),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: Text(
                    [
                      l10n?.text(error.title) ?? error.title,
                      if (error.description != null)
                        l10n?.text(error.description!) ?? error.description!,
                    ].join('\n'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w400),
                  ),
                ),
              ),
            const Divider(height: 9, indent: 12, endIndent: 12),
            MenuItemButton(
              style: item,
              leadingIcon: const Icon(LucideIcons.trash2, size: 15),
              onPressed: () => ref.read(recentErrorsProvider.notifier).clear(),
              child: Text(context.bheText('清除')),
            ),
          ],
          builder: (context, controller, _) => _MenuKeyboard(
            controller: controller,
            trigger: _buttonFocus,
            firstItem: _firstItem,
            child: Tooltip(
              message: context.bheText('最近的报错'),
              child: TextButton.icon(
                key: const Key('recent-errors'),
                focusNode: _buttonFocus,
                onPressed: () =>
                    controller.isOpen ? controller.close() : controller.open(),
                style: TextButton.styleFrom(
                  foregroundColor: c.error,
                  backgroundColor: c.error.withValues(alpha: 0.10),
                  minimumSize: const Size(0, 26),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(CsRadius.full),
                  ),
                ),
                icon: const Icon(LucideIcons.circleAlert, size: 14),
                label: Text('${errors.length}'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 键盘在菜单里：焦点在触发按钮上按 ↓ / Tab 进入第一项；菜单内 Tab / Shift+Tab
/// 在菜单项间循环。默认的方向键和 Tab 会把焦点送到菜单背后的页面。
class _MenuKeyboard extends StatelessWidget {
  const _MenuKeyboard({
    required this.controller,
    required this.trigger,
    required this.firstItem,
    required this.child,
  });

  final MenuController controller;
  final FocusNode trigger;
  final FocusNode firstItem;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, event) {
        if (event is KeyUpEvent || !controller.isOpen) {
          return KeyEventResult.ignored;
        }
        final key = event.logicalKey;
        if (trigger.hasPrimaryFocus) {
          if (key == LogicalKeyboardKey.arrowDown ||
              key == LogicalKeyboardKey.tab) {
            firstItem.requestFocus();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        }
        if (key != LogicalKeyboardKey.tab) return KeyEventResult.ignored;
        FocusManager.instance.primaryFocus?.focusInDirection(
          HardwareKeyboard.instance.isShiftPressed
              ? TraversalDirection.up
              : TraversalDirection.down,
        );
        return KeyEventResult.handled;
      },
      child: child,
    );
  }
}

Future<void> _confirmCloseProject(
  BuildContext context,
  WidgetRef ref,
  StatefulNavigationShell shell,
) async {
  final state = ref.read(projectProvider);
  final session = ref.read(projectSessionProvider);
  final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
  if (session.projectRoot == null && state.video == null) {
    shell.goBranch(0);
    return;
  }

  final analyzing = state.analysisRunning || state.preparationActive;
  final exporting = state.exportRunning;
  final busy = analyzing || exporting;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(
        busy
            ? (l10n?.taskInProgress ?? '任务仍在进行')
            : (l10n?.confirmCloseProject ?? '关闭当前项目？'),
      ),
      content: Text(
        busy
            ? (l10n?.closeProjectBusyDescription ??
                  '关闭前会先取消当前任务，项目和原视频都不会删。')
            : (l10n?.closeProjectDescription ?? '项目和原视频都会保留，下次可从列表重新打开。'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(l10n?.returnAction ?? '返回'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(
            busy
                ? (l10n?.cancelTaskAndClose ?? '取消任务并关闭')
                : (l10n?.closeProject ?? '关闭项目'),
          ),
        ),
      ],
    ),
  );
  appLog(
    'info',
    'project',
    '关闭项目 用户选择=${confirmed == true ? '关闭' : '返回'} 分析中=$analyzing 导出中=$exporting 忙=$busy',
  );
  if (confirmed != true || !context.mounted) return;
  final closed = busy
      ? await ref.read(projectProvider.notifier).cancelTasksAndCloseProject()
      : await ref.read(projectProvider.notifier).closeProjectSafely();
  if (closed && context.mounted) shell.goBranch(0);
}

class _EngineStatusChip extends StatelessWidget {
  const _EngineStatusChip({required this.async});

  final AsyncValue<bool> async;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final (label, color, icon) = async.when(
      data: (v) => v
          ? (l10n?.engineReady ?? '分析就绪', c.goal, LucideIcons.circleCheck)
          : (
              l10n?.engineNotStarted ?? '分析未启动',
              c.excluded,
              LucideIcons.ban,
            ),
      loading: () => (
        l10n?.waitingEngine ?? '正在启动',
        c.pending,
        LucideIcons.hourglass,
      ),
      error: (_, _) =>
          (l10n?.engineError ?? '分析异常', c.error, LucideIcons.circleAlert),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.sm, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(CsRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
