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
}
