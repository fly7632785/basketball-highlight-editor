part of 'shooter_controls.dart';

enum _PreviewAction { saveReference, toggleReference, confirmShooter }

class _ShooterClipPreview extends StatefulWidget {
  const _ShooterClipPreview({
    required this.clip,
    required this.canSaveReference,
    required this.canMarkReference,
    required this.canConfirm,
  });

  final _WorkspaceClip clip;
  final bool canSaveReference;
  final bool canMarkReference;
  final bool canConfirm;

  @override
  State<_ShooterClipPreview> createState() => _ShooterClipPreviewState();
}

class _ShooterClipPreviewState extends State<_ShooterClipPreview> {
  static const _logContext = '投篮人片段预览';
  final _cancellation = Completer<void>();
  Player? _player;
  VideoController? _controller;
  StreamSubscription<Duration>? _position;
  StreamSubscription<String>? _errors;
  bool _ready = false;
  bool _failed = false;
  bool _ending = false;
  bool _useSoftware = useSoftwareVideo();

  _WorkspaceClip get _clip => widget.clip;
  int get _rotation => videoSourceRotation(_clip.video);
  int get _userRotation => videoUserRotation(_clip.video);

  @override
  void initState() {
    super.initState();
    if (_clip.hasSource) unawaited(_open());
  }

  Future<void> _open() async {
    try {
      if (!File(_clip.sourcePath!).existsSync()) {
        if (mounted) setState(() => _failed = true);
        return;
      }
      if (!mounted) return;
      final player = _player = createLoggedPlayer(_logContext);
      final configured = await createVideoControllerForVideo(
        player,
        where: _logContext,
        video: _clip.video,
      );
      if (!mounted) return;
      _controller = configured.controller;
      _useSoftware = configured.useSoftware;
      _errors = player.stream.error.listen(_showError);
      await matchPlayerToSourceRotation(
        player,
        rotation: _rotation,
        useSoftware: _useSoftware,
      );
      if (!mounted) return;
      await openLoggedMedia(
        player,
        _logContext,
        _clip.sourcePath!,
        video: _clip.video,
      );
      if (!mounted) return;
      await waitForPlayableDuration(
        current: player.state.duration,
        updates: player.stream.duration,
        cancelled: _cancellation.future,
      );
      if (!mounted) return;
      await player.seek(Duration(milliseconds: _clip.startMs));
      if (!mounted) return;
      _position = player.stream.position.listen((position) {
        if (position.inMilliseconds >= _clip.endMs &&
            player.state.playing &&
            !_ending) {
          _ending = true;
          unawaited(player.pause().whenComplete(() => _ending = false));
        }
      });
      setState(() => _ready = true);
      await player.play();
    } on MediaReadinessCancelled {
      return;
    } catch (error) {
      _showError(error);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    appLog('warn', 'player', '$_logContext: $error');
    setState(() => _failed = true);
  }

  Future<void> _toggle(Player player) async {
    try {
      if (player.state.playing) {
        await player.pause();
        return;
      }
      if (player.state.position.inMilliseconds >= _clip.endMs ||
          player.state.completed) {
        await player.seek(Duration(milliseconds: _clip.startMs));
      }
      if (mounted) await player.play();
    } catch (error) {
      _showError(error);
    }
  }

  @override
  void dispose() {
    _cancellation.complete();
    unawaited(_position?.cancel());
    unawaited(_errors?.cancel());
    final player = _player;
    if (player != null) unawaited(disposeLoggedPlayer(player, _logContext));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = shooterStrings(context);
    final c = AppColors.of(context);
    final label = '${_clip.sourceLabel(s)} · ${_clip.time}';
    final reference = _clip.crop;
    final player = _player;
    void close() {
      if (ModalRoute.isCurrentOf(context) == true) Navigator.pop(context);
    }

    final dialog = Dialog(
      insetPadding: const EdgeInsets.all(20),
      clipBehavior: Clip.antiAlias,
      backgroundColor: c.surface,
      constraints: const BoxConstraints(maxWidth: 710),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  key: const Key('shooter-preview-close'),
                  tooltip: '${s.shooterClose} (V)',
                  icon: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.close),
                      SizedBox(width: 4),
                      Text('V'),
                    ],
                  ),
                  onPressed: close,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Flexible(
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: ClipRRect(
                  borderRadius: shooterActionRadius,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (!_failed && _ready && player != null) ...[
                        ColoredBox(
                          color: Colors.black,
                          child: OrientedVideo(
                            controller: _controller,
                            rotation: orientedVideoRotationFor(
                              rotation: _rotation,
                              userRotation: _userRotation,
                              useSoftware: _useSoftware,
                            ),
                          ),
                        ),
                        StreamBuilder<bool>(
                          stream: player.stream.playing,
                          initialData: player.state.playing,
                          builder: (context, snapshot) {
                            final playing = snapshot.data == true;
                            return Align(
                              alignment: playing
                                  ? Alignment.bottomCenter
                                  : Alignment.center,
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: IconButton.filledTonal(
                                  key: const Key('shooter-preview-play'),
                                  tooltip: playing
                                      ? s.shooterWorkspacePause
                                      : s.shooterWorkspacePlay,
                                  icon: Icon(
                                    playing ? Icons.pause : Icons.play_arrow,
                                  ),
                                  onPressed: () => _toggle(player),
                                ),
                              ),
                            );
                          },
                        ),
                      ] else ...[
                        _WorkspaceCover(
                          path: _clip.fullCover ?? _clip.crop,
                          missingSource: !_clip.hasSource || _failed,
                        ),
                        Center(
                          child: _failed || !_clip.hasSource
                              ? DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: c.surface,
                                    borderRadius: shooterActionRadius,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Text(s.shooterWorkspaceUnavailable),
                                  ),
                                )
                              : const CircularProgressIndicator(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (_clip.hasSource || reference != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 6,
                  children: [
                    if (widget.canConfirm)
                      TextButton(
                        key: const Key('shooter-confirm-reference'),
                        onPressed: () => Navigator.pop(
                          context,
                          _PreviewAction.confirmShooter,
                        ),
                        child: Text(s.shooterConfirmPerson),
                      ),
                    if (reference != null)
                      TextButton(
                        onPressed: () =>
                            _showReference(context, reference, label),
                        child: Text(s.shooterReviewRef),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyV, includeRepeats: false):
            close,
      },
      child: Focus(autofocus: true, child: dialog),
    );
  }

  Future<void> _showReference(
    BuildContext context,
    String path,
    String label,
  ) async {
    final s = shooterStrings(context);
    final player = _player;
    if (player != null) await player.pause();
    if (!context.mounted) return;
    final action = await showDialog<_PreviewAction>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.shooterReviewRef),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ShooterPhoto(
              path: path,
              label: label,
              strings: s,
              width: 220,
              height: 220,
            ),
            if (widget.canSaveReference)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(s.shooterReferenceHint),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.shooterClose),
          ),
          if (widget.canMarkReference)
            TextButton(
              key: const Key('shooter-reject-reference'),
              onPressed: () =>
                  Navigator.pop(ctx, _PreviewAction.toggleReference),
              child: Text(
                _clip.referenceRejected
                    ? s.shooterRestoreReference
                    : s.shooterRejectReference,
              ),
            ),
          if (widget.canSaveReference)
            TextButton(
              onPressed: () => Navigator.pop(ctx, _PreviewAction.saveReference),
              child: Text(s.shooterSaveRef),
            ),
        ],
      ),
    );
    if (action != null && context.mounted) {
      Navigator.pop(context, action);
    }
  }
}
