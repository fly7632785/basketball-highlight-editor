import 'dart:async';

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../components/cs_action_ink.dart';
import '../../components/cs_button.dart';
import '../../components/cs_card.dart';
import '../../components/cs_progress_track.dart';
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
import 'portrait_preview_cache.dart';

final exportPreviewRequestProvider =
    Provider<Future<JsonMap> Function(JsonMap, Future<void>)>((ref) {
      final client = ref.read(engineClientProvider);
      return (payload, cancelled) =>
          client.requestCancellable('preview_export_clip', payload, cancelled);
    });

final exportPreviewQueueProvider = Provider((ref) => PreviewQueue());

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
    required this.cache,
    required this.excluded,
    required this.onExcludedChanged,
    required this.onDone,
  });

  final List<JsonMap> clips;
  final ProjectState state;
  final PortraitPreviewCache cache;
  final Set<String> excluded;
  final ValueChanged<Set<String>> onExcludedChanged;
  final VoidCallback onDone;

  @override
  ConsumerState<PortraitExportPicker> createState() =>
      _PortraitExportPickerState();
}

class _PortraitExportPickerState extends ConsumerState<PortraitExportPicker> {
  static const _rowHeight = 68.0;
  final _focus = FocusNode(debugLabel: 'Export preview');
  final _playback = GlobalKey<_ExportClipPlaybackState>();
  final _scroll = ScrollController();
  final _coverCache = <(String, int), Future<String?>>{};
  final _undo = <String>[];
  late Set<String> _excluded = widget.excluded;
  String? _selected;
  PortraitPrepareAll? _prepareAll;
  PortraitPrepareProgress? _prepareProgress;
  PortraitPrepareStatus? _prepareStatus;
  StreamSubscription<PortraitPrepareProgress>? _prepareSubscription;
  // True from start/cancel until the adopted pass reports its final status.
  bool _prepareLoading = false;

  List<String> get _ids =>
      widget.clips.map((clip) => clip['id'] as String).toList();

  @override
  void initState() {
    super.initState();
    _selected = _ids.where((id) => !_excluded.contains(id)).firstOrNull;
    _focus.requestFocus();
    // Handle the page keys before the focused slider or button uses them.
    FocusManager.instance.addEarlyKeyEventHandler(_handleKey);
    _revealSelected();
    // A pass that finished before the picker reopened stays "ready" until the
    // export inputs change (which rebuilds the cache and the picker).
    final latest = widget.cache.activePrepareAll;
    if (latest != null) {
      if (latest.running) {
        _adoptPrepareAll(latest);
      } else {
        // Show the finished/cancelled state without re-listening (the
        // progress stream of an ended pass is closed).
        _prepareAll = latest;
        _prepareProgress = latest.last;
        unawaited(
          latest.status.then(
            (value) {
              if (!mounted) return;
              setState(() => _prepareStatus = value);
            },
            onError: (Object _) {},
          ),
        );
      }
    }
  }

  void _adoptPrepareAll(PortraitPrepareAll pass) {
    _prepareAll = pass;
    _prepareProgress = pass.last;
    _prepareLoading = true;
    _prepareSubscription?.cancel();
    _prepareSubscription = pass.progress.listen(
      (value) => setState(() => _prepareProgress = value),
    );
    // The first report may already have fired before this listener existed.
    _prepareProgress = pass.last;
    unawaited(
      pass.status.then(
        (value) {
          if (!mounted) return;
          setState(() {
            _prepareStatus = value;
            _prepareLoading = false;
          });
        },
        onError: (Object _) {},
      ),
    );
  }

  @override
  void didUpdateWidget(covariant PortraitExportPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.excluded != oldWidget.excluded) _excluded = widget.excluded;
    if (!_ids.contains(_selected)) {
      _selected = _ids.where((id) => !_excluded.contains(id)).firstOrNull;
      _revealSelected();
    }
    // Checkbox changes never rebuild the cache, only the payloads of later
    // requests; prepared files and the pass state stay.
    final sorted = _excluded.toList()..sort();
    if (widget.excluded != oldWidget.excluded ||
        !listEquals(widget.cache.exclusions, sorted)) {
      widget.cache.exclusions
        ..clear()
        ..addAll(sorted);
    }
    // New export inputs rebuild the cache; the latest pass belongs to it.
    if (widget.cache != oldWidget.cache) {
      final latest = widget.cache.activePrepareAll;
      if (latest == null) {
        _prepareSubscription?.cancel();
        _prepareAll = null;
        _prepareProgress = null;
        _prepareStatus = null;
        _prepareLoading = false;
      } else if (latest.running) {
        _adoptPrepareAll(latest);
      } else {
        // Show the settled state of an ended pass without re-listening.
        _prepareSubscription?.cancel();
        _prepareAll = latest;
        _prepareProgress = latest.last;
        unawaited(
          latest.status.then(
            (value) {
              if (!mounted) return;
              setState(() => _prepareStatus = value);
            },
            onError: (Object _) {},
          ),
        );
      }
    }
  }

  KeyEventResult _handleKey(KeyEvent event) {
    if (!_focus.hasFocus || ModalRoute.of(context)?.isCurrent == false) {
      return KeyEventResult.ignored;
    }
    final focus = FocusManager.instance.primaryFocus?.context;
    final keyboard = HardwareKeyboard.instance;
    if (focus?.widget is EditableText ||
        focus?.findAncestorWidgetOfExactType<EditableText>() != null ||
        keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    switch (key) {
      case LogicalKeyboardKey.arrowUp:
      case LogicalKeyboardKey.arrowDown:
        if (event is KeyDownEvent) {
          _moveSelection(key == LogicalKeyboardKey.arrowUp ? -1 : 1);
        }
      case LogicalKeyboardKey.space:
        if (event is KeyDownEvent) _playback.currentState?._togglePlayback();
      case LogicalKeyboardKey.keyC:
      case LogicalKeyboardKey.keyX:
        final id = _selected;
        if (event is KeyDownEvent && id != null) {
          _focus.requestFocus();
          _setIncluded(id, key == LogicalKeyboardKey.keyC, keepCurrent: true);
          _moveSelection(1);
        }
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _moveSelection(int delta) {
    final ids = _ids;
    if (ids.isEmpty) return;
    final current = ids.indexOf(_selected ?? '');
    final next = current < 0 ? 0 : (current + delta).clamp(0, ids.length - 1);
    _select(ids[next]);
  }

  void _select(String id) {
    if (id == _selected) return;
    _focus.requestFocus();
    setState(() => _selected = id);
    _revealSelected();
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

  void _setIncluded(String id, bool included, {bool keepCurrent = false}) {
    if (included == !_excluded.contains(id)) return;
    final next = {..._excluded};
    final previous = _selected;
    setState(() {
      _excluded = next;
      if (included) {
        next.remove(id);
        _undo.remove(id);
        _selected ??= id;
      } else {
        next.add(id);
        _undo.add(id);
        if (id == _selected && !keepCurrent) {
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
      return widget.cache.queue.cover(() async {
        if (!mounted) return null;
        return notifier.loadCandidatePreview(id, time);
      });
    });
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_handleKey);
    _prepareSubscription?.cancel();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _startPrepareAll() {
    appLog('info', 'export preview', '提前准备全部 片段数=${_ids.length}');
    final pass = widget.cache.prepareAll(_ids);
    if (identical(pass, _prepareAll)) return;
    setState(() {
      // A fresh pass starts from "running", even if a previous one finished.
      _prepareStatus = null;
      _prepareLoading = true;
      _adoptPrepareAll(pass);
    });
  }

  void _cancelPrepareAll() {
    appLog('info', 'export preview', '取消提前准备');
    _prepareAll?.stop();
    // Keep the row on the stopping pass until it reports cancelled, then the
    // status handler drops back to the start button.
    setState(() => _prepareLoading = true);
  }

  /// One-line control: a button that starts the idle full pass, or the
  /// pass progress with a cancel link once running. A fully ready pass
  /// collapses to a readiness note that is not actionable any more.
  Widget _buildPrepareAllRow(
    BheLocalizations l10n,
    TextTheme theme,
    AppColors colors,
  ) {
    final pass = _prepareAll;
    final status = _prepareStatus;
    final allReady = !_prepareLoading &&
        status != null &&
        status.state == 'finished' &&
        status.ready >= status.total;
    if (allReady) {
      return Tooltip(
        message: l10n.exportPreviewPrepareAllHint,
        waitDuration: const Duration(milliseconds: 500),
        child: Row(
          key: const Key('export-preview-prepare-all-done'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.circleCheck, size: 16, color: colors.success),
            const SizedBox(width: Spacing.xs),
            Flexible(
              child: Text(
                l10n.exportPreviewPrepared,
                overflow: TextOverflow.ellipsis,
                style: theme.bodySmall?.copyWith(color: colors.textSecondary),
              ),
            ),
          ],
        ),
      );
    }
    if (!_prepareLoading && (pass == null || !pass.running)) {
      // A finished pass that failed some clips can be retried; those are the
      // only clips the next pass renders again.
      final retry = status?.failed ?? 0;
      return Row(
        key: const Key('export-preview-prepare-all'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: l10n.exportPreviewPrepareAllHint,
            waitDuration: const Duration(milliseconds: 500),
            child: CsButton(
              key: const Key('export-preview-prepare-all-button'),
              label: Text(
                retry > 0
                    ? l10n.exportPreviewPrepareRetry(retry, status!.total)
                    : l10n.exportPreviewPrepareAll,
              ),
              icon: LucideIcons.zap,
              variant: CsButtonVariant.secondary,
              size: CsButtonSize.sm,
              onPressed: _ids.isEmpty ? null : _startPrepareAll,
            ),
          ),
        ],
      );
    }
    final progress = _prepareProgress;
    final ready = status?.ready ?? progress?.ready ?? 0;
    final total = status?.total ?? progress?.total ?? _ids.length;
    return Semantics(
      liveRegion: true,
      child: Row(
        key: const ValueKey('export-preview-prepare-all-progress-row'),
        children: [
          SizedBox(
            width: 112,
            child: CsProgressTrack(value: total > 0 ? ready / total : null),
          ),
          const SizedBox(width: Spacing.sm),
          Expanded(
            child: Text(
              l10n.exportPreviewPreparing(ready, total),
              overflow: TextOverflow.ellipsis,
              style: theme.bodySmall?.copyWith(color: colors.textSecondary),
            ),
          ),
          TextButton(
            key: const Key('export-preview-prepare-all-cancel'),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 28),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: _cancelPrepareAll,
            child: Text(l10n.exportPreviewPrepareCancel),
          ),
        ],
      ),
    );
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
        .where((clip) => !_excluded.contains(clip['id']))
        .length;
    final list = CsCard(
      key: const Key('export-preview-list-card'),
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
                  final isIncluded = !_excluded.contains(id);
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
                              onTap: isIncluded ? () => _select(id) : null,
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
              key: _playback,
              clip: selected,
              cache: widget.cache,
              upcoming: _ids
                  .skipWhile((id) => id != _selected)
                  .where((id) => id == _selected || !_excluded.contains(id)),
              remove: _excluded.contains(_selected)
                  ? null
                  : () => _setIncluded(_selected!, false),
            ),
    );

    final content = LayoutBuilder(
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
              const SizedBox(height: Spacing.xs),
              FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: Text(
                  l10n.exportPreviewShortcuts,
                  style: theme.bodySmall?.copyWith(color: colors.textSecondary),
                ),
              ),
              // The full-pass control is its own row: give it the standard
              // vertical spacing above and below instead of gluing it to the
              // hint line.
              const SizedBox(height: Spacing.sm),
              _buildPrepareAllRow(l10n, theme, colors),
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
    return Focus(focusNode: _focus, child: content);
  }
}

class _ExportClipPlayback extends StatefulWidget {
  const _ExportClipPlayback({
    super.key,
    required this.clip,
    required this.cache,
    required this.upcoming,
    required this.remove,
  });

  final JsonMap clip;
  final PortraitPreviewCache cache;
  final Iterable<String> upcoming;
  final VoidCallback? remove;

  @override
  State<_ExportClipPlayback> createState() => _ExportClipPlaybackState();
}

class _ExportClipPlaybackState extends State<_ExportClipPlayback> {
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

  @override
  void didUpdateWidget(covariant _ExportClipPlayback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clip['id'] != widget.clip['id'] ||
        oldWidget.cache != widget.cache) {
      _group = 0;
      _groups = [];
      _prepare();
    }
  }

  void _togglePlayback() {
    final video = _video;
    if (!_failed && video != null) unawaited(video.player.playOrPause());
  }

  void _prepare({bool retry = false}) {
    final previous = _cancel;
    if (!previous.isCompleted) previous.complete();
    final cancel = _cancel = Completer<void>();
    final file = widget.cache.plan(
      widget.upcoming,
      playback: true,
      group: _group,
      retry: retry,
    )!;
    file.retain();
    setState(() {
      _failed = false;
      _video = null;
      _rendered = null;
    });
    unawaited(() async {
      Player? player;
      StreamSubscription<String>? errorSubscription;
      try {
        final result = await file.result;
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
          await file.release();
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
            color: video == null || _failed
                ? colors.surface2
                : Colors.transparent,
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
                          onPressed: () => _prepare(retry: true),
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
                    // Software playback can supply a square, pillarboxed
                    // texture. Fit its picture to the known 9:16 viewport.
                    child: Video(
                      controller: video,
                      fit: BoxFit.cover,
                      controls: NoVideoControls,
                    ),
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
