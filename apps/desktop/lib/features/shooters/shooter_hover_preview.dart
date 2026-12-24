part of 'shooter_controls.dart';

/// Decode only the score window. Release the high-resolution JPEGs when
/// the user leaves the preview.
class _ShooterHoverPreview extends StatefulWidget {
  const _ShooterHoverPreview({
    super.key,
    required this.clip,
    required this.focused,
    required this.pageActive,
    required this.onOpen,
    required this.child,
  });

  final _WorkspaceClip clip;
  final Widget child;
  final bool focused;
  final bool pageActive;
  final VoidCallback onOpen;

  @override
  State<_ShooterHoverPreview> createState() => _ShooterHoverPreviewState();
}

class _ShooterHoverPreviewState extends State<_ShooterHoverPreview> {
  Timer? _delay;
  Process? _encoder;
  List<Uint8List>? _loop;
  String? _loadedCacheKey;
  Timer? _zoomDelay;
  bool _zoomed = false;
  bool _paused = false;
  int _generation = 0;

  String? _cacheKeyFor(_WorkspaceClip clip) {
    final source = clip.sourcePath;
    if (source == null || source.isEmpty) return null;
    return shooterLoopCacheKey(
      clipId: clip.id,
      sourcePath: source,
      eventMs: clip.eventMs,
      durationMs: clip.durationMs,
      userRotation: clip.userRotation,
    );
  }

  bool _keyboardPreview = false;
  bool get active =>
      widget.pageActive &&
      widget.clip.hasSource &&
      (_keyboardPreview || _zoomed);

  void togglePlayback() {
    if (!widget.pageActive || !widget.focused || !widget.clip.hasSource) return;
    final pause = active && !_paused;
    setState(() {
      _keyboardPreview = true;
      _paused = pause;
    });
    if (!_paused) _schedule();
  }

  void _reset() {
    _stop();
    // MemoryImage keys also retain the encoded buffer backing these frame views.
    for (final frame in _loop ?? const <Uint8List>[]) {
      unawaited(MemoryImage(frame).evict());
    }
    _loop = null;
    _loadedCacheKey = null;
  }

  void _stop() {
    _generation++;
    _delay?.cancel();
    _delay = null;
    _encoder?.kill();
    _encoder = null;
  }

  @override
  void didUpdateWidget(_ShooterHoverPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.pageActive) {
      _zoomDelay?.cancel();
      _zoomed = false;
    }
    if (oldWidget.focused && !widget.focused || !widget.pageActive) {
      _keyboardPreview = false;
      _paused = false;
    }
    if (!active ||
        _cacheKeyFor(oldWidget.clip) != _cacheKeyFor(widget.clip) ||
        oldWidget.clip.hasSource != widget.clip.hasSource) {
      _reset();
      _paused = false;
      if (active) _schedule();
    }
  }

  void _schedule() {
    final expectedKey = _cacheKeyFor(widget.clip);
    if (!widget.clip.hasSource ||
        expectedKey == null ||
        (_loop != null && _loadedCacheKey == expectedKey) ||
        _encoder != null ||
        _delay != null) {
      return;
    }
    final generation = _generation;
    _delay = Timer(const Duration(milliseconds: 180), () => _load(generation));
  }

  Future<void> _load(int generation) async {
    final clip = widget.clip;
    final source = clip.sourcePath!;
    final cacheKey = _cacheKeyFor(clip);
    if (_generation != generation) return;
    final env = Platform.environment;
    final root = findRuntimeRoot(
      env: env,
      resolvedExecutable: Platform.resolvedExecutable,
      currentDir: Directory.current.path,
    );
    final name = Platform.isWindows ? 'ffmpeg.exe' : 'ffmpeg';
    final bundled = File('$root/bin/$name');
    final binary =
        env['BHE_FFMPEG'] ?? (bundled.existsSync() ? bundled.path : name);
    try {
      if (!await File(source).exists() || _generation != generation) return;
      final process = await Process.start(
        binary,
        shooterLoopArguments(
          source,
          clip.eventMs,
          clip.durationMs,
          hardwareDecode: Platform.isMacOS,
          userRotation: clip.userRotation,
        ),
      );
      if (_generation != generation) {
        process.kill();
      } else {
        _encoder = process;
      }
      final bytes = BytesBuilder(copy: false);
      await Future.wait<void>([
        process.stdout.forEach(bytes.add),
        process.stderr.drain<void>(),
      ]);
      if (_generation != generation) return;
      _encoder = null;
      final code = await process.exitCode;
      if (generation == _generation && code == 0 && bytes.isNotEmpty) {
        final frames = _readJpegFrames(bytes.takeBytes());
        if (frames.isNotEmpty) {
          setState(() {
            _loop = frames;
            _loadedCacheKey = cacheKey;
          });
        }
      }
    } on ProcessException catch (error) {
      appLog('warn', 'player', 'Shooter hover preview: ${error.message}');
    } finally {
      if (mounted && generation == _generation) setState(() => _delay = null);
    }
  }

  Duration get _frameTime {
    final clip = widget.clip;
    final window = shooterLoopWindow(clip.eventMs, clip.durationMs);
    final sourceFps = (clip.video?['fps'] as num?)?.toDouble();
    final fps = sourceFps != null && sourceFps > 0
        ? sourceFps
        : 1000 * _loop!.length / math.max(1, window.endMs - window.startMs);
    return Duration(microseconds: (1000000 / fps.clamp(.01, 30)).round());
  }

  @override
  void dispose() {
    _zoomDelay?.cancel();
    _reset();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) {
        if (!widget.pageActive) return;
        _zoomDelay?.cancel();
        _zoomDelay = Timer(const Duration(milliseconds: 250), () {
          setState(() => _zoomed = true);
          if (active) _schedule();
        });
      },
      onExit: (_) {
        _zoomDelay?.cancel();
        if (_zoomed) {
          setState(() => _zoomed = false);
          if (!active) _reset();
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: AnimatedScale(
              scale: _zoomed ? 1.10 : 1.0,
              duration: const Duration(milliseconds: 140),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  widget.child,
                  if (_loop != null)
                    ShooterLoopFrames(
                      frames: _loop!,
                      playing: !_paused,
                      frameTime: _frameTime,
                      key: ValueKey(
                        'shooter-loop-${widget.clip.id}-${widget.clip.userRotation}',
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (active && (_paused || _loop != null || _delay != null))
            Positioned(
              right: 6,
              bottom: 6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Text(
                    _paused
                        ? shooterStrings(context).shooterLoopPaused
                        : _loop == null
                        ? shooterStrings(context).shooterLoopPreparing
                        : shooterStrings(context).shooterLoopLabel,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ),
            ),
          Positioned(
            top: 4,
            right: 4,
            child: IconButton.filled(
              key: Key('shooter-open-${widget.clip.id}'),
              tooltip: '${shooterStrings(context).shooterWatch} (V)',
              style: IconButton.styleFrom(
                backgroundColor: Colors.black54,
                foregroundColor: Colors.white,
              ),
              iconSize: 16,
              visualDensity: VisualDensity.compact,
              onPressed: widget.onOpen,
              icon: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.open_in_full),
                  SizedBox(width: 4),
                  Text('V'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// FFmpeg's mpjpeg muxer supplies the encoded length of each JPEG. Read only
// the headers, and keep zero-copy views into the short clip's byte buffer.
List<Uint8List> _readJpegFrames(Uint8List bytes) {
  final frames = <Uint8List>[];
  var offset = 0;
  while (offset < bytes.length) {
    var end = offset;
    while (end + 3 < bytes.length &&
        !(bytes[end] == 13 &&
            bytes[end + 1] == 10 &&
            bytes[end + 2] == 13 &&
            bytes[end + 3] == 10)) {
      end++;
    }
    if (end + 3 >= bytes.length) break; // Trailing multipart boundary.
    final header = String.fromCharCodes(bytes, offset, end);
    final length = int.tryParse(header.split('Content-length: ').last);
    offset = end + 4;
    if (length == null || length <= 0 || length > bytes.length - offset) break;
    frames.add(Uint8List.sublistView(bytes, offset, offset + length));
    offset += length;
  }
  return frames;
}

@visibleForTesting
class ShooterLoopFrames extends StatefulWidget {
  const ShooterLoopFrames({
    super.key,
    required this.frames,
    required this.playing,
    required this.frameTime,
  });

  final bool playing;
  final Duration frameTime;

  final List<Uint8List> frames;

  @override
  State<ShooterLoopFrames> createState() => _HoverFramesState();
}

class _HoverFramesState extends State<ShooterLoopFrames> {
  Timer? _timer;
  int _index = 0;
  bool _hasFrame = false;

  @override
  void didUpdateWidget(ShooterLoopFrames oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playing != oldWidget.playing ||
        widget.frameTime != oldWidget.frameTime) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    if (!widget.playing || !_hasFrame) return;
    _timer = Timer.periodic(widget.frameTime, (_) {
      setState(() => _index = (_index + 1) % widget.frames.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Image.memory(
    widget.frames[_index],
    fit: BoxFit.contain,
    gaplessPlayback: true,
    frameBuilder: (_, image, frame, _) {
      if (!_hasFrame) {
        if (frame == null) return const SizedBox.shrink();
        _hasFrame = true;
        _syncTimer();
      }
      // The new stream resets its frame number while Image retains the last pixels.
      return ColoredBox(color: Colors.black, child: image);
    },
  );
}
