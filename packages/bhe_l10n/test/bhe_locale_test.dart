import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bhe_l10n/bhe_l10n.dart';

void main() {
  testWidgets('translates volume and mute copy', (tester) async {
    late BheLocalizations english;
    late BheLocalizations chinese;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: BheLocalizations.localizationsDelegates,
        supportedLocales: BheLocalizations.supportedLocales,
        locale: BheLocale.en,
        home: Builder(
          builder: (context) {
            english = BheLocalizations.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: BheLocalizations.localizationsDelegates,
        supportedLocales: BheLocalizations.supportedLocales,
        locale: BheLocale.zh,
        home: Builder(
          builder: (context) {
            chinese = BheLocalizations.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(english.text('静音'), 'Mute');
    expect(english.text('取消静音'), 'Unmute');
    expect(english.text('静音 / 取消静音'), 'Mute / unmute');
    expect(english.text('音量 60%'), 'Volume 60%');
    expect(english.text('音量 -10%'), 'Volume -10%');
    expect(english.text('音量 +10%'), 'Volume +10%');
    // 中文原样返回（中文表就是原文，不做替换）。
    expect(chinese.text('音量 60%'), '音量 60%');
  });

  test('maps system locales to supported app locales', () {
    expect(BheLocale.fromSystem(const Locale('zh', 'CN')), BheLocale.zh);
    expect(BheLocale.fromSystem(const Locale('zh', 'SG')), BheLocale.zh);
    expect(
      BheLocale.fromSystem(
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
      ),
      BheLocale.zh,
    );
    expect(BheLocale.fromSystem(const Locale('zh', 'TW')), BheLocale.zhHant);
    expect(BheLocale.fromSystem(const Locale('zh', 'HK')), BheLocale.zhHant);
    expect(BheLocale.fromSystem(const Locale('zh', 'MO')), BheLocale.zhHant);
    expect(
      BheLocale.fromSystem(
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      ),
      BheLocale.zhHant,
    );
    expect(BheLocale.fromSystem(const Locale('en', 'GB')), BheLocale.en);
    expect(BheLocale.fromSystem(const Locale('ja', 'JP')), BheLocale.ja);
    expect(BheLocale.fromSystem(const Locale('fr', 'FR')), BheLocale.en);
  });

  test('restores persisted locale names and preferences', () {
    expect(BheLocale.fromName('zh-CN'), BheLocale.zh);
    expect(BheLocale.fromName('zh-Hant'), BheLocale.zhHant);
    expect(BheLocale.fromName('zh_TW'), BheLocale.zhHant);
    expect(BheLocale.fromName('zh-HK'), BheLocale.zhHant);
    expect(BheLocale.fromName('ja'), BheLocale.ja);
    expect(BheLocale.fromName('ja-JP'), BheLocale.ja);
    expect(BheLocale.fromName('en'), BheLocale.en);
    expect(BheLocale.fromName('en-US'), BheLocale.en);
    expect(BheLocale.storageTag(BheLocale.zhHant), 'zh-Hant');
    expect(
      BheLocale.resolvePreference('system', const Locale('ja', 'JP')),
      BheLocale.ja,
    );
    expect(
      BheLocale.resolvePreference('system', const Locale('zh', 'TW')),
      BheLocale.zhHant,
    );
    expect(
      BheLocale.resolvePreference('zh-Hant', const Locale('en', 'US')),
      BheLocale.zhHant,
    );
    expect(BheLocale.codeForLocaleName('zh_Hant'), 'zh_Hant');
    expect(BheLocale.codeForLocaleName('ja'), 'ja');
    expect(BheLocale.codeForLocaleName('zh'), 'zh');
    expect(BheLocale.codeForLocaleName('en'), 'en');
  });

  testWidgets('translates legacy engine messages only in English', (
    tester,
  ) async {
    late BheLocalizations english;
    late BheLocalizations chinese;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: BheLocalizations.localizationsDelegates,
        supportedLocales: BheLocalizations.supportedLocales,
        locale: BheLocale.en,
        home: Builder(
          builder: (context) {
            english = BheLocalizations.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(english.text('视频解码不完整'), 'Video decoding was incomplete');
    expect(english.text('正在添加标签…'), 'Adding tag…');
    expect(english.text('保留'), 'Included');
    expect(english.reviewAllTags, 'All tags');
    expect(english.reviewTagged, 'Tagged');
    expect(english.reviewUntagged, 'Untagged');
    expect(english.reviewFilterPlayerTags, 'Filter tags');
    expect(english.reviewBatchRangeScope(12), contains('12 clips'));
    expect(english.reviewFilterCount(2, 389), 'Showing 2 / 389');
    expect(english.reviewInvalidClipRange, contains('at least 1 second'));
    expect(english.reviewRangeOpenFailed('test'),
        'Could not pause the preview and open the range editor: test');
    expect(english.text('排除'), 'Excluded');
    expect(english.text('正在准备输出位置…'), 'Preparing output location…');
    expect(
      english.text('选择输出位置失败：test'),
      'Could not choose an output location: test',
    );
    expect(english.text('跳过'), 'Skip');
    expect(english.text('导入分四步'), 'Import in four steps');
    expect(english.text('常用快捷键'), 'Common shortcuts');
    expect(english.text('框出篮筐'), 'Mark the hoop');
    expect(english.text('先选输出方式'), 'Choose how to export');
    expect(english.text('保留 380 / 389'), 'Included 380 / 389');
    expect(english.text('正在保存标签…'), 'Saving tags…');
    expect(english.text('正在删除标签…'), 'Deleting tag…');
    expect(english.deleteProject, 'Delete project');
    expect(english.text('删除项目'), 'Delete project');
    expect(english.text('删除'), 'Delete');
    expect(
      english.text('正在保存修改并关闭项目…'),
      'Saving changes and closing the project…',
    );
    expect(english.text('审核 2/25'), 'Review 2/25');
    expect(english.text('正在导出 3-4/25'), 'Exporting 3-4/25');
    expect(english.text('“demo”及其审核记录会从本机移除。'), contains('demo'));

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: BheLocalizations.localizationsDelegates,
        supportedLocales: BheLocalizations.supportedLocales,
        locale: BheLocale.zh,
        home: Builder(
          builder: (context) {
            chinese = BheLocalizations.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(chinese.text('视频解码不完整'), '视频解码不完整');
    expect(chinese.deleteProject, '删除项目');
    expect(chinese.text('删除项目'), '删除项目');
    expect(chinese.text('删除'), '删除');
    expect(chinese.reviewAllTags, '全部标签');
    expect(chinese.reviewBatchRangeScope(12), contains('当前列表的 12 个片段'));
    expect(chinese.reviewFilterCount(2, 389), '显示 2 / 389');
    expect(chinese.reviewInvalidClipRange, contains('至少为 1 秒'));
    expect(chinese.reviewRangeOpenFailed('test'), '无法暂停预览并打开范围编辑：test');
  });

  testWidgets('translates desktop export copy and dynamic summaries', (
    tester,
  ) async {
    late BheLocalizations english;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: BheLocalizations.localizationsDelegates,
        supportedLocales: BheLocalizations.supportedLocales,
        locale: BheLocale.en,
        home: Builder(
          builder: (context) {
            english = BheLocalizations.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(
      english.text('导出会包含所有当前保留的候选；已排除片段不会进入输出。'),
      'Exports include all currently included candidates; excluded clips are not output.',
    );
    expect(
      english.text('完成一次导出后，历史记录会出现在这里。'),
      'Export something once and its history will appear here.',
    );
    expect(
      english.text('「camera.mp4」在 0.000–0.020 秒的视频时间戳无法用于合并。'
          '请选择有画面的时间段，或从原设备重新导出该视频后再试。'),
      'Video timing in “camera.mp4” at 0.000–0.020 seconds cannot be used '
      'for this merge. Choose a range with playable video or export the '
      'video again from its original device.',
    );
    expect(
      english.text('2026-09-14 12:00 · 处理 1.5 秒'),
      '2026-09-14 12:00 · Processing 1.5 sec',
    );
    expect(
      english.text('当前编辑白色篮网区域：覆盖篮圈下方到网底，尽量不要包含篮板、球员或地面。'),
      startsWith('Editing the white net region:'),
    );
    expect(
      english.text('当前编辑橙色投篮分析区域：覆盖来球轨迹、篮圈和篮网下方的落球范围。'),
      startsWith('Editing the orange shot analysis region:'),
    );
    expect(english.text('新建项目'), 'New project');
    expect(
      english.text('已更新片段时长，2 个片段靠近视频结尾未调整'),
      startsWith('Clip duration updated; 2 clips'),
    );
    expect(
      english.text('标准分析 · 13 个候选 · 用时 10 秒'),
      'Standard analysis · 13 candidates · Elapsed 10 sec',
    );
    expect(
      english.text('将更新 0 个片段，保留 15 个手动调整片段。'),
      'Update 0 clips; keep 15 manually adjusted clips.',
    );
    expect(
      english.text('将覆盖全部 15 个片段，其中 15 个曾手动调整。'),
      'Overwrite all 15 clips; 15 were manually adjusted.',
    );
    expect(english.text('当前区域 0.40 × 0.30'), 'Current region 0.40 × 0.30');
    expect(english.text('当前 00:18'), 'Current 00:18');
    expect(english.text('投篮区'), 'Shot area');
    expect(english.text('篮网'), 'Net');
    expect(
      english.text('所选视频的分辨率或时长与项目记录不一致，请选择同一段原视频。'),
      'The selected video resolution or duration does not match the project record. Choose the same source video.',
    );
    expect(
      english.text('所选视频文件与项目记录不一致，请选择原始视频。'),
      'The selected video file does not match the project record. Choose the original video.',
    );
    expect(
      english.text('正在取消任务并关闭项目…'),
      'Cancelling active tasks and closing the project…',
    );
    expect(
      english.text('Engine 进程已退出（exitCode=1）：stderr detail'),
      'Engine process exited (exitCode=1): stderr detail',
    );
    expect(
      english.text('置信度 82%  ·  轨迹 91%  ·  穿框 100%  ·  篮网 64%'),
      'Confidence 82%  ·  Trajectory 91%  ·  Crossing 100%  ·  Net 64%',
    );
    expect(
      english.text('跳过热身或无关片段，修改会自动保存。'),
      'Skip warm-ups or unrelated clips; changes are saved automatically.',
    );
    expect(
      english.text('分析详情：代理 1 秒 · 缓存命中 3'),
      'Analysis details: Proxy 1 sec · Cache hits 3',
    );
    expect(
      english.text('未找到 Python 运行时。请设置 BHE_PYTHON，或把 Python 放入应用运行时目录。'),
      startsWith('Python runtime not found.'),
    );
  });

  testWidgets('mobile 0.1.18 shot-stats and non-shot English copy has zero Chinese', (
    tester,
  ) async {
    late BheLocalizations english;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: BheLocalizations.localizationsDelegates,
        supportedLocales: BheLocalizations.supportedLocales,
        locale: BheLocale.en,
        home: Builder(
          builder: (context) {
            english = BheLocalizations.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    final chinese = RegExp(r'[\u4e00-\u9fff]');
    final values = <String>[
      english.reviewStatusMissed,
      english.reviewStatusNonShot,
      english.reviewPointsOne,
      english.reviewPointsThree,
      english.reviewPointsOneBadge,
      english.reviewPointsThreeBadge,
      english.mobileReviewHintNonShot,
      english.mobileReviewPointsHint,
      english.mobileReviewMoreTitle(1),
      english.mobileReviewEditNote,
      english.mobileReviewMarkNonShotTitle,
      english.mobileReviewMarkNonShotDesc,
      english.mobileReviewViewNonShots(4),
      english.mobileReviewGoRestore,
      english.mobileReviewRestoreSheetTitle(4),
      english.mobileReviewRestoreSheetDesc,
      english.mobileReviewRestoreWasStatus(english.reviewStatusMissed),
      english.mobileReviewAllNonShotEmpty,
      english.mobileReviewAllNonShotDetail(1),
      english.mobileReviewAllNonShotDetail(3),
      english.mobileReviewRestoredAll,
      english.mobileReviewGoalButton,
      english.mobileReviewMarkGoalButton,
      english.mobileReviewMarkMissedButton,
      english.mobileReviewRestoreOriginalButton,
      english.mobileReviewNonShotEmptyTitle,
      english.mobileReviewNonShotEmptyDetail,
      english.mobileReviewMissedDone,
      english.mobileReviewTileManualMissed,
      english.mobileReviewTileAutoMissed,
      english.mobileReviewTileNotNearRim,
      english.mobileStatsShareCsv,
      english.mobileStatsEntryAction,
      english.mobileStatsEntrySummary(34, '54.8%', 17, 31),
      english.mobileStatsEntryEmpty,
      english.mobileStatsSortedByPoints,
      english.mobileStatsMissedSplit(9, 5),
      english.mobileStatsUnreviewedLine(1),
      english.mobileStatsUnreviewedLine(3),
      english.mobileStatsCsvShareFailed('disk full'),
      english.mobileStatsTimeBucketsCustom(20),
      english.mobileExportNonShotExcluded,
      english.text('未进'),
      english.text('未进 5'),
      english.text('手动未进'),
      english.text('复核未进'),
      english.text('未近筐'),
      english.text('改判进球'),
      english.text('进球 / 未进'),
      english.text('只处理你还没判过的片段，标完进「未进」，点左下角撤销可以一次全部恢复。'),
      english.text('这台手机的分析还不能自动确认进球。你在「疑似」里点「进球」的会出现在这里。'),
      english.preparePortraitDescription,
      english.prepareShooterDescription,
      english.prepareGroupingFailed,
      english.prepareFailureTitle,
      english.prepareExportLocked,
      english.workDirectoryLocked,
      english.workDirectoryTiming,
      english.deleteProjectRedirected,
      english.reviewNonShotFirstHint('⌫ / ⇧X'),
      english.reviewNeverNearRimGroup(2),
      english.reviewNeverNearRimHelp,
      english.reviewRestoreHint,
      english.reviewRestoreClipTooltip,
      english.reviewMarkNonShotTooltip,
      english.shooterWorkspaceHint('⌘Z', '⌫ / ⇧X'),
      english.shooterWorkspaceHintShort('⌫ / ⇧X'),
      english.shooterWorkspaceHintSelected(2, '⌫ / ⇧X'),
      english.shooterHelpPreview,
      english.shooterHelpMove,
      english.shooterRememberOption,
      english.shooterReferencePickHint,
      english.shooterReferenceCount(1),
      english.shooterReferenceCount(2),
      english.shooterReferencePhotoLabel(1),
      english.shooterNoReference,
      english.shooterRosterNameConflict,
      english.shooterPrepareRosterMembers('Alex'),
      english.shooterPrepareRosterReady(2),
      english.shooterPrepareRosterEmpty,
      english.shooterRememberCreateMember,
      english.shooterHelpBatch,
      english.shooterLegacy,
      english.exportScopeOwners(3, 1),
      english.shooterExportHint,
      english.statsEffectiveAttempts(5, 8),
      english.statsFieldGoalRate('62.5%'),
      english.statsShotBreakdown,
      english.statsMissedSplit(2, 1),
      english.statsFootnoteWithUnreviewed(3),
      english.statsFootnoteDefaultTwo,
      english.statsFootnoteNonShots(4, 2, 2),
      english.shortcutsReviewTags,
      english.shortcutsShooterMove,
      english.shortcutsShooterConfirm,
      english.shortcutsPortraitKeep,
      english.shortcutsPortraitExclude,
      english.text('判没进 → 未进'),
      english.text('标签分组'),
      english.text('新建标签'),
      english.text('重命名标签'),
      english.text('确认移除标签？'),
      english.text('人工确认：未进'),
      english.statsShooterUnassignedMissNotice,
      english.statsHitRateHelpBody,
      english.statsHitRateHelpTooltip,
      english.statsMadeWithShare(12, '24%'),
      english.statsMadeOnlyZero,
      english.statsHighlightsTitle,
      english.statsHighlightScoringLeader,
      english.statsHighlightScoringLeaderDetail(28, 12, '24%'),
      english.statsHighlightLongestStreak,
      english.statsHighlightStreakValue(5),
      english.statsHighlightStreakSegment(2, '12:10–15:40'),
      english.statsHighlightHottestPeriod,
      english.statsHighlightPeriodValue('70–80m', 24),
      english.statsHighlightThreePointLeader,
      english.statsHighlightThreePointValue('#7 Chen', 4),
      english.statsHighlightFreeThrowLeader,
      english.statsHighlightFreeThrowValue('#11 Zhou', 3),
      english.statsHighlightScoringMix,
      english.statsHighlightScoringMixValue('78%', '16%', '6%'),
      english.mobileExportOriginalShortDesc,
      english.mobileExportPortraitShortDesc,
      english.mobileExportPortraitDesktopTip,
      english.mobileDesktopLearnMore,
      english.mobileDesktopMenuEntry,
      english.mobileProjectListDesktopTip,
      english.mobileDesktopSheetTitle,
      english.mobileDesktopSheetSubtitle,
      english.mobileDesktopBenefitReviewTitle,
      english.mobileDesktopBenefitReviewBody,
      english.mobileDesktopBenefitShootersTitle,
      english.mobileDesktopBenefitShootersBody,
      english.mobileDesktopBenefitExportTitle,
      english.mobileDesktopBenefitExportBody,
      english.mobileDesktopStoreGuide,
      english.mobileDesktopOfficialSiteLabel,
      english.mobileDesktopCopyUrl,
      english.mobileDesktopUrlCopied,
    ];
    expect(english.shooterReferenceCount(1), '1 reference photo saved');
    expect(english.shooterReferenceCount(2), '2 reference photos saved');
    expect(english.text('判没进 → 未进'), 'Marked missed → Missed');
    expect(english.workDirectoryLocked, isNot(contains('BHE_PROJECTS_ROOT')));
    for (final value in values) {
      expect(value, isNotEmpty);
      expect(value, isNot(matches(chinese)));
    }
  });

  testWidgets('translates zh_Hant and ja static and dynamic copy', (
    tester,
  ) async {
    late BheLocalizations zhHant;
    late BheLocalizations ja;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: BheLocalizations.localizationsDelegates,
        supportedLocales: BheLocalizations.supportedLocales,
        locale: BheLocale.zhHant,
        home: Builder(
          builder: (context) {
            zhHant = BheLocalizations.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(zhHant.navExport, '匯出');
    expect(zhHant.text('静音'), '靜音');
    expect(zhHant.text('导出 3 段进球'), '匯出 3 段進球');
    expect(zhHant.text('第三方许可'), '第三方授權');
    expect(zhHant.text('这个视频本来就是竖屏，不需要跟球'), contains('直式'));

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: BheLocalizations.localizationsDelegates,
        supportedLocales: BheLocalizations.supportedLocales,
        locale: BheLocale.ja,
        home: Builder(
          builder: (context) {
            ja = BheLocalizations.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(ja.navExport, '書き出し');
    expect(ja.prepareShooter, 'シューター分け');
    expect(ja.text('静音'), 'ミュート');
    expect(ja.text('跟随系统'), 'システムに従う');
    expect(ja.text('第三方许可'), 'サードパーティライセンス');
    expect(ja.text('将导出 5 段'), '5 クリップを書き出します');
    expect(ja.text('导出 3 段进球'), '3 件のゴールを書き出し');
    expect(ja.text('这个视频本来就是竖屏，不需要跟球'), contains('縦型'));
    expect(ja.text('将导出 5 段'), isNot(contains('个片段')));
    expect(ja.prepareShooter, isNot(contains('投篮人')));
    expect(ja.text('判没进 → 未进'), 'ミス扱い → ミス');
    expect(ja.text('怎么拍更容易认准？'), '認識しやすく撮るコツ');
    expect(
      ja.text('无法自动转换 HDR 色彩，导出画面可能偏亮或发灰'),
      contains('HDR'),
    );
    // Uncovered key in _japaneseText falls back to English rather than Simplified Chinese.
    expect(
      ja.text('工作目录无法访问或写入，请在偏好设置中重新选择文件夹。'),
      ja.workDirectoryUnavailable,
    );
  });

  testWidgets('dynamic regex families translate cleanly across all 4 locales', (
    tester,
  ) async {
    Future<BheLocalizations> loadLocale(Locale locale) async {
      late BheLocalizations loc;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: BheLocalizations.localizationsDelegates,
          supportedLocales: BheLocalizations.supportedLocales,
          locale: locale,
          home: Builder(
            builder: (context) {
              loc = BheLocalizations.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return loc;
    }

    final zh = await loadLocale(BheLocale.zh);
    final en = await loadLocale(BheLocale.en);
    final zhHant = await loadLocale(BheLocale.zhHant);
    final ja = await loadLocale(BheLocale.ja);

    final samples = <String>[
      '标准分析 · 65 个片段 · 用时 30:58',
      '快速分析 · 可能漏检 · 12 个候选 · 用时 2 分 15 秒',
      '疑似 0 段 · 已审 0（进 0 / 没进 0）· 剩 0',
      '疑似 8 段 · 已审 3（判进 2 · 判没进 1） · 剩 5',
      '疑似剩 4 · 已审 2',
      '4 秒',
      '1.5 秒',
      '片段 01:16',
      '导出 8 个片段',
      '已导出 8 个片段',
      '将导出 2 个视频 · 共 8 段',
      '将导出 8 段 · 进球',
      '去审核页看这 3 段 →',
      '可能没进 2 · 没看到球穿过篮筐',
      '可能没进 2 段 · 没看到进筐',
      '导出筛选中：张三（5 段）',
      '标签 +3',
      '手机空间不足，还需要约 2.5 GB。',
      '第 1、2 段的原视频找不到，请在导入页重新定位',
      '第 2 段的原视频找不到，已跳过；请在导入页重新定位后再分析',
      '音量 80%',
      '已用 03:21',
      '项目保存在：/tmp/demo，可在首页「打开项目」选择该文件夹。',
      '查看全部 12 条',
      '已完成 2/5 个标签',
      '正在合成标签 1/3：未标记',
      '这个视频的格式（HEVC）手机无法处理。',
      '手机不支持这个视频格式（MKV），建议先转成普通 MP4 再导入。',
      '视频读取超时（已等 45 秒）。如果视频在网盘或共享文件夹里，请检查网络后点「重新加载视频」。',
      '保留 12 个 · 命中率估算 60%',
      '还有 3 个片段未标标签',
      '部分完成 2/4',
      '全部完成 4',
      '手动 2 · 复核 3',
      '合并后减少了 2 个片段',
      '有 3 个重叠片段已合并为一段',
      '第 1 段 0–10 分钟',
      '找不到文件或文件夹：a.mp4',
      '没有权限访问：a.mp4',
      '发现新版本 v1.2.3',
      '已经是最新版本（v1.2.3）',
      '已下载 10 / 20 MB',
      '获取更新信息失败（HTTP 502）',
      '连不上更新服务（状态码 503），请稍后再试',
      '下载失败（状态码 500），请稍后再试',
      '第 1 / 4 段',
      '第 2 段',
      '共 4 段',
      '第 2 段分析完成',
      '正在启动第 2 段分析…',
      '正在添加第 1/3 段视频…',
      '已添加 3 段视频',
      '全部 12 个候选片段',
      '已审核 5 / 12',
      '显示 4 / 12',
      '当前筛选的 6 个片段',
      '将覆盖筛选出的 6 个片段，其中 2 个曾手动调整。',
      '候选 8',
      '应用到 10 个片段',
      '将更新 8 个片段，保留 2 个手动调整片段。',
      '已更新片段时长，2 个片段靠近视频结尾未调整',
      '将覆盖全部 10 个片段，其中 2 个曾手动调整。',
      '5 个',
      '审核 3/10',
      '已选 6 / 10',
      '保留 6 / 10',
      '“Demo”及其审核记录会从本机移除。',
      '删除“张三”后，用到这个标签的候选只去掉这个标签，其他标签不变。',
      '删除「张三」只会从片段上移除该标签，其他标签不变。',
      '导出 张三 的片段',
      '合并导出 张三 的片段',
      '球员：张三',
      '标签：张三',
      '轨迹点 18 个',
      '正在保存到相册 1/3',
      '已保存 3 个片段到相册',
      '视频解码不完整 1/4',
      '处理 1 分 20 秒',
      '正在导出 1-2/8',
      '已导出 3/8',
      '合并导出 · 8 个片段',
      '按投篮人导出 · 5 个片段',
      '2026-09-14 · 处理 1.5 秒',
      '当前已有 12 个片段。重新分析后会替换现有结果，原视频不变。',
      '片段 00:10 - 00:14 · 时长 4 秒',
      '候选 1，00:10，已排除',
      '片段 2，00:25，已判进球',
      '候选 00:10',
      '时长 4 秒',
      '约 5 分钟',
      '3 分 12 秒',
      '分析详情：代理 1 秒 · 缓存命中 3',
      '缓存命中 3',
      '仅扫描 00:00 - 10:00。',
      '起点 00:05',
      '当前位置 00:12',
      '当前区域 0.40 × 0.30',
      '当前 00:18',
      '置信度 82%  ·  轨迹 91%  ·  穿框 100%  ·  篮网 64%',
      '把握度 82%  ·  进筐 100%  ·  篮网 64%',
      '代理 2 秒',
      '第一步，已完成',
      '系统已自动选择 00:05 作为标记画面',
      '已自动挑好 00:05 的画面用来框篮筐',
      '1080p / 无音频',
      '将导出 3 个竖屏视频',
      '已导出 3 个竖屏视频',
      '2 段没找到球，画面可能不准',
      '第 2 段没导出成功，已停下',
      '很可能没进 2',
      '可能没进 3 段',
      '看折叠的 3',
      '把 3 段标为没进？',
      '把这 3 段还没审的片段都标为未进？可随时撤销。',
      '3 段已标为没进，点左下角可撤销',
      '导出 5 段进球',
      '去审 4 段疑似',
      '看 6 段',
      '将导出 5 段',
      '其中很可能没进 2',
      '其中可能没进 2 段',
      '没标签的 2 段不导出',
      '进球 5',
      '疑似 4',
      '排除 3',
      '未进 2',
      '无法向 Engine 发送请求：connection reset',
      '请求处理超时：timeout',
      'Engine 进程已退出（exitCode=1）：stderr detail',
      'Engine 返回的 task 缺少 id',
      '选择输出位置失败：cancelled',
    ];

    final jaForbiddenEn = RegExp(
      r'Standard analysis|\bclips\b|\bsec\b|\bUncertain\b|\bExport \d+ clips\b|\breviewed \d+|\bElapsed\b|\bWill export\b',
    );
    final simplifiedOnlyJa = RegExp(
      r'[这们个为会发经进还说没时现关开长门问间动车见贝鸟飞马鱼风饭饮选请设认该调导录删载输显确误败击换获启览检错链评赞赏简竖篮筐默]',
    );
    final simplifiedOnlyZhHant = RegExp(
      r'[这们个为会发经进还说没时现关开长门问间动车见贝鸟飞马鱼风饭饮选请设认该调导录删载输显确误败击换获启览检错链评赞赏简竖篮默视项处户组计仅产创备划务单双参变号图场执扩择据损拟断权条构标样毕气汤沟洁济测浅渐滤灵热焦环电画盘矿码离积签紧线终结绕绘统续综维缓编缘缩网联营虽补装视规记论访证识诉试话详语课谁谓谢负质费资赢赶轻较辑边达过运连迟遗邮邻键镜闭闪闲闹闻际随隐难领预频题馆验骑]|导出|分钟|设置|确认|删除|视频|窗口|磁盘|拖拽',
    );

    // Specific screenshot assertions.
    expect(
      ja.text('标准分析 · 65 个片段 · 用时 30:58'),
      '標準解析 · 65 件 · 経過 30:58',
    );
    expect(
      ja.text('疑似 0 段 · 已审 0（进 0 / 没进 0）· 剩 0'),
      '要確認 0 · 確認済 0（ゴール 0 / ミス 0）· 残 0',
    );
    expect(ja.text('4 秒'), '4 秒');
    expect(ja.text('片段 01:16'), 'クリップ 01:16');
    expect(ja.text('导出 8 个片段'), '8 件を書き出す');
    expect(ja.reviewAddMissed, '見逃し補完');

    // Ordering assertion: 当前区域 must not be hijacked by 当前.
    expect(zhHant.text('当前区域 0.40 × 0.30'), '目前區域 0.40 × 0.30');
    expect(ja.text('当前区域 0.40 × 0.30'), '現在の領域 0.40 × 0.30');
    expect(zhHant.text('当前位置 00:12'), '目前位置 00:12');
    expect(ja.text('当前位置 00:12'), '現在位置 00:12');

    for (final sample in samples) {
      expect(zh.text(sample), sample);
      final enOut = en.text(sample);
      final hantOut = zhHant.text(sample);
      final jaOut = ja.text(sample);

      expect(enOut, isNotEmpty);
      expect(
        jaOut,
        isNot(matches(jaForbiddenEn)),
        reason: 'ja fell back to English for "$sample" -> "$jaOut"',
      );
      expect(
        jaOut,
        isNot(matches(simplifiedOnlyJa)),
        reason: 'ja contains Simplified Chinese for "$sample" -> "$jaOut"',
      );
      // Skip checking user-supplied names like 张三/Demo; only verify translated text.
      expect(
        hantOut,
        isNot(matches(simplifiedOnlyZhHant)),
        reason: 'zh_Hant contains Simplified Chinese for "$sample" -> "$hantOut"',
      );
      // Identical by design in Japanese and Chinese (shared kanji/units).
      const jaSameByDesign = {'4 秒', '1.5 秒', '音量 80%', '3 分 12 秒'};
      if (!jaSameByDesign.contains(sample)) {
        expect(
          jaOut,
          isNot(equals(sample)),
          reason: 'ja left untranslated for "$sample"',
        );
      }
    }
  });

  test('app_ja.arb has no untranslated English and dynamic regexes match 1:1', () {
    final enArb =
        jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
            as Map<String, dynamic>;
    final jaArb =
        jsonDecode(File('lib/l10n/app_ja.arb').readAsStringSync())
            as Map<String, dynamic>;
    final allowSameAsEn = {
      'appName',
      'languageChinese',
      'languageTraditionalChinese',
      'languageEnglish',
      'languageJapanese',
      'projectInfoColorDolbyVision',
    };
    for (final entry in jaArb.entries) {
      if (entry.key.startsWith('@') || allowSameAsEn.contains(entry.key)) {
        continue;
      }
      final jaValue = entry.value.toString();
      final enValue = enArb[entry.key]?.toString();
      expect(
        jaValue,
        isNot(equals(enValue)),
        reason: 'app_ja.arb key "${entry.key}" is identical to app_en.arb: "$jaValue"',
      );
    }

    final src = File('lib/src/bhe_text.dart').readAsStringSync();
    Set<String> extractRegexes(String sig) {
      final start = src.indexOf(sig);
      expect(start, greaterThanOrEqualTo(0), reason: 'Missing signature: $sig');
      final end = src.indexOf('\n}', start);
      final body = src.substring(start, end);
      return RegExp(r"RegExp\(\s*r'([^']+)'")
          .allMatches(body)
          .map((m) => m.group(1)!)
          .toSet();
    }

    final mobileRe = extractRegexes('final _mobileCountCopy');
    final enRe = extractRegexes('String? _translateDynamic(');
    final hantRe = extractRegexes('String? _translateDynamicZhHant(');
    final jaRe = extractRegexes('String? _translateDynamicJa(');
    final allEn = {...mobileRe, ...enRe};

    expect(
      allEn.difference(hantRe),
      isEmpty,
      reason: 'Missing in _translateDynamicZhHant',
    );
    expect(
      allEn.difference(jaRe),
      isEmpty,
      reason: 'Missing in _translateDynamicJa',
    );
  });

  testWidgets('video rotation strings are localized across all 4 locales', (
    tester,
  ) async {
    Future<BheLocalizations> loadLocale(Locale locale) async {
      late BheLocalizations loc;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: BheLocalizations.localizationsDelegates,
          supportedLocales: BheLocalizations.supportedLocales,
          locale: locale,
          home: Builder(
            builder: (context) {
              loc = BheLocalizations.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return loc;
    }

    final zh = await loadLocale(BheLocale.zh);
    final zhHant = await loadLocale(BheLocale.zhHant);
    final en = await loadLocale(BheLocale.en);
    final ja = await loadLocale(BheLocale.ja);

    List<String> collect(BheLocalizations l) => [
      l.videoRotate90,
      l.videoRotateTooltip,
      l.videoRotateDisabledDetectingRoi,
      l.videoRotateDisabledBusy,
      l.videoRotateRedetectRoi,
      l.videoRotateConfirmTitle,
      l.videoRotateConfirmBody,
      l.videoRotateConfirmAction,
      l.videoRotateNoticeWithRoi(90),
      l.videoRotateNoticeResetWithRoi,
      l.videoRotateNoticeAngle(180),
      l.videoRotateNoticeReset,
      l.projectInfoRotated(270),
    ];

    final zhList = collect(zh);
    final hantList = collect(zhHant);
    final enList = collect(en);
    final jaList = collect(ja);

    final cjk = RegExp(r'[\u4e00-\u9fff]');
    final simplifiedOnlyJa = RegExp(
      r'[这们个为会发经进还说没时现关开长门问间动车见贝鸟飞马鱼风饭饮选请设认该调导录删载输显确误败击换获启览检错链评赞赏简竖篮筐默]|视频|旋转|顺时针',
    );
    final simplifiedOnlyZhHant = RegExp(
      r'[这们个为会发经进还说没时现关开长门问间动车见贝鸟飞马鱼风饭饮选请设认该调导录删载输显确误败击换获启览检错链评赞赏简竖篮默视项处户组计仅产创备划务单双参变号图场执扩择据损拟断权条构标样毕气汤沟洁济测浅渐滤灵热焦环电画盘矿码离积签紧线终结绕绘统续综维缓编缘缩网联营虽补装视规记论访证识诉试话详语课谁谓谢负质费资赢赶轻较辑边达过运连迟遗邮邻键镜闭闪闲闹闻际随隐难领预频题馆验骑]|视频|旋转|顺时针|确认|恢复',
    );

    for (var i = 0; i < zhList.length; i++) {
      expect(zhList[i], isNotEmpty);
      expect(enList[i], isNotEmpty);
      expect(enList[i], isNot(matches(cjk)));
      expect(hantList[i], isNotEmpty);
      expect(hantList[i], isNot(matches(simplifiedOnlyZhHant)));
      expect(jaList[i], isNotEmpty);
      expect(jaList[i], isNot(equals(enList[i])));
      expect(jaList[i], isNot(equals(zhList[i])));
      expect(jaList[i], isNot(matches(simplifiedOnlyJa)));
    }
  });

  testWidgets('UX audit A1-A7 strings are localized across all 4 locales', (
    tester,
  ) async {
    Future<BheLocalizations> loadLocale(Locale locale) async {
      late BheLocalizations loc;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: BheLocalizations.localizationsDelegates,
          supportedLocales: BheLocalizations.supportedLocales,
          locale: locale,
          home: Builder(
            builder: (context) {
              loc = BheLocalizations.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return loc;
    }

    final zh = await loadLocale(BheLocale.zh);
    final zhHant = await loadLocale(BheLocale.zhHant);
    final en = await loadLocale(BheLocale.en);
    final ja = await loadLocale(BheLocale.ja);

    List<String> collect(BheLocalizations l) => [
      l.missingVideoLocateTitle,
      l.missingVideoLocateBodyWithName('game.mp4'),
      l.missingVideoLocateBody,
      l.missingVideoOpenWithoutRelink,
      l.missingVideoLocateAction,
      l.relinkDifferentVideoConfirmTitle,
      l.relinkDifferentVideoConfirmBody,
      l.relinkDifferentVideoConfirmAction,
      l.videoRotateConfirmBody,
      l.importAutoDetectRoiNotFound,
      l.projectInfoRelinkSourceChanged,
      l.reviewFilterGuide,
    ];

    final zhList = collect(zh);
    final hantList = collect(zhHant);
    final enList = collect(en);
    final jaList = collect(ja);

    final cjk = RegExp(r'[\u4e00-\u9fff]');
    final simplifiedOnlyJa = RegExp(
      r'[这们个为会发经进还说没时现关开长门问间动车见贝鸟飞马鱼风饭饮选请设认该调导录删载输显确误败击换获启览检错链评赞赏简竖篮筐默]|视频|旋转|顺时针',
    );
    final simplifiedOnlyZhHant = RegExp(
      r'[这们个为会发经进还说没时现关开长门问间动车见贝鸟飞马鱼风饭饮选请设认该调导录删载输显确误败击换获启览检错链评赞赏简竖篮默视项处户组计仅产创备划务单双参变号图场执扩择据损拟断权条构标样毕气汤沟洁济测浅渐滤灵热焦环电画盘矿码离积签紧线终结绕绘统续综维缓编缘缩网联营虽补装视规记论访证识诉试话详语课谁谓谢负质费资赢赶轻较辑边达过运连迟遗邮邻键镜闭闪闲闹闻际随隐难领预频题馆验骑]|视频|旋转|顺时针|确认|恢复',
    );

    for (var i = 0; i < zhList.length; i++) {
      expect(zhList[i], isNotEmpty);
      expect(enList[i], isNotEmpty);
      expect(enList[i], isNot(matches(cjk)));
      expect(hantList[i], isNotEmpty);
      expect(hantList[i], isNot(matches(simplifiedOnlyZhHant)));
      expect(jaList[i], isNotEmpty);
      expect(jaList[i], isNot(equals(enList[i])));
      expect(jaList[i], isNot(equals(zhList[i])));
      expect(jaList[i], isNot(matches(simplifiedOnlyJa)));
    }

    // A2: rotation confirm body mentions review results, shooters, and reference photos
    expect(zh.videoRotateConfirmBody, allOf(contains('已审结果'), contains('投篮人归属'), contains('参考照')));
    expect(en.videoRotateConfirmBody, allOf(contains('review results'), contains('shooter assignments'), contains('reference photos')));
    expect(ja.videoRotateConfirmBody, allOf(contains('審査結果'), contains('シューター'), contains('参照写真')));
    expect(zhHant.videoRotateConfirmBody, allOf(contains('已審結果'), contains('投籃人歸屬'), contains('參考照')));

    // A5: no internal error code or nonexistent relink feature
    for (final text in [
      zh.projectInfoRelinkSourceChanged,
      en.projectInfoRelinkSourceChanged,
      ja.projectInfoRelinkSourceChanged,
      zhHant.projectInfoRelinkSourceChanged,
    ]) {
      expect(text, isNot(contains('VIDEO_SOURCE_CHANGED')));
      expect(text, isNot(contains('重新关联')));
    }

    // A7: review filter guide states exports default to Goals only (not Suspect)
    expect(zh.reviewFilterGuide, contains('默认只导出进球'));
    expect(zh.reviewFilterGuide, isNot(contains('进球和疑似')));
    expect(en.reviewFilterGuide, contains('Goals only'));
    expect(en.reviewFilterGuide, isNot(contains('Goals and Suspect')));
    expect(ja.reviewFilterGuide, contains('ゴールのみ'));
    expect(ja.reviewFilterGuide, isNot(contains('ゴールと要確認')));
    expect(zhHant.reviewFilterGuide, contains('預設只匯出進球'));
    expect(zhHant.reviewFilterGuide, isNot(contains('進球和疑似')));

    // N3: roster duplicate / empty error copy localized across all 4 locales
    final n3Zh = [
      zh.shooterRosterNameDuplicate,
      zh.shooterRosterNameEmpty,
      zh.text('已有同名名单，请换一个名称'),
    ];
    final n3En = [
      en.shooterRosterNameDuplicate,
      en.shooterRosterNameEmpty,
      en.text('已有同名名单，请换一个名称'),
    ];
    final n3Ja = [
      ja.shooterRosterNameDuplicate,
      ja.shooterRosterNameEmpty,
      ja.text('已有同名名单，请换一个名称'),
    ];
    final n3Hant = [
      zhHant.shooterRosterNameDuplicate,
      zhHant.shooterRosterNameEmpty,
      zhHant.text('已有同名名单，请换一个名称'),
    ];
    for (var i = 0; i < n3Zh.length; i++) {
      expect(n3Zh[i], isNotEmpty);
      expect(n3En[i], isNotEmpty);
      expect(n3En[i], isNot(matches(cjk)));
      expect(n3Hant[i], isNotEmpty);
      expect(n3Hant[i], isNot(matches(simplifiedOnlyZhHant)));
      expect(n3Ja[i], isNotEmpty);
      expect(n3Ja[i], isNot(equals(n3En[i])));
      expect(n3Ja[i], isNot(equals(n3Zh[i])));
      expect(n3Ja[i], isNot(matches(simplifiedOnlyJa)));
      for (final s in [n3Zh[i], n3En[i], n3Ja[i], n3Hant[i]]) {
        expect(s, isNot(contains('INVALID_REQUEST')));
        expect(s, isNot(contains('ROSTER_NAME_CONFLICT')));
      }
    }
  });
}
