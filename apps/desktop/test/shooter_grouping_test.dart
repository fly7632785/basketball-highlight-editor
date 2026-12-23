import 'dart:async';
import 'dart:convert';
import 'package:desktop/features/shooters/shooter_loop.dart';
import 'package:desktop/features/analysis_prepare.dart';
import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:desktop/theme/app_theme.dart';
import 'package:desktop/features/review/tier_selection.dart';
import 'package:desktop/features/shooters/shooter_shortcuts.dart'
    show shooterShortcutKey;
import 'dart:io';
import 'dart:ui' as ui;
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/components/cs_button.dart';
import 'package:desktop/components/cs_card.dart';
import 'package:desktop/theme/tokens.dart';
import 'package:desktop/theme/app_colors.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/features/review/review_screen.dart';
import 'package:desktop/features/shooters/shooter_controls.dart';
import 'package:desktop/features/shooters/shooter_photo.dart';
import 'package:desktop/providers/export_output_picker.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/shooter_grouping.dart';
import 'package:desktop/providers/player_groups_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_advance_playback_test.dart' show MemoryPlayback;
import 'tiers_ui_test.dart' as harness;

Future<void> _loadScreenshotFonts() async {
  final font = File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf');
  if (!font.existsSync()) return;
  final data = ByteData.sublistView(await font.readAsBytes());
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

class _SourcePlayback extends MemoryPlayback {
  String? openedUri;

  @override
  Future<void> open(Playable playable, {bool play = true}) async {
    openedUri = (playable as Media).uri;
    await super.open(playable, play: play);
  }
}

class _DirectoryPicker extends ExportOutputPicker {
  @override
  Future<String?> directory({required String confirmLabel}) async =>
      '/synthetic/output';
}

class _SwitchingProject extends harness.FakeProject {
  void beginSwitch() => state = state.copyWith(busy: true);
  void openSecondProject() => state = state.copyWith(
    busy: false,
    hydrating: true,
    reviewSessionRevision: state.reviewSessionRevision + 1,
  );
  void finishHydrating() => state = state.copyWith(hydrating: false);
}

/// A fixture at the JSON boundary. The review and export screens, router,
/// project export coordinator, and scoped engine client are real.
class _Transport implements EngineTransport {
  List<JsonMap> candidates = harness.fixture().candidates;
  final calls = <(String, JsonMap)>[];
  final owners = <String, String?>{};
  final names = <String, String>{'a': 'A', 'b': 'B'};
  final roster = <JsonMap>[];
  final createdGroups = <String>[];
  String? rosterId;
  Map<String, String?>? previous;
  String? state;
  String nextState = 'completed';
  String errorMessage = '所有原视频均不可读取或已变化';
  int starts = 0;
  String? reference;
  String? imagePath;
  final legacyOverlap = <String>{};
  final suggestions = <String, List<JsonMap>>{};
  bool reincluded = true;
  bool recheck = false;
  bool orphan = false;
  bool oldRecheck = false;
  bool oldOrphan = false;

  JsonMap snapshot() => {
    'roster_id': rosterId,
    'rosters': [
      if (roster.isNotEmpty)
        {'id': 'wed', 'name': 'Wednesday', 'members': roster},
    ],
    'groups': [
      for (final sid in {...owners.values.nonNulls, ...createdGroups})
        if (sid != 'a' || reincluded)
          {
            'id': sid,
            'name': names[sid],
            'anonymous': sid == 'a' || sid == 'b',
            'candidate_ids': [
              for (final entry in owners.entries)
                if (entry.value == sid) entry.key,
            ],
          },
    ],
    'assignments': [
      for (final cid in {'c3', 'c4', 'c5', ...owners.keys, ...suggestions.keys})
        {
          'candidate_id': cid,
          'shooter_id': owners[cid],
          'source': owners[cid] == null
              ? 'unknown'
              : previous == null
              ? 'auto'
              : 'manual',
          if (cid == 'c3' && recheck) ...{
            'source': 'manual',
            'needs_recheck': true,
            'previous_shooter_id': 'stable-local-id',
            'previous_shooter_name': 'AJ',
          },
          'eligible': cid != 'c3' || reincluded,
          'preview_path': imagePath,
          if (legacyOverlap.contains(cid)) 'multiple_people': true,
          if (owners[cid] == null && suggestions.containsKey(cid))
            'suggestions': suggestions[cid],
        },
    ],
    'orphans': [
      if (orphan)
        {
          'id': 'old-1',
          'video_id': 'v1',
          'candidate_id': 'retired',
          'event_time_ms': 35198,
          'shooter_id': 'stable-local-id',
          'previous_shooter_name': 'AJ',
        },
    ],
    'can_undo': previous != null,
  };

  JsonMap get job => {
    'id': 'shooter-job',
    'state': state,
    'progress': .3,
    if (state == 'failed') 'error_message': errorMessage,
  };
  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    calls.add((command, payload));
    switch (command) {
      case 'list_shooters':
        return snapshot();
      case 'get_latest_job':
        return {'job': state == null ? null : job};
      case 'start_shooter_grouping':
        starts++;
        state = 'running';
        return {'job': job};
      case 'cancel_job':
        state = 'cancelled';
        return {'job': job};
      case 'get_job':
        if (payload['job_id'] == 'export-job') {
          return {
            'job': {'id': 'export-job', 'state': 'completed'},
          };
        }
        if (state == 'running') state = nextState;
        if (state == 'completed' && owners.isEmpty) {
          owners.addAll({'c3': 'a', 'c4': 'a', 'c5': 'b'});
        }
        return {'job': job};
      case 'edit_shooters':
        switch (payload['op']) {
          case 'select_roster':
            if (payload['members'] is List) {
              roster.clear();
              for (final n in payload['members']) {
                final id = 'person-${roster.length}';
                roster.add({'id': id, 'name': n, 'reference_path': null});
                names[id] = n;
              }
              rosterId = 'wed';
            } else {
              rosterId = payload['roster_id'];
            }
          case 'create_group':
            final id = 'local-${createdGroups.length + 1}';
            previous = {...owners};
            createdGroups.add(id);
            names[id] = payload['name'] as String;
            for (final cid in payload['candidate_ids'] as List) {
              owners[cid] = id;
            }
            return {...snapshot(), 'created_group_id': id};
          case 'remove_group':
            previous = {...owners};
            owners.updateAll(
              (_, owner) => owner == payload['shooter_id'] ? null : owner,
            );
          case 'restore_orphan':
          case 'assign':
            previous = {...owners};
            oldRecheck = recheck;
            oldOrphan = orphan;
            if (payload['op'] == 'restore_orphan') {
              orphan = false;
              owners[payload['candidate_id']] = 'stable-local-id';
              break;
            }
            recheck = false;
            final ids =
                payload['candidate_ids'] ??
                owners.keys
                    .where((cid) => owners[cid] == payload['group_id'])
                    .toList();
            for (final cid in ids) {
              owners[cid] = payload['shooter_id'];
            }
            reference = payload['reference_candidate_id'];
          case 'undo':
            owners
              ..clear()
              ..addAll(previous!);
            previous = null;
            recheck = oldRecheck;
            orphan = oldOrphan;
          case 'rename':
            names[payload['shooter_id']] = payload['name'];
          case 'save_reference':
            reference = payload['candidate_id'];
          case 'delete_reference':
            final member = roster.firstWhere(
              (row) => row['id'] == payload['shooter_id'],
            );
            final references = (member['references'] as List? ?? [])
                .cast<JsonMap>();
            references.removeWhere(
              (row) => row['candidate_id'] == payload['candidate_id'],
            );
            member['references'] = references;
            member['reference_count'] = references.length;
            member['reference_path'] = references.isEmpty
                ? null
                : references.first['path'];
          case 'remember_group':
            final sid = payload['shooter_id'] as String;
            final target = payload['existing_member_id'] as String? ?? sid;
            names[sid] = payload['name'] as String;
            final photoIds = payload['reference_candidate_ids'] as List;
            reference = photoIds.first as String;
            if (payload['existing_member_id'] == null) {
              final existing = roster
                  .where((row) => row['id'] == sid)
                  .firstOrNull;
              if (existing == null) {
                roster.add({
                  'id': sid,
                  'name': payload['name'],
                  'reference_path': imagePath,
                });
              } else {
                existing['name'] = payload['name'];
              }
            }
            final member = roster.firstWhere((row) => row['id'] == target);
            member['reference_count'] = photoIds.length;
            member['references'] = [
              for (final cid in photoIds)
                {
                  'project_id': 'project',
                  'candidate_id': cid,
                  'path': imagePath,
                },
            ];
            member['reference_path'] = imagePath;
        }
        return snapshot();
      case 'preview_shooter_export':
        final selection = TierSelection(
          tiers:
              (payload['tiers'] as List?)?.cast<String>().toSet() ??
              {'must', 'suspect'},
          tags: (payload['tags'] as List?)?.cast<String>().toSet(),
        );
        final includeNonShot = payload['include_non_shot'] == true;
        bool matches(JsonMap clip) =>
            includeNonShot && clip['is_non_shot'] == true
            ? selection.tags == null ||
                  candidateTagIds(clip).any(selection.tags!.contains)
            : selection.matches(clip);
        final byId = {for (final clip in candidates) clip['id']: clip};
        final clips = [
          for (final e in owners.entries)
            if ((e.value != 'a' || reincluded) &&
                matches(byId[e.key]!) &&
                e.value != null &&
                (payload['player_ids'] == null ||
                    (payload['player_ids'] as List).contains(e.value)))
              {
                // An older preview may have only the owner and internal key.
                if (e.key == 'c3') 'id': e.key else ...byId[e.key]!,
                'shooter_id': e.value,
                'player_name': names[e.value],
              },
        ];
        return {'candidate_count': clips.length, 'candidates': clips};
      case 'start_export':
        return {
          'job': {'id': 'export-job', 'state': 'completed'},
        };
      case 'get_statistics':
        return {};
      case 'list_exports':
        return {'exports': []};
      default:
        throw UnsupportedError(command);
    }
  }
}

class _CoverTransport extends _Transport {
  _CoverTransport(this.cover, {this.bboxes = const {}});
  final Future<String> Function(int) cover;
  final Map<String, List<int>> bboxes;

  @override
  JsonMap snapshot() {
    final data = super.snapshot();
    if (bboxes.isEmpty) return data;
    return {
      ...data,
      'assignments': [
        for (final row in data['assignments'] as List)
          {
            ...(row as Map),
            if (bboxes.containsKey(row['candidate_id']))
              'bbox_xyxy': bboxes[row['candidate_id']],
          },
      ],
    };
  }

  @override
  Future<JsonMap> request(String command, JsonMap payload) async {
    if (command == 'extract_preview' && payload['shooter_cover'] == true) {
      return {'path': await cover(payload['time_ms'] as int)};
    }
    return super.request(command, payload);
  }
}

ProjectSession _session(_Transport transport) =>
    ProjectSession(EngineSession(transport))..restore(
      const ProjectSessionCheckpoint(
        projectRoot: '/synthetic',
        projectId: 'p',
        videoId: 'v1',
      ),
    );

void _writeReferenceImage(File file) {
  file.writeAsBytesSync(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAHgAAABaCAIAAAD8YgW4AAABTElEQVR4nO3a0U0DQRBEQedCCEgEQWJESw4mAFsycLc921fSC2C6tJ97e/v41IJu8QsuEmjQXYEG3RVo0F2BBt0VaNBdgQbdFWjQXYEG3RVo0M/7/nqP31AI/cP6SvE7d4V+0XcX8YnQfyaezD0L+hDimdyDoA9XHmU9Bfok5TnWI6BPVR5inYdeoDzBOgy9TDlunYRerJy1jkFHlIPWoKuhg8opa9C90HHliDVo0KALlNdbgwYNGjRo0KAvq7zY2osGDRo0aNCgQXdCz7FevBo0aNAF1usng66GzlpH9oJuh05Zp8b6TXoN6JXW2Zl56DXW8Y0joM+2jq8bBH2edXzXOOgzrOOLhkIfyB1fsQH0P7njl28G/Vvx+J3bQz+kj99wCegdAw26K9CguwINuivQoLsCDbor0KC7Ag26K9CguwINuivQoLsCvag7Jkz7hBfFJjgAAAAASUVORK5CYII=',
    ),
  );
}

Future<void> _tap(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<void> _finish(WidgetTester t) async {
  await t.pump(const Duration(seconds: 1));
  await t.pumpAndSettle();
}

Finder key(String name) => find.byKey(Key(name));

void main() {
  setUpAll(_loadScreenshotFonts);
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'shooter_workspace_guide_seen_v1': true,
      onboardingStepsPrefsKey: allOnboardingStepIds,
    }),
  );
  for (final (count, lang, platform) in [
    (9, 'zh', 'macos'),
    (18, 'en', 'windows'),
    (20, 'en', 'macos'),
  ]) {
    testWidgets(
      'shooter keycaps $count $lang $platform',
      (t) async {
        final transport = _Transport()..rosterId = 'wed';
        for (var i = 0; i < count; i++) {
          final name = lang == 'en' ? 'Player ${i + 1}' : '球友 ${i + 1}';
          transport.roster.add({'id': 'id-$i', 'name': name});
          transport.names['id-$i'] = name;
        }
        final project = harness.FakeProject();
        await harness.pump(
          t,
          project,
          session: _session(transport),
          locale: Locale(lang),
        );
        final original = project.current.candidates;
        await t.sendKeyEvent(LogicalKeyboardKey.keyA, platform: platform);
        await t.pumpAndSettle();
        expect(transport.owners, {'c3': 'id-0'});
        await t.sendKeyDownEvent(
          LogicalKeyboardKey.altLeft,
          platform: platform,
        );
        await t.sendKeyEvent(LogicalKeyboardKey.keyL, platform: platform);
        await t.sendKeyUpEvent(LogicalKeyboardKey.altLeft, platform: platform);
        await t.pumpAndSettle();
        expect(transport.owners, {'c3': 'id-0'});
        for (var slot = 0; slot < count.clamp(0, 18); slot++) {
          await t.sendKeyEvent(shooterShortcutKey(slot)!, platform: platform);
          await t.pumpAndSettle();
          expect(transport.owners, {'c3': 'id-$slot'});
        }
        expect(project.current.candidates, original);

        // Review undo must leave the most recent shooter edit intact.
        await t.sendKeyEvent(LogicalKeyboardKey.digit2, platform: platform);
        await t.pumpAndSettle();
        expect(project.reviewUndoDepth, 1);
        final command = platform == 'macos'
            ? LogicalKeyboardKey.metaLeft
            : LogicalKeyboardKey.controlLeft;
        await t.sendKeyDownEvent(command, platform: platform);
        await t.sendKeyEvent(LogicalKeyboardKey.keyZ, platform: platform);
        await t.sendKeyUpEvent(command, platform: platform);
        await t.pumpAndSettle();
        expect(project.reviewUndoDepth, 0);
        await _tap(t, key('shooter-change'));
        await t.sendKeyEvent(LogicalKeyboardKey.keyS);
        await t.enterText(key('shooter-search'), '');
        await t.pumpAndSettle();
        expect(transport.owners['c3'], count >= 18 ? 'id-17' : 'id-8');
        if (lang == 'en') {
          final text = t.widgetList<Text>(
            find.descendant(
              of: key('shooter-change-popover'),
              matching: find.byType(Text),
            ),
          );
          expect(
            text.map((w) => w.data).join(''),
            isNot(matches(RegExp(r'[一-鿿]'))),
          );
        }
        final cap = key('shooter-cap-id-0');
        expect(
          find.descendant(of: cap, matching: find.text('A')),
          findsOneWidget,
        );
        await harness.screenshot(t, 'picker-$count-$lang');
        if (count == 18) {
          await t.enterText(key('shooter-search'), 'Player 18');
          await t.pumpAndSettle();
          expect(
            find.descendant(
              of: key('shooter-cap-id-17'),
              matching: find.text('O'),
            ),
            findsOneWidget,
          );
          await harness.screenshot(t, 'alt-18-en');
        }
        if (count == 20) {
          await t.enterText(key('shooter-search'), 'Player 20');
          await t.pumpAndSettle();
          expect(key('shooter-person-id-19'), findsOneWidget);
          expect(key('shooter-cap-id-19'), findsNothing);
          await harness.screenshot(t, 'search-20-en');
          await _tap(t, key('shooter-person-id-19'));
          expect(transport.owners['c3'], 'id-19');
        }
        expect(t.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(
        platform == 'macos' ? TargetPlatform.macOS : TargetPlatform.windows,
      ),
    );
  }

  testWidgets(
    'French logical letters assign shooters without changing tags',
    (t) async {
      final project = harness.FakeProject();
      project.initial = project.initial.copyWith(
        players: [
          for (var i = 1; i <= 10; i++) {'id': 'p$i', 'name': 'Tag $i'},
        ],
      );
      final transport = _Transport()..owners.addAll({'c3': 'a', 'c4': 'b'});
      await harness.pump(t, project, session: _session(transport));
      await t.sendKeyEvent(
        LogicalKeyboardKey.keyQ,
        physicalKey: PhysicalKeyboardKey.keyA,
      );
      await t.pumpAndSettle();
      final tags = project.current.candidates[3]['tags'] as List;
      expect(tags.where((tag) => tag['id'] == 'p10'), isEmpty);
      expect(transport.calls.where((c) => c.$1 == 'edit_shooters'), isEmpty);
      await t.sendKeyEvent(
        LogicalKeyboardKey.keyA,
        physicalKey: PhysicalKeyboardKey.keyQ,
      );
      await t.pumpAndSettle();
      expect(transport.previous, isNotNull);
      expect(transport.owners['c3'], 'a');
      expect(project.current.candidates[3]['tags'], tags);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'first shooter key after switching projects targets the visible clip',
    (t) async {
      final transport = _Transport()..owners.addAll({'c3': 'a', 'c4': 'b'});
      final project = _SwitchingProject();
      final session = _session(transport);
      final app = await harness.pump(t, project, session: session);
      final edits = transport.calls.where((c) => c.$1 == 'edit_shooters');
      project.beginSwitch();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.keyS);
      app.router.go('/home');
      await t.pumpAndSettle();
      session.restore(
        const ProjectSessionCheckpoint(
          projectRoot: '/second',
          projectId: 'p2',
          videoId: 'v1',
        ),
      );
      project.openSecondProject();
      app.router.go('/review');
      await t.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.keyS);
      expect(edits, isEmpty);
      project.finishHydrating();
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.keyS);
      await t.pumpAndSettle();
      expect(edits.single.$2, {
        'op': 'assign',
        'candidate_ids': ['c3'],
        'shooter_id': 'b',
        'project_root': '/second',
      });
    },
  );

  testWidgets(
    'confirm an automatic owner once and preserve the last manual undo',
    (t) async {
      final transport = _Transport()..owners.addAll({'c3': 'a', 'c4': 'b'});
      await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
      );
      int writes() =>
          transport.calls.where((c) => c.$1 == 'edit_shooters').length;
      // Select the automatic match explicitly in the picker.
      await _tap(t, key('shooter-change'));
      await _tap(t, key('shooter-person-a'));
      expect(writes(), 1);
      for (final (key, expected) in [
        (LogicalKeyboardKey.keyA, 1),
        (LogicalKeyboardKey.keyS, 2),
        (LogicalKeyboardKey.keyS, 2),
      ]) {
        await t.sendKeyEvent(key);
        await t.pumpAndSettle();
        expect(writes(), expected);
      }
      await _tap(t, key('shooter-change'));
      await _tap(t, key('shooter-cap-b'));
      expect(writes(), 2);
      await _tap(t, key('shooter-undo'));
      expect(transport.owners['c3'], 'a');
    },
  );

  testWidgets(
    'legacy unbound Blair regains A while Alex keeps S across projects',
    (t) async {
      const prefKey = 'bhe.shooter_keys.roster.wed';
      final saved = <String, int?>{
        'alex': 1,
        'blair': null,
        for (var i = 2; i < 20; i++) 'id-$i': i < 18 ? i : null,
      };
      final expected = {...saved, 'blair': 0};
      final transport = _Transport()..rosterId = 'wed';
      final members = [
        {'id': 'alex', 'name': 'Alex'},
        {'id': 'blair', 'name': 'Blair'},
        for (var i = 2; i < 20; i++) {'id': 'id-$i', 'name': 'Player ${i + 1}'},
      ];
      // The picker order already differs from the order stored by the old version.
      transport.roster.addAll([members.last, ...members.take(19)]);
      var stored = jsonEncode(saved);
      for (final reopen in [false, true]) {
        SharedPreferences.setMockInitialValues({
          onboardingStepsPrefsKey: allOnboardingStepIds,
          prefKey: stored,
        });
        final session = _session(transport);
        if (reopen) {
          members[1]['name'] = 'Blair Renamed';
          transport.roster
            ..clear()
            ..addAll(members.reversed);
          session.restore(
            const ProjectSessionCheckpoint(
              projectRoot: '/other',
              projectId: 'p2',
              videoId: 'v1',
            ),
          );
        }
        final project = harness.FakeProject();
        await harness.pump(
          t,
          project,
          session: session,
          size: const Size(1600, 1200),
          locale: const Locale('en'),
        );
        await _tap(t, key('shooter-change'));
        if (!reopen) await harness.screenshot(t, 'legacy-roster');
        for (final (id, label) in [('alex', 'S'), ('blair', 'A')]) {
          await t.enterText(key('shooter-search'), id);
          await t.pumpAndSettle();
          expect(
            find.descendant(
              of: key('shooter-cap-$id'),
              matching: find.text(label),
            ),
            findsOneWidget,
          );
        }
        await _tap(t, key('shooter-cap-blair'));
        expect(key('shooter-search'), findsNothing);
        expect(transport.owners['c3'], 'blair');
        stored = (await SharedPreferences.getInstance()).getString(prefKey)!;
        expect(jsonDecode(stored), expected);
        final edits = transport.calls.where(
          (call) => call.$1 == 'edit_shooters',
        );
        final beforeUnusedKeys = edits.length;
        await t.sendKeyEvent(LogicalKeyboardKey.keyV);
        await t.pumpAndSettle();
        expect(edits.length, beforeUnusedKeys);
        await t.sendKeyEvent(LogicalKeyboardKey.keyB);
        await t.pumpAndSettle();
        expect(transport.owners['c3'], isNull);
        for (final (button, id) in [
          (LogicalKeyboardKey.keyS, 'alex'),
          (LogicalKeyboardKey.keyA, 'blair'),
          (LogicalKeyboardKey.keyA, 'blair'),
        ]) {
          await t.sendKeyEvent(button);
          await t.pumpAndSettle();
          expect(transport.owners['c3'], id);
        }
        await _tap(t, key('shooter-undo'));
        expect(transport.owners['c3'], 'alex');
        final originalTags = project.current.candidates[3]['tags'];
        await t.sendKeyEvent(LogicalKeyboardKey.digit2);
        await t.pumpAndSettle();
        expect(
          project.current.candidates[3]['tags'],
          isNot(equals(originalTags)),
        );
        await t.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await t.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await t.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        await t.pumpAndSettle();
        expect(project.current.candidates[3]['tags'], originalTags);
        expect(transport.owners['c3'], 'alex');
        await t.pumpWidget(const SizedBox());
        await t.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'legacy unbound members recover free defaults before fallback slots',
    (t) async {
      const prefKey = 'bhe.shooter_keys.roster.wed';
      final saved = <String, int?>{
        for (var i = 0; i < 20; i++) 'p$i': i < 18 ? i : null,
      };
      // A and D are held by other identities, including a player past the first 18.
      saved.addAll({'p0': 2, 'p1': null, 'p2': null, 'p3': null, 'p18': 0});
      SharedPreferences.setMockInitialValues({
        onboardingStepsPrefsKey: allOnboardingStepIds,
        prefKey: jsonEncode(saved),
      });
      final transport = _Transport()..rosterId = 'wed';
      transport.roster.addAll([
        for (final id in saved.keys) {'id': id, 'name': id},
      ]);
      await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
      );
      final stored = (await SharedPreferences.getInstance()).getString(
        prefKey,
      )!;
      // S and F return to their original owners. No free slot remains for p2.
      expect(jsonDecode(stored), {...saved, 'p1': 1, 'p3': 3});
    },
  );

  testWidgets('no roster keys survive group reorder, obey job locks and undo', (
    t,
  ) async {
    final transport = _Transport()..owners.addAll({'c3': 'a', 'c4': 'b'});
    final app = await harness.pump(
      t,
      harness.FakeProject(),
      session: _session(transport),
    );
    await _tap(t, key('shooter-change'));
    expect(
      find.descendant(of: key('shooter-cap-b'), matching: find.text('S')),
      findsOneWidget,
    );
    await harness.screenshot(t, 'groups-no-roster-zh');
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    transport.owners
      ..clear()
      ..addAll({'c4': 'b', 'c3': 'a'});
    final model = app.container.read(shooterGroupingProvider);
    await model.reload();
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.keyS);
    await t.pumpAndSettle();
    expect(transport.owners, {'c4': 'b', 'c3': 'b'});
    await _tap(t, key('shooter-undo'));
    expect(transport.owners, {'c4': 'b', 'c3': 'a'});
    transport.state = 'running';
    await model.reload();
    await t.pump();
    // Manual marking stays available while recognition runs, by key as well.
    await t.sendKeyEvent(LogicalKeyboardKey.keyS);
    await t.pumpAndSettle();
    expect(transport.owners['c3'], 'b');
    await t.pumpWidget(const SizedBox());
    await _finish(t);
  });

  testWidgets(
    'no roster: automatic export, two-click swap, undo, legacy tags and reopen',
    (t) async {
      final transport = _Transport();
      final session = _session(transport);
      final project = harness.FakeProject();
      final app = await harness.pump(
        t,
        project,
        session: session,
        outputPicker: _DirectoryPicker(),
      );
      expect(key('shooter-roster'), findsNothing);
      await _tap(t, key('shooter-options'));
      expect(find.textContaining('不选名单'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.text('6 段可识别'), findsOneWidget);
      await _tap(t, key('shooter-start'));
      await _finish(t);
      expect(transport.starts, 1);
      await _tap(t, find.text('查看分组'));
      await _tap(t, key('shooter-workspace-more'));
      await _tap(t, find.text('按投篮人导出'));
      // Per-shooter export starts from confirmed goals only, like the filter.
      expect(find.text('去审核页看这 0 段 →'), findsOneWidget);
      await _tap(t, key('export-tier-suspect'));
      expect(find.text('去审核页看这 3 段 →'), findsOneWidget);
      expect(find.textContaining('c3'), findsNothing);
      await _tap(t, find.widgetWithText(FilterChip, 'A'));
      expect(find.text('去审核页看这 2 段 →'), findsOneWidget);
      final preview = transport.calls
          .lastWhere((c) => c.$1 == 'preview_shooter_export')
          .$2;
      await _tap(t, key('export-start'));
      final actual = transport.calls
          .lastWhere((c) => c.$1 == 'start_export')
          .$2;
      expect(actual, containsPair('output_dir', '/synthetic/output'));
      for (final field in [
        'project_root',
        'mode',
        'player_scope',
        'player_ids',
      ]) {
        expect(actual[field], preview[field]);
      }
      expect(actual['player_ids'], ['a']);
      expect(actual.keys, isNot(contains('tags')));
      expect(actual['tiers'], ['must', 'suspect']);
      expect(transport.calls.where((c) => c.$1 == 'edit_shooters'), isEmpty);

      app.router.go('/review');
      await t.pumpAndSettle();
      await _tap(t, key('shooter-change'));
      await _tap(t, key('shooter-person-b'));
      final assignment = transport.calls
          .lastWhere((c) => c.$1 == 'edit_shooters')
          .$2;
      final cid = (assignment['candidate_ids'] as List).single;
      expect(assignment['op'], 'assign');
      expect(transport.owners[cid], 'b');
      expect(project.current.candidates, harness.fixture().candidates);
      app.router.go('/export');
      await t.pumpAndSettle();
      expect(find.text('去审核页看这 1 段 →'), findsOneWidget);
      app.router.go('/review');
      await t.pumpAndSettle();
      await _tap(t, key('shooter-undo'));
      expect(transport.owners[cid], 'a');

      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      final reopened = await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
      );
      expect(find.text('投篮人'), findsWidgets);
      expect(
        find.descendant(
          of: find.byKey(const Key('candidate-inspector')),
          matching: find.text('A'),
        ),
        findsOneWidget,
      );
      expect(transport.starts, 1);
      reopened.router.go('/export');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('export-tier-must')), findsOneWidget);
      expect(find.text('科比'), findsWidgets);
    },
  );

  testWidgets('reincluded known person can be selected for individual export', (
    t,
  ) async {
    final project = harness.FakeProject();
    project.initial = project.initial.copyWith(
      candidates: [
        for (final c in project.initial.candidates)
          c['id'] == 'c3'
              ? {
                  ...c,
                  'tier': 'excluded',
                  'selection_status': 'excluded',
                  'review_status': 'excluded',
                }
              : c,
      ],
    );
    final transport = _Transport()
      ..reincluded = false
      ..state = 'completed'
      ..owners['c3'] = 'a'
      ..owners['c4'] = 'b';
    final app = await harness.pump(t, project, session: _session(transport));
    transport.reincluded = true;
    await project.reviewCandidate('c3', 'included');
    await t.pumpAndSettle();
    app.router.go('/export');
    await t.pumpAndSettle();
    await _tap(t, key('shooter-export-scope'));
    await _tap(t, key('export-tier-suspect'));
    expect(find.text('去审核页看这 2 段 →'), findsOneWidget);
    expect(find.textContaining('c3'), findsNothing);
    expect(find.widgetWithText(FilterChip, 'B'), findsOneWidget);
    final person = find.widgetWithText(FilterChip, 'A');
    expect(person, findsOneWidget);
    await _tap(t, person);
    expect(find.text('去审核页看这 1 段 →'), findsOneWidget);
    transport.reincluded = false;
    await project.reviewCandidate('c3', 'excluded');
    await t.pumpAndSettle();
    expect(person, findsNothing);
    expect(find.text('去审核页看这 0 段 →'), findsOneWidget);
  });

  testWidgets('Tab reveals the next shooter after scrolling away', (t) async {
    final transport = _Transport()
      ..state = 'completed'
      ..owners.addAll({'c0': 'a', 'c1': 'b'});
    await harness.pump(
      t,
      harness.FakeProject(),
      session: _session(transport),
      path: '/export',
      size: const Size(1180, 720),
    );
    await _tap(t, key('shooter-export-scope'));
    final first = key('export-person-a');
    final next = key('export-person-b');
    final firstLabel = find.descendant(of: first, matching: find.text('A'));
    Focus.of(t.element(firstLabel)).requestFocus();
    await t.pumpAndSettle();
    final scroll = Scrollable.of(t.element(first)).position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await t.pumpAndSettle();
    expect(next.hitTestable(), findsNothing);

    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    final nextLabel = find.descendant(of: next, matching: find.text('B'));
    expect(Focus.of(t.element(nextLabel)).hasPrimaryFocus, isTrue);
    expect(next.hitTestable(), findsOneWidget);
    expect(t.widget<FilterChip>(next).selected, isFalse);
    await t.sendKeyEvent(LogicalKeyboardKey.space);
    await t.pumpAndSettle();
    expect(t.widget<FilterChip>(next).selected, isTrue);
  });

  for (final count in [4, 400]) {
    testWidgets('export summary sends matching clips to review, count=$count', (
      t,
    ) async {
      final fixture = harness.fixture();
      final clips = [
        for (var i = 0; i <= count; i++)
          {
            ...fixture.candidates.first,
            'id': 'shot$i',
            'event_time_ms': i * 1000,
            'tier': i == count ? 'suspect' : 'must',
            'tags': [fixture.players[i % 4 == 2 ? 1 : 0]],
          },
      ];
      final transport = _Transport()
        ..candidates = clips
        ..names['b'] = 'A'
        ..owners.addAll({
          for (var i = 0; i <= count; i++)
            if (i % 4 != 3) 'shot$i': i % 4 == 1 ? 'b' : 'a',
        });
      final app = await harness.pump(
        t,
        harness.FakeProject()..initial = fixture.copyWith(candidates: clips),
        path: '/export',
        session: _session(transport),
      );

      Future<void> checkReview(List<String> expected) async {
        expect(find.text('去审核页看这 ${expected.length} 段 →'), findsOneWidget);
        final scope = find
            .ancestor(
              of: key('export-selection-summary'),
              matching: find.byType(CsCard),
            )
            .first;
        expect(
          find.descendant(of: scope, matching: find.byType(ExpansionTile)),
          findsNothing,
        );
        expect(
          find.descendant(of: scope, matching: find.byType(ListView)),
          findsNothing,
        );
        await _tap(t, key('export-review-selection'));
        expect(key('export-review-banner'), findsOneWidget);
        if (expected.isEmpty) {
          expect(find.byKey(const Key('review-filter-banner')), findsOneWidget);
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith(
                    'candidate-row-',
                  ),
            ),
            findsNothing,
          );
        } else {
          final list = find
              .ancestor(
                of: key('candidate-row-${expected.first}'),
                matching: find.byType(ListView),
              )
              .first;
          final delegate =
              t.widget<ListView>(list).childrenDelegate
                  as SliverChildBuilderDelegate;
          expect(delegate.estimatedChildCount, 2 * expected.length - 1);
          // Read the same lazy row builder used as each candidate scrolls into view.
          expect(
            [
              for (var i = 0; i < expected.length; i++)
                delegate.builder(t.element(list), 2 * i)!.key,
            ],
            [for (final id in expected) ValueKey('candidate-row-$id')],
          );
        }
        app.router.go('/export');
        await t.pumpAndSettle();
      }

      expect(find.textContaining('待辨认 ${count ~/ 4} 段'), findsOneWidget);
      await checkReview([for (var i = 0; i < count; i++) 'shot$i']);
      await _tap(t, find.widgetWithText(FilterChip, '三分'));
      await checkReview([for (var i = 2; i < count; i += 4) 'shot$i']);
      await _tap(t, key('export-tier-must'));
      await checkReview([]);
      await _tap(t, key('shooter-export-scope'));
      await _tap(t, find.widgetWithText(FilterChip, '科比'));
      await _tap(t, key('export-person-a'));
      expect(find.textContaining('共导出 1 个 MP4'), findsOneWidget);
      expect(find.textContaining('以投篮人姓名命名'), findsOneWidget);
      await checkReview([for (var i = 0; i < count; i += 4) 'shot$i']);
      await _tap(t, key('export-person-b'));
      expect(find.textContaining('共导出 2 个 MP4'), findsOneWidget);
      await checkReview([
        for (var i = 0; i < count; i++)
          if (i % 4 < 2) 'shot$i',
      ]);
      await _tap(t, key('export-tier-must'));
      expect(find.textContaining('共导出 0 个 MP4'), findsOneWidget);
      await checkReview([]);
    });
  }

  testWidgets(
    'export action explains identification and prompts only when ready',
    (t) async {
      final transport = _Transport()..owners['c0'] = 'a';
      final app = await harness.pump(
        t,
        harness.FakeProject(),
        path: '/export',
        session: _session(transport),
      );
      await _tap(t, key('shooter-export-scope'));
      final start = key('export-start');
      final disabledColor = AppColors.of(t.element(start)).textTertiary;
      void expectDisabledLabel() {
        final label = find.byWidget(t.widget<CsButton>(start).label);
        expect(
          DefaultTextStyle.of(t.element(label)).style.color,
          disabledColor,
        );
        expect(
          find.descendant(
            of: start,
            matching: find.byWidgetPredicate(
              (w) => w is Opacity && w.opacity < 1,
            ),
          ),
          findsNothing,
        );
      }

      final location = find.text('下一步选择保存位置。');
      final wait = find.text('识别完成后可开始导出');
      expect(t.widget<CsButton>(start).onPressed, isNotNull);
      expect(location, findsOneWidget);
      transport.state = 'running';
      final model = app.container.read(shooterGroupingProvider);
      await model.reload();
      await t.pump();
      expect(t.widget<CsButton>(start).onPressed, isNull);
      expectDisabledLabel();
      final spinner = find.descendant(
        of: start,
        matching: find.byType(CircularProgressIndicator),
      );
      expect(t.widget<CircularProgressIndicator>(spinner).color, disabledColor);
      expect(wait, findsOneWidget);
      expect(location, findsNothing);
      final actions = find
          .ancestor(of: start, matching: find.byType(Wrap))
          .first;
      expect(find.descendant(of: actions, matching: wait), findsOneWidget);
      final settingsBottom = t.getBottomLeft(key('export-setting-mode')).dy;
      expect(
        t.getTopLeft(wait).dy - settingsBottom,
        greaterThanOrEqualTo(Spacing.lg),
      );
      transport.state = 'completed';
      await model.reload();
      await t.pumpAndSettle();
      expect(wait, findsNothing);
      expect(location, findsOneWidget);
      await _tap(t, key('export-tier-must'));
      expect(t.widget<CsButton>(start).onPressed, isNull);
      expectDisabledLabel();
      final icon = find.descendant(of: start, matching: find.byType(Icon));
      expect(t.widget<Icon>(icon).color, disabledColor);
      expect(wait, findsNothing);
      expect(location, findsNothing);
    },
  );

  testWidgets('shooter export without tags keeps per-shooter output mode', (
    t,
  ) async {
    final transport = _Transport()
      ..state = 'completed'
      ..owners['c0'] = 'a';
    final project = harness.FakeProject();
    project.initial = project.initial.copyWith(players: const []);
    await harness.pump(
      t,
      project,
      session: _session(transport),
      path: '/export',
      outputPicker: _DirectoryPicker(),
    );
    await _tap(t, key('shooter-export-scope'));
    await _tap(t, key('export-start'));
    expect(
      transport.calls.lastWhere((call) => call.$1 == 'start_export').$2['mode'],
      'merge_by_player',
    );
    await _tap(t, find.widgetWithText(ChoiceChip, '按筛选导出'));
    expect(find.text('合并成一个视频'), findsOneWidget);
  });

  testWidgets(
    'shooter export includes assigned non-shots only when requested',
    (t) async {
      final transport = _Transport()..state = 'completed';
      transport.candidates = [
        for (final clip in harness.fixture().candidates)
          if (clip['id'] == 'c5') {...clip, 'is_non_shot': true} else clip,
      ];
      transport.owners.addAll({'c3': 'a', 'c5': 'a'});
      final project = harness.FakeProject();
      project.initial = project.initial.copyWith(
        candidates: [
          for (final clip in project.initial.candidates)
            if (clip['id'] == 'c5') {...clip, 'is_non_shot': true} else clip,
        ],
      );
      await harness.pump(
        t,
        project,
        session: _session(transport),
        path: '/export',
        locale: const Locale('en'),
        outputPicker: _DirectoryPicker(),
      );
      await _tap(t, key('shooter-export-scope'));
      await _tap(t, key('export-tier-suspect'));
      expect(find.textContaining('Will export 1 clips'), findsOneWidget);
      var preview = transport.calls
          .lastWhere((e) => e.$1 == 'preview_shooter_export')
          .$2;
      expect(preview.containsKey('include_non_shot'), isFalse);
      await _tap(t, key('export-include-non-shot'));
      expect(find.textContaining('Will export 2 clips'), findsOneWidget);
      expect(find.byKey(const Key('export-include-non-shot')), findsOneWidget);
      expect(find.textContaining('Include non-shots'), findsWidgets);
      preview = transport.calls
          .lastWhere((e) => e.$1 == 'preview_shooter_export')
          .$2;
      expect(preview['include_non_shot'], isTrue);
      await _tap(t, key('export-start'));
      final sent = transport.calls.lastWhere((e) => e.$1 == 'start_export').$2;
      expect(sent['include_non_shot'], isTrue);
      expect(sent['player_scope'], 'shooter');
      await _tap(t, key('export-include-non-shot'));
      expect(find.textContaining('Will export 1 clips'), findsOneWidget);
      preview = transport.calls
          .lastWhere((e) => e.$1 == 'preview_shooter_export')
          .$2;
      expect(preview.containsKey('include_non_shot'), isFalse);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'shooter scope intersects tiers and tags, including empty people and review',
    (t) async {
      final transport = _Transport()
        ..state = 'completed'
        ..owners.addAll({'c0': 'a', 'c1': 'b', 'c3': 'a', 'c4': 'b'});
      final project = harness.FakeProject();
      final app = await harness.pump(
        t,
        project,
        session: _session(transport),
        path: '/export',
        outputPicker: _DirectoryPicker(),
      );
      await _tap(t, key('shooter-export-scope'));
      await _tap(t, key('export-setting-mode'));
      expect(find.text('合并成一个视频'), findsOneWidget);
      expect(find.text('每个片段单独导出'), findsOneWidget);
      expect(find.text('每人各合成一个视频（按投篮人）'), findsNWidgets(2));
      await _tap(t, find.text('每个片段单独导出'));
      expect(find.text('未进 0'), findsOneWidget);
      await _tap(t, key('export-tier-excluded'));
      expect(find.text('未进 0'), findsOneWidget);
      await _tap(t, key('export-setting-mode'));
      await _tap(t, find.text('每人各合成一个视频（按投篮人）').first);
      await _tap(t, key('export-tier-excluded'));
      await _tap(t, find.widgetWithText(FilterChip, '科比'));
      await _tap(t, key('export-person-a'));
      expect(find.text('去审核页看这 1 段 →'), findsOneWidget);
      expect(find.textContaining('c0'), findsNothing);
      await _tap(t, key('export-person-b'));
      expect(find.text('去审核页看这 2 段 →'), findsOneWidget);
      final preview = transport.calls
          .lastWhere((e) => e.$1 == 'preview_shooter_export')
          .$2;
      await _tap(t, key('export-start'));
      final sent = transport.calls.lastWhere((e) => e.$1 == 'start_export').$2;
      for (final field in ['player_ids', 'tiers', 'tags']) {
        expect(sent[field], preview[field]);
      }
      expect(sent['player_ids'], ['a', 'b']);
      expect(sent['tiers'], ['must']);
      expect(sent['tags'], ['p1']);
      await _tap(t, key('export-review-selection'));
      expect(key('candidate-row-c0'), findsOneWidget);
      expect(key('candidate-row-c1'), findsOneWidget);
      expect(key('candidate-row-c2'), findsNothing);
      app.router.go('/export');
      await t.pumpAndSettle();
      await _tap(t, key('export-person-a'));
      await _tap(t, key('export-person-b'));
      expect(find.text('去审核页看这 0 段 →'), findsOneWidget);
      await _tap(t, key('export-review-selection'));
      expect(find.byKey(const Key('export-review-banner')), findsOneWidget);
      expect(key('candidate-row-c0'), findsNothing);
      app.router.go('/export');
      await t.pumpAndSettle();
      await _tap(t, find.widgetWithText(ChoiceChip, '按筛选导出'));
      expect(find.text('将导出 3 段 · 00:27'), findsOneWidget);
      project.closeProject();
      await t.pumpAndSettle();
      expect(key('shooter-export-scope'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  for (final english in [false, true]) {
    testWidgets(
      'shifted manual clip reuses stable identity, pending and undo en=$english',
      (t) async {
        final transport = _Transport()
          ..state = 'completed'
          ..recheck = true
          ..names['stable-local-id'] = 'AJ'
          ..owners['c4'] = 'b';
        final app = await harness.pump(
          t,
          harness.FakeProject(),
          session: _session(transport),
          locale: Locale(english ? 'en' : 'zh'),
        );
        final label = find.text(
          english ? 'Needs review · Previously AJ' : '待复核 · 原投篮人 AJ',
        );
        expect(label, findsOneWidget);
        expect(transport.roster, isEmpty);
        Future<void> preview(bool present) async {
          app.router.go('/export');
          await t.pumpAndSettle();
          await _tap(t, key('shooter-export-scope'));
          // These clips are suspects: widen the default goals-only range.
          app.container.read(shooterSelectionProvider.notifier).state =
              TierSelection(tiers: const {'must', 'suspect'});
          final preview = await app.container.read(
            shooterPreviewProvider.future,
          );
          expect(
            preview.any(
              (clip) =>
                  clip['id'] == 'c3' && clip['shooter_id'] == 'stable-local-id',
            ),
            present,
          );
          app.router.go('/review');
          await t.pumpAndSettle();
        }

        await preview(false);
        await _tap(t, key('shooter-keep-previous'));
        expect(transport.calls.lastWhere((c) => c.$1 == 'edit_shooters').$2, {
          'project_root': '/synthetic',
          'op': 'assign',
          'candidate_ids': ['c3'],
          'shooter_id': 'stable-local-id',
        });
        expect(label, findsNothing);
        await preview(true);
        await _tap(t, key('shooter-undo'));
        expect(label, findsOneWidget);
        await preview(false);
        await _tap(t, key('shooter-keep-pending'));
        expect(transport.owners['c3'], isNull);
        expect(label, findsNothing);
        await _tap(t, key('shooter-undo'));
        await _tap(t, key('shooter-change'));
        await _tap(t, key('shooter-person-b'));
        expect(transport.owners['c3'], 'b');
        expect(label, findsNothing);
      },
    );
  }
  testWidgets(
    'unmatched decisions need an explicit eligible target from the same video',
    (t) async {
      final transport = _Transport()
        ..orphan = true
        ..recheck = true
        ..names['stable-local-id'] = 'AJ';
      final project = harness.FakeProject();
      project.initial = project.initial.copyWith(
        candidates: [
          for (final c in project.initial.candidates)
            {...c, 'video_id': c['id'] == 'c5' ? 'v2' : 'v1'},
        ],
      );
      await harness.pump(
        t,
        project,
        session: _session(transport),
        locale: const Locale('en'),
      );
      await _tap(t, key('shooter-orphans'));
      expect(find.textContaining('AJ'), findsWidgets);
      expect(find.textContaining('retired'), findsNothing);
      expect(find.textContaining('0:35.198'), findsOneWidget);
      expect(key('shooter-target-c3'), findsNothing);
      expect(key('shooter-target-c5'), findsNothing);
      expect(transport.calls.where((c) => c.$1 == 'edit_shooters'), isEmpty);
      await _tap(t, key('shooter-target-c4'));
      expect(transport.calls.lastWhere((c) => c.$1 == 'edit_shooters').$2, {
        'project_root': '/synthetic',
        'op': 'restore_orphan',
        'orphan_id': 'old-1',
        'candidate_id': 'c4',
      });
      expect(key('shooter-orphans'), findsNothing);
      await _tap(t, key('shooter-undo'));
      expect(key('shooter-orphans'), findsOneWidget);
    },
  );

  testWidgets(
    'first visit with results explains visible groups and photo controls',
    (t) async {
      final transport = _Transport()
        ..state = 'completed'
        ..owners['c3'] = 'a';
      await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
        size: const Size(1180, 720),
      );
      expect(find.textContaining('分组可能有误，可以打开核对。'), findsOneWidget);
      expect(find.text('识别投篮人'), findsNothing);
      await _tap(t, find.text('查看分组'));
      expect(find.text('整理投篮人分组'), findsOneWidget);
      expect(key('shooter-workspace-group-a'), findsOneWidget);
      await _tap(t, key('shooter-workspace-group-a'));
      await _tap(t, key('shooter-open-c3'));
      expect(find.text('原视频无法播放'), findsOneWidget);
      expect(key('shooter-image-watch'), findsNothing);
      expect(key('shooter-image-close'), findsNothing);
      await _tap(t, key('shooter-preview-close'));
      expect(key('shooter-workspace-clip-c3'), findsOneWidget);
    },
  );
  testWidgets(
    'batches clear suggestions only and moves a Shift range by drag and digit',
    (t) async {
      final transport = _Transport()
        ..state = 'completed'
        ..owners.addAll({'c3': 'a', 'c4': 'b'})
        ..suggestions.addAll({
          for (final id in ['c0', 'c1', 'c2'])
            id: [
              {'id': 'a', 'name': 'Alex', 'similarity': .91},
              {
                'id': 'b',
                'name': 'Blake',
                'similarity': id == 'c2' ? .89 : .61,
              },
            ],
        });
      await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
        size: const Size(1180, 720),
      );
      await _tap(t, key('shooter-show-groups'));
      await _tap(t, key('shooter-batch-a'));
      expect([transport.owners['c0'], transport.owners['c1']], ['a', 'a']);
      expect(transport.owners['c2'], isNull);
      await _tap(t, key('shooter-workspace-undo'));
      // The "looks like" bar is optional; dismiss it like a reviewer would.
      await _tap(t, key('shooter-like-dismiss'));
      await _tap(t, key('shooter-pick-c0'));
      await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await _tap(t, key('shooter-workspace-clip-c2'));
      await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await t.dragFrom(
        t.getCenter(key('shooter-workspace-clip-c0')),
        t.getCenter(key('shooter-workspace-group-b')) -
            t.getCenter(key('shooter-workspace-clip-c0')),
      );
      await t.pumpAndSettle();
      expect(
        [
          for (final id in ['c0', 'c1', 'c2']) transport.owners[id],
        ],
        ['b', 'b', 'b'],
      );
      await _tap(t, key('shooter-workspace-undo'));
      await _tap(t, key('shooter-pick-c2'));
      await t.sendKeyEvent(LogicalKeyboardKey.keyA);
      await t.pumpAndSettle();
      expect(transport.owners['c2'], 'a');
      expect(transport.owners['c0'], isNull);

      final grid = find.byKey(
        const PageStorageKey('shooter-workspace-clips-null'),
      );
      t
          .state<ScrollableState>(
            find.descendant(of: grid, matching: find.byType(Scrollable)),
          )
          .position
          .jumpTo(0);
      await t.pumpAndSettle();
      await t.tap(key('shooter-pick-c0').hitTestable());
      await t.pumpAndSettle();
      final start = t.getCenter(key('shooter-workspace-clip-c1'));
      final drag = await t.startGesture(start);
      await drag.moveTo(start + const Offset(25, 0));
      await drag.moveTo(t.getCenter(key('shooter-workspace-group-b')));
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: key('shooter-pick-c1'),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: key('shooter-pick-c0'),
          matching: find.byIcon(Icons.check),
        ),
        findsNothing,
      );
      await drag.up();
      await t.pumpAndSettle();
      expect(transport.owners['c0'], isNull);
      expect(transport.owners['c1'], 'b');
    },
  );
  for (final lang in ['zh', 'en']) {
    final english = lang == 'en';
    testWidgets('create an empty game group by name ($lang)', (t) async {
      final transport = _Transport()..state = 'completed';
      await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
        size: const Size(900, 660),
        locale: Locale(lang),
      );
      await _tap(t, key('shooter-show-groups'));
      await harness.screenshot(t, '$lang-empty');
      await _tap(t, key('shooter-create-group'));
      final field = find.byType(TextField);
      expect(
        t.widget<TextField>(field).controller!.text,
        english ? 'New group 1' : '新分组 1',
      );
      final label = english ? 'Blue team' : '蓝队';
      await t.enterText(field, label);
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      final row = key('shooter-workspace-group-local-1');
      expect(
        find.descendant(of: row, matching: find.text(label)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.text('A')),
        findsOneWidget,
      );
      expect(
        find.text(english ? 'This group has no clips yet' : '这组还没有片段'),
        findsOneWidget,
      );
      expect(transport.owners, isEmpty);
      final editor = t.widget<EditableText>(
        find.descendant(
          of: key('shooter-workspace-name'),
          matching: find.byType(EditableText),
        ),
      );
      expect(editor.focusNode.hasPrimaryFocus, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      await harness.screenshot(t, '$lang-created');
      t.view.physicalSize = const Size(580, 650);
      await t.pumpAndSettle();
      await _tap(t, key('shooter-create-group'));
      expect(
        t.widget<TextField>(field).controller!.text,
        english ? 'New group 2' : '新分组 2',
      );
      await _tap(t, find.text(english ? 'Cancel' : '取消'));
      expect(transport.createdGroups, hasLength(1));
      await _tap(t, key('shooter-workspace-group-pending'));
      await _tap(t, key('shooter-pick-c0'));
      await t.sendKeyEvent(LogicalKeyboardKey.keyA);
      await t.pumpAndSettle();
      expect(transport.owners['c0'], 'local-1');
      expect(t.takeException(), isNull);
    });

    testWidgets(
      'drop selected clips below the list to create a game group ($lang)',
      (t) async {
        final transport = _Transport()
          ..state = 'completed'
          ..owners['c3'] = 'a';
        await harness.pump(
          t,
          harness.FakeProject(),
          session: _session(transport),
          size: const Size(900, 660),
          locale: Locale(lang),
        );
        await _tap(t, key('shooter-show-groups'));
        await _tap(t, key('shooter-pick-c0'));
        await _tap(t, key('shooter-pick-c1'));
        final start = t.getCenter(key('shooter-workspace-clip-c0'));
        final drag = await t.startGesture(start);
        await drag.moveTo(start + const Offset(25, 0));
        await t.pump();
        await drag.moveTo(t.getCenter(key('shooter-new-group-drop')));
        await t.pumpAndSettle();
        expect(
          find.text(english ? 'Drop to create a group' : '松手新建分组'),
          findsOneWidget,
        );
        if (english) {
          for (final text in t.widgetList<Text>(
            find.descendant(
              of: key('shooter-workspace-page'),
              matching: find.byType(Text),
            ),
          )) {
            expect(text.data ?? '', isNot(matches(RegExp(r'[一-鿿]'))));
          }
        }
        await harness.screenshot(t, '$lang-dragging');
        expect(t.takeException(), isNull);
        await drag.up();
        await t.pumpAndSettle();
        expect(transport.owners, {'c3': 'a', 'c0': 'local-1', 'c1': 'local-1'});
        expect(
          t
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasPrimaryFocus,
          isTrue,
        );
        final row = key('shooter-workspace-group-local-1');
        expect(
          find.descendant(
            of: row,
            matching: find.text(english ? 'New group 2' : '新分组 2'),
          ),
          findsOneWidget,
        );
        expect(key('shooter-workspace-clip-c0'), findsOneWidget);
        expect(key('shooter-workspace-clip-c1'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'workspace assigns selected clips using the 18 displayed keycaps',
    (t) async {
      const caps = 'ASDFGQWERTHJKLYUIO';
      final transport = _Transport()..state = 'completed';
      for (var i = 0; i < 20; i++) {
        transport.owners['seed-$i'] = 'group-$i';
        transport.names['group-$i'] = 'Player ${i + 1}';
      }
      transport.suggestions['pending'] = [
        {'id': 'group-0', 'name': 'Player 1'},
      ];
      final project = harness.FakeProject();
      project.initial = project.initial.copyWith(
        candidates: [
          for (final id in ['pending', ...transport.owners.keys])
            {
              'id': id,
              'tier': 'must',
              'review_status': 'included',
              'event_time_ms': 1000,
            },
        ],
      );
      await harness.pump(
        t,
        project,
        session: _session(transport),
        size: const Size(1400, 1650),
      );
      await _tap(t, key('shooter-show-groups'));
      // The initial card has focus even before it is checked.
      await t.sendKeyEvent(LogicalKeyboardKey.keyO);
      await t.pumpAndSettle();
      expect(transport.owners['pending'], 'group-17');
      await _tap(t, key('shooter-workspace-undo'));

      for (var i = 0; i < caps.length; i++) {
        final row = key('shooter-workspace-group-group-$i');
        expect(
          find.descendant(of: row, matching: find.text(caps[i])),
          findsOneWidget,
          reason: 'Keycap for group ${i + 1}',
        );
        for (final shortcut in {shooterShortcutKey(i)!}) {
          await _tap(t, key('shooter-pick-pending'));
          if (i == 0) {
            for (final unbound in [
              LogicalKeyboardKey.digit0,
              LogicalKeyboardKey.numpad0,
              LogicalKeyboardKey.keyP,
            ]) {
              await t.sendKeyEvent(unbound);
            }
            await t.pumpAndSettle();
            expect(transport.owners['pending'], isNull);
          }
          await t.sendKeyEvent(shortcut);
          await t.pumpAndSettle();
          expect(
            transport.owners['pending'],
            'group-$i',
            reason: shortcut.keyLabel,
          );
          await _tap(t, key('shooter-workspace-undo'));
        }
      }
      final extra = key('shooter-workspace-group-group-19');
      await t.scrollUntilVisible(
        extra,
        250,
        scrollable: find.descendant(
          of: key('shooter-workspace-groups'),
          matching: find.byType(Scrollable),
        ),
      );
      expect(extra, findsOneWidget);
      // Name, the quiet dot that stands in for a missing key, and the count.
      expect(
        find.descendant(of: extra, matching: find.byType(Text)),
        findsNWidgets(3),
      );
    },
  );

  for (final modifier in [
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.controlLeft,
  ]) {
    testWidgets(
      'cursor advances independently of checks and supports ${modifier.keyLabel} shortcuts',
      (t) async {
        final transport = _Transport()
          ..state = 'completed'
          ..owners['c5'] = 'b';
        await harness.pump(
          t,
          harness.FakeProject(),
          session: _session(transport),
          size: const Size(1180, 860),
        );
        await _tap(t, key('shooter-show-groups'));
        Future<void> chord(LogicalKeyboardKey letter) async {
          await t.sendKeyDownEvent(modifier);
          await t.sendKeyEvent(letter);
          await t.sendKeyUpEvent(modifier);
          await t.pumpAndSettle();
        }

        await _tap(t, key('shooter-workspace-clip-c1'));
        expect(find.text('已选 1 段'), findsOneWidget);
        await t.sendKeyDownEvent(modifier);
        await _tap(t, key('shooter-workspace-clip-c1'));
        await _tap(t, key('shooter-workspace-clip-c2'));
        await t.sendKeyUpEvent(modifier);
        expect(find.text('已选 2 段'), findsOneWidget);
        await _tap(t, key('shooter-workspace-clip-c2'));
        expect(find.text('已选 1 段'), findsOneWidget);
        await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await t.pumpAndSettle();
        await t.sendKeyEvent(LogicalKeyboardKey.keyA);
        await t.pumpAndSettle();
        expect(transport.owners, {'c5': 'b', 'c1': 'b'});
        await t.sendKeyEvent(LogicalKeyboardKey.keyA);
        await t.pumpAndSettle();
        expect(transport.owners['c4'], 'b');
        await chord(LogicalKeyboardKey.keyZ);
        expect(transport.owners['c4'], isNull);
        await chord(LogicalKeyboardKey.keyA);
        expect(find.text('已选 4 段'), findsOneWidget);
        final focus = FocusManager.instance.primaryFocus;
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        expect(FocusManager.instance.primaryFocus, same(focus));
        expect(find.text('已选 0 段'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'assigning from a named group resumes at the first pending clip',
    (t) async {
      final transport = _Transport()
        ..state = 'completed'
        ..owners.addAll({'c4': 'a', 'c5': 'b'});
      await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
        size: const Size(1000, 600),
      );
      await _tap(t, key('shooter-show-groups'));
      await _tap(t, key('shooter-workspace-group-a'));
      await _tap(t, key('shooter-workspace-clip-c4'));
      await t.sendKeyEvent(LogicalKeyboardKey.keyS);
      await t.pumpAndSettle();
      expect(transport.owners['c4'], 'b');
      expect(key('shooter-workspace-clip-c0'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.keyS);
      await t.pumpAndSettle();
      expect(transport.owners['c0'], 'b');
      expect(
        transport.calls
            .lastWhere((call) => call.$2['op'] == 'assign')
            .$2['candidate_ids'],
        ['c0'],
      );
    },
  );

  testWidgets(
    'clicked card and arrow focus assign immediately; checks take priority',
    (t) async {
      final transport = _Transport()
        ..state = 'completed'
        ..owners['c5'] = 'b';
      await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
        size: const Size(1180, 860),
      );
      await _tap(t, key('shooter-show-groups'));
      await _tap(t, key('shooter-workspace-clip-c1'));
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.keyA);
      await t.pumpAndSettle();
      expect(transport.owners['c1'], 'b');
      await _tap(t, key('shooter-workspace-undo'));
      await _tap(t, key('shooter-pick-c0'));
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pumpAndSettle();
      final focused = FocusManager.instance.primaryFocus!;
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus, same(focused));
      expect(find.text('已选 0 段'), findsOneWidget);
      final firstY = t.getCenter(key('shooter-workspace-clip-c0')).dy;
      final below = ['c1', 'c2', 'c3', 'c4'].firstWhere(
        (id) => t.getCenter(key('shooter-workspace-clip-$id')).dy > firstY,
      );
      await t.sendKeyEvent(LogicalKeyboardKey.keyA);
      await t.pumpAndSettle();
      expect(transport.owners[below], 'b');
      await _tap(t, key('shooter-pick-c0'));
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.keyA);
      await t.pumpAndSettle();
      expect(
        transport.calls
            .lastWhere((c) => c.$2['op'] == 'assign')
            .$2['candidate_ids'],
        ['c0'],
      );
      await _tap(t, key('shooter-pick-c1'));
      await _tap(t, key('shooter-clear-selection'));
      expect(find.text('已选 0 段'), findsOneWidget);
    },
  );

  test(
    'score loop clips only at source boundaries and caps output quality',
    () {
      expect(shooterLoopWindow(7123, 10000), (startMs: 4123, endMs: 8123));
      expect(shooterLoopWindow(380, 11000), (startMs: 0, endMs: 1380));
      expect(shooterLoopWindow(9950, 10000), (startMs: 6950, endMs: 10000));
      expect(shooterLoopWindow(500, 700), (startMs: 0, endMs: 700));
      final args = shooterLoopArguments(
        'original.mp4',
        7123,
        10000,
        hardwareDecode: false,
      );
      String option(String flag) => args[args.indexOf(flag) + 1];
      expect(option('-i'), 'original.mp4');
      expect(option('-ss'), '4.123');
      expect(option('-t'), '4.0');
      expect(option('-vf'), "scale='min(iw,1280)':-2");
      expect(option('-fpsmax'), '30');
      expect(option('-q:v'), '5');
    },
  );

  testWidgets('decoded loop stays visible during a cold frame change and wrap', (
    t,
  ) async {
    final first = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEElEQVR4nGP8zwACTGCSAQANHQEDgslx/wAAAABJRU5ErkJggg==',
    );
    final second = Uint8List.fromList(first);
    const step = Duration(milliseconds: 40);
    await t.pumpWidget(
      MaterialApp(
        home: ShooterLoopFrames(
          frames: [first, second],
          playing: true,
          frameTime: step,
        ),
      ),
    );
    final raw = find.descendant(
      of: find.byType(ShooterLoopFrames),
      matching: find.byType(RawImage),
    );
    for (var i = 0; i < 50 && raw.evaluate().isEmpty; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await t.pump();
    }
    expect(t.widget<RawImage>(raw).image, isNotNull);
    Uint8List source() =>
        (t
                    .widget<Image>(
                      find.descendant(
                        of: find.byType(ShooterLoopFrames),
                        matching: find.byType(Image),
                      ),
                    )
                    .image
                as MemoryImage)
            .bytes;
    expect(source(), same(first));
    await t.pump(step);
    expect(source(), same(second));
    expect(
      t.widget<RawImage>(raw).image,
      isNotNull,
      reason: 'Keep the decoded pixels while the second stream loads.',
    );
    await t.pump(step);
    expect(source(), same(first));
    expect(
      t.widget<RawImage>(raw).image,
      isNotNull,
      reason: 'Keep the frame visible on wrap.',
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'V opens and closes the original once per press and restores checked focus',
    (t) async {
      final transport = _Transport()..state = 'completed';
      final project = harness.FakeProject();
      project.initial = project.initial.copyWith(
        video: {
          'id': 'v1',
          'source_path': '/synthetic/shot.mp4',
          'duration_ms': 90000,
        },
      );
      await harness.pump(
        t,
        project,
        session: _session(transport),
        size: const Size(1180, 720),
      );
      await _tap(t, key('shooter-show-groups'));
      await _tap(t, key('shooter-pick-c1'));
      final cursor = FocusManager.instance.primaryFocus;
      await t.sendKeyDownEvent(LogicalKeyboardKey.keyV);
      await t.pumpAndSettle();
      expect(key('shooter-preview-close'), findsOneWidget);
      expect(
        find.descendant(
          of: key('shooter-preview-close'),
          matching: find.text('V'),
        ),
        findsOneWidget,
      );
      await t.sendKeyRepeatEvent(LogicalKeyboardKey.keyV);
      await t.pumpAndSettle();
      expect(key('shooter-preview-close'), findsOneWidget);
      await t.sendKeyUpEvent(LogicalKeyboardKey.keyV);
      await t.sendKeyDownEvent(LogicalKeyboardKey.keyV);
      await t.pumpAndSettle();
      expect(key('shooter-preview-close'), findsNothing);
      await t.sendKeyRepeatEvent(LogicalKeyboardKey.keyV);
      await t.pumpAndSettle();
      expect(key('shooter-preview-close'), findsNothing);
      await t.sendKeyUpEvent(LogicalKeyboardKey.keyV);
      expect(FocusManager.instance.primaryFocus, same(cursor));
      expect(find.text('已选 1 段'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.keyV);
      await t.pumpAndSettle();
      expect(key('shooter-preview-close'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(key('shooter-preview-close'), findsNothing);
      expect(FocusManager.instance.primaryFocus, same(cursor));
      expect(find.text('已选 1 段'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.text('已选 0 段'), findsOneWidget);
    },
  );

  testWidgets(
    'default focus stays still and hover or Space requests the loop',
    (t) async {
      final transport = _Transport()..state = 'completed';
      final project = harness.FakeProject();
      project.initial = project.initial.copyWith(
        video: {
          'id': 'v1',
          'source_path': '/synthetic/shot.mp4',
          'duration_ms': 90000,
        },
      );
      await harness.pump(
        t,
        project,
        session: _session(transport),
        size: const Size(1180, 720),
      );
      await _tap(t, key('shooter-show-groups'));
      final card = key('shooter-workspace-clip-c0');
      final other = key('shooter-workspace-clip-c1');
      Finder preparing(Finder target) =>
          find.descendant(of: target, matching: find.text('正在生成预览'));
      await t.pump(const Duration(seconds: 2));
      expect(preparing(card), findsNothing);
      final mouse = await t.createGesture(kind: ui.PointerDeviceKind.mouse);
      await mouse.addPointer();
      await mouse.moveTo(t.getCenter(other));
      await t.pump(const Duration(milliseconds: 100));
      expect(preparing(other), findsNothing);
      await t.pump(const Duration(milliseconds: 200));
      expect(preparing(other), findsOneWidget);
      expect(preparing(card), findsNothing);
      await mouse.removePointer();
      await t.pump();
      expect(preparing(other), findsNothing);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
      expect(preparing(card), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
      expect(
        find.descendant(of: card, matching: find.text('预览已暂停')),
        findsOneWidget,
      );
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await t.pump();
      expect(preparing(card), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pump();
      expect(find.text('正在生成预览'), findsNothing);
      expect(key('shooter-preview-close'), findsNothing);
      expect(transport.calls.where((c) => c.$2['op'] == 'assign'), isEmpty);
    },
  );

  testWidgets(
    'arrows stay in the grid, reveal rows and Enter confirms only the focused first suggestion',
    (t) async {
      final transport = _Transport()..state = 'completed';
      final project = harness.FakeProject();
      final candidates = <JsonMap>[];
      for (var i = 0; i < 24; i++) {
        final id = 'shot-$i';
        candidates.add({
          'id': id,
          'event_time_ms': i * 1000,
          'tier': 'must',
          'review_status': 'included',
        });
        transport.suggestions[id] = [
          {'id': 'a', 'name': 'Alex'},
          {'id': 'b', 'name': 'Blake'},
        ];
      }
      project.initial = project.initial.copyWith(candidates: candidates);
      await harness.pump(
        t,
        project,
        session: _session(transport),
        size: const Size(1180, 720),
      );
      await _tap(t, key('shooter-show-groups'));
      final firstY = t.getCenter(key('shooter-workspace-clip-shot-0')).dy;
      final columns = candidates.takeWhile((row) {
        final f = key('shooter-workspace-clip-${row['id']}');
        return f.evaluate().isNotEmpty && t.getCenter(f).dy == firstY;
      }).length;
      expect(columns, greaterThan(1));
      final grid = find.byKey(
        const PageStorageKey('shooter-workspace-clips-null'),
      );
      for (var i = 0; i < (24 / columns).ceil() + 2; i++) {
        await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await t.pumpAndSettle();
      }
      await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await t.pumpAndSettle();
      final target = ((23 ~/ columns) - 1) * columns;
      final button = key('shooter-suggestion-shot-$target-0');
      expect(button.hitTestable(), findsOneWidget);
      expect(
        t.getRect(button).bottom,
        lessThanOrEqualTo(t.getRect(grid).bottom + .5),
      );
      expect(transport.owners, isEmpty);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(transport.owners, {'shot-$target': 'a'});
      expect(key('shooter-preview-close'), findsNothing);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pumpAndSettle();
      expect(transport.owners.length, 1);
      expect(transport.calls.where((call) => call.$2['op'] == 'undo'), isEmpty);
    },
  );

  testWidgets(
    'full page guide is shown once, help reopens it and Back protects the selection',
    (t) async {
      SharedPreferences.setMockInitialValues({
        onboardingStepsPrefsKey: allOnboardingStepIds,
      });
      final transport = _Transport()
        ..state = 'completed'
        ..owners['c3'] = 'a';
      await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
        size: const Size(1180, 720),
      );
      await _tap(t, key('shooter-show-groups'));
      expect(key('shooter-workspace-guide'), findsOneWidget);
      await _tap(t, key('shooter-guide-done'));
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.tapAt(const Offset(1100, 680));
      await t.pumpAndSettle();
      expect(key('shooter-workspace-page'), findsOneWidget);
      expect(
        t.getRect(key('shooter-workspace-page')),
        Offset.zero & const Size(1180, 720),
      );
      await _tap(t, key('shooter-pick-c0'));
      await _tap(t, key('shooter-workspace-back'));
      await _tap(t, key('shooter-stay'));
      await _tap(t, key('shooter-workspace-more'));
      await _tap(t, find.text('按投篮人导出'));
      await _tap(t, find.text('返回分组'));
      expect(find.text('已选 1 段'), findsOneWidget);
      await _tap(t, key('shooter-workspace-back'));
      await _tap(t, key('shooter-leave'));
      expect(key('shooter-workspace-page'), findsNothing);
      await _tap(t, key('shooter-show-groups'));
      expect(key('shooter-workspace-guide'), findsNothing);
      await _tap(t, key('shooter-workspace-help'));
      expect(key('shooter-workspace-guide'), findsOneWidget);
      expect(
        transport.calls.where((call) => call.$1 == 'edit_shooters'),
        isEmpty,
      );
    },
  );
  testWidgets(
    'workspace opens pending and accepts suggestions by keyboard and click',
    (t) async {
      final people = [
        {'id': 'a', 'name': 'Alex'},
        {'id': 'b', 'name': 'Blake'},
        {'id': 'z', 'name': '球员 3', 'anonymous': true},
      ];
      final transport = _Transport()
        ..state = 'completed'
        ..owners.addAll({'c3': 'a', 'c4': 'b', 'c5': 'z'})
        ..names.addAll({
          for (final person in people)
            person['id'] as String: person['name'] as String,
        })
        ..suggestions.addAll({'c0': people, 'c1': people});
      await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
        size: const Size(1180, 720),
        locale: const Locale('en'),
      );
      await _tap(t, key('shooter-show-groups'));
      expect(
        find.byKey(const PageStorageKey('shooter-workspace-clips-null')),
        findsOneWidget,
      );
      expect(key('shooter-workspace-clip-c3'), findsNothing);
      expect(key('shooter-suggestion-c0-2'), findsOneWidget);
      expect(
        find.descendant(
          of: key('shooter-suggestion-c0-2'),
          matching: find.text('Player 3'),
        ),
        findsOneWidget,
      );
      expect(transport.owners['c0'], isNull);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(transport.owners['c0'], 'a');
      expect(key('shooter-workspace-clip-c0'), findsNothing);
      await _tap(t, key('shooter-suggestion-c1-1'));
      expect(transport.owners['c1'], 'b');
      expect(transport.owners['c2'], isNull);
      expect(
        transport.calls.where((call) => call.$1 == 'edit_shooters').length,
        2,
      );
    },
  );
  testWidgets(
    'workspace reveals the next suggested clip before a second Enter',
    (t) async {
      const first = 'pending-0';
      const next = 'pending-8';
      const people = [
        {'id': 'a', 'name': 'Alex'},
      ];
      final transport = _Transport()
        ..state = 'completed'
        ..names['a'] = 'Alex'
        ..suggestions.addAll({first: people, next: people});
      final project = harness.FakeProject();
      project.initial = project.initial.copyWith(
        candidates: [
          for (var i = 0; i < 36; i++)
            {
              'id': 'pending-$i',
              'event_time_ms': (i + 1) * 1000,
              'tier': 'must',
              'review_status': 'pending',
            },
        ],
      );
      await harness.pump(
        t,
        project,
        session: _session(transport),
        size: const Size(1180, 720),
        locale: const Locale('en'),
      );
      await _tap(t, key('shooter-show-groups'));
      final nextButton = key('shooter-suggestion-$next-0');
      expect(nextButton.hitTestable(), findsNothing);

      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(transport.owners[first], 'a');
      expect(transport.owners[next], isNull);
      final grid = find.byKey(
        const PageStorageKey('shooter-workspace-clips-null'),
      );
      final nextWasVisible =
          nextButton.hitTestable().evaluate().isNotEmpty &&
          t.getRect(nextButton).bottom <= t.getRect(grid).bottom;

      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(
        transport.owners[next],
        nextWasVisible ? equals('a') : isNull,
        reason: 'Enter may only confirm a visible card',
      );
      expect(
        nextWasVisible,
        isTrue,
        reason: 'Focus should reveal the next card',
      );
    },
  );
  testWidgets(
    'shooter name composition keeps focus through submit and candidate cancellation',
    (t) async {
      final transport = _Transport()
        ..state = 'completed'
        ..owners['c3'] = 'a';
      await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
      );
      await _tap(t, key('shooter-show-groups'));
      await _tap(t, key('shooter-workspace-group-a'));
      await _tap(t, key('shooter-workspace-rename'));
      final field = key('shooter-workspace-name');
      await t.showKeyboard(field);
      const marked = TextEditingValue(
        text: 'xiao',
        selection: TextSelection.collapsed(offset: 4),
        composing: TextRange(start: 0, end: 4),
      );
      t.testTextInput.updateEditingValue(marked);
      await t.pump();
      expect(
        t.widget<TextButton>(find.widgetWithText(TextButton, '保存')).onPressed,
        isNull,
      );
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      expect(await t.sendKeyEvent(LogicalKeyboardKey.space), isFalse);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(await t.sendKeyEvent(LogicalKeyboardKey.arrowDown), isFalse);
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pump();
      expect(field, findsOneWidget);
      expect(t.widget<TextField>(field).controller!.value, marked);
      expect(t.testTextInput.isVisible, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pump();
      expect(field, findsOneWidget);
      expect(transport.calls.where((c) => c.$2['op'] == 'rename'), isEmpty);
      // The platform commits its candidate, then a new Enter submits the name.
      t.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '小明',
          selection: TextSelection.collapsed(offset: 2),
        ),
      );
      await t.pump();
      expect(field, findsOneWidget);
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(transport.names['a'], '小明');
      expect(
        transport.calls.where((c) => c.$2['op'] == 'rename'),
        hasLength(1),
      );
    },
  );

  testWidgets(
    'removing a renamed shooter from the game keeps the other group and supports undo',
    (t) async {
      final transport = _Transport()
        ..state = 'completed'
        ..owners.addAll({'c3': 'a', 'c4': 'a', 'c5': 'b'});
      final project = harness.FakeProject();
      project.initial = project.initial.copyWith(
        candidates: [
          for (final c in project.initial.candidates)
            {...c, 'tier': 'suspect', 'review_status': 'pending'},
        ],
      );
      await harness.pump(
        t,
        project,
        session: _session(transport),
        locale: const Locale('en'),
      );
      await _tap(t, key('shooter-show-groups'));
      await _tap(t, key('shooter-workspace-group-a'));
      final more = key('shooter-workspace-more');
      final remove = find.text('Remove from this game');
      await _tap(t, more);
      expect(remove, findsOneWidget);
      await _tap(t, remove);
      await _tap(t, find.text('Cancel'));
      expect(transport.owners['c3'], 'a');
      await _tap(t, key('shooter-workspace-rename'));
      await t.enterText(key('shooter-workspace-name'), 'Captain');
      // The unnamed group opens blank, so Save enables on the frame after typing.
      await t.pumpAndSettle();
      await _tap(t, find.text('Save'));
      await _tap(t, more);
      await _tap(t, remove);
      expect(find.textContaining('Captain'), findsWidgets);
      await _tap(t, key('shooter-remove-confirm'));
      expect(key('shooter-workspace-group-a'), findsNothing);
      expect(key('shooter-workspace-group-b'), findsOneWidget);
      expect(transport.owners, {'c3': null, 'c4': null, 'c5': 'b'});
      expect(key('shooter-workspace-clip-c3'), findsOneWidget);
      await _tap(t, key('shooter-workspace-undo'));
      expect(key('shooter-workspace-group-a'), findsOneWidget);
      expect(transport.names['a'], 'Captain');
      expect(transport.owners['c4'], 'a');
    },
  );

  testWidgets('invert selection complements only the current group', (t) async {
    final transport = _Transport()
      ..state = 'completed'
      ..owners.addAll({'c3': 'a', 'c4': 'a', 'c5': 'b'});
    final project = harness.FakeProject();
    project.initial = project.initial.copyWith(
      candidates: [
        for (final c in project.initial.candidates)
          {...c, 'tier': 'suspect', 'review_status': 'pending'},
      ],
    );
    await harness.pump(t, project, session: _session(transport));
    await _tap(t, key('shooter-show-groups'));
    await _tap(t, key('shooter-workspace-group-a'));
    await _tap(t, key('shooter-pick-c3'));
    final invert = find.text('反选');
    expect(invert, findsOneWidget);
    await _tap(t, invert);
    Finder check(String id) => find.descendant(
      of: key('shooter-pick-$id'),
      matching: find.byIcon(Icons.check),
    );
    expect(check('c3'), findsNothing);
    expect(check('c4'), findsOneWidget);
    await _tap(t, find.text('全选'));
    await _tap(t, invert);
    expect(t.widget<FilledButton>(key('shooter-move')).onPressed, isNull);
    await _tap(t, invert);
    expect(check('c3'), findsOneWidget);
    expect(check('c4'), findsOneWidget);
    expect(
      transport.calls.where((call) => call.$1 == 'edit_shooters'),
      isEmpty,
    );
  });

  testWidgets(
    'workspace keeps the source group through cancel, single and batch corrections',
    (t) async {
      final project = harness.FakeProject();
      project.initial = project.initial.copyWith(
        candidates: [
          for (final c in project.initial.candidates)
            {...c, 'tier': 'suspect', 'review_status': 'pending'},
        ],
      );
      final transport = _Transport()
        ..state = 'completed'
        ..owners.addAll({'c3': 'a', 'c4': 'b', 'c5': 'c'})
        ..names['c'] = 'C';
      await harness.pump(
        t,
        project,
        session: _session(transport),
        size: const Size(840, 600),
        locale: const Locale('en'),
      );
      await _tap(t, key('shooter-show-groups'));
      await _tap(t, key('shooter-workspace-group-pending'));
      await _tap(t, key('shooter-workspace-select'));
      expect(t.widget<FilledButton>(key('shooter-move')).onPressed, isNull);
      await _tap(t, key('shooter-workspace-clip-c0'));
      await _tap(t, key('shooter-workspace-clip-c1'));
      await _tap(t, key('shooter-move'));
      expect(find.text('Target shooter'), findsOneWidget);
      await _tap(t, key('shooter-workspace-group-b'));
      expect(find.text('2 selected · Move to B'), findsOneWidget);
      await _tap(t, key('shooter-workspace-cancel-target'));
      expect(find.text('2 selected'), findsOneWidget);
      expect(transport.calls.where((c) => c.$1 == 'edit_shooters'), isEmpty);
      await _tap(t, key('shooter-move'));
      await _tap(t, key('shooter-workspace-group-b'));
      await _tap(t, key('shooter-move'));
      expect(transport.owners['c0'], 'b');
      expect(transport.owners['c1'], 'b');
      expect(find.text('Moved 2 clips to B'), findsOneWidget);
      expect(key('shooter-workspace-clip-c0'), findsNothing);
      await _tap(t, key('shooter-workspace-undo'));
      expect(find.text('Change undone'), findsOneWidget);
      expect(transport.owners['c0'], isNull);
      expect(transport.owners['c1'], isNull);
      expect(key('shooter-workspace-clip-c0'), findsOneWidget);

      await _tap(t, key('shooter-workspace-group-a'));
      await _tap(t, key('shooter-workspace-rename'));
      await t.enterText(key('shooter-workspace-name'), 'Captain');
      // The unnamed group opens blank, so Save enables on the frame after typing.
      await t.pumpAndSettle();
      await _tap(t, find.text('Save'));
      expect(transport.names['a'], 'Captain');
      expect(key('shooter-workspace-clip-c3'), findsOneWidget);
      await _tap(t, key('shooter-workspace-select'));
      await _tap(t, key('shooter-workspace-clip-c3'));
      await _tap(t, key('shooter-move'));
      await _tap(t, key('shooter-workspace-group-b'));
      await _tap(t, key('shooter-move'));
      expect(transport.owners['c3'], 'b');
      expect(find.text('Moved 1 clip to B'), findsOneWidget);
      expect(find.text('This group has no clips yet'), findsOneWidget);
      await _tap(t, key('shooter-workspace-undo'));
      expect(transport.owners['c3'], 'a');
      expect(key('shooter-workspace-clip-c3'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'group covers stay visible while loading, switching and scrolling',
    (t) async {
      final release = Completer<void>();
      final fallback = File('../../packages/bhe_filming_guide/assets/too_small.jpg').absolute;
      final first = File('../../packages/bhe_filming_guide/assets/good.jpg').absolute;
      final other = File('../../packages/bhe_filming_guide/assets/too_big.jpg').absolute;
      final transport = _CoverTransport((time) async {
        await release.future;
        return time == 1000 ? first.path : other.path;
      })..state = 'completed';
      final candidates = [
        for (var i = 1; i <= 25; i++)
          {
            'id': 'clip-$i',
            'video_id': 'v1',
            'event_time_ms': i * 1000,
            'tier': 'must',
            'review_status': 'goal',
            'preview_path': fallback.path,
          },
      ];
      for (var i = 1; i <= candidates.length; i++) {
        transport.owners['clip-$i'] = i == 25 ? 'b' : 'a';
      }
      final project = harness.FakeProject();
      final video = {'id': 'v1', 'source_path': '/synthetic/game.mp4'};
      project.initial = project.initial.copyWith(
        video: video,
        videos: [video],
        candidates: candidates,
      );
      await harness.pump(
        t,
        project,
        session: _session(transport),
        size: const Size(1030, 710),
        reviewScreen: ReviewScreen(
          playbackPlayer: Player(platformPlayer: MemoryPlayback()),
        ),
      );
      final context = t.element(key('shooter-show-groups'));
      Future<void> warm(File f) async {
        await t.runAsync(() => precacheImage(FileImage(f), context));
      }

      await warm(fallback);
      await warm(other);
      final pixels = await t.runAsync(
        () => decodeImageFromList(first.readAsBytesSync()),
      );
      final decoded = Completer<ImageInfo>();
      PaintingBinding.instance.imageCache.putIfAbsent(
        FileImage(first),
        () => OneFrameImageStreamCompleter(decoded.future),
      );
      await _tap(t, key('shooter-show-groups'));
      Finder card(int i) => key('shooter-workspace-clip-clip-$i');
      Finder picture(int i, File file) => find.descendant(
        of: card(i),
        matching: find.byWidgetPredicate(
          (w) => w is Image && w.image == FileImage(file),
        ),
      );
      Future<void> switchTo(String group) async {
        await t.tap(key('shooter-workspace-group-$group'));
        await t.pump(); // Inspect the first rendered frame, before settling.
      }

      expect(picture(1, fallback), findsOneWidget);
      await switchTo('b');
      await switchTo('a');
      release.complete();
      await t.pump();
      await t.pump();
      final painted = find.descendant(
        of: card(1),
        matching: find.byWidgetPredicate(
          (w) => w is RawImage && w.image != null,
        ),
      );
      final keptDuringDecode = painted.evaluate().isNotEmpty;
      decoded.complete(ImageInfo(image: pixels!));
      await t.pumpAndSettle();
      expect(picture(1, first), findsOneWidget);
      await switchTo('b');
      final correctB = picture(25, other).evaluate().isNotEmpty;
      await switchTo('a');
      await harness.screenshot(t, 'switch-first-frame');
      final correctA = picture(1, first).evaluate().isNotEmpty;
      await t.pumpAndSettle();
      final scroll = Scrollable.of(t.element(card(1))).position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await t.pumpAndSettle();
      expect(card(1), findsNothing);
      scroll.jumpTo(0);
      await t.pump();
      expect(
        [
          keptDuringDecode,
          correctB,
          correctA,
          picture(1, first).evaluate().isNotEmpty,
        ],
        everyElement(isTrue),
        reason:
            'Existing cover during decode, first frames of B, A and scroll-back',
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'cropped covers stay visible across geometry decode and rapid group switches',
    (t) async {
      final release = Completer<void>();
      final crop = File('../../packages/bhe_filming_guide/assets/too_small.jpg').absolute;
      final first = File('../../packages/bhe_filming_guide/assets/good.jpg').absolute;
      final other = File('../../packages/bhe_filming_guide/assets/too_big.jpg').absolute;
      final transport =
          _CoverTransport(
              (time) async {
                await release.future;
                return time == 1000 ? first.path : other.path;
              },
              bboxes: const {
                'clip-1': [10, 10, 80, 80],
                'clip-2': [10, 10, 80, 80],
              },
            )
            ..state = 'completed'
            ..imagePath = crop.path
            ..owners['clip-1'] = 'a'
            ..owners['clip-2'] = 'b';
      final project = harness.FakeProject();
      final video = {
        'id': 'v1',
        'source_path': '/synthetic/game.mp4',
        'width': 100,
        'height': 100,
      };
      project.initial = project.initial.copyWith(
        video: video,
        videos: [video],
        candidates: const [
          {
            'id': 'clip-1',
            'video_id': 'v1',
            'event_time_ms': 1000,
            'tier': 'must',
            'review_status': 'goal',
          },
          {
            'id': 'clip-2',
            'video_id': 'v1',
            'event_time_ms': 2000,
            'tier': 'must',
            'review_status': 'goal',
          },
        ],
      );
      await harness.pump(
        t,
        project,
        session: _session(transport),
        size: const Size(1030, 710),
        reviewScreen: ReviewScreen(
          playbackPlayer: Player(platformPlayer: MemoryPlayback()),
        ),
      );
      final context = t.element(key('shooter-show-groups'));
      await t.runAsync(() => precacheImage(FileImage(crop), context));
      await t.runAsync(() => precacheImage(FileImage(other), context));
      final pixels = await t.runAsync(
        () => decodeImageFromList(first.readAsBytesSync()),
      );
      final decoded = Completer<ImageInfo>();
      PaintingBinding.instance.imageCache.putIfAbsent(
        FileImage(first),
        () => OneFrameImageStreamCompleter(decoded.future),
      );
      await _tap(t, key('shooter-show-groups'));
      Finder card(int i) => key('shooter-workspace-clip-clip-$i');
      Finder picture(int i, File file) => find.descendant(
        of: card(i),
        matching: find.byWidgetPredicate(
          (w) => w is Image && w.image == FileImage(file),
        ),
      );
      Future<void> switchTo(String group) async {
        await t.tap(key('shooter-workspace-group-$group'));
        await t.pump();
      }

      expect(picture(1, crop), findsOneWidget);
      release.complete();
      await t.pump();
      await t.pump();
      final painted = find.descendant(
        of: card(1),
        matching: find.byWidgetPredicate(
          (w) => w is RawImage && w.image != null,
        ),
      );
      final keptCropDuringRectSwitch = painted.evaluate().isNotEmpty;
      decoded.complete(ImageInfo(image: pixels!));
      await t.pumpAndSettle();
      expect(picture(1, first), findsOneWidget);
      await switchTo('b');
      await t.pumpAndSettle();
      expect(picture(2, other), findsOneWidget);
      await switchTo('a');
      final rapidA1 = picture(1, first).evaluate().isNotEmpty;
      await switchTo('b');
      final rapidB = picture(2, other).evaluate().isNotEmpty;
      await switchTo('a');
      final rapidA2 = picture(1, first).evaluate().isNotEmpty;
      expect(
        [keptCropDuringRectSwitch, rapidA1, rapidB, rapidA2],
        everyElement(isTrue),
        reason:
            'Existing crop stays visible during rect decode and rapid group switches keep covers',
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    '18 groups and 48 clips keep both scroll positions in a narrow workspace',
    (t) async {
      final transport = _Transport()..state = 'completed';
      final candidates = <JsonMap>[];
      final videos = <JsonMap>[];
      for (var video = 1; video <= 3; video++) {
        videos.add({
          'id': 'v$video',
          'source_path': '/missing/Court $video.mp4',
          'source_exists': false,
        });
        for (var index = 0; index < 16; index++) {
          final id = 'clip-$video-$index';
          transport.owners[id] = 'a';
          candidates.add({
            'id': id,
            'video_id': 'v$video',
            'event_time_ms': (index + 1) * 1000,
            'tier': 'must',
            'review_status': 'included',
          });
        }
      }
      for (var index = 2; index <= 18; index++) {
        final id = 'other-$index';
        transport.owners[id] = 'p$index';
        transport.names['p$index'] = 'Player $index';
        candidates.add({
          'id': id,
          'video_id': 'v2',
          'event_time_ms': index * 1000,
          'tier': 'must',
          'review_status': 'included',
        });
      }
      final project = harness.FakeProject();
      project.initial = project.initial.copyWith(
        video: videos.first,
        videos: videos,
        candidates: candidates,
      );
      await harness.pump(
        t,
        project,
        session: _session(transport),
        size: const Size(520, 570),
        locale: const Locale('en'),
      );
      await _tap(t, key('shooter-show-groups'));
      final sidebar = key('shooter-workspace-groups');
      final body = find.byKey(
        const PageStorageKey('shooter-workspace-clips-a'),
      );
      expect(t.getRect(sidebar).right, lessThan(t.getRect(body).left));
      expect(find.textContaining('48'), findsWidgets);
      expect(key('shooter-preview-close'), findsNothing);
      final gridScroll = t
          .state<ScrollableState>(
            find.descendant(of: body, matching: find.byType(Scrollable)),
          )
          .position;
      final listScroll = t
          .state<ScrollableState>(
            find.descendant(of: sidebar, matching: find.byType(Scrollable)),
          )
          .position;
      await _tap(t, key('shooter-workspace-select'));
      await _tap(t, key('shooter-workspace-clip-clip-1-0'));
      listScroll.jumpTo(listScroll.maxScrollExtent);
      gridScroll.jumpTo(gridScroll.maxScrollExtent);
      await t.pumpAndSettle();
      expect(find.textContaining('Video 3').hitTestable(), findsWidgets);
      final last = key('shooter-workspace-clip-clip-3-15');
      await _tap(t, last);
      final sidebarBottom = listScroll.pixels;
      final clipBottom = gridScroll.pixels;
      expect(sidebarBottom, greaterThan(0));
      expect(clipBottom, greaterThan(0));
      expect(find.text('2 selected'), findsOneWidget);

      final rename = key('shooter-workspace-rename');
      final name = key('shooter-workspace-name');
      await _tap(t, rename);
      await t.enterText(name, 'Discard this draft');
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(body, findsOneWidget);
      expect(name, findsNothing);
      expect(find.text('2 selected'), findsOneWidget);
      expect(listScroll.pixels, lessThanOrEqualTo(listScroll.maxScrollExtent));
      expect(gridScroll.pixels, closeTo(clipBottom, .5));
      expect(
        transport.calls.where((call) => call.$1 == 'edit_shooters'),
        isEmpty,
      );

      await _tap(t, key('shooter-move'));
      expect(
        find.text('Choose the target shooter on the left').hitTestable(),
        findsOneWidget,
      );
      expect(listScroll.pixels, lessThanOrEqualTo(listScroll.maxScrollExtent));
      expect(gridScroll.pixels, closeTo(clipBottom, .5));
      Key? focusedTarget;
      FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
        if (e.widget.key.toString().contains('shooter-workspace-group-')) {
          focusedTarget = e.widget.key;
          return false;
        }
        return true;
      });
      expect(focusedTarget.toString(), contains('shooter-workspace-group-p'));
      expect(find.byKey(focusedTarget!).hitTestable(), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(
        find.textContaining('2 selected · Move to Player').hitTestable(),
        findsOneWidget,
      );
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pumpAndSettle();
      expect(
        t.widget<FilledButton>(key('shooter-move')).focusNode!.hasPrimaryFocus,
        isTrue,
      );
      await _tap(t, key('shooter-workspace-cancel-target'));

      for (final dismissal in ['cancel', 'escape', 'close']) {
        await _tap(t, key('shooter-workspace-more'));
        await _tap(t, key('shooter-rerun'));
        expect(
          find.text('Re-run shooter recognition?').hitTestable(),
          findsOneWidget,
        );
        if (dismissal == 'escape') {
          await t.sendKeyEvent(LogicalKeyboardKey.escape);
          await t.pumpAndSettle();
        } else {
          await _tap(t, key('shooter-rerun-$dismissal'));
        }
        expect(body, findsOneWidget);
        expect(find.text('2 selected'), findsOneWidget);
        expect(
          listScroll.pixels,
          lessThanOrEqualTo(listScroll.maxScrollExtent),
        );
        expect(gridScroll.pixels, closeTo(clipBottom, .5));
        expect(transport.starts, 0);
      }

      await _tap(t, rename);
      // The unnamed group opens blank: its label is only a placeholder.
      expect(t.widget<TextField>(name).controller!.text, isEmpty);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      await _tap(t, key('shooter-workspace-select'));
      final lastRect = t.getRect(last);
      final bottom = gridScroll.pixels;
      await _tap(t, key('shooter-open-clip-3-15'));
      expect(find.text('Original video unavailable'), findsOneWidget);
      await _tap(t, key('shooter-preview-close'));
      expect(t.getRect(last), lastRect);
      expect(gridScroll.pixels, bottom);
      listScroll.jumpTo(listScroll.maxScrollExtent);
      await t.pumpAndSettle();
      await _tap(t, key('shooter-workspace-group-p18'));
      expect(key('shooter-workspace-clip-other-18'), findsOneWidget);
      listScroll.jumpTo(listScroll.maxScrollExtent);
      await t.pumpAndSettle();
      await _tap(t, key('shooter-workspace-group-a'));
      expect(
        key('shooter-workspace-clip-clip-3-15').hitTestable(),
        findsOneWidget,
      );
      final dialog = key('shooter-workspace-page');
      expect(dialog, findsOneWidget);
      for (final text in t.widgetList<Text>(
        find.descendant(of: dialog, matching: find.byType(Text)),
      )) {
        expect(text.data ?? '', isNot(matches(RegExp(r'[\u4e00-\u9fff]'))));
      }
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(body, findsOneWidget);
      await _tap(t, key('shooter-workspace-back'));
      expect(body, findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  for (final retry in [false, true]) {
    testWidgets(
      'rerunning with results confirms once and sends one request, retry=$retry',
      (t) async {
        final transport = _Transport()
          ..state = retry ? 'failed' : 'completed'
          ..owners['c3'] = 'a';
        await harness.pump(
          t,
          harness.FakeProject(),
          session: _session(transport),
        );
        if (retry) {
          await _tap(t, key('shooter-start'));
        } else {
          await _tap(t, key('shooter-show-groups'));
          await _tap(t, key('shooter-workspace-more'));
          await _tap(t, key('shooter-rerun'));
        }
        expect(key('shooter-rerun-confirm'), findsOneWidget);
        expect(transport.starts, 0);
        await _tap(t, key('shooter-rerun-confirm'));
        expect(key('shooter-rerun-confirm'), findsNothing);
        expect(
          transport.calls.where((call) => call.$1 == 'start_shooter_grouping'),
          hasLength(1),
        );
        await _finish(t);
        expect(transport.starts, 1);
      },
    );
  }

  for (final size in [
    const Size(1180, 720),
    const Size(1280, 800),
    const Size(1440, 900),
  ]) {
    testWidgets(
      'first-use guidance, progressive controls and tall shot zoom at $size',
      (t) async {
        final english = size.width > 1200;
        final temp = Directory.systemTemp.createTempSync('bhe-shooter-photo-');
        addTearDown(() => temp.deleteSync(recursive: true));
        final picture = File('${temp.path}/tall.png')
          ..writeAsBytesSync(
            base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAIwAAAHOAQAAAABiXNxAAAAAL0lEQVR4nO3IMQEAAAwCIPuX1gCLMDhJjyillFJKKaWUUkoppZRSSimllFJKqY81o41dZe06VgoAAAAASUVORK5CYII=',
            ),
          );
        final video = File('${temp.path}/original.mp4')..writeAsBytesSync([0]);
        final preview = File('${temp.path}/review.mp4')..writeAsBytesSync([0]);
        final transport = _Transport()
          ..imagePath = picture.path
          ..rosterId = 'wed'
          ..names['AJ-id'] = 'AJ'
          ..roster.add({
            'id': 'AJ-id',
            'name': 'AJ',
            'reference_path': picture.path,
            'reference_count': 1,
            'references': [
              {'project_id': 'p', 'candidate_id': 'c3', 'path': picture.path},
            ],
          });
        final project = harness.FakeProject();
        project.initial = project.initial.copyWith(
          video: {'id': 'v1', 'source_path': video.path},
          videoPath: video.path,
          reviewVideoPath: preview.path,
          candidates: [
            for (final c in project.initial.candidates)
              {...c, 'video_id': 'v1'},
          ],
        );
        final player = _SourcePlayback();
        await harness.pump(
          t,
          project,
          session: _session(transport),
          size: size,
          locale: Locale(english ? 'en' : 'zh'),
          reviewScreen: ReviewScreen(
            playbackPlayer: Player(platformPlayer: player),
          ),
        );
        await t.runAsync(
          () => precacheImage(
            FileImage(picture),
            t.element(key('shooter-start')),
            onError: (error, stack) => fail('Fixture decode: $error'),
          ),
        );
        expect(key('shooter-first-help'), findsOneWidget);
        expect(key('shooter-manual-entry'), findsOneWidget);
        expect(
          find.text(english ? 'Auto-ID' : '自动识别'),
          findsOneWidget,
        );
        expect(key('shooter-roster'), findsNothing);
        await _tap(t, key('shooter-manual-entry'));
        expect(key('shooter-roster-create'), findsOneWidget);
        if (size.width == 1280) {
          await harness.screenshot(
            t,
            'roster-empty-1280-${english ? 'en' : 'zh'}',
          );
        }
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        final warning = find.textContaining(
          english ? 'Unclear clips go to Unidentified.' : '看不准的片段会放到待辨认。',
        );
        final details = find.textContaining(
          english ? 'matching jerseys' : '同款球衣',
        );
        final toggle = key('shooter-help-details');
        expect(warning, findsOneWidget);
        expect(details, findsNothing);
        await _tap(t, toggle);
        expect(details.hitTestable(), findsOneWidget);
        if (english) {
          for (final text in t.widgetList<Text>(
            find.descendant(
              of: key('shooter-first-help'),
              matching: find.byType(Text),
            ),
          )) {
            expect(text.data, isNot(matches(RegExp(r'[\u4e00-\u9fff]'))));
          }
        }
        await _tap(t, toggle);
        expect(details, findsNothing);
        await _tap(t, toggle);
        await _tap(t, key('shooter-help-dismiss'));
        expect(details, findsNothing);
        await _tap(t, key('shooter-options'));
        await _tap(t, key('shooter-help-open'));
        expect(warning, findsOneWidget);
        expect(details, findsNothing);
        await _tap(t, toggle);
        await _tap(t, key('shooter-options'));
        await _tap(t, key('shooter-roster'));
        await _tap(t, key('shooter-roster-photo-AJ-id-c3'));
        expect(key('shooter-image-watch'), findsNothing);
        await _tap(t, key('shooter-image-close'));
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        expect(transport.calls.where((c) => c.$1 == 'edit_shooters'), isEmpty);
        await player.seek(const Duration(milliseconds: 2170));
        await player.play();
        await _tap(t, key('shooter-start'));
        expect(key('shooter-show-groups'), findsNothing);
        expect(key('shooter-progress'), findsOneWidget);
        expect(toggle, findsNothing);
        expect(details, findsNothing);
        await _finish(t);
        expect(warning, findsOneWidget);
        expect(details, findsNothing);
        await _tap(t, key('shooter-help-dismiss'));
        expect(key('shooter-start'), findsNothing);
        await _tap(t, key('shooter-show-groups'));
        expect(
          t.getSize(key('shooter-workspace-groups')).width,
          greaterThan(200),
        );
        await _tap(t, key('shooter-workspace-group-a'));
        final grid = find.byKey(
          const PageStorageKey('shooter-workspace-clips-a'),
        );
        expect(
          t.getRect(grid).right -
              t.getRect(key('shooter-workspace-select')).right,
          closeTo(12, 1),
        );
        await _tap(t, key('shooter-workspace-more'));
        expect(key('shooter-rerun'), findsOneWidget);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        expect(player.state.playing, isFalse);
        expect(player.state.position.inMilliseconds, 2170);
        await _tap(t, key('shooter-open-c4'));
        expect(player.state.playing, isFalse);
        expect(player.state.position.inMilliseconds, 2170);
        expect(player.openedUri, endsWith('review.mp4'));
        await _tap(t, find.text(english ? 'Verify shot image' : '核对出手图'));
        final shot = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(ShooterPhoto),
        );
        await _tap(t, shot);
        final frame = key('shooter-image-viewport');
        final image = t.widget<Image>(
          find.descendant(of: frame, matching: find.byType(Image)),
        );
        final pixels = t
            .widget<RawImage>(
              find.descendant(of: frame, matching: find.byType(RawImage)),
            )
            .image;
        expect(pixels?.width, 140);
        expect(pixels?.height, 462);
        expect(image.fit, BoxFit.contain);
        await _tap(t, key('shooter-image-zoom-in'));
        final viewer = t.widget<InteractiveViewer>(
          find.byType(InteractiveViewer),
        );
        expect(
          viewer.transformationController!.value.getMaxScaleOnAxis(),
          greaterThan(1),
        );
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        await _tap(t, key('shooter-preview-close'));
        expect(key('shooter-workspace-clip-c4'), findsOneWidget);
        await _tap(t, key('shooter-workspace-back'));
        expect(key('shooter-workspace-page'), findsNothing);
        final reviewRow = key('candidate-row-c4');
        await t.ensureVisible(reviewRow);
        await t.pumpAndSettle();
        await t.tapAt(t.getRect(reviewRow).centerLeft + const Offset(2, 0));
        await t.pumpAndSettle();
        expect(
          t.widget<ShooterInline>(find.byType(ShooterInline)).candidateId,
          'c4',
        );
        expect(player.openedUri, endsWith('review.mp4'));
        await _tap(t, key('shooter-change'));
        await _tap(t, key('shooter-person-photo-AJ-id'));
        await _tap(t, key('shooter-image-close'));
        expect(transport.calls.where((c) => c.$1 == 'edit_shooters'), isEmpty);
        await _tap(t, key('shooter-person-AJ-id'));
        expect(transport.owners['c4'], 'AJ-id');
        await t.pumpWidget(const SizedBox());
        await t.pumpAndSettle();
        await harness.pump(
          t,
          harness.FakeProject(),
          session: _session(transport),
          locale: Locale(english ? 'en' : 'zh'),
          size: size,
        );
        expect(key('shooter-first-help'), findsNothing);
        await _tap(t, key('shooter-options'));
        await _tap(t, key('shooter-help-open'));
        expect(key('shooter-first-help'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
  for (final playing in [false, true]) {
    testWidgets(
      'identification preserves player and position, playing=$playing',
      (t) async {
        final temp = Directory.systemTemp.createTempSync(
          'bhe-shooter-playback-',
        );
        addTearDown(() => temp.deleteSync(recursive: true));
        final video = File('${temp.path}/synthetic.mp4')..writeAsBytesSync([0]);
        final project = harness.FakeProject();
        project.initial = project.initial.copyWith(
          video: {'id': 'v1', 'source_path': video.path},
          videoPath: video.path,
          reviewVideoPath: video.path,
        );
        final player = MemoryPlayback();
        final transport = _Transport();
        await harness.pump(
          t,
          project,
          session: _session(transport),
          reviewScreen: ReviewScreen(
            playbackPlayer: Player(platformPlayer: player),
          ),
        );
        await player.seek(Duration(milliseconds: playing ? 1920 : 2420));
        if (playing) {
          await player.play();
        } else {
          await player.pause();
        }
        final position = player.state.position;
        await _tap(t, key('shooter-start'));
        expect(find.textContaining('正在识别'), findsOneWidget);
        expect(player.state.playing, playing);
        expect(player.state.position, position);
        await _finish(t);
        expect(player.state.playing, playing);
        expect(player.state.position, position);
        final reads = transport.calls
            .where((c) => c.$1 == 'list_shooters')
            .length;
        await project.reviewCandidate('c1', 'excluded');
        await t.pumpAndSettle();
        expect(
          transport.calls.where((c) => c.$1 == 'list_shooters').length,
          greaterThan(reads),
        );
        expect(player.state.playing, playing);
        expect(player.state.position, position);
        expect(find.text('投篮人'), findsWidgets);
        expect(
          find.descendant(
            of: find.byKey(const Key('candidate-inspector')),
            matching: find.text('A'),
          ),
          findsOneWidget,
        );
      },
    );
  }

  for (final english in [false, true]) {
    testWidgets(
      'background progress and error details after dismissing help en=$english',
      (t) async {
        final transport = _Transport()..nextState = 'failed';
        await harness.pump(
          t,
          harness.FakeProject(),
          session: _session(transport),
          size: Size(english ? 1180 : 1440, 800),
          locale: Locale(english ? 'en' : 'zh'),
        );
        final lang = english ? 'en' : 'zh';
        await harness.screenshot(t, '$lang-first');
        await _tap(t, key('shooter-help-dismiss'));
        await _tap(t, key('shooter-start'));
        await harness.screenshot(t, '$lang-running');
        expect(key('shooter-progress'), findsOneWidget);
        expect(
          find.text(english ? 'You can keep reviewing clips.' : '可以继续审核片段。'),
          findsOneWidget,
        );
        await _finish(t);
        await harness.screenshot(t, '$lang-error');
        final details = key('shooter-error-details');
        await _tap(t, details);
        expect(find.byType(SelectableText), findsOneWidget);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        transport.nextState = 'completed';
        await _tap(t, find.text(english ? 'Retry' : '重试'));
        await _finish(t);
        await harness.screenshot(t, '$lang-results');
        expect(key('shooter-first-help'), findsNothing);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('long error stays compact and opens the full localized reason', (
    t,
  ) async {
    final transport = _Transport()
      ..state = 'failed'
      ..errorMessage =
          '投手模型未安装或无法读取。请重新安装含投手模型的桌面运行时；源码安装可运行 scripts/prepare_shooter_models.py --output models/shooter。';
    await harness.pump(
      t,
      harness.FakeProject(),
      session: _session(transport),
      size: const Size(1180, 720),
      locale: const Locale('en'),
    );
    final reason = find.textContaining('The shooter models are missing');
    expect(t.widget<Text>(reason).maxLines, 2);
    await _tap(t, key('shooter-error-details'));
    expect(
      t.widget<SelectableText>(find.byType(SelectableText)).data,
      endsWith('scripts/prepare_shooter_models.py --output models/shooter.'),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('cancel, retry and failed job stay in review', (t) async {
    final transport = _Transport()..nextState = 'failed';
    await harness.pump(
      t,
      harness.FakeProject(),
      session: _session(transport),
      size: const Size(1180, 720),
      locale: const Locale('en'),
    );
    await _tap(t, key('shooter-start'));
    await _tap(t, find.text('Cancel'));
    expect(find.text('Recognition cancelled'), findsOneWidget);
    await _tap(t, find.text('Retry'));
    await _finish(t);
    expect(
      find.textContaining('All original videos are unavailable'),
      findsOneWidget,
    );
    transport.nextState = 'completed';
    await _tap(t, find.text('Retry'));
    await _finish(t);
    expect(
      find.descendant(
        of: find.byKey(const Key('candidate-inspector')),
        matching: find.text('A'),
      ),
      findsOneWidget,
    );
    expect(transport.starts, 3);
    for (final text in t.widgetList<Text>(
      find.descendant(
        of: find.byType(ShooterToolbar),
        matching: find.byType(Text),
      ),
    )) {
      expect(text.data, isNot(matches(RegExp(r'[\u4e00-\u9fff]'))));
    }
  });

  testWidgets(
    '23-person saved roster, explicit local reference, group and batch reassignment',
    (t) async {
      final members = List.generate(23, (i) => 'Friend #$i');
      SharedPreferences.setMockInitialValues({
        onboardingStepsPrefsKey: allOnboardingStepIds,
        'shooter_workspace_guide_seen_v1': true,
        playerGroupsPrefsKey: jsonEncode([
          {'name': 'Wednesday', 'players': members},
        ]),
      });
      final dir = Directory.systemTemp.createTempSync('bhe-shooter-ref-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final image = File('${dir.path}/sample.png')
        ..writeAsBytesSync(
          base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a2X8AAAAASUVORK5CYII=',
          ),
        );
      final transport = _Transport()
        ..imagePath = image.path
        ..legacyOverlap.addAll(['c3', 'c4']);
      await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
        locale: const Locale('en'),
      );
      await _tap(t, key('shooter-options'));
      await _tap(t, key('shooter-roster'));
      await t.enterText(find.byType(TextField), '#22');
      await t.pumpAndSettle();
      await _tap(t, find.text('Wednesday'));
      await _tap(t, key('shooter-roster-apply'));
      expect(transport.roster.length, 23);
      await _tap(t, key('shooter-start'));
      await _finish(t);
      await _tap(t, find.text('View groups'));
      await _tap(t, key('shooter-workspace-group-a'));
      await _tap(t, key('shooter-workspace-more'));
      await _tap(t, find.text('Link to roster player'));
      await t.enterText(key('shooter-search'), '#22');
      await t.pumpAndSettle();
      final refBox = find.byType(CheckboxListTile).last;
      final referenceHint = find.textContaining('recognize them automatically');
      expect(referenceHint, findsOneWidget);
      expect(t.widget<CheckboxListTile>(refBox).value, isFalse);
      await _tap(t, refBox);
      await _tap(t, key('shooter-person-person-22'));
      expect(transport.owners, {
        'c3': 'person-22',
        'c4': 'person-22',
        'c5': 'b',
      });
      expect(transport.reference, 'c3');
      await _tap(t, key('shooter-workspace-group-person-22'));
      await _tap(t, key('shooter-open-c3'));
      await _tap(t, find.text('Verify shot image'));
      expect(referenceHint, findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      await _tap(t, key('shooter-preview-close'));
      expect(
        transport.calls.where((c) => c.$2['op'] == 'save_reference'),
        isEmpty,
      );
      await _tap(t, key('shooter-workspace-rename'));
      await t.enterText(key('shooter-workspace-name'), 'AJ');
      await _tap(t, find.text('Save'));
      expect(transport.names['person-22'], 'AJ');
      await _tap(t, key('shooter-workspace-select'));
      await _tap(t, key('shooter-workspace-clip-c3'));
      await _tap(t, key('shooter-workspace-clip-c4'));
      await _tap(t, key('shooter-move'));
      // Unnamed groups follow the 23 regulars, which are all listed while a
      // target is being chosen.
      await t.scrollUntilVisible(
        key('shooter-workspace-group-b'),
        200,
        scrollable: find.descendant(
          of: key('shooter-workspace-groups'),
          matching: find.byType(Scrollable),
        ),
      );
      final list = t
          .state<ScrollableState>(
            find.descendant(
              of: key('shooter-workspace-groups'),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      list.jumpTo(list.maxScrollExtent);
      await t.pumpAndSettle();
      await _tap(t, key('shooter-workspace-group-b'));
      await _tap(t, key('shooter-move'));
      expect(transport.owners.values.toSet(), {'b'});
      expect(transport.calls.last.$2['candidate_ids'], ['c3', 'c4']);
    },
  );
  testWidgets(
    'prepare page shows current reference readiness in both locales',
    (t) async {
      final options = const AnalysisPrepareOptions(shooterGrouping: true);
      await t.pumpWidget(
        MaterialApp(
          theme: appTheme(Brightness.dark),
          locale: const Locale('zh'),
          localizationsDelegates: BheLocalizations.localizationsDelegates,
          supportedLocales: BheLocalizations.supportedLocales,
          home: Scaffold(
            body: RepaintBoundary(
              child: AnalysisPrepareChoices(
                options: options,
                onChanged: (_) {},
                rosterNames: const ['AJ', 'Sam'],
                rosterPhotoCount: 1,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(key('prepare-roster-readiness'), findsOneWidget);
      expect(find.textContaining('1 位球友已有参考照'), findsOneWidget);
      await harness.screenshot(t, 'prepare-roster-zh-dark');
      expect(t.takeException(), isNull);

      await t.pumpWidget(
        MaterialApp(
          theme: appTheme(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: BheLocalizations.localizationsDelegates,
          supportedLocales: BheLocalizations.supportedLocales,
          home: Scaffold(
            body: RepaintBoundary(
              child: AnalysisPrepareChoices(
                options: options,
                onChanged: (_) {},
                rosterNames: const ['AJ', 'Sam'],
                rosterPhotoCount: 1,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.textContaining('1 players have reference photos'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'anonymous group can be remembered with selected reference photos',
    (t) async {
      SharedPreferences.setMockInitialValues({
        onboardingStepsPrefsKey: allOnboardingStepIds,
        'shooter_workspace_guide_seen_v1': true,
      });
      final dir = Directory.systemTemp.createTempSync('bhe-remember-roster-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final image = File('${dir.path}/sample.png');
      _writeReferenceImage(image);
      final transport = _Transport()
        ..imagePath = image.path
        ..owners['c3'] = 'a'
        ..names['a'] = '匿名组'
        ..rosterId = 'wed'
        ..roster.add({'id': 'friend', 'name': 'Alex', 'reference_path': null});
      await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
        locale: const Locale('zh'),
        brightness: Brightness.dark,
      );
      await _tap(t, key('shooter-show-groups'));
      await _tap(t, key('shooter-workspace-group-a'));
      await _tap(t, key('shooter-workspace-rename'));
      await t.enterText(key('shooter-workspace-name'), 'Jordan');
      await _tap(t, key('shooter-remember-roster'));
      // The only clear portrait is preselected by checking the box.
      await t.pump(const Duration(milliseconds: 200));
      await harness.screenshot(t, 'roster-remember-zh-dark');
      expect(find.text('保存到常用名单'), findsOneWidget);
      expect(find.text('确认并选择 1–2 张清晰出手参考照'), findsOneWidget);
      expect(t.takeException(), isNull);
      await _tap(t, find.text('保存'));
      expect(transport.calls.last.$2['op'], 'remember_group');
      expect(transport.calls.last.$2['reference_candidate_ids'], ['c3']);
    },
  );

  testWidgets(
    'roster manager shows reference status and deletes one selected photo',
    (t) async {
      SharedPreferences.setMockInitialValues({
        onboardingStepsPrefsKey: allOnboardingStepIds,
      });
      final dir = Directory.systemTemp.createTempSync(
        'bhe-roster-reference-status-',
      );
      addTearDown(() => dir.deleteSync(recursive: true));
      final image = File('${dir.path}/sample.png');
      _writeReferenceImage(image);
      final transport = _Transport()
        ..imagePath = image.path
        ..rosterId = 'wed'
        ..roster.addAll([
          {
            'id': 'plain',
            'name': 'No photo',
            'reference_count': 0,
            'references': [],
          },
          {
            'id': 'saved',
            'name': 'Saved player',
            'reference_path': image.path,
            'reference_count': 1,
            'references': [
              {
                'project_id': 'project',
                'candidate_id': 'c3',
                'path': image.path,
              },
            ],
          },
        ]);
      await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
        locale: const Locale('en'),
        brightness: Brightness.light,
      );
      await _tap(t, key('shooter-options'));
      await _tap(t, key('shooter-roster'));
      expect(find.text('Name only · no photos yet'), findsOneWidget);
      expect(find.text('1 reference photo saved'), findsOneWidget);
      await harness.screenshot(t, 'roster-reference-en-light');
      final delete = key('shooter-delete-reference-saved-c3');
      expect(delete, findsOneWidget);
      expect(t.widget<IconButton>(delete).onPressed, isNotNull);
      expect(t.takeException(), isNull);
    },
  );
}
