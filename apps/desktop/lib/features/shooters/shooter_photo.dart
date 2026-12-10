import 'dart:io';
import 'dart:math' as math;

import 'package:bhe_l10n/bhe_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import '../../theme/app_colors.dart';
import 'shooter_action_style.dart';

class ShooterPhoto extends StatelessWidget {
  const ShooterPhoto({
    super.key,
    required this.path,
    required this.label,
    required this.strings,
    this.width = 86,
    this.height = defaultHeight,
    this.onWatch,
    this.pathMissing = false,
    this.showWatchOnMissing = true,
  });

  static const defaultHeight = 112.0;

  final String? path;
  final String label;
  final BheLocalizations strings;
  final double width, height;
  final VoidCallback? onWatch;

  final bool pathMissing, showWatchOnMissing;

  String _errorLabel(Object error) => error is PathNotFoundException
      ? strings.shooterImageFileMissing
      : strings.shooterImageUnreadable;

  Widget _unavailable(BuildContext context, String message) {
    final canWatch = showWatchOnMissing && onWatch != null;
    final body = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.image_not_supported_outlined, size: 18),
        const SizedBox(height: 4),
        Text(
          message,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (canWatch) ...[
          const SizedBox(height: 4),
          Text(
            strings.shooterWatch,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
    return canWatch
        ? TextButton(
            style: shooterActionStyle(context, padding: EdgeInsets.zero),
            onPressed: onWatch,
            child: body,
          )
        : body;
  }

  @override
  Widget build(BuildContext context) {
    final file = path;
    return SizedBox(
      width: width,
      height: height,
      child: Material(
        color: AppColors.of(context).surface2,
        borderRadius: shooterActionRadius,
        clipBehavior: Clip.antiAlias,
        child: file == null || file.isEmpty
            ? _unavailable(
                context,
                pathMissing
                    ? strings.shooterImageFileMissing
                    : strings.shooterImageMissing,
              )
            : Image.file(
                File(file),
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
                errorBuilder: (ctx, error, _) =>
                    _unavailable(ctx, _errorLabel(error)),
                frameBuilder: (ctx, image, frame, _) {
                  if (frame == null) return const SizedBox.shrink();
                  return Tooltip(
                    message: strings.shooterViewImage,
                    child: Semantics(
                      label: '${strings.shooterViewImage} · $label',
                      child: TextButton(
                        style: shooterActionStyle(
                          ctx,
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () => showDialog<void>(
                          context: ctx,
                          builder: (_) => _PhotoViewer(photo: this),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            image,
                            const Positioned(
                              bottom: 3,
                              right: 3,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: Padding(
                                  padding: EdgeInsets.all(3),
                                  child: Icon(
                                    Icons.zoom_in,
                                    color: Colors.white,
                                    size: 15,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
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
    final actionStyle = shooterActionStyle(context);
    final window = MediaQuery.sizeOf(context);
    void watch() {
      Navigator.pop(context);
      photo.onWatch!();
    }

    final dialog = Dialog(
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
                    style: actionStyle,
                    tooltip: '${strings.shooterClose} (Esc)',
                    icon: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.close),
                        SizedBox(width: 4),
                        Text('Esc'),
                      ],
                    ),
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
                          child: SizedBox.expand(
                            child: Image.file(
                              File(photo.path!),
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                              errorBuilder: (_, error, _) => Center(
                                child: Text(
                                  photo._errorLabel(error),
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            ),
                          ),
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
                                      style: actionStyle,
                                      tooltip: strings.shooterZoomOut,
                                      onPressed: scale <= 1
                                          ? null
                                          : () => zoom(scale / 1.5),
                                      icon: const Icon(Icons.remove),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          _transform.value = Matrix4.identity(),
                                      style: actionStyle,
                                      child: Text(strings.shooterFit),
                                    ),
                                    IconButton(
                                      key: const Key('shooter-image-zoom-in'),
                                      style: actionStyle,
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
                    style: actionStyle,
                    icon: const Icon(Icons.play_circle_outline),
                    label: Text('${strings.shooterWatch} (V)'),
                    onPressed: watch,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return CallbackShortcuts(
      bindings: {
        if (photo.onWatch != null)
          const SingleActivator(LogicalKeyboardKey.keyV, includeRepeats: false):
              watch,
      },
      child: Focus(autofocus: true, child: dialog),
    );
  }
}
