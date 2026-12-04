// test/components/cs_button_test.dart
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:desktop/components/cs_button.dart';
import 'package:desktop/theme/app_theme.dart';
import 'package:desktop/theme/app_colors.dart';

Widget _wrapped(Widget child) => MaterialApp(
  theme: appTheme(Brightness.dark),
  home: Center(child: child),
);

void main() {
  testWidgets('primary renders orange filled with label', (tester) async {
    await tester.pumpWidget(
      _wrapped(
        CsButton(
          variant: CsButtonVariant.primary,
          label: const Text('开始分析'),
          onPressed: () {},
        ),
      ),
    );
    final ac = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(CsButton),
        matching: find.byType(AnimatedContainer),
      ),
    );
    expect((ac.decoration as BoxDecoration).color, darkAppColors.orange);
    expect(find.text('开始分析'), findsOneWidget);
  });
  testWidgets(
    'pressing the padded edge gives feedback until release or cancel',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        _wrapped(
          CsButton(label: const Text('Review'), onPressed: () => calls++),
        ),
      );
      final button = find.byType(CsButton);
      final bounds = tester.getRect(button);
      final edge = bounds.centerLeft + const Offset(2, 0);
      final surface = find.descendant(
        of: button,
        matching: find.byType(AnimatedContainer),
      );
      Color? fill() =>
          (tester.widget<AnimatedContainer>(surface).decoration
                  as BoxDecoration)
              .color;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: edge);
      await tester.pumpAndSettle();
      final hovered = fill();
      await mouse.down(edge);
      await tester.pumpAndSettle();
      expect(fill(), isNot(hovered));
      expect(tester.getRect(button), bounds);
      expect(calls, 0);
      await mouse.cancel();
      await tester.pumpAndSettle();
      expect(fill(), hovered);
      expect(calls, 0);
      await mouse.down(edge);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(fill(), hovered);
      expect(calls, 1);
      await mouse.removePointer();
    },
  );
  testWidgets('disabled when onPressed null', (tester) async {
    await tester.pumpWidget(
      _wrapped(
        CsButton(
          variant: CsButtonVariant.primary,
          label: const Text('x'),
          onPressed: null,
        ),
      ),
    );
    final gd = tester.widget<GestureDetector>(
      find.descendant(
        of: find.byType(CsButton),
        matching: find.byType(GestureDetector),
      ),
    );
    expect(gd.onTap, isNull);
  });
  testWidgets('loading shows spinner instead of icon', (tester) async {
    await tester.pumpWidget(
      _wrapped(
        CsButton(
          variant: CsButtonVariant.primary,
          icon: LucideIcons.play,
          label: const Text('x'),
          onPressed: () {},
          isLoading: true,
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byIcon(LucideIcons.play), findsNothing);
  });

  testWidgets('can be focused and activated with keyboard', (tester) async {
    var presses = 0;
    await tester.pumpWidget(
      _wrapped(
        CsButton(
          variant: CsButtonVariant.primary,
          label: const Text('开始分析'),
          onPressed: () => presses++,
        ),
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(presses, 1);
  });
}
