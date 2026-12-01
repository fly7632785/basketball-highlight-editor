// test/providers/notice_provider_test.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:desktop/providers/notice_provider.dart';

void main() {
  recentErrorTests();
  test('push appends and dismiss removes', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(noticeProvider), isEmpty);
    final notifier = container.read(noticeProvider.notifier);
    notifier.push(
      const NoticeMessage(
        id: '1',
        severity: NoticeSeverity.success,
        title: 'ok',
      ),
    );
    expect(container.read(noticeProvider).length, 1);
    notifier.dismiss('1');
    expect(container.read(noticeProvider), isEmpty);
  });

  test('queue capped at 4', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(noticeProvider.notifier);
    for (var i = 0; i < 6; i++) {
      notifier.push(
        NoticeMessage(id: '$i', severity: NoticeSeverity.info, title: '$i'),
      );
    }
    expect(container.read(noticeProvider).length, 4);
  });

  test('same error replaces the existing notice instead of stacking', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(noticeProvider.notifier);

    notifier.push(
      const NoticeMessage(
        id: 'first',
        severity: NoticeSeverity.error,
        title: '检测区域无法保存',
        description: '请重新拖出一个有效矩形。',
      ),
    );
    notifier.push(
      const NoticeMessage(
        id: 'second',
        severity: NoticeSeverity.error,
        title: '检测区域无法保存',
        description: '请重新拖出一个有效矩形。',
      ),
    );

    expect(container.read(noticeProvider), hasLength(1));
    expect(container.read(noticeProvider).single.id, 'second');
  });
}

void recentErrorTests() {
  test('同内容替换保持原位置；报错进入最近报错，提示关掉后仍在', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(noticeProvider.notifier);
    notifier.push(
      const NoticeMessage(
        id: 'a',
        severity: NoticeSeverity.error,
        title: '保存失败',
      ),
    );
    notifier.push(
      const NoticeMessage(
        id: 'b',
        severity: NoticeSeverity.success,
        title: '已保存',
      ),
    );
    notifier.push(
      const NoticeMessage(
        id: 'c',
        severity: NoticeSeverity.error,
        title: '保存失败',
      ),
    );
    expect(container.read(noticeProvider).map((m) => m.id), ['c', 'b']);
    notifier.dismiss('c');
    final errors = container.read(recentErrorsProvider);
    expect(errors.map((m) => m.title), ['保存失败']);
    container.read(recentErrorsProvider.notifier).clear();
    expect(container.read(recentErrorsProvider), isEmpty);
  });
}
