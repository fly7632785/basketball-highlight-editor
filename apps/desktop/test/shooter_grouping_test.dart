import 'dart:convert';
import 'dart:io';
import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/features/review/review_screen.dart';
import 'package:desktop/features/shooters/shooter_controls.dart';
import 'package:desktop/providers/export_output_picker.dart';
import 'package:desktop/providers/onboarding_provider.dart';
import 'package:desktop/providers/player_groups_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_advance_playback_test.dart' show MemoryPlayback;
import 'tiers_ui_test.dart' as harness;

class _DirectoryPicker extends ExportOutputPicker {
  @override
  Future<String?> directory({required String confirmLabel}) async =>
      '/synthetic/output';
}

/// A fixture at the JSON boundary. The review and export screens, router,
/// project export coordinator, and scoped engine client are real.
class _Transport implements EngineTransport {
  final calls = <(String, JsonMap)>[];
  final owners = <String, String?>{};
  final names = <String, String>{'a': 'A', 'b': 'B'};
  final roster = <JsonMap>[];
  String? rosterId;
  Map<String, String?>? previous;
  String? state;
  String nextState = 'completed';
  int starts = 0;
  String? reference;
  String? imagePath;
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
      for (final sid in owners.values.nonNulls.toSet())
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
      for (final cid in ['c3', 'c4', 'c5'])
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
    if (state == 'failed') 'error_message': '所有原视频均不可读取或已变化',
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
        }
        return snapshot();
      case 'preview_shooter_export':
        final clips = [
          for (final e in owners.entries)
            if ((e.value != 'a' || reincluded) &&
                e.value != null &&
                (payload['player_ids'] == null ||
                    (payload['player_ids'] as List).contains(e.value)))
              {
                'id': e.key,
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

ProjectSession _session(_Transport transport) =>
    ProjectSession(EngineSession(transport))..restore(
      const ProjectSessionCheckpoint(
        projectRoot: '/synthetic',
        projectId: 'p',
        videoId: 'v1',
      ),
    );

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
  setUp(
    () => SharedPreferences.setMockInitialValues({
      onboardingStepsPrefsKey: allOnboardingStepIds,
    }),
  );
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
      expect(find.textContaining('不选名单'), findsOneWidget);
      expect(find.text('分析本项目 6 个片段'), findsOneWidget);
      await _tap(t, key('shooter-start'));
      await _finish(t);
      expect(transport.starts, 1);
      await _tap(t, find.text('查看球员组'));
      await _tap(t, find.text('按投篮人导出'));
      expect(find.text('导出清单 · 3 段'), findsOneWidget);
      expect(find.text('A · c3'), findsOneWidget);
      await _tap(t, find.widgetWithText(ChoiceChip, 'A'));
      expect(find.text('导出清单 · 2 段'), findsOneWidget);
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
      expect(actual.keys, isNot(contains('tiers')));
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
      expect(find.text('导出清单 · 1 段'), findsOneWidget);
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
      expect(find.text('投篮人 · A'), findsOneWidget);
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
    expect(find.text('A · c3'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'B'), findsOneWidget);
    final person = find.widgetWithText(ChoiceChip, 'A');
    expect(person, findsOneWidget);
    await _tap(t, person);
    expect(find.text('导出清单 · 1 段'), findsOneWidget);
    transport.reincluded = false;
    await project.reviewCandidate('c3', 'excluded');
    await t.pumpAndSettle();
    expect(person, findsNothing);
    expect(find.text('导出清单 · 0 段'), findsOneWidget);
    expect(find.text('A · c3'), findsNothing);
  });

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
          expect(find.text('AJ · c3'), present ? findsOneWidget : findsNothing);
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
      expect(find.textContaining('retired'), findsWidgets);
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
        expect(find.textContaining('正在本机识别'), findsOneWidget);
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
        expect(find.text('投篮人 · A'), findsOneWidget);
      },
    );
  }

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
    expect(find.text('Shooter · A'), findsOneWidget);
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
      final transport = _Transport()..imagePath = image.path;
      await harness.pump(
        t,
        harness.FakeProject(),
        session: _session(transport),
        locale: const Locale('en'),
      );
      await _tap(t, key('shooter-roster'));
      await t.enterText(find.byType(TextField), '#22');
      await t.pumpAndSettle();
      await _tap(t, find.text('Wednesday'));
      expect(transport.roster.length, 23);
      await _tap(t, key('shooter-start'));
      await _finish(t);
      await _tap(t, find.text('Shooter groups'));
      await _tap(t, find.widgetWithText(ListTile, 'A'));
      await _tap(t, find.text('Link to roster player'));
      await t.enterText(key('shooter-search'), '#22');
      await t.pumpAndSettle();
      final refBox = find.byType(CheckboxListTile).last;
      expect(t.widget<CheckboxListTile>(refBox).value, isFalse);
      await _tap(t, refBox);
      await _tap(t, key('shooter-person-person-22'));
      expect(transport.owners, {
        'c3': 'person-22',
        'c4': 'person-22',
        'c5': 'b',
      });
      expect(transport.reference, 'c3');
      await _tap(t, find.widgetWithText(ListTile, 'Friend #22'));
      await _tap(t, find.text('Rename'));
      await t.enterText(find.byType(TextFormField), 'AJ');
      await _tap(t, find.text('Done'));
      expect(transport.names['person-22'], 'AJ');
      await _tap(t, find.byType(Checkbox).first);
      await _tap(t, find.byType(Checkbox).last);
      await _tap(t, find.text('Move selected clips'));
      await _tap(t, key('shooter-person-b'));
      expect(transport.owners.values.toSet(), {'b'});
      expect(transport.calls.last.$2['candidate_ids'], ['c3', 'c4']);
    },
  );
}
