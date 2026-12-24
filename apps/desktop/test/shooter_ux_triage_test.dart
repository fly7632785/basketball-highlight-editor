import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/features/review/review_screen.dart';
import 'package:desktop/features/review/tier_selection.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/providers/shooter_grouping.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderContainer;
import 'package:go_router/go_router.dart' show GoRouter;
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
    this.scope,
    this.rosterId,
    this.rosters = const [],
    this.groups = const [],
    this.assignments = const [],
    this.groupSuggestions = const [],
    this.unsynced = const [],
  });

  final List<JsonMap> candidates;
  double? jobProgress;
  String? jobState;
  String? scope;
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
    if (scope != null) 'scope': scope,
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
      case 'get_job':
        return {
          'job': jobState == null
              ? null
              : {
                  'id': 'job-1',
                  'state': jobState,
                  if (jobProgress != null) 'progress': jobProgress,
                },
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
        } else if (op == 'remember_group') {
          final sid = payload['shooter_id'] as String;
          final target = (payload['existing_member_id'] as String?) ?? sid;
          final moved = <String>[
            for (final a in assignments)
              if (a['shooter_id'] == sid) a['candidate_id'] as String,
          ];
          assignments = [
            for (final a in assignments)
              if (a['shooter_id'] == sid)
                {...a, 'shooter_id': target, 'source': 'manual'}
              else
                a,
          ];
          if (target != sid) {
            groups = [
              for (final g in groups)
                if (g['id'] != sid && g['id'] != target) g,
              {
                'id': target,
                'name': payload['name'],
                'anonymous': false,
                'candidate_ids': moved,
              },
            ];
          }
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

List<JsonMap> _candidates({
  required bool english,
  bool foldLowEvidence = true,
}) => [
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
    'likely_miss': foldLowEvidence,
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
    'likely_miss': foldLowEvidence,
    'player_ids': const <String>[],
    'player_names': const <String>[],
  },
];

harness.FakeProject _project({
  required bool english,
  bool foldLowEvidence = true,
}) {
  final cands = _candidates(english: english, foldLowEvidence: foldLowEvidence);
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
        find.text(english ? 'Auto-ID' : '自动识别'),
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
      // No roster and no recognition yet: the clip row already offers the
      // shooter button, so a one-off game can be marked right away.
      expect(
        find.byKey(const ValueKey('candidate-shooter-g1')),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('shooter-manual-entry')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-roster-create')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('shooter-roster-name')), 'ceshi');
      await t.pump();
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
  _sidebarAndFlowTests();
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
      await _openWorkspace(
        t,
        transport,
        english,
        project: _project(english: english, foldLowEvidence: false),
      );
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
      await _openWorkspace(
        t,
        transport,
        english,
        project: _project(english: english, foldLowEvidence: false),
      );
      await t.tap(find.byKey(const Key('shooter-like-dismiss')));
      await t.pumpAndSettle();
      // With <= 5 zero-clip regulars, Ben stays visible directly in the sidebar.
      expect(
        find.byKey(const Key('shooter-workspace-group-ben')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('shooter-roster-hidden-hint')), findsNothing);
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
        _project(english: english, foldLowEvidence: false),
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
      _project(english: false, foldLowEvidence: false),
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
          find.textContaining(recognized ? '手动标好的片段已保留' : '不必先识别'),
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
          {'id': 'carl', 'name': english ? 'Carl' : '老陈', 'reference_count': 1},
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

/// Group rows of the workspace sidebar from top to bottom.
List<String> _sidebarOrder(WidgetTester t) {
  const prefix = 'shooter-workspace-group-';
  final rows = <(double, String)>[];
  final matches = find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(prefix),
  );
  for (final element in matches.evaluate()) {
    final id = (element.widget.key! as ValueKey<String>).value.substring(
      prefix.length,
    );
    rows.add((t.getTopLeft(find.byWidget(element.widget)).dy, id));
  }
  rows.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final row in rows) row.$2];
}

void _mixedShortcutTests() {
  for (final english in [false, true]) {
    final lang = english ? 'en' : 'zh';
    final tag = english ? 'en-light' : 'zh-dark';

    testWidgets(
      'mixed roster & guest keys, fixed row order, drag reorder, cross-section guard ($lang)',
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

        // The sidebar order is the key order: regulars A→S→D, then this game's
        // other named players F→G→Q, then unnamed groups without keys.
        expect(_sidebarOrder(t), [
          'pending',
          'alex',
          'ben',
          'carl',
          'cara',
          'dan',
          'eli',
          'u1',
        ]);
        // No permanent = or ▲▼ icons; only rows that can be dragged carry the
        // (hover-only) grip, and unnamed groups never do.
        expect(find.byIcon(Icons.keyboard_arrow_up), findsNothing);
        expect(find.byIcon(Icons.keyboard_arrow_down), findsNothing);
        expect(find.byIcon(Icons.drag_handle), findsNothing);
        for (final id in ['alex', 'ben', 'carl', 'cara', 'dan', 'eli']) {
          expect(
            find.descendant(
              of: find.byKey(Key('shooter-workspace-group-$id')),
              matching: find.byIcon(Icons.drag_indicator),
            ),
            findsOneWidget,
            reason: id,
          );
        }
        expect(
          find.descendant(
            of: find.byKey(const Key('shooter-workspace-group-u1')),
            matching: find.byIcon(Icons.drag_indicator),
          ),
          findsNothing,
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
        await harness.screenshot(
          t,
          '07-mixed-shortcuts-$tag'.replaceAll(
            '07-mixed-shortcuts-en-light',
            '08-mixed-shortcuts-en-light',
          ),
        );

        // Dropping Alex on Carl reorders the regulars and the keys follow.
        final carlRow = find.ancestor(
          of: find.byKey(const Key('shooter-workspace-group-carl')),
          matching: find.byType(DragTarget<String>),
        );
        t.widget<DragTarget<String>>(carlRow).onAcceptWithDetails!(
          DragTargetDetails<String>(data: 'alex', offset: Offset.zero),
        );
        await t.pumpAndSettle();
        expect(_sidebarOrder(t), [
          'pending',
          'ben',
          'carl',
          'alex',
          'cara',
          'dan',
          'eli',
          'u1',
        ]);
        for (final (id, label) in [
          ('ben', 'A'),
          ('carl', 'S'),
          ('alex', 'D'),
        ]) {
          expect(
            find.descendant(
              of: find.byKey(Key('shooter-workspace-group-$id')),
              matching: find.text(label),
            ),
            findsOneWidget,
            reason: id,
          );
        }
        final savedOrder = (await SharedPreferences.getInstance())
            .getStringList('bhe.shooter_order.roster.wed')!;
        expect(savedOrder.take(3), ['ben', 'carl', 'alex']);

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

  testWidgets(
    'kept-keys hint truncates gracefully with Tooltip when >5 absent regulars',
    (t) async {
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
              {
                'id': 'extra$i',
                'name': 'Extra Regular $i',
                'reference_count': 0,
              },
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
    },
  );

  testWidgets(
    'review screen pressing F assigns directly to non-roster guest Cara',
    (t) async {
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
    },
  );
}

void _rosterDialogTests() {
  Future<_TriageTransport> rosterTransport({
    required bool english,
  }) async => _TriageTransport(
    candidates: _candidates(english: english),
    jobState: 'completed',
    rosterId: 'wed',
    rosters: [
      {
        'id': 'wed',
        'name': english ? 'Wednesday Run' : '测试分组',
        'members': [
          {'id': 'p1', 'name': english ? 'Alex' : '老王', 'reference_count': 2},
          {'id': 'p2', 'name': english ? 'Ben' : '阿强', 'reference_count': 1},
          {'id': 'p3', 'name': english ? 'Carl' : '小李', 'reference_count': 1},
          {'id': 'p4', 'name': english ? 'Dan' : '大飞', 'reference_count': 0},
        ],
      },
      {
        'id': 'fri',
        'name': english ? 'Friday Crew' : '深圳组',
        'members': [
          {'id': 'f1', 'name': english ? 'Owen' : '老于', 'reference_count': 0},
          {'id': 'f2', 'name': english ? 'Zach' : '老张', 'reference_count': 0},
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
          english ? '10-roster-dialog-$tag' : '09-roster-dialog-$tag',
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
        expect(find.byKey(const Key('shooter-roster-item-wed')), findsNothing);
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

  testWidgets(
    '11-13 screenshots, input height parity, zero-clip collapse, and rerun full',
    (t) async {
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
                {
                  'project_id': 'p-triage',
                  'candidate_id': 'g1',
                  'path': refPhoto,
                },
              ],
            },
            {'id': 'p2', 'name': '阿强', 'reference_count': 0},
          ],
        },
      ];
      t11.groups = [
        {
          'id': 'p1',
          'name': '灰色',
          'anonymous': false,
          'candidate_ids': const ['g1'],
        },
      ];
      t11.unsynced = const [];
      await _openWorkspace(t, t11, false);
      await t.tap(find.byKey(const Key('shooter-workspace-roster')));
      await t.pumpAndSettle();
      await _settleImages(t);
      final inputSize = t.getSize(
        find.byKey(const Key('shooter-roster-add-input')),
      );
      final addBtnSize = t.getSize(
        find.byKey(const Key('shooter-roster-add-button')),
      );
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
        {
          'id': 'p1',
          'name': '灰色',
          'anonymous': false,
          'candidate_ids': const ['g1'],
        },
      ];
      t12.unsynced = const [];
      await _openWorkspace(t, t12, false);
      expect(
        find.byKey(const Key('shooter-workspace-group-p1')),
        findsOneWidget,
      );
      expect(find.text('灰色'), findsOneWidget);
      for (final id in ['p2', 'p3', 'p4']) {
        expect(find.byKey(Key('shooter-workspace-group-$id')), findsOneWidget);
      }
      expect(
        find.byKey(const Key('shooter-zero-regulars-toggle')),
        findsNothing,
      );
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
        {
          'id': 'p1',
          'name': 'Alex',
          'anonymous': false,
          'candidate_ids': const ['g1'],
        },
      ];
      t13.unsynced = const [];
      await _openWorkspace(t, t13, true);
      expect(
        find.byKey(const Key('shooter-zero-regulars-toggle')),
        findsOneWidget,
      );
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
      expect(
        find.byKey(const Key('shooter-workspace-group-p2')),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'NO_SHOOTER_CANDIDATES renders friendly message and review toolbar supports full rerun',
    (t) async {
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
      expect(
        find.byKey(const Key('shooter-toolbar-rerun-full')),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('shooter-toolbar-rerun-full')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-rerun-confirm')));
      await t.pumpAndSettle();
      final rerun = transport.calls.lastWhere(
        (c) => c.$1 == 'start_shooter_grouping',
      );
      expect(rerun.$2['force_full'], isTrue);

      // Verify raw NO_SHOOTER_CANDIDATES error code is never displayed directly.
      final errTransport = _ErrorShooterTransport(
        candidates: _candidates(english: false),
      );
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
    },
  );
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

// ---------------------------------------------------------------------------
// 0.1.20: fixed sidebar order and the A1-A9 flow fixes.
// ---------------------------------------------------------------------------

Future<({GoRouter router, ProviderContainer container})> _pumpReview(
  WidgetTester t,
  _TriageTransport transport,
  bool english, {
  Size? size,
  String path = '/review',
}) => harness.pump(
  t,
  _project(english: english),
  session: _session(transport),
  size: size ?? _size,
  locale: Locale(english ? 'en' : 'zh'),
  brightness: english ? Brightness.light : Brightness.dark,
  path: path,
  reviewScreen: ReviewScreen(
    playbackPlayer: Player(platformPlayer: MemoryPlayback()),
  ),
);

/// Unmounts the page and lets the job poller's last timer fire.
Future<void> _unmount(WidgetTester t, _TriageTransport transport) async {
  transport.jobState = 'completed';
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 2));
  await t.pumpAndSettle();
}

Finder _row(String id) => find.byKey(Key('shooter-workspace-group-$id'));

void _sidebarAndFlowTests() {
  for (final english in [false, true]) {
    final lang = english ? 'en' : 'zh';
    final tag = english ? 'en-light' : 'zh-dark';
    final cara = english ? 'Cara' : '小嘉';
    final alex = english ? 'Alex' : '阿力';

    testWidgets('selecting rows never moves any row and keeps the 0 ($lang)', (
      t,
    ) async {
      final transport = await _mixedShortcutTransport(t, english: english);
      await _openWorkspace(t, transport, english);
      final order = _sidebarOrder(t);
      expect(order, [
        'pending',
        'alex',
        'ben',
        'carl',
        'cara',
        'dan',
        'eli',
        'u1',
      ]);
      final tops = {for (final id in order) id: t.getTopLeft(_row(id)).dy};
      for (final id in [
        'ben',
        'alex',
        'carl',
        'cara',
        'pending',
        'u1',
        'ben',
      ]) {
        await t.tap(_row(id));
        await t.pumpAndSettle();
        expect(_sidebarOrder(t), order, reason: 'after selecting $id');
        for (final other in order) {
          expect(
            t.getTopLeft(_row(other)).dy,
            tops[other],
            reason: '$other moved after selecting $id',
          );
        }
        if (id == 'ben' || id == 'alex') {
          expect(
            find.descendant(of: _row(id), matching: find.text('0')),
            findsOneWidget,
            reason: 'the 0 of $id must stay visible while it is selected',
          );
        }
      }
      // Every row is one full-width bar: its name and count sit inside it.
      final width = t.getSize(_row('ben')).width;
      for (final id in order) {
        expect(t.getSize(_row(id)).width, width, reason: id);
      }
      await t.tap(_row(english ? 'alex' : 'ben'));
      await t.pumpAndSettle();
      await _settleImages(t);
      if (english) _expectNoChinese(t);
      await harness.screenshot(
        t,
        english
            ? '15-sidebar-redesign-en-light'
            : '14-sidebar-redesign-zh-dark',
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('renaming into an existing name asks to merge ($lang)', (
      t,
    ) async {
      final transport = await _mixedShortcutTransport(t, english: english);
      await _openWorkspace(t, transport, english);
      final nameField = find.byKey(const Key('shooter-workspace-name'));
      final save = find.widgetWithText(TextButton, english ? 'Save' : '保存');
      Iterable<JsonMap> edits(String op) => [
        for (final c in transport.calls)
          if (c.$1 == 'edit_shooters' && c.$2['op'] == op) c.$2,
      ];

      await t.tap(_row('u1'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-workspace-rename')));
      await t.pumpAndSettle();
      await t.enterText(nameField, cara);
      await t.pumpAndSettle();
      await t.tap(save);
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('shooter-merge-rename-confirm')),
        findsOneWidget,
      );
      expect(
        find.text(english ? 'Merge into existing “Cara”?' : '合并到已有的「小嘉」？'),
        findsOneWidget,
      );
      if (english) _expectNoChinese(t);
      // Backing out keeps the form open and writes nothing.
      await t.tap(find.byKey(const Key('shooter-merge-rename-cancel')));
      await t.pumpAndSettle();
      expect(nameField, findsOneWidget);
      expect(edits('rename'), isEmpty);
      expect(edits('assign'), isEmpty);

      await t.tap(save);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-merge-rename-confirm')));
      await t.pumpAndSettle();
      final merge = edits('assign').single;
      expect(merge['group_id'], 'u1');
      expect(merge['shooter_id'], 'cara');
      expect(edits('rename'), isEmpty);
      expect(nameField, findsNothing);

      // A roster regular counts as an existing name too.
      await t.tap(_row('u1'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-workspace-rename')));
      await t.pumpAndSettle();
      await t.enterText(nameField, alex);
      // The unnamed group opens blank, so Save enables on the frame after typing.
      await t.pumpAndSettle();
      await t.tap(save);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-merge-rename-confirm')));
      await t.pumpAndSettle();
      expect(edits('assign').last['shooter_id'], 'alex');

      // A new name is a plain rename.
      await t.tap(_row('u1'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-workspace-rename')));
      await t.pumpAndSettle();
      await t.enterText(nameField, 'Zed');
      await t.pumpAndSettle();
      await t.tap(save);
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('shooter-merge-rename-confirm')),
        findsNothing,
      );
      expect(edits('rename').single['name'], 'Zed');
      expect(t.takeException(), isNull);
    });

    testWidgets('renaming opens blank for an unnamed group ($lang)', (t) async {
      final transport = await _mixedShortcutTransport(t, english: english);
      await _openWorkspace(t, transport, english);
      final nameField = find.byKey(const Key('shooter-workspace-name'));
      TextField field() => t.widget<TextField>(nameField);

      await t.tap(_row('u1'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-workspace-rename')));
      await t.pumpAndSettle();
      // The 球员 N label is a placeholder: the field opens empty and focused.
      expect(field().controller!.text, isEmpty);
      expect(
        find.text(english ? 'Enter player name...' : '输入球友名字...'),
        findsOneWidget,
      );
      expect(field().autofocus, isTrue);
      expect(
        t
            .widget<EditableText>(
              find.descendant(
                of: nameField,
                matching: find.byType(EditableText),
              ),
            )
            .focusNode
            .hasFocus,
        isTrue,
      );
      await harness.screenshot(t, '20-rename-blank-$tag');

      // Enter on the empty field cancels instead of saving the placeholder.
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(nameField, findsNothing);
      expect(
        transport.calls.any(
          (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'rename',
        ),
        isFalse,
      );
      expect(
        find.descendant(
          of: _row('u1'),
          matching: find.text(english ? 'Player 1' : '球员 1'),
        ),
        findsOneWidget,
      );

      // A named player opens with the current name selected for overwriting.
      await t.tap(_row('carl'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-workspace-rename')));
      await t.pumpAndSettle();
      final name = english ? 'Carl' : '老陈';
      expect(field().controller!.text, name);
      expect(field().controller!.selection, TextSelection(
        baseOffset: 0,
        extentOffset: name.length,
      ));
      expect(field().autofocus, isTrue);
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '21-rename-named-$tag');
      expect(t.takeException(), isNull);
    });

    testWidgets('unnamed groups are named by their jersey color ($lang)', (
      t,
    ) async {
      final transport = await _mixedShortcutTransport(t, english: english);
      transport.groups = [
        for (final group in transport.groups)
          if (group['id'] == 'u1') {...group, 'shirt_color': 'black'} else group,
        {
          'id': 'u2',
          'name': '球员 2',
          'anonymous': true,
          'shirt_color': 'black',
          'candidate_ids': const ['s1', 's_fold_1'],
        },
        {
          'id': 'u3',
          'name': '球员 3',
          'anonymous': true,
          'shirt_color': 'blue',
          'candidate_ids': const ['s_fold_2'],
        },
        // Recognition from an older version recorded no color.
        {
          'id': 'u4',
          'name': '球员 4',
          'anonymous': true,
          'candidate_ids': const [],
        },
      ];
      transport.assignments = [
        for (final row in transport.assignments)
          if (row['candidate_id'] == 's1')
            {...row, 'shooter_id': 'u2', 'source': 'auto'}
          else if (row['candidate_id'] == 's_fold_1')
            {...row, 'shooter_id': 'u2', 'source': 'auto'}
          else if (row['candidate_id'] == 's_fold_2')
            {...row, 'shooter_id': 'u3', 'source': 'auto'}
          else
            row,
      ];
      await _openWorkspace(t, transport, english);

      Finder label(String id, String text) =>
          find.descendant(of: _row(id), matching: find.text(text));
      // Same color counts from 1 in sidebar order; the most clips comes first.
      expect(label('u2', english ? 'Black 1' : '黑衣 1'), findsOneWidget);
      expect(label('u1', english ? 'Black 2' : '黑衣 2'), findsOneWidget);
      expect(label('u3', english ? 'Blue 1' : '蓝衣 1'), findsOneWidget);
      expect(label('u4', english ? 'Player 4' : '球员 4'), findsOneWidget);

      // The workspace header uses the same name as the row.
      await t.tap(_row('u3'));
      await t.pumpAndSettle();
      expect(find.text(english ? 'Blue 1' : '蓝衣 1'), findsWidgets);
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '22-shirt-color-names-$tag');
      expect(t.takeException(), isNull);
    });

    testWidgets('saves the game as a roster from the header ($lang)', (
      t,
    ) async {
      final transport = await _mixedShortcutTransport(t, english: english);
      transport.rosters = const [];
      transport.rosterId = null;
      transport.unsynced = const [];
      await _openWorkspace(t, transport, english);
      final save = find.byKey(const Key('shooter-save-current-as-roster'));
      expect(save, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('shooter-workspace-roster')),
          matching: find.text(
            english ? 'Game roster · No roster' : '本场名单 · 不选名单',
          ),
        ),
        findsOneWidget,
      );
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '23-save-roster-entry-$tag');

      await t.tap(save);
      await t.pumpAndSettle();
      final name = english ? 'Monday Run' : '周一球局';
      await t.enterText(find.byKey(const Key('shooter-roster-name')), name);
      await t.pump();
      await t.tap(find.byKey(const Key('shooter-roster-create-confirm')));
      await t.pumpAndSettle();
      final created = transport.calls.where(
        (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'create_roster',
      );
      expect(created.single.$2['from_current_named'], isTrue);
      expect(created.single.$2['name'], name);
      expect(
        find.text(
          english
              ? "Saved as “Monday Run” with this game's named players."
              : '已存为「周一球局」，本场已命名球友都在里面了。',
        ),
        findsOneWidget,
      );
      // The roster now exists, so the one-click save is gone.
      expect(save, findsNothing);
      await harness.screenshot(t, '24-save-roster-saved-$tag');
      expect(t.takeException(), isNull);
    });

    testWidgets('no one-click roster save while everyone is still unnamed ($lang)', (
      t,
    ) async {
      final transport = await _likenessTransport(t, english: english);
      transport.rosters = const [];
      transport.rosterId = null;
      transport.unsynced = const [];
      transport.groups = [
        {
          'id': 'u1',
          'name': '球员 1',
          'anonymous': true,
          'candidate_ids': const ['g2'],
        },
      ];
      await _openWorkspace(t, transport, english);
      expect(
        find.byKey(const Key('shooter-save-current-as-roster')),
        findsNothing,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('review chip and export filter share the jersey name ($lang)', (
      t,
    ) async {
      final transport = await _likenessTransport(t, english: english);
      // The unnamed group owns the clip the review screen opens on.
      transport.groups = [
        for (final group in transport.groups)
          if (group['id'] == 'u1')
            {...group, 'shirt_color': 'black', 'candidate_ids': const ['s1']}
          else
            group,
      ];
      transport.assignments = [
        for (final row in transport.assignments)
          if (row['candidate_id'] == 's1')
            {...row, 'shooter_id': 'u1', 'source': 'auto'}
          else
            row,
      ];
      final jersey = english ? 'Black 1' : '黑衣 1';
      final placeholder = english ? 'Player 1' : '球员 1';

      await _pumpReview(t, transport, english);
      final chip = find.byKey(const ValueKey('candidate-shooter-s1'));
      expect(
        find.descendant(of: chip, matching: find.text(jersey)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: chip, matching: find.text(placeholder)),
        findsNothing,
      );
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '25-jersey-name-review-$tag');
      await t.pumpWidget(const SizedBox());

      transport.jobState = 'completed';
      await _pumpReview(t, transport, english, path: '/export');
      await t.tap(find.byKey(const Key('shooter-export-scope')));
      await t.pumpAndSettle();
      final filter = find.byKey(const ValueKey('export-person-u1'));
      expect(filter, findsOneWidget);
      expect(
        find.descendant(of: filter, matching: find.text(jersey)),
        findsOneWidget,
      );
      expect(find.text(placeholder), findsNothing);
      if (english) _expectNoChinese(t);
      await harness.screenshot(t, '26-jersey-name-export-$tag');
      expect(t.takeException(), isNull);
    });

    testWidgets(
      'per-shooter export starts at goals, warns about pending clips ($lang)',
      (t) async {
        final transport = await _mixedShortcutTransport(t, english: english);
        final app = await _pumpReview(t, transport, english, path: '/export');
        await t.tap(find.byKey(const Key('shooter-export-scope')));
        await t.pumpAndSettle();
        bool selected(String tier) =>
            t.widget<FilterChip>(find.byKey(Key('export-tier-$tier'))).selected;
        expect(selected('must'), isTrue);
        expect(selected('suspect'), isFalse);
        expect(
          find.byKey(const Key('export-shooter-pending-notice')),
          findsNothing,
        );

        await t.tap(find.byKey(const Key('export-tier-suspect')));
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('export-shooter-pending-notice')),
          findsOneWidget,
        );
        expect(
          find.text(
            english
                ? '1 more clip is unidentified and will not be exported'
                : '另有 1 段待辨认，不会导出',
          ),
          findsOneWidget,
        );
        if (english) _expectNoChinese(t);
        await t.tap(find.byKey(const Key('export-shooter-organize')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('shooter-workspace-page')), findsOneWidget);
        expect(app.container.read(shooterOpenWorkspaceProvider), isFalse);
        expect(t.takeException(), isNull);
      },
    );

    testWidgets(
      'failed and cancelled runs keep manual marking and old groups ($lang)',
      (t) async {
        // Failed first run: no results, but the manual route stays open.
        final failed = _TriageTransport(
          candidates: _candidates(english: english),
          jobState: 'failed',
        );
        await _pumpReview(t, failed, english);
        expect(find.byKey(const Key('shooter-manual-entry')), findsOneWidget);
        expect(find.byKey(const Key('shooter-start')), findsOneWidget);
        await t.pumpWidget(const SizedBox());

        // Cancelled re-run with earlier groups: they stay one click away.
        final cancelled = await _mixedShortcutTransport(t, english: english);
        cancelled.jobState = 'cancelled';
        await _pumpReview(t, cancelled, english);
        expect(
          find.text(
            english
                ? 'Recognition cancelled. Your earlier groups are kept.'
                : '识别已取消，之前的分组仍保留',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('shooter-manual-entry')), findsOneWidget);
        await t.tap(find.byKey(const Key('shooter-show-groups')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('shooter-workspace-page')), findsOneWidget);
        await t.pumpWidget(const SizedBox());

        // Cancelled first run: nothing to show, so only the retry is offered.
        final empty = _TriageTransport(
          candidates: _candidates(english: english),
          jobState: 'cancelled',
        );
        await _pumpReview(t, empty, english);
        expect(
          find.text(english ? 'Recognition cancelled' : '识别已取消'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('shooter-show-groups')), findsNothing);
        expect(find.byKey(const Key('shooter-start')), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );

    testWidgets(
      'toolbar shows the game roster and opens the roster dialog ($lang)',
      (t) async {
        final transport = await _mixedShortcutTransport(t, english: english);
        await _pumpReview(t, transport, english);
        final chip = find.byKey(const Key('shooter-toolbar-roster-chip'));
        expect(
          find.descendant(
            of: chip,
            matching: find.text(
              english ? 'Roster · Wednesday Run' : '名单 · 周三球局',
            ),
          ),
          findsOneWidget,
        );
        await t.tap(chip);
        await t.pumpAndSettle();
        expect(find.byKey(const Key('shooter-roster-dialog')), findsOneWidget);
        await t.tap(find.byKey(const Key('shooter-roster-close')));
        await t.pumpAndSettle();
        await t.pumpWidget(const SizedBox());

        final bare = _TriageTransport(
          candidates: _candidates(english: english),
        );
        await _pumpReview(t, bare, english);
        expect(
          find.descendant(
            of: find.byKey(const Key('shooter-toolbar-roster-chip')),
            matching: find.text(english ? 'Pick roster' : '选名单'),
          ),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
      },
    );

    testWidgets(
      'rerun action has one name from menu to confirm button ($lang)',
      (t) async {
        final transport = await _mixedShortcutTransport(t, english: english);
        await _pumpReview(t, transport, english);
        await t.tap(find.byKey(const Key('shooter-options')));
        await t.pumpAndSettle();
        final name = english ? 'Re-run shooter recognition' : '重新识别投篮人';
        expect(
          find.descendant(
            of: find.byKey(const Key('shooter-toolbar-rerun')),
            matching: find.text(name),
          ),
          findsOneWidget,
        );
        await t.tap(find.byKey(const Key('shooter-toolbar-rerun')));
        await t.pumpAndSettle();
        expect(find.text(english ? '$name?' : '$name？'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('shooter-rerun-confirm')),
            matching: find.text(name),
          ),
          findsOneWidget,
        );
        if (english) _expectNoChinese(t);
        expect(find.text(english ? 'Analyze again' : '重新分析'), findsNothing);
      },
    );

    testWidgets('removing a regular or a reference photo asks first ($lang)', (
      t,
    ) async {
      final dir = Directory.systemTemp.createTempSync('bhe-ref-confirm-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final photo = await _cropPng(t, dir, 'ref', const Color(0xFF546E7A));
      final transport = await _mixedShortcutTransport(t, english: english);
      transport.rosters = [
        {
          ...transport.rosters.first,
          'members': [
            {
              'id': 'alex',
              'name': alex,
              'reference_count': 1,
              'references': [
                {'project_id': 'p-triage', 'candidate_id': 'g1', 'path': photo},
              ],
            },
            ...shooterRows(transport.rosters.first['members']).skip(1),
          ],
        },
      ];
      await _pumpReview(t, transport, english);
      await t.tap(find.byKey(const Key('shooter-toolbar-roster-chip')));
      await t.pumpAndSettle();
      Iterable<String> ops() => [
        for (final c in transport.calls)
          if (c.$1 == 'edit_shooters') c.$2['op'] as String,
      ];
      final cancel = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(english ? 'Cancel' : '取消'),
      );

      await t.tap(find.byKey(const Key('shooter-roster-remove-ben')));
      await t.pumpAndSettle();
      expect(
        find.text(
          english
              ? 'Reference photos shared across games are deleted too. Clips already labeled in this game stay.'
              : '跨场参考照将一并删除；本场已标的片段仍保留。',
        ),
        findsOneWidget,
      );
      if (english) _expectNoChinese(t);
      await t.tap(cancel);
      await t.pumpAndSettle();
      expect(ops(), isNot(contains('remove_roster_member')));
      await t.tap(find.byKey(const Key('shooter-roster-remove-ben')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-roster-remove-confirm')));
      await t.pumpAndSettle();
      expect(ops(), contains('remove_roster_member'));

      await t.tap(find.byKey(const Key('shooter-delete-reference-alex-g1')));
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('shooter-delete-reference-confirm')),
        findsOneWidget,
      );
      await t.tap(cancel);
      await t.pumpAndSettle();
      expect(ops(), isNot(contains('delete_reference')));
      await t.tap(find.byKey(const Key('shooter-delete-reference-alex-g1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-delete-reference-confirm')));
      await t.pumpAndSettle();
      expect(ops(), contains('delete_reference'));
      expect(t.takeException(), isNull);
    });

    testWidgets(
      'empty roster list explains itself and search copy has no numbers ($lang)',
      (t) async {
        final transport = _TriageTransport(
          candidates: _candidates(english: english),
        );
        await _pumpReview(t, transport, english);
        await t.tap(find.byKey(const Key('shooter-manual-entry')));
        await t.pumpAndSettle();
        final empty = find.byKey(const Key('shooter-roster-list-empty'));
        expect(
          find.descendant(
            of: empty,
            matching: find.textContaining(
              english ? 'No saved rosters yet' : '还没有常用名单',
            ),
          ),
          findsNothing,
        );
        expect(
          t.widget<Text>(empty).data,
          contains(english ? 'No saved rosters yet' : '还没有常用名单'),
        );
        await t.enterText(
          find.byKey(const Key('shooter-roster-search')),
          'zzz',
        );
        await t.pumpAndSettle();
        expect(
          t.widget<Text>(empty).data,
          english ? 'No matching rosters or players' : '没搜到匹配的名单或球友',
        );
      },
    );
  }

  testWidgets('more than five zero-clip regulars fold in place', (t) async {
    final transport = await _mixedShortcutTransport(t, english: true);
    transport.rosters = [
      {
        ...transport.rosters.first,
        'members': [
          ...shooterRows(transport.rosters.first['members']),
          for (var i = 3; i <= 6; i++)
            {'id': 'extra$i', 'name': 'Extra $i', 'reference_count': 0},
        ],
      },
    ];
    await _openWorkspace(t, transport, true);
    // Six regulars without clips fold; Carl (with clips) stays at his key.
    expect(_sidebarOrder(t), ['pending', 'carl', 'cara', 'dan', 'eli', 'u1']);
    expect(
      find.byKey(const Key('shooter-zero-regulars-toggle')),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('shooter-zero-regulars-toggle')));
    await t.pumpAndSettle();
    final expanded = [
      'pending',
      'alex',
      'ben',
      'carl',
      'extra3',
      'extra4',
      'extra5',
      'extra6',
      'cara',
      'dan',
      'eli',
      'u1',
    ];
    expect(_sidebarOrder(t), expanded);
    final tops = {for (final id in expanded) id: t.getTopLeft(_row(id)).dy};
    await t.tap(_row('extra4'));
    await t.pumpAndSettle();
    expect(_sidebarOrder(t), expanded);
    for (final id in expanded) {
      expect(t.getTopLeft(_row(id)).dy, tops[id], reason: id);
    }
    expect(
      find.descendant(of: _row('extra4'), matching: find.text('0')),
      findsOneWidget,
    );
    // Folding again keeps the opened regular listed, also after clicking away.
    await t.tap(find.byKey(const Key('shooter-zero-regulars-toggle')));
    await t.pumpAndSettle();
    expect(_sidebarOrder(t), [
      'pending',
      'carl',
      'extra4',
      'cara',
      'dan',
      'eli',
      'u1',
    ]);
    await t.tap(_row('carl'));
    await t.pumpAndSettle();
    expect(_sidebarOrder(t), [
      'pending',
      'carl',
      'extra4',
      'cara',
      'dan',
      'eli',
      'u1',
    ]);
    expect(t.takeException(), isNull);
  });

  testWidgets('running toolbar shows the roster chip without overflow', (
    t,
  ) async {
    final transport = await _mixedShortcutTransport(t, english: false);
    transport.jobState = 'running';
    transport.jobProgress = .42;
    await _pumpReview(t, transport, false);
    expect(find.byKey(const Key('shooter-cancel')), findsOneWidget);
    expect(find.text('正在识别 · 42%'), findsOneWidget);
    expect(
      find.byKey(const Key('shooter-toolbar-roster-chip')),
      findsOneWidget,
    );
    await _settleImages(t);
    await harness.screenshot(t, '16-review-toolbar-roster-chip-zh-dark');
    expect(t.takeException(), isNull);
    await _unmount(t, transport);

    // Narrow review windows: running and cancelled states must not overflow.
    for (final state in ['running', 'cancelled', 'failed']) {
      final narrow = await _mixedShortcutTransport(t, english: true);
      narrow.jobState = state;
      narrow.jobProgress = .42;
      await _pumpReview(t, narrow, true, size: const Size(900, 700));
      expect(
        find.byKey(const Key('shooter-toolbar-roster-chip')),
        findsOneWidget,
      );
      expect(t.takeException(), isNull, reason: state);
      await _unmount(t, narrow);
    }
  });

  testWidgets('keys keep marking clips while recognition runs', (t) async {
    final transport = await _mixedShortcutTransport(t, english: false);
    transport.jobState = 'running';
    transport.jobProgress = .3;
    await _pumpReview(t, transport, false);
    await t.sendKeyEvent(LogicalKeyboardKey.keyF);
    await t.pumpAndSettle();
    final assign = transport.calls.lastWhere(
      (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'assign',
    );
    expect(assign.$2['shooter_id'], 'cara');
    await t.sendKeyEvent(LogicalKeyboardKey.keyB);
    await t.pumpAndSettle();
    final pending = transport.calls.lastWhere(
      (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'assign',
    );
    expect(pending.$2['shooter_id'], isNull);
    await _unmount(t, transport);
  });

  testWidgets('manual marking works with no roster and no recognition', (
    t,
  ) async {
    final transport = _TriageTransport(candidates: _candidates(english: true));
    await _pumpReview(t, transport, true);
    final mustTab = find.byKey(const ValueKey('review-status-must'));
    if (mustTab.evaluate().isNotEmpty) {
      await t.tap(mustTab);
      await t.pumpAndSettle();
    }
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('candidate-shooter-g1')), findsOneWidget);
    // The inspector row of the selected clip offers the same menu.
    final change = find.byKey(const Key('shooter-change'));
    expect(change, findsOneWidget);
    await t.ensureVisible(change);
    await t.tap(change);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('shooter-change-popover')), findsOneWidget);
    // The search box names what it matches: names only, there are no numbers.
    expect(find.text('Search by name'), findsOneWidget);
    await t.tap(find.text('New shooter'));
    await t.pumpAndSettle();
    await t.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'AJ',
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    final assign = transport.calls.lastWhere(
      (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'assign',
    );
    expect(assign.$2['name'], 'AJ');
    expect(assign.$2['candidate_ids'], hasLength(1));
  });

  test('shooter copy matches what the app does', () {
    for (final locale in [const Locale('zh'), const Locale('en')]) {
      final s = lookupBheLocalizations(locale);
      expect(s.shooterSearch, isNot(contains('号码')));
      expect(s.shooterSearch.toLowerCase(), isNot(contains('number')));
      expect(s.shortcutsShooterAssign, contains('1–18'));
      expect(s.shortcutsShooterAssign, isNot(contains('19')));
      if (locale.languageCode == 'zh') {
        expect(s.prepareShooterDescription, contains('跳过可能没进'));
      } else {
        expect(
          s.prepareShooterDescription.toLowerCase(),
          contains('likely misses'),
        );
      }
      expect(s.shooterRosterSwitchedKeep('X'), isNot(contains('保持不变')));
      expect(s.shooterRosterSwitchedKeep('X'), isNot(contains('Regroup')));
      expect(s.shooterRerunConfirm, s.shooterRerun);
    }
  });

  testWidgets('default scope is goals_and_suspect, likely_miss excluded from pending unless promoted or manual', (
    t,
  ) async {
    final freshTransport = _TriageTransport(
      candidates: _candidates(english: false),
      rosterId: 'wed',
      rosters: const [
        {
          'id': 'wed',
          'name': '周三球局',
          'members': [
            {'id': 'alex', 'name': 'Alex', 'reference_count': 0},
          ],
        },
      ],
    );
    await harness.pump(
      t,
      _project(english: false),
      session: _session(freshTransport),
      size: _size,
      locale: const Locale('zh'),
      brightness: Brightness.dark,
      reviewScreen: ReviewScreen(
        playbackPlayer: Player(platformPlayer: MemoryPlayback()),
      ),
    );
    await t.pumpAndSettle();

    // Default checkbox is checked and button triggers scope=goals_and_suspect.
    expect(find.text('自动识别'), findsOneWidget);
    expect(
      find.textContaining('包含疑似片段（跳过可能没进）'),
      findsOneWidget,
    );
    await harness.screenshot(t, '17-review-toolbar-default-scope-zh-dark');

    await t.tap(find.byKey(const Key('shooter-start')));
    await t.pumpAndSettle();
    final startCall = freshTransport.calls.lastWhere(
      (c) => c.$1 == 'start_shooter_grouping',
    );
    expect(startCall.$2['scope'], 'goals_and_suspect');

    // Open workspace with a manually assigned likely_miss (s_fold_1) and an
    // unassigned likely_miss (s_fold_2): s_fold_2 is excluded from pending,
    // while s_fold_1 stays visible under Alex.
    final transport = _TriageTransport(
      candidates: _candidates(english: false),
      rosterId: 'wed',
      rosters: const [
        {
          'id': 'wed',
          'name': '周三球局',
          'members': [
            {'id': 'alex', 'name': 'Alex', 'reference_count': 0},
          ],
        },
      ],
      assignments: const [
        {'candidate_id': 's_fold_1', 'shooter_id': 'alex', 'source': 'manual'},
      ],
    );
    await _openWorkspace(t, transport, false);
    expect(find.byKey(const Key('shooter-workspace-clip-s_fold_2')), findsNothing);
    expect(find.byKey(const Key('shooter-workspace-clip-s1')), findsOneWidget);
    await t.tap(find.byKey(const Key('shooter-workspace-group-alex')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('shooter-workspace-clip-s_fold_1')), findsOneWidget);

    // Promoting s_fold_2 to confirmed goal ('must') brings it straight into pending.
    final promotedProj = _project(english: false);
    promotedProj.initial = promotedProj.initial.copyWith(
      candidates: [
        for (final c in _candidates(english: false))
          if (c['id'] == 's_fold_2')
            {...c, 'tier': 'must', 'tier_source': 'user', 'review_status': 'goal'}
          else
            c,
      ],
    );
    await harness.pump(
      t,
      promotedProj,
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
    expect(find.byKey(const Key('shooter-workspace-clip-s_fold_2')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('unchecking include suspects switches to goals-only scope', (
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
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('shooter-include-suspects')));
    await t.pumpAndSettle();
    expect(find.text('自动识别（仅进球）'), findsOneWidget);
    await t.tap(find.byKey(const Key('shooter-start')));
    await t.pumpAndSettle();
    final startCall = transport.calls.lastWhere(
      (c) => c.$1 == 'start_shooter_grouping',
    );
    expect(startCall.$2['scope'], 'goals');
    expect(t.takeException(), isNull);
  });

  testWidgets('workspace and pending count follow snapshot scope (goals excludes unrun suspects, keeps manual)', (
    t,
  ) async {
    final goalsTransport = _TriageTransport(
      candidates: _candidates(english: false),
      jobState: 'completed',
      scope: 'goals',
      rosterId: 'wed',
      rosters: const [
        {
          'id': 'wed',
          'name': '周三球局',
          'members': [
            {'id': 'alex', 'name': 'Alex', 'reference_count': 0},
          ],
        },
      ],
      groups: const [
        {
          'id': 'alex',
          'name': 'Alex',
          'anonymous': false,
          'candidate_ids': ['g1', 's_fold_1'],
        },
      ],
      assignments: const [
        {'candidate_id': 'g1', 'shooter_id': 'alex', 'source': 'auto'},
        {'candidate_id': 'g2', 'shooter_id': null, 'source': 'unknown'},
        {'candidate_id': 's1', 'shooter_id': null, 'source': 'unknown'},
        {'candidate_id': 's_fold_1', 'shooter_id': 'alex', 'source': 'manual'},
        {'candidate_id': 's_fold_2', 'shooter_id': null, 'source': 'unknown'},
      ],
    );
    await harness.pump(
      t,
      _project(english: false),
      session: _session(goalsTransport),
      size: _size,
      locale: const Locale('zh'),
      brightness: Brightness.dark,
      reviewScreen: ReviewScreen(
        playbackPlayer: Player(platformPlayer: MemoryPlayback()),
      ),
    );
    await t.pumpAndSettle();
    // Only g2 is pending under scope=goals (s1, s_fold_1, s_fold_2 excluded from pending).
    expect(find.textContaining('1 段待辨认'), findsOneWidget);

    await t.tap(find.byKey(const Key('shooter-show-groups')));
    await t.pumpAndSettle();
    // Pending shows g2 only; unrun suspect s1 and folded s_fold_2 stay out.
    expect(find.byKey(const Key('shooter-workspace-clip-g2')), findsOneWidget);
    expect(find.byKey(const Key('shooter-workspace-clip-s1')), findsNothing);
    expect(find.byKey(const Key('shooter-workspace-clip-s_fold_2')), findsNothing);
    // Manually assigned likely_miss (s_fold_1) stays visible under Alex.
    await t.tap(find.byKey(const Key('shooter-workspace-group-alex')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('shooter-workspace-clip-s_fold_1')), findsOneWidget);

    // When snapshot scope switches to goals_and_suspect, top suspect s1 shows
    // in pending while folded likely_miss s_fold_2 remains excluded.
    final mixedTransport = _TriageTransport(
      candidates: _candidates(english: false),
      jobState: 'completed',
      scope: 'goals_and_suspect',
      rosterId: 'wed',
      rosters: goalsTransport.rosters,
      groups: goalsTransport.groups,
      assignments: goalsTransport.assignments,
    );
    await harness.pump(
      t,
      _project(english: false),
      session: _session(mixedTransport),
      size: _size,
      locale: const Locale('zh'),
      brightness: Brightness.dark,
      reviewScreen: ReviewScreen(
        playbackPlayer: Player(platformPlayer: MemoryPlayback()),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('2 段待辨认'), findsOneWidget);
    await t.tap(find.byKey(const Key('shooter-show-groups')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('shooter-workspace-clip-g2')), findsOneWidget);
    expect(find.byKey(const Key('shooter-workspace-clip-s1')), findsOneWidget);
    expect(find.byKey(const Key('shooter-workspace-clip-s_fold_2')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('workspace card grid caps at 3 columns on wide desktop and steps down on narrow windows', (
    t,
  ) async {
    final dir = Directory.systemTemp.createTempSync('bhe-3col-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final colors = [
      const Color(0xFF3E6B8F),
      const Color(0xFF7A5C3E),
      const Color(0xFF4F7A55),
      const Color(0xFF6B4E71),
      const Color(0xFF8C5A3C),
      const Color(0xFF3C6E71),
    ];
    final crops = <String>[];
    for (var i = 0; i < 6; i++) {
      crops.add(await _cropPng(t, dir, 'p$i', colors[i]));
    }
    final cands = [
      for (var i = 0; i < 6; i++)
        {
          'id': 'w$i',
          'video_id': 'v1',
          'event_time_ms': (i + 1) * 14000,
          'default_start_ms': (i + 1) * 14000 - 2000,
          'default_end_ms': (i + 1) * 14000 + 3000,
          'tier': 'must',
          'tier_source': 'algorithm',
          'tier_reason': 'r2_net_motion',
          'review_status': 'included',
          'player_ids': const <String>[],
          'player_names': const <String>[],
        },
    ];
    final proj = harness.FakeProject();
    proj.initial = harness.fixture().copyWith(
      candidates: cands,
      video: const {
        'id': 'v1',
        'source_path': '/synthetic/game.mp4',
        'width': 1920,
        'height': 1080,
      },
      videos: const [
        {
          'id': 'v1',
          'source_path': '/synthetic/game.mp4',
          'width': 1920,
          'height': 1080,
        },
      ],
    );
    final transport = _TriageTransport(
      candidates: cands,
      jobState: 'completed',
      scope: 'goals',
      rosterId: 'wed',
      rosters: const [
        {
          'id': 'wed',
          'name': '周三球局',
          'members': [
            {'id': 'alex', 'name': 'Alex', 'reference_count': 1},
            {'id': 'ben', 'name': 'Ben', 'reference_count': 1},
            {'id': 'cat', 'name': 'Cat', 'reference_count': 0},
          ],
        },
      ],
      assignments: [
        for (var i = 0; i < 6; i++)
          {
            'candidate_id': 'w$i',
            'shooter_id': null,
            'source': 'unknown',
            'eligible': true,
            'preview_path': crops[i],
            if (i < 2)
              'suggestions': const [
                {'shooter_id': 'alex', 'name': 'Alex', 'score': 0.72},
              ],
          },
      ],
    );
    int firstRowCount() {
      final rects = [
        for (var i = 0; i < 6; i++)
          if (find.byKey(Key('shooter-workspace-clip-w$i')).evaluate().isNotEmpty)
            t.getRect(find.byKey(Key('shooter-workspace-clip-w$i'))),
      ];
      final top = rects.map((r) => r.top).reduce((a, b) => a < b ? a : b);
      return rects.where((r) => (r.top - top).abs() < 2).length;
    }

    await harness.pump(
      t,
      proj,
      session: _session(transport),
      size: const Size(1500, 900),
      locale: const Locale('zh'),
      brightness: Brightness.dark,
      reviewScreen: ReviewScreen(
        playbackPlayer: Player(platformPlayer: MemoryPlayback()),
      ),
    );
    await t.tap(find.byKey(const Key('shooter-show-groups')));
    await t.pumpAndSettle();
    await _settleImages(t);
    expect(firstRowCount(), 3);
    expect(
      t.getRect(find.byKey(const Key('shooter-workspace-clip-w0'))).width,
      greaterThan(340),
    );
    await harness.screenshot(t, '18-workspace-3col-zh-dark');
    expect(t.takeException(), isNull);

    Future<void> resizeTo(Size size) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      await t.pumpAndSettle();
    }

    await resizeTo(const Size(1280, 800));
    expect(firstRowCount(), 3);
    expect(t.takeException(), isNull);

    await resizeTo(const Size(1024, 768));
    expect(firstRowCount(), 2);
    expect(t.takeException(), isNull);

    await resizeTo(const Size(620, 720));
    expect(firstRowCount(), 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('rename focuses the name field even when a clip card had focus', (
    t,
  ) async {
    final transport = await _mixedShortcutTransport(t, english: false);
    await _openWorkspace(t, transport, false);
    await t.tap(_row('carl'));
    await t.pumpAndSettle();
    // Clicking the clip's check box moves focus onto that card; on Windows the
    // pencil used to leave the caret outside the freshly built name field.
    await t.tap(find.byKey(const Key('shooter-pick-g1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('shooter-workspace-rename')));
    await t.pumpAndSettle();
    final nameField = find.byKey(const Key('shooter-workspace-name'));
    final editor = find.descendant(
      of: nameField,
      matching: find.byType(EditableText),
    );
    expect(t.widget<EditableText>(editor).focusNode.hasFocus, isTrue);
    t.testTextInput.enterText('Zed');
    await t.pump();
    expect(t.widget<TextField>(nameField).controller!.text, 'Zed');
    expect(t.takeException(), isNull);
  });
  testWidgets('remember_group dropdown syncs existing member name and switches selection to target', (
    t,
  ) async {
    final dir = Directory.systemTemp.createTempSync('bhe-remember-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final crop = await _cropPng(t, dir, 'anon', const Color(0xFF4F7A55));
    final cands = _candidates(english: false).take(2).toList();
    final proj = harness.FakeProject();
    proj.initial = harness.fixture().copyWith(candidates: cands);
    final transport = _TriageTransport(
      candidates: cands,
      jobState: 'completed',
      scope: 'goals',
      rosterId: 'wed',
      rosters: const [
        {
          'id': 'wed',
          'name': '周三球局',
          'members': [
            {'id': 'alex', 'name': 'Alex', 'reference_count': 0},
          ],
        },
      ],
      groups: const [
        {
          'id': 'anon_1',
          'name': '球员 1',
          'anonymous': true,
          'candidate_ids': ['g1'],
        },
      ],
      assignments: [
        {
          'candidate_id': 'g1',
          'shooter_id': 'anon_1',
          'source': 'auto',
          'eligible': true,
          'preview_path': crop,
        },
      ],
    );
    await _openWorkspace(t, transport, false, project: proj);
    await t.tap(find.byKey(const Key('shooter-workspace-group-anon_1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('shooter-workspace-rename')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('shooter-remember-roster')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('shooter-remember-existing')));
    await t.pumpAndSettle();
    await t.tap(find.text('Alex').last);
    await t.pumpAndSettle();
    expect(
      t.widget<TextField>(find.byKey(const Key('shooter-workspace-name'))).controller?.text,
      'Alex',
    );
    // The only clear portrait is preselected by default.
    await t.tap(find.text('保存'));
    await t.pumpAndSettle();
    final call = transport.calls.where(
      (c) => c.$1 == 'edit_shooters' && c.$2['op'] == 'remember_group',
    );
    expect(call, hasLength(1));
    expect(call.single.$2['existing_member_id'], 'alex');
    expect(call.single.$2['name'], 'Alex');
    expect(call.single.$2['reference_candidate_ids'], ['g1']);
    expect(find.byKey(const Key('shooter-workspace-clip-g1')), findsOneWidget);
    expect(find.byKey(const Key('shooter-workspace-group-anon_1')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('remember roster preselects the first two clear portraits', (
    t,
  ) async {
    final dir = Directory.systemTemp.createTempSync('bhe-remember-default-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final crops = [
      await _cropPng(t, dir, 'one', const Color(0xFF4F7A55)),
      await _cropPng(t, dir, 'two', const Color(0xFF7A5C3E)),
      await _cropPng(t, dir, 'three', const Color(0xFF3E6B8F)),
    ];
    final cands = _candidates(english: false).take(3).toList();
    final ids = [for (final c in cands) c['id'] as String];
    final proj = harness.FakeProject();
    proj.initial = harness.fixture().copyWith(candidates: cands);
    final transport = _TriageTransport(
      candidates: cands,
      jobState: 'completed',
      scope: 'goals',
      rosterId: 'wed',
      rosters: const [
        {'id': 'wed', 'name': '周三球局', 'members': <JsonMap>[]},
      ],
      groups: [
        {
          'id': 'u1',
          'name': '球员 1',
          'anonymous': true,
          'candidate_ids': ids,
        },
      ],
      assignments: [
        for (final (i, id) in ids.indexed)
          {
            'candidate_id': id,
            'shooter_id': 'u1',
            'source': 'auto',
            'eligible': true,
            'preview_path': crops[i],
          },
      ],
    );
    await _openWorkspace(t, transport, false, project: proj);
    final nameField = find.byKey(const Key('shooter-workspace-name'));
    Iterable<JsonMap> remembers() => [
      for (final c in transport.calls)
        if (c.$1 == 'edit_shooters' && c.$2['op'] == 'remember_group') c.$2,
    ];

    Future<void> openRename() async {
      await t.tap(_row('u1'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shooter-workspace-rename')));
      await t.pumpAndSettle();
      await t.enterText(nameField, 'Jordan');
      await t.tap(find.byKey(const Key('shooter-remember-roster')));
      await t.pumpAndSettle();
    }

    await openRename();
    // Checking the box preselects the first two clear portraits.
    await t.tap(find.text('保存'));
    await t.pumpAndSettle();
    expect(remembers().single['reference_candidate_ids'], ['g1', 'g2']);

    // The user can still swap: drop the first and take the third.
    await openRename();
    await t.tap(find.byKey(const Key('shooter-remember-photo-g1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('shooter-remember-photo-s1')));
    await t.pumpAndSettle();
    await t.tap(find.text('保存'));
    await t.pumpAndSettle();
    expect(remembers().last['reference_candidate_ids'], ['g2', 's1']);
    expect(t.takeException(), isNull);
  });
  testWidgets('export review selection with includeNonShot preserves non-shot clip on review screen', (
    t,
  ) async {
    final cands = [
      _candidates(english: false).first,
      {
        ..._candidates(english: false)[1],
        'id': 'ns1',
        'is_non_shot': true,
      },
    ];
    final proj = harness.FakeProject();
    proj.initial = harness.fixture().copyWith(candidates: cands);
    final transport = _TriageTransport(
      candidates: cands,
      jobState: 'completed',
      scope: 'goals',
      groups: const [
        {
          'id': 'alex',
          'name': 'Alex',
          'anonymous': false,
          'candidate_ids': ['g1', 'ns1'],
        },
      ],
      assignments: const [
        {'candidate_id': 'g1', 'shooter_id': 'alex', 'source': 'manual'},
        {'candidate_id': 'ns1', 'shooter_id': 'alex', 'source': 'manual'},
      ],
    );
    final app = await harness.pump(
      t,
      proj,
      session: _session(transport),
      size: _size,
      locale: const Locale('zh'),
      brightness: Brightness.dark,
      path: '/review',
      reviewScreen: ReviewScreen(
        playbackPlayer: Player(platformPlayer: MemoryPlayback()),
      ),
    );
    app.container.read(exportReviewProvider.notifier).state =
        ExportReviewSelection(
          TierSelection(tiers: const {'must'}),
          candidateIds: const {'g1', 'ns1'},
          includeNonShot: true,
        );
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('candidate-row-g1')), findsOneWidget);
    expect(find.byKey(const ValueKey('candidate-row-ns1')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
