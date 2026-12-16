import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/material.dart';

import '../components/cs_progress_track.dart';
import '../providers/project_state.dart';
import '../theme/app_colors.dart';
import '../theme/tokens.dart';

BheLocalizations _strings(BuildContext context) =>
    Localizations.of<BheLocalizations>(context, BheLocalizations) ??
    lookupBheLocalizations(const Locale('zh'));

class AnalysisPrepareChoices extends StatelessWidget {
  const AnalysisPrepareChoices({
    required this.options,
    required this.onChanged,
    this.rosterNames = const [],
    this.rosterPhotoCount = 0,
    super.key,
  });

  final AnalysisPrepareOptions options;
  final ValueChanged<AnalysisPrepareOptions>? onChanged;
  final List<String> rosterNames;
  final int rosterPhotoCount;

  @override
  Widget build(BuildContext context) {
    final strings = _strings(context);
    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.prepareOptionsTitle,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          CheckboxListTile(
            key: const Key('prepare-portrait'),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(strings.preparePortrait),
            subtitle: Text(strings.preparePortraitDescription),
            value: options.portraitFollow,
            onChanged: onChanged == null
                ? null
                : (value) => onChanged!(
                    AnalysisPrepareOptions(
                      portraitFollow: value == true,
                      shooterGrouping: options.shooterGrouping,
                    ),
                  ),
          ),
          const Divider(height: 1),
          CheckboxListTile(
            key: const Key('prepare-shooter'),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(strings.prepareShooter),
            subtitle: Text(strings.prepareShooterDescription),
            value: options.shooterGrouping,
            onChanged: onChanged == null
                ? null
                : (value) => onChanged!(
                    AnalysisPrepareOptions(
                      portraitFollow: options.portraitFollow,
                      shooterGrouping: value == true,
                    ),
                  ),
          ),
          if (options.shooterGrouping)
            Container(
              key: const Key('prepare-roster-readiness'),
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest.withValues(alpha: .45),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (rosterNames.isNotEmpty)
                    Text(
                      strings.shooterPrepareRosterMembers(
                        rosterNames.join(' · '),
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    rosterPhotoCount > 0
                        ? strings.shooterPrepareRosterReady(rosterPhotoCount)
                        : strings.shooterPrepareRosterEmpty,
                  ),
                ],
              ),
            ),
          if (options.enabled)
            Text(
              strings.prepareExportLocked,
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

class AnalysisPrepareStatus extends StatefulWidget {
  const AnalysisPrepareStatus({
    required this.state,
    required this.notifier,
    this.compactReview = false,
    super.key,
  });

  final ProjectState state;
  final ProjectNotifier notifier;
  final bool compactReview;

  @override
  State<AnalysisPrepareStatus> createState() => _AnalysisPrepareStatusState();
}

class _AnalysisPrepareStatusState extends State<AnalysisPrepareStatus> {
  bool _detailsExpanded = false;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final notifier = widget.notifier;
    final compact = widget.compactReview;
    final job = state.analysisPrepare;
    if (job == null || (!state.preparationActive && job['state'] != 'failed')) {
      return const SizedBox.shrink();
    }
    final strings = _strings(context);
    final checkpoint = job['checkpoint'] as Map? ?? const {};
    final stages = checkpoint['stages'] as Map? ?? const {};
    final done = checkpoint['video_index'] as int? ?? 0;
    final total = (checkpoint['video_ids'] as List?)?.length ?? 0;
    final child = job['child'] as Map?;
    final progress = child?['checkpoint'] as Map?;
    final clipTotal = progress?['total'] as int?;
    final processed = progress?['processed'] as int? ?? 0;
    final recoverable = job['recoverable'] == true;
    final cancelling = job['stage'] == 'cancelling';
    final pausing = job['stage'] == 'pause_requested';
    final failed = job['state'] == 'failed';
    final compactRunning =
        compact && !failed && !recoverable && !pausing && !cancelling;
    final currentPhase = compactRunning ? job['stage'] : null;
    final currentLabel = switch (currentPhase) {
      'analysis' => strings.prepareAnalysisProgress(done, total),
      'portrait_follow' => strings.preparePortrait,
      'shooter_grouping' => strings.prepareShooter,
      _ => null,
    };
    final childMatches = currentLabel != null && child?['type'] == currentPhase;
    final childProgress = (child?['progress'] as num?)?.toDouble();
    final remaining =
        childMatches && currentPhase != 'analysis' && clipTotal != null
        ? _clipEstimate(currentPhase, processed, clipTotal)
        : childMatches && currentPhase == 'analysis' && childProgress != null
        ? estimateAnalysisRemaining(
            child?['started_at']?.toString(),
            childProgress,
          )?.inSeconds
        : null;
    final heading = failed
        ? strings.prepareFailureTitle
        : cancelling
        ? strings.prepareCancelling
        : pausing
        ? strings.preparePausing
        : recoverable
        ? strings.preparePaused
        : strings.prepareBackground;
    final phaseError = checkpoint['analysis_error'] as Map?;
    final phaseLabels = [
      ('portrait_follow', strings.preparePortrait),
      ('shooter_grouping', strings.prepareShooter),
    ];
    final showAnalysisDetails = currentPhase != 'analysis' && total > 0;
    final canExpand =
        compact &&
        (showAnalysisDetails ||
            phaseLabels.any(
              (phase) =>
                  phase.$1 != currentPhase &&
                  stages[phase.$1] is Map &&
                  (stages[phase.$1] as Map)['state'] != 'failed',
            ));
    final expanded = canExpand && _detailsExpanded;
    final compactButton = compact
        ? TextButton.styleFrom(
            minimumSize: const Size(0, 28),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          )
        : null;
    final secondary = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: AppColors.of(context).textSecondary);
    final reviewAvailable =
        compact &&
        state.candidates.isNotEmpty &&
        !state.busy &&
        !state.hydrating;
    final actions = <Widget>[
      if (canExpand)
        TextButton(
          key: const Key('preparation-details'),
          style: compactButton,
          onPressed: () => setState(() => _detailsExpanded = !_detailsExpanded),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(strings.prepareDetails)),
              Icon(expanded ? Icons.expand_less : Icons.expand_more, size: 16),
            ],
          ),
        ),
      if (recoverable && !cancelling)
        TextButton(
          style: compactButton,
          onPressed: state.busy
              ? null
              : () => notifier.updatePreparation('continue'),
          child: Text(strings.prepareContinue),
        ),
      if (!recoverable && job['stage'] == 'analysis' && total > 1)
        TextButton(
          style: compactButton,
          onPressed: state.busy
              ? null
              : () => notifier.updatePreparation('pause'),
          child: Text(strings.preparePause),
        ),
      if (state.preparationActive && !cancelling)
        TextButton(
          style: compactButton,
          onPressed: state.busy
              ? null
              : () => notifier.updatePreparation('cancel'),
          child: Text(strings.prepareCancel),
        ),
    ];
    return Card(
      key: const Key('analysis-prepare-status'),
      margin: const EdgeInsets.only(bottom: Spacing.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.md,
          vertical: Spacing.sm,
        ),
        child: Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: compact ? 12 : Spacing.sm,
                runSpacing: compact ? Spacing.xs : 0,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    currentLabel ?? heading,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  if (currentLabel != null && currentPhase != 'analysis')
                    Text(
                      childMatches && clipTotal != null
                          ? strings.prepareClipProgress(processed, clipTotal)
                          : strings.prepareWorking,
                      style: secondary,
                    ),
                  if (remaining != null)
                    Text(
                      _compactEstimate(strings, remaining),
                      style: secondary,
                    ),
                  if (compactRunning)
                    SizedBox(
                      width: 112,
                      child: CsProgressTrack(
                        value: childMatches ? childProgress : null,
                      ),
                    ),
                  ...actions,
                ],
              ),
              if (compact && state.preparationActive)
                Wrap(
                  spacing: Spacing.sm,
                  children: [
                    if (reviewAvailable)
                      Text(
                        strings.prepareKeepReviewing,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    Text(
                      reviewAvailable
                          ? '· ${strings.prepareExportLocked}'
                          : strings.prepareExportLocked,
                      style: secondary,
                    ),
                  ],
                ),
              if (expanded) const Divider(height: 16),
              if ((!compact && !failed) || (expanded && showAnalysisDetails))
                Text(strings.prepareAnalysisProgress(done, total)),
              if (phaseError != null)
                Text(_failure(strings, 'analysis', phaseError['error_code'])),
              if (!compact && state.preparationActive && !recoverable)
                LinearProgressIndicator(value: childProgress),
              for (final (phase, label) in phaseLabels)
                if (stages[phase] case final Map stage)
                  if (!compact ||
                      stage['state'] == 'failed' ||
                      (expanded && phase != currentPhase))
                    Wrap(
                      spacing: Spacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(label),
                        Text(switch (stage['state']) {
                          'running'
                              when child?['type'] == phase &&
                                  progress?['total'] is int =>
                            strings.prepareClipProgress(
                              processed,
                              progress!['total'] as int,
                            ),
                          'running' => strings.prepareWorking,
                          'completed' => strings.prepareCompleted,
                          'skipped' => strings.prepareSkipped,
                          'cancelled' => strings.prepareCancelled,
                          'failed' => strings.prepareFailed,
                          _ => strings.prepareQueued,
                        }),
                        if (stage['state'] == 'running' &&
                            child?['type'] == phase &&
                            clipTotal != null)
                          Text(
                            compact
                                ? _compactEstimate(
                                    strings,
                                    _clipEstimate(phase, processed, clipTotal),
                                  )
                                : strings.prepareEstimate(
                                    _clipEstimate(phase, processed, clipTotal),
                                  ),
                          ),
                        if (stage case {
                          'state': 'queued',
                          'total': final int count,
                        })
                          Text(
                            compact
                                ? _compactEstimate(
                                    strings,
                                    _clipEstimate(phase, 0, count),
                                  )
                                : strings.prepareEstimate(
                                    (count * 7.5).round(),
                                  ),
                          ),
                        if (stage['state'] == 'failed') ...[
                          Text(_failure(strings, phase, stage['error_code'])),
                          if (failed)
                            TextButton(
                              onPressed: state.busy
                                  ? null
                                  : () => notifier.updatePreparation(
                                      'retry',
                                      stage: phase,
                                    ),
                              child: Text(strings.prepareRetry),
                            ),
                        ],
                      ],
                    ),
              if (!compact && state.preparationActive)
                Text(strings.prepareExportLocked),
            ],
          ),
        ),
      ),
    );
  }

  int _clipEstimate(Object? phase, int processed, int total) =>
      ((total - processed).clamp(0, total) *
              (phase == 'portrait_follow' ? 16 : 7.5))
          .round();

  String _compactEstimate(BheLocalizations strings, int seconds) {
    if (seconds < 60) return strings.prepareEstimateSecondsShort(seconds);
    final minutes = (seconds / 60).round();
    return minutes < 60
        ? strings.prepareEstimateMinutes(minutes)
        : strings.prepareEstimateHours(minutes ~/ 60, minutes % 60);
  }

  String _failure(BheLocalizations strings, String phase, Object? code) =>
      switch (code) {
        'VIDEO_NOT_FOUND' ||
        'VIDEO_SOURCE_CHANGED' ||
        'SHOOTER_ALL_SOURCES_FAILED' => strings.prepareSourceFailed,
        'DISK_FULL' => strings.prepareDiskFailed,
        'ROI_INVALID' => strings.prepareRoiFailed,
        _ => switch (phase) {
          'portrait_follow' => strings.prepareRenderFailed,
          'shooter_grouping' => strings.prepareGroupingFailed,
          _ => strings.prepareAnalysisFailed,
        },
      };
}

Duration? estimateAnalysisRemaining(String? startedAt, double progress) {
  if (startedAt == null ||
      !progress.isFinite ||
      progress < 0.03 ||
      progress >= 1) {
    return null;
  }
  final started = DateTime.tryParse(startedAt);
  if (started == null) return null;
  final elapsed = DateTime.now().toUtc().difference(started.toUtc());
  if (elapsed.inSeconds < 10) return null;
  return Duration(
    milliseconds: (elapsed.inMilliseconds * (1 - progress) / progress).round(),
  );
}
