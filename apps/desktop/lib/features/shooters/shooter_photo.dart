import 'dart:io';
import 'dart:math' as math;

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/material.dart';

class ShooterPhoto extends StatelessWidget {
  const ShooterPhoto({
    super.key,
    required this.path,
    required this.label,
    required this.strings,
    this.width = 86,
    this.height = 112,
    this.onWatch,
  });

  final String? path;
  final String label;
  final BheLocalizations strings;
  final double width, height;
  final VoidCallback? onWatch;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: path == null
          ? strings.shooterImageMissing
          : strings.shooterViewImage,
      child: Semantics(
        button: true,
        label: '${strings.shooterViewImage} · $label',
        child: InkWell(
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => _PhotoViewer(photo: this),
          ),
          child: ColoredBox(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: SizedBox(
              width: width,
              height: height,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _image(compact: true),
                  if (path != null)
                    const Align(
                      alignment: Alignment.bottomRight,
                      child: Padding(
                        padding: EdgeInsets.all(3),
                        child: Icon(Icons.zoom_in, size: 16),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _image({bool compact = false}) {
    final file = path;
    final missing = Center(
      child: compact
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.image_not_supported_outlined, size: 19),
                if (height >= 80)
                  Text(
                    strings.shooterImageMissing,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11),
                  ),
              ],
            )
          : Text(
              strings.shooterImageMissing,
              style: const TextStyle(color: Colors.white),
            ),
    );
    if (file == null || file.isEmpty) return missing;
    return Image.file(
      File(file),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, _, _) => missing,
    );
  }
}

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.photo});
  final ShooterPhoto photo;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  final _transform = TransformationController();

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo, strings = photo.strings;
    final window = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: SizedBox(
        width: math.min(window.width - 40, 1160),
        height: math.min(window.height - 40, 920),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      photo.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    key: const Key('shooter-image-close'),
                    tooltip: strings.shooterClose,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, bounds) {
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: Colors.black87,
                        child: InteractiveViewer(
                          key: const Key('shooter-image-viewport'),
                          transformationController: _transform,
                          minScale: 1,
                          maxScale: 5,
                          child: SizedBox.expand(child: photo._image()),
                        ),
                      ),
                      if (photo.path != null)
                        Positioned(
                          right: 12,
                          bottom: 12,
                          child: Material(
                            borderRadius: BorderRadius.circular(6),
                            child: ValueListenableBuilder<Matrix4>(
                              valueListenable: _transform,
                              builder: (context, matrix, _) {
                                final scale = matrix.getMaxScaleOnAxis();
                                void zoom(double value) {
                                  final next = value.clamp(1.0, 5.0);
                                  final center = Offset(
                                    bounds.maxWidth / 2,
                                    bounds.maxHeight / 2,
                                  );
                                  final point = _transform.toScene(center);
                                  final x = (center.dx - point.dx * next).clamp(
                                    bounds.maxWidth * (1 - next),
                                    0.0,
                                  );
                                  final y = (center.dy - point.dy * next).clamp(
                                    bounds.maxHeight * (1 - next),
                                    0.0,
                                  );
                                  _transform.value = Matrix4.identity()
                                    ..translateByDouble(x, y, 0, 1)
                                    ..scaleByDouble(next, next, 1, 1);
                                }

                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: strings.shooterZoomOut,
                                      onPressed: scale <= 1
                                          ? null
                                          : () => zoom(scale / 1.5),
                                      icon: const Icon(Icons.remove),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          _transform.value = Matrix4.identity(),
                                      child: Text(strings.shooterFit),
                                    ),
                                    IconButton(
                                      key: const Key('shooter-image-zoom-in'),
                                      tooltip: strings.shooterZoomIn,
                                      onPressed: scale >= 5
                                          ? null
                                          : () => zoom(scale * 1.5),
                                      icon: const Icon(Icons.add),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            if (photo.onWatch != null)
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: TextButton.icon(
                    key: const Key('shooter-image-watch'),
                    icon: const Icon(Icons.play_circle_outline),
                    label: Text(strings.shooterWatch),
                    onPressed: () {
                      Navigator.pop(context);
                      photo.onWatch!();
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
