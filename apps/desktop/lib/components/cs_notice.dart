// lib/components/cs_notice.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:bhe_l10n/bhe_l10n.dart';
import '../providers/notice_provider.dart';
import '../theme/app_colors.dart';
import '../theme/tokens.dart';

/// 全局短提示：最多三行，超出可就地展开（可选中复制）；悬停、聚焦、展开或
/// 应用在后台时暂停计时；不抢焦点；系统减少动态效果时不做入场动画。
class CsNotice extends StatefulWidget {
  const CsNotice({
    required this.message,
    required this.onDismiss,
    this.pushCount = 0,
    super.key,
  });
  final NoticeMessage message;
  final VoidCallback onDismiss;

  /// 同一提示再次推送时递增，用来原位重新计时。
  final int pushCount;

  static const maxLines = 3;

  @override
  State<CsNotice> createState() => _CsNoticeState();
}

class _CsNoticeState extends State<CsNotice>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;
  bool _hovered = false;
  bool _focused = false;
  bool _expanded = false;
  bool _background = false;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _background = lifecycle != null && lifecycle != AppLifecycleState.resumed;
    _anim = AnimationController(vsync: this, duration: DurationD.fast);
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        _background = state != AppLifecycleState.resumed;
        _syncTimer();
      },
    );
    _syncTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_anim.status == AnimationStatus.dismissed) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _anim.value = 1;
      } else {
        _anim.forward();
      }
    }
  }

  @override
  void didUpdateWidget(CsNotice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message.id != widget.message.id ||
        oldWidget.pushCount != widget.pushCount) {
      _timer?.cancel();
      _timer = null;
      _syncTimer();
    }
  }

  void _syncTimer() {
    final paused = _hovered || _focused || _expanded || _background;
    if (paused) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer(widget.message.effectiveDuration, widget.onDismiss);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final l10n = Localizations.of<BheLocalizations>(context, BheLocalizations);
    final message = widget.message;
    final (color, icon) = switch (message.severity) {
      NoticeSeverity.success => (c.success, LucideIcons.circleCheck),
      NoticeSeverity.error => (c.error, LucideIcons.circleX),
      NoticeSeverity.warning => (c.warning, LucideIcons.triangleAlert),
      NoticeSeverity.info => (c.orange, LucideIcons.info),
    };
    final titleStyle = TextStyle(
      color: c.textPrimary,
      fontSize: 13,
      fontWeight: FontWeight.w500,
      height: 1.4,
    );
    final descriptionStyle = TextStyle(
      color: c.textSecondary,
      fontSize: 12,
      height: 1.4,
    );
    final title = l10n?.text(message.title) ?? message.title;
    final description = message.description == null
        ? null
        : l10n?.text(message.description!) ?? message.description!;
    final span = TextSpan(
      children: [
        TextSpan(text: title, style: titleStyle),
        if (description != null) ...[
          const TextSpan(text: '\n'),
          TextSpan(text: description, style: descriptionStyle),
        ],
      ],
    );
    final actionLabel = message.action != null && message.actionLabel != null
        ? l10n?.text(message.actionLabel!) ?? message.actionLabel!
        : null;

    final content = LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: span,
          maxLines: CsNotice.maxLines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final overflow = painter.didExceedMaxLines;
        painter.dispose();
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_expanded)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: SingleChildScrollView(child: Text.rich(span)),
              )
            else
              Text.rich(
                span,
                maxLines: CsNotice.maxLines,
                overflow: TextOverflow.ellipsis,
              ),
            if (overflow || _expanded)
              Wrap(
                spacing: Spacing.md,
                children: [
                  _NoticeLink(
                    label: context.bheText(_expanded ? '收起' : '展开'),
                    color: c.textSecondary,
                    onTap: () {
                      setState(() => _expanded = !_expanded);
                      _syncTimer();
                    },
                  ),
                  if (_expanded)
                    _NoticeLink(
                      label: context.bheText(_copied ? '已复制' : '复制'),
                      color: c.textSecondary,
                      onTap: () async {
                        await Clipboard.setData(
                          ClipboardData(text: [title, ?description].join('\n')),
                        );
                        if (mounted) setState(() => _copied = true);
                      },
                    ),
                ],
              ),
          ],
        );
      },
    );

    final card = Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(CsRadius.md),
        border: Border.all(color: c.borderStrong),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: Spacing.sm),
          Flexible(child: content),
          if (actionLabel != null) ...[
            const SizedBox(width: Spacing.sm),
            _NoticeLink(
              label: actionLabel,
              color: c.orange,
              strong: true,
              onTap: message.action!,
            ),
          ],
          const SizedBox(width: 2),
          // 提示层在 Navigator 的 Overlay 之外，不能用 Tooltip / 可选中文本。
          Semantics(
            button: true,
            label: l10n?.dismissHint ?? '关闭提示',
            child: IconButton(
              icon: Icon(LucideIcons.x, size: 14, color: c.textTertiary),
              onPressed: widget.onDismiss,
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
            ),
          ),
        ],
      ),
    );

    return Semantics(
      liveRegion: true,
      container: true,
      child: MouseRegion(
        onEnter: (_) {
          _hovered = true;
          _syncTimer();
        },
        onExit: (_) {
          _hovered = false;
          _syncTimer();
        },
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (focused) {
            _focused = focused;
            _syncTimer();
          },
          child: FadeTransition(
            opacity: _anim,
            child: SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(0, -0.12),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic),
                  ),
              child: Material(color: Colors.transparent, child: card),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoticeLink extends StatelessWidget {
  const _NoticeLink({
    required this.label,
    required this.color,
    required this.onTap,
    this.strong = false,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: color,
        minimumSize: const Size(0, 22),
        padding: EdgeInsets.symmetric(horizontal: strong ? 8 : 0, vertical: 2),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        textStyle: TextStyle(
          fontSize: 12,
          fontWeight: strong ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
      child: Text(label),
    );
  }
}
