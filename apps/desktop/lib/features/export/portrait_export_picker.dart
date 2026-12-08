import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../components/cs_action_ink.dart';
import '../../components/cs_button.dart';
import '../../components/cs_card.dart';
import '../../core/app_diagnostics.dart';
import '../../core/app_log.dart';
import '../../core/engine_session.dart';
import '../../core/video_orientation.dart';
import '../../providers/project_state.dart';
import '../../providers/session_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/tokens.dart';
import '../review/candidate_cover.dart';
import '../review/media_readiness.dart';
import '../review/review_video_viewport.dart';
import 'portrait_playback_controls.dart';

final exportPreviewRequestProvider =
    Provider<Future<JsonMap> Function(JsonMap, Future<void>)>((ref) {
      final client = ref.read(engineClientProvider);
      return (payload, cancelled) =>
          client.requestCancellable('preview_export_clip', payload, cancelled);
    });

final _previewQueueProvider = Provider((ref) => _PreviewQueue());

class _PreviewQueue {
  Future<void> _renders = Future.value();
  Future<void> _covers = Future.value();
  Future<void> _activeCover = Future.value();

  Future<T> render<T>(Future<T> Function() load) {
    final result = Future.wait([_renders, _activeCover]).then((_) => load());
    _renders = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<String?> cover(Future<String?> Function() load) {
    final result = _covers.then((_) async {
      // Let a new render pass every cover that has yet to start.
      var renders = _renders;
      await renders;
      while (!identical(renders, _renders)) {
        renders = _renders;
        await renders;
      }
      final active = load();
      _activeCover = active.then<void>((_) {}, onError: (Object _) {});
      return active;
    });
    _covers = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}

String _clipTime(int ms) {
  final duration = Duration(milliseconds: ms);
  final minutes = duration.inMinutes.toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  final tenths = duration.inMilliseconds.remainder(1000) ~/ 100;
  return '$minutes:$seconds.$tenths';
}

int _clipStart(JsonMap clip) =>
    ((clip['review_start_ms'] ?? clip['default_start_ms']) as num?)?.toInt() ??
    0;

int _clipEnd(JsonMap clip) =>
    ((clip['review_end_ms'] ?? clip['default_end_ms']) as num?)?.toInt() ?? 0;

class PortraitExportPicker extends ConsumerStatefulWidget {
  const PortraitExportPicker({
    super.key,
    required this.clips,
    required this.state,
    required this.options,
    required this.excluded,
    required this.onExcludedChanged,
    required this.onDone,
  });

  final List<JsonMap> clips;
  final ProjectState state;
  final JsonMap options;
  final Set<String> excluded;
  final ValueChanged<Set<String>> onExcludedChanged;
  final VoidCallback onDone;

  @override
  ConsumerState<PortraitExportPicker> createState() =>
      _PortraitExportPickerState();
}

class _PortraitExportPickerState extends ConsumerState<PortraitExportPicker> {
  static const _rowHeight = 68.0;
  final _scroll = ScrollController();
  final _coverCache = <(String, int), Future<String?>>{};
  final _undo = <String>[];
  String? _selected;

  List<String> get _ids =>
      widget.clips.map((clip) => clip['id'] as String).toList();

  @override
  void initState() {
    super.initState();
    _selected = _ids.where((id) => !widget.excluded.contains(id)).firstOrNull;
    _revealSelected();
  }

  @override
  void didUpdateWidget(covariant PortraitExportPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selected == null ||
        !_ids.contains(_selected) ||
        widget.excluded.contains(_selected)) {
      _selected = _ids.where((id) => !widget.excluded.contains(id)).firstOrNull;
      _revealSelected();
    }
  }

  void _revealSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients || _selected == null) return;
      final offset = _ids.indexOf(_selected!) * _rowHeight;
      final view = _scroll.position.viewportDimension;
      if (offset >= _scroll.offset &&
          offset + _rowHeight <= _scroll.offset + view) {
        return;
      }
      final next = offset < _scroll.offset
          ? offset
          : offset + _rowHeight - view;
      _scroll.animateTo(
        next.clamp(0.0, _scroll.position.maxScrollExtent),
        duration: DurationD.fast,
        curve: Curves.easeOut,
      );
    });
  }

  void _setIncluded(String id, bool included) {
    if (included == !widget.excluded.contains(id)) return;
    final next = {...widget.excluded};
    final previous = _selected;
    setState(() {
      if (included) {
        next.remove(id);
        _undo.remove(id);
        _selected ??= id;
      } else {
        next.add(id);
        _undo.add(id);
        if (id == _selected) {
          final ids = _ids;
          final index = ids.indexOf(id);
          _selected = [
            ...ids.skip(index + 1),
            ...ids.take(index),
          ].where((item) => !next.contains(item)).firstOrNull;
        }
      }
    });
    widget.onExcludedChanged(next);
    if (previous != _selected) _revealSelected();
  }

  Future<String?> _cover(JsonMap clip) {
    final id = clip['id'] as String;
    final time = (clip['event_time_ms'] as num?)?.toInt() ?? _clipStart(clip);
    return _coverCache.putIfAbsent((id, time), () {
      final cachedPath = clip['preview_path'] as String?;
      if (cachedPath != null) return Future.value(cachedPath);
      final notifier = ref.read(projectProvider.notifier);
      return ref.read(_previewQueueProvider).cover(() async {
        if (!mounted) return null;
        return notifier.loadCandidatePreview(id, time);
      });
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final colors = AppColors.of(context);
    final theme = Theme.of(context).textTheme;
    final selected = widget.clips
        .where((clip) => clip['id'] == _selected)
        .firstOrNull;
    final included = widget.clips
        .where((clip) => !widget.excluded.contains(clip['id']))
        .length;
    final list = CsCard(
      padding: const EdgeInsets.all(Spacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.sm,
              Spacing.sm,
              Spacing.sm,
              Spacing.xs,
            ),
            child: Text(
              l10n.exportPreviewIncluded(included, widget.clips.length),
              style: theme.titleSmall,
            ),
          ),
          Expanded(
            child: Scrollbar(
              controller: _scroll,
              thumbVisibility: true,
              child: ListView.builder(
                key: const Key('export-preview-list'),
                controller: _scroll,
                itemCount: widget.clips.length,
                itemExtent: _rowHeight,
                padding: const EdgeInsets.only(right: Spacing.sm),
                itemBuilder: (context, index) {
                  final clip = widget.clips[index];
                  final id = clip['id'] as String;
                  final isIncluded = !widget.excluded.contains(id);
                  final active = id == _selected;
                  final segment = widget.state.segmentOf(
                    clip['video_id'] as String?,
                  );
                  final window =
                      '${_clipTime(_clipStart(clip))} – ${_clipTime(_clipEnd(clip))}';
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Material(
                      color: active
                          ? Color.alphaBlend(
                              colors.orange.withValues(alpha: .13),
                              colors.surface,
                            )
                          : colors.surface,
                      shape: RoundedRectangleBorder(
                        side: BorderSide(
                          color: active ? colors.orange : colors.border,
                        ),
                        borderRadius: BorderRadius.circular(CsRadius.md),
                      ),
                      child: Row(
                        children: [
                          Checkbox(
                            key: ValueKey('export-preview-check-$id'),
                            semanticLabel: window,
                            value: isIncluded,
                            onChanged: (value) =>
                                _setIncluded(id, value == true),
                          ),
                          Expanded(
                            child: CsActionInk(
                              key: ValueKey('export-preview-row-$id'),
                              onTap: isIncluded
                                  ? () => setState(() => _selected = id)
                                  : null,
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  right: Spacing.xs,
                                ),
                                child: Row(
                                  children: [
                                    CandidateCover(
                                      width: 60,
                                      height: 40,
                                      future: _cover(clip),
                                      excluded: !isIncluded,
                                      durationLabel:
                                          '${((_clipEnd(clip) - _clipStart(clip)) / 1000).toStringAsFixed(1)}s',
                                    ),
                                    const SizedBox(width: Spacing.sm),
                                    Expanded(
                                      child: Text(
                                        segment == null
                                            ? window
                                            : '${l10n.exportPreviewSegment(segment)}\n$window',
                                        style: theme.bodySmall?.copyWith(
                                          color: isIncluded
                                              ? colors.textPrimary
                                              : colors.textSecondary,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );

    final playback = CsCard(
      padding: const EdgeInsets.all(Spacing.sm),
      child: selected == null
          ? Center(child: Text(l10n.exportPreviewEmpty))
          : _ExportClipPlayback(
              key: ValueKey((
                _selected,
                widget.excluded,
                jsonEncode(widget.options),
                _clipStart(selected),
                _clipEnd(selected),
              )),
              clip: selected,
              options: {
                ...widget.options,
                'exclude_candidate_ids': widget.excluded.toList(),
              },
              remove: () => _setIncluded(_selected!, false),
            ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 550;
        final sideBySide = constraints.maxWidth >= 455;
        final padding = compact ? Spacing.sm : Spacing.lg;
        return Padding(
          padding: EdgeInsets.all(padding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: Spacing.sm,
                runSpacing: Spacing.xs,
                children: [
                  Text(l10n.exportPreviewChoose, style: theme.titleLarge),
                  CsButton(
                    key: const Key('export-preview-done'),
                    label: Text(l10n.exportPreviewDone),
                    icon: LucideIcons.check,
                    onPressed: widget.onDone,
                  ),
                ],
              ),
              const SizedBox(height: Spacing.sm),
              Expanded(
                child: sideBySide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: (constraints.maxWidth * .37).clamp(
                              196.0,
                              350.0,
                            ),
                            child: list,
                          ),
                          SizedBox(width: padding),
                          Expanded(child: playback),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 2, child: list),
                          const SizedBox(height: Spacing.sm),
                          Expanded(flex: 3, child: playback),
                        ],
                      ),
              ),
              if (_undo.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('export-preview-undo'),
                    label: Text(l10n.exportPreviewUndo),
                    icon: const Icon(LucideIcons.undo2, size: 16),
                    onPressed: () => _setIncluded(_undo.last, true),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ExportClipPlayback extends ConsumerStatefulWidget {
  const _ExportClipPlayback({
    super.key,
    required this.clip,
    required this.options,
    required this.remove,
  });

  final JsonMap clip, options;
  final VoidCallback remove;

  @override
  ConsumerState<_ExportClipPlayback> createState() =>
      _ExportClipPlaybackState();
}

class _ExportClipPlaybackState extends ConsumerState<_ExportClipPlayback> {
  static const _label = 'export preview';
  var _cancel = Completer<void>();
  VideoController? _video;
  JsonMap? _rendered;
  bool _failed = false;
  int _group = 0;
  List<String> _groups = [];

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  void _prepare() {
    final previous = _cancel;
    if (!previous.isCompleted) previous.complete();
    final cancel = _cancel = Completer<void>();
    final queue = ref.read(_previewQueueProvider);
    final session = ref.read(projectSessionProvider);
    final root = session.projectRoot;
    final notifier = ref.read(projectProvider.notifier);
    final request = ref.read(exportPreviewRequestProvider);
    final options = {
      ...widget.options,
      'project_root': root,
      'candidate_id': widget.clip['id'],
      'group_index': _group,
    };
    setState(() {
      _failed = false;
      _video = null;
      _rendered = null;
    });
    unawaited(() async {
      Directory? directory;
      Player? player;
      StreamSubscription<String>? errorSubscription;
      try {
        final result = await queue.render(() async {
          await notifier.flushReviewQueue();
          if (cancel.isCompleted) return null;
          directory = await Directory.systemTemp.createTemp(
            'bhe-export-preview-',
          );
          if (cancel.isCompleted) return null;
          return request({
            ...options,
            'preview_directory': directory!.path,
          }, cancel.future);
        });
        if (!mounted || cancel.isCompleted || result == null) return;
        MediaKit.ensureInitialized();
        final opened = player = createLoggedPlayer(_label);
        final controller = VideoController(
          opened,
          configuration: VideoControllerConfiguration(
            enableHardwareAcceleration: !useSoftwareVideo(),
          ),
        );
        errorSubscription = opened.stream.error.listen((error) {
          if (!mounted || cancel.isCompleted) return;
          appLog('warn', _label, error);
          setState(() => _failed = true);
        });
        await openLoggedMedia(opened, _label, result['path'] as String);
        await waitForPlayableDuration(
          current: opened.state.duration,
          updates: opened.stream.duration,
          cancelled: cancel.future,
        );
        if (!mounted || cancel.isCompleted) return;
        setState(() {
          _video = controller;
          _rendered = result;
          _groups = (result['group_names'] as List).cast<String>();
        });
        await cancel.future;
      } catch (error) {
        if (mounted && !cancel.isCompleted) {
          appLog('warn', _label, 'failed: $error');
          setState(() => _failed = true);
        }
      } finally {
        try {
          await errorSubscription?.cancel();
          if (player != null) await disposeLoggedPlayer(player, _label);
        } finally {
          try {
            await directory?.delete(recursive: true);
          } on FileSystemException catch (error) {
            appLog('warn', _label, 'preview cleanup failed: $error');
          }
        }
      }
    }());
  }

  @override
  void dispose() {
    _cancel.complete();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = BheLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final video = _video;
    final rendered = _rendered;
    final merged =
        rendered != null &&
        (rendered['start_ms'] != _clipStart(widget.clip) ||
            rendered['end_ms'] != _clipEnd(widget.clip));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(Spacing.xs),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Spacing.sm,
            children: [
              Text(l10n.exportPreviewReady, style: theme.titleSmall),
              if (_groups.length > 1)
                SizedBox(
                  width: 156,
                  child: DropdownButton<int>(
                    value: _group,
                    isDense: true,
                    isExpanded: true,
                    items: [
                      for (final (index, name) in _groups.indexed)
                        DropdownMenuItem(
                          value: index,
                          child: Text(
                            name.isEmpty ? l10n.exportPreviewUntagged : name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (index) {
                      if (index == null || index == _group) return;
                      _group = index;
                      _prepare();
                    },
                  ),
                ),
            ],
          ),
        ),
        if (merged)
          Text(
            l10n.exportPreviewOverlapping(
              '${_clipTime(rendered['start_ms'] as int)} – ${_clipTime(rendered['end_ms'] as int)}',
            ),
            style: theme.bodySmall,
          ),
        Expanded(
          child: ColoredBox(
            color: colors.surface2,
            child: _failed
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.exportPreviewFailed,
                          textAlign: TextAlign.center,
                        ),
                        TextButton(
                          onPressed: _prepare,
                          child: Text(l10n.exportPreviewRetry),
                        ),
                      ],
                    ),
                  )
                : video == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(height: Spacing.sm),
                        Text(
                          l10n.exportPreviewLoading,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                : ReviewVideoViewport(
                    frameSize: const Size(1080, 1920),
                    child: Video(controller: video, controls: NoVideoControls),
                  ),
          ),
        ),
        if (!_failed && video != null) ...[
          PortraitPlaybackControls(player: video.player),
          if (rendered?['no_tracking'] == true)
            Text(
              l10n.portraitNoTracking,
              style: theme.bodySmall?.copyWith(color: colors.textSecondary),
            ),
        ],
        Align(
          alignment: Alignment.centerRight,
          child: CsButton(
            key: const Key('export-preview-remove'),
            label: Text(l10n.exportPreviewRemove),
            icon: LucideIcons.minusCircle,
            variant: CsButtonVariant.secondary,
            size: CsButtonSize.sm,
            onPressed: widget.remove,
          ),
        ),
      ],
    );
  }
}
