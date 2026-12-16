part of '../../mobile_ui.dart';

const String mobileBuildChannel = String.fromEnvironment(
  'BHE_CHANNEL',
  defaultValue: 'open',
);
const bool isMobileStoreBuild = mobileBuildChannel == 'store';
const String mobileDesktopWebsiteUrl = 'https://bhe.jafir.top';
const String kDesktopTipDismissedPrefKey = 'bhe.mobile.desktop_tip_dismissed';

final ValueNotifier<int> _desktopTipDismissVersion = ValueNotifier<int>(0);

Future<void> showDesktopCompanionSheet(
  BuildContext context, {
  bool? storeBuild,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) =>
      _DesktopCompanionSheet(isStore: storeBuild ?? isMobileStoreBuild),
);

class _DesktopCompanionSheet extends StatelessWidget {
  const _DesktopCompanionSheet({required this.isStore});

  final bool isStore;

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final cardBg = dark ? BhePalette.surface : const Color(0xFFF6F7F9);
    final borderColor = dark ? BhePalette.border : const Color(0xFFDDE1E8);
    final iconBg = dark
        ? const Color(0xFF232833)
        : const Color(0xFFE9EDF4);
    final muted = theme.colorScheme.onSurfaceVariant;
    final benefits = <(IconData, String, String)>[
      (
        LucideIcons.keyboard,
        l10n.mobileDesktopBenefitReviewTitle,
        l10n.mobileDesktopBenefitReviewBody,
      ),
      (
        LucideIcons.users,
        l10n.mobileDesktopBenefitShootersTitle,
        l10n.mobileDesktopBenefitShootersBody,
      ),
      (
        LucideIcons.clapperboard,
        l10n.mobileDesktopBenefitExportTitle,
        l10n.mobileDesktopBenefitExportBody,
      ),
    ];
    return _SheetFrame(
      title: l10n.mobileDesktopSheetTitle,
      child: Column(
        key: const ValueKey('desktop-companion-sheet'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.mobileDesktopSheetSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          DecoratedBox(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor, width: 1.0),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < benefits.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 0.75,
                      color: borderColor.withValues(alpha: dark ? 0.7 : 0.9),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: iconBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            benefits[i].$1,
                            size: 16,
                            color: dark
                                ? const Color(0xFFE6E8EE)
                                : const Color(0xFF1F2430),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                benefits[i].$2,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                benefits[i].$3,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: muted,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (isStore)
            DecoratedBox(
              key: const ValueKey('desktop-companion-store-guide'),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor, width: 1.0),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.laptop, size: 17, color: muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.mobileDesktopStoreGuide,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            DecoratedBox(
              key: const ValueKey('desktop-companion-open-site'),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor, width: 1.0),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.mobileDesktopOfficialSiteLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: muted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            mobileDesktopWebsiteUrl,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      key: const ValueKey('desktop-companion-copy-url'),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        side: BorderSide(color: borderColor, width: 1.0),
                      ),
                      onPressed: () async {
                        await Clipboard.setData(
                          const ClipboardData(text: mobileDesktopWebsiteUrl),
                        );
                        if (context.mounted) {
                          showBheToast(context, l10n.mobileDesktopUrlCopied);
                        }
                      },
                      icon: const Icon(LucideIcons.copy, size: 14),
                      label: Text(l10n.mobileDesktopCopyUrl),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.bheText('知道了')),
          ),
        ],
      ),
    );
  }
}

class _ExportPortraitDesktopTip extends StatelessWidget {
  const _ExportPortraitDesktopTip({
    required this.isHdr,
    required this.hdrProbe,
  });

  final bool? isHdr;
  final Future<bool?>? hdrProbe;

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final surface = dark ? BhePalette.surface : const Color(0xFFF6F7F9);
    final border = dark ? BhePalette.border : const Color(0xFFDDE1E8);
    final muted = theme.colorScheme.onSurfaceVariant;
    return FutureBuilder<bool?>(
      future: hdrProbe,
      initialData: isHdr,
      builder: (context, snapshot) {
        final showHdr = snapshot.data == true;
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Material(
            key: const ValueKey('export-portrait-desktop-tip'),
            color: surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: border, width: 1.0),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  key: const ValueKey('export-portrait-desktop-tip-action'),
                  onTap: () => unawaited(showDesktopCompanionSheet(context)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.monitor, size: 16, color: muted),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            l10n.mobileExportPortraitDesktopTip,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface,
                              height: 1.35,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l10n.mobileDesktopLearnMore,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Icon(
                              LucideIcons.chevronRight,
                              size: 14,
                              color: theme.colorScheme.primary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (showHdr) ...[
                  Divider(
                    height: 1,
                    thickness: 0.75,
                    color: border.withValues(alpha: dark ? 0.7 : 0.9),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.info, size: 14, color: muted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            context.bheText('将转为普通色彩导出，颜色会比原视频略淡'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ProjectListDesktopTip extends StatefulWidget {
  const _ProjectListDesktopTip({this.padding = EdgeInsets.zero});

  final EdgeInsetsGeometry padding;

  @override
  State<_ProjectListDesktopTip> createState() => _ProjectListDesktopTipState();
}

class _ProjectListDesktopTipState extends State<_ProjectListDesktopTip> {
  bool? _dismissed;

  @override
  void initState() {
    super.initState();
    _desktopTipDismissVersion.addListener(_syncDismissed);
    unawaited(_syncDismissed());
  }

  @override
  void dispose() {
    _desktopTipDismissVersion.removeListener(_syncDismissed);
    super.dispose();
  }

  Future<void> _syncDismissed() async {
    final prefs = await SharedPreferences.getInstance();
    final dismissed = prefs.getBool(kDesktopTipDismissedPrefKey) ?? false;
    if (mounted && _dismissed != dismissed) {
      setState(() => _dismissed = dismissed);
    }
  }

  Future<void> _dismiss() async {
    setState(() => _dismissed = true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kDesktopTipDismissedPrefKey, true);
    _desktopTipDismissVersion.value++;
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed != false) return const SizedBox.shrink();
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final surface = dark ? BhePalette.surface : const Color(0xFFF6F7F9);
    final border = dark ? BhePalette.border : const Color(0xFFDDE1E8);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: widget.padding,
      child: Material(
        key: const ValueKey('project-list-desktop-tip'),
        color: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border, width: 1.0),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                key: const ValueKey('project-list-desktop-tip-action'),
                onTap: () => unawaited(showDesktopCompanionSheet(context)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                  child: Row(
                    children: [
                      Icon(LucideIcons.monitor, size: 15, color: muted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.mobileProjectListDesktopTip,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                            height: 1.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        l10n.mobileDesktopLearnMore,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('project-list-desktop-tip-close'),
              tooltip: context.bheText('关闭'),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              padding: EdgeInsets.zero,
              icon: Icon(LucideIcons.x, size: 15, color: muted),
              onPressed: () => unawaited(_dismiss()),
            ),
          ],
        ),
      ),
    );
  }
}
