import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';
import 'shooter_photo.dart';
import 'shooter_loop.dart';
import 'shooter_action_style.dart';
import 'shooter_shortcuts.dart';
import 'package:go_router/go_router.dart';
import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, RenderBox, ScrollCacheExtent;
import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyEvent, LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import '../../components/cs_progress_track.dart';
import '../../core/app_diagnostics.dart';
import '../../core/app_log.dart';
import '../../core/video_orientation.dart';
import '../review/media_readiness.dart';
import '../review/tier_selection.dart' show candidateExplicitShotPoints;
import '../export/export_screen.dart' show ExportScreen;
import '../../core/engine_session.dart';
import '../../theme/app_colors.dart';
import '../../theme/tokens.dart';
import '../../providers/session_provider.dart' show findRuntimeRoot;
import '../../providers/player_groups_provider.dart';
import '../../providers/project_state.dart';
import '../../providers/shooter_grouping.dart';

part 'shooter_workspace.dart';
part 'shooter_clip_preview.dart';
part 'shooter_hover_preview.dart';
part 'shooter_suggestions.dart';

GoRoute shooterWorkspaceRoute() => GoRoute(
  path: '/shooters',
  redirect: (_, state) => state.extra is _ShooterWorkspace ? null : '/review',
  builder: (_, state) => state.extra! as _ShooterWorkspace,
);

BheLocalizations shooterStrings(BuildContext context) =>
    Localizations.of<BheLocalizations>(context, BheLocalizations) ??
    lookupBheLocalizations(Localizations.localeOf(context));

Future<bool> _confirmShooterRerun(BuildContext context) async {
  final s = shooterStrings(context);
  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Row(
            children: [
              Expanded(child: Text(s.shooterRerunTitle)),
              IconButton(
                key: const Key('shooter-rerun-close'),
                tooltip: s.shooterClose,
                onPressed: () => Navigator.pop(dialogContext),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          content: Text(s.shooterRerunImpact),
          actions: [
            TextButton(
              key: const Key('shooter-rerun-cancel'),
              autofocus: true,
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(s.shooterCancel),
            ),
            FilledButton(
              key: const Key('shooter-rerun-confirm'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(s.redoAnalysis),
            ),
          ],
        ),
      ) ??
      false;
}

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
    required this.onPause,
    required this.onLoadCover,
  });
  final List<JsonMap> candidates;
  final Future<void> Function() onPause;
  final Future<String?> Function(String, int)? onLoadCover;
  @override
  ConsumerState<ShooterToolbar> createState() => _ShooterToolbarState();
}

class _ShooterToolbarState extends ConsumerState<ShooterToolbar> {
  bool? _showHelp;
  bool _includeSuspects = false;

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
    final (blocked, projectTaskRunning) = ref.watch(
      projectProvider.select(
        (p) => (
          p.exportRunning || p.analysisRunning || p.preparationActive,
          shooterProjectTaskRunning(p),
        ),
      ),
    );
    final checkpoint = m.job?['checkpoint'] as Map?;
    final failedSources = (checkpoint?['failed_sources'] as List?)?.length ?? 0;
    final dropped = (checkpoint?['dropped_count'] as num?)?.toInt() ?? 0;
    final count = widget.candidates.where(shooterEligible).length;
    final waiting = m.waitingForProject;
    final failed = m.job?['state'] == 'failed';
    final cancelled = m.job?['state'] == 'cancelled';
    final seen = ref.watch(_helpSeenProvider).asData?.value;
    final showHelp = _showHelp ?? (seen == false);
    final progress = (((m.job?['progress'] as num?) ?? 0) * 100).round().clamp(
      0,
      100,
    );
    final problem = waiting
        ? null
        : m.error?.toString() ??
              (failed ? (m.job?['error_message']?.toString()) : null);
    final stopped = failed || cancelled;
    final results = m.hasResults;
    final pending = results ? _pending(m, widget.candidates).length : 0;
    final canStart = m.editable && !blocked && count > 0;
    void start({String? scope}) {
      if (!mounted || !identical(ref.read(shooterGroupingProvider), m)) return;
      final project = ref.read(projectProvider);
      if (project.analysisRunning ||
          project.exportRunning ||
          project.preparationActive) {
        return;
      }
      unawaited(
        m.start(
          ref.read(projectProvider.notifier).flushReviewQueue,
          scope: scope ?? (_includeSuspects ? 'goals_and_suspect' : 'goals'),
        ),
      );
    }

    Future<void> retry() async {
      if (!results || await _confirmShooterRerun(context)) start();
    }

    void groups() => context.push(
      '/shooters',
      extra: _ShooterWorkspace(
        model: m,
        openPending: pending > 0,
        onPause: widget.onPause,
        onLoadCover: widget.onLoadCover,
        onRerun: blocked || count == 0 ? null : start,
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
      _ when waiting => (
        s.shooterWaitForGroups,
        Icons.schedule,
        c.textSecondary,
        null,
        null,
        null,
      ),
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
        canStart ? retry : null,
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
        s.shooterAutoGoals,
        'shooter-start',
        canStart ? start : null,
      ),
    };
    final canShowHelp =
        !waiting &&
        !m.needsReload &&
        !m.running &&
        !stopped &&
        m.data.isNotEmpty;
    final showProgress = m.running && !m.needsReload && !waiting;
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
    final note = waiting
        ? s.shooterWaitForRefresh
        : [
            if (projectTaskRunning && !showProgress) s.shooterBusy,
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
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: tone),
              const SizedBox(width: 7),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 13,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if ((actionKey != null && actionLabel != null) ||
                        (!waiting && !m.needsReload && !stopped))
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (actionKey != null && actionLabel != null)
                            TextButton(
                              key: Key(actionKey),
                              style: compactButton,
                              onPressed: action,
                              child: Text(actionLabel),
                            ),
                          if (!waiting && !m.needsReload && !stopped)
                            TextButton(
                              key: const Key('shooter-manual-entry'),
                              style: compactButton,
                              onPressed: m.manualEditable
                                  ? () => _rosterPicker(context, ref, m)
                                  : null,
                              child: Text(s.shooterManual),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              if (!waiting &&
                  !m.needsReload &&
                  (m.manualEditable || canShowHelp))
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
                      enabled: m.manualEditable,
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
          if (!waiting && results && !m.running && !stopped)
            Padding(
              padding: const EdgeInsets.only(left: 23, right: 8, top: 2),
              child: Text(s.shooterAutoSupplement, style: secondary),
            ),
          if (!waiting && !results && !m.running && !stopped) ...[
            Padding(
              padding: const EdgeInsets.only(left: 23, right: 8, top: 2),
              child: Text(s.shooterAutoGoalsHint, style: secondary),
            ),
            if (count > 0)
              Padding(
                padding: const EdgeInsets.only(left: 19, right: 8, top: 2),
                child: InkWell(
                  key: const Key('shooter-include-suspects'),
                  borderRadius: BorderRadius.circular(CsRadius.sm),
                  onTap: m.editable
                      ? () =>
                            setState(() => _includeSuspects = !_includeSuspects)
                      : null,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        visualDensity: const VisualDensity(
                          horizontal: -4,
                          vertical: -4,
                        ),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        value: _includeSuspects,
                        onChanged: m.editable
                            ? (value) => setState(
                                () => _includeSuspects = value == true,
                              )
                            : null,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          s.shooterAutoIncludeSuspect,
                          style: secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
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
          if (!waiting && m.orphans.isNotEmpty)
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

Future<JsonMap?> _newRosterDialog(
  BuildContext context,
  BheLocalizations strings, {
  required bool hasNamed,
  bool fromCurrentNamed = false,
}) => showDialog<JsonMap>(
  context: context,
  builder: (_) => _NewRosterDialog(
    strings: strings,
    hasNamed: hasNamed,
    fromCurrentNamed: fromCurrentNamed,
  ),
);

class _NewRosterDialog extends StatefulWidget {
  const _NewRosterDialog({
    required this.strings,
    required this.hasNamed,
    required this.fromCurrentNamed,
  });

  final BheLocalizations strings;
  final bool hasNamed;
  final bool fromCurrentNamed;

  @override
  State<_NewRosterDialog> createState() => _NewRosterDialogState();
}

class _NewRosterDialogState extends State<_NewRosterDialog> {
  final _controller = TextEditingController();
  late bool _saveNamed = widget.fromCurrentNamed;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    Map<String, Object?> result() => {
      'op': 'create_roster',
      'name': _controller.text,
      'from_current_named': _saveNamed,
    };
    return AlertDialog(
      title: Text(strings.shooterNewRoster),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('shooter-roster-name'),
            controller: _controller,
            autofocus: true,
            decoration: InputDecoration(
              labelText: strings.shooterNewRosterName,
            ),
            onSubmitted: (_) => Navigator.pop(context, result()),
          ),
          if (widget.hasNamed && !widget.fromCurrentNamed)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(strings.shooterSaveNamedAsRoster),
              value: _saveNamed,
              onChanged: (value) => setState(() => _saveNamed = value == true),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.shooterCancel),
        ),
        FilledButton(
          key: const Key('shooter-roster-create-confirm'),
          onPressed: () => Navigator.pop(context, result()),
          child: Text(strings.save),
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
  if (!context.mounted || !m.manualEditable) return;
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
            height: 430,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    s.shooterRosterHelp,
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ),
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
                          subtitle: Text(
                            shooterRows(r['members']).any(
                                  (person) =>
                                      (person['reference_count'] as int? ??
                                          (shooterRows(
                                                    person['references'],
                                                  ).isNotEmpty ||
                                                  person['reference_path'] !=
                                                      null
                                              ? 1
                                              : 0)) >
                                      0,
                                )
                                ? s.shooterRosterHasReferences
                                : s.shooterRosterNoReferences,
                          ),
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
                        if (r['id'] != null && r['id'] == m.data['roster_id'])
                          for (final person in shooterRows(r['members']))
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(shooterName(ctx, person)),
                                      ),
                                      Flexible(
                                        child: Text(
                                          (person['reference_count'] as int? ??
                                                      (person['reference_path'] ==
                                                              null
                                                          ? 0
                                                          : 1)) >
                                                  0
                                              ? s.shooterReferenceCount(
                                                  person['reference_count']
                                                          as int? ??
                                                      1,
                                                )
                                              : s.shooterNoReference,
                                          maxLines: 2,
                                          textAlign: TextAlign.end,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (shooterRows(
                                    person['references'],
                                  ).isNotEmpty)
                                    SizedBox(
                                      height: 108,
                                      child: ListView(
                                        scrollDirection: Axis.horizontal,
                                        children: [
                                          for (final photo in shooterRows(
                                            person['references'],
                                          ))
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                right: 10,
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.center,
                                                children: [
                                                  ShooterPhoto(
                                                    key: Key(
                                                      "shooter-roster-photo-${person['id']}${photo == shooterRows(person['references']).first ? '' : '-${photo['candidate_id']}'}",
                                                    ),
                                                    path: photo['path'],
                                                    label: shooterName(
                                                      ctx,
                                                      person,
                                                    ),
                                                    strings: s,
                                                    height: 96,
                                                  ),
                                                  const SizedBox(width: 2),
                                                  IconButton(
                                                    key: Key(
                                                      'shooter-delete-reference-${person['id']}-${photo['candidate_id']}',
                                                    ),
                                                    tooltip: s
                                                        .shooterDeleteReference,
                                                    icon: const Icon(
                                                      Icons.delete_outline,
                                                      size: 18,
                                                    ),
                                                    onPressed: () async {
                                                      await m.edit({
                                                        'op':
                                                            'delete_reference',
                                                        'shooter_id':
                                                            person['id'],
                                                        'project_id':
                                                            photo['project_id'],
                                                        'candidate_id':
                                                            photo['candidate_id'],
                                                      });
                                                      update(() {});
                                                    },
                                                  ),
                                                ],
                                              ),
                                            ),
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
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const Key('shooter-roster-create'),
                  onPressed: () async {
                    final create = await _newRosterDialog(
                      ctx,
                      s,
                      hasNamed: m.groups.any((g) => g['anonymous'] != true),
                    );
                    if (ctx.mounted && create != null) {
                      Navigator.pop(ctx, create);
                    }
                  },
                  child: Text(s.shooterNewRoster),
                ),
                if (m.groups.any((g) => g['anonymous'] != true))
                  TextButton(
                    key: const Key('shooter-roster-save-named'),
                    onPressed: () async {
                      final create = await _newRosterDialog(
                        ctx,
                        s,
                        hasNamed: true,
                        fromCurrentNamed: true,
                      );
                      if (ctx.mounted && create != null) {
                        Navigator.pop(ctx, create);
                      }
                    },
                    child: Text(s.shooterSaveNamedAsRoster),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
  if (edit != null) {
    await m.edit(edit, allowWhileRunning: true);
    if (m.error != null && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(s.shooterRosterCreateError)));
      return;
    }
    final selectedName = m.roster?['name']?.toString();
    if (context.mounted && selectedName != null) {
      // Say what the switch means right now, in one sentence.
      final message = m.hasResults
          ? s.shooterRosterSwitchedKeep(selectedName)
          : s.shooterRosterSwitchedManual(selectedName);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }
}

class ShooterInline extends ConsumerWidget {
  const ShooterInline({
    super.key,
    required this.candidateId,
    this.enabled = true,
    this.compact = false,
  });
  final String candidateId;
  final bool enabled;
  final bool compact;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(shooterGroupingProvider);
    // A selected roster is enough to mark clips by hand, even before any
    // automatic run; during a run the entry stays available so the reviewer
    // does not have to wait for inference to finish.
    if (m.root == null || (!m.hasResults && m.roster == null)) {
      return const SizedBox.shrink();
    }
    ref.watch(shooterBindingsProvider);
    final s = shooterStrings(context);
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    final a = m.assignments
        .where((e) => e['candidate_id'] == candidateId)
        .firstOrNull;
    final person =
        m.groups.where((g) => g['id'] == a?['shooter_id']).firstOrNull ??
        m.members.where((p) => p['id'] == a?['shooter_id']).firstOrNull;
    final recheck = a?['needs_recheck'] == true;
    final previousId = a?['previous_shooter_id'];
    final previousName = a?['previous_shooter_name'] as String?;
    Future<void> assign(String? id) => m.assignClip(candidateId, id);
    final canEdit = enabled && m.manualEditable;
    final displayName = person == null
        ? s.shooterPending
        : shooterName(context, person);

    if (compact) {
      final line = Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            s.shooterTitle,
            style: theme.textTheme.labelSmall?.copyWith(
              color: c.textTertiary,
              fontSize: 12,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: c.surface3,
              borderRadius: BorderRadius.circular(CsRadius.sm),
              border: Border.all(color: c.borderStrong),
            ),
            child: Text(
              recheck && previousName != null
                  ? s.shooterRecheck(previousName)
                  : displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: c.textPrimary,
                fontWeight: FontWeight.w500,
                fontSize: 12,
              ),
            ),
          ),
          if (recheck && previousId is String)
            TextButton(
              key: const Key('shooter-keep-previous'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 26),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: canEdit ? () => assign(previousId) : null,
              child: Text(
                s.shooterKeepPrevious,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          Builder(
            builder: (buttonContext) => TextButton(
              key: const Key('shooter-change'),
              style: TextButton.styleFrom(
                foregroundColor: c.textSecondary,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 26),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: !canEdit
                  ? null
                  : () => showShooterChangeDialog(
                      context,
                      m,
                      candidateId,
                      anchorContext: buttonContext,
                    ),
              child: Text(
                s.shooterChange,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
          if (recheck)
            TextButton(
              key: const Key('shooter-keep-pending'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 26),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: canEdit ? () => assign(null) : null,
              child: Text(
                s.shooterKeepPending,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          if (m.data['can_undo'] == true)
            IconButton(
              key: const Key('shooter-undo'),
              tooltip: s.shooterUndo,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
              visualDensity: VisualDensity.compact,
              onPressed: !canEdit
                  ? null
                  : () => m.edit({'op': 'undo'}, allowWhileRunning: true),
              icon: Icon(Icons.undo, size: 15, color: c.textSecondary),
            ),
        ],
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          line,
          ShooterReviewLikeHint(candidateId: candidateId),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          recheck && previousName != null
              ? s.shooterRecheck(previousName)
              : '${s.shooterTitle} · $displayName',
        ),
        if (recheck && previousId is String)
          TextButton(
            key: const Key('shooter-keep-previous'),
            onPressed: canEdit ? () => assign(previousId) : null,
            child: Text(s.shooterKeepPrevious),
          ),
        Builder(
          builder: (buttonContext) => TextButton(
            key: const Key('shooter-change'),
            onPressed: !canEdit
                ? null
                : () => showShooterChangeDialog(
                    context,
                    m,
                    candidateId,
                    anchorContext: buttonContext,
                  ),
            child: Text(s.shooterChange),
          ),
        ),
        if (recheck)
          TextButton(
            key: const Key('shooter-keep-pending'),
            onPressed: canEdit ? () => assign(null) : null,
            child: Text(s.shooterKeepPending),
          ),
        if (m.data['can_undo'] == true)
          IconButton(
            key: const Key('shooter-undo'),
            tooltip: s.shooterUndo,
            onPressed: !canEdit
                ? null
                : () => m.edit({'op': 'undo'}, allowWhileRunning: true),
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
    final ms = (row['event_time_ms'] as num?)?.toInt() ?? 0;
    final seconds = (ms ~/ 1000 % 60).toString().padLeft(2, '0');
    final millis = (ms % 1000).toString().padLeft(3, '0');
    return '${ms ~/ 60000}:$seconds.$millis';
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
      final time = _event(row);
      final video = project.videos
          .where((v) => v['id'] == row['video_id'])
          .firstOrNull;
      final source = video?['source_path'] as String?;
      return s.shooterOldClip(
        source == null
            ? time
            : '${source.split(RegExp(r"[/\\]")).last} · $time',
      );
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
]) => showDialog<String>(
  context: context,
  builder: (ctx) {
    final s = shooterStrings(ctx);
    return _ShooterNameEditor(
      initial: initial,
      onSubmit: (name) => Navigator.pop(ctx, name),
      builder: (field, submit) => AlertDialog(
        title: Text(title),
        content: field,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.shooterCancel),
          ),
          FilledButton(onPressed: submit, child: Text(s.shooterDone)),
        ],
      ),
    );
  },
);

class _ShooterNameEditor extends StatefulWidget {
  const _ShooterNameEditor({
    required this.initial,
    required this.onSubmit,
    required this.builder,
    this.enabled = true,
    this.dense = false,
    this.fieldKey,
  });

  final String initial;
  final bool enabled;
  final bool dense;
  final Key? fieldKey;
  final ValueChanged<String> onSubmit;
  final Widget Function(Widget field, VoidCallback? submit) builder;

  @override
  State<_ShooterNameEditor> createState() => _ShooterNameEditorState();
}

class _ShooterNameEditorState extends State<_ShooterNameEditor> {
  late final _controller = TextEditingController.fromValue(
    TextEditingValue(
      text: widget.initial,
      selection: TextSelection(
        baseOffset: 0,
        extentOffset: widget.initial.length,
      ),
    ),
  );

  bool get _composing =>
      !_controller.value.composing.isCollapsed &&
      _controller.value.isComposingRangeValid;

  bool get _canSubmit =>
      widget.enabled && !_composing && _controller.text.trim().isNotEmpty;

  void _submit() {
    if (_canSubmit) widget.onSubmit(_controller.text.trim());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => ValueListenableBuilder<TextEditingValue>(
    valueListenable: _controller,
    child: Focus(
      canRequestFocus: false,
      onKeyEvent: (_, _) => _composing
          ? KeyEventResult.skipRemainingHandlers
          : KeyEventResult.ignored,
      child: TextField(
        key: widget.fieldKey,
        controller: _controller,
        autofocus: true,
        enabled: widget.enabled,
        textInputAction: TextInputAction.done,
        // Flutter's default completion clears the marked range and unfocuses
        // before onSubmitted. The IME must finish the candidate first.
        onEditingComplete: _submit,
        decoration: InputDecoration(
          labelText: shooterStrings(context).shooterName,
          isDense: widget.dense,
        ),
      ),
    ),
    builder: (_, _, field) =>
        widget.builder(field!, _canSubmit ? _submit : null),
  );
}

Future<bool> showShooterChangeDialog(
  BuildContext context,
  ShooterGrouping m,
  String candidateId, {
  BuildContext? anchorContext,
}) => _assign(context, m, {
  'candidate_ids': [candidateId],
}, anchorContext: anchorContext);

Future<bool> _assign(
  BuildContext context,
  ShooterGrouping m,
  JsonMap source, {
  JsonMap? reference,
  VoidCallback? watchReference,
  String? referenceLabel,
  BuildContext? anchorContext,
}) async {
  final s = shooterStrings(context);
  final people = <String, JsonMap>{
    for (final g in m.groups) g['id'] as String: g,
    for (final p in m.members) p['id'] as String: p,
  }.values.where((p) => p['id'] != source['group_id']).toList();
  // Roster regulars keep their fixed key order (A, S, D ...); the rest follow.
  final slots =
      ProviderScope.containerOf(
        context,
      ).read(shooterBindingsProvider).asData?.value ??
      const <String, int?>{};
  people.sort((a, b) {
    final left = slots[a['id']], right = slots[b['id']];
    if (left != null || right != null) {
      if (left == null) return 1;
      if (right == null) return -1;
      return left.compareTo(right);
    }
    return (b['reference_path'] != null ? 1 : 0).compareTo(
      a['reference_path'] != null ? 1 : 0,
    );
  });
  var query = '';
  var keep = false;
  Rect? anchor;
  if (anchorContext != null) {
    final box = anchorContext.findRenderObject();
    if (box is RenderBox && box.hasSize) {
      anchor = box.localToGlobal(Offset.zero) & box.size;
    }
  }
  const popoverWidth = 300.0;
  final screen = MediaQuery.sizeOf(context);
  final desiredHeight = (screen.height - 16).clamp(320.0, 440.0).toDouble();
  var popoverHeight = desiredHeight;
  double popoverLeft = 8;
  double popoverTop = 8;
  if (anchor != null) {
    final belowTop = anchor.bottom + 6;
    final aboveBottom = anchor.top - 6;
    final spaceBelow = screen.height - 8 - belowTop;
    final spaceAbove = aboveBottom - 8;
    final preferBelow = spaceBelow >= spaceAbove;
    final space = preferBelow ? spaceBelow : spaceAbove;
    popoverHeight = space.clamp(math.min(240.0, space), desiredHeight);
    popoverTop = preferBelow ? belowTop : aboveBottom - popoverHeight;
    popoverTop = popoverTop.clamp(
      8.0,
      (screen.height - popoverHeight - 8).clamp(8.0, double.infinity),
    );
    popoverLeft = anchor.left.clamp(
      8.0,
      (screen.width - popoverWidth - 8).clamp(8.0, double.infinity),
    );
  }

  Widget panel(BuildContext ctx, StateSetter update, {required bool popover}) {
    final matches = people.where(
      (p) =>
          shooterName(context, p).toLowerCase().contains(query.toLowerCase()),
    );
    final eligible = keep
        ? matches.where(
            (p) => m.members.any((member) => member['id'] == p['id']),
          )
        : matches;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('shooter-search'),
          autofocus: true,
          decoration: InputDecoration(
            labelText: s.shooterSearch,
            prefixIcon: const Icon(Icons.search),
            isDense: popover,
          ),
          onChanged: (v) => update(() => query = v.trim()),
        ),
        if (m.members.isNotEmpty &&
            reference?['reference_rejected'] != true &&
            reference?['preview_path'] is String) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              ShooterPhoto(
                path: reference!['preview_path'],
                label: referenceLabel ?? s.shooterReviewRef,
                strings: s,
                width: popover ? 48 : 72,
                height: popover ? 64 : 96,
                onWatch: watchReference == null
                    ? null
                    : () {
                        Navigator.pop(ctx);
                        watchReference();
                      },
              ),
              Expanded(
                child: CheckboxListTile(
                  dense: popover,
                  contentPadding: popover ? EdgeInsets.zero : null,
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
            key: const Key('shooter-change-list'),
            children: [
              for (final p in eligible)
                Row(
                  children: [
                    if (p['reference_path'] is String)
                      ShooterPhoto(
                        key: Key("shooter-person-photo-${p['id']}"),
                        path: p['reference_path'],
                        label: shooterName(ctx, p),
                        strings: s,
                        width: popover ? 44 : 72,
                        height: popover ? 56 : 96,
                      ),
                    Expanded(
                      child: ListTile(
                        key: Key('shooter-person-${p['id']}'),
                        dense: popover,
                        visualDensity: popover ? VisualDensity.compact : null,
                        contentPadding: popover
                            ? const EdgeInsets.symmetric(horizontal: 4)
                            : null,
                        title: Text(
                          shooterName(ctx, p),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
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
              if (matches.isEmpty && query.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(s.shooterNoMatches),
                ),
              if (!keep)
                ListTile(
                  key: const Key('shooter-person-pending'),
                  dense: popover,
                  visualDensity: popover ? VisualDensity.compact : null,
                  contentPadding: popover
                      ? const EdgeInsets.symmetric(horizontal: 4)
                      : null,
                  title: Text(s.shooterPending),
                  trailing: const _ShooterKeycap.fixed('B'),
                  onTap: () => Navigator.pop(ctx, {'shooter_id': null}),
                ),
              if (!keep)
                ListTile(
                  dense: popover,
                  visualDensity: popover ? VisualDensity.compact : null,
                  contentPadding: popover
                      ? const EdgeInsets.symmetric(horizontal: 4)
                      : null,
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
    );
  }

  final edit = await showDialog<JsonMap>(
    context: context,
    barrierColor: anchor == null ? null : Colors.transparent,
    builder: (ctx) {
      if (anchor == null) {
        return AlertDialog(
          title: Text(s.shooterChange),
          content: SizedBox(
            width: 380,
            height: 400,
            child: StatefulBuilder(
              builder: (ctx, update) => panel(ctx, update, popover: false),
            ),
          ),
        );
      }
      final c = AppColors.of(ctx);
      return Stack(
        children: [
          Positioned(
            left: popoverLeft,
            top: popoverTop,
            child: Material(
              key: const Key('shooter-change-popover'),
              elevation: 8,
              color: c.surface,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: c.borderStrong),
              ),
              child: SizedBox(
                width: popoverWidth,
                height: popoverHeight,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: StatefulBuilder(
                    builder: (ctx, update) => panel(ctx, update, popover: true),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
  if (edit == null || !m.manualEditable) return false;
  if (source['candidate_ids'] case [
    final String id,
  ] when edit.length == 1 && edit.containsKey('shooter_id')) {
    await m.assignClip(id, edit['shooter_id'] as String?);
  } else {
    await m.edit({'op': 'assign', ...source, ...edit}, allowWhileRunning: true);
  }
  return m.error == null;
}

class _ShooterKeycap extends ConsumerWidget {
  const _ShooterKeycap({required String this.id}) : label = null;
  const _ShooterKeycap.fixed(this.label) : id = null;

  final String? id;
  final String? label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var text = label;
    if (text == null && id != null) {
      final slot = ref.watch(shooterBindingsProvider).asData?.value[id];
      if (slot != null) {
        text = shooterKeyLabel(
          slot,
          isMac: Theme.of(context).platform == TargetPlatform.macOS,
        );
      }
    }
    if (text == null || text.isEmpty) return const SizedBox.shrink();
    return Container(
      key: Key(id == null ? 'shooter-cap-pending' : 'shooter-cap-$id'),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text),
    );
  }
}
