import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:bhe_mobile/mobile_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/mobile_video_fixture.dart';

final _simplifiedOnlyInJa = RegExp(
  r'[这们个为会发经进还说没时现关开里长门问间动车见贝鸟飞马鱼风饭饮点选请设认该调导录删载输显确误败击换获启览检错链评赞赏简竖]',
);

void main() {
  late MobileVideoFixture fixture;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    fixture = MobileVideoFixture();
    await fixture.init();
  });

  tearDown(() => fixture.close());

  testWidgets('mobile language switch persists zh-Hant scriptCode and ja', (
    tester,
  ) async {
    tester.binding.platformDispatcher.localeTestValue = const Locale('en');
    addTearDown(tester.binding.platformDispatcher.clearLocaleTestValue);

    await tester.pumpWidget(BheMobileApp(appState: fixture.state));
    await tester.pumpAndSettle();

    // Open menu -> language dialog -> pick 繁體中文
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('繁體中文'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('bhe.locale'), 'zh-Hant');

    // Simulate restart by mounting a fresh BheMobileApp with a unique key.
    await tester.pumpWidget(
      BheMobileApp(key: const ValueKey('restart-hant'), appState: fixture.state),
    );
    await tester.pumpAndSettle();

    final hantLocale = Localizations.localeOf(
      tester.element(find.byType(Scaffold).first),
    );
    expect(hantLocale.languageCode, 'zh');
    expect(hantLocale.scriptCode, 'Hant');
    final hantTexts = tester
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '');
    for (final text in hantTexts) {
      expect(text, isNot(contains('竪屏')));
      expect(text, isNot(contains('\uFFFD')));
    }

    // Switch to 日本語 and simulate restart again.
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('語言'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('日本語'));
    await tester.pumpAndSettle();

    expect(prefs.getString('bhe.locale'), 'ja');

    await tester.pumpWidget(
      BheMobileApp(key: const ValueKey('restart-ja'), appState: fixture.state),
    );
    await tester.pumpAndSettle();

    final jaLocale = Localizations.localeOf(
      tester.element(find.byType(Scaffold).first),
    );
    expect(jaLocale.languageCode, 'ja');

    final jaTexts = tester
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '')
        .where((s) => s.isNotEmpty);
    for (final text in jaTexts) {
      expect(text, isNot(contains('\uFFFD')));
      if (text != '简体中文') {
        expect(
          _simplifiedOnlyInJa.hasMatch(text),
          isFalse,
          reason: 'Simplified Chinese leaked in ja mobile UI: "$text"',
        );
      }
    }
    expect(
      BheLocale.resolvePreference(prefs.getString('bhe.locale'), const Locale('en')),
      BheLocale.ja,
    );
  });
}
