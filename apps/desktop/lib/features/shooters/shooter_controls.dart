import 'dart:io';
import 'package:go_router/go_router.dart';
import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/engine_session.dart';
import '../../providers/player_groups_provider.dart';
import '../../providers/project_state.dart';
import '../../providers/shooter_grouping.dart';

BheLocalizations shooterStrings(BuildContext context) =>
    Localizations.of<BheLocalizations>(context, BheLocalizations) ??
    lookupBheLocalizations(Localizations.localeOf(context));

String shooterName(BuildContext context, JsonMap person) {
  final name = person['name']?.toString() ?? '';
  final number = RegExp(r'^球员\s*(\d+)$').firstMatch(name);
  return person['anonymous'] == true && number != null
      ? shooterStrings(context).shooterAnonymous(int.parse(number[1]!))
      : name;
}

String clipLabel(JsonMap clip) {
  final ms =
      clip['event_time_ms'] ??
      clip['review_start_ms'] ??
      clip['default_start_ms'];
  if (ms is! num) return '${clip['id']}';
  final sec = ms ~/ 1000;
  return '${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')} · ${clip['id']}';
}

// Live review decisions may have changed since the recognition job finished.
List<JsonMap> _pending(ShooterGrouping model, Iterable<JsonMap> clips) {
  final assignments = {for (final a in model.assignments) a['candidate_id']: a};
  return [
    for (final clip in clips)
      if (shooterEligible(clip) &&
          assignments[clip['id']]?['shooter_id'] == null)
        assignments[clip['id']] ?? {'candidate_id': clip['id']},
  ];
}

class ShooterToolbar extends ConsumerWidget {
  const ShooterToolbar({
    super.key,
    required this.candidates,
    required this.onWatch,
  });
  final List<JsonMap> candidates;
  final ValueChanged<JsonMap> onWatch;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(shooterGroupingProvider);
    if (m.root == null) return const SizedBox.shrink();
    final s = shooterStrings(context);
    final blocked = ref.watch(
      projectProvider.select((p) => p.exportRunning || p.analysisRunning),
    );
    final checkpoint = m.job?['checkpoint'] as Map?;
    final failedSources = (checkpoint?['failed_sources'] as List?)?.length ?? 0;
    final dropped = (checkpoint?['dropped_count'] as num?)?.toInt() ?? 0;
    final referenceMember = m.members
        .where((p) => p['reference_path'] is String)
        .firstOrNull;
    final count = candidates.where(shooterEligible).length;
    final failed = m.job?['state'] == 'failed';
    final cancelled = m.job?['state'] == 'cancelled';
    final pct = (((m.job?['progress'] as num?) ?? 0) * 100).round().clamp(
      0,
      100,
    );
    final status = blocked
        ? s.shooterBusy
        : (m.error != null ? context.bheText(m.error.toString()) : null) ??
              (failed
                  ? '${s.shooterFailed} · ${context.bheText(m.job?['error_message']?.toString() ?? s.shooterTaskError)}'
                  : cancelled
                  ? s.shooterCancelled
                  : m.hasResults
                  ? s.shooterGroupSummary(
                      m.groups.length,
                      _pending(m, candidates).length,
                    )
                  : s.shooterCount(count));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (m.needsReload)
              TextButton(
                onPressed: m.busy ? null : m.reload,
                child: Text(s.shooterReload),
              )
            else if (m.running) ...[
              Text(s.shooterProgress(pct)),
              TextButton(
                onPressed: m.busy ? null : m.cancel,
                child: Text(s.shooterCancel),
              ),
            ] else
              TextButton.icon(
                key: const Key('shooter-start'),
                onPressed: !m.editable || blocked || count == 0
                    ? null
                    : () => m.start(
                        ref.read(projectProvider.notifier).flushReviewQueue,
                      ),
                icon: const Icon(Icons.person_search_outlined, size: 17),
                label: Text(
                  failed || cancelled
                      ? s.shooterRetry
                      : m.hasResults
                      ? s.shooterRerun
                      : s.shooterStart,
                ),
              ),
            TextButton(
              key: const Key('shooter-roster'),
              onPressed: !m.editable
                  ? null
                  : () => _rosterPicker(context, ref, m),
              child: Text(
                '${s.shooterRoster} · ${m.roster?['name'] ?? s.shooterNone}',
              ),
            ),
          ],
        ),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            Tooltip(
              message: status,
              child: Text(
                status,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            if (referenceMember != null)
              Tooltip(
                message: shooterName(context, referenceMember),
                child: _thumb(referenceMember['reference_path'], size: 26),
              ),
            if (failedSources > 0)
              Text('${s.shooterSourceMissing} · $failedSources'),
            if (dropped > 0) Text('${s.shooterSourceChanged} · $dropped'),
            if (m.orphans.isNotEmpty)
              TextButton(
                key: const Key('shooter-orphans'),
                onPressed: !m.editable
                    ? null
                    : () => showDialog<void>(
                        context: context,
                        builder: (_) => _RecoverShooter(model: m),
                      ),
                child: Text(s.shooterOrphans(m.orphans.length)),
              ),
            if (m.hasResults)
              TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => _Groups(
                    model: m,
                    onWatch: onWatch,
                    onExport: (id) {
                      ref.read(shooterExportScopeProvider.notifier).state = (
                        active: true,
                        id: id,
                      );
                      context.go('/export');
                    },
                  ),
                ),
                child: Text(s.shooterGroups),
              ),
          ],
        ),
      ],
    );
  }
}

Future<void> _rosterPicker(
  BuildContext context,
  WidgetRef ref,
  ShooterGrouping m,
) async {
  final legacy = ref.read(playerGroupsProvider.notifier);
  await legacy.ready;
  if (!context.mounted || !m.editable) return;
  final local = ref.read(playerGroupsProvider);
  final imports = {for (final g in local) g.name: g.players};
  final s = shooterStrings(context);
  final rosters = [
    ...m.rosters,
    for (final g in local)
      if (!m.rosters.any((r) => r['name'] == g.name))
        {
          'name': g.name,
          'members': [
            for (final p in g.players) {'name': p},
          ],
        },
  ];
  var query = '';
  final edit = await showDialog<JsonMap>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        final matches = rosters.where(
          (r) => [
            r['name'],
            ...shooterRows(r['members']).map((p) => p['name']),
          ].any((n) => '$n'.toLowerCase().contains(query.toLowerCase())),
        );
        return AlertDialog(
          title: Text(s.shooterRoster),
          content: SizedBox(
            width: 340,
            height: 330,
            child: Column(
              children: [
                TextField(
                  autofocus: true,
                  decoration: InputDecoration(labelText: s.shooterSearchRoster),
                  onChanged: (v) => update(() => query = v.trim()),
                ),
                Expanded(
                  child: ListView(
                    children: [
                      ListTile(
                        title: Text(s.shooterNone),
                        onTap: () => Navigator.pop(ctx, {
                          'op': 'select_roster',
                          'roster_id': null,
                        }),
                      ),
                      for (final r in matches)
                        ListTile(
                          title: Text('${r['name']}'),
                          onTap: () => Navigator.pop(ctx, {
                            'op': 'select_roster',
                            if (!imports.containsKey(r['name']))
                              'roster_id': r['id']
                            else ...{
                              'roster_name': r['name'],
                              'members': imports[r['name']],
                            },
                          }),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  if (edit != null) await m.edit(edit);
}

class ShooterInline extends ConsumerWidget {
  const ShooterInline({super.key, required this.candidateId});
  final String candidateId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(shooterGroupingProvider);
    if (m.root == null || !m.hasResults) return const SizedBox.shrink();
    final s = shooterStrings(context);
    final a = m.assignments
        .where((e) => e['candidate_id'] == candidateId)
        .firstOrNull;
    final group = m.groups
        .where((g) => g['id'] == a?['shooter_id'])
        .firstOrNull;
    final recheck = a?['needs_recheck'] == true;
    final previousId = a?['previous_shooter_id'];
    final previousName = a?['previous_shooter_name'] as String?;
    Future<void> assign(String? id) => m.edit({
      'op': 'assign',
      'candidate_ids': [candidateId],
      'shooter_id': id,
    });
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          recheck && previousName != null
              ? s.shooterRecheck(previousName)
              : '${s.shooterTitle} · ${group == null ? s.shooterPending : shooterName(context, group)}',
        ),
        if (recheck && previousId is String)
          TextButton(
            key: const Key('shooter-keep-previous'),
            onPressed: m.editable ? () => assign(previousId) : null,
            child: Text(s.shooterKeepPrevious),
          ),
        TextButton(
          key: const Key('shooter-change'),
          onPressed: !m.editable
              ? null
              : () => _assign(context, m, {
                  'candidate_ids': [candidateId],
                }),
          child: Text(s.shooterChange),
        ),
        if (recheck)
          TextButton(
            key: const Key('shooter-keep-pending'),
            onPressed: m.editable ? () => assign(null) : null,
            child: Text(s.shooterKeepPending),
          ),
        if (m.data['can_undo'] == true)
          IconButton(
            key: const Key('shooter-undo'),
            tooltip: s.shooterUndo,
            onPressed: !m.editable ? null : () => m.edit({'op': 'undo'}),
            icon: const Icon(Icons.undo, size: 17),
          ),
      ],
    );
  }
}

// A retired manual decision has no current clip. Show the old event and let
// the reviewer select a target explicitly. Time is display information only.
class _RecoverShooter extends ConsumerStatefulWidget {
  const _RecoverShooter({required this.model});

  final ShooterGrouping model;

  @override
  ConsumerState<_RecoverShooter> createState() => _RecoverShooterState();
}

class _RecoverShooterState extends ConsumerState<_RecoverShooter> {
  String? _selectedOrigin;
  static String _event(JsonMap row) {
    final ms = row['event_time_ms'];
    final id = row['id'] ?? row['candidate_id'];
    if (ms is! int) return id.toString();
    final seconds = (ms ~/ 1000 % 60).toString().padLeft(2, '0');
    final millis = (ms % 1000).toString().padLeft(3, '0');
    return '${ms ~/ 60000}:$seconds.$millis · $id';
  }

  @override
  Widget build(BuildContext context) {
    final model = ref.watch(shooterGroupingProvider);
    final active = identical(model, widget.model);
    final s = shooterStrings(context);
    final origins = active ? model.orphans : <JsonMap>[];
    final origin = origins.length == 1
        ? origins.single
        : origins.where((row) => row['id'] == _selectedOrigin).firstOrNull;
    final assignments = {
      for (final a in model.assignments) a['candidate_id']: a,
    };
    final project = ref.watch(projectProvider);
    String oldClip(JsonMap row) {
      final time = _event({...row, 'id': row['candidate_id']});
      final video = project.videos
          .where((v) => v['id'] == row['video_id'])
          .firstOrNull;
      final source = video?['source_path'] as String?;
      final label = source == null
          ? row['video_id']
          : source.split(RegExp(r'[/\\]')).last;
      return s.shooterOldClip('$label · $time');
    }

    final targets = origin == null
        ? <JsonMap>[]
        : project.candidates.where((c) {
            final a = assignments[c['id']];
            return c['video_id'] == origin['video_id'] &&
                shooterEligible(c) &&
                a?['eligible'] == true &&
                a?['source'] == 'unknown' &&
                a?['shooter_id'] == null;
          }).toList();
    return AlertDialog(
      title: Text(s.shooterOrphans(origins.length)),
      content: SizedBox(
        width: 480,
        height: 320,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (origin != null) ...[
              Text(
                s.shooterOldDecision(
                  origin['previous_shooter_name'] as String? ??
                      s.shooterPending,
                ),
              ),
              Text(oldClip(origin)),
              const Divider(),
              Text(targets.isEmpty ? s.shooterNoTarget : s.shooterChooseTarget),
              Expanded(
                child: ListView.builder(
                  itemCount: targets.length,
                  itemBuilder: (ctx, i) {
                    final target = targets[i];
                    return ListTile(
                      key: Key('shooter-target-${target['id']}'),
                      title: Text(_event(target)),
                      onTap: !model.editable
                          ? null
                          : () async {
                              await model.edit({
                                'op': 'restore_orphan',
                                'orphan_id': origin['id'],
                                'candidate_id': target['id'],
                              });
                              if (mounted && model.error == null) {
                                Navigator.of(this.context).pop();
                              }
                            },
                    );
                  },
                ),
              ),
            ] else
              Expanded(
                child: ListView(
                  children: [
                    for (final row in origins)
                      ListTile(
                        title: Text(
                          s.shooterOldDecision(
                            row['previous_shooter_name'] as String? ??
                                s.shooterPending,
                          ),
                        ),
                        subtitle: Text(oldClip(row)),
                        onTap: () => setState(
                          () => _selectedOrigin = row['id'] as String,
                        ),
                      ),
                  ],
                ),
              ),
            if (model.error != null)
              Text(context.bheText(model.error.toString())),
          ],
        ),
      ),
      actions: [
        if (origin != null && origins.length > 1)
          TextButton(
            onPressed: () => setState(() => _selectedOrigin = null),
            child: Text(s.shooterOrphans(origins.length)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.shooterClose),
        ),
      ],
    );
  }
}

Widget _thumb(String path, {double size = 48}) => Image.file(
  File(path),
  width: size,
  height: size,
  fit: BoxFit.contain,
  errorBuilder: (_, _, _) => Icon(Icons.broken_image_outlined, size: size / 2),
);

Future<String?> _name(
  BuildContext context,
  String title, [
  String initial = '',
]) async {
  final s = shooterStrings(context);
  var value = initial;
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextFormField(
        autofocus: true,
        initialValue: initial,
        decoration: InputDecoration(labelText: s.shooterName),
        onChanged: (v) => value = v.trim(),
        onFieldSubmitted: (v) {
          if (v.trim().isNotEmpty) Navigator.pop(ctx, v.trim());
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(s.shooterCancel),
        ),
        FilledButton(
          onPressed: () {
            if (value.trim().isNotEmpty) Navigator.pop(ctx, value.trim());
          },
          child: Text(s.shooterDone),
        ),
      ],
    ),
  );
}

Future<void> _assign(
  BuildContext context,
  ShooterGrouping m,
  JsonMap source, {
  JsonMap? reference,
}) async {
  final s = shooterStrings(context);
  final people = <String, JsonMap>{
    for (final g in m.groups) g['id'] as String: g,
    for (final p in m.members) p['id'] as String: p,
  }.values.where((p) => p['id'] != source['group_id']).toList();
  people.sort(
    (a, b) => (b['reference_path'] != null ? 1 : 0).compareTo(
      a['reference_path'] != null ? 1 : 0,
    ),
  );
  var query = '';
  var all = false;
  var keep = false;
  final edit = await showDialog<JsonMap>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        final matches = people.where(
          (p) => shooterName(
            context,
            p,
          ).toLowerCase().contains(query.toLowerCase()),
        );
        final eligible = keep
            ? matches.where(
                (p) => m.members.any((member) => member['id'] == p['id']),
              )
            : matches;
        final items = query.isEmpty && !all ? eligible.take(4) : eligible;
        return AlertDialog(
          title: Text(s.shooterChange),
          content: SizedBox(
            width: 380,
            height: 400,
            child: Column(
              children: [
                TextField(
                  key: const Key('shooter-search'),
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: s.shooterSearch,
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (v) => update(() => query = v.trim()),
                ),
                if (m.members.isNotEmpty &&
                    reference?['preview_path'] is String)
                  CheckboxListTile(
                    secondary: _thumb(reference!['preview_path']),
                    value: keep,
                    onChanged: (v) => update(() => keep = v == true),
                    title: Text(s.shooterSaveRef),
                  ),
                Expanded(
                  child: ListView(
                    children: [
                      for (final p in items)
                        ListTile(
                          key: Key('shooter-person-${p['id']}'),
                          leading: p['reference_path'] is String
                              ? _thumb(p['reference_path'])
                              : null,
                          title: Text(shooterName(ctx, p)),
                          onTap: () => Navigator.pop(ctx, {
                            'shooter_id': p['id'],
                            if (keep)
                              'reference_candidate_id':
                                  reference!['candidate_id'],
                          }),
                        ),
                      if (query.isEmpty && !all && matches.length > 4)
                        TextButton(
                          onPressed: () => update(() => all = true),
                          child: Text(s.shooterMore),
                        ),
                      if (matches.isEmpty && query.isNotEmpty)
                        Text(s.shooterNoMatches),
                      if (!keep)
                        ListTile(
                          key: const Key('shooter-person-pending'),
                          title: Text(s.shooterPending),
                          onTap: () => Navigator.pop(ctx, {'shooter_id': null}),
                        ),
                      if (!keep)
                        ListTile(
                          title: Text(s.shooterNew),
                          leading: const Icon(Icons.add),
                          onTap: () async {
                            final name = await _name(ctx, s.shooterNew, query);
                            if (name != null && ctx.mounted) {
                              Navigator.pop(ctx, {'name': name});
                            }
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  if (edit != null) await m.edit({'op': 'assign', ...source, ...edit});
}

class _Groups extends ConsumerStatefulWidget {
  const _Groups({
    required this.model,
    required this.onWatch,
    required this.onExport,
  });
  final ValueChanged<String?> onExport;
  final ValueChanged<JsonMap> onWatch;
  final ShooterGrouping model;
  @override
  ConsumerState<_Groups> createState() => _GroupsState();
}

class _GroupsState extends ConsumerState<_Groups> {
  String? selectedGroup;
  final selected = <String>{};
  @override
  Widget build(BuildContext context) {
    final m = ref.watch(shooterGroupingProvider);
    final s = shooterStrings(context);
    if (!identical(m, widget.model)) {
      return AlertDialog(
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.shooterClose),
          ),
        ],
      );
    }
    final clips = {
      for (final c in ref.watch(projectProvider.select((v) => v.candidates)))
        c['id']: c,
    };
    final pending = _pending(m, clips.values);
    final groups = [
      ...m.groups,
      if (pending.isNotEmpty) {'id': null, 'name': s.shooterPending},
    ];
    final group = groups
        .where((g) => (g['id'] ?? '') == selectedGroup)
        .firstOrNull;
    final rows = group?['id'] == null
        ? pending
        : m.assignments
              .where(
                (a) =>
                    a['shooter_id'] == group!['id'] &&
                    clips.containsKey(a['candidate_id']),
              )
              .toList();
    final enabled = m.editable;
    return AlertDialog(
      title: Text(
        group == null ? s.shooterGroups : shooterName(context, group),
      ),
      content: SizedBox(
        width: 540,
        height: 395,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (m.error != null) Text(context.bheText('${m.error}')),
            if (group == null)
              Expanded(
                child: ListView(
                  children: [
                    if (groups.isEmpty) Text(s.shooterEmptyGroups),
                    for (final g in groups)
                      ListTile(
                        title: Text(shooterName(context, g)),
                        trailing: Text(
                          s.shooterClips(
                            (g['candidate_ids'] as List?)
                                    ?.where(clips.containsKey)
                                    .length ??
                                pending.length,
                          ),
                        ),
                        onTap: () => setState(() {
                          selectedGroup = g['id'] ?? '';
                          selected.clear();
                        }),
                      ),
                  ],
                ),
              )
            else ...[
              Wrap(
                children: [
                  if (group['id'] != null)
                    TextButton(
                      onPressed: !enabled
                          ? null
                          : () async {
                              final name = await _name(
                                context,
                                s.shooterRename,
                                shooterName(context, group),
                              );
                              if (name != null) {
                                await m.edit({
                                  'op': 'rename',
                                  'shooter_id': group['id'],
                                  'name': name,
                                });
                              }
                            },
                      child: Text(s.shooterRename),
                    ),
                  if (group['id'] != null)
                    TextButton(
                      onPressed: !enabled
                          ? null
                          : () => _assign(
                              context,
                              m,
                              {'group_id': group['id']},
                              reference: rows
                                  .where((a) => a['preview_path'] is String)
                                  .firstOrNull,
                            ),
                      child: Text(
                        group['anonymous'] == true && m.members.isNotEmpty
                            ? s.shooterRosterPerson
                            : s.shooterMerge,
                      ),
                    ),
                  TextButton(
                    onPressed: !enabled || selected.isEmpty
                        ? null
                        : () async {
                            await _assign(context, m, {
                              'candidate_ids': selected.toList(),
                            });
                            if (mounted) setState(selected.clear);
                          },
                    child: Text(s.shooterMove),
                  ),
                ],
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (ctx, i) {
                    final a = rows[i],
                        id = a['candidate_id'] as String,
                        path = a['preview_path'];
                    final member = m.members.any(
                      (p) => p['id'] == a['shooter_id'],
                    );
                    return CheckboxListTile(
                      value: selected.contains(id),
                      title: Text(clipLabel(clips[id] ?? {'id': id})),
                      subtitle:
                          path is String && member && a['source'] == 'manual'
                          ? Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                onPressed: !enabled
                                    ? null
                                    : () async {
                                        final ok = await showDialog<bool>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: Text(s.shooterReviewRef),
                                            content: _thumb(path, size: 220),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx),
                                                child: Text(s.shooterCancel),
                                              ),
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, true),
                                                child: Text(s.shooterSaveRef),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (ok == true) {
                                          await m.edit({
                                            'op': 'save_reference',
                                            'candidate_id': id,
                                          });
                                        }
                                      },
                                child: Text(s.shooterReviewRef),
                              ),
                            )
                          : null,
                      secondary: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (path is String) _thumb(path),
                          IconButton(
                            tooltip: s.shooterWatch,
                            icon: const Icon(Icons.play_circle_outline),
                            onPressed: clips[id] == null
                                ? null
                                : () {
                                    Navigator.pop(context);
                                    widget.onWatch(clips[id]!);
                                  },
                          ),
                        ],
                      ),
                      onChanged: !enabled
                          ? null
                          : (v) => setState(() {
                              if (v == true) {
                                selected.add(id);
                              } else {
                                selected.remove(id);
                              }
                            }),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if ((group == null && m.groups.isNotEmpty) || group?['id'] != null)
          TextButton(
            onPressed: enabled
                ? () {
                    Navigator.pop(context);
                    widget.onExport(group?['id'] as String?);
                  }
                : null,
            child: Text(s.shooterExport),
          ),
        if (group != null)
          TextButton(
            onPressed: () => setState(() {
              selectedGroup = null;
              selected.clear();
            }),
            child: Text(s.shooterGroups),
          ),
        if (m.data['can_undo'] == true)
          TextButton(
            onPressed: enabled ? () => m.edit({'op': 'undo'}) : null,
            child: Text(s.shooterUndo),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.shooterClose),
        ),
      ],
    );
  }
}
