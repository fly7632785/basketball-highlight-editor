part of 'shooter_controls.dart';

/// Decode only a short, silent proxy on hover. Stop the encoder on exit and
/// reuse the encoded bytes while this visible card stays in the grid.
class _ShooterHoverPreview extends StatefulWidget {
  const _ShooterHoverPreview({required this.clip, required this.child});

  final _WorkspaceClip clip;
  final Widget child;

  @override
  State<_ShooterHoverPreview> createState() => _ShooterHoverPreviewState();
}

class _ShooterHoverPreviewState extends State<_ShooterHoverPreview> {
  Timer? _delay;
  Process? _encoder;
  List<Uint8List>? _loop;
  bool _hovered = false;
  int _generation = 0;

  void _stop() {
    _generation++;
    _delay?.cancel();
    _encoder?.kill();
    _encoder = null;
  }

  @override
  void didUpdateWidget(_ShooterHoverPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clip.sourcePath != widget.clip.sourcePath ||
        oldWidget.clip.releaseMs != widget.clip.releaseMs ||
        oldWidget.clip.hasSource != widget.clip.hasSource) {
      _stop();
      _loop = null;
      if (_hovered) _schedule();
    }
  }

  void _schedule() {
    if (!widget.clip.hasSource || _loop != null) return;
    final generation = _generation;
    _delay = Timer(const Duration(milliseconds: 180), () => _load(generation));
  }

  Future<void> _load(int generation) async {
    final clip = widget.clip;
    final source = clip.sourcePath!;
    if (!await File(source).exists() || _generation != generation) return;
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
    final start = (clip.releaseMs - 1200).clamp(0, clip.releaseMs);
    final duration = clip.releaseMs + 1200 - start;
    try {
      final process = await Process.start(binary, [
        '-nostdin',
        '-loglevel',
        'error',
        if (Platform.isMacOS) ...['-hwaccel', 'auto'],
        '-ss',
        (start / 1000).toString(),
        '-t',
        (duration / 1000).toString(),
        '-i',
        source,
        '-map',
        '0:v:0',
        '-an',
        '-vf',
        'fps=8,scale=512:320:force_original_aspect_ratio=decrease',
        '-c:v',
        'mjpeg',
        '-q:v',
        '16',
        '-f',
        'mpjpeg',
        'pipe:1',
      ]);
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
        if (frames.isNotEmpty) setState(() => _loop = frames);
      }
    } on ProcessException catch (error) {
      appLog('warn', 'player', 'Shooter hover preview: ${error.message}');
    }
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) {
        setState(() => _hovered = true);
        _schedule();
      },
      onExit: (_) {
        _stop();
        setState(() => _hovered = false);
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_hovered &&
              _loop != null &&
              ModalRoute.isCurrentOf(context) == true)
            Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: Colors.black,
                  child: _HoverFrames(
                    frames: _loop!,
                    key: ValueKey('shooter-loop-${widget.clip.id}'),
                  ),
                ),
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
                        shooterStrings(context).shooterLoopLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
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

class _HoverFrames extends StatefulWidget {
  const _HoverFrames({super.key, required this.frames});

  final List<Uint8List> frames;

  @override
  State<_HoverFrames> createState() => _HoverFramesState();
}

class _HoverFramesState extends State<_HoverFrames> {
  late final Timer _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 125), (_) {
      setState(() => _index = (_index + 1) % widget.frames.length);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Image.memory(
    widget.frames[_index],
    fit: BoxFit.contain,
    gaplessPlayback: true,
  );
}
