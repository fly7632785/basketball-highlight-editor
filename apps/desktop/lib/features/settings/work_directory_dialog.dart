import 'dart:async';

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_log.dart';
import '../../core/project_session.dart';
import '../../core/work_directory.dart';
import '../../providers/export_output_picker.dart';
import '../../providers/project_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/tokens.dart';

Future<void> showWorkDirectoryDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => const _WorkDirectoryDialog(),
);

class _WorkDirectoryDialog extends ConsumerStatefulWidget {
  const _WorkDirectoryDialog();

  @override
  ConsumerState<_WorkDirectoryDialog> createState() =>
      _WorkDirectoryDialogState();
}

class _WorkDirectoryDialogState extends ConsumerState<_WorkDirectoryDialog> {
  late Future<({WorkDirectory? location, String? selected, String? issue})>
  _value = _load();
  bool _busy = false;
  String? _error;

  Future<({WorkDirectory? location, String? selected, String? issue})>
  _load() async {
    final directories = ref.read(workDirectoriesProvider);
    final selected = directories.hasOverride
        ? null
        : await directories.selected;
    try {
      return (
        location: await directories.resolve(),
        selected: selected,
        issue: null,
      );
    } on SessionStateException catch (error) {
      return (location: null, selected: selected, issue: error.message);
    }
  }

  Future<void> _change({required bool automatic}) async {
    final l10n = BheLocalizations.of(context);
    final directories = ref.read(workDirectoriesProvider);
    final picker = ref.read(exportOutputPickerProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    var picking = !automatic;
    try {
      if (automatic) {
        await directories.restoreAutomatic();
      } else {
        final path = await picker.directory(
          confirmLabel: l10n.workDirectoryChoose,
        );
        if (path == null || !mounted) return;
        picking = false;
        await directories.choose(path);
      }
      if (!mounted) return;
      setState(() {
        _value = _load();
      });
      unawaited(ref.read(projectProvider.notifier).loadRecentProjects());
    } catch (error) {
      appLog('warn', 'storage', '工作目录设置失败: $error');
      if (!mounted) return;
      setState(
        () => _error = picking
            ? l10n.workDirectoryPickerFailed
            : switch (error) {
                SessionStateException(:final message)
                    when message == workDirectoryInsideProject ||
                        message == workDirectoryUnavailable =>
                  l10n.text(message),
                _ => l10n.workDirectorySaveFailed,
              },
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return FutureBuilder(
      future: _value,
      builder: (context, snapshot) {
        final loading = snapshot.connectionState != ConnectionState.done;
        final location = snapshot.data?.location;
        final selected = snapshot.data?.selected;
        final overridden = ref.read(workDirectoriesProvider).hasOverride;
        final status =
            _error ??
            (snapshot.hasError
                ? l10n.workDirectorySaveFailed
                : snapshot.data?.issue == null
                ? null
                : l10n.text(snapshot.data!.issue!));
        return AlertDialog(
          scrollable: true,
          title: Text(l10n.workDirectory),
          content: SizedBox(
            width: 440,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (loading) const LinearProgressIndicator(),
                if (location case final active?) ...[
                  if (active.root case final root?)
                    _path(l10n.workDirectoryCurrent, root)
                  else ...[
                    _path(l10n.workDirectoryProjects, active.projects),
                    const SizedBox(height: Spacing.sm),
                    _path(l10n.workDirectoryTemp, active.temp),
                  ],
                ] else if (selected != null) ...[
                  _path(l10n.workDirectorySelected, selected),
                ],
                if (status != null) ...[
                  const SizedBox(height: Spacing.sm),
                  Text(status, style: TextStyle(color: colors.error)),
                ],
                const SizedBox(height: Spacing.md),
                Text(
                  overridden
                      ? l10n.workDirectoryLocked
                      : l10n.workDirectoryTiming,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: _busy || loading || overridden || selected == null
                  ? null
                  : () => _change(automatic: true),
              child: Text(l10n.workDirectoryAutomatic),
            ),
            FilledButton(
              onPressed: _busy || loading || overridden
                  ? null
                  : () => _change(automatic: false),
              child: Text(l10n.workDirectoryChoose),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.close),
            ),
          ],
        );
      },
    );
  }

  Widget _path(String label, String path) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelMedium),
      const SizedBox(height: Spacing.xs),
      SelectableText(path),
    ],
  );
}
