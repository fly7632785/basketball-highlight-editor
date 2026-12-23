import 'package:bhe_filming_guide/bhe_filming_guide.dart';
import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget app(Widget child) => MaterialApp(
    localizationsDelegates: BheLocalizations.localizationsDelegates,
    supportedLocales: BheLocalizations.supportedLocales,
    locale: const Locale('zh'),
    home: Scaffold(body: child),
  );

  testWidgets('iOS mobile filming guide hides desktop box tab and notes desktop merge', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showMobileFilmingGuide(context, isIOS: true),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('怎么看/调橙框与白框'), findsNothing);
    expect(find.text('半场怎么架手机'), findsOneWidget);

    await tester.tap(find.text('全场 2 台手机怎么拍'));
    await tester.pumpAndSettle();
    expect(
      find.text('两边录完需在电脑端合入同一项目；左右篮筐位置不同，电脑端记得分别看一下各自的默认框。'),
      findsOneWidget,
    );

    await tester.tap(find.text('从开拍到导出 4 步走'));
    await tester.pumpAndSettle();
    expect(find.text('传到电脑或本机标记'), findsOneWidget);
    expect(find.text('选好视频，看看自动框'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Android mobile filming guide keeps box tab and notes desktop merge', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showMobileFilmingGuide(context, isIOS: false),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('怎么看/调橙框与白框'), findsOneWidget);

    await tester.tap(find.text('全场 2 台手机怎么拍'));
    await tester.pumpAndSettle();
    expect(
      find.text('两边录完需在电脑端合入同一项目；左右篮筐位置不同，电脑端记得分别看一下各自的默认框。'),
      findsOneWidget,
    );

    final stepsTab = find.text('从开拍到导出 4 步走');
    await tester.ensureVisible(stepsTab);
    await tester.pumpAndSettle();
    await tester.tap(stepsTab);
    await tester.pumpAndSettle();
    expect(find.text('选好视频，看看自动框'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
