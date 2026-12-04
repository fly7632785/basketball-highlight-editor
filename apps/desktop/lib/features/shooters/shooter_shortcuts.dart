import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../providers/project_state.dart';
import '../../providers/shooter_grouping.dart';

const _keycaps = 'ASDFGHJKL';

int? shooterKeySlot(String keycap, {required bool alt}) {
  if (keycap.length != 1) return null;
  final upper = _keycaps.indexOf(keycap);
  final index = upper >= 0 ? upper : _keycaps.toLowerCase().indexOf(keycap);
  return index < 0 ? null : index + (alt ? _keycaps.length : 0);
}

String shooterKeyLabel(int slot, {required bool isMac}) {
  final letter = _keycaps[slot % _keycaps.length];
  return slot < _keycaps.length ? letter : '${isMac ? '⌥' : 'Alt'}+$letter';
}

final shooterBindingsProvider = FutureProvider<Map<String, int?>>((ref) async {
  final (model, _) = ref.watch(
    shooterGroupingProvider.select((m) => (m, m.revision)),
  );
  final roster = model.roster;
  final project = ref.watch(projectSessionProvider).projectId ?? model.root;
  final people = roster == null ? model.groups : model.members;
  final ids = {for (final person in people) person['id'] as String};
  final key = roster == null
      ? 'bhe.shooter_keys.project.$project'
      : 'bhe.shooter_keys.roster.${roster['id']}';
  if (ids.isEmpty) return {};
  // Capture this snapshot before awaiting; switching projects starts a new build.
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(key);
  final slots = raw == null
      ? <String, int?>{}
      : Map<String, int?>.from(jsonDecode(raw) as Map);
  final fresh = ids.where((id) => !slots.containsKey(id)).toList();
  if (fresh.isNotEmpty) {
    // Keep absent identities reserved: undo or re-inclusion can bring them back.
    final used = slots.values.toSet();
    final free = List.generate(
      _keycaps.length * 2,
      (i) => i,
    ).where((slot) => !used.contains(slot)).iterator;
    for (final id in fresh) {
      slots[id] = free.moveNext() ? free.current : null;
    }
    await prefs.setString(key, jsonEncode(slots));
  }
  return {for (final id in ids) id: slots[id]};
});
