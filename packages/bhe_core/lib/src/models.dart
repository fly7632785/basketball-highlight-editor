import 'export_history.dart';
import 'package:meta/meta.dart';

enum CandidateSelection { included, excluded }

enum AnalysisMode { standard, highQuality }

enum AnalysisStage {
  idle,
  validateInput,
  prepareProxy,
  coarseScan,
  generateCandidates,
  refineCandidates,
  rimCheck,
  persistCandidates,
  completed,
  cancelled,
  failed,
}

@immutable
class VideoInfo {
  const VideoInfo({
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.durationMs,
    required this.width,
    required this.height,
    this.sha256,
    this.capturedAt,
    this.frameRate,
    this.codec,
    this.isHdr,
  });

  final String path;
  final String name;
  final int sizeBytes;
  final int durationMs;
  final int width;
  final int height;
  final String? sha256;
  final DateTime? capturedAt;
  final double? frameRate;
  final String? codec;

  /// Null indicates a project saved before HDR metadata was recorded.
  final bool? isHdr;

  Map<String, dynamic> toJson() => {
    'path': path,
    'name': name,
    'size_bytes': sizeBytes,
    'duration_ms': durationMs,
    'width': width,
    'height': height,
    if (sha256 != null) 'sha256': sha256,
    if (capturedAt != null) 'captured_at': capturedAt!.toIso8601String(),
    if (frameRate != null) 'frame_rate': frameRate,
    if (codec != null) 'codec': codec,
    if (isHdr != null) 'is_hdr': isHdr,
  };

  factory VideoInfo.fromJson(Map<String, dynamic> json) => VideoInfo(
    path: json['path'] as String? ?? '',
    name: json['name'] as String? ?? 'video',
    sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? 0,
    durationMs: (json['duration_ms'] as num?)?.toInt() ?? 0,
    width: (json['width'] as num?)?.toInt() ?? 0,
    height: (json['height'] as num?)?.toInt() ?? 0,
    sha256: json['sha256'] as String?,
    capturedAt: DateTime.tryParse(json['captured_at'] as String? ?? ''),
    frameRate: (json['frame_rate'] as num?)?.toDouble(),
    codec: json['codec'] as String?,
    isHdr: json['is_hdr'] as bool?,
  );
}

@immutable
class Roi {
  const Roi({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;

  Map<String, dynamic> toJson() => {
    'left': left,
    'top': top,
    'right': right,
    'bottom': bottom,
  };

  factory Roi.fromJson(Map<String, dynamic> json) => Roi(
    left: (json['left'] as num?)?.toDouble() ?? 0,
    top: (json['top'] as num?)?.toDouble() ?? 0,
    right: (json['right'] as num?)?.toDouble() ?? 1,
    bottom: (json['bottom'] as num?)?.toDouble() ?? 1,
  );
}

@immutable
class EvidencePoint {
  const EvidencePoint({
    required this.timeMs,
    required this.x,
    required this.y,
    this.confidence,
    this.width,
    this.height,
  });

  final int timeMs;
  final double x;
  final double y;
  final double? confidence;
  final double? width;
  final double? height;

  Map<String, dynamic> toJson() => {
    'time_ms': timeMs,
    'x': x,
    'y': y,
    if (confidence != null) 'confidence': confidence,
    if (width != null) 'width': width,
    if (height != null) 'height': height,
  };

  factory EvidencePoint.fromJson(Map<String, dynamic> json) {
    final timeMs = json['time_ms'];
    final timeSeconds = json['time'];
    return EvidencePoint(
      timeMs: timeMs is num
          ? timeMs.round()
          : timeSeconds is num
          ? (timeSeconds * 1000).round()
          : 0,
      x:
          (json['x'] as num?)?.toDouble() ??
          (json['landing_x'] as num?)?.toDouble() ??
          0,
      y:
          (json['y'] as num?)?.toDouble() ??
          (json['landing_y'] as num?)?.toDouble() ??
          0,
      confidence: (json['confidence'] as num?)?.toDouble(),
      width: (json['width'] as num?)?.toDouble(),
      height: (json['height'] as num?)?.toDouble(),
    );
  }
}

@immutable
class Candidate {
  const Candidate({
    required this.id,
    required this.startMs,
    required this.endMs,
    required this.eventMs,
    this.defaultStartMs,
    this.defaultEndMs,
    this.rangeEdited = false,
    this.confidence = 0,
    this.selection = CandidateSelection.included,
    this.reviewed = false,
    this.nonShotAt,
    this.priorSelection,
    this.shotPoints,
    String? player,
    this.players = const [],
    this.note,
    this.trajectoryScore,
    this.crossingScore,
    this.netScore,
    this.netMotionScore,
    this.netInsideMotionScore,
    this.netSequenceScore,
    this.predictionScore,
    this.predictionFitR2,
    this.predictionLandingCenter,
    this.predictionPointCount,
    this.predictionReview = false,
    this.compositeScore,
    this.trajectory = const [],
    this.trackId,
    this.abovePoint,
    this.belowPoint,
    this.crossingPoint,
    this.predictedLandingPoint,
    this.reason,
    this.verdict,
    this.completeCrossing,
    this.rebound,
    this.lateralExit,
    this.postCrossingLateralRecovery,
    this.postCrossingPoints,
    this.ballPersistence,
    this.netSignalAvailable,
    this.netSupport,
    this.netNoMotion,
    this.netLowerPeak,
    this.netBelowPeak,
    this.autoExportEligible,
    this.decisionTimeMs,
    this.algorithmVersion,
    this.evidenceSource,
    this.signals,
    this.gates,
    this.verification,
    this.rimCheck,
    this.trajectoryRim,
    this.analysisMode,
  }) : _player = player;

  final String id;
  final int? trackId;
  final int startMs;
  final int endMs;
  final int eventMs;
  final int? defaultStartMs;
  final int? defaultEndMs;
  final bool rangeEdited;
  final double confidence;
  final CandidateSelection selection;

  /// Whether the user kept or excluded this candidate. Analysis defaults and
  /// automatic exclusions leave it false.
  final bool reviewed;

  /// 标为「非投篮」的时间（UTC）；null 表示有效候选。标记不改动其他审核字段。
  final DateTime? nonShotAt;

  /// 标为非投篮之前的选择。`.bhe` 里 `selection` 对非投篮项固定写 excluded，
  /// 旧版导入时不会把它当进球；新版靠这个字段取回原选择。
  final CandidateSelection? priorSelection;

  /// 投篮分值：null 默认按 2 分，只会是 1、2、3。
  final int? shotPoints;
  bool get isNonShot => nonShotAt != null;
  final String? _player;
  String? get player => players.isNotEmpty ? players.first : _player;
  final List<String> players;
  List<String> get effectivePlayers => players.isNotEmpty ? players : [if (player != null) player!];
  final String? note;
  final double? trajectoryScore;
  final double? crossingScore;
  final double? netScore;
  final double? netMotionScore;
  final double? netInsideMotionScore;
  final double? netSequenceScore;
  final double? predictionScore;
  final double? predictionFitR2;
  final double? predictionLandingCenter;
  final int? predictionPointCount;
  final bool predictionReview;
  final double? compositeScore;
  final List<EvidencePoint> trajectory;
  final EvidencePoint? abovePoint;
  final EvidencePoint? belowPoint;
  final EvidencePoint? crossingPoint;
  final EvidencePoint? predictedLandingPoint;
  final String? reason;
  final String? verdict;
  final bool? completeCrossing;
  final bool? rebound;
  final bool? lateralExit;
  final bool? postCrossingLateralRecovery;
  final int? postCrossingPoints;
  final double? ballPersistence;
  final bool? netSignalAvailable;
  final bool? netSupport;
  final bool? netNoMotion;
  final double? netLowerPeak;
  final double? netBelowPeak;
  final bool? autoExportEligible;
  final int? decisionTimeMs;
  final String? algorithmVersion;
  final String? evidenceSource;
  final Map<String, dynamic>? signals;
  final Map<String, dynamic>? gates;
  final Map<String, dynamic>? verification;

  /// Frame-by-frame rim check verdict: `status` is made, unsure, rejected or
  /// skipped.
  final Map<String, dynamic>? rimCheck;

  /// The trajectory's rim and frame dimensions in display pixels.
  final Map<String, dynamic>? trajectoryRim;
  final String? analysisMode;

  String? get rimCheckStatus => rimCheck?['status'] as String?;

  Candidate copyWith({
    int? startMs,
    int? endMs,
    int? defaultStartMs,
    int? defaultEndMs,
    bool? rangeEdited,
    CandidateSelection? selection,
    bool? reviewed,
    DateTime? nonShotAt,
    bool clearNonShotAt = false,
    CandidateSelection? priorSelection,
    bool clearPriorSelection = false,
    int? shotPoints,
    bool clearShotPoints = false,
    String? player,
    List<String>? players,
    bool clearPlayer = false,
    String? note,
    bool clearNote = false,
  }) => Candidate(
    id: id,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    eventMs: eventMs,
    defaultStartMs: defaultStartMs ?? this.defaultStartMs,
    defaultEndMs: defaultEndMs ?? this.defaultEndMs,
    rangeEdited:
        rangeEdited ??
        ((startMs != null || endMs != null) ? true : this.rangeEdited),
    confidence: confidence,
    selection: selection ?? this.selection,
    reviewed: reviewed ?? this.reviewed,
    nonShotAt: clearNonShotAt ? null : (nonShotAt ?? this.nonShotAt),
    priorSelection: clearPriorSelection
        ? null
        : (priorSelection ?? this.priorSelection),
    shotPoints: clearShotPoints ? null : (shotPoints ?? this.shotPoints),
    player: clearPlayer ? null : (players != null ? (players.isEmpty ? null : players.first) : (player ?? this.player)),
    players: clearPlayer ? const [] : (players ?? (player != null ? [player] : effectivePlayers)),
    note: clearNote ? null : (note ?? this.note),
    trajectoryScore: trajectoryScore,
    crossingScore: crossingScore,
    netScore: netScore,
    netMotionScore: netMotionScore,
    netInsideMotionScore: netInsideMotionScore,
    netSequenceScore: netSequenceScore,
    predictionScore: predictionScore,
    predictionFitR2: predictionFitR2,
    predictionLandingCenter: predictionLandingCenter,
    predictionPointCount: predictionPointCount,
    predictionReview: predictionReview,
    compositeScore: compositeScore,
    trajectory: trajectory,
    trackId: trackId,
    abovePoint: abovePoint,
    belowPoint: belowPoint,
    crossingPoint: crossingPoint,
    predictedLandingPoint: predictedLandingPoint,
    reason: reason,
    verdict: verdict,
    completeCrossing: completeCrossing,
    rebound: rebound,
    lateralExit: lateralExit,
    postCrossingLateralRecovery: postCrossingLateralRecovery,
    postCrossingPoints: postCrossingPoints,
    ballPersistence: ballPersistence,
    netSignalAvailable: netSignalAvailable,
    netSupport: netSupport,
    netNoMotion: netNoMotion,
    netLowerPeak: netLowerPeak,
    netBelowPeak: netBelowPeak,
    autoExportEligible: autoExportEligible,
    decisionTimeMs: decisionTimeMs,
    algorithmVersion: algorithmVersion,
    evidenceSource: evidenceSource,
    signals: signals,
    gates: gates,
    verification: verification,
    rimCheck: rimCheck,
    trajectoryRim: trajectoryRim,
    analysisMode: analysisMode,
  );

  Duration get duration => Duration(milliseconds: endMs - startMs);

  String get displayTime {
    final seconds = eventMs ~/ 1000;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    if (trackId != null) 'track_id': trackId,
    'start_ms': startMs,
    'end_ms': endMs,
    'event_ms': eventMs,
    if (defaultStartMs != null) 'default_start_ms': defaultStartMs,
    if (defaultEndMs != null) 'default_end_ms': defaultEndMs,
    if (rangeEdited) 'range_edited': true,
    'confidence': confidence,
    // 非投篮项的 selection 固定写 excluded：旧版读到未知值会回落成 included。
    'selection': (isNonShot ? CandidateSelection.excluded : selection).name,
    if (isNonShot) ...{
      'non_shot_at': nonShotAt!.toUtc().toIso8601String(),
      'prior_selection': (priorSelection ?? selection).name,
    },
    if (shotPoints != null) 'shot_points': shotPoints,
    if (reviewed) 'reviewed': true,
    if (effectivePlayers.isNotEmpty) 'player': effectivePlayers.first,
    'players': effectivePlayers,
    if (note != null) 'note': note,
    if (trajectoryScore != null) 'trajectory_score': trajectoryScore,
    if (crossingScore != null) 'crossing_score': crossingScore,
    if (netScore != null) 'net_score': netScore,
    if (netMotionScore != null) 'net_motion_score': netMotionScore,
    if (netInsideMotionScore != null)
      'net_inside_motion_score': netInsideMotionScore,
    if (netSequenceScore != null) 'net_sequence_score': netSequenceScore,
    if (predictionScore != null) 'prediction_score': predictionScore,
    if (predictionFitR2 != null) 'prediction_fit_r2': predictionFitR2,
    if (predictionLandingCenter != null)
      'prediction_landing_center': predictionLandingCenter,
    if (predictionPointCount != null)
      'prediction_point_count': predictionPointCount,
    if (predictionReview) 'prediction_review': true,
    if (compositeScore != null) 'composite_score': compositeScore,
    if (trajectory.isNotEmpty)
      'trajectory': trajectory.map((point) => point.toJson()).toList(),
    if (abovePoint != null) 'above': abovePoint!.toJson(),
    if (belowPoint != null) 'below': belowPoint!.toJson(),
    if (crossingPoint != null) 'crossing': crossingPoint!.toJson(),
    if (predictedLandingPoint != null)
      'prediction': {
        'landing_x': predictedLandingPoint!.x,
        'landing_y': predictedLandingPoint!.y,
        'x': predictedLandingPoint!.x,
        'y': predictedLandingPoint!.y,
        if (predictionScore != null) 'predict_score': predictionScore,
        if (predictionFitR2 != null) 'fit_r2': predictionFitR2,
        if (predictionLandingCenter != null)
          'landing_center': predictionLandingCenter,
        if (predictionPointCount != null) 'point_count': predictionPointCount,
      },
    if (reason != null) 'reason': reason,
    if (verdict != null) 'verdict': verdict,
    if (completeCrossing != null) 'complete_crossing': completeCrossing,
    if (rebound != null) 'rebound': rebound,
    if (lateralExit != null) 'lateral_exit': lateralExit,
    if (postCrossingLateralRecovery != null)
      'post_crossing_lateral_recovery': postCrossingLateralRecovery,
    if (postCrossingPoints != null) 'post_crossing_points': postCrossingPoints,
    if (ballPersistence != null) 'ball_persistence': ballPersistence,
    if (netSignalAvailable != null) 'net_signal_available': netSignalAvailable,
    if (netSupport != null) 'net_support': netSupport,
    if (netNoMotion != null) 'net_no_motion': netNoMotion,
    if (netLowerPeak != null) 'net_lower_peak': netLowerPeak,
    if (netBelowPeak != null) 'net_below_peak': netBelowPeak,
    if (autoExportEligible != null) 'auto_export_eligible': autoExportEligible,
    if (decisionTimeMs != null) 'decision_time_ms': decisionTimeMs,
    if (algorithmVersion != null) 'algorithm_version': algorithmVersion,
    if (evidenceSource != null) 'evidence_source': evidenceSource,
    if (signals != null) 'signals': signals,
    if (gates != null) 'gates': gates,
    if (verification != null) 'verification': verification,
    if (rimCheck != null) 'rim_check': rimCheck,
    if (trajectoryRim != null) 'trajectory_rim': trajectoryRim,
    if (analysisMode != null) 'analysis_mode': analysisMode,
  };

  factory Candidate.fromJson(Map<String, dynamic> json) {
    final evidence = json['evidence'] is Map
        ? (json['evidence'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final overlay = json['overlay'] is Map
        ? (json['overlay'] as Map).cast<String, dynamic>()
        : evidence['overlay'] is Map
        ? (evidence['overlay'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final rawTrack = json['trajectory'];
    final trajectoryValue = rawTrack is List
        ? rawTrack
        : overlay['trajectory'] ?? evidence['trajectory'];
    final trajectoryRim = _dynamicMap(json['trajectory_rim']);
    // The display decoder accepts incomplete points. They cannot establish
    // that an entire track stayed away from the rim.
    final validTrack =
        trajectoryRim != null &&
        rawTrack is List &&
        rawTrack.every(
          (point) => point is Map && point['x'] is num && point['y'] is num,
        );
    final analysisMode = json['analysis_mode'];
    final crossingValue =
        json['crossing'] ?? overlay['crossing'] ?? evidence['crossing'];
    final rawPrediction = json['prediction'];
    final predictionValue =
        rawPrediction is Map &&
            (rawPrediction['landing_x'] != null ||
                rawPrediction['x'] != null ||
                rawPrediction['landing_y'] != null)
        ? rawPrediction
        : overlay['prediction'] ?? evidence['prediction'];
    final suggestion = evidence['review_reason_suggestion'];
    final reasonValue =
        json['reason'] ?? (suggestion is Map ? suggestion['primary'] : null);
    final startMs = _intValue(json['start_ms'] ?? json['review_start_ms']);
    final endMs = _intValue(json['end_ms'] ?? json['review_end_ms']);
    final defaultStartMs = json['default_start_ms'] is num
        ? _intValue(json['default_start_ms'])
        : startMs;
    final defaultEndMs = json['default_end_ms'] is num
        ? _intValue(json['default_end_ms'])
        : endMs;
    final players = json['players'] is List
        ? (json['players'] as List).whereType<String>().toSet().toList()
        : [if (json['player'] is String) json['player'] as String];
    return Candidate(
      id: json['id'] as String? ?? 'candidate',
      trackId: json['track_id'] is num ? _intValue(json['track_id']) : null,
      startMs: startMs,
      endMs: endMs,
      eventMs: _intValue(json['event_ms'] ?? json['event_time_ms']),
      defaultStartMs: defaultStartMs,
      defaultEndMs: defaultEndMs,
      rangeEdited:
          json['range_edited'] == true ||
          startMs != defaultStartMs ||
          endMs != defaultEndMs,
      confidence: _scoreValue(json['confidence']),
      selection: CandidateSelection.values.firstWhere(
        (value) => value.name == json['selection'],
        orElse: () => CandidateSelection.included,
      ),
      reviewed: json['reviewed'] == true,
      nonShotAt: json['non_shot_at'] is String
          ? DateTime.tryParse(json['non_shot_at'] as String)
          : null,
      priorSelection: CandidateSelection.values
          .where((value) => value.name == json['prior_selection'])
          .firstOrNull,
      shotPoints: switch (json['shot_points']) {
        final int value when value >= 1 && value <= 3 => value,
        _ => null,
      },
      player: players.isEmpty ? null : players.first,
      players: players,
      note: json['note'] as String?,
      trajectoryScore: _scoreValueOrNull(
        json['trajectory_score'] ??
            (json['trajectory'] is Map
                ? (json['trajectory'] as Map)['trajectory_score']
                : null),
      ),
      crossingScore: _scoreValueOrNull(json['crossing_score']),
      netScore: _scoreValueOrNull(
        json['net_score'] ??
            (json['signals'] is Map
                ? (json['signals'] as Map)['net_score']
                : null),
      ),
      netMotionScore: _scoreValueOrNull(
        json['net_motion_score'] ??
            (json['signals'] is Map
                ? (json['signals'] as Map)['net_motion_score']
                : null),
      ),
      netInsideMotionScore: _scoreValueOrNull(
        json['net_inside_motion_score'] ??
            (json['signals'] is Map
                ? (json['signals'] as Map)['net_inside_motion_score']
                : null),
      ),
      netSequenceScore: _scoreValueOrNull(
        json['net_sequence_score'] ??
            (json['signals'] is Map
                ? (json['signals'] as Map)['net_sequence_score']
                : null),
      ),
      predictionScore: _scoreValueOrNull(
        json['prediction_score'] ??
            (rawPrediction is Map ? rawPrediction['predict_score'] : null) ??
            (predictionValue is Map ? predictionValue['predict_score'] : null),
      ),
      predictionFitR2: _scoreValueOrNull(
        json['prediction_fit_r2'] ??
            (rawPrediction is Map ? rawPrediction['fit_r2'] : null) ??
            (predictionValue is Map ? predictionValue['fit_r2'] : null),
      ),
      predictionLandingCenter: _scoreValueOrNull(
        json['prediction_landing_center'] ??
            (rawPrediction is Map ? rawPrediction['landing_center'] : null) ??
            (predictionValue is Map ? predictionValue['landing_center'] : null),
      ),
      predictionPointCount:
          predictionValue is Map && predictionValue['point_count'] is num
          ? _intValue(predictionValue['point_count'])
          : json['prediction_point_count'] is num
          ? _intValue(json['prediction_point_count'])
          : null,
      predictionReview:
          json['prediction_review'] == true ||
          (json['gates'] is Map &&
              (json['gates'] as Map)['prediction_review'] == true),
      compositeScore: _scoreValueOrNull(json['composite_score']),
      trajectory: _pointList(trajectoryValue),
      abovePoint: _pointValue(
        json['above'] ?? overlay['above'] ?? evidence['above'],
      ),
      belowPoint: _pointValue(
        json['below'] ?? overlay['below'] ?? evidence['below'],
      ),
      crossingPoint: _pointValue(crossingValue),
      predictedLandingPoint: _pointValue(predictionValue),
      reason: reasonValue as String? ?? evidence['reason'] as String?,
      verdict: json['verdict'] as String? ?? evidence['verdict'] as String?,
      completeCrossing: _boolValue(
        json['complete_crossing'] ?? evidence['complete_crossing'],
      ),
      rebound: _boolValue(json['rebound'] ?? evidence['rebound']),
      lateralExit: _boolValue(json['lateral_exit'] ?? evidence['lateral_exit']),
      postCrossingLateralRecovery: _boolValue(
        json['post_crossing_lateral_recovery'] ??
            evidence['post_crossing_lateral_recovery'],
      ),
      postCrossingPoints: json['post_crossing_points'] is num
          ? _intValue(json['post_crossing_points'])
          : evidence['post_crossing_points'] is num
          ? _intValue(evidence['post_crossing_points'])
          : null,
      ballPersistence: _scoreValueOrNull(
        json['ball_persistence'] ?? evidence['ball_persistence'],
      ),
      netSignalAvailable: _boolValue(
        json['net_signal_available'] ?? evidence['net_signal_available'],
      ),
      netSupport: _boolValue(json['net_support'] ?? evidence['net_support']),
      netNoMotion: _boolValue(
        json['net_no_motion'] ?? evidence['net_no_motion'],
      ),
      netLowerPeak: _scoreValueOrNull(
        json['net_lower_peak'] ?? evidence['net_lower_peak'],
      ),
      netBelowPeak: _scoreValueOrNull(
        json['net_below_peak'] ?? evidence['net_below_peak'],
      ),
      autoExportEligible: _boolValue(
        json['auto_export_eligible'] ?? evidence['auto_export_eligible'],
      ),
      decisionTimeMs: json['decision_time_ms'] is num
          ? _intValue(json['decision_time_ms'])
          : null,
      algorithmVersion:
          json['algorithm_version'] as String? ??
          evidence['algorithm_version'] as String?,
      evidenceSource:
          json['evidence_source'] as String? ??
          evidence['analysis_source'] as String?,
      signals: _dynamicMap(json['signals']),
      gates: _dynamicMap(json['gates']),
      verification: _dynamicMap(json['verification']),
      rimCheck: _dynamicMap(json['rim_check']),
      trajectoryRim: validTrack ? trajectoryRim : null,
      analysisMode: analysisMode is String ? analysisMode : null,
    );
  }
}

int _intValue(Object? value) => value is num ? value.toInt() : 0;

double _scoreValue(Object? value) => _scoreValueOrNull(value) ?? 0;

double? _scoreValueOrNull(Object? value) {
  if (value is num) return value.toDouble();
  if (value is! String) return null;
  return switch (value.toLowerCase()) {
    'high' => .85,
    'medium' => .6,
    'low' => .3,
    _ => double.tryParse(value),
  };
}

bool? _boolValue(Object? value) {
  if (value is bool) return value;
  if (value is String) {
    return switch (value.toLowerCase()) {
      'true' || 'yes' || 'made' => true,
      'false' || 'no' || 'missed' => false,
      _ => null,
    };
  }
  return null;
}

EvidencePoint? _pointValue(Object? value) {
  if (value is! Map) return null;
  return EvidencePoint.fromJson(value.cast<String, dynamic>());
}

List<EvidencePoint> _pointList(Object? value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .where(
        (item) =>
            (item['x'] == null || item['x'] is num) &&
            (item['y'] == null || item['y'] is num),
      )
      .map((item) => EvidencePoint.fromJson(item.cast<String, dynamic>()))
      .toList();
}

@immutable
class ClipSettings {
  const ClipSettings({this.beforeSeconds = 3, this.afterSeconds = 1});

  final int beforeSeconds;
  final int afterSeconds;

  Map<String, dynamic> toJson() => {
    'before_seconds': beforeSeconds,
    'after_seconds': afterSeconds,
  };

  factory ClipSettings.fromJson(Map<String, dynamic> json) => ClipSettings(
    beforeSeconds: (json['before_seconds'] as num?)?.toInt() ?? 3,
    afterSeconds: (json['after_seconds'] as num?)?.toInt() ?? 1,
  );
}

@immutable
class AnalysisSettings {
  const AnalysisSettings({
    this.mode = AnalysisMode.standard,
    this.clip = const ClipSettings(),
    this.startMs = 0,
    this.endMs,
    this.sampleFps,
    this.confidenceThreshold = 0.10,
    this.modelSize,
    this.inferenceBatchSize = 4,
  });

  final AnalysisMode mode;
  final ClipSettings clip;
  final int startMs;
  final int? endMs;

  /// Sampling rate used by the mobile runtime. When omitted, it follows the
  /// selected mode so old project files keep their previous behavior.
  final double? sampleFps;
  final double confidenceThreshold;

  /// ONNX input size. The bundled mobile model is 640; keep this explicit in
  /// the project schema so a future model cannot silently change results.
  final int? modelSize;
  final int inferenceBatchSize;

  int get proxyWidth => mode == AnalysisMode.highQuality ? 960 : 640;
  int get proxyHeight => mode == AnalysisMode.highQuality ? 720 : 480;
  // This is the candidate-window refinement rate. Keep the user's value so a
  // mobile project can trade sampling cost for speed explicitly.
  double get proxyFps => sampleFps ?? 10;
  double get analysisFps => proxyFps;
  int get modelInputSize => modelSize ?? 640;
  String get analysisFpsLabel => analysisFps == analysisFps.roundToDouble()
      ? analysisFps.toInt().toString()
      : analysisFps.toStringAsFixed(1);

  AnalysisSettings copyWith({
    AnalysisMode? mode,
    ClipSettings? clip,
    int? startMs,
    int? endMs,
    double? sampleFps,
    double? confidenceThreshold,
    int? modelSize,
    int? inferenceBatchSize,
  }) => AnalysisSettings(
    mode: mode ?? this.mode,
    clip: clip ?? this.clip,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    sampleFps: sampleFps ?? this.sampleFps,
    confidenceThreshold: confidenceThreshold ?? this.confidenceThreshold,
    modelSize: modelSize ?? this.modelSize,
    inferenceBatchSize: inferenceBatchSize ?? this.inferenceBatchSize,
  );

  Map<String, dynamic> toJson() => {
    'mode': mode.name,
    'clip': clip.toJson(),
    'start_ms': startMs,
    if (endMs != null) 'end_ms': endMs,
    'sample_fps': analysisFps,
    'confidence_threshold': confidenceThreshold,
    'model_size': modelInputSize,
    'inference_batch_size': inferenceBatchSize,
  };

  factory AnalysisSettings.fromJson(Map<String, dynamic> json) =>
      AnalysisSettings(
        mode: AnalysisMode.values.firstWhere(
          (value) => value.name == json['mode'],
          orElse: () => AnalysisMode.standard,
        ),
        clip: ClipSettings.fromJson(
          (json['clip'] as Map?)?.cast<String, dynamic>() ?? {},
        ),
        startMs: (json['start_ms'] as num?)?.toInt() ?? 0,
        endMs: (json['end_ms'] as num?)?.toInt(),
        sampleFps: (json['sample_fps'] as num?)?.toDouble(),
        confidenceThreshold:
            (json['confidence_threshold'] as num?)?.toDouble() ?? 0.10,
        modelSize: (json['model_size'] as num?)?.toInt(),
        inferenceBatchSize:
            (json['inference_batch_size'] as num?)?.toInt() ?? 4,
      );
}

@immutable
class ProjectSnapshot {
  const ProjectSnapshot({
    required this.id,
    required this.name,
    required this.video,
    this.hoopRoi,
    this.rimRoi,
    this.netRoi,
    this.settings = const AnalysisSettings(),
    this.candidates = const [],
    this.players = const [],
    this.tierRuleVersion = 'r2-v1',
    this.lastAnalysisDurationMs,
    this.lastAnalysisAt,
    this.lastAnalysisStatus,
    this.lastAnalysisProgressPercent,
    this.lastAnalysisMessage,
    this.lastExportDurationMs,
    this.exportHistory = const [],
  });

  final String id;
  final String name;
  final VideoInfo? video;
  final Roi? hoopRoi;

  /// Tight physical rim geometry; `hoopRoi` is the larger ball-search area.
  final Roi? rimRoi;
  final Roi? netRoi;
  final AnalysisSettings settings;
  final List<Candidate> candidates;
  final List<String> players;
  final String tierRuleVersion;
  final int? lastAnalysisDurationMs;
  final DateTime? lastAnalysisAt;
  final String? lastAnalysisStatus;
  final int? lastAnalysisProgressPercent;
  final String? lastAnalysisMessage;
  final int? lastExportDurationMs;
  final List<ExportHistoryEntry> exportHistory;

  int get includedCount => candidates
      .where(
        (candidate) =>
            !candidate.isNonShot &&
            candidate.selection == CandidateSelection.included,
      )
      .length;

  int get excludedCount => candidates
      .where(
        (candidate) =>
            !candidate.isNonShot &&
            candidate.selection == CandidateSelection.excluded,
      )
      .length;

  ProjectSnapshot copyWith({
    String? id,
    String? name,
    VideoInfo? video,
    bool clearVideo = false,
    Roi? hoopRoi,
    Roi? rimRoi,
    Roi? netRoi,
    bool clearHoopRoi = false,
    bool clearRimRoi = false,
    bool clearNetRoi = false,
    AnalysisSettings? settings,
    List<Candidate>? candidates,
    List<String>? players,
    String? tierRuleVersion,
    int? lastAnalysisDurationMs,
    DateTime? lastAnalysisAt,
    String? lastAnalysisStatus,
    int? lastAnalysisProgressPercent,
    String? lastAnalysisMessage,
    bool clearLastAnalysis = false,
    int? lastExportDurationMs,
    List<ExportHistoryEntry>? exportHistory,
  }) => ProjectSnapshot(
    id: id ?? this.id,
    name: name ?? this.name,
    video: clearVideo ? null : (video ?? this.video),
    hoopRoi: clearHoopRoi ? null : (hoopRoi ?? this.hoopRoi),
    rimRoi: clearRimRoi ? null : (rimRoi ?? this.rimRoi),
    netRoi: clearNetRoi ? null : (netRoi ?? this.netRoi),
    settings: settings ?? this.settings,
    candidates: candidates ?? this.candidates,
    players: players ?? this.players,
    tierRuleVersion: tierRuleVersion ?? this.tierRuleVersion,
    lastAnalysisDurationMs: clearLastAnalysis
        ? null
        : (lastAnalysisDurationMs ?? this.lastAnalysisDurationMs),
    lastAnalysisAt: clearLastAnalysis
        ? null
        : (lastAnalysisAt ?? this.lastAnalysisAt),
    lastAnalysisStatus: clearLastAnalysis
        ? null
        : (lastAnalysisStatus ?? this.lastAnalysisStatus),
    lastAnalysisProgressPercent: clearLastAnalysis
        ? null
        : (lastAnalysisProgressPercent ?? this.lastAnalysisProgressPercent),
    lastAnalysisMessage: clearLastAnalysis
        ? null
        : (lastAnalysisMessage ?? this.lastAnalysisMessage),
    lastExportDurationMs: lastExportDurationMs ?? this.lastExportDurationMs,
    exportHistory: exportHistory ?? this.exportHistory,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (video != null) 'video': video!.toJson(),
    if (hoopRoi != null) 'hoop_roi': hoopRoi!.toJson(),
    if (rimRoi != null) 'rim_roi': rimRoi!.toJson(),
    if (netRoi != null) 'net_roi': netRoi!.toJson(),
    'settings': settings.toJson(),
    'candidates': candidates.map((candidate) => candidate.toJson()).toList(),
    'players': players,
    'tier_rule_version': tierRuleVersion,
    if (lastAnalysisDurationMs != null)
      'last_analysis_duration_ms': lastAnalysisDurationMs,
    if (lastAnalysisAt != null)
      'last_analysis_at': lastAnalysisAt!.toUtc().toIso8601String(),
    if (lastAnalysisStatus != null) 'last_analysis_status': lastAnalysisStatus,
    if (lastAnalysisProgressPercent != null)
      'last_analysis_progress_percent': lastAnalysisProgressPercent,
    if (lastAnalysisMessage != null)
      'last_analysis_message': lastAnalysisMessage,
    if (lastExportDurationMs != null)
      'last_export_duration_ms': lastExportDurationMs,
    if (exportHistory.isNotEmpty)
      'export_history': exportHistory.map((e) => e.toJson()).toList(),
  };

  factory ProjectSnapshot.fromJson(Map<String, dynamic> json) =>
      ProjectSnapshot(
        id: json['id'] as String? ?? 'project',
        name: json['name'] as String? ?? '未命名项目',
        video: _mapValue(json['video'], VideoInfo.fromJson),
        hoopRoi: _mapValue(json['hoop_roi'], Roi.fromJson),
        rimRoi: _mapValue(json['rim_roi'], Roi.fromJson),
        netRoi: _mapValue(json['net_roi'], Roi.fromJson),
        settings: AnalysisSettings.fromJson(
          (json['settings'] as Map?)?.cast<String, dynamic>() ?? {},
        ),
        candidates: ((json['candidates'] as List?) ?? const [])
            .whereType<Map>()
            .map((item) => Candidate.fromJson(item.cast<String, dynamic>()))
            .toList(),
        tierRuleVersion: json['tier_rule_version'] as String? ?? 'r2-v1',
        players: ((json['players'] as List?) ?? const [])
            .whereType<String>()
            .toList(),
        lastAnalysisDurationMs: (json['last_analysis_duration_ms'] as num?)
            ?.toInt(),
        lastAnalysisAt: DateTime.tryParse(
          json['last_analysis_at'] as String? ?? '',
        ),
        lastAnalysisStatus: json['last_analysis_status'] as String?,
        lastAnalysisProgressPercent:
            (json['last_analysis_progress_percent'] as num?)?.toInt(),
        lastAnalysisMessage: json['last_analysis_message'] as String?,
        lastExportDurationMs: (json['last_export_duration_ms'] as num?)
            ?.toInt(),
        exportHistory: ExportHistoryEntry.readList(json['export_history']),
      );
}

TResult? _mapValue<TResult>(
  Object? value,
  TResult Function(Map<String, dynamic>) transform,
) {
  if (value is! Map) return null;
  return transform(value.cast<String, dynamic>());
}

Map<String, dynamic>? _dynamicMap(Object? value) {
  if (value is! Map) return null;
  return value.map((key, value) => MapEntry(key.toString(), value));
}
