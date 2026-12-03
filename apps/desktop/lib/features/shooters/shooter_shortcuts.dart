import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../providers/project_state.dart';
import '../../providers/shooter_grouping.dart';

const _keys = [
  (LogicalKeyboardKey.keyA, PhysicalKeyboardKey.keyA),
  (LogicalKeyboardKey.keyS, PhysicalKeyboardKey.keyS),
  (LogicalKeyboardKey.keyD, PhysicalKeyboardKey.keyD),
  (LogicalKeyboardKey.keyF, PhysicalKeyboardKey.keyF),
  (LogicalKeyboardKey.keyG, PhysicalKeyboardKey.keyG),
  (LogicalKeyboardKey.keyH, PhysicalKeyboardKey.keyH),
  (LogicalKeyboardKey.keyJ, PhysicalKeyboardKey.keyJ),
  (LogicalKeyboardKey.keyK, PhysicalKeyboardKey.keyK),
  (LogicalKeyboardKey.keyL, PhysicalKeyboardKey.keyL),
];

int get shooterKeyCount => _keys.length * 2;

int? shooterKeySlot(KeyEvent event, {required bool alt}) {
  // Option can report a symbol as its logical key (e.g. Option+L produces ¬).
  final index = _keys.indexWhere(
    (pair) => alt ? pair.$2 == event.physicalKey : pair.$1 == event.logicalKey,
  );
  return index < 0 ? null : index + (alt ? _keys.length : 0);
}

String shooterKeyLabel(int slot, {required bool isMac}) {
  final letter = _keys[slot % _keys.length].$1.keyLabel;
  return slot < _keys.length ? letter : '${isMac ? '⌥' : 'Alt'}+$letter';
}

final shooterBindingsProvider =
    AsyncNotifierProvider<ShooterBindings, Map<String, int?>>(
      ShooterBindings.new,
    );

class ShooterBindings extends AsyncNotifier<Map<String, int?>> {
  late String _prefsKey;
  late SharedPreferences _prefs;

  @override
  Future<Map<String, int?>> build() async {
    final (model, _) = ref.watch(
      shooterGroupingProvider.select((m) => (m, m.revision)),
    );
    final roster = model.roster;
    final project = ref.watch(projectSessionProvider).projectId ?? model.root;
    final people = roster == null ? model.groups : model.members;
    final ids = {for (final person in people) person['id'] as String};
    _prefsKey = roster == null
        ? 'bhe.shooter_keys.project.$project'
        : 'bhe.shooter_keys.roster.${roster['id']}';
    if (ids.isEmpty) return {};
    // Capture this snapshot before awaiting; switching projects starts a new build.
    final key = _prefsKey;
    final prefs = _prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    final slots = raw == null
        ? <String, int?>{}
        : Map<String, int?>.from(jsonDecode(raw) as Map);
    final fresh = ids.where((id) => !slots.containsKey(id)).toList();
    if (fresh.isNotEmpty) {
      // Keep absent identities reserved: undo or re-inclusion can bring them back.
      final used = slots.values.toSet();
      final free = List.generate(
        shooterKeyCount,
        (i) => i,
      ).where((slot) => !used.contains(slot)).iterator;
      for (final id in fresh) {
        slots[id] = free.moveNext() ? free.current : null;
      }
      await prefs.setString(key, jsonEncode(slots));
    }
    return {for (final id in ids) id: slots[id]};
  }

  Future<void> bind(String id, int? slot) async {
    final current = state.asData?.value;
    if (state.isLoading || current == null || !current.containsKey(id)) return;
    if (slot != null && (slot < 0 || slot >= shooterKeyCount)) return;
    final key = _prefsKey;
    final slots = Map<String, int?>.from(
      jsonDecode(_prefs.getString(key)!) as Map,
    );
    // Explicitly choosing an unused key also releases any retired group's reservation.
    if (slot != null) {
      if (current.keys.any((person) => slots[person] == slot)) return;
      slots.updateAll((person, value) => value == slot ? null : value);
    }
    slots[id] = slot;
    final saved = _prefs.setString(key, jsonEncode(slots));
    ref.invalidateSelf();
    await saved;
  }
}
