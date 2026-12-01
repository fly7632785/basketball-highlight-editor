import 'package:bhe_core/bhe_core.dart';

enum MobileTier {
  goal('进球'),
  uncertain('疑似'),
  excluded('排除');

  const MobileTier(this.label);
  final String label;
}

MobileTier mobileTier(Candidate candidate) {
  if (candidate.reviewed) {
    return candidate.selection == CandidateSelection.included
        ? MobileTier.goal
        : MobileTier.excluded;
  }
  if (candidate.selection == CandidateSelection.excluded ||
      candidate.rimCheckStatus == 'rejected' ||
      isNeverNearRimExcluded(candidate)) {
    return MobileTier.excluded;
  }
  return MobileTier.uncertain;
}

bool isNeverNearRimExcluded(Candidate candidate) {
  if (candidate.reviewed || candidate.analysisMode == 'fast') return false;
  final check = candidate.rimCheck;
  if (check == null ||
      !const {'unsure', 'rejected'}.contains(check['status']) ||
      !const {'no_crossing', 'no_entry', 'no_exit'}.contains(check['reason'])) {
    return false;
  }
  final frame = check['cross_frame'];
  final offset = check['x_cross'];
  // The frame-by-frame check can see an approach the saved track missed.
  if (check['ball_approached'] == true ||
      (frame is int && frame >= 0 && offset is num && offset.abs() <= .7)) {
    return false;
  }

  final rim = candidate.trajectoryRim;
  final points = candidate.trajectory;
  if (rim == null || points.isEmpty) return false;
  final centerX = rim['center_x'];
  final rimY = rim['rim_y'];
  final width = rim['width'];
  if (centerX is! num ||
      !centerX.isFinite ||
      rimY is! num ||
      !rimY.isFinite ||
      width is! num ||
      !width.isFinite ||
      width <= 0) {
    return false;
  }
  final frameWidth = rim['frame_width'];
  final frameHeight = rim['frame_height'];
  if (frameWidth is! num ||
      !frameWidth.isFinite ||
      frameWidth <= 0 ||
      frameHeight is! num ||
      !frameHeight.isFinite ||
      frameHeight <= 0) {
    return false;
  }
  for (final point in points) {
    final x = (point.x * frameWidth - centerX) / width;
    final y = (point.y * frameHeight - rimY) / width;
    if (!x.isFinite || !y.isFinite || (x.abs() <= .6 && y >= -.6 && y <= 1.2)) {
      return false;
    }
  }
  return true;
}

bool isFoldedCandidate(Candidate candidate, Set<String> foldedIds) =>
    foldedIds.contains(candidate.id) &&
    mobileTier(candidate) == MobileTier.uncertain;
