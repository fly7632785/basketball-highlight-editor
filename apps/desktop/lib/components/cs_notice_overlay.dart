// lib/components/cs_notice_overlay.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../features/feedback/feedback_dialog.dart';
import '../providers/notice_provider.dart';
import '../router/app_router.dart';
import '../theme/tokens.dart';
import 'cs_notice.dart';

/// 顶栏 40 px 之下留 8 px；页面底部的审核、导出按钮不会被挡住。
const noticeTopOffset = 48.0;
const noticeMaxWidth = 440.0;

class CsNoticeOverlay extends ConsumerWidget {
  const CsNoticeOverlay({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notices = ref.watch(noticeProvider);
    final dialogs = ref.watch(dialogRouteObserverProvider).openDialogs;
    return Stack(
      children: [
        child,
        Positioned(
          top: noticeTopOffset,
          left: Spacing.md,
          right: Spacing.md,
          // 对话框开着时提示先藏起来（计时照常），关掉对话框再露出。
          child: ValueListenableBuilder<int>(
            valueListenable: dialogs,
            builder: (context, open, layer) => IgnorePointer(
              ignoring: open > 0,
              child: Opacity(opacity: open > 0 ? 0 : 1, child: layer),
            ),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: noticeMaxWidth),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: notices
                        .map(
                          (m) => Padding(
                            padding: const EdgeInsets.only(bottom: Spacing.sm),
                            child: CsNotice(
                              key: ValueKey(
                                '${m.severity.name}|${m.title}|${m.description}',
                              ),
                              message: _withFeedback(ref, m),
                              pushCount: ref
                                  .read(noticeProvider.notifier)
                                  .pushCount(m.id),
                              onDismiss: () => ref
                                  .read(noticeProvider.notifier)
                                  .dismiss(m.id),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 错误提示加一个「反馈这个问题」，带着错误内容打开反馈窗口。
NoticeMessage _withFeedback(WidgetRef ref, NoticeMessage m) {
  if (m.severity != NoticeSeverity.error || m.action != null) return m;
  return NoticeMessage(
    id: m.id,
    severity: m.severity,
    title: m.title,
    description: m.description,
    duration: m.duration,
    actionLabel: '反馈这个问题',
    action: () {
      final context = ref
          .read(appRouterProvider)
          .routerDelegate
          .navigatorKey
          .currentContext;
      if (context == null) return;
      ref.read(noticeProvider.notifier).dismiss(m.id);
      showFeedbackDialog(
        context,
        error: [m.title, m.description].whereType<String>().join('\n'),
      );
    },
  );
}
