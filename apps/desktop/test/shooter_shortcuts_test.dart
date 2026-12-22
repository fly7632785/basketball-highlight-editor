import 'dart:convert';

import 'package:desktop/core/engine_session.dart';
import 'package:desktop/core/project_session.dart';
import 'package:desktop/features/shooters/shooter_shortcuts.dart';
import 'package:desktop/providers/project_state.dart';
import 'package:desktop/providers/shooter_grouping.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoopTransport implements EngineTransport {
  @override
  Future<JsonMap> request(String command, JsonMap payload) async => {};
}

Future<Map<String, int?>> _readBindings({
  required List<JsonMap> members,
  required List<JsonMap> groups,
  String rosterId = 'wed',
}) async {
  final session = ProjectSession(EngineSession(_NoopTransport()))
    ..restore(
      const ProjectSessionCheckpoint(
        projectRoot: '/synthetic/shortcuts',
        projectId: 'p-shortcuts',
        videoId: 'v1',
      ),
    );
  final model = ShooterGrouping(session.engine, session.projectRoot, false)
    ..data = {
      'roster_id': rosterId,
      'rosters': [
        {'id': rosterId, 'name': 'Wed', 'members': members},
      ],
      'groups': groups,
      'assignments': const <JsonMap>[],
    };
  final container = ProviderContainer(
    overrides: [
      projectSessionProvider.overrideWithValue(session),
      shooterGroupingProvider.overrideWith((_) => model),
    ],
  );
  addTearDown(container.dispose);
  return container.read(shooterBindingsProvider.future);
}

void main() {
  test(
    'roster keeps hidden regulars at A/S, visible regular at D, guests at F/G, unnamed unbound',
    () async {
      SharedPreferences.setMockInitialValues({});
      final members = [
        {'id': 'alex', 'name': 'Alex'},
        {'id': 'ben', 'name': 'Ben'},
        {'id': 'carl', 'name': 'Carl'},
      ];
      final groups = [
        {'id': 'carl', 'name': 'Carl', 'anonymous': false},
        {'id': 'cara', 'name': 'Cara', 'anonymous': false},
        {'id': 'dan', 'name': 'Dan', 'anonymous': false},
        {'id': 'u1', 'name': 'Player 1', 'anonymous': true},
      ];
      final bindings = await _readBindings(members: members, groups: groups);
      expect(bindings, {'alex': 0, 'ben': 1, 'carl': 2, 'cara': 3, 'dan': 4});
      expect(bindings['u1'], isNull);

      final prefs = await SharedPreferences.getInstance();
      final saved = jsonDecode(prefs.getString('bhe.shooter_keys.roster.wed')!);
      expect(saved, {'alex': 0, 'ben': 1, 'carl': 2});
    },
  );

  test(
    'savedOrder with guests first never displaces regulars and never persists guests',
    () async {
      SharedPreferences.setMockInitialValues({
        'bhe.shooter_order.roster.wed': [
          'cara',
          'dan',
          'ben',
          'alex',
          'carl',
          'u1',
        ],
      });
      final members = [
        {'id': 'alex', 'name': 'Alex'},
        {'id': 'ben', 'name': 'Ben'},
        {'id': 'carl', 'name': 'Carl'},
      ];
      final groups = [
        {'id': 'carl', 'name': 'Carl', 'anonymous': false},
        {'id': 'cara', 'name': 'Cara', 'anonymous': false},
        {'id': 'dan', 'name': 'Dan', 'anonymous': false},
        {'id': 'u1', 'name': 'Player 1', 'anonymous': true},
      ];
      final bindings = await _readBindings(members: members, groups: groups);
      expect(bindings, {'ben': 0, 'alex': 1, 'carl': 2, 'cara': 3, 'dan': 4});
      expect(bindings['u1'], isNull);

      final prefs = await SharedPreferences.getInstance();
      final saved = jsonDecode(prefs.getString('bhe.shooter_keys.roster.wed')!);
      expect(saved, {'ben': 0, 'alex': 1, 'carl': 2});
    },
  );

  test('18 full regulars keep all keys without being displaced by guests', () async {
    final members = [
      for (var i = 0; i < 18; i++) {'id': 'r$i', 'name': 'Regular $i'},
    ];
    final groups = [
      {'id': 'guest1', 'name': 'Guest 1', 'anonymous': false},
      {'id': 'r0', 'name': 'Regular 0', 'anonymous': false},
      {'id': 'u1', 'name': 'Player 1', 'anonymous': true},
    ];

    for (final withOrder in [false, true]) {
      SharedPreferences.setMockInitialValues({
        if (withOrder)
          'bhe.shooter_order.roster.wed': [
            'guest1',
            for (var i = 0; i < 18; i++) 'r$i',
          ],
      });
      final bindings = await _readBindings(members: members, groups: groups);
      for (var i = 0; i < 18; i++) {
        expect(bindings['r$i'], i, reason: 'withOrder=$withOrder r$i');
      }
      expect(bindings['guest1'], isNull, reason: 'withOrder=$withOrder');
      expect(bindings['u1'], isNull, reason: 'withOrder=$withOrder');

      final prefs = await SharedPreferences.getInstance();
      final saved =
          jsonDecode(prefs.getString('bhe.shooter_keys.roster.wed')!) as Map;
      expect(saved.length, 18);
      expect(saved.containsKey('guest1'), isFalse);
      expect(saved.containsKey('u1'), isFalse);
    }
  });

  test(
    'existing saved map reserves absent regular slots and fills new regular before guests',
    () async {
      SharedPreferences.setMockInitialValues({
        'bhe.shooter_keys.roster.wed': jsonEncode({'alex': 0, 'ben': 1}),
      });
      final members = [
        {'id': 'alex', 'name': 'Alex'},
        {'id': 'ben', 'name': 'Ben'},
        {'id': 'carl', 'name': 'Carl'},
      ];
      final groups = [
        {'id': 'carl', 'name': 'Carl', 'anonymous': false},
        {'id': 'cara', 'name': 'Cara', 'anonymous': false},
        {'id': 'dan', 'name': 'Dan', 'anonymous': false},
      ];
      final bindings = await _readBindings(members: members, groups: groups);
      expect(bindings, {'alex': 0, 'ben': 1, 'carl': 2, 'cara': 3, 'dan': 4});

      final prefs = await SharedPreferences.getInstance();
      final saved = jsonDecode(prefs.getString('bhe.shooter_keys.roster.wed')!);
      expect(saved, {'alex': 0, 'ben': 1, 'carl': 2});
    },
  );
}
