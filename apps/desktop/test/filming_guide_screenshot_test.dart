import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/features/import_video/hoop_example.dart';
import 'package:desktop/theme/app_theme.dart';
import 'package:bhe_filming_guide/bhe_filming_guide.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _out = Platform.environment['BHE_GUIDE_SCREENSHOT_DIR'];
const _guideAssets = [
  'good',
  'too_big',
  'too_small',
  'net_good',
  'net_too_big',
  'net_too_small',
  'guide-halfcourt-good',
  'guide-halfcourt-bad',
  'guide-halfcourt-45',
  'guide-fullcourt-dual',
  'guide-ball-light',
];

Future<void> _loadCaptureFonts() async {
  final candidates = [
    '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
    '/Library/Fonts/Arial Unicode.ttf',
  ];
  ByteData? cjk;
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      cjk = ByteData.sublistView(await file.readAsBytes());
      break;
    }
  }
  expect(cjk, isNotNull, reason: 'macOS CJK screenshot font required');
  for (final family in ['Inter', 'Roboto', 'Ahem', '.SF Pro Text']) {
    await (FontLoader(family)..addFont(Future.value(cjk))).load();
  }
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.whereType<Map<String, dynamic>>()) {
    final family = entry['family']?.toString();
    if (family == null) continue;
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()) {
      final asset = font['asset']?.toString();
      if (asset != null) loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
  final lucide = FontLoader('packages/lucide_icons_flutter/Lucide')
    ..addFont(
      rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'),
    );
  await lucide.load();
  final material = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await material.load();
}

void _expectNoChinese(WidgetTester tester) {
  final chinese = RegExp(r'[\u3400-\u9fff]');
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    final data = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    expect(
      chinese.hasMatch(data),
      isFalse,
      reason: 'English UI contains Chinese: $data',
    );
  }
}

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pump();
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('filming-guide-shot-root')),
  );
  final out = _out;
  if (out == null || out.isEmpty) return;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(out);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    await File('$out/$name.png').writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> _writeCapture(Future<void> Function(String out) write) async {
  final out = _out;
  if (out == null || out.isEmpty) return;
  await write(out);
}

Future<void> _precache(WidgetTester tester, BuildContext context) async {
  await tester.runAsync(() async {
    for (final name in _guideAssets) {
      await precacheImage(
        AssetImage('packages/bhe_filming_guide/assets/$name.jpg'),
        context,
      );
    }
    for (final example in HoopExample.values) {
      await precacheImage(
        AssetImage(example.asset, package: HoopExample.package),
        context,
      );
    }
  });
  await tester.pump();
}

Future<void> _pump(
  WidgetTester tester,
  Locale locale,
  Brightness brightness,
) async {
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: locale,
      localizationsDelegates: BheLocalizations.localizationsDelegates,
      supportedLocales: BheLocalizations.supportedLocales,
      theme: appTheme(brightness),
      home: const Scaffold(
        body: Center(
          child: SizedBox(width: 1120, height: 720, child: _OpenGuide()),
        ),
      ),
    ),
  );
  await tester.pump();
}

class _OpenGuide extends StatelessWidget {
  const _OpenGuide();
  @override
  Widget build(BuildContext context) => Builder(
    builder: (context) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        showDesktopFilmingGuide(context);
      });
      return const SizedBox.expand();
    },
  );
}

void main() {
  setUpAll(_loadCaptureFonts);

  for (final locale in const [Locale('zh'), Locale('en')]) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      testWidgets('guide ${locale.languageCode} ${brightness.name}', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await _pump(tester, locale, brightness);
        await tester.pump(const Duration(milliseconds: 300));
        final shellContext = tester.element(
          find.byKey(const Key('filming-guide-shot-root')),
        );
        await _precache(tester, shellContext);
        final suffix = '${locale.languageCode}-${brightness.name}';
        if (locale.languageCode == 'en') _expectNoChinese(tester);
        await _capture(tester, 'desktop-$suffix-guide-1-box');
        final zhTabs = ['半场怎么架手机', '全场 2 台手机怎么拍', '用啥球、光线与清晰度', '从开拍到导出 4 步走'];
        final enTabs = [
          'Half-court setup',
          'Full court with 2 phones',
          'Ball, light & video quality',
          'From filming to export: 4 steps',
        ];
        for (var i = 0; i < zhTabs.length; i++) {
          final tab = find.text(
            locale.languageCode == 'en' ? enTabs[i] : zhTabs[i],
          );
          await tester.ensureVisible(tab);
          await tester.tap(tab, warnIfMissed: false);
          await tester.pumpAndSettle();
          if (locale.languageCode == 'en') _expectNoChinese(tester);
          await _capture(tester, 'desktop-$suffix-guide-${i + 2}');
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('hoop dialog ${locale.languageCode} ${brightness.name}', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        late BuildContext context;
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: locale,
            localizationsDelegates: BheLocalizations.localizationsDelegates,
            supportedLocales: BheLocalizations.supportedLocales,
            theme: appTheme(brightness),
            home: Builder(
              builder: (c) {
                context = c;
                return const Scaffold();
              },
            ),
          ),
        );
        showHoopExampleDialog(context);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final dialog = tester.element(
          find.byKey(const Key('hoop-example-dialog')),
        );
        await _precache(tester, dialog);
        if (locale.languageCode == 'en') _expectNoChinese(tester);
        // The dialog route wraps its content in a repaint boundary; capture the
        // outermost one to include the whole dialog.
        final finder = find.byType(RepaintBoundary).last;
        expect(finder, findsWidgets);
        await _writeCapture((out) async {
          await tester.runAsync(() async {
            final rb = tester.renderObject<RenderRepaintBoundary>(finder);
            final image = await rb.toImage(pixelRatio: 1);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            Directory(out).createSync(recursive: true);
            await File(
              '$out/desktop-${locale.languageCode}-${brightness.name}-hoop.png',
            ).writeAsBytes(data!.buffer.asUint8List());
            image.dispose();
          });
        });
        expect(tester.takeException(), isNull);
      });
    }
  }
  for (final locale in const [Locale('zh'), Locale('en')]) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      testWidgets('mobile guide ${locale.languageCode} ${brightness.name}', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          RepaintBoundary(
            key: const Key('mobile-guide-entry-shot-root'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: locale,
              localizationsDelegates: BheLocalizations.localizationsDelegates,
              supportedLocales: BheLocalizations.supportedLocales,
              theme: appTheme(brightness),
              home: Builder(
                builder: (c) {
                  return Scaffold(
                    appBar: AppBar(
                      title: Text(c.bheText('项目列表')),
                      actions: [
                        PopupMenuButton<String>(
                          key: const Key('mobile-guide-entry'),
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'guide',
                              child: Text(
                                BheLocalizations.of(c).filmingGuideMenu,
                              ),
                            ),
                          ],
                          onSelected: (_) => showMobileFilmingGuide(c),
                        ),
                      ],
                    ),
                    body: Center(
                      child: Text(BheLocalizations.of(c).filmingGuideButton),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('mobile-guide-entry')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        if (locale.languageCode == 'en') _expectNoChinese(tester);
        final entryBoundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('mobile-guide-entry-shot-root')),
        );
        await _writeCapture((out) async {
          await tester.runAsync(() async {
            final image = await entryBoundary.toImage(pixelRatio: 1);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            Directory(out).createSync(recursive: true);
            await File(
              '$out/mobile-${locale.languageCode}-${brightness.name}-entry.png',
            ).writeAsBytes(data!.buffer.asUint8List());
            image.dispose();
          });
        });
        await tester.tap(
          find.text(
            locale.languageCode == 'en' ? 'How to film better' : '怎么拍更准？',
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final shellContext = tester.element(
          find.byKey(const Key('filming-guide-shot-root')),
        );
        await _precache(tester, shellContext);
        if (locale.languageCode == 'en') _expectNoChinese(tester);
        await _capture(
          tester,
          'mobile-${locale.languageCode}-${brightness.name}-guide-1-box',
        );
        final zhTabs = ['半场怎么架手机', '全场 2 台手机怎么拍', '用啥球、光线与清晰度', '从开拍到导出 4 步走'];
        final enTabs = [
          'Half-court setup',
          'Full court with 2 phones',
          'Ball, light & video quality',
          'From filming to export: 4 steps',
        ];
        for (var i = 0; i < zhTabs.length; i++) {
          final tab = find.text(
            locale.languageCode == 'en' ? enTabs[i] : zhTabs[i],
          );
          await tester.ensureVisible(tab);
          await tester.tap(tab, warnIfMissed: false);
          await tester.pumpAndSettle();
          if (locale.languageCode == 'en') _expectNoChinese(tester);
          await _capture(
            tester,
            'mobile-${locale.languageCode}-${brightness.name}-guide-${i + 2}',
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
