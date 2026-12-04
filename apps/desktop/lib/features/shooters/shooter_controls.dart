import 'package:shared_preferences/shared_preferences.dart';
import 'shooter_photo.dart';
import 'shooter_action_style.dart';
import 'shooter_shortcuts.dart';
import 'package:go_router/go_router.dart';
import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../components/cs_progress_track.dart';
import '../../core/engine_session.dart';
import '../../theme/app_colors.dart';
import '../../theme/tokens.dart';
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

String? _clipTime(JsonMap clip) {
  final ms =
      clip['event_time_ms'] ??
      clip['review_start_ms'] ??
      clip['default_start_ms'];
  if (ms is! num) return null;
  final sec = ms ~/ 1000;
  return '${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')}';
}

String clipLabel(JsonMap clip) {
  final time = _clipTime(clip);
  return time == null ? "${clip['id']}" : "$time · ${clip['id']}";
}

String _shotLabel(String name, JsonMap? clip) {
  final time = clip == null ? null : _clipTime(clip);
  return time == null ? name : '$name · $time';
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

const _helpSeenKey = 'shooter_grouping_help_seen_v1';
final _helpSeenProvider = FutureProvider<bool>(
  (ref) async =>
      (await SharedPreferences.getInstance()).getBool(_helpSeenKey) ?? false,
);

class ShooterToolbar extends ConsumerStatefulWidget {
  const ShooterToolbar({
    super.key,
    required this.candidates,
    required this.onWatch,
  });
  final List<JsonMap> candidates;
  final ValueChanged<JsonMap> onWatch;
  @override
  ConsumerState<ShooterToolbar> createState() => _ShooterToolbarState();
}

class _ShooterToolbarState extends ConsumerState<ShooterToolbar> {
  bool? _showHelp;

  Future<void> _dismissHelp() async {
    setState(() => _showHelp = false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_helpSeenKey, true);
    if (mounted) ref.invalidate(_helpSeenProvider);
  }

  @override
  Widget build(BuildContext context) {
    final m = ref.watch(shooterGroupingProvider);
    if (m.root == null) return const SizedBox.shrink();
    final s = shooterStrings(context);
    final blocked = ref.watch(
      projectProvider.select((p) => p.exportRunning || p.analysisRunning),
    );
    final checkpoint = m.job?['checkpoint'] as Map?;
    final failedSources = (checkpoint?['failed_sources'] as List?)?.length ?? 0;
    final dropped = (checkpoint?['dropped_count'] as num?)?.toInt() ?? 0;
    final count = widget.candidates.where(shooterEligible).length;
    final failed = m.job?['state'] == 'failed';
    final cancelled = m.job?['state'] == 'cancelled';
    final seen = ref.watch(_helpSeenProvider).asData?.value;
    final showHelp = _showHelp ?? (seen == false);
    final progress = (((m.job?['progress'] as num?) ?? 0) * 100).round().clamp(
      0,
      100,
    );
    final problem =
        m.error?.toString() ??
        (failed ? (m.job?['error_message']?.toString()) : null);
    final stopped = failed || cancelled;
    final results = m.hasResults;
    final pending = results ? _pending(m, widget.candidates).length : 0;
    final canStart = m.editable && !blocked && count > 0;
    void start() =>
        m.start(ref.read(projectProvider.notifier).flushReviewQueue);
    void groups() => showDialog<void>(
      context: context,
      builder: (_) => _Groups(
        model: m,
        onWatch: widget.onWatch,
        onRerun: blocked || count == 0 ? null : start,
        onExport: (id) {
          ref.read(shooterExportScopeProvider.notifier).state = (
            active: true,
            id: id,
          );
          context.go('/export');
        },
      ),
    );
    final c = AppColors.of(context);
    final (
      title,
      icon,
      tone,
      actionLabel,
      actionKey,
      VoidCallback? action,
    ) = switch (m) {
      _ when m.needsReload => (
        s.shooterReadFailed,
        Icons.error_outline,
        c.error,
        s.shooterReload,
        'shooter-reload',
        m.busy ? null : m.reload,
      ),
      _ when m.running => (
        s.shooterProgress(progress),
        Icons.person_search_outlined,
        c.orange,
        s.shooterCancel,
        'shooter-cancel',
        m.busy ? null : m.cancel,
      ),
      _ when stopped => (
        failed ? s.shooterFailed : s.shooterCancelled,
        failed ? Icons.error_outline : Icons.person_outline,
        failed ? c.error : c.textSecondary,
        s.shooterRetry,
        'shooter-start',
        canStart ? start : null,
      ),
      _ when results => (
        s.shooterGroupSummary(m.groups.length, pending),
        Icons.groups_outlined,
        c.textSecondary,
        s.shooterGroups,
        'shooter-show-groups',
        groups,
      ),
      _ => (
        s.shooterCount(count),
        Icons.person_search_outlined,
        c.textSecondary,
        s.shooterStart,
        'shooter-start',
        canStart ? start : null,
      ),
    };
    final canShowHelp =
        !m.needsReload && !m.running && !stopped && m.data.isNotEmpty;
    final showProgress = m.running && !m.needsReload;
    final secondary = Theme.of(context).textTheme.bodySmall!.copyWith(
      fontSize: 12,
      height: 1.4,
      color: c.textSecondary,
    );
    final compactButton = TextButton.styleFrom(
      foregroundColor: showProgress ? c.textSecondary : c.orange,
      backgroundColor: showProgress
          ? c.surface3
          : Color.alphaBlend(c.orange.withValues(alpha: .09), c.surface2),
      disabledForegroundColor: c.textTertiary,
      disabledBackgroundColor: c.surface3,
      minimumSize: const Size(0, 26),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CsRadius.sm),
      ),
    );
    final guidance = canShowHelp && showHelp && !blocked && count > 0;
    final detail = problem == null ? null : context.bheText(problem);
    final note = [
      if (blocked && !showProgress) s.shooterBusy,
      if (failedSources > 0) '${s.shooterSourceMissing} · $failedSources',
      if (dropped > 0) '${s.shooterSourceChanged} · $dropped',
    ].join('  ·  ');
    return Container(
      margin: const EdgeInsets.only(bottom: Spacing.sm),
      padding: const EdgeInsets.fromLTRB(10, 5, 4, 5),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(CsRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: tone),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 13,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              TextButton(
                key: Key(actionKey),
                style: compactButton,
                onPressed: action,
                child: Text(actionLabel),
              ),
              if (m.editable || canShowHelp)
                PopupMenuButton<String>(
                  key: const Key('shooter-options'),
                  tooltip: s.shooterOptions,
                  padding: EdgeInsets.zero,
                  iconSize: 16,
                  constraints: const BoxConstraints(
                    minWidth: 168,
                    maxWidth: 280,
                  ),
                  style: IconButton.styleFrom(
                    minimumSize: const Size.square(28),
                    fixedSize: const Size.square(28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(Icons.more_horiz, color: c.textSecondary),
                  onSelected: (value) {
                    if (value == 'roster') _rosterPicker(context, ref, m);
                    if (value == 'help') setState(() => _showHelp = true);
                    if (value == 'groups') groups();
                  },
                  itemBuilder: (_) => [
                    if (stopped && results && !m.needsReload)
                      PopupMenuItem(
                        value: 'groups',
                        child: Text(s.shooterGroups),
                      ),
                    PopupMenuItem(
                      value: 'roster',
                      key: const Key('shooter-roster'),
                      enabled: m.editable,
                      child: Text(
                        '${s.shooterRoster} · ${m.roster?['name'] ?? s.shooterNone}',
                      ),
                    ),
                    if (canShowHelp && !blocked && count > 0)
                      PopupMenuItem(
                        value: 'help',
                        key: const Key('shooter-help-open'),
                        child: Text(s.shooterHelp),
                      ),
                  ],
                ),
            ],
          ),
          if (guidance)
            _GroupingHelp(
              key: const Key('shooter-first-help'),
              summary: results ? s.shooterHelpResults : s.shooterHelpBody,
              style: secondary,
              onDismiss: _dismissHelp,
            ),
          if (showProgress) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(23, 2, 4, 3),
              child: Text(s.shooterHelpRunning, style: secondary),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(23, 1, 8, 3),
              child: CsProgressTrack(
                key: const Key('shooter-progress'),
                value: progress / 100,
                height: 3,
              ),
            ),
          ],
          if (detail != null)
            TextButton(
              key: const Key('shooter-error-details'),
              style: compactButton.copyWith(
                alignment: Alignment.centerLeft,
                backgroundColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.fromLTRB(23, 2, 6, 3),
                ),
              ),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(title),
                  scrollable: true,
                  content: SelectableText(detail),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(s.shooterClose),
                    ),
                  ],
                ),
              ),
              child: Tooltip(
                message: s.shooterErrorDetails,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: secondary,
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 16, color: c.textSecondary),
                  ],
                ),
              ),
            ),
          if (note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(23, 2, 8, 3),
              child: Text(note, style: secondary),
            ),
          if (m.orphans.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('shooter-orphans'),
                style: compactButton,
                onPressed: !m.editable
                    ? null
                    : () => showDialog<void>(
                        context: context,
                        builder: (_) => _RecoverShooter(model: m),
                      ),
                child: Text(s.shooterOrphans(m.orphans.length)),
              ),
            ),
        ],
      ),
    );
  }
}

class _GroupingHelp extends StatefulWidget {
  const _GroupingHelp({
    super.key,
    required this.summary,
    required this.style,
    required this.onDismiss,
  });

  final String summary;
  final TextStyle style;
  final VoidCallback onDismiss;

  @override
  State<_GroupingHelp> createState() => _GroupingHelpState();
}

class _GroupingHelpState extends State<_GroupingHelp> {
  bool expanded = false;

  @override
  Widget build(BuildContext context) {
    final s = shooterStrings(context);
    final colors = AppColors.of(context);
    final iconStyle = IconButton.styleFrom(
      fixedSize: const Size(28, 26),
      minimumSize: Size.zero,
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      foregroundColor: colors.textSecondary,
      iconSize: 17,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(23, 2, 0, 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(widget.summary, style: widget.style)),
              Semantics(
                expanded: expanded,
                child: IconButton(
                  key: const Key('shooter-help-details'),
                  tooltip: expanded
                      ? s.shooterHideDetails
                      : s.shooterShowDetails,
                  style: iconStyle,
                  onPressed: () => setState(() => expanded = !expanded),
                  icon: Icon(expanded ? Icons.expand_less : Icons.expand_more),
                ),
              ),
              IconButton(
                key: const Key('shooter-help-dismiss'),
                tooltip: s.shooterGotIt,
                style: iconStyle,
                onPressed: widget.onDismiss,
                icon: Icon(Icons.close, size: 13, color: colors.textTertiary),
              ),
            ],
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 4, 8, 2),
              child: Text(s.shooterHelpDetails, style: widget.style),
            ),
        ],
      ),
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
                      for (final r in matches) ...[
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
                        if (r['id'] != null &&
                            r['id'] == m.data['roster_id'] &&
                            shooterRows(
                              r['members'],
                            ).any((p) => p['reference_path'] is String))
                          SizedBox(
                            height: 130,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                for (final person in shooterRows(r['members']))
                                  if (person['reference_path'] is String)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: Column(
                                        children: [
                                          ShooterPhoto(
                                            key: Key(
                                              "shooter-roster-photo-${person['id']}",
                                            ),
                                            path: person['reference_path'],
                                            label: shooterName(context, person),
                                            strings: s,
                                            height: 100,
                                          ),
                                          Text(shooterName(context, person)),
                                        ],
                                      ),
                                    ),
                              ],
                            ),
                          ),
                      ],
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
    if (m.root == null || (!m.hasResults && m.members.isEmpty)) {
      return const SizedBox.shrink();
    }
    ref.watch(shooterBindingsProvider);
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
    Future<void> assign(String? id) => m.assignClip(candidateId, id);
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

Future<bool> _assign(
  BuildContext context,
  ShooterGrouping m,
  JsonMap source, {
  JsonMap? reference,
  VoidCallback? watchReference,
  String? referenceLabel,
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
                    reference?['preview_path'] is String) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      ShooterPhoto(
                        path: reference!['preview_path'],
                        label: referenceLabel ?? s.shooterReviewRef,
                        strings: s,
                        width: 72,
                        height: 96,
                        onWatch: watchReference == null
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                watchReference();
                              },
                      ),
                      Expanded(
                        child: CheckboxListTile(
                          value: keep,
                          onChanged: (v) => update(() => keep = v == true),
                          title: Text(s.shooterSaveRef),
                          subtitle: Text(s.shooterReferenceHint),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Expanded(
                  child: ListView(
                    children: [
                      for (final p in items)
                        Row(
                          children: [
                            if (p['reference_path'] is String)
                              ShooterPhoto(
                                key: Key("shooter-person-photo-${p['id']}"),
                                path: p['reference_path'],
                                label: shooterName(ctx, p),
                                strings: s,
                                width: 72,
                                height: 96,
                              ),
                            Expanded(
                              child: ListTile(
                                key: Key('shooter-person-${p['id']}'),
                                title: Text(shooterName(ctx, p)),
                                trailing: _ShooterKeycap(id: p['id'] as String),
                                onTap: () => Navigator.pop(ctx, {
                                  'shooter_id': p['id'],
                                  if (keep)
                                    'reference_candidate_id':
                                        reference!['candidate_id'],
                                }),
                              ),
                            ),
                          ],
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
  if (edit == null || !m.editable) return false;
  if (source['candidate_ids'] case [final String id]
      when edit.length == 1 && edit.containsKey('shooter_id')) {
    await m.assignClip(id, edit['shooter_id'] as String?);
  } else {
    await m.edit({'op': 'assign', ...source, ...edit});
  }
  return m.error == null;
}

class _ShooterKeycap extends ConsumerWidget {
  const _ShooterKeycap({required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slot = ref.watch(shooterBindingsProvider).asData?.value[id];
    if (slot == null) return const SizedBox.shrink();
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    return Container(
      key: Key('shooter-cap-$id'),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(shooterKeyLabel(slot, isMac: mac)),
    );
  }
}

class _Groups extends ConsumerStatefulWidget {
  const _Groups({
    required this.model,
    required this.onWatch,
    required this.onExport,
    required this.onRerun,
  });
  final ValueChanged<String?> onExport;
  final VoidCallback? onRerun;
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
    final project = ref.watch(projectProvider);
    final clips = {for (final c in project.candidates) c['id']: c};
    VoidCallback? watchClip(JsonMap? candidate) {
      if (candidate == null) return null;
      final videoId = candidate['video_id'] ?? project.video?['id'];
      final video =
          project.videos.where((v) => v['id'] == videoId).firstOrNull ??
          (project.video?['id'] == videoId ? project.video : null);
      final source = video?['source_path'];
      if (source is! String ||
          source.isEmpty ||
          video?['source_exists'] == false) {
        return null;
      }
      return () {
        Navigator.pop(context);
        widget.onWatch(candidate);
      };
    }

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
    final reference = rows
        .where((a) => a['preview_path'] is String)
        .firstOrNull;
    final actionStyle = shooterActionStyle(context);
    Widget groupRow(JsonMap g) {
      final members = g['id'] == null
          ? pending
          : m.assignments.where(
              (a) =>
                  a['shooter_id'] == g['id'] &&
                  (g['candidate_ids'] as List).contains(a['candidate_id']),
            );
      final first =
          members.where((a) => a['preview_path'] is String).firstOrNull ??
          members.firstOrNull;
      final clip = clips[first?['candidate_id']];
      final name = shooterName(context, g);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            ShooterPhoto(
              key: Key("shooter-photo-group-${g['id'] ?? 'pending'}"),
              path: first?['preview_path'],
              pathMissing: first?['preview_missing'] == true,
              label: _shotLabel(name, clip),
              strings: s,
              onWatch: watchClip(clip),
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: SizedBox(
                height: ShooterPhoto.defaultHeight,
                child: TextButton(
                  style: shooterActionStyle(context, padding: EdgeInsets.zero),
                  onPressed: () => setState(() {
                    selectedGroup = g['id'] ?? '';
                    selected.clear();
                  }),
                  child: ListTile(
                    title: Text(name),
                    trailing: Text(s.shooterClips(members.length)),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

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
                    for (final g in groups) groupRow(g),
                  ],
                ),
              )
            else ...[
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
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
                              reference: reference,
                              referenceLabel: _shotLabel(
                                shooterName(context, group),
                                clips[reference?['candidate_id']],
                              ),
                              watchReference: watchClip(
                                clips[reference?['candidate_id']],
                              ),
                            ),
                      child: Text(
                        group['anonymous'] == true && m.members.isNotEmpty
                            ? s.shooterRosterPerson
                            : s.shooterMerge,
                      ),
                    ),
                  FilledButton.icon(
                    key: const Key('shooter-move'),
                    icon: const Icon(Icons.drive_file_move_outline, size: 17),
                    style: shooterActionStyle(context, filled: true),
                    onPressed: !enabled || selected.isEmpty
                        ? null
                        : () async {
                            final moved = await _assign(context, m, {
                              'candidate_ids': selected.toList(),
                            });
                            if (moved && mounted) setState(selected.clear);
                          },
                    label: Text('${s.shooterMove} (${selected.length})'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  key: ValueKey('shooter-clips-$selectedGroup'),
                  primary: false,
                  padding: const EdgeInsets.only(bottom: 8),
                  itemCount: rows.length,
                  itemBuilder: (ctx, i) {
                    final a = rows[i],
                        id = a['candidate_id'] as String,
                        path = a['preview_path'];
                    final member = m.members.any(
                      (p) => p['id'] == a['shooter_id'],
                    );
                    final canReviewReference =
                        path is String && member && a['source'] == 'manual';
                    final clip = clips[id];
                    final watch = watchClip(clip);
                    final label = _shotLabel(shooterName(context, group), clip);
                    void select(bool? value) => setState(() {
                      if (value == true) {
                        selected.add(id);
                      } else {
                        selected.remove(id);
                      }
                    });
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          ShooterPhoto(
                            key: Key('shooter-photo-clip-$id'),
                            path: path,
                            pathMissing: a['preview_missing'] == true,
                            showWatchOnMissing: false,
                            label: label,
                            strings: s,
                            onWatch: watch,
                          ),
                          const SizedBox(width: Spacing.sm),
                          Expanded(
                            flex: 2,
                            child: Semantics(
                              checked: selected.contains(id),
                              child: SizedBox(
                                height: ShooterPhoto.defaultHeight,
                                child: TextButton(
                                  key: Key('shooter-select-$id'),
                                  isSemanticButton: false,
                                  style: shooterActionStyle(
                                    context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: Spacing.sm,
                                    ),
                                  ),
                                  onPressed: enabled
                                      ? () => select(!selected.contains(id))
                                      : null,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          label,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleMedium,
                                        ),
                                      ),
                                      ExcludeSemantics(
                                        child: ExcludeFocus(
                                          child: IgnorePointer(
                                            child: Checkbox(
                                              value: selected.contains(id),
                                              onChanged: enabled
                                                  ? select
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (watch != null || canReviewReference) ...[
                            const SizedBox(width: Spacing.sm),
                            Expanded(
                              child: SizedBox(
                                height: ShooterPhoto.defaultHeight,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (watch != null)
                                      Expanded(
                                        child: TextButton.icon(
                                          key: Key('shooter-original-$id'),
                                          style: shooterActionStyle(
                                            context,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: Spacing.xs,
                                            ),
                                          ),
                                          icon: const Icon(
                                            Icons.play_circle_outline,
                                            size: 17,
                                          ),
                                          label: Text(s.shooterWatch),
                                          onPressed: watch,
                                        ),
                                      ),
                                    if (canReviewReference && watch != null)
                                      const SizedBox(height: 4),
                                    if (canReviewReference)
                                      Expanded(
                                        child: TextButton(
                                          style: actionStyle,
                                          onPressed: !enabled
                                              ? null
                                              : () async {
                                                  final ok = await showDialog<bool>(
                                                    context: context,
                                                    builder: (ctx) => AlertDialog(
                                                      title: Text(
                                                        s.shooterReviewRef,
                                                      ),
                                                      scrollable: true,
                                                      content: Column(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          ShooterPhoto(
                                                            path: path,
                                                            label: label,
                                                            strings: s,
                                                            width: 220,
                                                            height: 220,
                                                            onWatch:
                                                                watch == null
                                                                ? null
                                                                : () {
                                                                    Navigator.pop(
                                                                      ctx,
                                                                    );
                                                                    watch();
                                                                  },
                                                          ),
                                                          const SizedBox(
                                                            height: 12,
                                                          ),
                                                          SizedBox(
                                                            width: 260,
                                                            child: Text(
                                                              s.shooterReferenceHint,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      actions: [
                                                        TextButton(
                                                          onPressed: () =>
                                                              Navigator.pop(
                                                                ctx,
                                                              ),
                                                          child: Text(
                                                            s.shooterCancel,
                                                          ),
                                                        ),
                                                        TextButton(
                                                          onPressed: () =>
                                                              Navigator.pop(
                                                                ctx,
                                                                true,
                                                              ),
                                                          child: Text(
                                                            s.shooterSaveRef,
                                                          ),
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
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (group == null)
          TextButton(
            key: const Key('shooter-rerun'),
            onPressed: !enabled || widget.onRerun == null
                ? null
                : () {
                    Navigator.pop(context);
                    widget.onRerun!();
                  },
            child: Text(s.shooterRerun),
          ),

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
