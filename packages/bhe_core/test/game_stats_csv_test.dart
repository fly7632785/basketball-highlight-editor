import 'dart:convert';

import 'package:bhe_core/bhe_core.dart';
import 'package:test/test.dart';

GameStatsCsvGroup statsGroup(String name, {double? share}) => GameStatsCsvGroup(
  name: name,
  points: 7,
  overall: const ShotTally(3, 6),
  fieldGoal: const ShotTally(2, 4),
  freeThrow: const ShotTally(1, 2),
  twoPoint: const ShotTally(1, 3),
  threePoint: const ShotTally(1, 1),
  pointShare: share,
);

GameStatsCsvData data({
  String name = '周六野球',
  List<GameStatsCsvGroup>? shooters,
  List<GameStatsCsvGroup> tags = const [],
  List<GameStatsCsvShot> shots = const [],
}) => GameStatsCsvData(
  projectName: name,
  exportedAt: DateTime(2026, 12, 14, 21, 30, 5),
  totalPoints: 18,
  overall: const ShotTally(8, 16),
  fieldGoal: const ShotTally(7, 14),
  freeThrow: const ShotTally(1, 2),
  twoPoint: const ShotTally(4, 8),
  threePoint: const ShotTally(3, 6),
  manualMissed: 5,
  algorithmMissed: 3,
  unreviewedCount: 2,
  manualNonShotCount: 4,
  autoFilteredNonShotCount: 3,
  shooters: shooters ?? [statsGroup('张三', share: .5)],
  tags: tags,
  shots: shots,
);

List<String> lines(String csv) => csv.split('\r\n');

void main() {
  test('bytes start with a UTF-8 BOM and decode back to the same text', () {
    final bytes = encodeGameStatsCsv(data());
    expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
    expect(utf8.decode(bytes.sublist(3)), buildGameStatsCsv(data()));
    expect(utf8.decode(bytes.sublist(3)), contains('张三'));
  });

  test('every line ends with CRLF and blocks are separated by one blank line', () {
    final csv = buildGameStatsCsv(data());
    expect(csv.endsWith('\r\n'), isTrue);
    expect(csv.replaceAll('\r\n', '').contains('\n'), isFalse);
    final rows = lines(csv);
    expect(rows.where((row) => row.startsWith('[')).toList(), [
      '[整场汇总]',
      '[按投篮人统计]',
      '[逐段投篮明细]',
    ]);
    for (final title in ['[按投篮人统计]', '[逐段投篮明细]']) {
      expect(rows[rows.indexOf(title) - 1], '');
    }
  });

  test('summary row matches its header and uses one-decimal percentages', () {
    final rows = lines(buildGameStatsCsv(data()));
    final header = rows[rows.indexOf('[整场汇总]') + 1].split(',');
    final values = rows[rows.indexOf('[整场汇总]') + 2].split(',');
    expect(values.length, header.length);
    final byName = Map.fromIterables(header, values);
    expect(byName['项目名称'], '周六野球');
    expect(byName['导出时间'], '2026-12-14 21:30:05');
    expect(byName['总得分'], '18');
    expect(byName['有效出手'], '16');
    expect(byName['总命中'], '8');
    expect(byName['总未进'], '8');
    expect(byName['其中手动判未进'], '5');
    expect(byName['其中算法判未进'], '3');
    expect(byName['总命中率'], '50.0%');
    expect(byName['运动战命中率'], '50.0%');
    expect(byName['1分命中率'], '50.0%');
    expect(byName['3分命中率'], '50.0%');
    expect(byName['未审疑似(未计入)'], '2');
    expect(byName['手动标非投篮(未计入)'], '4');
    expect(byName['未近筐自动过滤(未计入)'], '3');
  });

  test('no attempts leave rates empty instead of 0% or 100%', () {
    final empty = GameStatsCsvData(
      projectName: 'x',
      exportedAt: DateTime(2026, 12, 14),
      totalPoints: 0,
      overall: ShotTally.zero,
      fieldGoal: ShotTally.zero,
      freeThrow: ShotTally.zero,
      twoPoint: ShotTally.zero,
      threePoint: ShotTally.zero,
      manualMissed: 0,
      algorithmMissed: 0,
      unreviewedCount: 9,
      manualNonShotCount: 0,
      autoFilteredNonShotCount: 0,
    );
    final rows = lines(buildGameStatsCsv(empty));
    final values = rows[2].split(',');
    expect(values[8], '');
    expect(values[9], '');
    expect(values.where((value) => value.contains('%')), isEmpty);
    expect(ShotTally.zero.rate, isNull);
  });

  test('shooter block carries field goal rate and point share, tag block only with tags', () {
    final without = buildGameStatsCsv(data());
    expect(without.contains('[按标签统计]'), isFalse);
    final csv = buildGameStatsCsv(
      data(tags: [statsGroup('快攻')], shooters: [statsGroup('张三', share: .389)]),
    );
    final rows = lines(csv);
    final shooterHeader = rows[rows.indexOf('[按投篮人统计]') + 1].split(',');
    expect(shooterHeader.sublist(0, 7), ['投篮人', '得分', '命中', '出手', '命中率', '运动战命中率', '得分占比']);
    final shooter = rows[rows.indexOf('[按投篮人统计]') + 2].split(',');
    expect(shooter.length, shooterHeader.length);
    expect(shooter[4], '50.0%');
    expect(shooter[5], '50.0%');
    expect(shooter[6], '38.9%');
    final tagStart = rows.indexOf('[按标签统计]');
    expect(rows[tagStart + 1], contains('多标签'));
    final tagHeader = rows[tagStart + 2].split(',');
    expect(tagHeader.first, '标签');
    expect(tagHeader.contains('得分占比'), isFalse);
    expect(rows[tagStart + 3].split(',').length, tagHeader.length);
  });

  test('shooter block is skipped when there are no shooter rows', () {
    final zh = buildGameStatsCsv(data(shooters: const []));
    expect(zh.contains('[按投篮人统计]'), isFalse);
    expect(zh.contains('投篮人,得分'), isFalse);
    expect(zh, contains('[整场汇总]'));
    expect(zh, contains('[逐段投篮明细]'));
    final en = buildGameStatsCsv(data(shooters: const []), english: true);
    expect(en.contains('[Shooter Breakdown]'), isFalse);
    // 区块之间仍然只隔一个空行。
    expect(zh.contains('\r\n\r\n\r\n'), isFalse);
  });

  test('shot log lists only the rows it is given, with clock times and sources', () {
    final csv = buildGameStatsCsv(
      data(
        shots: const [
          GameStatsCsvShot(
            index: 1,
            segment: 1,
            eventMs: 42500,
            startMs: 39500,
            endMs: 43500,
            made: true,
            source: GameStatsDecisionSource.user,
            points: 3,
            shooter: '张三',
            tags: ['张三', '快攻'],
            note: '底角三分',
          ),
          GameStatsCsvShot(
            index: 2,
            eventMs: 78200,
            startMs: 75200,
            endMs: 79200,
            made: false,
            source: GameStatsDecisionSource.algorithm,
            points: 2,
          ),
        ],
      ),
    );
    final rows = lines(csv);
    final start = rows.indexOf('[逐段投篮明细]');
    expect(rows[start + 1], '序号,视频段,事件时间,片段开始,片段结束,结果,判定来源,分值,投篮人,标签,备注');
    expect(rows[start + 2], '1,1,00:42.5,00:39.5,00:43.5,进球,人工,3,张三,张三;快攻,底角三分');
    expect(rows[start + 3], '2,,01:18.2,01:15.2,01:19.2,未进,算法,2,,,');
  });

  test('English locale writes English headers only', () {
    final csv = buildGameStatsCsv(
      data(
        tags: [statsGroup('Fast break')],
        shots: const [
          GameStatsCsvShot(
            index: 1,
            eventMs: 1000,
            startMs: 0,
            endMs: 2000,
            made: true,
            source: GameStatsDecisionSource.user,
            points: 2,
          ),
        ],
      ),
      english: true,
    );
    expect(RegExp(r'[\u4e00-\u9fff]').hasMatch(csv.replaceAll('周六野球', '').replaceAll('张三', '')), isFalse);
    expect(csv, contains('[Game Summary]'));
    expect(csv, contains('[Shooter Breakdown]'));
    expect(csv, contains('[Tag Breakdown]'));
    expect(csv, contains('[Shot Log]'));
    expect(csv, contains(',Made,User,2,'));
  });

  group('escapeCsvCell', () {
    test('quotes commas, quotes, line breaks and edge spaces per RFC 4180', () {
      expect(escapeCsvCell('张"三",队长'), '"张""三"",队长"');
      expect(escapeCsvCell('a\nb'), '"a\nb"');
      expect(escapeCsvCell(' a'), '" a"');
      expect(escapeCsvCell('plain'), 'plain');
      expect(escapeCsvCell(null), '');
      expect(escapeCsvCell(12), '12');
    });

    test('prefixes formula triggers in user text only', () {
      for (final value in ['=1+1', '+1', '-1', '@老王', '\tx', '\rx', '  =SUM(A1)']) {
        expect(escapeCsvCell(value, userText: true).replaceAll('"', ''), startsWith("'"));
      }
      expect(escapeCsvCell('=1+1', userText: true), "'=1+1");
      expect(escapeCsvCell('=1+1'), '=1+1');
      expect(escapeCsvCell('正常', userText: true), '正常');
      expect(escapeCsvCell("=CMD|' /C calc'!A0", userText: true), "'=CMD|' /C calc'!A0");
    });

    test('user text lands escaped in project name, shooter, tags and note', () {
      final csv = buildGameStatsCsv(
        data(
          name: '=HYPERLINK("x")',
          shooters: [statsGroup('@老王')],
          shots: const [
            GameStatsCsvShot(
              index: 1,
              eventMs: 0,
              startMs: 0,
              endMs: 1000,
              made: true,
              source: GameStatsDecisionSource.user,
              points: 2,
              shooter: '+张',
              tags: ['-快攻'],
              note: '=1+1',
            ),
          ],
        ),
      );
      expect(csv, contains('"\'=HYPERLINK(""x"")"'));
      expect(csv, contains("\r\n'@老王,"));
      expect(csv, contains(",'+张,'-快攻,'=1+1\r\n"));
    });
  });
}
