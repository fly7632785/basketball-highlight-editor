import 'dart:convert';
import 'dart:io';

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/shooter_grouping.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tiers_ui_test.dart' as harness;

Future<void> _loadScreenshotFonts() async {
  ByteData? data;
  for (final path in [
    '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
    '/Library/Fonts/Arial Unicode.ttf',
  ]) {
    final file = File(path);
    if (file.existsSync()) {
      data = ByteData.sublistView(await file.readAsBytes());
      break;
    }
  }
  data ??= await () async {
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root == null) return null;
    final roboto = File(
      '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    );
    return roboto.existsSync()
        ? ByteData.sublistView(await roboto.readAsBytes())
        : null;
  }();
  if (data == null) return;
  for (final family in ['Inter', 'Roboto', 'Ahem', '.SF Pro Text']) {
    await (FontLoader(family)..addFont(Future.value(data))).load();
  }
  try {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json'))
            as List<dynamic>;
    for (final entry in manifest.whereType<Map<String, dynamic>>()) {
      final family = entry['family']?.toString();
      final fonts = entry['fonts'] as List<dynamic>?;
      if (family == null || fonts == null) continue;
      final loader = FontLoader(family);
      for (final font in fonts.whereType<Map<String, dynamic>>()) {
        final asset = font['asset']?.toString();
        if (asset != null) loader.addFont(rootBundle.load(asset));
      }
      await loader.load();
    }
  } catch (_) {}
}

class _ShooterTransport implements EngineTransport {
  _ShooterTransport({
    required this.groups,
    required Map<String, String?> owners,
  }) : owners = {...owners};

  final List<JsonMap> groups;
  final Map<String, String?> owners;
  final calls = <(String, JsonMap)>[];

  JsonMap snapshot() => {
    'roster_id': null,
    'rosters': <JsonMap>[],
    'groups': [
      for (final group in groups)
        {
          ...group,
          'candidate_ids': [
            for (final entry in owners.entries)
              if (entry.value == group['id']) entry.key,
          ],
        },
    ],
    'assignments': [
      for (final entry in owners.entries)
        {
          'candidate_id': entry.key,
          'shooter_id': entry.value,
          'source': entry.value == null ? 'unknown' : 'manual',
          'eligible': true,
        },
    ],
    'orphans': <JsonMap>[],
    'can_undo': false,
  };

  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    calls.add((command, payload));
    switch (command) {
      case 'list_shooters':
        return snapshot();
      case 'get_latest_job':
        return {
          'job': {'id': 'shooter-job', 'state': 'completed'},
        };
      case 'edit_shooters':
        if (payload['op'] == 'assign') {
          final ids = (payload['candidate_ids'] as List).cast<String>();
          for (final id in ids) {
            owners[id] = payload['shooter_id'] as String?;
          }
        }
        return snapshot();
      case 'get_statistics':
        return {
          'project': {'id': 'tiers-ui-fixture', 'name': 'Review fixture'},
        };
      default:
        return {'ok': true};
    }
  }
}

ProjectSession _session(_ShooterTransport transport) =>
    ProjectSession(EngineSession(transport))..restore(
      const ProjectSessionCheckpoint(
        projectRoot: '/synthetic',
        projectId: 'p',
        videoId: 'v1',
      ),
    );

harness.FakeProject _projectWithShots() {
  final base = harness.fixture();
  final project = harness.FakeProject();
  project.initial = base.copyWith(
    candidates: [
      for (final candidate in base.candidates)
        if (candidate['id'] == 'c3')
          {
            ...candidate,
            'event_time_ms': 50000,
            'default_start_ms': 47000,
            'default_end_ms': 53000,
          }
        else if (candidate['id'] == 'c4')
          {
            ...candidate,
            'event_time_ms': 62000,
            'default_start_ms': 59000,
            'default_end_ms': 65000,
          }
        else if (candidate['id'] == 'c5')
          {
            ...candidate,
            'event_time_ms': 74000,
            'default_start_ms': 71000,
            'default_end_ms': 77000,
            'is_non_shot': false,
          }
        else
          candidate,
    ],
  );
  return project;
}

void main() {
  setUpAll(_loadScreenshotFonts);
  setUp(
    () => SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
    }),
  );

  for (final (locale, name, other, pending, keep, missed, nonShot, cKey, xKey, vKey) in [
    (
      const Locale('zh'),
      '阿杰',
      '老王',
      '待辨认',
      '进球',
      '未进',
      '非投篮',
      'C',
      'X',
      'V',
    ),
    (
      const Locale('en'),
      'Alex',
      'Blake',
      'Unidentified',
      'Goal',
      'Missed',
      'Non-Shot',
      'C',
      'X',
      'V',
    ),
  ]) {
    testWidgets(
      '1280 review card shows #1 title, shooter picker and inspector keycaps $locale',
      (tester) async {
        final transport = _ShooterTransport(
          groups: [
            {'id': 'alex', 'name': name},
            {'id': 'blake', 'name': other},
          ],
          owners: {'c3': 'alex', 'c4': null, 'c5': null},
        );
        final project = _projectWithShots();
        await harness.pump(
          tester,
          project,
          session: _session(transport),
          size: const Size(1280, 800),
          locale: locale,
        );
        final language = locale.languageCode;
        await harness.screenshot(tester, 'review-$language-dark-1280');

        final row = find.byKey(const ValueKey('candidate-row-c3'));
        expect(row, findsOneWidget);
        final title = find.text('#1 00:50');
        expect(title, findsOneWidget);
        final titleRect = tester.getRect(title);
        final badgeRect = tester.getRect(
          find.byKey(const ValueKey('tier-dot-c3')),
        );
        expect(titleRect.width, greaterThan(30));
        expect(titleRect.right, lessThanOrEqualTo(badgeRect.left));
        expect(
          badgeRect.right,
          lessThanOrEqualTo(tester.getRect(row).right),
        );

        final shooterButton = find.byKey(
          const ValueKey('candidate-shooter-c3'),
        );
        expect(shooterButton, findsOneWidget);
        expect(
          find.descendant(of: shooterButton, matching: find.text(name)),
          findsOneWidget,
        );
        final decisionIcons = [
          find.descendant(of: row, matching: find.byIcon(Icons.check_rounded)),
          find.descendant(of: row, matching: find.byIcon(Icons.close_rounded)),
          find.descendant(
            of: row,
            matching: find.byWidgetPredicate(
              (w) => w is Icon && w.icon == LucideIcons.ban,
            ),
          ),
        ];
        final decisionRects = [
          for (final finder in decisionIcons) tester.getRect(finder),
        ];
        final coverRect = tester.getRect(
          find.byKey(const ValueKey('candidate-cover-c3')),
        );
        final infoRect = tester.getRect(
          find.byKey(const ValueKey('candidate-info-c3')),
        );
        final capsuleRect = tester.getRect(
          find.byKey(const ValueKey('candidate-decision-capsule-c3')),
        );
        expect(coverRect.size, const Size(80, 50));
        expect(coverRect.left, lessThan(infoRect.left));
        expect(infoRect.right, lessThan(capsuleRect.left));
        expect(capsuleRect.right, lessThanOrEqualTo(tester.getRect(row).right));
        expect(coverRect.center.dy, closeTo(capsuleRect.center.dy, 1));
        expect(capsuleRect.height, 38);
        expect(decisionRects[0].center.dy, decisionRects[1].center.dy);
        expect(decisionRects[1].center.dy, decisionRects[2].center.dy);
        expect(decisionRects[0].width, decisionRects[1].width);
        expect(decisionRects[1].width, decisionRects[2].width);
        expect(decisionRects[0].right, lessThan(decisionRects[1].left));
        expect(decisionRects[1].right, lessThan(decisionRects[2].left));
        expect(
          decisionRects[2].right,
          lessThanOrEqualTo(tester.getRect(row).right),
        );
        final pendingButton = find.byKey(
          const ValueKey('candidate-shooter-c4'),
        );
        expect(pendingButton, findsOneWidget);
        expect(
          find.descendant(of: pendingButton, matching: find.text(pending)),
          findsOneWidget,
        );

        await tester.tap(pendingButton);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('shooter-change-popover')),
          findsOneWidget,
        );
        final pendingRow = find.byKey(const Key('shooter-person-pending'));
        expect(pendingRow, findsOneWidget);
        expect(
          find.descendant(of: pendingRow, matching: find.text('B')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('shooter-cap-alex')),
            matching: find.text('A'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('shooter-person-alex')));
        await tester.pumpAndSettle();
        expect(transport.owners['c4'], 'alex');
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('candidate-shooter-c4')),
            matching: find.text(name),
          ),
          findsOneWidget,
        );

        for (final (keyName, label, keyCap) in [
          ('inspector-keep', keep, cKey),
          ('inspector-exclude', missed, xKey),
          ('inspector-non-shot', nonShot, vKey),
        ]) {
          final button = find.byKey(Key(keyName));
          expect(button, findsOneWidget);
          expect(
            find.descendant(of: button, matching: find.text(label)),
            findsOneWidget,
          );
          expect(
            find.descendant(of: button, matching: find.text(keyCap)),
            findsOneWidget,
            reason: '$locale $keyName keeps its keycap at 1280',
          );
        }

        final inspectorRect = tester.getRect(
          find.byKey(const Key('candidate-inspector')),
        );
        for (final keyName in ['inspector-non-shot', 'inspector-undo']) {
          final button = find.byKey(Key(keyName));
          final buttonRect = tester.getRect(button);
          expect(
            buttonRect.left,
            greaterThanOrEqualTo(inspectorRect.left),
            reason: '$locale $keyName starts inside candidate-inspector',
          );
          expect(
            buttonRect.right,
            lessThanOrEqualTo(inspectorRect.right),
            reason: '$locale $keyName ends inside candidate-inspector',
          );
          final keyCap = find.descendant(
            of: button,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Text &&
                  (widget.data == vKey || widget.data?.endsWith('Z') == true),
            ),
          );
          expect(keyCap, findsOneWidget);
          expect(
            tester.getRect(keyCap).right,
            lessThanOrEqualTo(inspectorRect.right),
            reason: '$locale $keyName keycap stays visible',
          );
        }
        expect(tester.takeException(), isNull);

        final nonShotButton = find.byKey(const Key('inspector-non-shot'));
        expect(
          find.descendant(
            of: nonShotButton,
            matching: find.byWidgetPredicate(
              (w) => w is Icon && w.icon == LucideIcons.ban,
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: row,
            matching: find.byWidgetPredicate(
              (w) => w is Icon && w.icon == LucideIcons.trash2,
            ),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: row,
            matching: find.byWidgetPredicate(
              (w) => w is Icon && w.icon == LucideIcons.ban,
            ),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        final hint = find.byKey(const Key('review-non-shot-hint'));
        expect(hint, findsOneWidget);
        final hintText = tester
            .widgetList<Text>(
              find.descendant(of: hint, matching: find.byType(Text)),
            )
            .map((text) => text.data ?? '')
            .join(' ');
        expect(hintText, contains('V / '));
        expect(hintText, contains('⇧X'));

        final zh = lookupBheLocalizations(const Locale('zh'));
        final en = lookupBheLocalizations(const Locale('en'));
        // The guide points at the letter keys listed in the change menu and
        // no longer promises suggestions before any recognition has run.
        expect(zh.reviewShooterGuide, contains('键盘字母键'));
        expect(zh.reviewShooterGuide, contains('不必先识别'));
        expect(en.reviewShooterGuide, contains('letter key'));
        expect(en.reviewShooterGuide, contains('no recognition'));
        expect(zh.reviewNonShotFirstHint('⌫ / ⇧X'), contains('V / ⌫ / ⇧X'));
        expect(
          en.reviewNonShotFirstHint('Del / ⇧X'),
          contains('V / Del / ⇧X'),
        );
      },
    );

    testWidgets('non-shot card allows manual shooter change and shortcuts $locale', (
      tester,
    ) async {
      final transport = _ShooterTransport(
        groups: [
          {'id': 'alex', 'name': name},
        ],
        owners: {'c3': null},
      );
      final project = _projectWithShots();
      project.initial = project.initial.copyWith(
        candidates: [
          for (final candidate in project.initial.candidates)
            if (candidate['id'] == 'c3')
              {...candidate, 'is_non_shot': true}
            else
              candidate,
        ],
      );
      await harness.pump(
        tester,
        project,
        session: _session(transport),
        size: const Size(1280, 800),
        locale: locale,
      );
      await tester.tap(find.byKey(const ValueKey('review-status-all')));
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('candidate-row-c3'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await harness.screenshot(
        tester,
        'review-non-shot-${locale.languageCode}-1280',
      );
      await tester.tapAt(tester.getRect(row).centerLeft + const Offset(2, 0));
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('candidate-shooter-c3'));
      expect(button, findsOneWidget);
      final ink = tester.widget<InkWell>(button);
      expect(ink.onTap, isNotNull);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shooter-change-popover')), findsOneWidget);
      await tester.tap(find.byKey(const Key('shooter-person-alex')));
      await tester.pumpAndSettle();
      expect(transport.owners['c3'], 'alex');
      expect(
        find.descendant(of: button, matching: find.text(name)),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      await tester.pumpAndSettle();
      expect(transport.owners['c3'], isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pumpAndSettle();
      expect(transport.owners['c3'], 'alex');
      await tester.tap(find.byKey(const Key('shooter-change')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shooter-change-popover')), findsOneWidget);
      await tester.tap(find.byKey(const Key('shooter-person-pending')));
      await tester.pumpAndSettle();
      expect(transport.owners['c3'], isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('light review screenshot $locale', (tester) async {
      final transport = _ShooterTransport(
        groups: [
          {'id': 'alex', 'name': name},
          {'id': 'blake', 'name': other},
        ],
        owners: {'c3': 'alex', 'c4': null, 'c5': null},
      );
      await harness.pump(
        tester,
        _projectWithShots(),
        session: _session(transport),
        size: const Size(1280, 800),
        locale: locale,
        brightness: Brightness.light,
      );
      await harness.screenshot(
        tester,
        'review-${locale.languageCode}-light-1280',
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'shooter change popover anchors near the trigger and lists every player',
    (tester) async {
      final groups = [
        for (var i = 1; i <= 12; i++) {'id': 'p$i', 'name': 'Player $i'},
      ];
      final transport = _ShooterTransport(groups: groups, owners: {'c3': null});
      await harness.pump(
        tester,
        _projectWithShots(),
        session: _session(transport),
        size: const Size(1280, 800),
        locale: const Locale('en'),
      );
      final trigger = find.byKey(const ValueKey('candidate-shooter-c3'));
      expect(trigger, findsOneWidget);
      await tester.ensureVisible(trigger);
      await tester.pumpAndSettle();
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      final popover = find.byKey(const Key('shooter-change-popover'));
      expect(popover, findsOneWidget);
      final triggerRect = tester.getRect(trigger);
      final popoverRect = tester.getRect(popover);
      expect(popoverRect.width, 300);
      expect(
        popoverRect.bottom,
        anyOf(
          closeTo(triggerRect.top - 6, 1),
          closeTo(triggerRect.top, 1),
        ),
      );
      if (popoverRect.bottom < triggerRect.top) {
        expect(popoverRect.bottom, closeTo(triggerRect.top - 6, 1));
      } else {
        expect(popoverRect.top, closeTo(triggerRect.bottom + 6, 1));
      }
      expect(popoverRect.left, greaterThanOrEqualTo(8));
      expect(popoverRect.right, lessThanOrEqualTo(1280 - 8));
      expect(popoverRect.bottom, lessThanOrEqualTo(800 - 8));
      expect(find.text('Show all'), findsNothing);
      final list = tester.widget<ListView>(
        find.byKey(const Key('shooter-change-list')),
      );
      expect(list.childrenDelegate.estimatedChildCount, 14);
      expect(find.byKey(const Key('shooter-person-p12')), findsNothing);
      await tester.drag(
        find.byKey(const Key('shooter-change-list')),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shooter-person-p12')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test('manual shooter assignment includes non-shots but not auto never-near-rim', () {
    expect(
      shooterManualAssignable({
        'is_non_shot': true,
        'tier': 'excluded',
        'tier_reason': 'never_near_rim',
      }),
      isTrue,
    );
    expect(
      shooterManualAssignable({
        'tier': 'excluded',
        'tier_source': 'algorithm',
        'tier_reason': 'never_near_rim',
      }),
      isFalse,
    );
  });

  testWidgets('card shooter picker hidden when no grouping data', (
    tester,
  ) async {
    final project = _projectWithShots();
    await harness.pump(
      tester,
      project,
      size: const Size(1280, 800),
      locale: const Locale('en'),
    );
    expect(find.byKey(const ValueKey('candidate-row-c3')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('candidate-shooter-c3')),
      findsNothing,
    );
  });
}
