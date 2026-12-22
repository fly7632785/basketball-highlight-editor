import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../providers/project_state.dart';
import '../../providers/shooter_grouping.dart';

const _keycaps = 'ASDFGQWERTHJKLYUIO';
const _shortcutKeys = <LogicalKeyboardKey>[
  LogicalKeyboardKey.keyA,
  LogicalKeyboardKey.keyS,
  LogicalKeyboardKey.keyD,
  LogicalKeyboardKey.keyF,
  LogicalKeyboardKey.keyG,
  LogicalKeyboardKey.keyQ,
  LogicalKeyboardKey.keyW,
  LogicalKeyboardKey.keyE,
  LogicalKeyboardKey.keyR,
  LogicalKeyboardKey.keyT,
  LogicalKeyboardKey.keyH,
  LogicalKeyboardKey.keyJ,
  LogicalKeyboardKey.keyK,
  LogicalKeyboardKey.keyL,
  LogicalKeyboardKey.keyY,
  LogicalKeyboardKey.keyU,
  LogicalKeyboardKey.keyI,
  LogicalKeyboardKey.keyO,
];

LogicalKeyboardKey? shooterShortcutKey(int slot) =>
    slot >= 0 && slot < _shortcutKeys.length ? _shortcutKeys[slot] : null;

String shooterOrderPreferenceKey(ShooterGrouping model) => model.roster == null
    ? 'bhe.shooter_order.project.${model.root ?? 'unknown'}'
    : 'bhe.shooter_order.roster.${model.roster!['id']}';

int? shooterKeySlot(String keycap, {required bool alt}) {
  if (alt || keycap.length != 1) return null;
  final upper = _keycaps.indexOf(keycap.toUpperCase());
  return upper < 0 ? null : upper;
}

String shooterKeyLabel(int slot, {required bool isMac}) {
  if (slot < 0 || slot >= _keycaps.length) return '';
  return _keycaps[slot];
}

final shooterBindingsProvider = FutureProvider<Map<String, int?>>((ref) async {
  final (model, _) = ref.watch(
    shooterGroupingProvider.select((m) => (m, m.revision)),
  );
  final roster = model.roster;
  final project = ref.watch(projectSessionProvider).projectId ?? model.root;
  // With a roster selected, its regulars own the front slots for good. Named
  // players of this game that are not on the roster follow, in memory only:
  // they belong to this game, so they never reserve slots in the roster's
  // saved map. Unnamed groups hold no key.
  final people = roster == null ? model.groups : model.members;
  final ids = {for (final person in people) person['id'] as String};
  final guests = roster == null
      ? const <String>[]
      : [
          for (final group in model.groups)
            if (group['anonymous'] != true &&
                !ids.contains(group['id'] as String))
              group['id'] as String,
        ];
  final key = roster == null
      ? 'bhe.shooter_keys.project.$project'
      : 'bhe.shooter_keys.roster.${roster['id']}';
  if (ids.isEmpty && guests.isEmpty) return {};
  // Capture this snapshot before awaiting; switching projects starts a new build.
  final prefs = await SharedPreferences.getInstance();
  final savedOrder = prefs.getStringList(shooterOrderPreferenceKey(model));
  if (savedOrder != null) {
    final orderedIds = [
      ...savedOrder.where(ids.contains),
      ...ids.where((id) => !savedOrder.contains(id)),
    ];
    final orderedSlots = <String, int?>{
      for (final (index, id) in orderedIds.indexed.take(_keycaps.length))
        id: index,
    };
    await prefs.setString(key, jsonEncode(orderedSlots));
    final taken = orderedIds.length.clamp(0, _keycaps.length);
    final guestOrder = [
      ...savedOrder.where(guests.contains),
      ...guests.where((id) => !savedOrder.contains(id)),
    ];
    return {
      ...orderedSlots,
      for (final (index, id) in guestOrder.indexed)
        id: taken + index < _keycaps.length ? taken + index : null,
    };
  }
  final raw = prefs.getString(key);
  final slots = raw == null
      ? <String, int?>{}
      : Map<String, int?>.from(jsonDecode(raw) as Map);
  final capacity = _keycaps.length;
  // The old writer appended identities in first-seen order. Only those in
  // its first 18 could have a null from unbinding a default shortcut.
  final unbound = [
    for (final (index, entry) in slots.entries.take(capacity).indexed)
      if (entry.value == null) (index, entry.key),
  ];
  final fresh = ids.where((id) => !slots.containsKey(id)).toList();
  // Reserve every saved slot, including absent identities and custom bindings.
  final free = {for (var i = 0; i < capacity; i++) i}
    ..removeAll(slots.values.nonNulls);
  if (fresh.isNotEmpty || (unbound.isNotEmpty && free.isNotEmpty)) {
    final displaced = <String>[];
    for (final (index, id) in unbound) {
      if (free.remove(index)) {
        slots[id] = index;
      } else {
        displaced.add(id);
      }
    }
    for (final id in [...displaced, ...fresh]) {
      final slot = free.firstOrNull;
      slots[id] = slot;
      free.remove(slot);
    }
    await prefs.setString(key, jsonEncode(slots));
  }
  final spare = (free.toList()..sort()).iterator;
  return {
    for (final id in ids) id: slots[id],
    for (final id in guests) id: spare.moveNext() ? spare.current : null,
  };
});
