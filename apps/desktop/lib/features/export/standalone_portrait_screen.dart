import 'dart:async';
import 'dart:io';

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../components/cs_button.dart';
import '../../components/cs_card.dart';
import '../../components/cs_progress_track.dart';
import '../../core/app_diagnostics.dart';
import '../../core/app_log.dart';
import '../../core/engine_client.dart';
import '../../core/engine_session.dart';
import '../../core/native_file_dialog.dart';
import '../../core/work_directory.dart';
import '../../core/video_orientation.dart';
import '../../providers/export_output_picker.dart';
import '../../providers/session_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/tokens.dart';
import '../review/media_readiness.dart';
import 'open_export_directory.dart';

final portraitEngineProvider = Provider<Future<EngineTransport> Function()>(
  (ref) => () async {
    await ref.read(engineBootstrapProvider.notifier).ensure();
    return ref.read(engineClientProvider);
  },
);

class StandalonePortraitScreen extends ConsumerStatefulWidget {
  const StandalonePortraitScreen({super.key});

  @override
  ConsumerState<StandalonePortraitScreen> createState() =>
      _StandalonePortraitScreenState();
}

class _StandalonePortraitScreenState
    extends ConsumerState<StandalonePortraitScreen> {
  static const _playerLabel = 'standalone portrait';
  EngineTransport? _engine;
  JsonMap _job = {};
  String? _source;
  String? _errorCode;
  bool _choosing = false;
  bool _running = false;
  bool _cancelling = false;
  bool _previewFailed = false;
  Player? _player;
  VideoController? _video;

  String? get _jobId => _job['id'] as String?;
  String? get _preview => _job['preview_path'] as String?;
  bool get _busy => _choosing || _running;
  JsonMap get _jobArgs => {'job_id': _jobId};

  Future<void> _release(
    EngineTransport? engine,
    String? id,
    Player? player,
  ) async {
    try {
      if (player != null) await disposeLoggedPlayer(player, _playerLabel);
    } finally {
      if (engine != null && id != null) {
        try {
          await engine.request('close_portrait', {'job_id': id});
        } catch (error) {
          appLog('warn', 'portrait', 'close failed: $error');
        }
      }
    }
  }

  @override
  void dispose() {
    unawaited(_release(_engine, _jobId, _player));
    super.dispose();
  }

  Future<void> _chooseSource() async {
    final l10n = BheLocalizations.of(context);
    setState(() => _choosing = true);
    try {
      await prepareFileDialog();
      final file = await openFile(
        acceptedTypeGroups: [
          XTypeGroup(
            label: l10n.portraitVideoType,
            extensions: const ['mp4', 'mov', 'm4v', 'avi', 'mkv'],
            uniformTypeIdentifiers: const ['public.movie', 'public.mpeg-4'],
          ),
        ],
      );
      if (file == null || !mounted) return;
      final previousId = _jobId;
      final previousPlayer = _player;
      setState(() {
        _job = {};
        _video = null;
        _player = null;
        _source = file.path;
        _previewFailed = false;
      });
      await _release(_engine, previousId, previousPlayer);
      if (!mounted) return;
      await _run('start_portrait', {'video_path': file.path});
    } catch (error) {
      _showError(error, 'VIDEO_OPEN_FAILED');
    } finally {
      if (mounted) setState(() => _choosing = false);
    }
  }

  Future<void> _save() async {
    final picker = ref.read(exportOutputPickerProvider);
    final l10n = BheLocalizations.of(context);
    setState(() => _choosing = true);
    try {
      final directory = await picker.directory(
        confirmLabel: l10n.portraitExport,
      );
      if (directory == null || !mounted) return;
      await _run('save_portrait', {..._jobArgs, 'output_directory': directory});
    } catch (error) {
      _showError(error, 'PORTRAIT_SAVE_FAILED');
    } finally {
      if (mounted) setState(() => _choosing = false);
    }
  }

  Future<void> _run(String command, JsonMap args) async {
    final preparing = command == 'start_portrait';
    setState(() {
      _running = true;
      _errorCode = null;
    });
    try {
      final tempDir = preparing
          ? await ref.read(workDirectoriesProvider).exportTemp()
          : null;
      if (!mounted) return;
      final engine = await ref.read(portraitEngineProvider)();
      if (!mounted) return;
      _engine = engine;
      var job = await engine.request(command, {
        ...args,
        'temp_dir': ?tempDir,
      });
      if (!mounted) {
        if (preparing) await _release(engine, job['id'] as String?, null);
        return;
      }
      setState(() => _job = job);
      while (job['state'] == 'running') {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (!mounted) return;
        job = await engine.request('portrait_status', _jobArgs);
        if (!mounted) return;
        setState(() => _job = job);
      }
      if (preparing && _preview != null) await _openPreview(_preview!);
    } catch (error) {
      _showError(
        error,
        preparing ? 'PORTRAIT_PREPARE_FAILED' : 'PORTRAIT_SAVE_FAILED',
      );
    } finally {
      if (mounted) {
        setState(() {
          _running = false;
          _cancelling = false;
        });
      }
    }
  }

  Future<void> _cancel() async {
    final engine = _engine;
    if (_jobId == null || engine == null || _cancelling) return;
    setState(() => _cancelling = true);
    try {
      await engine.request('cancel_portrait', _jobArgs);
    } catch (error) {
      _showError(
        error,
        _preview == null ? 'PORTRAIT_PREPARE_FAILED' : 'PORTRAIT_SAVE_FAILED',
      );
      if (mounted) setState(() => _cancelling = false);
    }
  }

  Future<void> _openPreview(String path) async {
    try {
      final player = _player = createLoggedPlayer(_playerLabel);
      final video = VideoController(
        player,
        configuration: VideoControllerConfiguration(
          enableHardwareAcceleration: !useSoftwareVideo(),
        ),
      );
      await openLoggedMedia(player, _playerLabel, path);
      await waitForPlayableDuration(
        current: player.state.duration,
        updates: player.stream.duration,
      );
      if (mounted) setState(() => _video = video);
    } catch (error) {
      appLog('warn', 'portrait', 'preview failed: $error');
      if (mounted) setState(() => _previewFailed = true);
    }
  }

  void _showError(Object error, String fallback) {
    appLog('warn', 'portrait', '$error');
    if (mounted) {
      setState(
        () => _errorCode = switch (error) {
          EngineException(:final code)
              when code.startsWith('VIDEO_') || code == 'WORK_DIRECTORY_UNAVAILABLE' => code,
          _ when error.toString() == workDirectoryUnavailable => 'WORK_DIRECTORY_UNAVAILABLE',
          _ when error.toString() == workDirectoryInsideProject => 'WORK_DIRECTORY_INSIDE_PROJECT',
          _ => fallback,
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final code = _errorCode ?? _job['error_code'];
    final error = switch (code) {
      null => null,
      'PORTRAIT_LANDSCAPE_REQUIRED' => l10n.portraitLandscapeRequired,
      'PORTRAIT_SAVE_FAILED' => l10n.portraitSaveFailed,
      'WORK_DIRECTORY_UNAVAILABLE' => l10n.workDirectoryUnavailable,
      'WORK_DIRECTORY_INSIDE_PROJECT' => l10n.workDirectoryInsideProject,
      String code when code.startsWith('VIDEO_') => l10n.portraitReadFailed,
      _ => l10n.portraitPrepareFailed,
    };
    final stage = switch (_job['stage']) {
      'portrait_tracking' => l10n.portraitTracking,
      'encoding' => l10n.portraitEncoding,
      'saving' => l10n.portraitSaving,
      _ => l10n.portraitInspecting,
    };
    final progress = (_job['progress'] as num?)?.toDouble();
    final tracking = _job['stage'] == 'portrait_tracking' && !_cancelling;
    final state = _job['state'];
    final source = _source;
    final video = _video;
    final outputPath = _job['output_path'] as String?;

    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(Spacing.xl),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CsButton(
                      label: Text(l10n.returnAction),
                      icon: LucideIcons.arrowLeft,
                      variant: CsButtonVariant.ghost,
                      onPressed: _busy
                          ? null
                          : () {
                              if (context.canPop()) {
                                context.pop();
                              } else {
                                context.go('/home');
                              }
                            },
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  Text(
                    l10n.portraitStandaloneTitle,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: Spacing.xs),
                  Text(
                    l10n.portraitStandaloneDescription,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: Spacing.lg),
                  CsCard(
                    child: Wrap(
                      spacing: Spacing.md,
                      runSpacing: Spacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        CsButton(
                          label: Text(
                            source == null
                                ? l10n.portraitChooseSource
                                : l10n.portraitChangeSource,
                          ),
                          icon: LucideIcons.film,
                          variant: _preview == null
                              ? CsButtonVariant.primary
                              : CsButtonVariant.secondary,
                          onPressed: _busy ? null : _chooseSource,
                        ),
                        if (source != null)
                          SelectableText(File(source).uri.pathSegments.last),
                      ],
                    ),
                  ),
                  if (_running) ...[
                    const SizedBox(height: Spacing.md),
                    CsCard(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _cancelling ? l10n.portraitCancelling : stage,
                                ),
                              ),
                              CsButton(
                                label: Text(l10n.cancel),
                                icon: LucideIcons.circleStop,
                                variant: CsButtonVariant.secondary,
                                size: CsButtonSize.sm,
                                onPressed: state == 'running' && !_cancelling
                                    ? _cancel
                                    : null,
                              ),
                            ],
                          ),
                          const SizedBox(height: Spacing.sm),
                          CsProgressTrack(
                            value: progress,
                            indeterminate: !tracking,
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (error != null || state == 'cancelled') ...[
                    const SizedBox(height: Spacing.md),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        error ??
                            (_preview == null
                                ? l10n.portraitCancelled
                                : l10n.portraitSaveCancelled),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: error == null
                              ? colors.textSecondary
                              : colors.error,
                        ),
                      ),
                    ),
                  ],
                  if (_preview != null) ...[
                    const SizedBox(height: Spacing.md),
                    CsCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.portraitPreview,
                            style: theme.textTheme.titleMedium,
                          ),
                          if (_job['no_tracking'] == true)
                            Padding(
                              padding: const EdgeInsets.only(top: Spacing.xs),
                              child: Text(
                                l10n.portraitNoTracking,
                                style: TextStyle(color: colors.warning),
                              ),
                            ),
                          if (_previewFailed)
                            Text(
                              l10n.portraitPreviewFailed,
                              style: TextStyle(color: colors.error),
                            ),
                          if (video != null) ...[
                            const SizedBox(height: Spacing.sm),
                            Center(
                              child: SizedBox(
                                height: 360,
                                width: 360 * 9 / 16,
                                child: Video(
                                  controller: video,
                                  controls: NoVideoControls,
                                ),
                              ),
                            ),
                            _PlaybackControls(player: video.player),
                          ],
                          const SizedBox(height: Spacing.sm),
                          Align(
                            alignment: Alignment.centerRight,
                            child: CsButton(
                              label: Text(l10n.portraitExport),
                              icon: LucideIcons.download,
                              onPressed: _busy ? null : _save,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (outputPath != null) ...[
                    const SizedBox(height: Spacing.md),
                    CsCard(
                      child: Wrap(
                        spacing: Spacing.md,
                        runSpacing: Spacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.portraitExported,
                                style: theme.textTheme.titleSmall,
                              ),
                              SelectableText(outputPath),
                            ],
                          ),
                          CsButton(
                            label: Text(l10n.openFolder),
                            icon: LucideIcons.folderOpen,
                            size: CsButtonSize.sm,
                            variant: CsButtonVariant.secondary,
                            onPressed: () => openExportDirectory(
                              context,
                              File(outputPath).parent.path,
                              targetPath: outputPath,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaybackControls extends StatelessWidget {
  const _PlaybackControls({required this.player});

  final Player player;

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final duration = player.state.duration.inMilliseconds.toDouble();
    return Row(
      children: [
        StreamBuilder<bool>(
          stream: player.stream.playing,
          initialData: player.state.playing,
          builder: (context, snapshot) {
            final playing = snapshot.data == true;
            return CsButton(
              label: Text(playing ? l10n.portraitPause : l10n.portraitPlay),
              icon: playing ? LucideIcons.pause : LucideIcons.play,
              variant: CsButtonVariant.ghost,
              size: CsButtonSize.sm,
              onPressed: () => unawaited(player.playOrPause()),
            );
          },
        ),
        Expanded(
          child: StreamBuilder<Duration>(
            stream: player.stream.position,
            initialData: player.state.position,
            builder: (context, snapshot) => Slider(
              value: (snapshot.data?.inMilliseconds ?? 0)
                  .clamp(0, duration)
                  .toDouble(),
              max: duration,
              onChanged: (value) =>
                  unawaited(player.seek(Duration(milliseconds: value.round()))),
            ),
          ),
        ),
      ],
    );
  }
}
