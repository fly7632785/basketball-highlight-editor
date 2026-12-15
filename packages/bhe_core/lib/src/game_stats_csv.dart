import 'dart:convert';
import 'dart:typed_data';

/// 一组命中数 / 出手数。
class ShotTally {
  const ShotTally(this.made, this.attempts);
  static const zero = ShotTally(0, 0);

  final int made;
  final int attempts;

  /// 没有出手时是 null，界面和 CSV 都留空，不写 0% 或 100%。
  double? get rate => attempts == 0 ? null : made / attempts;
}

/// 按投篮人或按标签汇总的一行。
class GameStatsCsvGroup {
  const GameStatsCsvGroup({
    required this.name,
    required this.points,
    required this.overall,
    required this.fieldGoal,
    required this.freeThrow,
    required this.twoPoint,
    required this.threePoint,
    this.pointShare,
  });

  final String name;
  final int points;
  final ShotTally overall;

  /// 不含 1 分罚球的命中。
  final ShotTally fieldGoal;
  final ShotTally freeThrow;

  /// 未单独标分的出手默认算 2 分。
  final ShotTally twoPoint;
  final ShotTally threePoint;

  /// 占整场总得分的比例；只有按投篮人（单选闭合）时才有意义。
  final double? pointShare;
}

enum GameStatsDecisionSource { user, algorithm }

/// 逐段明细的一行，只放有效出手（进球与未进）。
class GameStatsCsvShot {
  const GameStatsCsvShot({
    required this.index,
    required this.eventMs,
    required this.startMs,
    required this.endMs,
    required this.made,
    required this.source,
    required this.points,
    this.segment,
    this.shooter,
    this.tags = const [],
    this.note,
  });

  final int index;
  final int? segment;
  final int eventMs;
  final int startMs;
  final int endMs;
  final bool made;
  final GameStatsDecisionSource source;

  /// 已按默认 2 分换算后的分值。
  final int points;
  final String? shooter;
  final List<String> tags;
  final String? note;
}

class GameStatsCsvData {
  const GameStatsCsvData({
    required this.projectName,
    required this.exportedAt,
    required this.totalPoints,
    required this.overall,
    required this.fieldGoal,
    required this.freeThrow,
    required this.twoPoint,
    required this.threePoint,
    required this.manualMissed,
    required this.algorithmMissed,
    required this.unreviewedCount,
    required this.manualNonShotCount,
    required this.autoFilteredNonShotCount,
    this.unassignedMissedCount = 0,
    this.shooters = const [],
    this.tags = const [],
    this.shots = const [],
  });

  final String projectName;
  final DateTime exportedAt;
  final int totalPoints;
  final ShotTally overall;
  final ShotTally fieldGoal;
  final ShotTally freeThrow;
  final ShotTally twoPoint;
  final ShotTally threePoint;
  final int manualMissed;
  final int algorithmMissed;
  final int unreviewedCount;
  final int manualNonShotCount;
  final int autoFilteredNonShotCount;
  final int unassignedMissedCount;
  final List<GameStatsCsvGroup> shooters;
  final List<GameStatsCsvGroup> tags;
  final List<GameStatsCsvShot> shots;
}

const _bom = [0xEF, 0xBB, 0xBF];
const _lineBreak = '\r\n';

/// 带 BOM 的 UTF-8 字节，Excel、WPS 直接打开不乱码。
Uint8List encodeGameStatsCsv(GameStatsCsvData data, {bool english = false}) =>
    Uint8List.fromList([
      ..._bom,
      ...utf8.encode(buildGameStatsCsv(data, english: english)),
    ]);

String buildGameStatsCsv(GameStatsCsvData data, {bool english = false}) {
  final text = _Labels(english);
  final blocks = <List<List<String>>>[
    [
      [text.summaryTitle],
      text.summaryHeader,
      [
        escapeCsvCell(data.projectName, userText: true),
        _timestamp(data.exportedAt),
        '${data.totalPoints}',
        '${data.overall.attempts}',
        '${data.overall.made}',
        '${data.overall.attempts - data.overall.made}',
        '${data.manualMissed}',
        '${data.algorithmMissed}',
        _percent(data.overall),
        _percent(data.fieldGoal),
        ..._tallyCells(data.freeThrow),
        ..._tallyCells(data.twoPoint),
        ..._tallyCells(data.threePoint),
        '${data.unreviewedCount}',
        '${data.manualNonShotCount}',
        '${data.autoFilteredNonShotCount}',
      ],
      [escapeCsvCell(text.defaultTwoNote)],
      if (data.shooters.isNotEmpty && data.unassignedMissedCount > 0)
        [escapeCsvCell(text.unassignedMissNote)],
    ],
    if (data.shooters.isNotEmpty)
      [
        [text.shooterTitle],
        text.groupHeader(text.shooterColumn, shooter: true),
        for (final group in data.shooters) _groupRow(group, shooter: true),
      ],
    if (data.tags.isNotEmpty)
      [
        [text.tagTitle],
        [escapeCsvCell(text.tagNote)],
        text.groupHeader(text.tagColumn, shooter: false),
        for (final group in data.tags) _groupRow(group, shooter: false),
      ],
    [
      [text.shotTitle],
      text.shotHeader,
      for (final shot in data.shots) _shotRow(shot, text),
    ],
  ];
  final buffer = StringBuffer();
  for (var index = 0; index < blocks.length; index++) {
    if (index > 0) buffer.write(_lineBreak);
    for (final row in blocks[index]) {
      buffer
        ..write(row.join(','))
        ..write(_lineBreak);
    }
  }
  return buffer.toString();
}

/// 单个单元格：先挡公式注入，再按 RFC 4180 加引号。
///
/// [userText] 是用户输入或外部文件名的列（项目名、球员名、标签、备注），
/// 以 `= + - @` 或制表、回车开头时在最前面补一个 `'`，让表格软件按文本显示。
String escapeCsvCell(Object? value, {bool userText = false}) {
  var text = value?.toString() ?? '';
  if (userText) {
    final first = text.replaceFirst(RegExp(r'^ +'), '');
    if (first.isNotEmpty && const ['=', '+', '-', '@', '\t', '\r'].contains(first[0])) {
      text = "'$text";
    }
  }
  final needsQuote =
      text.contains(',') ||
      text.contains('"') ||
      text.contains('\n') ||
      text.contains('\r') ||
      text.startsWith(' ') ||
      text.endsWith(' ');
  return needsQuote ? '"${text.replaceAll('"', '""')}"' : text;
}

String _percent(ShotTally tally) {
  final rate = tally.rate;
  return rate == null ? '' : '${(rate * 100).toStringAsFixed(1)}%';
}

List<String> _tallyCells(ShotTally tally) => [
  '${tally.made}',
  '${tally.attempts}',
  _percent(tally),
];

List<String> _groupRow(GameStatsCsvGroup group, {required bool shooter}) => [
  escapeCsvCell(group.name, userText: true),
  '${group.points}',
  '${group.overall.made}',
  '${group.overall.attempts}',
  _percent(group.overall),
  _percent(group.fieldGoal),
  if (shooter)
    group.pointShare == null
        ? ''
        : '${(group.pointShare! * 100).toStringAsFixed(1)}%',
  ..._tallyCells(group.freeThrow),
  ..._tallyCells(group.twoPoint),
  ..._tallyCells(group.threePoint),
];

List<String> _shotRow(GameStatsCsvShot shot, _Labels text) => [
  '${shot.index}',
  shot.segment == null ? '' : '${shot.segment}',
  _clock(shot.eventMs),
  _clock(shot.startMs),
  _clock(shot.endMs),
  shot.made ? text.made : text.missed,
  shot.source == GameStatsDecisionSource.user ? text.byUser : text.byAlgorithm,
  '${shot.points}',
  escapeCsvCell(shot.shooter, userText: true),
  escapeCsvCell(shot.tags.join(';'), userText: true),
  escapeCsvCell(shot.note, userText: true),
];

String _two(int value) => value.toString().padLeft(2, '0');

String _timestamp(DateTime value) {
  final local = value.toLocal();
  return '${local.year}-${_two(local.month)}-${_two(local.day)} '
      '${_two(local.hour)}:${_two(local.minute)}:${_two(local.second)}';
}

/// mm:ss.s，不足一分钟也补 00。
String _clock(int ms) {
  final clamped = ms < 0 ? 0 : ms;
  final tenths = clamped ~/ 100;
  final seconds = tenths ~/ 10;
  return '${_two(seconds ~/ 60)}:${_two(seconds % 60)}.${tenths % 10}';
}

class _Labels {
  _Labels(this.english);
  final bool english;

  String _pick(String zh, String en) => english ? en : zh;

  String get summaryTitle => _pick('[整场汇总]', '[Game Summary]');
  String get shooterTitle => _pick('[按投篮人统计]', '[Shooter Breakdown]');
  String get tagTitle => _pick('[按标签统计]', '[Tag Breakdown]');
  String get shotTitle => _pick('[逐段投篮明细]', '[Shot Log]');
  String get shooterColumn => _pick('投篮人', 'Shooter');
  String get tagColumn => _pick('标签', 'Tag');
  String get made => _pick('进球', 'Made');
  String get missed => _pick('未进', 'Missed');
  String get byUser => _pick('人工', 'User');
  String get byAlgorithm => _pick('算法', 'Algorithm');
  String get defaultTwoNote => _pick(
    '说明：未单独标 1 分或 3 分的出手默认按 2 分计',
    'Note: shots not marked as 1 or 3 points count as 2 points',
  );
  String get unassignedMissNote => _pick(
    '说明：自动分组默认只认进球，未进片段尚在未归属中，个人命中率需归属未进后才完整',
    'Note: auto shooter grouping covers made shots only; individual hit rates are incomplete while missed shots remain unassigned',
  );
  String get tagNote => _pick(
    '说明：多标签片段分别计入各标签，各行之和不等于整场',
    'Note: a clip with several tags counts once under each tag, so rows do not add up to the game total',
  );

  List<String> get summaryHeader => english
      ? [
          'Project Name', 'Exported At', 'Total Points', 'Attempts', 'Made',
          'Missed', 'Manual Missed', 'Algorithm Missed', 'Hit Rate',
          'Field Goal% (excl. free throws)',
          '1PT Made', '1PT Attempts', '1PT%',
          '2PT Made (default)', '2PT Attempts', '2PT%',
          '3PT Made', '3PT Attempts', '3PT%',
          'Unreviewed (not counted)', 'Marked Non-Shot (not counted)',
          'Auto-filtered Not Near Rim (not counted)',
        ]
      : [
          '项目名称', '导出时间', '总得分', '有效出手', '总命中', '总未进',
          '其中手动判未进', '其中算法判未进', '总命中率', '运动战命中率',
          '1分(罚球)命中', '1分出手', '1分命中率',
          '2分(默认)命中', '2分出手', '2分命中率',
          '3分命中', '3分出手', '3分命中率',
          '未审疑似(未计入)', '手动标非投篮(未计入)', '未近筐自动过滤(未计入)',
        ];

  List<String> groupHeader(String name, {required bool shooter}) => english
      ? [
          name, 'Points', 'Made', 'Attempts', 'Hit Rate', 'Field Goal% (excl. free throws)',
          if (shooter) 'Points Share',
          '1PT Made', '1PT Attempts', '1PT%',
          '2PT Made (default)', '2PT Attempts', '2PT%',
          '3PT Made', '3PT Attempts', '3PT%',
        ]
      : [
          name, '得分', '命中', '出手', '命中率', '运动战命中率',
          if (shooter) '得分占比',
          '1分(罚球)命中', '1分出手', '1分命中率',
          '2分(默认)命中', '2分出手', '2分命中率',
          '3分命中', '3分出手', '3分命中率',
        ];

  List<String> get shotHeader => english
      ? [
          'Index', 'Segment', 'Event Time', 'Clip Start', 'Clip End', 'Result',
          'Decided By', 'Points', 'Shooter', 'Tags', 'Note',
        ]
      : [
          '序号', '视频段', '事件时间', '片段开始', '片段结束', '结果',
          '判定来源', '分值', '投篮人', '标签', '备注',
        ];
}
