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
  Uint8List? _loop;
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
        'fps=8,scale=400:240:force_original_aspect_ratio=decrease',
        '-loop',
        '0',
        '-f',
        'gif',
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
        setState(() => _loop = bytes.takeBytes());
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
                  child: Image.memory(
                    _loop!,
                    key: ValueKey('shooter-loop-${widget.clip.id}'),
                    fit: BoxFit.contain,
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
