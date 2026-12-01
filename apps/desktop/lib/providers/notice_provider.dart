import 'package:flutter/widgets.dart';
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

  final _pushCounts = <String, int>{};

  /// 同一 id 被推送的次数；提示条据此在原位重新计时。
  int pushCount(String id) => _pushCounts[id] ?? 0;

  /// 同一事件（同 id 或同内容）只保留一条：原位替换并重新计时，不再重弹。
  /// 提示条按内容取 key，同内容替换时界面上是同一条，不会重播入场动画。
  void push(NoticeMessage msg) {
    if (msg.severity == NoticeSeverity.error) {
      ref.read(recentErrorsProvider.notifier).add(msg);
    }
    _pushCounts[msg.id] = pushCount(msg.id) + 1;
    final index = state.indexWhere(
      (item) => item.id == msg.id || item.sameContent(msg),
    );
    if (index >= 0) {
      if (state[index].id != msg.id) _pushCounts.remove(state[index].id);
      state = [...state]..[index] = msg;
      return;
    }
    var next = [...state, msg];
    if (next.length > 4) next = next.sublist(next.length - 4);
    state = next;
  }

  void dismiss(String id) {
    _pushCounts.remove(id);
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

/// 记录根导航上开着的对话框数；有对话框时全局提示让位，不挡弹窗里的按钮。
class DialogRouteObserver extends NavigatorObserver {
  final openDialogs = ValueNotifier<int>(0);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is RawDialogRoute) openDialogs.value++;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is RawDialogRoute) openDialogs.value--;
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is RawDialogRoute) openDialogs.value--;
  }
}

final dialogRouteObserverProvider = Provider<DialogRouteObserver>((ref) {
  final observer = DialogRouteObserver();
  ref.onDispose(observer.openDialogs.dispose);
  return observer;
});
