part of 'shooter_controls.dart';

// The group sidebar of the workspace. Rows never move when they are selected:
// section order is fixed by the caller, and a row is one rounded bar that
// carries its drag grip, key cap, name and count, so a selection covers all
// of them at once.

/// Quiet heading of a section: small grey text that is clearly not clickable.
class _SidebarHead extends StatelessWidget {
  const _SidebarHead({
    required this.title,
    this.hint,
    this.trailing,
    this.accent = false,
    this.first = false,
  });

  final String title;
  final String? hint;
  final Widget? trailing;
  final bool accent;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      fontSize: 11,
      height: 1.3,
      fontWeight: accent ? FontWeight.w700 : FontWeight.w500,
      letterSpacing: .2,
      color: accent ? c.orange : c.textTertiary,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(8, first ? 2 : 8, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 6),
            trailing!,
          ] else if (hint != null) ...[
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                hint!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style?.copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0,
                  color: c.textTertiary.withValues(alpha: .8),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SidebarDivider extends StatelessWidget {
  const _SidebarDivider();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 6, 6, 2),
    child: Divider(
      height: 1,
      thickness: 1,
      color: AppColors.of(context).border,
    ),
  );
}

/// The compact "fold small groups" switch that sits in a section heading.
class _SidebarFoldSwitch extends StatelessWidget {
  const _SidebarFoldSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return InkWell(
      key: const Key('shooter-fold-small-groups'),
      borderRadius: BorderRadius.circular(4),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 14,
              child: Checkbox(
                value: value,
                onChanged: (v) => onChanged(v == true),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: BorderSide(color: c.textTertiary),
              ),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  color: c.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One clickable bar. The hover tint, the selected tint and border, the left
/// indicator and the hover-only grip all belong to the same rounded shape.
class _SidebarRow extends StatefulWidget {
  const _SidebarRow({
    super.key,
    required this.title,
    required this.count,
    required this.selected,
    required this.onTap,
    this.countTooltip,
    this.keyLabel,
    this.pending = false,
    this.muted = false,
    this.compact = false,
    this.showGrip = false,
    this.radio,
  });

  final String title;
  final int count;
  final String? countTooltip;
  final bool selected;
  final VoidCallback? onTap;

  /// Letter of the shortcut that sends clips here; null leaves a quiet dot.
  final String? keyLabel;
  final bool pending;
  final bool muted;
  final bool compact;

  /// Whether the row can be dragged to reorder (the grip appears on hover).
  final bool showGrip;

  /// null outside of "choose a target"; otherwise whether this row is chosen.
  final bool? radio;

  @override
  State<_SidebarRow> createState() => _SidebarRowState();
}

class _SidebarRowState extends State<_SidebarRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final selected = widget.selected;
    final enabled = widget.onTap != null;
    final emphasis = dark ? Color.lerp(c.orange, Colors.white, .55)! : c.orange;
    final background = selected
        ? c.orange.withValues(alpha: dark ? .14 : .10)
        : Colors.transparent;
    final border = selected
        ? c.orange.withValues(alpha: dark ? .55 : .5)
        : Colors.transparent;
    final nameColor = selected
        ? c.textPrimary
        : widget.muted || !enabled
        ? c.textSecondary
        : c.textPrimary;
    final keyBox = widget.pending
        ? Icon(
            Icons.person_search_outlined,
            size: 13,
            color: dark ? Color.lerp(c.orange, Colors.white, .2) : c.orange,
          )
        : Text(
            widget.keyLabel ?? '·',
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 11,
              height: 1,
              fontWeight: FontWeight.w600,
              color: selected
                  ? emphasis
                  : widget.keyLabel == null
                  ? c.textTertiary
                  : widget.muted
                  ? c.textSecondary
                  : c.textPrimary,
            ),
          );
    final keycap = Container(
      width: 21,
      height: 21,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: widget.pending
            ? c.orange.withValues(alpha: .14)
            : selected
            ? c.orange.withValues(alpha: .2)
            : widget.keyLabel == null
            ? Colors.transparent
            : c.surface3.withValues(alpha: widget.muted ? .5 : 1),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: widget.pending
              ? Colors.transparent
              : selected
              ? c.orange.withValues(alpha: .5)
              : widget.keyLabel == null
              ? Colors.transparent
              : c.borderStrong,
        ),
      ),
      child: keyBox,
    );
    final gripVisible = widget.showGrip && (_hover || selected);
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: selected
            ? c.orange.withValues(alpha: .22)
            : widget.muted
            ? Colors.transparent
            : c.textPrimary.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        '${widget.count}',
        style: theme.textTheme.labelSmall?.copyWith(
          fontSize: 11.5,
          height: 1.3,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: selected
              ? emphasis
              : widget.muted
              ? c.textTertiary
              : c.textSecondary,
        ),
      ),
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      child: Semantics(
        button: true,
        selected: widget.radio ?? selected,
        child: Material(
          color: background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            hoverColor: c.textPrimary.withValues(alpha: .06),
            splashColor: c.orange.withValues(alpha: .10),
            highlightColor: Colors.transparent,
            child: Stack(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: widget.compact ? 34 : 36,
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      widget.compact ? 5 : 8,
                      0,
                      widget.compact ? 6 : 10,
                      0,
                    ),
                    child: Row(
                      children: [
                        if (widget.radio != null) ...[
                          Icon(
                            widget.radio!
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            size: 16,
                            color: widget.radio! ? c.orange : c.textTertiary,
                          ),
                          const SizedBox(width: 6),
                        ] else if (widget.showGrip && !widget.compact) ...[
                          SizedBox(
                            width: 10,
                            child: AnimatedOpacity(
                              opacity: gripVisible ? .75 : 0,
                              duration: const Duration(milliseconds: 120),
                              child: Icon(
                                Icons.drag_indicator,
                                size: 14,
                                color: c.textTertiary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                        keycap,
                        SizedBox(width: widget.compact ? 5 : 8),
                        Expanded(
                          child: Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontSize: 13,
                              height: 1.3,
                              fontWeight: widget.muted && !selected
                                  ? FontWeight.w400
                                  : FontWeight.w500,
                              color: nameColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        widget.countTooltip == null
                            ? pill
                            : Tooltip(
                                message: widget.countTooltip!,
                                child: pill,
                              ),
                      ],
                    ),
                  ),
                ),
                if (selected)
                  Positioned(
                    left: 0,
                    top: 7,
                    bottom: 7,
                    width: 3,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: c.orange,
                        borderRadius: const BorderRadius.horizontal(
                          right: Radius.circular(3),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
