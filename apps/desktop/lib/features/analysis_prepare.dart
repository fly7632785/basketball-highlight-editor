import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/material.dart';

import '../providers/project_state.dart';
import '../theme/tokens.dart';

BheLocalizations _strings(BuildContext context) =>
    Localizations.of<BheLocalizations>(context, BheLocalizations) ??
    lookupBheLocalizations(const Locale('zh'));

class AnalysisPrepareChoices extends StatelessWidget {
  const AnalysisPrepareChoices({
    required this.options,
    required this.onChanged,
    super.key,
  });

  final AnalysisPrepareOptions options;
  final ValueChanged<AnalysisPrepareOptions>? onChanged;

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

class AnalysisPrepareStatus extends StatelessWidget {
  const AnalysisPrepareStatus({
    required this.state,
    required this.notifier,
    super.key,
  });

  final ProjectState state;
  final ProjectNotifier notifier;

  @override
  Widget build(BuildContext context) {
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
    final recoverable = job['recoverable'] == true;
    final cancelling = job['stage'] == 'cancelling';
    final pausing = job['stage'] == 'pause_requested';
    final failed = job['state'] == 'failed';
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
    final actions = <Widget>[
      if (recoverable && !cancelling)
        TextButton(
          onPressed: state.busy
              ? null
              : () => notifier.updatePreparation('continue'),
          child: Text(strings.prepareContinue),
        ),
      if (!recoverable && job['stage'] == 'analysis' && total > 1)
        TextButton(
          onPressed: state.busy
              ? null
              : () => notifier.updatePreparation('pause'),
          child: Text(strings.preparePause),
        ),
      if (state.preparationActive && !cancelling)
        TextButton(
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
                spacing: Spacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(heading, style: Theme.of(context).textTheme.titleSmall),
                  ...actions,
                ],
              ),
              if (!failed) Text(strings.prepareAnalysisProgress(done, total)),
              if (phaseError != null)
                Text(_failure(strings, 'analysis', phaseError['error_code'])),
              if (state.preparationActive && !recoverable)
                LinearProgressIndicator(
                  value: (child?['progress'] as num?)?.toDouble(),
                ),
              for (final (phase, label) in [
                ('portrait_follow', strings.preparePortrait),
                ('shooter_grouping', strings.prepareShooter),
              ])
                if (stages[phase] case final Map stage)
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
                            progress?['processed'] as int? ?? 0,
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
                          strings.prepareEstimate(
                            ((clipTotal -
                                        (progress?['processed'] as int? ?? 0)) *
                                    (phase == 'portrait_follow' ? 16 : 7.5))
                                .round(),
                          ),
                        ),
                      if (stage case {
                        'state': 'queued',
                        'total': final int count,
                      })
                        Text(strings.prepareEstimate((count * 7.5).round())),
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
              if (state.preparationActive) Text(strings.prepareExportLocked),
            ],
          ),
        ),
      ),
    );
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
