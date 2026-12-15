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
    required this.rail,
    required this.video,
    required this.hasReviewFooter,
  });
  final Widget rail;
  final Widget video;
  final bool hasReviewFooter;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final available = constraints.maxHeight;
      final textScale = math.max(
        1.0,
        MediaQuery.textScalerOf(context).scale(14) / 14,
      );
      // The compact horizontal rail contains progress, tier tabs, and one
      // 72px card row; reserve their combined height instead of forcing the
      // card list into the old vertical-rail height.
      final railHeight =
          180.0 * textScale + (hasReviewFooter ? 56.0 * textScale : 0.0);
      if (available < railHeight + 48.0) {
        final videoHeight = math.max(56.0, available - railHeight);
        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: videoHeight, child: video),
              SizedBox(height: railHeight, child: rail),
            ],
          ),
        );
      }
      return Column(
        children: [
          Expanded(child: video),
          SizedBox(height: railHeight, child: rail),
        ],
      );
    },
  );
}
