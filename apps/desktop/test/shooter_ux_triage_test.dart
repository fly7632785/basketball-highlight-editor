import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/features/review/review_screen.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/shooter_grouping.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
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
    this.unsynced = const [],
  });

  final List<JsonMap> candidates;
  String? jobState;
  String? rosterId;
  List<JsonMap> rosters;
  List<JsonMap> groups;
  List<JsonMap> assignments;
  List<JsonMap> groupSuggestions;
  List<JsonMap> unsynced;
  bool canUndo = false;
  List<String>? syncedIds;
  final calls = <(String, JsonMap)>[];

  JsonMap _snapshot() => {
    'roster_id': rosterId,
    'rosters': rosters,
    'groups': groups,
    'assignments': assignments,
    'group_suggestions': groupSuggestions,
    'unsynced_members': unsynced,
    'orphans': const <JsonMap>[],
    'can_undo': canUndo,
    if (syncedIds != null) 'synced_member_ids': syncedIds,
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
        } else if (op == 'select_roster') {
          rosterId = payload['roster_id'] as String?;
        } else if (op == 'add_roster_member') {
          final targetId = payload['roster_id'];
          final name = payload['name'] as String;
          rosters = [
            for (final r in rosters)
              if (r['id'] == targetId)
                {
                  ...r,
                  'members': [
                    ...shooterRows(r['members']),
                    {
                      'id': 'm-${shooterRows(r['members']).length + 1}-$name',
                      'name': name,
                      'reference_count': 0,
                    },
                  ],
                }
              else
                r,
          ];
        } else if (op == 'remove_roster_member') {
          final targetId = payload['roster_id'];
          final sid = payload['shooter_id'];
          rosters = [
            for (final r in rosters)
              if (r['id'] == targetId)
                {
                  ...r,
                  'members': [
                    for (final m in shooterRows(r['members']))
                      if (m['id'] != sid) m,
                  ],
                }
              else
                r,
          ];
        } else if (op == 'rename_roster') {
          final targetId = payload['roster_id'];
          rosters = [
            for (final r in rosters)
              if (r['id'] == targetId) {...r, 'name': payload['name']} else r,
          ];
        } else if (op == 'delete_roster') {
          final targetId = payload['roster_id'];
          rosters = [
            for (final r in rosters)
              if (r['id'] != targetId) r,
          ];
          if (rosterId == targetId) rosterId = null;
        } else if (op == 'sync_roster_members') {
          syncedIds = [for (final m in unsynced) m['id'] as String];
          rosters = [
            for (final r in rosters)
              if (r['id'] == rosterId)
                {
                  ...r,
                  'members': [
                    ...shooterRows(r['members']),
                    for (final m in unsynced)
                      {'id': m['id'], 'name': m['name']},
                  ],
                }
              else
                r,
          ];
          unsynced = const [];
          return _snapshot();
        } else if (op == 'assign') {
          syncedIds = null;
          canUndo = true;
          final cids = payload['candidate_ids'];
          final sid = payload['shooter_id'];
          if (cids is List) {
            final set = cids.map((e) => e.toString()).toSet();
            groupSuggestions = [
              for (final g in groupSuggestions)
                if (!shooterRows(groups).any(
                  (x) =>
                      x['id'] == g['source_group_id'] &&
                      (x['candidate_ids'] as List).every(set.contains),
                ))
                  g,
            ];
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
      expect(find.text(english ? '+ New roster' : '+ 新建常用名单'), findsOneWidget);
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
        expect(find.byKey(const Key('shooter-like-bar')), findsOneWidget);
        expect(
          find.byKey(const Key('shooter-fold-small-groups')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('shooter-workspace-group-alex')),
          findsOneWidget,
        );
        await t.tap(find.byKey(const Key('shooter-workspace-group-u1')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('shooter-workspace-rename')));
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('shooter-remember-roster')),
          findsOneWidget,
        );
        expect(
          find.text(english ? 'Save to regular roster' : '保存到常用名单'),
          findsOneWidget,
        );
        if (english) _expectNoChinese(t);
        await harness.screenshot(
          t,
          '03-workspace-split-banner-$lang-$themeTag',
        );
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
      final bubble = find.byKey(
        const ValueKey('candidate-shooter-suggestion-g1'),
      );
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
    final transport = _TriageTransport(candidates: _candidates(english: false));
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

  testWidgets(
    'unidentified project marks clips by hand after creating a roster',
    (t) async {
      final transport = _TriageTransport(
        candidates: _candidates(english: false),
      );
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
    },
  );

  _likenessTests();
  _mixedShortcutTests();
  _rosterDialogTests();
}

// ---------------------------------------------------------------------------
// Live "keep recognizing while sorting" interactions (item 378).
// ---------------------------------------------------------------------------

Future<String> _cropPng(
  WidgetTester t,
  Directory dir,
  String name,
  Color backdrop,
) async {
  final file = File('${dir.path}/$name.png');
  await t.runAsync(() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 120, 220),
      Paint()..color = backdrop,
    );
    canvas.drawCircle(
      const Offset(60, 44),
      22,
      Paint()..color = const Color(0xFFE8B896),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(30, 70, 60, 90),
        const Radius.circular(10),
      ),
      Paint()..color = const Color(0xFFF2F2F2),
    );
    canvas.drawRect(
      const Rect.fromLTWH(36, 160, 48, 52),
      Paint()..color = const Color(0xFF263238),
    );
    final image = await recorder.endRecording().toImage(120, 220);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
  });
  return file.path;
}

Future<void> _settleImages(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<_TriageTransport> _likenessTransport(
  WidgetTester t, {
  required bool english,
  bool manualG1 = false,
  bool recognized = true,
}) async {
  final dir = Directory.systemTemp.createTempSync('bhe-like-');
  addTearDown(() => dir.deleteSync(recursive: true));
  final alexPhoto = await _cropPng(t, dir, 'alex', const Color(0xFF3E6B8F));
  final unnamedPhoto = await _cropPng(t, dir, 'u1', const Color(0xFF7A5C3E));
  final pendingPhoto = await _cropPng(
    t,
    dir,
    'pending',
    const Color(0xFF4F7A55),
  );
  JsonMap pending(String id, {String? crop}) => {
    'candidate_id': id,
    'shooter_id': null,
    'source': 'unknown',
    'eligible': true,
    'preview_path': crop ?? pendingPhoto,
    'suggestions': [
      {'shooter_id': 'alex', 'name': 'Alex', 'similarity': .82, 'score': .82},
    ],
  };
  return _TriageTransport(
    candidates: _candidates(english: english),
    jobState: recognized ? 'completed' : null,
    rosterId: 'wed',
    rosters: [
      {
        'id': 'wed',
        'name': english ? 'Wednesday Run' : '周三球局',
        'members': [
          {'id': 'alex', 'name': 'Alex', 'reference_count': 1},
          {'id': 'ben', 'name': 'Ben', 'reference_count': 0},
        ],
      },
    ],
    groups: [
      {
        'id': 'alex',
        'name': 'Alex',
        'anonymous': false,
        'candidate_ids': manualG1 ? const ['g1', 'g2'] : const ['g1'],
      },
      if (!manualG1)
        {
          'id': 'u1',
          'name': english ? 'Player 1' : '球员 1',
          'anonymous': true,
          'candidate_ids': const ['g2'],
        },
    ],
    assignments: [
      {
        'candidate_id': 'g1',
        'shooter_id': 'alex',
        'source': manualG1 ? 'manual' : 'auto',
        'eligible': true,
        'preview_path': alexPhoto,
      },
      {
        'candidate_id': 'g2',
        'shooter_id': manualG1 ? 'alex' : 'u1',
        'source': manualG1 ? 'manual' : 'auto',
        'eligible': true,
        'preview_path': unnamedPhoto,
      },
      pending('s1'),
      pending('s_fold_1'),
      pending('s_fold_2'),
    ],
    groupSuggestions: [
      if (!manualG1)
        {
          'source_group_id': 'u1',
          'target_shooter_id': 'alex',
          'target_name': 'Alex',
          'clip_count': 1,
        },
    ],
    unsynced: [
      {'id': 'cara', 'name': 'Cara', 'clip_count': 1},
    ],
  );
}

Future<void> _openWorkspace(
  WidgetTester t,
  _TriageTransport transport,
  bool english, {
  harness.FakeProject? project,
}) async {
  await harness.pump(
    t,
    project ?? _project(english: english),
    session: _session(transport),
    size: _size,
    locale: Locale(english ? 'en' : 'zh'),
    brightness: english ? Brightness.light : Brightness.dark,
    reviewScreen: ReviewScreen(
      playbackPlayer: Player(platformPlayer: MemoryPlayback()),
    ),
  );
  await t.tap(find.byKey(const Key('shooter-show-groups')));
  await t.pumpAndSettle();
  await _settleImages(t);
}

void _likenessTests() {
  for (final english in [false, true]) {
    final lang = english ? 'en' : 'zh';
    final tag = english ? 'en-light' : 'zh-dark';

    testWidgets('one bar, check list, uncheck and assign in one step ($lang)', (
      t,
    ) async {
      final transport = await _likenessTransport(t, english: english);
      await _openWorkspace(t, transport, english);
      expect(find.byKey(const Key('shooter-like-bar')), findsOneWidget);
      expect(
        find.byKey(const Key('shooter-group-suggestion-u1')),
        findsNothing,
      );
      expect(
        find.text(
          english
              ? '1 unnamed group and 3 pending clips may be Alex'
              : '发现 1 个未命名分组、3 段待辨认很像 Alex',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('shooter-like-panel')), findsNothing);
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '10-like-bar-pending-$tag');

      await t.tap(find.byKey(const Key('shooter-like-open')));
      await t.pumpAndSettle();
      await _settleImages(t);
      expect(find.byKey(const Key('shooter-like-panel')), findsOneWidget);
      expect(
        find.byKey(const Key('shooter-like-tile-alex-g:u1')),
        findsOneWidget,
      );
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '11-like-panel-$tag');

      await t.tap(find.byKey(const Key('shooter-like-tile-alex-c:s_fold_2')));
      await t.pumpAndSettle();
      await harness.screenshot(t, '12-like-panel-unchecked-$tag');
      await t.tap(find.byKey(const Key('shooter-like-assign-alex')));
      await t.pumpAndSettle();
      final assign = transport.calls.lastWhere(
        (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'assign',
      );
      expect(assign.$2['shooter_id'], 'alex');
      expect((assign.$2['candidate_ids'] as List).toSet(), {
        'g2',
        's1',
        's_fold_1',
      });
      expect(find.byKey(const Key('shooter-workspace-undo')), findsOneWidget);
      // The wrongly guessed clip stays in the list for a second look.
      expect(
        find.byKey(const Key('shooter-like-tile-alex-c:s_fold_2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('shooter-like-tile-alex-c:s1')),
        findsNothing,
      );
      await _settleImages(t);
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '13-like-assigned-undo-$tag');
      expect(t.takeException(), isNull);
    });

    testWidgets('bar can be dismissed and stays out of the way ($lang)', (
      t,
    ) async {
      final transport = await _likenessTransport(t, english: english);
      await _openWorkspace(t, transport, english);
      await t.tap(find.byKey(const Key('shooter-like-dismiss')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('shooter-like-bar')), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('multi-select quick assign chips and zoom close-up ($lang)', (
      t,
    ) async {
      final transport = await _likenessTransport(t, english: english);
      await _openWorkspace(t, transport, english);
      await t.tap(find.byKey(const Key('shooter-like-dismiss')));
      await t.pumpAndSettle();
      // With <= 5 zero-clip regulars, Ben stays visible directly in the sidebar.
      expect(
        find.byKey(const Key('shooter-workspace-group-ben')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('shooter-roster-hidden-hint')),
        findsNothing,
      );
      await t.tap(find.byKey(const Key('shooter-workspace-clip-s1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-workspace-clip-s_fold_1')));
      await t.pumpAndSettle();
      await _settleImages(t);
      expect(find.byKey(const Key('shooter-quick-assign')), findsOneWidget);
      expect(find.byKey(const Key('shooter-quick-ben')), findsOneWidget);
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '14-pending-multiselect-quick-bar-$tag');

      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(t.getCenter(find.byKey(const Key('shooter-zoom-s1'))));
      await t.pump();
      await t.pump();
      expect(find.byKey(const Key('shooter-crop-zoom')), findsOneWidget);
      await _settleImages(t);
      await harness.screenshot(t, '15-pending-crop-zoom-$tag');
      await mouse.moveTo(const Offset(5, 5));
      await t.pump();
      expect(find.byKey(const Key('shooter-crop-zoom')), findsNothing);

      await t.tap(find.byKey(const Key('shooter-quick-ben')));
      await t.pumpAndSettle();
      final assign = transport.calls.lastWhere(
        (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'assign',
      );
      expect(assign.$2['shooter_id'], 'ben');
      expect((assign.$2['candidate_ids'] as List).toSet(), {'s1', 's_fold_1'});
      expect(t.takeException(), isNull);
    });

    testWidgets('choosing a target offers regulars without clips ($lang)', (
      t,
    ) async {
      final transport = await _likenessTransport(t, english: english);
      await _openWorkspace(t, transport, english);
      await t.tap(find.byKey(const Key('shooter-like-dismiss')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-workspace-clip-s1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-move')));
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('shooter-workspace-group-ben')),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('shooter-workspace-group-ben')));
      await t.pumpAndSettle();
      await _settleImages(t);
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '16-choose-target-with-regulars-$tag');
      await t.tap(find.byKey(const Key('shooter-move')));
      await t.pumpAndSettle();
      expect(
        transport.calls
            .lastWhere((c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'assign')
            .$2['shooter_id'],
        'ben',
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('new roster players are added with one tap ($lang)', (t) async {
      final transport = await _likenessTransport(t, english: english);
      await _openWorkspace(t, transport, english);
      await t.tap(find.byKey(const Key('shooter-like-dismiss')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('shooter-workspace-roster')), findsOneWidget);
      expect(find.byKey(const Key('shooter-roster-sync')), findsOneWidget);
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '17-roster-sync-entry-$tag');
      await t.tap(find.byKey(const Key('shooter-roster-sync')));
      await t.pumpAndSettle();
      expect(
        transport.calls.any(
          (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'sync_roster_members',
        ),
        isTrue,
      );
      expect(find.byKey(const Key('shooter-roster-sync')), findsNothing);
      expect(
        find.text(
          english
              ? 'Added 1 new player to “Wednesday Run”. Existing members are unchanged.'
              : '已把 1 位新球友补进「周三球局」，名单原有成员不变。',
        ),
        findsOneWidget,
      );
      await harness.screenshot(t, '18-roster-synced-$tag');
      expect(t.takeException(), isNull);
    });

    testWidgets('new group offers roster regulars, never a duplicate ($lang)', (
      t,
    ) async {
      final transport = await _likenessTransport(t, english: english);
      await _openWorkspace(t, transport, english);
      await t.tap(find.byKey(const Key('shooter-like-dismiss')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-create-group')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('shooter-create-pick-ben')), findsOneWidget);
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '19-new-group-regulars-$tag');
      await t.tap(find.byKey(const Key('shooter-create-pick-ben')));
      await t.pumpAndSettle();
      expect(
        transport.calls.any(
          (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'create_group',
        ),
        isFalse,
      );
      expect(find.text('Ben'), findsWidgets);
      expect(t.takeException(), isNull);
    });

    testWidgets('review: one dismissible line after labeling by hand ($lang)', (
      t,
    ) async {
      final transport = await _likenessTransport(
        t,
        english: english,
        manualG1: true,
      );
      await harness.pump(
        t,
        _project(english: english),
        session: _session(transport),
        size: _size,
        locale: Locale(lang),
        brightness: english ? Brightness.light : Brightness.dark,
        reviewScreen: ReviewScreen(
          playbackPlayer: Player(platformPlayer: MemoryPlayback()),
        ),
      );
      await t.tap(find.byKey(const ValueKey('review-status-must')));
      await t.pumpAndSettle();
      final hint = find.byKey(const Key('shooter-review-like-hint'));
      expect(hint, findsOneWidget);
      expect(
        find.text(
          english ? '3 more pending clips may be Alex' : '还有 3 段待辨认很像 Alex',
        ),
        findsOneWidget,
      );
      if (english) _expectNoChinese(t);
      await _settleImages(t);
      await harness.screenshot(t, '20-review-like-hint-$tag');
      await t.ensureVisible(find.byKey(const Key('shooter-review-like-open')));
      await t.tap(find.byKey(const Key('shooter-review-like-open')));
      await t.pumpAndSettle();
      await _settleImages(t);
      expect(find.byKey(const Key('shooter-like-popover')), findsOneWidget);
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '21-review-like-popover-$tag');
      await t.tap(find.byKey(const Key('shooter-like-assign-alex')));
      await t.pumpAndSettle();
      final assign = transport.calls.lastWhere(
        (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'assign',
      );
      expect((assign.$2['candidate_ids'] as List).toSet(), {
        's1',
        's_fold_1',
        's_fold_2',
      });
      expect(find.byKey(const Key('shooter-like-popover')), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('review hint can be dismissed without touching the clip (zh)', (
    t,
  ) async {
    final transport = await _likenessTransport(
      t,
      english: false,
      manualG1: true,
    );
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
    await t.tap(find.byKey(const ValueKey('review-status-must')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('shooter-review-like-dismiss')));
    await t.tap(find.byKey(const Key('shooter-review-like-dismiss')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('shooter-review-like-hint')), findsNothing);
    expect(transport.calls.where((c) => c.$1 == 'edit_shooters'), isEmpty);
  });

  for (final recognized in [false, true]) {
    testWidgets(
      'switching roster says what it means now (recognized=$recognized)',
      (t) async {
        final transport = await _likenessTransport(
          t,
          english: false,
          recognized: recognized,
        );
        transport.rosters = [
          ...transport.rosters,
          {'id': 'fri', 'name': '周五球局', 'members': const <JsonMap>[]},
        ];
        transport.groups = recognized ? transport.groups : const [];
        transport.assignments = recognized ? transport.assignments : const [];
        transport.groupSuggestions = const [];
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
        await t.tap(find.byKey(const Key('shooter-manual-entry')));
        await t.pumpAndSettle();
        await t.tap(find.text('周五球局'));
        await t.pumpAndSettle();
        // Clicking only previews; active roster is unchanged until applying.
        expect(
          transport.calls.where(
            (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'select_roster',
          ),
          isEmpty,
        );
        expect(find.text('切换到「周五球局」'), findsOneWidget);
        await t.tap(find.byKey(const Key('shooter-roster-apply')));
        await t.pumpAndSettle();
        expect(
          find.textContaining(recognized ? '已有分组保持不变' : '不必先识别'),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
      },
    );
  }
}

Future<_TriageTransport> _mixedShortcutTransport(
  WidgetTester t, {
  required bool english,
  bool longHiddenNames = false,
}) async {
  final dir = Directory.systemTemp.createTempSync('bhe-mixed-');
  addTearDown(() => dir.deleteSync(recursive: true));
  final carlPhoto = await _cropPng(t, dir, 'carl', const Color(0xFF3E6B8F));
  final caraPhoto = await _cropPng(t, dir, 'cara', const Color(0xFF8F4E3E));
  final danPhoto = await _cropPng(t, dir, 'dan', const Color(0xFF5D4E8F));
  final eliPhoto = await _cropPng(t, dir, 'eli', const Color(0xFF4E8F7B));
  final anonPhoto = await _cropPng(t, dir, 'u1', const Color(0xFF7A5C3E));
  final pendingPhoto = await _cropPng(
    t,
    dir,
    'pending',
    const Color(0xFF4F7A55),
  );
  final alexName = longHiddenNames
      ? 'Alexandro-With-A-Very-Long-Name-For-Ellipsis'
      : (english ? 'Alex' : '阿力');
  final benName = longHiddenNames
      ? 'Bartholomew-Long-Regular-Name-Check'
      : (english ? 'Ben' : '大本');
  return _TriageTransport(
    candidates: [
      ..._candidates(english: english),
      {
        'id': 'g3',
        'video_id': 'v1',
        'event_time_ms': 18000,
        'default_start_ms': 16000,
        'default_end_ms': 21000,
        'tier': 'must',
        'tier_source': 'algorithm',
        'tier_reason': 'r2_net_motion',
        'review_status': 'included',
        'player_ids': const ['t1'],
        'player_names': [english ? '3PT' : '三分'],
      },
      {
        'id': 'g4',
        'video_id': 'v1',
        'event_time_ms': 32000,
        'default_start_ms': 30000,
        'default_end_ms': 35000,
        'tier': 'must',
        'tier_source': 'algorithm',
        'tier_reason': 'r2_net_motion',
        'review_status': 'included',
        'player_ids': const ['t2'],
        'player_names': [english ? 'Layup' : '上篮'],
      },
      {
        'id': 'g5',
        'video_id': 'v1',
        'event_time_ms': 46000,
        'default_start_ms': 44000,
        'default_end_ms': 49000,
        'tier': 'must',
        'tier_source': 'algorithm',
        'tier_reason': 'r2_net_motion',
        'review_status': 'included',
        'player_ids': const ['t2'],
        'player_names': [english ? 'Layup' : '上篮'],
      },
    ],
    jobState: 'completed',
    rosterId: 'wed',
    rosters: [
      {
        'id': 'wed',
        'name': english ? 'Wednesday Run' : '周三球局',
        'members': [
          {'id': 'alex', 'name': alexName, 'reference_count': 1},
          {'id': 'ben', 'name': benName, 'reference_count': 1},
          {
            'id': 'carl',
            'name': english ? 'Carl' : '老陈',
            'reference_count': 1,
          },
        ],
      },
    ],
    groups: [
      {
        'id': 'carl',
        'name': english ? 'Carl' : '老陈',
        'anonymous': false,
        'candidate_ids': const ['g1'],
      },
      {
        'id': 'cara',
        'name': english ? 'Cara' : '小嘉',
        'anonymous': false,
        'candidate_ids': const ['g2'],
      },
      {
        'id': 'dan',
        'name': english ? 'Dan' : '大丹',
        'anonymous': false,
        'candidate_ids': const ['g3'],
      },
      {
        'id': 'eli',
        'name': english ? 'Eli' : '小易',
        'anonymous': false,
        'candidate_ids': const ['g4'],
      },
      {
        'id': 'u1',
        'name': english ? 'Player 1' : '球员 1',
        'anonymous': true,
        'candidate_ids': const ['g5'],
      },
    ],
    assignments: [
      {
        'candidate_id': 'g1',
        'shooter_id': 'carl',
        'source': 'manual',
        'eligible': true,
        'preview_path': carlPhoto,
      },
      {
        'candidate_id': 'g2',
        'shooter_id': 'cara',
        'source': 'manual',
        'eligible': true,
        'preview_path': caraPhoto,
      },
      {
        'candidate_id': 'g3',
        'shooter_id': 'dan',
        'source': 'manual',
        'eligible': true,
        'preview_path': danPhoto,
      },
      {
        'candidate_id': 'g4',
        'shooter_id': 'eli',
        'source': 'manual',
        'eligible': true,
        'preview_path': eliPhoto,
      },
      {
        'candidate_id': 'g5',
        'shooter_id': 'u1',
        'source': 'auto',
        'eligible': true,
        'preview_path': anonPhoto,
      },
      {
        'candidate_id': 's1',
        'shooter_id': null,
        'source': 'unknown',
        'eligible': true,
        'preview_path': pendingPhoto,
      },
      {
        'candidate_id': 's_fold_1',
        'shooter_id': null,
        'source': 'unknown',
        'eligible': true,
        'preview_path': pendingPhoto,
      },
      {
        'candidate_id': 's_fold_2',
        'shooter_id': null,
        'source': 'unknown',
        'eligible': true,
        'preview_path': pendingPhoto,
      },
    ],
    unsynced: [
      {'id': 'cara', 'name': english ? 'Cara' : '小嘉', 'clip_count': 1},
      {'id': 'dan', 'name': english ? 'Dan' : '大丹', 'clip_count': 1},
      {'id': 'eli', 'name': english ? 'Eli' : '小易', 'clip_count': 1},
    ],
  );
}

IconButton _nudgeButton(WidgetTester t, String id, IconData icon) {
  final row = find.ancestor(
    of: find.byKey(Key('shooter-workspace-group-$id')),
    matching: find.byType(DragTarget<String>),
  );
  return t.widget<IconButton>(
    find.descendant(
      of: row,
      matching: find.widgetWithIcon(IconButton, icon),
    ),
  );
}

void _mixedShortcutTests() {
  for (final english in [false, true]) {
    final lang = english ? 'en' : 'zh';
    final tag = english ? 'en-light' : 'zh-dark';

    testWidgets(
      'mixed roster & guest keys, kept-keys hint, nudge bounds, cross-section guard ($lang)',
      (t) async {
        final transport = await _mixedShortcutTransport(t, english: english);
        final proj = _project(english: english);
        proj.initial = proj.initial.copyWith(candidates: transport.candidates);
        await _openWorkspace(t, transport, english, project: proj);

        // With <= 5 zero-clip regulars, Alex (A/0) and Ben (S/0) stay visible
        // directly in the sidebar and no kept-keys hint is shown.
        expect(find.byKey(const Key('shooter-kept-keys-hint')), findsNothing);
        expect(
          find.byKey(const Key('shooter-workspace-group-alex')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('shooter-workspace-group-ben')),
          findsOneWidget,
        );

        // Key labels on sidebar rows: Carl=D, Cara=F, Dan=G, Eli=Q, u1=none.
        for (final (id, label) in [
          ('alex', 'A'),
          ('ben', 'S'),
          ('carl', 'D'),
          ('cara', 'F'),
          ('dan', 'G'),
          ('eli', 'Q'),
        ]) {
          expect(
            find.descendant(
              of: find.byKey(Key('shooter-workspace-group-$id')),
              matching: find.text(label),
            ),
            findsOneWidget,
          );
        }
        // Regular appears above guests regardless of initial group order.
        final carlY = t
            .getTopLeft(find.byKey(const Key('shooter-workspace-group-carl')))
            .dy;
        final caraY = t
            .getTopLeft(find.byKey(const Key('shooter-workspace-group-cara')))
            .dy;
        final danY = t
            .getTopLeft(find.byKey(const Key('shooter-workspace-group-dan')))
            .dy;
        final eliY = t
            .getTopLeft(find.byKey(const Key('shooter-workspace-group-eli')))
            .dy;
        expect(carlY, lessThan(caraY));
        expect(caraY, lessThan(danY));
        expect(danY, lessThan(eliY));

        // ▲▼ section boundary disabled states (regulars: carl, alex, ben; guests: cara, dan, eli).
        expect(
          _nudgeButton(t, 'carl', Icons.keyboard_arrow_up).onPressed,
          isNull,
        );
        expect(
          _nudgeButton(t, 'carl', Icons.keyboard_arrow_down).onPressed,
          isNotNull,
        );
        expect(
          _nudgeButton(t, 'ben', Icons.keyboard_arrow_up).onPressed,
          isNotNull,
        );
        expect(
          _nudgeButton(t, 'ben', Icons.keyboard_arrow_down).onPressed,
          isNull,
        );
        expect(
          _nudgeButton(t, 'cara', Icons.keyboard_arrow_up).onPressed,
          isNull,
        );
        expect(
          _nudgeButton(t, 'cara', Icons.keyboard_arrow_down).onPressed,
          isNotNull,
        );
        expect(
          _nudgeButton(t, 'dan', Icons.keyboard_arrow_up).onPressed,
          isNotNull,
        );
        expect(
          _nudgeButton(t, 'dan', Icons.keyboard_arrow_down).onPressed,
          isNotNull,
        );
        expect(
          _nudgeButton(t, 'eli', Icons.keyboard_arrow_up).onPressed,
          isNotNull,
        );
        expect(
          _nudgeButton(t, 'eli', Icons.keyboard_arrow_down).onPressed,
          isNull,
        );

        // Check unnamed group nudge buttons are disabled when a roster is active.
        expect(
          _nudgeButton(t, 'u1', Icons.keyboard_arrow_up).onPressed,
          isNull,
        );
        expect(
          _nudgeButton(t, 'u1', Icons.keyboard_arrow_down).onPressed,
          isNull,
        );
        // Verify u1 has no keycap badge.
        for (final keycap in ['A', 'S', 'D', 'F', 'G', 'Q']) {
          expect(
            find.descendant(
              of: find.byKey(const Key('shooter-workspace-group-u1')),
              matching: find.text(keycap),
            ),
            findsNothing,
          );
        }

        // Cross-section drag (Cara -> Carl) is rejected.
        final caraTarget = find.ancestor(
          of: find.byKey(const Key('shooter-workspace-group-cara')),
          matching: find.byType(DragTarget<String>),
        );
        final carlTarget = find.ancestor(
          of: find.byKey(const Key('shooter-workspace-group-carl')),
          matching: find.byType(DragTarget<String>),
        );
        final caraDrag = t.widget<DragTarget<String>>(caraTarget);
        final carlDrag = t.widget<DragTarget<String>>(carlTarget);
        expect(
          carlDrag.onWillAcceptWithDetails!(
            DragTargetDetails<String>(data: 'cara', offset: Offset.zero),
          ),
          isFalse,
        );
        expect(
          caraDrag.onWillAcceptWithDetails!(
            DragTargetDetails<String>(data: 'u1', offset: Offset.zero),
          ),
          isFalse,
        );
        final u1Target = find.ancestor(
          of: find.byKey(const Key('shooter-workspace-group-u1')),
          matching: find.byType(DragTarget<String>),
        );
        expect(
          t.widget<DragTarget<String>>(u1Target).onWillAcceptWithDetails!(
            DragTargetDetails<String>(data: 'cara', offset: Offset.zero),
          ),
          isFalse,
        );
        // Also check anonymous-to-anonymous rejected when roster is selected.
        expect(
          t.widget<DragTarget<String>>(u1Target).onWillAcceptWithDetails!(
            DragTargetDetails<String>(data: 'u2', offset: Offset.zero),
          ),
          isFalse,
        );

        // Wait for images & capture screenshots with fold re-closed? Leave unfolded
        // so reviewers can see regulars, guests, AND unnamed group with no key.
        if (english) _expectNoChinese(t);
        await _settleImages(t);
        await harness.screenshot(t, '07-mixed-shortcuts-$tag'.replaceAll('07-mixed-shortcuts-en-light', '08-mixed-shortcuts-en-light'));

        // Pressing F in workspace assigns selected clip s1 to non-roster guest Cara.
        await t.tap(find.byKey(const Key('shooter-workspace-clip-s1')));
        await t.pumpAndSettle();
        await t.sendKeyEvent(LogicalKeyboardKey.keyF);
        await t.pumpAndSettle();
        final assign = transport.calls.lastWhere(
          (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'assign',
        );
        expect(assign.$2['shooter_id'], 'cara');
        expect(assign.$2['candidate_ids'], ['s1']);

        // Guest IDs never enter persisted roster key map.
        final prefs = await SharedPreferences.getInstance();
        final saved =
            jsonDecode(prefs.getString('bhe.shooter_keys.roster.wed')!) as Map;
        expect(saved.keys.toSet(), {'alex', 'ben', 'carl'});
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('kept-keys hint truncates gracefully with Tooltip when >5 absent regulars', (
    t,
  ) async {
    final transport = await _mixedShortcutTransport(
      t,
      english: true,
      longHiddenNames: true,
    );
    transport.rosters = [
      {
        ...transport.rosters.first,
        'members': [
          ...shooterRows(transport.rosters.first['members']),
          for (var i = 3; i <= 6; i++)
            {'id': 'extra$i', 'name': 'Extra Regular $i', 'reference_count': 0},
        ],
      },
    ];
    await _openWorkspace(t, transport, true);
    expect(
      find.byKey(const Key('shooter-zero-regulars-toggle')),
      findsOneWidget,
    );
    final hintText = t.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('shooter-kept-keys-hint')),
        matching: find.byType(Text),
      ),
    );
    expect(hintText.maxLines, 1);
    expect(hintText.overflow, TextOverflow.ellipsis);
    expect(
      find.byTooltip(
        'Kept keys: '
        'A Alexandro-With-A-Very-Long-Name-For-Ellipsis, '
        'S Bartholomew-Long-Regular-Name-Check, '
        'F Extra Regular 3, G Extra Regular 4, Q Extra Regular 5, W Extra Regular 6',
      ),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('review screen pressing F assigns directly to non-roster guest Cara', (
    t,
  ) async {
    final transport = await _mixedShortcutTransport(t, english: false);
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
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.keyF);
    await t.pumpAndSettle();
    final assign = transport.calls.lastWhere(
      (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'assign',
    );
    expect(assign.$2['shooter_id'], 'cara');
    expect(assign.$2['candidate_ids'], ['s1']);
    expect(t.takeException(), isNull);
  });
}

void _rosterDialogTests() {
  Future<_TriageTransport> rosterTransport({required bool english}) async =>
      _TriageTransport(
        candidates: _candidates(english: english),
        jobState: 'completed',
        rosterId: 'wed',
        rosters: [
          {
            'id': 'wed',
            'name': english ? 'Wednesday Run' : '测试分组',
            'members': [
              {
                'id': 'p1',
                'name': english ? 'Alex' : '老王',
                'reference_count': 2,
              },
              {
                'id': 'p2',
                'name': english ? 'Ben' : '阿强',
                'reference_count': 1,
              },
              {
                'id': 'p3',
                'name': english ? 'Carl' : '小李',
                'reference_count': 1,
              },
              {
                'id': 'p4',
                'name': english ? 'Dan' : '大飞',
                'reference_count': 0,
              },
            ],
          },
          {
            'id': 'fri',
            'name': english ? 'Friday Crew' : '深圳组',
            'members': [
              {
                'id': 'f1',
                'name': english ? 'Owen' : '老于',
                'reference_count': 0,
              },
              {
                'id': 'f2',
                'name': english ? 'Zach' : '老张',
                'reference_count': 0,
              },
            ],
          },
        ],
        groups: [
          {
            'id': 'p1',
            'name': english ? 'Alex' : '老王',
            'anonymous': false,
            'candidate_ids': const ['g1'],
          },
        ],
        assignments: const [
          {
            'candidate_id': 'g1',
            'shooter_id': 'p1',
            'source': 'manual',
            'eligible': true,
          },
        ],
        unsynced: [
          {'id': 'u-new1', 'name': english ? 'Leo' : '小夏', 'clip_count': 2},
          {'id': 'u-new2', 'name': english ? 'Max' : '老姚', 'clip_count': 1},
        ],
      );

  for (final english in [false, true]) {
    final lang = english ? 'en' : 'zh';
    final tag = english ? 'en-light' : 'zh-dark';

    testWidgets(
      'two-column roster dialog preview, search, sync, add, switch ($lang)',
      (t) async {
        final transport = await rosterTransport(english: english);
        await _openWorkspace(t, transport, english);
        await t.tap(find.byKey(const Key('shooter-workspace-roster')));
        await t.pumpAndSettle();

        expect(find.byKey(const Key('shooter-roster-dialog')), findsOneWidget);
        expect(
          find.byKey(const Key('shooter-roster-sync-banner')),
          findsOneWidget,
        );
        // Active roster shows neutral Done button.
        expect(
          find.descendant(
            of: find.byKey(const Key('shooter-roster-apply')),
            matching: find.text(english ? 'Done' : '完成'),
          ),
          findsOneWidget,
        );
        // Member keycaps A/S/D/F visible on the right pane.
        for (final keycap in ['A', 'S', 'D', 'F']) {
          expect(
            find.descendant(
              of: find.byKey(const Key('shooter-roster-dialog')),
              matching: find.text(keycap),
            ),
            findsWidgets,
          );
        }
        if (english) _expectNoChinese(t);
        await harness.screenshot(
          t,
          english
              ? '10-roster-dialog-$tag'
              : '09-roster-dialog-$tag',
        );

        // One-click sync adds unsynced players into the active roster in place.
        await t.tap(find.byKey(const Key('shooter-roster-dialog-sync')));
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('shooter-roster-sync-banner')),
          findsNothing,
        );

        // Search by player name filters left roster list.
        await t.enterText(
          find.byKey(const Key('shooter-roster-search')),
          english ? 'Owen' : '老于',
        );
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('shooter-roster-item-wed')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('shooter-roster-item-fri')),
          findsOneWidget,
        );

        // Tap non-active roster: previews only, does NOT close or switch.
        await t.tap(find.byKey(const Key('shooter-roster-item-fri')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('shooter-roster-dialog')), findsOneWidget);
        expect(
          transport.calls.where(
            (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'select_roster',
          ),
          isEmpty,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('shooter-roster-apply')),
            matching: find.text(
              english ? 'Switch to “Friday Crew”' : '切换到「深圳组」',
            ),
          ),
          findsOneWidget,
        );

        // Adding a duplicate member shows inline error.
        await t.enterText(
          find.byKey(const Key('shooter-roster-add-input')),
          english ? 'Owen' : '老于',
        );
        await t.tap(find.byKey(const Key('shooter-roster-add-button')));
        await t.pumpAndSettle();
        expect(
          find.text(
            english ? '“Owen” is already in this roster.' : '「老于」已经在这个名单里了',
          ),
          findsOneWidget,
        );

        // Adding a new member directly appends to non-active roster without switching.
        await t.enterText(
          find.byKey(const Key('shooter-roster-add-input')),
          english ? 'Nora' : '老谢',
        );
        await t.tap(find.byKey(const Key('shooter-roster-add-button')));
        await t.pumpAndSettle();
        expect(
          transport.calls.any(
            (c) =>
                c.$1 == 'edit_shooters' &&
                c.$2['op'] == 'add_roster_member' &&
                c.$2['roster_id'] == 'fri' &&
                c.$2['name'] == (english ? 'Nora' : '老谢'),
          ),
          isTrue,
        );
        expect(transport.rosterId, 'wed');

        // Confirm switching applies select_roster for 'fri'.
        await t.tap(find.byKey(const Key('shooter-roster-apply')));
        await t.pumpAndSettle();
        expect(transport.rosterId, 'fri');
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('roster dialog switches to no roster and fits narrow windows', (
    t,
  ) async {
    final transport = await rosterTransport(english: false);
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
    await t.tap(find.byKey(const Key('shooter-show-groups')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('shooter-workspace-roster')));
    await t.pumpAndSettle();

    // Resize to a narrow window while the dialog is open to verify stacked layout.
    final errors = <FlutterErrorDetails>[];
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d);
    t.view.physicalSize = const Size(500, 640);
    t.view.devicePixelRatio = 1.0;
    addTearDown(() {
      FlutterError.onError = prevOnError;
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
    });
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('shooter-roster-item-none')));
    await t.pumpAndSettle();
    expect(find.text('本场不套用名单'), findsOneWidget);
    await t.tap(find.byKey(const Key('shooter-roster-apply')));
    await t.pumpAndSettle();
    FlutterError.onError = prevOnError;
    expect(transport.rosterId, isNull);
    final dialogOverflows = [
      for (final e in errors)
        if (e.toString().contains('shooter_roster_dialog.dart')) e.toString(),
    ];
    expect(dialogOverflows, isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('11-13 screenshots, input height parity, zero-clip collapse, and rerun full', (
    t,
  ) async {
    final dir = Directory.systemTemp.createTempSync('bhe-v3-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final refPhoto = await _cropPng(t, dir, 'gray', const Color(0xFF546E7A));

    // Screenshot 11: roster dialog with equal 36px input/+Add button + reference photo after sync.
    final t11 = await rosterTransport(english: false);
    t11.rosters = [
      {
        'id': 'wed',
        'name': '测试分组',
        'members': [
          {
            'id': 'p1',
            'name': '灰色',
            'reference_count': 1,
            'reference_path': refPhoto,
            'references': [
              {'project_id': 'p-triage', 'candidate_id': 'g1', 'path': refPhoto},
            ],
          },
          {'id': 'p2', 'name': '阿强', 'reference_count': 0},
        ],
      },
    ];
    t11.groups = [
      {'id': 'p1', 'name': '灰色', 'anonymous': false, 'candidate_ids': const ['g1']},
    ];
    t11.unsynced = const [];
    await _openWorkspace(t, t11, false);
    await t.tap(find.byKey(const Key('shooter-workspace-roster')));
    await t.pumpAndSettle();
    await _settleImages(t);
    final inputSize = t.getSize(find.byKey(const Key('shooter-roster-add-input')));
    final addBtnSize = t.getSize(find.byKey(const Key('shooter-roster-add-button')));
    expect(inputSize.height, addBtnSize.height);
    await harness.screenshot(t, '11-roster-input-aligned-zh-dark');
    await t.tap(find.byKey(const Key('shooter-roster-close')));
    await t.pumpAndSettle();

    // Screenshot 12: <=5 zero-clip regulars always visible in sidebar, single 灰色.
    final t12 = await rosterTransport(english: false);
    t12.rosters = [
      {
        'id': 'wed',
        'name': '周三球局',
        'members': [
          {'id': 'p1', 'name': '灰色', 'reference_count': 1},
          {'id': 'p2', 'name': '阿强', 'reference_count': 0},
          {'id': 'p3', 'name': '小李', 'reference_count': 0},
          {'id': 'p4', 'name': '大飞', 'reference_count': 0},
        ],
      },
    ];
    t12.groups = [
      {'id': 'p1', 'name': '灰色', 'anonymous': false, 'candidate_ids': const ['g1']},
    ];
    t12.unsynced = const [];
    await _openWorkspace(t, t12, false);
    expect(find.byKey(const Key('shooter-workspace-group-p1')), findsOneWidget);
    expect(find.text('灰色'), findsOneWidget);
    for (final id in ['p2', 'p3', 'p4']) {
      expect(find.byKey(Key('shooter-workspace-group-$id')), findsOneWidget);
    }
    expect(find.byKey(const Key('shooter-zero-regulars-toggle')), findsNothing);
    expect(find.byKey(const Key('shooter-kept-keys-hint')), findsNothing);
    await harness.screenshot(t, '12-sidebar-zero-clip-regulars-zh-dark');

    // Screenshot 13: >5 zero-clip regulars collapsed (en-light) + workspace rerun menu visible.
    final t13 = await rosterTransport(english: true);
    t13.rosters = [
      {
        'id': 'wed',
        'name': 'Wednesday Run',
        'members': [
          {'id': 'p1', 'name': 'Alex', 'reference_count': 1},
          for (var i = 2; i <= 7; i++)
            {'id': 'p$i', 'name': 'Regular $i', 'reference_count': 0},
        ],
      },
    ];
    t13.groups = [
      {'id': 'p1', 'name': 'Alex', 'anonymous': false, 'candidate_ids': const ['g1']},
    ];
    t13.unsynced = const [];
    await _openWorkspace(t, t13, true);
    expect(find.byKey(const Key('shooter-zero-regulars-toggle')), findsOneWidget);
    expect(find.byKey(const Key('shooter-workspace-group-p2')), findsNothing);
    expect(find.byKey(const Key('shooter-kept-keys-hint')), findsOneWidget);
    await t.tap(find.byKey(const Key('shooter-workspace-more')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('shooter-rerun')), findsOneWidget);
    expect(find.byKey(const Key('shooter-rerun-full')), findsOneWidget);
    _expectNoChinese(t);
    await harness.screenshot(t, '13-sidebar-zero-clip-collapsed-en-light');

    // Expanding the toggle reveals the 6 absent regulars.
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('shooter-zero-regulars-toggle')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('shooter-workspace-group-p2')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('NO_SHOOTER_CANDIDATES renders friendly message and review toolbar supports full rerun', (
    t,
  ) async {
    final transport = await rosterTransport(english: false);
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
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('shooter-options')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('shooter-toolbar-rerun')), findsOneWidget);
    expect(find.byKey(const Key('shooter-toolbar-rerun-full')), findsOneWidget);
    await t.tap(find.byKey(const Key('shooter-toolbar-rerun-full')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('shooter-rerun-confirm')));
    await t.pumpAndSettle();
    final rerun = transport.calls.lastWhere(
      (c) => c.$1 == 'start_shooter_grouping',
    );
    expect(rerun.$2['force_full'], isTrue);

    // Verify raw NO_SHOOTER_CANDIDATES error code is never displayed directly.
    final errTransport = _ErrorShooterTransport(candidates: _candidates(english: false));
    await harness.pump(
      t,
      _project(english: false),
      session: _session(errTransport),
      size: _size,
      locale: const Locale('zh'),
      brightness: Brightness.dark,
      reviewScreen: ReviewScreen(
        playbackPlayer: Player(platformPlayer: MemoryPlayback()),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('NO_SHOOTER_CANDIDATES'), findsNothing);
    expect(find.textContaining('当前项目还没有可识别的进球或疑似片段'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}

class _ErrorShooterTransport extends _TriageTransport {
  _ErrorShooterTransport({required super.candidates});

  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    if (command == 'get_latest_job') {
      return {
        'job': {
          'id': 'job-err',
          'state': 'failed',
          'error_code': 'NO_SHOOTER_CANDIDATES',
          'error_message': 'NO_SHOOTER_CANDIDATES: 没有可识别的候选片段',
        },
      };
    }
    return super.request(command, payload);
  }
}
