import 'package:flutter_riverpod/flutter_riverpod.dart';

enum NoticeSeverity { success, error, warning, info }

class NoticeMessage {
  final String id;
  final NoticeSeverity severity;
  final String title;
  final String? description;
  final void Function()? action;
  final String? actionLabel;
  final Duration duration;
  const NoticeMessage({
    required this.id,
    required this.severity,
    required this.title,
    this.description,
    this.action,
    this.actionLabel,
    this.duration = const Duration(seconds: 4),
  });

  /// 成功 4 秒；带操作至少 8 秒；报错至少 10 秒。
  Duration get effectiveDuration {
    var d = duration;
    if (action != null && d < const Duration(seconds: 8)) {
      d = const Duration(seconds: 8);
    }
    if (severity == NoticeSeverity.error && d < const Duration(seconds: 10)) {
      d = const Duration(seconds: 10);
    }
    return d;
  }

  bool sameContent(NoticeMessage other) =>
      severity == other.severity &&
      title == other.title &&
      description == other.description;
}

class NoticeNotifier extends Notifier<List<NoticeMessage>> {
  @override
  List<NoticeMessage> build() => const [];

  /// 同一事件（同 id 或同内容）只保留一条：原位替换并重新计时，不再重弹。
  /// 提示条按内容取 key，同内容替换时界面上是同一条，不会重播入场动画。
  void push(NoticeMessage msg) {
    if (msg.severity == NoticeSeverity.error) {
      ref.read(recentErrorsProvider.notifier).add(msg);
    }
    final index = state.indexWhere(
      (item) => item.id == msg.id || item.sameContent(msg),
    );
    if (index >= 0) {
      state = [...state]..[index] = msg;
      return;
    }
    var next = [...state, msg];
    if (next.length > 4) next = next.sublist(next.length - 4);
    state = next;
  }

  void dismiss(String id) {
    state = state.where((m) => m.id != id).toList();
  }
}

final noticeProvider = NotifierProvider<NoticeNotifier, List<NoticeMessage>>(
  NoticeNotifier.new,
);

/// 报错提示消失后仍能在顶栏找回，直到用户清除。
class RecentErrorsNotifier extends Notifier<List<NoticeMessage>> {
  @override
  List<NoticeMessage> build() => const [];

  void add(NoticeMessage msg) {
    final next = [msg, ...state.where((m) => !m.sameContent(msg))];
    state = next.length > 5 ? next.sublist(0, 5) : next;
  }

  void clear() => state = const [];
}

final recentErrorsProvider =
    NotifierProvider<RecentErrorsNotifier, List<NoticeMessage>>(
      RecentErrorsNotifier.new,
    );
