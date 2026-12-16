part of '../../mobile_ui.dart';

Future<void> _loadReviewVideo(_ReviewViewState view) async {
  final state = view.state;
  final path = view._openedVideoPath = state.project.video?.path;
  view._openedSourceRevision = state.videoSourceRevision;
  final generation = ++view._videoOpenGeneration;
  final projectId = state.project.id;
  bool current() =>
      view.mounted &&
      generation == view._videoOpenGeneration &&
      state.project.id == projectId;
  final next = path == null
      ? null
      : await openSourceVideo(
          path,
          isCurrent: current,
          onFailure: state.markVideoFailure,
        );
  if (!current()) {
    await disposeSourceVideo(next);
    return;
  }
  next?.addListener(view._videoChanged);
  final previous = view.controller;
  view._installSourcePlayer(next);
  await disposeSourceVideo(previous);
  if (next != null && current() && view.candidates.isNotEmpty) {
    try {
      await view._replay(view.candidates.first);
    } catch (error, stack) {
      final diagnostic = MobileDiagnostics.instance.error(
        error,
        stack,
        operation: 'playback',
      );
      if (current()) {
        state.markVideoFailure(
          VideoSourceFailure.unplayable,
          diagnostic: diagnostic,
        );
      }
    }
  }
}

class _ReviewSourceBody extends StatelessWidget {
  const _ReviewSourceBody({
    required this.tierBar,
    required this.video,
    required this.playbackStrip,
    required this.clipStrip,
    required this.pointsAndTags,
    required this.bottomBar,
    required this.hasReviewFooter,
    this.nonShotHint,
  });
  final Widget tierBar;
  final Widget video;
  final Widget playbackStrip;
  final Widget clipStrip;
  final Widget pointsAndTags;
  final Widget? nonShotHint;
  final Widget bottomBar;
  final bool hasReviewFooter;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final height = constraints.maxHeight;
      final textScale = math.max(
        1.0,
        MediaQuery.textScalerOf(context).scale(14) / 14,
      );
      final idealVideoHeight = width * 9 / 16;
      final fixedHeight =
          (54.0 +
              56.0 +
              112.0 +
              (hasReviewFooter ? 50.0 : 0.0) +
              82.0 +
              (nonShotHint != null ? 78.0 : 0.0) +
              96.0) *
          textScale;
      if (height >= fixedHeight + 110.0) {
        return Column(
          children: [
            tierBar,
            Expanded(
              child: Column(
                children: [
                  Flexible(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: idealVideoHeight),
                      child: SizedBox.expand(child: video),
                    ),
                  ),
                  playbackStrip,
                  clipStrip,
                  pointsAndTags,
                  ?nonShotHint,
                ],
              ),
            ),
            bottomBar,
          ],
        );
      }
      final compactVideoHeight = (height - fixedHeight + 56.0)
          .clamp(56.0, math.min(idealVideoHeight, 156.0))
          .toDouble();
      return Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  tierBar,
                  SizedBox(height: compactVideoHeight, child: video),
                  playbackStrip,
                  clipStrip,
                  ?nonShotHint,
                ],
              ),
            ),
          ),
          pointsAndTags,
          bottomBar,
        ],
      );
    },
  );
}
