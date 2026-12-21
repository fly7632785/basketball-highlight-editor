import 'dart:convert';
import 'dart:io';

import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/features/review/review_screen.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/shooter_grouping.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_advance_playback_test.dart' show MemoryPlayback;
import 'tiers_ui_test.dart' as harness;

const _screenshotDir = String.fromEnvironment('BHE_TIERS_SCREENSHOTS');
const _size = _screenshotDir != '' ? Size(1280, 800) : Size(1440, 800);

Future<void> _loadFonts() async {
  if (_screenshotDir.isEmpty) return;
  final font = File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf');
  if (font.existsSync()) {
    final data = ByteData.sublistView(await font.readAsBytes());
    for (final family in ['Inter', 'Roboto', 'Ahem', '.SF Pro Text']) {
      await (FontLoader(family)..addFont(Future.value(data))).load();
    }
  }
  try {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final entry in manifest.whereType<Map<String, dynamic>>()) {
      final family = entry['family']?.toString();
      final fonts = entry['fonts'] as List?;
      if (family == null || fonts == null) continue;
      final loader = FontLoader(family);
      for (final f in fonts.whereType<Map<String, dynamic>>()) {
        final asset = f['asset']?.toString();
        if (asset != null) loader.addFont(rootBundle.load(asset));
      }
      await loader.load();
    }
  } catch (_) {}
}

void _expectNoChinese(WidgetTester t) {
  for (final widget in t.widgetList<Text>(find.byType(Text))) {
    final text = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    expect(
      text,
      isNot(matches(RegExp(r'[\u4e00-\u9fff]'))),
      reason: 'English UI must not contain Chinese text: "$text"',
    );
  }
}

class _TriageTransport implements EngineTransport {
  _TriageTransport({
    required this.candidates,
    this.jobState,
    this.rosterId,
    this.rosters = const [],
    this.groups = const [],
    this.assignments = const [],
    this.groupSuggestions = const [],
  });

  final List<JsonMap> candidates;
  String? jobState;
  String? rosterId;
  List<JsonMap> rosters;
  List<JsonMap> groups;
  List<JsonMap> assignments;
  List<JsonMap> groupSuggestions;
  final calls = <(String, JsonMap)>[];

  JsonMap _snapshot() => {
    'roster_id': rosterId,
    'rosters': rosters,
    'groups': groups,
    'assignments': assignments,
    'group_suggestions': groupSuggestions,
    'orphans': const <JsonMap>[],
    'can_undo': false,
  };

  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    calls.add((command, payload));
    switch (command) {
      case 'list_shooters':
        return _snapshot();
      case 'get_latest_job':
        return {
          'job': jobState == null ? null : {'id': 'job-1', 'state': jobState},
        };
      case 'edit_shooters':
        final op = payload['op'];
        if (op == 'create_roster') {
          final id = 'roster-new';
          rosterId = id;
          rosters = [
            ...rosters,
            {'id': id, 'name': payload['name'], 'members': const <JsonMap>[]},
          ];
        } else if (op == 'assign') {
          final cids = payload['candidate_ids'];
          final sid = payload['shooter_id'];
          if (cids is List) {
            final set = cids.map((e) => e.toString()).toSet();
            assignments = [
              for (final a in assignments)
                if (set.contains(a['candidate_id']))
                  {
                    ...a,
                    'shooter_id': sid,
                    'source': 'manual',
                    'suggestions': const <JsonMap>[],
                  }
                else
                  a,
            ];
          }
          final gid = payload['group_id'];
          if (gid is String) {
            groupSuggestions = [
              for (final g in groupSuggestions)
                if (g['source_group_id'] != gid) g,
            ];
          }
        }
        return _snapshot();
      default:
        return {'ok': true};
    }
  }
}

ProjectSession _session(_TriageTransport transport) =>
    ProjectSession(EngineSession(transport))..restore(
      const ProjectSessionCheckpoint(
        projectRoot: '/synthetic/triage-project',
        projectId: 'p-triage',
        videoId: 'v1',
      ),
    );

List<JsonMap> _candidates({required bool english}) => [
  {
    'id': 'g1',
    'video_id': 'v1',
    'event_time_ms': 12000,
    'default_start_ms': 10000,
    'default_end_ms': 15000,
    'tier': 'must',
    'tier_source': 'algorithm',
    'tier_reason': 'r2_net_motion',
    'review_status': 'pending',
    'player_ids': const ['t1'],
    'player_names': [english ? '3PT' : '三分'],
  },
  {
    'id': 'g2',
    'video_id': 'v1',
    'event_time_ms': 26000,
    'default_start_ms': 24000,
    'default_end_ms': 29000,
    'tier': 'must',
    'tier_source': 'algorithm',
    'tier_reason': 'r2_net_motion',
    'review_status': 'included',
    'player_ids': const ['t2'],
    'player_names': [english ? 'Layup' : '上篮'],
  },
  {
    'id': 's1',
    'video_id': 'v1',
    'event_time_ms': 41000,
    'default_start_ms': 39000,
    'default_end_ms': 44000,
    'tier': 'suspect',
    'tier_source': 'algorithm',
    'tier_reason': 'unsure',
    'review_status': 'pending',
    'likely_miss': false,
    'player_ids': const <String>[],
    'player_names': const <String>[],
  },
  {
    'id': 's_fold_1',
    'video_id': 'v1',
    'event_time_ms': 56000,
    'default_start_ms': 54000,
    'default_end_ms': 59000,
    'tier': 'suspect',
    'tier_source': 'algorithm',
    'tier_reason': 'no_crossing',
    'review_status': 'pending',
    'likely_miss': true,
    'player_ids': const <String>[],
    'player_names': const <String>[],
  },
  {
    'id': 's_fold_2',
    'video_id': 'v1',
    'event_time_ms': 71000,
    'default_start_ms': 69000,
    'default_end_ms': 74000,
    'tier': 'suspect',
    'tier_source': 'algorithm',
    'tier_reason': 'low_score',
    'review_status': 'pending',
    'likely_miss': true,
    'player_ids': const <String>[],
    'player_names': const <String>[],
  },
];

harness.FakeProject _project({required bool english}) {
  final cands = _candidates(english: english);
  final p = harness.FakeProject();
  p.initial = harness.fixture().copyWith(
    players: [
      {'id': 't1', 'name': english ? '3PT' : '三分'},
      {'id': 't2', 'name': english ? 'Layup' : '上篮'},
    ],
    candidates: cands,
    video: const {
      'id': 'v1',
      'source_path': '/synthetic/game.mp4',
      'duration_ms': 90000,
      'width': 1920,
      'height': 1080,
      'rotation': 0,
    },
    videos: const [
      {
        'id': 'v1',
        'source_path': '/synthetic/game.mp4',
        'duration_ms': 90000,
        'width': 1920,
        'height': 1080,
        'rotation': 0,
      },
    ],
  );
  return p;
}

void main() {
  setUpAll(() async {
    await _loadFonts();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
      'courtside.sidebar_extended': false,
      'shooter_workspace_guide_seen_v1': true,
    });
  });

  for (final english in [false, true]) {
    final lang = english ? 'en' : 'zh';
    final brightness = english ? Brightness.light : Brightness.dark;
    final themeTag = english ? 'light' : 'dark';

    testWidgets('unidentified side-by-side entry and empty roster ($lang)', (
      t,
    ) async {
      final transport = _TriageTransport(
        candidates: _candidates(english: english),
      );
      await harness.pump(
        t,
        _project(english: english),
        session: _session(transport),
        size: _size,
        locale: Locale(lang),
        brightness: brightness,
        reviewScreen: ReviewScreen(
          playbackPlayer: Player(platformPlayer: MemoryPlayback()),
        ),
      );
      expect(find.byKey(const Key('shooter-start')), findsOneWidget);
      expect(find.byKey(const Key('shooter-manual-entry')), findsOneWidget);
      expect(
        find.text(english ? 'Auto-ID (Goals)' : '自动识别（仅进球）'),
        findsOneWidget,
      );
      expect(find.text(english ? 'Manual' : '手动标人'), findsOneWidget);
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '01-unidentified-entry-$lang-$themeTag');

      await t.tap(find.byKey(const Key('shooter-manual-entry')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('shooter-roster-create')), findsOneWidget);
      expect(find.text(english ? '+ New roster' : '+ 新建名单'), findsOneWidget);
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '02-roster-empty-dialog-$lang-$themeTag');
      expect(t.takeException(), isNull);
    });

    testWidgets(
      'workspace named/unnamed split, merge banner and save to roster ($lang)',
      (t) async {
        final dir = Directory.systemTemp.createTempSync('bhe-triage-ref-');
        addTearDown(() => dir.deleteSync(recursive: true));
        final png = File('${dir.path}/ref.png')
          ..writeAsBytesSync(
            base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a2X8AAAAASUVORK5CYII=',
            ),
          );
        final transport = _TriageTransport(
          candidates: _candidates(english: english),
          jobState: 'completed',
          rosterId: 'wed',
          rosters: [
            {
              'id': 'wed',
              'name': english ? 'Wednesday Run' : '周三球局',
              'members': [
                {'id': 'alex', 'name': 'Alex', 'reference_count': 1},
              ],
            },
          ],
          groups: [
            {
              'id': 'alex',
              'name': 'Alex',
              'anonymous': false,
              'candidate_ids': const ['g1'],
            },
            {
              'id': 'u1',
              'name': 'A',
              'anonymous': true,
              'candidate_ids': const ['g2', 's1'],
            },
          ],
          assignments: [
            {
              'candidate_id': 'g1',
              'shooter_id': 'alex',
              'source': 'auto',
              'eligible': true,
              'preview_path': png.path,
            },
            {
              'candidate_id': 'g2',
              'shooter_id': 'u1',
              'source': 'auto',
              'eligible': true,
              'preview_path': png.path,
            },
            {
              'candidate_id': 's1',
              'shooter_id': 'u1',
              'source': 'auto',
              'eligible': true,
              'preview_path': png.path,
            },
          ],
          groupSuggestions: [
            {
              'source_group_id': 'u1',
              'target_shooter_id': 'alex',
              'target_name': 'Alex',
              'group_count': 1,
              'clip_count': 2,
            },
          ],
        );
        await harness.pump(
          t,
          _project(english: english),
          session: _session(transport),
          size: _size,
          locale: Locale(lang),
          brightness: brightness,
          reviewScreen: ReviewScreen(
            playbackPlayer: Player(platformPlayer: MemoryPlayback()),
          ),
        );
        await t.tap(find.byKey(const Key('shooter-show-groups')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('shooter-group-suggestion-u1')), findsOneWidget);
        expect(find.byKey(const Key('shooter-fold-small-groups')), findsOneWidget);
        expect(find.byKey(const Key('shooter-workspace-group-alex')), findsOneWidget);
        await t.tap(find.byKey(const Key('shooter-workspace-group-u1')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('shooter-workspace-rename')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('shooter-remember-roster')), findsOneWidget);
        expect(
          find.text(english ? 'Save to regular roster' : '保存到常用名单'),
          findsOneWidget,
        );
        if (english) _expectNoChinese(t);
        await harness.screenshot(t, '03-workspace-split-banner-$lang-$themeTag');
        expect(t.takeException(), isNull);
      },
    );

    testWidgets('review candidate suggestion bubble one-click accept ($lang)', (
      t,
    ) async {
      final transport = _TriageTransport(
        candidates: _candidates(english: english),
        jobState: 'completed',
        rosterId: 'wed',
        rosters: [
          {
            'id': 'wed',
            'name': english ? 'Wednesday Run' : '周三球局',
            'members': [
              {'id': 'alex', 'name': 'Alex', 'reference_count': 1},
            ],
          },
        ],
        groups: [
          {
            'id': 'alex',
            'name': 'Alex',
            'anonymous': false,
            'candidate_ids': const ['g2'],
          },
        ],
        assignments: [
          {
            'candidate_id': 'g1',
            'shooter_id': null,
            'source': 'unknown',
            'eligible': true,
            'suggestions': [
              {'shooter_id': 'alex', 'name': 'Alex', 'score': 0.86},
            ],
          },
          {
            'candidate_id': 'g2',
            'shooter_id': 'alex',
            'source': 'auto',
            'eligible': true,
          },
        ],
      );
      await harness.pump(
        t,
        _project(english: english),
        session: _session(transport),
        size: _size,
        locale: Locale(lang),
        brightness: Brightness.dark,
        reviewScreen: ReviewScreen(
          playbackPlayer: Player(platformPlayer: MemoryPlayback()),
        ),
      );
      await t.tap(find.byKey(const ValueKey('review-status-must')));
      await t.pumpAndSettle();
      final bubble = find.byKey(const ValueKey('candidate-shooter-suggestion-g1'));
      expect(bubble, findsOneWidget);
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '04-review-suggestion-bubble-$lang-dark');
      await t.tap(bubble);
      await t.pumpAndSettle();
      expect(
        transport.calls.any(
          (c) =>
              c.$1 == 'edit_shooters' &&
              c.$2['op'] == 'assign' &&
              (c.$2['candidate_ids'] as List?)?.contains('g1') == true &&
              c.$2['shooter_id'] == 'alex',
        ),
        isTrue,
      );
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('low-evidence fold collapsed (zh dark)', (t) async {
    await harness.pump(
      t,
      _project(english: false),
      session: _session(
        _TriageTransport(candidates: _candidates(english: false)),
      ),
      size: _size,
      locale: const Locale('zh'),
      brightness: Brightness.dark,
      reviewScreen: ReviewScreen(
        playbackPlayer: Player(platformPlayer: MemoryPlayback()),
      ),
    );
    await t.tap(find.byKey(const ValueKey('review-status-suspect')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('review-likely-miss-group')), findsOneWidget);
    expect(find.byKey(const ValueKey('candidate-row-s_fold_1')), findsNothing);
    await harness.screenshot(t, '05-low-evidence-fold-collapsed-zh-dark');
    expect(t.takeException(), isNull);
  });

  testWidgets('low-evidence fold expanded (en light)', (t) async {
    await harness.pump(
      t,
      _project(english: true),
      session: _session(
        _TriageTransport(candidates: _candidates(english: true)),
      ),
      size: _size,
      locale: const Locale('en'),
      brightness: Brightness.light,
      reviewScreen: ReviewScreen(
        playbackPlayer: Player(platformPlayer: MemoryPlayback()),
      ),
    );
    await t.tap(find.byKey(const ValueKey('review-status-suspect')));
    await t.pumpAndSettle();
    final foldHeader = find.byKey(const Key('review-likely-miss-group'));
    await t.ensureVisible(foldHeader);
    await t.pumpAndSettle();
    await t.tap(foldHeader);
    await t.pumpAndSettle();
    final foldedRow = find.byKey(const ValueKey('candidate-row-s_fold_1'));
    await t.scrollUntilVisible(
      foldedRow,
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await t.pumpAndSettle();
    expect(foldedRow, findsOneWidget);
    _expectNoChinese(t);
    await harness.screenshot(t, '06-low-evidence-fold-expanded-en-light');
    expect(t.takeException(), isNull);
  });

  test('manual marking stays editable while grouping runs', () async {
    final transport = _TriageTransport(
      candidates: _candidates(english: false),
    );
    final model = ShooterGrouping(
      EngineSession(transport),
      '/synthetic/triage-project',
      false,
    )..job = {'id': 'job-1', 'state': 'running'};
    expect(model.editable, isFalse);
    expect(model.manualEditable, isTrue);
    await model.assignClip('g1', 'alex');
    expect(
      transport.calls.any(
        (c) =>
            c.$1 == 'edit_shooters' &&
            c.$2['op'] == 'assign' &&
            c.$2['shooter_id'] == 'alex',
      ),
      isTrue,
    );
    model.dispose();
  });

  testWidgets('unidentified project marks clips by hand after creating a roster', (
    t,
  ) async {
    final transport = _TriageTransport(candidates: _candidates(english: false));
    await harness.pump(
      t,
      _project(english: false),
      session: _session(transport),
      size: _size,
      locale: const Locale('zh'),
      brightness: Brightness.dark,
      reviewScreen: ReviewScreen(
        playbackPlayer: Player(platformPlayer: MemoryPlayback()),
      ),
    );
    final mustTab = find.byKey(const ValueKey('review-status-must'));
    if (mustTab.evaluate().isNotEmpty) {
      await t.tap(mustTab);
      await t.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('candidate-shooter-g1')), findsNothing);
    await t.tap(find.byKey(const Key('shooter-manual-entry')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('shooter-roster-create')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('shooter-roster-name')), 'ceshi');
    await t.tap(find.byKey(const Key('shooter-roster-create-confirm')));
    await t.pumpAndSettle();
    final chip = find.byKey(const ValueKey('candidate-shooter-g1'));
    expect(chip, findsOneWidget);
    await t.ensureVisible(chip);
    await t.tap(chip);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('shooter-change-popover')), findsOneWidget);
    await t.tap(find.text('新建投篮人'));
    await t.pumpAndSettle();
    final nameField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await t.enterText(nameField, 'AJ');
    await t.pumpAndSettle();
    await t.tap(find.text('完成'));
    await t.pumpAndSettle();
    expect(
      transport.calls.any(
        (c) =>
            c.$1 == 'edit_shooters' &&
            c.$2['op'] == 'assign' &&
            (c.$2['candidate_ids'] as List?)?.contains('g1') == true &&
            c.$2['name'] == 'AJ',
      ),
      isTrue,
    );
    expect(t.takeException(), isNull);
  });
}
