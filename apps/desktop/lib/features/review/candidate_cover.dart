import 'dart:io';

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/tokens.dart';

class CandidateCover extends StatefulWidget {
  const CandidateCover({
    super.key,
    required this.future,
    required this.excluded,
    required this.durationLabel,
    this.width = 96,
    this.height = 56,
  });

  final Future<String?>? future;
  final bool excluded;
  final String durationLabel;
  final double width, height;

  @override
  State<CandidateCover> createState() => _CandidateCoverState();
}

class _CandidateCoverState extends State<CandidateCover> {
  late Future<String?> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.future ?? Future.value(null);
  }

  @override
  void didUpdateWidget(covariant CandidateCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.future != widget.future) {
      _future = widget.future ?? Future.value(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return FutureBuilder<String?>(
      future: _future,
      builder: (context, snapshot) {
        final path = snapshot.data;
        final cover = path != null
            ? Image.file(
                File(path),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _placeholder(c),
              )
            : _placeholder(c);
        return Opacity(
          opacity: widget.excluded ? 0.45 : 1,
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(CsRadius.sm),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  widget.excluded
                      ? ColorFiltered(
                          colorFilter: const ColorFilter.matrix(<double>[
                            0.2126,
                            0.7152,
                            0.0722,
                            0,
                            0,
                            0.2126,
                            0.7152,
                            0.0722,
                            0,
                            0,
                            0.2126,
                            0.7152,
                            0.0722,
                            0,
                            0,
                            0,
                            0,
                            0,
                            1,
                            0,
                          ]),
                          child: cover,
                        )
                      : cover,
                  Positioned(
                    right: 4,
                    bottom: 3,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: c.background.withValues(alpha: 0.82),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          widget.durationLabel,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 11,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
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
    );
  }

  Widget _placeholder(AppColors c) => ColoredBox(
    color: c.surface3,
    child: Icon(Icons.movie_outlined, size: 19, color: c.textTertiary),
  );
}
