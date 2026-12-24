// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'bhe_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class BheLocalizationsZh extends BheLocalizations {
  BheLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get reviewMomentPreview => '先看进筐前后';

  @override
  String get reviewFullClip => '看完整出手';

  @override
  String get reviewInvalidClipRange => '请输入有效时间：范围须在视频内，且时长至少为 1 秒。';

  @override
  String reviewRangeOpenFailed(String error) {
    return '无法暂停预览并打开范围编辑：$error';
  }

  @override
  String get appName => 'BHE';

  @override
  String get navProject => '项目';

  @override
  String get navImport => '导入';

  @override
  String get navReview => '审核';

  @override
  String get prepareOptionsTitle => '分析后顺便准备';

  @override
  String get preparePortrait => '竖屏跟球';

  @override
  String get prepareShooter => '投篮人分组';

  @override
  String get preparePortraitDescription => '分析完顺便生成 9:16 竖屏预览，会增加分析时间';

  @override
  String get prepareShooterDescription => '自动把进球和疑似片段（跳过可能没进）按投篮人分组，会增加分析时间';

  @override
  String get prepareExportLocked => '等分析与后台处理完即可导出';

  @override
  String get prepareBackground => '后台处理中';

  @override
  String get prepareDetails => '准备明细';

  @override
  String get prepareKeepReviewing => '仍可审核';

  @override
  String prepareAnalysisProgress(int done, int total) {
    return '视频分析 · 已完成 $done / $total 段';
  }

  @override
  String prepareClipProgress(int done, int total) {
    return '已处理 $done / $total 段';
  }

  @override
  String prepareEstimate(int seconds) {
    return '剩余约 $seconds 秒';
  }

  @override
  String prepareEstimateSecondsShort(int seconds) {
    return '剩余约 $seconds 秒';
  }

  @override
  String prepareEstimateMinutes(int minutes) {
    return '剩余约 $minutes 分钟';
  }

  @override
  String prepareEstimateHours(int hours, int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: ' $minutes 分钟',
      zero: '',
    );
    return '剩余约 $hours 小时$_temp0';
  }

  @override
  String get prepareQueued => '排队中';

  @override
  String get prepareWorking => '正在处理';

  @override
  String get prepareCompleted => '已完成';

  @override
  String get prepareSkipped => '无需处理';

  @override
  String get prepareFailed => '失败';

  @override
  String get prepareCancelled => '已取消';

  @override
  String get preparePaused => '后台处理已暂停';

  @override
  String get preparePausing => '当前视频分析结束后暂停';

  @override
  String get prepareCancelling => '正在停止准备';

  @override
  String get prepareCancel => '取消后台处理';

  @override
  String get prepareExitDescription => '退出会暂停后台处理，重新打开项目后可以继续。';

  @override
  String get prepareExit => '退出并保留进度';

  @override
  String get preparePause => '分析完本段后暂停';

  @override
  String get prepareContinue => '继续处理';

  @override
  String get prepareRetry => '重试此项';

  @override
  String get prepareFailureTitle => '部分后台处理失败';

  @override
  String get prepareSourceFailed => '原视频无法读取或已变化。';

  @override
  String get prepareDiskFailed => '项目磁盘空间不足。';

  @override
  String get prepareRoiFailed => '请确认篮筐区域。';

  @override
  String get prepareRenderFailed => '无法生成竖屏预览。';

  @override
  String get prepareGroupingFailed => '投篮人分组失败';

  @override
  String get prepareAnalysisFailed => '当前视频分析失败，请检查项目后重试。';

  @override
  String get navExport => '导出';

  @override
  String get newProject => '新建项目';

  @override
  String get openPackage => '打开项目包';

  @override
  String get deleteProject => '删除项目';

  @override
  String get renameProject => '重命名项目';

  @override
  String get projectName => '项目名称';

  @override
  String get projectNameHint => '例如：10 月 24 日 训练赛';

  @override
  String get projectNameEmpty => '项目名称不能为空';

  @override
  String projectNameTooLong(int max) {
    return '项目名称最多 $max 个字符';
  }

  @override
  String get projectNameSaveFailed => '项目名称保存失败，请重试';

  @override
  String get projectNameScopeHint => '只修改显示名称，项目文件夹和已导出的视频不受影响。';

  @override
  String get save => '保存';

  @override
  String get cancel => '取消';

  @override
  String get close => '关闭';

  @override
  String get workDirectory => '文件存放位置';

  @override
  String get workDirectoryChoose => '选择文件夹';

  @override
  String get workDirectoryAutomatic => '恢复自动';

  @override
  String get workDirectoryCurrent => '当前生效位置';

  @override
  String get workDirectorySelected => '已选择的文件夹';

  @override
  String get workDirectoryProjects => '项目与分析数据';

  @override
  String get workDirectoryTemp => '导出临时文件夹';

  @override
  String get workDirectoryTiming =>
      '新项目和后续导出会使用这里的目录；已有项目位置不变，导出成片仍按导出时选择的位置保存。';

  @override
  String get workDirectoryLocked => '当前目录由系统配置锁定，无法在此修改';

  @override
  String get workDirectoryUnavailable => '工作目录无法访问或写入，请在偏好设置中重新选择文件夹。';

  @override
  String get workDirectoryInsideProject => '工作目录位于已有项目内，请重新选择项目之外的文件夹。';

  @override
  String get workDirectorySaveFailed => '无法保存工作目录设置，请重新选择文件夹。';

  @override
  String get deleteProjectNested => '该项目文件夹内还有其他项目，已取消删除以保护其中的数据。';

  @override
  String get workDirectoryPickerFailed => '无法打开文件夹选择窗口，请重试。';

  @override
  String get openFolder => '打开文件夹';

  @override
  String get projectInfo => '项目信息';

  @override
  String get projectCreatedAt => '创建时间';

  @override
  String get projectVideoCount => '视频段数';

  @override
  String get projectSegmentsUnit => '段';

  @override
  String get projectGoalsConfirmed => '已确认进球';

  @override
  String get projectStorageLocation => '存储位置';

  @override
  String get more => '更多';

  @override
  String get feedback => '反馈';

  @override
  String get about => '关于 BHE';

  @override
  String get backToProject => '返回项目';

  @override
  String get localProcessing => '本地处理';

  @override
  String get languageChinese => '简体中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get taskInProgress => '任务仍在进行';

  @override
  String get confirmExit => '退出 BHE？';

  @override
  String get cancelTaskAndExit => '取消任务并退出';

  @override
  String get exitApp => '退出软件';

  @override
  String get returnAction => '返回';

  @override
  String get confirmCloseProject => '关闭当前项目？';

  @override
  String get closeProjectBusyDescription => '关闭前会先取消当前任务，项目和原视频都不会删。';

  @override
  String get closeProjectDescription => '项目和原视频都会保留，下次可从列表重新打开。';

  @override
  String get cancelTaskAndClose => '取消任务并关闭';

  @override
  String get closeProject => '关闭项目';

  @override
  String get engineReady => '分析就绪';

  @override
  String get engineNotStarted => '分析未启动';

  @override
  String get waitingEngine => '正在启动';

  @override
  String get engineError => '分析异常';

  @override
  String get collapseSidebar => '收起侧边栏';

  @override
  String get expandSidebar => '展开侧边栏';

  @override
  String get exitBusyDescription => '当前任务还在进行，退出前需要先取消任务。';

  @override
  String get exitDescription => '确认退出 BHE？已保存的项目不会丢失。';

  @override
  String get pressBackAgainToExit => '再按一次返回键退出 BHE';

  @override
  String get homeHeadline => '把整场比赛，变成你的高光。';

  @override
  String get homeSubtitle => '导入固定机位录像，自动找出进球，挑完直接导出集锦。全程本机处理，不上传、不改原视频。';

  @override
  String get openProject => '打开项目';

  @override
  String get startFromVideoDescription =>
      '选择固定机位录像（同场多段可一起选），自动找篮筐并切出进球片段供审核导出。';

  @override
  String get videoDuration => '视频时长';

  @override
  String get recentProjects => '最近项目';

  @override
  String get refreshRecentProjects => '刷新最近项目';

  @override
  String get deleteProjectQuestion => '删除项目？';

  @override
  String deleteProjectDescription(Object name) {
    return '将删除「$name」的分析记录和导出文件，原视频不会被删除。';
  }

  @override
  String get deleteProjectRedirected => '项目位置经过快捷方式，无法直接删除。请到原文件夹打开后再删。';

  @override
  String get noProjects => '还没有项目';

  @override
  String get recentProjectsLoadFailed => '加载最近项目失败';

  @override
  String get noProjectsDescription => '新建一个项目后，分析记录和导出历史会显示在这里。';

  @override
  String get exportHighlights => '导出集锦';

  @override
  String get outputCodec => '视频格式';

  @override
  String get processingMethod => '导出方式';

  @override
  String get unassigned => '未标记';

  @override
  String get reviewFilterPlayerTags => '筛选标签';

  @override
  String get reviewAllTags => '全部标签';

  @override
  String get reviewTagged => '已标记';

  @override
  String get reviewUntagged => '未标记';

  @override
  String reviewBatchRangeScope(int count) {
    return '将作用于当前列表的 $count 个片段';
  }

  @override
  String reviewFilterCount(int count, int total) {
    return '显示 $count / $total';
  }

  @override
  String get currentFilter => '当前筛选';

  @override
  String get cancelExport => '取消导出';

  @override
  String get analysisStillRunning => '视频还在分析中，完成后就能导出。';

  @override
  String get fastAnalysisRisk => '当前结果来自快速分析，可能漏检；如需更完整结果，建议先用标准模式重新分析。';

  @override
  String get dismissHint => '关闭提示';

  @override
  String get exportInterrupted => '上次导出已中断，可以从原设置重新导出。';

  @override
  String get projectWorkspace => '项目工作台';

  @override
  String get startVideoProject => '开始一个视频项目';

  @override
  String get selectVideo => '选择视频';

  @override
  String get configureAnalysisDescription => '配置好分析区域后即可开始识别。';

  @override
  String get prepareVideo => '正在准备视频';

  @override
  String get selectMatchVideo => '选择一段比赛视频';

  @override
  String get mobileCandidateDescription => 'BHE 会在本机找出进球片段，之后由你快速审核。';

  @override
  String get analysisConfig => '分析配置';

  @override
  String get autoSave => '自动保存';

  @override
  String get analysisQuality => '分析质量';

  @override
  String get clipDuration => '片段时长';

  @override
  String get roiZones => '篮筐区域';

  @override
  String get notSet => '尚未设置';

  @override
  String get roiConfigured => '已设置';

  @override
  String get analysisRange => '分析范围';

  @override
  String get noCandidatesAdvice => '没有找到片段。建议检查篮筐区域或分析范围后重新分析。';

  @override
  String get analysisInterrupted => '上次分析未完成，可以重新开始。';

  @override
  String get startAnalysis => '开始分析';

  @override
  String get redoAnalysis => '重新分析';

  @override
  String reviewCount(Object count) {
    return '审核 $count';
  }

  @override
  String lastAnalysisDuration(Object duration) {
    return '上次分析耗时 $duration';
  }

  @override
  String get startAnalysisTitle => '开始分析';

  @override
  String get foregroundAnalysisWarning =>
      '分析期间请保持 BHE 在前台并保持屏幕亮起。锁屏或切到后台可能导致分析变慢或暂停。';

  @override
  String get start => '开始';

  @override
  String get processingValue => '自动硬件加速';

  @override
  String get standardQuality => '标准（推荐）';

  @override
  String get highQuality => '高质量';

  @override
  String get analysisInProgress => '正在分析视频';

  @override
  String get checkingVideo => '检查视频';

  @override
  String get showTrajectory => '显示轨迹';

  @override
  String get hideTrajectory => '隐藏轨迹';

  @override
  String get shortcuts => '操作提示';

  @override
  String get moreReviewActions => '更多审核操作';

  @override
  String get editClipRange => '调整片段范围';

  @override
  String get viewEvidence => '查看判断依据';

  @override
  String get exportIncluded => '导出选中片段';

  @override
  String get replay => '重播';

  @override
  String get openAutoReplay => '打开自动重播';

  @override
  String get closeAutoReplay => '关闭自动重播';

  @override
  String get playbackSpeed => '播放速度';

  @override
  String get reviewMode => '审核';

  @override
  String get originalVideo => '原视频';

  @override
  String currentTime(Object time) {
    return '当前 $time';
  }

  @override
  String clipTime(Object end, Object start) {
    return '片段 $start — $end';
  }

  @override
  String fullVideoTime(Object duration) {
    return '全片 $duration';
  }

  @override
  String get include => '选中';

  @override
  String get exclude => '不选';

  @override
  String candidateCount(Object count) {
    return '片段 $count';
  }

  @override
  String get reviewComplete => '审核完成';

  @override
  String reviewCompleteDescription(Object count) {
    return '已看完 $count 个片段，可以去导出了。';
  }

  @override
  String get laterExport => '稍后导出';

  @override
  String get goExport => '去导出';

  @override
  String get productDescription => '从固定机位录像中自动找进球，快速挑完导出个人或全场集锦。';

  @override
  String get feedbackEmail => '反馈邮箱';

  @override
  String get githubComingSoon => '即将开放';

  @override
  String get sendFeedback => '发送反馈';

  @override
  String projectStats(Object candidates, Object duration, Object included) {
    return '$included 进球 · 共 $candidates 段 · $duration';
  }

  @override
  String get analysisLocalSaved => '分析在本机运行，完成后会自动保存结果。';

  @override
  String elapsed(Object duration) {
    return '已用 $duration';
  }

  @override
  String remaining(Object duration) {
    return '还需 $duration';
  }

  @override
  String get prepareLocalAnalysis => '准备分析';

  @override
  String processedFrames(Object processed, Object total) {
    return '$processed / $total 帧';
  }

  @override
  String get output => '输出';

  @override
  String get optional => '可选';

  @override
  String get outputMode => '输出方式';

  @override
  String get configureProject => '配置分析项目';

  @override
  String get confirmProjectSteps => '按步骤确认视频、分析范围和篮筐区域，最后再开始分析。';

  @override
  String get chooseVideoLastStep => '先选一段固定机位比赛录像，配好范围和篮筐就能开始分析。';

  @override
  String get relinkVideo => '重新定位视频';

  @override
  String get replaceVideo => '更换视频';

  @override
  String get nextStep => '下一步';

  @override
  String get confirmAndStartAnalysis => '确认配置并开始分析';

  @override
  String get detectRegionStep => '篮筐区域';

  @override
  String get confirm => '确认';

  @override
  String get rangeEditorHint =>
      '播放片段会在范围内循环；拖动两端、拖到边缘可继续延长，或用 I / O 把当前位置设为开始 / 结束。原视频不会被修改。';

  @override
  String get rangeManualHint => '已定位到当前画面，用 I / O 定好起止时间后添加。';

  @override
  String get rangePlayClip => '播放片段（Space）';

  @override
  String get rangePause => '暂停（Space）';

  @override
  String get rangePreviewEnding => '预览结尾';

  @override
  String get rangeStatusInside => '范围内';

  @override
  String get rangeStatusBefore => '范围前';

  @override
  String get rangeStatusAfter => '范围后';

  @override
  String rangePosition(String time) {
    return '当前位置 $time';
  }

  @override
  String rangeSummary(String start, String end, String duration) {
    return '片段 $start – $end · $duration';
  }

  @override
  String get rangeSetStart => '设为开始（I）';

  @override
  String get rangeSetEnd => '设为结束（O）';

  @override
  String get rangeExtendStart => '开头 −2 秒';

  @override
  String get rangeExtendEnd => '结尾 +2 秒';

  @override
  String get rangeExtendBoth => '前后各 +2 秒';

  @override
  String get rangeLegendEvent => '进球时刻';

  @override
  String get rangeLegendOriginal => '原范围';

  @override
  String get rangeTimelineLabel => '片段时间轴';

  @override
  String get reviewClearFilters => '清除筛选';

  @override
  String get reviewMoreActions => '更多操作';

  @override
  String get reviewAddMissed => '补漏片段';

  @override
  String get reviewNeverNearRim => '系统判非投篮：球没到篮筐';

  @override
  String get reviewUndoLast => '撤销上一步';

  @override
  String get reviewAdjustRange => '调整范围';

  @override
  String get reviewNote => '备注';

  @override
  String get reviewScores => '评分';

  @override
  String get reviewSignals => '信号';

  @override
  String get reviewCurrentClip => '当前片段';

  @override
  String get reviewAnalysisDetails => '分析详情';

  @override
  String get exportOutputMode => '输出方式';

  @override
  String get exportMergeTitle => '合并成一个视频';

  @override
  String get exportMergeDescription => '按时间顺序拼接为一个 MP4，适合直接分享。';

  @override
  String get exportSeparateTitle => '每个片段单独导出';

  @override
  String get exportSeparateDescription => '每段一个文件，放进同一个文件夹，适合二次剪辑。';

  @override
  String exportStartButton(int count) {
    return '导出 $count 个片段';
  }

  @override
  String get exportRecent => '最近导出';

  @override
  String get exportRunningTitle => '正在导出';

  @override
  String get homeContinueTitle => '继续上次';

  @override
  String get homeContinueReview => '继续审核';

  @override
  String get homeContinueSetup => '继续配置';

  @override
  String get homeNoCurrentProject => '还没有打开的项目';

  @override
  String get homeNoCurrentProjectDescription => '新建项目，或从下方最近项目中打开一个继续。';

  @override
  String get homeSupportedFormats => 'MP4 · MOV · M4V · AVI · MKV · 不改原视频';

  @override
  String get homeCandidates => '片段';

  @override
  String get homeKept => '进球';

  @override
  String get homeExcluded => '未进';

  @override
  String get homeStatusPending => '待审核';

  @override
  String get homeStatusExported => '已导出';

  @override
  String get homeStatusEmpty => '暂无片段';

  @override
  String get homeStatusMissingVideo => '视频缺失';

  @override
  String get homeStatusAnalyzing => '分析中';

  @override
  String get homeProjectActions => '项目操作';

  @override
  String importNextTo(String step) {
    return '下一步：$step';
  }

  @override
  String get importConfirmStep => '确认并分析';

  @override
  String get importReplacesCandidates => '重新分析后会替换现有片段';

  @override
  String get importRangeAnalyzed => '分析时长';

  @override
  String get importRangeExcluded => '跳过时长';

  @override
  String importRangeCoverage(String total, int percent) {
    return '全片 $total · 分析其中 $percent%';
  }

  @override
  String importQueueAnalyzeReady(int count) {
    return '分析已就绪的 $count 段';
  }

  @override
  String importQueueReadyCount(int count) {
    return '$count 段已就绪';
  }

  @override
  String get importQueueNoneReady => '暂时没有可分析的段';

  @override
  String get importQueueAllCompleted => '所有视频段都已分析完成';

  @override
  String importQueueNeedsHoop(int count, String segments) {
    return '第 $segments 段待确认篮筐，本次暂不分析';
  }

  @override
  String importQueueSourceMissing(int count, String segments) {
    return '第 $segments 段原视频找不到，本次暂不分析';
  }

  @override
  String importQueueConfirmHoop(int segment) {
    return '确认第 $segment 段篮筐';
  }

  @override
  String importQueueRelink(int segment) {
    return '重新定位第 $segment 段';
  }

  @override
  String importQueueConfirmAfterAnalysis(int segment) {
    return '本轮分析结束后可确认第 $segment 段';
  }

  @override
  String importQueueRelinkAfterAnalysis(int segment) {
    return '本轮分析结束后可重新定位第 $segment 段';
  }

  @override
  String importQueueConfirmAfterExport(int segment) {
    return '导出结束后可确认第 $segment 段';
  }

  @override
  String importQueueRelinkAfterExport(int segment) {
    return '导出结束后可重新定位第 $segment 段';
  }

  @override
  String get importSegmentSeparator => '、';

  @override
  String get importSetStart => '设为起点';

  @override
  String get importSetEnd => '设为终点';

  @override
  String get importSummaryTitle => '配置摘要';

  @override
  String get importEdit => '修改';

  @override
  String get importAnalysisMode => '分析模式';

  @override
  String get importStandardDescription => '完整检测，漏检更少。';

  @override
  String get importFastDescription => '降低画质快速扫描，耗时更短，但可能漏掉少量进球。';

  @override
  String get importRecommended => '推荐';

  @override
  String get importClipLengthHint => '审核时仍可单独调整每个片段';

  @override
  String importClipTotal(int seconds) {
    return '每段 $seconds 秒';
  }

  @override
  String importEstimate(String estimate) {
    return '预计耗时 $estimate（实际受视频清晰度和电脑性能影响）';
  }

  @override
  String reviewProgress(int done, int total) {
    return '已审核 $done / $total';
  }

  @override
  String get homeDropHint => '也可以把一段或多段视频拖到这里';

  @override
  String get homeDropActive => '松开即可新建项目';

  @override
  String get homeDropUnsupported => '不支持这个文件，请拖入 MP4、MOV、M4V、AVI 或 MKV 视频';

  @override
  String get mobileWhatToExport => '导出哪些';

  @override
  String get mobileAllTags => '全部标签';

  @override
  String get mobileOnePerClip => '每段一个视频';

  @override
  String get mobileOneMerged => '合成一个视频';

  @override
  String get mobileOnePerTag => '每个标签一个视频';

  @override
  String get mobileCropGuide => '怎么裁的';

  @override
  String mobileClipsTotal(String time) {
    return '片段共 $time';
  }

  @override
  String get mobileViewProgress => '查看进度';

  @override
  String mobileExportReady(int count) {
    return '$count 个视频导出好了';
  }

  @override
  String mobilePortraitReady(int count) {
    return '$count 个竖屏视频导出好了';
  }

  @override
  String get mobileHighlightsReady => '集锦导出好了';

  @override
  String mobileExportPartial(int count, int remaining) {
    return '导出了 $count 个，还差 $remaining 个';
  }

  @override
  String get mobileExportFailed => '没有导出成功';

  @override
  String mobileExportCancelled(int count) {
    return '已取消，留下了 $count 个';
  }

  @override
  String get mobileExportAllAgain => '全部重新导出';

  @override
  String get mobileChangeExportSettings => '换设置再导';

  @override
  String mobileRetryExportCount(int count) {
    return '重新导出 $count 个视频？';
  }

  @override
  String mobileExistingExportsKept(int count) {
    return '已有的 $count 个留在导出历史';
  }

  @override
  String mobileSaveExportCount(int count) {
    return '保存 $count 个到相册';
  }

  @override
  String mobileExportFileCount(int count) {
    return '文件 · $count';
  }

  @override
  String get mobileExportShareError => '分享失败';

  @override
  String get mobileExportSaveError => '保存到相册失败';

  @override
  String get mobileExportSelectFiles => '先选文件，再分享或保存';

  @override
  String mobileExportClipFailed(int clip, String time) {
    return '第 $clip 段（$time）没成功';
  }

  @override
  String get mobileFailedMerge => '合并没成功';

  @override
  String get mobileExportDidNotFinish => '导出没做完';

  @override
  String get mobileExportCheckingFiles => '正在检查本机文件…';

  @override
  String mobileExportSelected(int count, int total) {
    return '已选 $count / $total';
  }

  @override
  String get mobileExportKeepOpen => '请保持本页打开，不要锁屏。后台导出可能中断。';

  @override
  String get mobileExportWaiting => '等上一次导出结束';

  @override
  String get mobileExportStopWaiting => '取消等待';

  @override
  String get mobileExportStopUnconfirmed => '还没确认停下';

  @override
  String get mobileExportCanQueue => '上一次还没确认停下。新导出会等它结束。';

  @override
  String get mobileExportRestartHistory => '重启后可在导出历史里查看已有文件，或接着导未完成的任务。';

  @override
  String get exportContinue => '继续导出';

  @override
  String get exportStartNew => '开始新的导出';

  @override
  String get exportSkip => '跳过此项并继续';

  @override
  String get exportCompletedWithSkips => '导出完成，有几段被跳过';

  @override
  String get exportRecoveryUnavailable => '这次导出没法接着跑了，请刷新记录或重新导出。';

  @override
  String exportRecoveryFailedItem(int number) {
    return '第 $number 段导出失败';
  }

  @override
  String exportRecoveryCounts(int succeeded, int failed, int skipped) {
    return '成功 $succeeded · 失败 $failed · 跳过 $skipped';
  }

  @override
  String get portraitStandaloneTitle => '横屏转竖屏';

  @override
  String get portraitStandaloneDescription => '选择一个已剪好的横屏视频，预览并导出为 9:16。';

  @override
  String get portraitChooseSource => '选择横屏视频';

  @override
  String get portraitChangeSource => '更换视频';

  @override
  String get portraitVideoType => '视频';

  @override
  String get portraitInspecting => '正在读取视频';

  @override
  String get portraitTracking => '正在跟踪篮球';

  @override
  String get portraitEncoding => '正在生成 9:16 预览';

  @override
  String get portraitSaving => '正在保存竖屏视频';

  @override
  String get portraitCancelling => '正在取消';

  @override
  String get portraitCancelled => '已取消转换，可重新选择视频。';

  @override
  String get portraitSaveCancelled => '已取消导出，可再次导出预览。';

  @override
  String get portraitLandscapeRequired => '请选择横屏视频。竖屏与方形视频无法转换。';

  @override
  String get portraitReadFailed => '无法读取视频，请确认文件存在且能正常播放。';

  @override
  String get portraitPrepareFailed => '生成竖屏视频失败，请重新选择视频后重试。';

  @override
  String get portraitSaveFailed => '保存竖屏视频失败，请更换目录后重试。';

  @override
  String get portraitPreviewFailed => '无法播放预览。';

  @override
  String get portraitNoTracking => '这段没跟稳篮球，请先预览看看画面切得准不准。';

  @override
  String get portraitPreview => '9:16 预览';

  @override
  String get portraitPlay => '播放';

  @override
  String get portraitPause => '暂停';

  @override
  String get portraitExport => '导出竖屏视频';

  @override
  String get portraitExported => '竖屏视频已保存';

  @override
  String get mobileExportCancelling => '正在取消导出…';

  @override
  String mobileExportTrySaveRemaining(int count) {
    return '继续保存 $count 个';
  }

  @override
  String get mobileExportSaveAgain => '再次保存所选文件';

  @override
  String get mobileExportSaved => '已保存到相册';

  @override
  String get mobileExportSavedToday => '已保存到相册，按今天时间排最前';

  @override
  String mobileExportMissingFiles(int count) {
    return '$count 个文件已不存在';
  }

  @override
  String get mobileExportMissingFilesDetails => '失效文件清单';

  @override
  String mobileExportUnavailableFile(String name) {
    return '本机文件已不可用：$name';
  }

  @override
  String get mobileExportSelectAll => '全选';

  @override
  String get mobileExportClearSelection => '全不选';

  @override
  String mobileExportSavedSkipped(int count) {
    return '所选里 $count 个存过，不重复存';
  }

  @override
  String mobileExportClipPlan(int count) {
    return '将导出 $count 段';
  }

  @override
  String get shooterStart => '识别投篮人';

  @override
  String shooterCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 段可识别',
      zero: '暂无可识别的片段',
    );
    return '$_temp0';
  }

  @override
  String get shooterNone => '不选名单';

  @override
  String get shooterRoster => '本场名单';

  @override
  String get shooterGroups => '查看分组';

  @override
  String get shooterPending => '待辨认';

  @override
  String get shooterChange => '换人';

  @override
  String get shooterUndo => '撤销纠错';

  @override
  String get shooterTitle => '投篮人';

  @override
  String get shooterSearch => '搜索姓名';

  @override
  String get shooterSearchRoster => '搜索名单或姓名';

  @override
  String get shooterNew => '新建投篮人';

  @override
  String get shooterName => '投篮人姓名';

  @override
  String get shooterRename => '改名字';

  @override
  String get shooterMerge => '整组换人或合并';

  @override
  String get shooterSaveRef => '留作参考图';

  @override
  String get shooterReferenceHint => '确认是本人再保存，方便下次自动认出他。';

  @override
  String get shooterRerun => '重新识别投篮人';

  @override
  String get shooterRerunTitle => '重新识别投篮人？';

  @override
  String get shooterRerunImpact => '会重新自动分组，你手动分好的人和片段都会保留。';

  @override
  String get shooterRetry => '重试';

  @override
  String get shooterCancel => '取消';

  @override
  String get shooterClose => '关闭';

  @override
  String get shooterDone => '完成';

  @override
  String get shooterExport => '按投篮人导出';

  @override
  String get shooterLegacy => '按筛选导出';

  @override
  String get shooterExportHint => '每人导出一个视频，跳过未进和待辨认片段';

  @override
  String get shooterAll => '全部投篮人';

  @override
  String get shooterNoMatches => '没有匹配项';

  @override
  String get shooterFailed => '识别失败';

  @override
  String get shooterCancelled => '识别已取消';

  @override
  String get shooterLoading => '正在读取项目数据';

  @override
  String shooterProgress(int progress) {
    return '正在识别 · $progress%';
  }

  @override
  String shooterGroupSummary(int count, int pending) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已分成 $count 组',
      zero: '暂无分组',
    );
    return '$_temp0 · $pending 段待辨认';
  }

  @override
  String exportScopeFilterValue(String label, String value) {
    return '$label：$value';
  }

  @override
  String get exportScopeAnyTag => '不限标签';

  @override
  String get exportScopeNoSelection => '未选';

  @override
  String exportScopeOwners(int assigned, int unknown) {
    return '已分好投篮人 $assigned 段，待辨认 $unknown 段（都会导出）';
  }

  @override
  String exportScopeShooterFiles(int count) {
    return '共导出 $count 个 MP4，每人一个视频';
  }

  @override
  String get exportScopeFilename => '以投篮人姓名命名（重名自动加 _2 区分）。';

  @override
  String shooterClips(int count) {
    return '$count 段';
  }

  @override
  String get shooterMore => '显示全部';

  @override
  String get shooterReload => '重新读取';

  @override
  String shooterAnonymous(int number) {
    return '球员 $number';
  }

  @override
  String get shooterReviewRef => '核对出手图';

  @override
  String get shooterRosterPerson => '这是名单里的人';

  @override
  String get shooterBusy => '其他分析或导出任务正在运行';

  @override
  String get shooterWaitExport => '识别完成后可开始导出';

  @override
  String get shooterWatch => '看原视频';

  @override
  String get shooterSourceMissing => '部分视频无法读取';

  @override
  String get shooterSourceChanged => '片段有变动';

  @override
  String shooterRecheck(String name) {
    return '待复核 · 原投篮人 $name';
  }

  @override
  String get shooterKeepPrevious => '沿用原人';

  @override
  String get shooterKeepPending => '保持待辨认';

  @override
  String shooterOrphans(int count) {
    return '恢复之前分好的人 · $count';
  }

  @override
  String shooterOldDecision(String name) {
    return '之前归给 $name';
  }

  @override
  String get shooterChooseTarget => '请选择同一视频中对应的新片段';

  @override
  String get shooterNoTarget => '这段视频里没有可对应上的待辨认片段。';

  @override
  String shooterOldClip(String clip) {
    return '旧片段 $clip';
  }

  @override
  String get shooterHelp => '怎么用';

  @override
  String get shooterHelpBody => '按投篮人分组时可能认错人。看不准的片段会放到待辨认。';

  @override
  String get shooterHelpDetails => '人被挡住、穿同款球衣或拍摄角度变了，都可能分错。可看原视频，认出投篮人后再换人。';

  @override
  String get shooterShowDetails => '展开分组说明';

  @override
  String get shooterHideDetails => '收起分组说明';

  @override
  String get shooterGotIt => '知道了';

  @override
  String get shooterOptions => '投篮人选项';

  @override
  String get shooterViewImage => '查看大图';

  @override
  String get shooterImageMissing => '未生成出手图';

  @override
  String get shooterImageFileMissing => '找不到出手图';

  @override
  String get shooterImageUnreadable => '出手图打不开';

  @override
  String get shooterZoomIn => '放大';

  @override
  String get shooterZoomOut => '缩小';

  @override
  String get shooterFit => '适合窗口';

  @override
  String get shooterHelpResults => '分组可能有误，可以打开核对。看不准的片段会放到待辨认。';

  @override
  String get shooterHelpRunning => '可以继续审核片段。';

  @override
  String get shooterReadFailed => '暂时读不到投篮人分组';

  @override
  String get shooterWaitForGroups => '正在等待投篮人分组';

  @override
  String get shooterWaitForRefresh => '任务结束后自动更新。';

  @override
  String get shooterErrorDetails => '查看完整原因';

  @override
  String get shooterWorkspaceTitle => '整理投篮人分组';

  @override
  String shooterBatchTitle(String name) {
    return '建议投篮人 · $name';
  }

  @override
  String get shooterBatchConfirm => '确认这一批';

  @override
  String get shooterIndividual => '逐段辨认';

  @override
  String get shooterBack => '返回';

  @override
  String get shooterBackToGroups => '返回分组';

  @override
  String get shooterLeaveSelection => '要放弃这次选择并返回吗？';

  @override
  String get shooterKeepEditing => '继续整理';

  @override
  String get shooterHelpPreview =>
      '鼠标移到卡片上会放大并循环播放（进球前 3 秒到后 1 秒）。按空格播放或暂停，点右上角可看原视频；卡片左下角的放大镜可放大看投篮人特写。';

  @override
  String get shooterHelpMove =>
      '点击选中片段（Shift 连选、⌘/Ctrl 多选），拖到左侧人名、点底部的名单球友，或按分组前的字母键归组，分完自动跳下一段。';

  @override
  String get shooterHelpBatch =>
      '方向键切段，Enter 确认推荐人选；顶部出现「很像某人」提示时可勾选核对、一键归入；Esc 取消勾选，⌘/Ctrl+A 全选，⌘/Ctrl+Z 撤销。';

  @override
  String shooterWorkspaceHintSelected(int count, String nonShotKey) {
    return '已选 $count 段 · 拖到左侧分组，或按分组前的字母键 · $nonShotKey 非投篮';
  }

  @override
  String shooterWorkspaceHintShort(String nonShotKey) {
    return '拖拽或按分组前的字母键 · 空格播放 · V 看原视频 · $nonShotKey 非投篮';
  }

  @override
  String shooterWorkspaceHint(String undoKey, String nonShotKey) {
    return '拖拽卡片到左侧分组，或按分组前的字母键 · 空格播放 · V 看原视频 · $nonShotKey 非投篮 · $undoKey 撤销';
  }

  @override
  String get shooterSelectAll => '全选';

  @override
  String get shooterInvertSelection => '反选';

  @override
  String get shooterClearSelection => '全不选';

  @override
  String get shooterLoopPreparing => '正在生成预览';

  @override
  String get shooterLoopPaused => '预览已暂停';

  @override
  String get shooterLoopLabel => '循环预览';

  @override
  String get shooterCreateGroup => '新建分组';

  @override
  String shooterDefaultGroupName(int number) {
    return '新分组 $number';
  }

  @override
  String get shooterDropCreateGroup => '松手新建分组';

  @override
  String get shooterWorkspaceTarget => '目标投篮人';

  @override
  String get shooterWorkspaceSelect => '选择片段';

  @override
  String get shooterWorkspaceChange => '更改投篮人';

  @override
  String get shooterWorkspaceConfirm => '确认更改';

  @override
  String get shooterWorkspaceEmpty => '这组还没有片段';

  @override
  String shooterWorkspaceSelected(int count) {
    return '已选 $count 段';
  }

  @override
  String get shooterWorkspacePickTarget => '在左侧选择目标投篮人';

  @override
  String shooterWorkspaceDestination(int count, String name) {
    return '已选 $count 段 · 改到「$name」';
  }

  @override
  String shooterWorkspaceMoved(int count, String name) {
    return '已将 $count 段改到「$name」';
  }

  @override
  String get shooterRemoveFromGame => '从本场移除';

  @override
  String shooterRemoveTitle(Object name) {
    return '从本场移除“$name”？';
  }

  @override
  String get shooterRemoveImpact => '他的片段会回到「待辨认」，名单和其他比赛里仍会保留。';

  @override
  String shooterRemovedFromGame(Object name) {
    return '已从本场移除“$name”';
  }

  @override
  String get shooterWorkspaceUndone => '已撤销更改';

  @override
  String get shooterWorkspaceExportGroup => '导出当前分组';

  @override
  String shooterWorkspaceVideo(int number) {
    return '视频 $number';
  }

  @override
  String get shooterWorkspaceUnavailable => '原视频无法播放';

  @override
  String get shooterWorkspacePause => '暂停片段';

  @override
  String get shooterWorkspacePlay => '播放片段';

  @override
  String get shooterConfirmPerson => '确认投篮人';

  @override
  String get shooterRejectReference => '图不是他';

  @override
  String get shooterRestoreReference => '恢复使用这张图';

  @override
  String shooterSuggestionEnter(String name) {
    return '$name · 按 Enter 确认';
  }

  @override
  String get exportPreviewChoose => '预览并挑选片段';

  @override
  String get exportPreviewShortcuts =>
      '↑/↓ 上一段/下一段 · 空格 播放/暂停 · C 选中并继续 · X 不导出并继续';

  @override
  String get exportPreviewDone => '完成';

  @override
  String get exportPreviewUndo => '撤销移除';

  @override
  String get exportPreviewRemove => '从本次导出移除';

  @override
  String exportPreviewIncluded(int included, int total) {
    return '已选 $included / $total 段';
  }

  @override
  String get exportPreviewReady => '9:16 竖屏预览';

  @override
  String get exportPreviewLoading => '正在生成竖屏预览…';

  @override
  String get exportPreviewFailed => '无法播放这段的导出预览。';

  @override
  String get exportPreviewRetry => '重试';

  @override
  String get exportPreviewEmpty => '请勾选片段后预览';

  @override
  String exportPreviewSegment(int number) {
    return '视频 $number';
  }

  @override
  String exportPreviewFileCount(int count) {
    return '$count 个 MP4';
  }

  @override
  String get exportPreviewUntagged => '未标记';

  @override
  String exportPreviewOverlapping(String range) {
    return '合并后时间 $range';
  }

  @override
  String get exportPreviewPrepareAll => '提前准备全部';

  @override
  String get exportPreviewChecking => '正在核对预览…';

  @override
  String get exportPreviewRemaining => '准备剩余片段';

  @override
  String exportPreviewPreparing(int done, int total) {
    return '已就绪 $done/$total';
  }

  @override
  String exportPreviewPreloading(int done, int total) {
    return '正在生成预览 · $done/$total';
  }

  @override
  String exportPreviewPrepared(int done, int total) {
    return '已全部就绪 $done/$total';
  }

  @override
  String exportPreviewPrepareRetry(int retry, int total) {
    return '重试未就绪的 $retry / $total 段';
  }

  @override
  String get exportPreviewPrepareCancel => '取消准备';

  @override
  String get reviewStatusMissed => '未进';

  @override
  String get reviewStatusNonShot => '非投篮';

  @override
  String get reviewMarkNonShot => '非投篮';

  @override
  String reviewMarkNonShotShort(String keys) {
    return '非投篮 ($keys)';
  }

  @override
  String get reviewMarkNonShotTooltip => '标为非投篮（不算投篮、不删原视频，随时可找回）';

  @override
  String get reviewRestoreClip => '恢复';

  @override
  String get reviewRestoreClipTooltip => '放回原列表并保留分数';

  @override
  String get reviewRestoreHint => '恢复后会放回原列表并保留分数';

  @override
  String reviewNonShotBanner(int count) {
    return '非投篮 · $count 段（不算投篮，不删原视频）';
  }

  @override
  String get reviewBackToReview => '返回审核';

  @override
  String get reviewPointsLabel => '分值';

  @override
  String get reviewPointsOne => '1分 (罚球)';

  @override
  String get reviewPointsThree => '3分';

  @override
  String get reviewPointsOneBadge => '1分';

  @override
  String get reviewPointsThreeBadge => '3分';

  @override
  String reviewPointsTooltipOne(String mod) {
    return '标 1 分（罚球），再按或按 ${mod}0 回默认 2 分';
  }

  @override
  String reviewPointsTooltipThree(String mod) {
    return '标 3 分，再按或按 ${mod}0 回默认 2 分';
  }

  @override
  String get reviewTagsLabel => '标签';

  @override
  String get reviewFrequentTags => '常用标签';

  @override
  String get reviewAddTag => '+ 标签';

  @override
  String reviewNeverNearRimGroup(int count) {
    return '没到篮筐 $count 段（不算命中率）';
  }

  @override
  String get reviewNeverNearRimHelp => '这些片段球没靠近篮筐，不算投篮；展开可改回。';

  @override
  String reviewNonShotFirstHint(String keys) {
    return '「未进」会算入命中率；不是投篮可按 V / $keys 标为「非投篮」，不删原视频，随时可在顶栏找回。';
  }

  @override
  String get reviewInspectorNavHint => '空格 播放 · ↑↓ 切段';

  @override
  String get reviewDecisionKeep => '进球';

  @override
  String get reviewDecisionMissed => '未进';

  @override
  String shooterWorkspaceMarkedNonShot(int count) {
    return '已将 $count 段标为非投篮';
  }

  @override
  String get shortcutsModalSubtitle => '按当前所在页面分组查看常用操作';

  @override
  String get shortcutsTabReview => '审核工作台';

  @override
  String get shortcutsTabShooters => '投篮人整理';

  @override
  String get shortcutsTabPortrait => '9:16 竖屏挑选';

  @override
  String get shortcutsGroupDecision => '判定与状态';

  @override
  String get shortcutsGroupPointsTags => '分值与标记';

  @override
  String get shortcutsGroupPlayback => '播放与导航';

  @override
  String get shortcutsGroupRange => '调整范围窗口';

  @override
  String get shortcutsGroupFilterTip => '筛选提示';

  @override
  String get shortcutsFilterTipBody =>
      '未标分的球默认算 2 分。标为「非投篮」的片段放在右侧顶栏「非投篮」里，随时可找回。';

  @override
  String get shortcutsPlatformNote => 'Windows 端 ⌘ 对应 Ctrl，⌥ 对应 Alt';

  @override
  String get shortcutsCloseEsc => '关闭 (Esc)';

  @override
  String get shortcutsReviewKeep => '判为进球';

  @override
  String get shortcutsReviewMissed => '判定为未进（计入命中率）';

  @override
  String get shortcutsReviewNonShot => '标为非投篮（不算投篮，不删原视频）';

  @override
  String get shortcutsReviewSkip => '跳过当前片段';

  @override
  String get shortcutsReviewUndo => '撤销上一步操作';

  @override
  String get shortcutsReviewPointOne => '标 1 分（罚球），再按回默认 2 分';

  @override
  String get shortcutsReviewPointThree => '标 3 分，再按回默认 2 分';

  @override
  String get shortcutsReviewPointClear => '清除分值（回默认 2 分）';

  @override
  String get shortcutsReviewTags => '打标签（0 清除）';

  @override
  String get shortcutsReviewShooters => '快速归属投篮人（支持未进片段）';

  @override
  String get shortcutsReviewPlay => '播放 / 暂停当前片段';

  @override
  String get shortcutsReviewPrevNext => '切换上一段 / 下一段';

  @override
  String get shortcutsReviewSeek => '后退 / 前进 2 秒（加 Shift 微调 0.1 秒）';

  @override
  String get shortcutsReviewAnnotations => '显示 / 隐藏球路标注';

  @override
  String get shortcutsReviewLoop => '开关片段循环播放';

  @override
  String get shortcutsReviewAudio => '静音 / 音量 -10% / +10%';

  @override
  String get shortcutsShooterMove => '切换片段';

  @override
  String get shortcutsShooterPlay => '播放 / 暂停当前片段';

  @override
  String get shortcutsShooterOriginal => '看原视频';

  @override
  String get shortcutsShooterConfirm => '按推荐归组';

  @override
  String get shortcutsShooterAssign =>
      '按分组前的字母键，快速归入第 1–18 个投篮人（A S D F G · Q W E R T · H J K L · Y U I O）';

  @override
  String get shortcutsShooterNonShot => '标为非投篮（不算投篮，不删原视频）';

  @override
  String get shortcutsShooterSelectAll => '全选当前分组卡片';

  @override
  String get shortcutsShooterUndo => '撤销上一步操作';

  @override
  String get shortcutsShooterClear => '清除选择';

  @override
  String get shortcutsPortraitPrevNext => '切换上一段 / 下一段';

  @override
  String get shortcutsPortraitPlay => '播放 / 暂停竖屏预览';

  @override
  String get shortcutsPortraitKeep => '导出这个片段';

  @override
  String get shortcutsPortraitExclude => '不导出这个片段';

  @override
  String get statsTitle => '比赛数据';

  @override
  String get statsByShooter => '按投篮人';

  @override
  String get statsByTag => '按标签';

  @override
  String get statsExportCsv => '导出表格 (CSV)';

  @override
  String get statsCsvTypeLabel => 'CSV 表格';

  @override
  String get statsCsvExported => '比赛数据已导出';

  @override
  String statsCsvExportFailed(String error) {
    return '导出表格失败：$error';
  }

  @override
  String get statsTotalPoints => '总得分';

  @override
  String get statsPointsUnit => '分';

  @override
  String get statsDefaultTwoHint => '未标分的球默认算 2 分';

  @override
  String get statsOverallHitRate => '总命中率';

  @override
  String statsEffectiveAttempts(int made, int attempts) {
    return '进 $made / 共 $attempts 投';
  }

  @override
  String statsFieldGoalRate(String rate) {
    return '两分+三分 $rate';
  }

  @override
  String get statsShotBreakdown => '投篮分布';

  @override
  String statsMadeCount(int count) {
    return '$count 进球';
  }

  @override
  String statsMissedCount(int count) {
    return '$count 未进';
  }

  @override
  String statsMissedSplit(int manual, int auto) {
    return '手动判没进 $manual · 系统判没进 $auto';
  }

  @override
  String get statsFreeThrowLabel => '罚球 (1分)';

  @override
  String get statsTwoPointLabel => '两分 (默认)';

  @override
  String get statsThreePointLabel => '三分 (3分)';

  @override
  String get statsTableShooterTitle => '按投篮人统计';

  @override
  String get statsTableTagTitle => '按标签统计';

  @override
  String get statsTableTagNote => '多标签片段分别计入各标签，各行不相加汇总';

  @override
  String get statsColShooter => '投篮人';

  @override
  String get statsColTag => '标签';

  @override
  String get statsColPoints => '得分';

  @override
  String get statsColMadeAttempts => '命中/出手';

  @override
  String get statsColHitRate => '命中率';

  @override
  String get statsColTwoPt => '两分';

  @override
  String get statsColThreePt => '三分';

  @override
  String get statsColFreeThrow => '罚球';

  @override
  String get statsUnassignedShooter => '未归属';

  @override
  String get statsUntagged => '未标记';

  @override
  String get statsTimeBucketsTitle => '每 10 分钟进球分布';

  @override
  String statsBucketLabel(int start, int end) {
    return '$start–$end 分';
  }

  @override
  String statsBucketSegmentLabel(int segment, int start, int end) {
    return '第 $segment 段 $start–$end 分';
  }

  @override
  String statsBucketCount(int count) {
    return '$count 球';
  }

  @override
  String statsFootnoteWithUnreviewed(int count) {
    return '$count 段疑似还没看，暂不算命中率 · 未标分的球默认算 2 分';
  }

  @override
  String get statsFootnoteDefaultTwo => '未标分的球默认算 2 分';

  @override
  String statsFootnoteNonShots(int total, int manual, int auto) {
    return '未计入 $total 段非投篮（手动 $manual · 球没到筐 $auto）';
  }

  @override
  String get mobileReviewHintNonShot =>
      '「未进」算投丢、计命中率；不是投篮的片段可点底部「非投篮」标记，不删原视频，随时可在顶栏「非投篮」找回。';

  @override
  String get mobileReviewPointsHint => '默认 2 分';

  @override
  String mobileReviewMoreTitle(int index) {
    return '片段 #$index · 更多操作';
  }

  @override
  String get mobileReviewEditNote => '添加或编辑备注';

  @override
  String get mobileReviewMarkNonShotTitle => '标为非投篮';

  @override
  String get mobileReviewMarkNonShotDesc => '不算入命中率，不删原视频，随时能找回';

  @override
  String mobileReviewViewNonShots(int count) {
    return '查看非投篮片段 ($count)';
  }

  @override
  String get mobileReviewGoRestore => '去恢复';

  @override
  String mobileReviewRestoreSheetTitle(int count) {
    return '非投篮片段 ($count)';
  }

  @override
  String get mobileReviewRestoreSheetDesc => '不删原视频，点恢复放回原列表并保留分数';

  @override
  String mobileReviewRestoreWasStatus(String status) {
    return '原：$status';
  }

  @override
  String get mobileReviewAllNonShotEmpty => '当前没有可审核片段';

  @override
  String mobileReviewAllNonShotDetail(int count) {
    return '已有 $count 段标为非投篮，随时可找回。';
  }

  @override
  String get mobileReviewRestoredAll => '已全部恢复';

  @override
  String get mobileReviewGoalButton => '进球';

  @override
  String get mobileReviewMarkGoalButton => '改判进球';

  @override
  String get mobileReviewMarkMissedButton => '改判未进';

  @override
  String get mobileReviewRestoreOriginalButton => '恢复原状态';

  @override
  String get mobileReviewNonShotEmptyTitle => '还没有非投篮片段';

  @override
  String get mobileReviewNonShotEmptyDetail =>
      '不是投篮的片段可点底部「非投篮」归入这里，不删原视频，随时可恢复。';

  @override
  String get mobileReviewMissedDone => '已判未进';

  @override
  String get mobileReviewTileManualMissed => '手动判没进';

  @override
  String get mobileReviewTileAutoMissed => '系统判没进';

  @override
  String get mobileReviewTileNotNearRim => '球没到筐';

  @override
  String get mobileStatsShareCsv => '分享 CSV';

  @override
  String get mobileStatsEntryAction => '查看 / 分享 CSV';

  @override
  String mobileStatsEntrySummary(
    int points,
    String rate,
    int made,
    int attempts,
  ) {
    return '$points 分 · 命中率 $rate ($made/$attempts)';
  }

  @override
  String get mobileStatsEntryEmpty => '0 分 · 命中率 —';

  @override
  String get mobileStatsSortedByPoints => '按得分排序';

  @override
  String mobileStatsMissedSplit(int manual, int auto) {
    return '手动判没进 $manual · 系统判没进 $auto';
  }

  @override
  String mobileStatsUnreviewedLine(int count) {
    return '$count 段疑似还没看，暂不算命中率';
  }

  @override
  String mobileStatsCsvShareFailed(String error) {
    return '分享 CSV 失败：$error';
  }

  @override
  String mobileStatsTimeBucketsCustom(int minutes) {
    return '每 $minutes 分钟进球分布';
  }

  @override
  String get mobileExportNonShotExcluded => '已自动跳过非投篮片段';

  @override
  String get reviewInspectorEmptyHint => '当前筛选下暂无片段，可切换上方页签查看';

  @override
  String get exportTabClips => '导出集锦';

  @override
  String get exportTabStats => '比赛数据';

  @override
  String get exportViewFullStats => '查看完整统计';

  @override
  String get exportStatsEmptyTitle => '暂无比赛数据';

  @override
  String get exportStatsEmptyBody => '分析出片段后，这里会自动统计得分和命中率。';

  @override
  String get statsShooterUnassignedMissNotice =>
      '自动分组默认只认进球，未进暂未归人，所以先不显示个人命中率。';

  @override
  String get statsHitRateHelpBody =>
      '为什么个人命中率显示 — ？\n自动投篮人分组默认只识别进球，投丢的球还在「未归属」里；只按进球算会满屏 100%，没有参考价值。\n\n想看某位球员的真实命中率，只需两步：\n1. 去审核页「未进」里，把他的投丢片段归到他名下（可用键盘 A–L 快速归人）；\n2. 顺手把不是投篮的片段按删除键标为「非投篮」，算出来的命中率就会更准。';

  @override
  String get statsHitRateHelpTooltip => '为什么显示 — ？';

  @override
  String statsMadeWithShare(int made, String share) {
    return '$made 球 · $share';
  }

  @override
  String get statsMadeOnlyZero => '0 球';

  @override
  String get statsHighlightsTitle => '本场亮点';

  @override
  String get statsHighlightScoringLeader => '得分王';

  @override
  String statsHighlightScoringLeaderDetail(int points, int made, String share) {
    return '$points 分（$made 球，占全场 $share）';
  }

  @override
  String get statsHighlightLongestStreak => '全场最长连进';

  @override
  String statsHighlightStreakValue(int count) {
    return '最高连进 $count 球';
  }

  @override
  String statsHighlightStreakSegment(int segment, String range) {
    return '第 $segment 段 $range';
  }

  @override
  String get statsHighlightHottestPeriod => '火力最旺时段';

  @override
  String statsHighlightPeriodValue(String period, int count) {
    return '$period · $count 球';
  }

  @override
  String get statsHighlightThreePointLeader => '三分王';

  @override
  String statsHighlightThreePointValue(String name, int made) {
    return '$name · $made 记三分';
  }

  @override
  String get statsHighlightFreeThrowLeader => '罚球王';

  @override
  String statsHighlightFreeThrowValue(String name, int made) {
    return '$name · $made 记罚球';
  }

  @override
  String get statsHighlightScoringMix => '得分构成';

  @override
  String statsHighlightScoringMixValue(
    String twoShare,
    String threeShare,
    String ftShare,
  ) {
    return '两分 $twoShare · 三分 $threeShare · 罚球 $ftShare';
  }

  @override
  String get projectTotalClips => '全部片段';

  @override
  String get projectExportReadyClips => '待导出片段';

  @override
  String get homeStatusUncounted => '未统计';

  @override
  String get privacyNote => '隐私说明';

  @override
  String mobileStatsShowOtherRows(int count) {
    return '展开其余 $count 行';
  }

  @override
  String get mobileStatsCollapseRows => '收起';

  @override
  String get mobileReviewPlaybackAssist => '播放辅助';

  @override
  String get mobileReviewAutoReplay => '自动重播';

  @override
  String get mobileReviewShowTrajectory => '显示轨迹';

  @override
  String get mobileExportClipsDetail => '每个片段分别保存';

  @override
  String get mobileExportMergedDetail => '按时间拼成一条集锦';

  @override
  String get mobileExportLabelsDetail => '每个标签分别生成视频';

  @override
  String mobileExportOmittedClips(int count) {
    return '不导出 $count 段';
  }

  @override
  String get mobileStatsHighlightTopTag => '最高分标签';

  @override
  String mobileStatsHighlightTopTagValue(String name, int points, int made) {
    return '$name · $points 分 · $made 球';
  }

  @override
  String get mobileStatsHighlightPrimaryScoring => '主要得分方式';

  @override
  String mobileStatsHighlightPrimaryScoringValue(
    String category,
    int points,
    String share,
  ) {
    return '$category · $points 分（占 $share）';
  }

  @override
  String get mobileExportOriginalShortDesc => '不裁切，比竖屏快';

  @override
  String get mobileExportPortraitShortDesc => '逐帧重编，较慢耗电';

  @override
  String get mobileExportPortraitDesktopTip =>
      '整场长片、投篮人自动分组与竖屏跟球，推荐用 BHE 电脑版（大屏快捷键审球、导出更快）';

  @override
  String get mobileDesktopLearnMore => '了解电脑版';

  @override
  String get mobileDesktopMenuEntry => '电脑版更高效';

  @override
  String get mobileProjectListDesktopTip => '整场长片或竖屏跟球，用 BHE 电脑版审球导出更快';

  @override
  String get mobileDesktopSheetTitle => 'BHE 电脑版';

  @override
  String get mobileDesktopSheetSubtitle =>
      '手机适合随手剪单场；整场长片和精细整理，用 Mac / Windows 电脑版更省时间。';

  @override
  String get mobileDesktopBenefitReviewTitle => '大屏快捷键连审';

  @override
  String get mobileDesktopBenefitReviewBody => '左右切段、一键判球，几百段几分钟审完。';

  @override
  String get mobileDesktopBenefitShootersTitle => '投篮人自动分组';

  @override
  String get mobileDesktopBenefitShootersBody => '自动区分同场球员，按人整理进球与数据。';

  @override
  String get mobileDesktopBenefitExportTitle => '竖屏全程跟球与更快导出';

  @override
  String get mobileDesktopBenefitExportBody => '电脑算力顺滑裁切 9:16，批量导出不发烫。';

  @override
  String get mobileDesktopStoreGuide => '可在 Mac App Store 或电脑端搜索 BHE';

  @override
  String get mobileDesktopOfficialSiteLabel => '电脑版官网';

  @override
  String get mobileDesktopCopyUrl => '复制官网地址';

  @override
  String get mobileDesktopUrlCopied => '已复制官网地址';

  @override
  String get shooterRememberOption => '保存到常用名单';

  @override
  String get shooterReferencePickHint => '确认并选择 1–2 张清晰出手参考照';

  @override
  String shooterReferenceCount(int count) {
    return '已有 $count 张参考照';
  }

  @override
  String get shooterNoReference => '仅姓名，暂无照片';

  @override
  String get shooterRosterNameConflict => '该名单已有同名球友，请修改姓名或明确选择已有球友。';

  @override
  String get shooterDeleteReference => '删除这张参考照';

  @override
  String shooterPrepareRosterMembers(String names) {
    return '当前常用球友：$names';
  }

  @override
  String shooterPrepareRosterReady(int count) {
    return '$count 位球友已有参考照；下次同球衣出场更容易自动认出。';
  }

  @override
  String get shooterPrepareRosterEmpty => '当前常用球友名单还没有参考照。';

  @override
  String get shooterRememberCreateMember => '新建常用球友';

  @override
  String shooterReferencePhotoLabel(int index) {
    return '参考照片 $index';
  }

  @override
  String get shooterRosterHelp =>
      '选择本场名单用于跨场认人；改名时勾选「保存到常用名单」保存参考照，新场或点「重新分组」时才会按参考照自动匹配。切名单不会覆盖已手动分配的片段。';

  @override
  String get shooterRosterHasReferences => '已有参考照';

  @override
  String get shooterRosterNoReferences => '暂无参考照';

  @override
  String get reviewShooterGuide =>
      '点「换人」，或直接按键盘字母键（键位见「换人」列表），就能给片段标投篮人，不必先识别，也不必先选名单。跑过自动识别后，系统会按这场的衣着提示还有哪些片段很像，可勾选核对后一键归入；想把球友存进常用名单并保存参考照，请到「查看分组」里改名并勾选「保存到常用名单」。';

  @override
  String get reviewFilterGuide =>
      '可在进球、疑似、未进、非投篮和全部之间切换；全部含所有状态。三种判定可直接互切，默认只导出进球。';

  @override
  String get reviewShortcutsGuide =>
      'C 判进球，X 判未进，V 判非投篮；Shift+P 看进筐前后，Shift+F 看完整出手。标签用 1–9，投篮人用左手单键 A–G / Q–T / H–L / Y–O，B 清除当前投篮人归属。';

  @override
  String get exportModeGuide =>
      '可合并成一个视频，或每个片段单独导出；打过标签时也可按标签各出一个。分好投篮人后，还能选择每人各出一个视频。';

  @override
  String get exportPortraitGuide =>
      '默认横屏保留完整视野；切换到「竖屏 9:16」会自动跟球居中，适合手机短视频，也可先预览再微调画面。';

  @override
  String get filmingGuideButton => '拍摄指南';

  @override
  String get filmingGuideMenu => '怎么拍更准？';

  @override
  String get shooterNewRoster => '+ 新建名单';

  @override
  String get shooterNewRosterName => '名单名称';

  @override
  String get shooterSaveNamedAsRoster => '把本场已命名球友存为名单';

  @override
  String get shooterSaveCurrentAsRoster => '存为常用名单';

  @override
  String shooterRosterSavedNamed(String name) {
    return '已存为「$name」，本场已命名球友都在里面了。';
  }

  @override
  String get shooterNameHint => '输入球友名字...';

  @override
  String shooterShirtBlack(int n) {
    return '黑衣 $n';
  }

  @override
  String shooterShirtWhite(int n) {
    return '白衣 $n';
  }

  @override
  String shooterShirtGray(int n) {
    return '灰衣 $n';
  }

  @override
  String shooterShirtRed(int n) {
    return '红衣 $n';
  }

  @override
  String shooterShirtOrange(int n) {
    return '橙衣 $n';
  }

  @override
  String shooterShirtYellow(int n) {
    return '黄衣 $n';
  }

  @override
  String shooterShirtGreen(int n) {
    return '绿衣 $n';
  }

  @override
  String shooterShirtBlue(int n) {
    return '蓝衣 $n';
  }

  @override
  String shooterShirtPurple(int n) {
    return '紫衣 $n';
  }

  @override
  String get shooterRosterCreateError => '名单名称不能为空或已存在，请修改后重试。';

  @override
  String get shooterNoRosterGuide => '选定或新建常用名单后，可跨场复用名字和快捷键。';

  @override
  String get shooterOpenRoster => '打开本场名单';

  @override
  String get shooterAutoStart => '自动识别';

  @override
  String get shooterAutoGoals => '自动识别（仅进球）';

  @override
  String get shooterManual => '手动标人';

  @override
  String get shooterAutoGoalsHint =>
      '默认识别进球和疑似前面（自动跳过可能没进）；也可以不识别，直接点「换人」手动标人。';

  @override
  String get shooterManualHint => '选定或新建名单后即可手动标人，无需等待自动识别。';

  @override
  String get shooterAutoIncludeSuspect => '包含疑似片段（跳过可能没进）';

  @override
  String get shooterAutoSupplement => '有新增片段后，点右侧 ⋯ →「重新识别投篮人」补识别';

  @override
  String get shooterFoldSmallGroups => '折叠零散';

  @override
  String shooterAcceptSuggestion(String name) {
    return '可能是 $name？点此采纳';
  }

  @override
  String get shooterGuideManualAuto =>
      '默认识别进球和疑似前面（跳过可能没进），也可以不识别，直接点「换人」或按字母键手动标人。';

  @override
  String get shooterNoReferenceAvailable =>
      '本组没有可用出手参考照。请先选有清晰出手画面的片段，或取消勾选仅改名。';

  @override
  String shooterLikeBoth(int groups, int clips, String name) {
    return '发现 $groups 个未命名分组、$clips 段待辨认很像 $name';
  }

  @override
  String shooterLikeGroupsOnly(int groups, int total, String name) {
    return '发现 $groups 个未命名分组（共 $total 段）很像 $name';
  }

  @override
  String shooterLikeClipsOnly(int clips, String name) {
    return '发现 $clips 段待辨认很像 $name';
  }

  @override
  String shooterLikeMore(int count) {
    return '另有 $count 位';
  }

  @override
  String get shooterLikeReview => '查看并一键归入';

  @override
  String get shooterLikeCollapse => '收起';

  @override
  String get shooterLikeDismiss => '先不处理';

  @override
  String shooterLikePersonTitle(String name) {
    return '很像 $name';
  }

  @override
  String shooterLikeGroupTile(int count) {
    return '未命名分组 · $count 段';
  }

  @override
  String shooterLikeAssign(String name, int count) {
    return '归入 $name（$count）';
  }

  @override
  String get shooterLikeSelectAll => '全选';

  @override
  String get shooterLikeClear => '全不选';

  @override
  String get shooterLikeUncheckHint => '认错的项可取消勾选，其余一键归入；可撤销。';

  @override
  String shooterLikeReviewHint(int count, String name) {
    return '还有 $count 段待辨认很像 $name';
  }

  @override
  String get shooterLikeReviewAction => '查看归入';

  @override
  String get shooterZoomTooltip => '放大看投篮人';

  @override
  String get shooterQuickAssign => '归给';

  @override
  String shooterQuickAssignTip(String name) {
    return '把选中的片段归给 $name';
  }

  @override
  String shooterRosterHiddenHint(int count) {
    return '名单里还有 $count 位常客暂无片段，选中片段后可直接归给他们。';
  }

  @override
  String get shooterRosterRegulars => '名单常客';

  @override
  String get shooterCreateGroupRegulars => '或直接选名单里的球友';

  @override
  String get shooterRosterChipTip => '切换本场名单';

  @override
  String shooterRosterSyncLabel(int count) {
    return '补进名单 · $count';
  }

  @override
  String shooterRosterSyncTip(int count, String roster) {
    return '把本场 $count 位新球友补进「$roster」';
  }

  @override
  String shooterRosterSynced(int count, String roster) {
    return '已把 $count 位新球友补进「$roster」，名单原有成员不变。';
  }

  @override
  String shooterRosterSwitchedManual(String name) {
    return '已切换为「$name」。现在就能按键盘字母键（如 A、S、D）给片段标人，不必先识别。';
  }

  @override
  String shooterRosterSwitchedKeep(String name) {
    return '已切换为「$name」。手动标好的片段已保留，原先自动认出的名字已清空；想按新名单自动匹配，请点「重新识别投篮人」。';
  }

  @override
  String shooterKeptKeysHint(String keys) {
    return '未出场常客保留键位：$keys';
  }

  @override
  String get shooterKeptKeysSeparator => '、';

  @override
  String get shooterRosterDialogTitle => '本场球友名单';

  @override
  String get shooterRosterDialogSubtitle =>
      '选好名单后，常客固定快捷键直接生效；存过参考照的球友，新场会自动优先匹配';

  @override
  String get shooterRosterSearchPlaceholder => '搜名单名或球友名字...';

  @override
  String get shooterRosterSavedSection => '常用名单';

  @override
  String shooterRosterCount(int count) {
    return '$count 个';
  }

  @override
  String get shooterRosterActiveBadge => '本场在用';

  @override
  String shooterRosterMetaWithRefs(int count, int refs) {
    return '$count 位球友 · $refs 人有参考照';
  }

  @override
  String shooterRosterMetaNoRefs(int count) {
    return '$count 位球友 · 暂无参考照';
  }

  @override
  String get shooterRosterSearchEmpty => '没搜到匹配的名单或球友';

  @override
  String get shooterRosterNoneTitle => '本场不用名单';

  @override
  String get shooterRosterNoneMeta => '仅按本场临时名字分组';

  @override
  String get shooterRosterNewButton => '+ 新建常用名单';

  @override
  String get shooterRosterCreateEmpty => '新建空白名单';

  @override
  String shooterRosterDetailCount(int count, int refs) {
    return '$count 位常客 · $refs 人有参考照';
  }

  @override
  String get shooterRosterManage => '管理';

  @override
  String get shooterRosterRename => '重命名名单';

  @override
  String get shooterRosterDelete => '删除名单';

  @override
  String shooterRosterDeleteBody(String name) {
    return '删除「$name」后，该名单及已存参考照将被移除；本场已经手动标好的片段不会改动。';
  }

  @override
  String shooterRosterUnsyncedBanner(int count, String name) {
    return '本场有 $count 位已命名球友还没收进「$name」';
  }

  @override
  String get shooterRosterSyncOneClick => '一键补进名单';

  @override
  String get shooterRosterRemoveMember => '从名单移出';

  @override
  String get shooterRosterMembersEmpty => '名单里还没有球友，可在下方直接添加';

  @override
  String shooterRosterAddPlaceholder(String name) {
    return '输入球友名字直接添加到「$name」...';
  }

  @override
  String get shooterRosterAddButton => '+ 加人';

  @override
  String shooterRosterDuplicateMember(String name) {
    return '「$name」已经在这个名单里了';
  }

  @override
  String get shooterRosterNoneDetailTitle => '本场不用常用名单';

  @override
  String get shooterRosterNoneLead => '适合偶尔拍一场陌生球局';

  @override
  String get shooterRosterNoneBody1 =>
      '只记录你在这场里起的名字，不会套用任何常客快捷键，也不会把这场的人写进常用名单。';

  @override
  String get shooterRosterNoneBody2 => '如果这场球友以后还会一起打，随时可以把他们存成新名单。';

  @override
  String get shooterRosterFooterTip => '切换名单不会改动你已经手动标好的片段';

  @override
  String shooterRosterSwitchTo(String name) {
    return '切换到「$name」';
  }

  @override
  String get shooterRosterClearSelection => '本场不套用名单';

  @override
  String get shooterRosterDone => '完成';

  @override
  String shooterZeroRegularsToggle(int count) {
    return '未出场常客（$count 位）';
  }

  @override
  String get shooterRerunFull => '全部重新识别';

  @override
  String get shooterRerunFullImpact =>
      '会跳过旧缓存，用新版引擎重新提取所有片段并自动分组；你手动标好的人和片段都会保留。';

  @override
  String get shooterErrNoCandidates => '当前项目还没有可识别的进球或疑似片段，请先完成检测或手动添加片段。';

  @override
  String get shooterErrSourcesFailed => '无法读取原视频，请检查视频文件是否已移动或删除。';

  @override
  String get shooterErrInterrupted => '上次识别已中断，可点重试继续。';

  @override
  String get shooterSectionPending => '待处理';

  @override
  String shooterSectionRoster(String name) {
    return '常客名单 · $name';
  }

  @override
  String get shooterSectionReorderHint => '拖动调序';

  @override
  String get shooterSectionNamed => '已命名球友';

  @override
  String get shooterSectionGuests => '本场其他球友';

  @override
  String get shooterSectionGuestsHint => '自动补键';

  @override
  String get shooterSectionUnnamed => '未命名分组';

  @override
  String shooterMergeRenameTitle(String name) {
    return '合并到已有的「$name」？';
  }

  @override
  String shooterMergeRenameBody(int count, String name) {
    return '已经有一位叫「$name」的球友。合并后，当前分组的 $count 段会归到「$name」名下，这个分组不再单独保留。';
  }

  @override
  String get shooterMergeAction => '合并';

  @override
  String get shooterRerunConfirm => '重新识别投篮人';

  @override
  String shooterExportPendingSkipped(int count) {
    return '另有 $count 段待辨认，不会导出';
  }

  @override
  String get shooterExportOrganize => '去整理';

  @override
  String get shooterRosterEmptyList =>
      '还没有常用名单。点下方「+ 新建常用名单」，把常一起打球的朋友存下来，下次直接用。';

  @override
  String shooterRosterRemoveMemberTitle(String name) {
    return '把「$name」移出名单？';
  }

  @override
  String get shooterRosterRemoveMemberBody => '跨场参考照将一并删除；本场已标的片段仍保留。';

  @override
  String get shooterRosterRemoveAction => '移出';

  @override
  String get shooterDeleteReferenceTitle => '删除这张参考照？';

  @override
  String get shooterDeleteReferenceBody =>
      '参考照跨场共用，删除后之后的比赛不再用它自动认人；本场已标的片段仍保留。';

  @override
  String get shooterDeleteAction => '删除';

  @override
  String get shooterCancelledKeep => '识别已取消，之前的分组仍保留';

  @override
  String shooterRosterChipNamed(String name) {
    return '名单 · $name';
  }

  @override
  String get shooterRosterChipEmpty => '选名单';

  @override
  String get projectDetails => '项目详情';

  @override
  String get openSourceVideoLocation => '打开原视频位置';

  @override
  String get openSourceVideoMissingHint => '原视频已移位';

  @override
  String get openProjectDataFolder => '打开项目数据目录';

  @override
  String projectInfoMetaCreatedUpdated(String created, String updated) {
    return '创建于 $created · 更新于 $updated';
  }

  @override
  String get projectInfoSourceSection => '原视频信息';

  @override
  String projectInfoSourceCount(int count) {
    return '原视频信息（共 $count 段）';
  }

  @override
  String projectInfoExpandVideos(int count) {
    return '展开查看全部 $count 段';
  }

  @override
  String get projectInfoCollapseVideos => '收起';

  @override
  String get projectInfoSourceMovedTitle => '原视频已移位';

  @override
  String get projectInfoSourceMovedDesc =>
      '原视频已被移动或删除；仍可查看已有分析记录，重新定位后即可恢复播放与导出。';

  @override
  String get projectInfoSourceMissingShort => '原路径未找到文件';

  @override
  String get projectInfoRelink => '重新定位';

  @override
  String get projectInfoOpenLocation => '打开位置';

  @override
  String get projectInfoCopyPath => '复制路径';

  @override
  String get projectInfoCopied => '已复制路径';

  @override
  String get projectInfoLandscape => '横屏';

  @override
  String get projectInfoPortrait => '竖屏';

  @override
  String projectInfoCodecColor(String codec, String color) {
    return '编码：$codec · 色彩：$color';
  }

  @override
  String projectInfoCodecOnly(String codec) {
    return '编码：$codec';
  }

  @override
  String get projectInfoColorDolbyVision => '杜比视界';

  @override
  String get projectInfoAnalysisSection => '分析与识别记录';

  @override
  String get projectInfoAnalysisModeLabel => '分析模式';

  @override
  String get projectInfoAnalysisModeStandard => '标准分析';

  @override
  String get projectInfoAnalysisModeFast => '快速分析';

  @override
  String get projectInfoAnalysisDurationLabel => '分析耗时';

  @override
  String get projectInfoAnalysisCompletedLabel => '完成时间';

  @override
  String get projectInfoAnalysisDeviceLabel => '加速设备';

  @override
  String get projectInfoGpuAccelerated => 'GPU 加速';

  @override
  String get projectInfoCpuMode => 'CPU 模式';

  @override
  String get projectInfoNotRecorded => '未记录';

  @override
  String projectInfoClipsTotal(int count) {
    return '共 $count 段';
  }

  @override
  String projectInfoClipsGoals(int count) {
    return '进球 $count';
  }

  @override
  String projectInfoClipsSuspect(int count) {
    return '疑似 $count';
  }

  @override
  String projectInfoClipsExcluded(int count) {
    return '未进 $count';
  }

  @override
  String projectInfoClipsNonShot(int count) {
    return '非投篮 $count';
  }

  @override
  String projectInfoClipsReviewed(int count) {
    return '已审 $count';
  }

  @override
  String get projectInfoShooterLabel => '投篮人分组';

  @override
  String get projectInfoShooterNotRun => '尚未运行投篮人分组';

  @override
  String projectInfoShooterSummary(int groups, int pending) {
    return '已分 $groups 组 · $pending 段待辨认';
  }

  @override
  String projectInfoShooterSummaryWithTime(
    int groups,
    int pending,
    String time,
  ) {
    return '已分 $groups 组 · $pending 段待辨认 · 用时 $time';
  }

  @override
  String get projectInfoRosterLabel => '本场名单';

  @override
  String get projectInfoNoRoster => '未选名单';

  @override
  String get projectInfoStorageSection => '项目数据与空间占用';

  @override
  String get projectInfoStorageNote => '不删除原视频';

  @override
  String get projectInfoOpenDataDir => '打开目录';

  @override
  String get projectInfoCleanableLabel => '可清理缓存';

  @override
  String projectInfoCleanableBreakdown(
    String proxies,
    String portrait,
    String previews,
    String detections,
  ) {
    return '代理视频 $proxies · 竖屏预览 $portrait · 审核预览 $previews · 中间检测 $detections';
  }

  @override
  String get projectInfoRetainedLabel => '安全保留';

  @override
  String projectInfoRetainedBreakdown(
    String db,
    String shooter,
    String exports,
  ) {
    return '数据库 $db · 投篮人图 $shooter · 已导出成品 $exports';
  }

  @override
  String projectInfoCleanCacheButton(String size) {
    return '清理预览缓存（可释放 $size）';
  }

  @override
  String get projectInfoCleanCacheZero => '暂无可清理缓存';

  @override
  String get projectInfoCleanCacheBusy => '任务运行中，暂不可清理';

  @override
  String get projectInfoCleanConfirmTitle => '清理预览缓存？';

  @override
  String projectInfoCleanConfirmBody(String size) {
    return '将清理可释放的缓存文件（约 $size），不会删除审核记录、投篮人分组和已导出成品。需要看预览时会自动重建。';
  }

  @override
  String get projectInfoCleanConfirmMissingWarning =>
      '检测到原视频已移位：清理本地预览后，在重新定位原视频前将无法回看缓存片段。';

  @override
  String get projectInfoCleanConfirmAction => '确认清理';

  @override
  String projectInfoCleanSuccess(String size) {
    return '已清理预览缓存，释放 $size';
  }

  @override
  String projectInfoCleanFailed(String error) {
    return '清理缓存失败：$error';
  }

  @override
  String projectInfoRecentExport(
    String mode,
    int count,
    String size,
    String time,
  ) {
    return '最近导出：$mode · $count 段 · $size · $time';
  }

  @override
  String get projectInfoNoExports => '暂无导出记录';

  @override
  String get projectInfoExportModeMerge => '合并导出';

  @override
  String get projectInfoExportModeSeparate => '分别导出';

  @override
  String get projectInfoExportModeByShooter => '按投篮人导出';

  @override
  String get projectInfoExportModeByTag => '按标签导出';

  @override
  String projectInfoLoadFailed(String error) {
    return '读取项目详情失败：$error';
  }

  @override
  String get projectInfoRelinkSuccess => '已重新定位原视频';

  @override
  String get projectInfoRelinkSourceChanged =>
      '所选文件不是该项目原来的视频，请重新选择原视频文件；如果要换新视频，请新建项目。';

  @override
  String projectInfoRelinkFailed(String error) {
    return '重新定位失败：$error';
  }

  @override
  String get projectInfoStatusMissing => '原视频缺失';

  @override
  String get projectInfoStatusExported => '已导出';

  @override
  String get projectInfoStatusPending => '待审核';

  @override
  String get projectInfoStatusEmpty => '暂无片段';

  @override
  String get projectInfoStatusAnalyzing => '分析中';

  @override
  String get projectInfoLoading => '正在读取项目详情…';

  @override
  String get videoRotate90 => '旋转 90°';

  @override
  String get videoRotateTooltip => '顺时针旋转 90°（不修改原视频文件）';

  @override
  String get videoRotateDisabledDetectingRoi => '正在识别篮筐，完成后可旋转';

  @override
  String get videoRotateDisabledBusy => '当前有任务进行中，完成后可旋转';

  @override
  String get videoRotateRedetectRoi => '自动识别篮筐';

  @override
  String get videoRotateConfirmTitle => '旋转画面并清空当前分析结果？';

  @override
  String get videoRotateConfirmBody =>
      '旋转视频方向后，当前视频已有的候选片段、已审结果、篮筐位置、投篮人归属与本场保存的参考照会一并清除，需要重新分析。原始视频文件不会被修改。';

  @override
  String get videoRotateConfirmAction => '旋转并清空';

  @override
  String videoRotateNoticeWithRoi(int degrees) {
    return '画面已旋转至 $degrees°，请重新确认篮筐位置';
  }

  @override
  String get videoRotateNoticeResetWithRoi => '已恢复原方向，请重新确认篮筐位置';

  @override
  String videoRotateNoticeAngle(int degrees) {
    return '画面已旋转至 $degrees°';
  }

  @override
  String get videoRotateNoticeReset => '已恢复原方向';

  @override
  String projectInfoRotated(int degrees) {
    return '旋转 $degrees°';
  }

  @override
  String get missingVideoLocateTitle => '找不到原视频文件';

  @override
  String missingVideoLocateBodyWithName(String fileName) {
    return '找不到原视频「$fileName」（可能已被移动或重命名）。选择原来的视频文件可保留全部审核记录、篮筐位置与投篮人分组；也可以先打开项目查看已有内容。';
  }

  @override
  String get missingVideoLocateBody =>
      '原视频文件可能已被移动或重命名。选择原来的视频文件可保留全部审核记录、篮筐位置与投篮人分组；也可以先打开项目查看已有内容。';

  @override
  String get missingVideoOpenWithoutRelink => '先打开项目';

  @override
  String get missingVideoLocateAction => '选择原视频';

  @override
  String get relinkDifferentVideoConfirmTitle => '所选视频与原视频不一致，确认替换并清空？';

  @override
  String get relinkDifferentVideoConfirmBody =>
      '所选文件不是该项目原来的视频。继续替换会清空当前视频的候选片段、审核结果、篮筐位置、投篮人归属与本场保存的参考照，且无法撤销。如需保留已有记录，请取消并重新选择原视频文件。';

  @override
  String get relinkDifferentVideoConfirmAction => '替换并清空';

  @override
  String get importAutoDetectRoiNotFound => '未自动识别到篮筐，请在画面上直接拖框选出篮筐区域';

  @override
  String get shooterRosterNameDuplicate => '已有同名名单，请换一个名称。';

  @override
  String get shooterRosterNameEmpty => '名称不能为空，请输入名单名称。';
}

/// The translations for Chinese, using the Han script (`zh_Hant`).
class BheLocalizationsZhHant extends BheLocalizationsZh {
  BheLocalizationsZhHant() : super('zh_Hant');

  @override
  String get reviewMomentPreview => '先看進筐前後';

  @override
  String get reviewFullClip => '看完整出手';

  @override
  String get reviewInvalidClipRange => '請輸入有效時間：範圍須在影片內，且時長至少為 1 秒。';

  @override
  String reviewRangeOpenFailed(String error) {
    return '無法暫停預覽並打開範圍編輯：$error';
  }

  @override
  String get appName => 'BHE';

  @override
  String get navProject => '專案';

  @override
  String get navImport => '匯入';

  @override
  String get navReview => '審核';

  @override
  String get prepareOptionsTitle => '分析後順便準備';

  @override
  String get preparePortrait => '直式跟球';

  @override
  String get prepareShooter => '投籃人分組';

  @override
  String get preparePortraitDescription => '分析完順便生成 9:16 直式預覽，會增加分析時間';

  @override
  String get prepareShooterDescription => '自動把進球和疑似片段（略過可能沒進）按投籃人分組，會增加分析時間';

  @override
  String get prepareExportLocked => '等分析與背景處理完即可匯出';

  @override
  String get prepareBackground => '背景處理中';

  @override
  String get prepareDetails => '準備明細';

  @override
  String get prepareKeepReviewing => '仍可審核';

  @override
  String prepareAnalysisProgress(int done, int total) {
    return '影片分析 · 已完成 $done / $total 段';
  }

  @override
  String prepareClipProgress(int done, int total) {
    return '已處理 $done / $total 段';
  }

  @override
  String prepareEstimate(int seconds) {
    return '剩餘約 $seconds 秒';
  }

  @override
  String prepareEstimateSecondsShort(int seconds) {
    return '剩餘約 $seconds 秒';
  }

  @override
  String prepareEstimateMinutes(int minutes) {
    return '剩餘約 $minutes 分鐘';
  }

  @override
  String prepareEstimateHours(int hours, int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: ' $minutes 分鐘',
      zero: '',
    );
    return '剩餘約 $hours 小時$_temp0';
  }

  @override
  String get prepareQueued => '排隊中';

  @override
  String get prepareWorking => '正在處理';

  @override
  String get prepareCompleted => '已完成';

  @override
  String get prepareSkipped => '無需處理';

  @override
  String get prepareFailed => '失敗';

  @override
  String get prepareCancelled => '已取消';

  @override
  String get preparePaused => '背景處理已暫停';

  @override
  String get preparePausing => '目前影片分析結束後暫停';

  @override
  String get prepareCancelling => '正在停止準備';

  @override
  String get prepareCancel => '取消背景處理';

  @override
  String get prepareExitDescription => '退出會暫停背景處理，重新打開專案後可以繼續。';

  @override
  String get prepareExit => '退出並保留進度';

  @override
  String get preparePause => '分析完本段後暫停';

  @override
  String get prepareContinue => '繼續處理';

  @override
  String get prepareRetry => '重試此項';

  @override
  String get prepareFailureTitle => '部分背景處理失敗';

  @override
  String get prepareSourceFailed => '原影片無法讀取或已變化。';

  @override
  String get prepareDiskFailed => '專案磁碟空間不足。';

  @override
  String get prepareRoiFailed => '請確認籃框區域。';

  @override
  String get prepareRenderFailed => '無法生成直式預覽。';

  @override
  String get prepareGroupingFailed => '投籃人分組失敗';

  @override
  String get prepareAnalysisFailed => '目前影片分析失敗，請檢查專案後重試。';

  @override
  String get navExport => '匯出';

  @override
  String get newProject => '新建專案';

  @override
  String get openPackage => '打開專案包';

  @override
  String get deleteProject => '刪除專案';

  @override
  String get renameProject => '重命名專案';

  @override
  String get projectName => '專案名稱';

  @override
  String get projectNameHint => '例如：10 月 24 日 訓練賽';

  @override
  String get projectNameEmpty => '專案名稱不能為空';

  @override
  String projectNameTooLong(int max) {
    return '專案名稱最多 $max 個字元';
  }

  @override
  String get projectNameSaveFailed => '專案名稱儲存失敗，請重試';

  @override
  String get projectNameScopeHint => '只修改顯示名稱，專案資料夾和已匯出的影片不受影響。';

  @override
  String get save => '儲存';

  @override
  String get cancel => '取消';

  @override
  String get close => '關閉';

  @override
  String get workDirectory => '檔案存放位置';

  @override
  String get workDirectoryChoose => '選擇資料夾';

  @override
  String get workDirectoryAutomatic => '恢復自動';

  @override
  String get workDirectoryCurrent => '目前生效位置';

  @override
  String get workDirectorySelected => '已選擇的資料夾';

  @override
  String get workDirectoryProjects => '專案與分析資料';

  @override
  String get workDirectoryTemp => '匯出臨時資料夾';

  @override
  String get workDirectoryTiming =>
      '新專案和後續匯出會使用這裡的目錄；已有專案位置不變，匯出成片仍按匯出時選擇的位置儲存。';

  @override
  String get workDirectoryLocked => '目前目錄由系統配置鎖定，無法在此修改';

  @override
  String get workDirectoryUnavailable => '工作目錄無法存取或寫入，請在偏好設定中重新選擇資料夾。';

  @override
  String get workDirectoryInsideProject => '工作目錄位於已有專案內，請重新選擇專案之外的資料夾。';

  @override
  String get workDirectorySaveFailed => '無法儲存工作目錄設定，請重新選擇資料夾。';

  @override
  String get deleteProjectNested => '該專案資料夾內還有其他專案，已取消刪除以保護其中的資料。';

  @override
  String get workDirectoryPickerFailed => '無法打開資料夾選擇視窗，請重試。';

  @override
  String get openFolder => '打開資料夾';

  @override
  String get projectInfo => '專案資訊';

  @override
  String get projectCreatedAt => '建立時間';

  @override
  String get projectVideoCount => '影片段數';

  @override
  String get projectSegmentsUnit => '段';

  @override
  String get projectGoalsConfirmed => '已確認進球';

  @override
  String get projectStorageLocation => '存儲位置';

  @override
  String get more => '更多';

  @override
  String get feedback => '意見回饋';

  @override
  String get about => '關於 BHE';

  @override
  String get backToProject => '返回專案';

  @override
  String get localProcessing => '本機處理';

  @override
  String get languageChinese => '簡體中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get taskInProgress => '任務仍在進行';

  @override
  String get confirmExit => '退出 BHE？';

  @override
  String get cancelTaskAndExit => '取消任務並退出';

  @override
  String get exitApp => '退出軟體';

  @override
  String get returnAction => '返回';

  @override
  String get confirmCloseProject => '關閉目前專案？';

  @override
  String get closeProjectBusyDescription => '關閉前會先取消目前任務，專案和原影片都不會刪。';

  @override
  String get closeProjectDescription => '專案和原影片都會保留，下次可從列表重新打開。';

  @override
  String get cancelTaskAndClose => '取消任務並關閉';

  @override
  String get closeProject => '關閉專案';

  @override
  String get engineReady => '分析就緒';

  @override
  String get engineNotStarted => '分析未啓動';

  @override
  String get waitingEngine => '正在啓動';

  @override
  String get engineError => '分析異常';

  @override
  String get collapseSidebar => '收起側邊欄';

  @override
  String get expandSidebar => '展開側邊欄';

  @override
  String get exitBusyDescription => '目前任務還在進行，退出前需要先取消任務。';

  @override
  String get exitDescription => '確認退出 BHE？已儲存的專案不會丟失。';

  @override
  String get pressBackAgainToExit => '再按一次返回鍵退出 BHE';

  @override
  String get homeHeadline => '把整場比賽，變成你的高光。';

  @override
  String get homeSubtitle => '匯入固定機位錄像，自動找出進球，挑完直接匯出精華。全程本機處理，不上傳、不改原影片。';

  @override
  String get openProject => '打開專案';

  @override
  String get startFromVideoDescription =>
      '選擇固定機位錄像（同場多段可一起選），自動找籃框並切出進球片段供審核匯出。';

  @override
  String get videoDuration => '影片時長';

  @override
  String get recentProjects => '最近專案';

  @override
  String get refreshRecentProjects => '重新整理最近專案';

  @override
  String get deleteProjectQuestion => '刪除專案？';

  @override
  String deleteProjectDescription(Object name) {
    return '將刪除「$name」的分析記錄和匯出檔案，原影片不會被刪除。';
  }

  @override
  String get deleteProjectRedirected => '專案位置經過捷徑，無法直接刪除。請到原資料夾打開後再刪。';

  @override
  String get noProjects => '還沒有專案';

  @override
  String get recentProjectsLoadFailed => '載入最近專案失敗';

  @override
  String get noProjectsDescription => '新建一個專案後，分析記錄和匯出歷史會顯示在這裡。';

  @override
  String get exportHighlights => '匯出精華';

  @override
  String get outputCodec => '影片格式';

  @override
  String get processingMethod => '匯出方式';

  @override
  String get unassigned => '未標記';

  @override
  String get reviewFilterPlayerTags => '篩選標籤';

  @override
  String get reviewAllTags => '全部標籤';

  @override
  String get reviewTagged => '已標記';

  @override
  String get reviewUntagged => '未標記';

  @override
  String reviewBatchRangeScope(int count) {
    return '將作用於目前列表的 $count 個片段';
  }

  @override
  String reviewFilterCount(int count, int total) {
    return '顯示 $count / $total';
  }

  @override
  String get currentFilter => '目前篩選';

  @override
  String get cancelExport => '取消匯出';

  @override
  String get analysisStillRunning => '影片還在分析中，完成後就能匯出。';

  @override
  String get fastAnalysisRisk => '目前結果來自快速分析，可能漏檢；如需更完整結果，建議先用標準模式重新分析。';

  @override
  String get dismissHint => '關閉提示';

  @override
  String get exportInterrupted => '上次匯出已中斷，可以從原設定重新匯出。';

  @override
  String get projectWorkspace => '專案工作台';

  @override
  String get startVideoProject => '開始一個影片專案';

  @override
  String get selectVideo => '選擇影片';

  @override
  String get configureAnalysisDescription => '配置好分析區域後即可開始辨識。';

  @override
  String get prepareVideo => '正在準備影片';

  @override
  String get selectMatchVideo => '選擇一段比賽影片';

  @override
  String get mobileCandidateDescription => 'BHE 會在本機找出進球片段，之後由你快速審核。';

  @override
  String get analysisConfig => '分析配置';

  @override
  String get autoSave => '自動儲存';

  @override
  String get analysisQuality => '分析品質';

  @override
  String get clipDuration => '片段時長';

  @override
  String get roiZones => '籃框區域';

  @override
  String get notSet => '尚未設定';

  @override
  String get roiConfigured => '已設定';

  @override
  String get analysisRange => '分析範圍';

  @override
  String get noCandidatesAdvice => '沒有找到片段。建議檢查籃框區域或分析範圍後重新分析。';

  @override
  String get analysisInterrupted => '上次分析未完成，可以重新開始。';

  @override
  String get startAnalysis => '開始分析';

  @override
  String get redoAnalysis => '重新分析';

  @override
  String reviewCount(Object count) {
    return '審核 $count';
  }

  @override
  String lastAnalysisDuration(Object duration) {
    return '上次分析耗時 $duration';
  }

  @override
  String get startAnalysisTitle => '開始分析';

  @override
  String get foregroundAnalysisWarning =>
      '分析期間請保持 BHE 在前景並保持螢幕亮起。鎖屏或切到背景可能導致分析變慢或暫停。';

  @override
  String get start => '開始';

  @override
  String get processingValue => '自動硬體加速';

  @override
  String get standardQuality => '標準（推薦）';

  @override
  String get highQuality => '高品質';

  @override
  String get analysisInProgress => '正在分析影片';

  @override
  String get checkingVideo => '檢查影片';

  @override
  String get showTrajectory => '顯示軌跡';

  @override
  String get hideTrajectory => '隱藏軌跡';

  @override
  String get shortcuts => '操作提示';

  @override
  String get moreReviewActions => '更多審核操作';

  @override
  String get editClipRange => '調整片段範圍';

  @override
  String get viewEvidence => '查看判斷依據';

  @override
  String get exportIncluded => '匯出選取片段';

  @override
  String get replay => '重播';

  @override
  String get openAutoReplay => '打開自動重播';

  @override
  String get closeAutoReplay => '關閉自動重播';

  @override
  String get playbackSpeed => '播放速度';

  @override
  String get reviewMode => '審核';

  @override
  String get originalVideo => '原影片';

  @override
  String currentTime(Object time) {
    return '目前 $time';
  }

  @override
  String clipTime(Object end, Object start) {
    return '片段 $start — $end';
  }

  @override
  String fullVideoTime(Object duration) {
    return '全片 $duration';
  }

  @override
  String get include => '選取';

  @override
  String get exclude => '不選';

  @override
  String candidateCount(Object count) {
    return '片段 $count';
  }

  @override
  String get reviewComplete => '審核完成';

  @override
  String reviewCompleteDescription(Object count) {
    return '已看完 $count 個片段，可以去匯出了。';
  }

  @override
  String get laterExport => '稍後匯出';

  @override
  String get goExport => '去匯出';

  @override
  String get productDescription => '從固定機位錄像中自動找進球，快速挑完匯出個人或全場精華。';

  @override
  String get feedbackEmail => '意見回饋郵箱';

  @override
  String get githubComingSoon => '即將開放';

  @override
  String get sendFeedback => '發送意見回饋';

  @override
  String projectStats(Object candidates, Object duration, Object included) {
    return '$included 進球 · 共 $candidates 段 · $duration';
  }

  @override
  String get analysisLocalSaved => '分析在本機執行，完成後會自動儲存結果。';

  @override
  String elapsed(Object duration) {
    return '已用 $duration';
  }

  @override
  String remaining(Object duration) {
    return '還需 $duration';
  }

  @override
  String get prepareLocalAnalysis => '準備分析';

  @override
  String processedFrames(Object processed, Object total) {
    return '$processed / $total 影格';
  }

  @override
  String get output => '輸出';

  @override
  String get optional => '可選';

  @override
  String get outputMode => '輸出方式';

  @override
  String get configureProject => '配置分析專案';

  @override
  String get confirmProjectSteps => '按步驟確認影片、分析範圍和籃框區域，最後再開始分析。';

  @override
  String get chooseVideoLastStep => '先選一段固定機位比賽錄像，配好範圍和籃框就能開始分析。';

  @override
  String get relinkVideo => '重新定位影片';

  @override
  String get replaceVideo => '更換影片';

  @override
  String get nextStep => '下一步';

  @override
  String get confirmAndStartAnalysis => '確認配置並開始分析';

  @override
  String get detectRegionStep => '籃框區域';

  @override
  String get confirm => '確認';

  @override
  String get rangeEditorHint =>
      '播放片段會在範圍內循環；拖曳兩端、拖到邊緣可繼續延長，或用 I / O 把目前位置設為開始 / 結束。原影片不會被修改。';

  @override
  String get rangeManualHint => '已定位到目前畫面，用 I / O 定好起止時間後添加。';

  @override
  String get rangePlayClip => '播放片段（Space）';

  @override
  String get rangePause => '暫停（Space）';

  @override
  String get rangePreviewEnding => '預覽結尾';

  @override
  String get rangeStatusInside => '範圍內';

  @override
  String get rangeStatusBefore => '範圍前';

  @override
  String get rangeStatusAfter => '範圍後';

  @override
  String rangePosition(String time) {
    return '目前位置 $time';
  }

  @override
  String rangeSummary(String start, String end, String duration) {
    return '片段 $start – $end · $duration';
  }

  @override
  String get rangeSetStart => '設為開始（I）';

  @override
  String get rangeSetEnd => '設為結束（O）';

  @override
  String get rangeExtendStart => '開頭 −2 秒';

  @override
  String get rangeExtendEnd => '結尾 +2 秒';

  @override
  String get rangeExtendBoth => '前後各 +2 秒';

  @override
  String get rangeLegendEvent => '進球時刻';

  @override
  String get rangeLegendOriginal => '原範圍';

  @override
  String get rangeTimelineLabel => '片段時間軸';

  @override
  String get reviewClearFilters => '清除篩選';

  @override
  String get reviewMoreActions => '更多操作';

  @override
  String get reviewAddMissed => '補漏片段';

  @override
  String get reviewNeverNearRim => '系統判非投籃：球沒到籃框';

  @override
  String get reviewUndoLast => '復原上一步';

  @override
  String get reviewAdjustRange => '調整範圍';

  @override
  String get reviewNote => '備注';

  @override
  String get reviewScores => '評分';

  @override
  String get reviewSignals => '信號';

  @override
  String get reviewCurrentClip => '目前片段';

  @override
  String get reviewAnalysisDetails => '分析詳情';

  @override
  String get exportOutputMode => '輸出方式';

  @override
  String get exportMergeTitle => '合併成一個影片';

  @override
  String get exportMergeDescription => '按時間順序拼接為一個 MP4，適合直接分享。';

  @override
  String get exportSeparateTitle => '每個片段單獨匯出';

  @override
  String get exportSeparateDescription => '每段一個檔案，放進同一個資料夾，適合二次剪輯。';

  @override
  String exportStartButton(int count) {
    return '匯出 $count 個片段';
  }

  @override
  String get exportRecent => '最近匯出';

  @override
  String get exportRunningTitle => '正在匯出';

  @override
  String get homeContinueTitle => '繼續上次';

  @override
  String get homeContinueReview => '繼續審核';

  @override
  String get homeContinueSetup => '繼續配置';

  @override
  String get homeNoCurrentProject => '還沒有打開的專案';

  @override
  String get homeNoCurrentProjectDescription => '新建專案，或從下方最近專案中打開一個繼續。';

  @override
  String get homeSupportedFormats => 'MP4 · MOV · M4V · AVI · MKV · 不改原影片';

  @override
  String get homeCandidates => '片段';

  @override
  String get homeKept => '進球';

  @override
  String get homeExcluded => '未進';

  @override
  String get homeStatusPending => '待審核';

  @override
  String get homeStatusExported => '已匯出';

  @override
  String get homeStatusEmpty => '暫無片段';

  @override
  String get homeStatusMissingVideo => '影片缺失';

  @override
  String get homeStatusAnalyzing => '分析中';

  @override
  String get homeProjectActions => '專案操作';

  @override
  String importNextTo(String step) {
    return '下一步：$step';
  }

  @override
  String get importConfirmStep => '確認並分析';

  @override
  String get importReplacesCandidates => '重新分析後會替換現有片段';

  @override
  String get importRangeAnalyzed => '分析時長';

  @override
  String get importRangeExcluded => '略過時長';

  @override
  String importRangeCoverage(String total, int percent) {
    return '全片 $total · 分析其中 $percent%';
  }

  @override
  String importQueueAnalyzeReady(int count) {
    return '分析已就緒的 $count 段';
  }

  @override
  String importQueueReadyCount(int count) {
    return '$count 段已就緒';
  }

  @override
  String get importQueueNoneReady => '暫時沒有可分析的段';

  @override
  String get importQueueAllCompleted => '所有影片段都已分析完成';

  @override
  String importQueueNeedsHoop(int count, String segments) {
    return '第 $segments 段待確認籃框，本次暫不分析';
  }

  @override
  String importQueueSourceMissing(int count, String segments) {
    return '第 $segments 段原影片找不到，本次暫不分析';
  }

  @override
  String importQueueConfirmHoop(int segment) {
    return '確認第 $segment 段籃框';
  }

  @override
  String importQueueRelink(int segment) {
    return '重新定位第 $segment 段';
  }

  @override
  String importQueueConfirmAfterAnalysis(int segment) {
    return '本輪分析結束後可確認第 $segment 段';
  }

  @override
  String importQueueRelinkAfterAnalysis(int segment) {
    return '本輪分析結束後可重新定位第 $segment 段';
  }

  @override
  String importQueueConfirmAfterExport(int segment) {
    return '匯出結束後可確認第 $segment 段';
  }

  @override
  String importQueueRelinkAfterExport(int segment) {
    return '匯出結束後可重新定位第 $segment 段';
  }

  @override
  String get importSegmentSeparator => '、';

  @override
  String get importSetStart => '設為起點';

  @override
  String get importSetEnd => '設為終點';

  @override
  String get importSummaryTitle => '配置摘要';

  @override
  String get importEdit => '修改';

  @override
  String get importAnalysisMode => '分析模式';

  @override
  String get importStandardDescription => '完整檢測，漏檢更少。';

  @override
  String get importFastDescription => '降低畫質快速掃描，耗時更短，但可能漏掉少量進球。';

  @override
  String get importRecommended => '推薦';

  @override
  String get importClipLengthHint => '審核時仍可單獨調整每個片段';

  @override
  String importClipTotal(int seconds) {
    return '每段 $seconds 秒';
  }

  @override
  String importEstimate(String estimate) {
    return '預計耗時 $estimate（實際受影片畫質和電腦效能影響）';
  }

  @override
  String reviewProgress(int done, int total) {
    return '已審核 $done / $total';
  }

  @override
  String get homeDropHint => '也可以把一段或多段影片拖到這裡';

  @override
  String get homeDropActive => '松開即可新建專案';

  @override
  String get homeDropUnsupported => '不支援這個檔案，請拖入 MP4、MOV、M4V、AVI 或 MKV 影片';

  @override
  String get mobileWhatToExport => '匯出哪些';

  @override
  String get mobileAllTags => '全部標籤';

  @override
  String get mobileOnePerClip => '每段一個影片';

  @override
  String get mobileOneMerged => '合成一個影片';

  @override
  String get mobileOnePerTag => '每個標籤一個影片';

  @override
  String get mobileCropGuide => '怎麼裁的';

  @override
  String mobileClipsTotal(String time) {
    return '片段共 $time';
  }

  @override
  String get mobileViewProgress => '查看進度';

  @override
  String mobileExportReady(int count) {
    return '$count 個影片匯出好了';
  }

  @override
  String mobilePortraitReady(int count) {
    return '$count 個直式影片匯出好了';
  }

  @override
  String get mobileHighlightsReady => '精華匯出好了';

  @override
  String mobileExportPartial(int count, int remaining) {
    return '匯出了 $count 個，還差 $remaining 個';
  }

  @override
  String get mobileExportFailed => '沒有匯出成功';

  @override
  String mobileExportCancelled(int count) {
    return '已取消，留下了 $count 個';
  }

  @override
  String get mobileExportAllAgain => '全部重新匯出';

  @override
  String get mobileChangeExportSettings => '換設定再導';

  @override
  String mobileRetryExportCount(int count) {
    return '重新匯出 $count 個影片？';
  }

  @override
  String mobileExistingExportsKept(int count) {
    return '已有的 $count 個留在匯出歷史';
  }

  @override
  String mobileSaveExportCount(int count) {
    return '儲存 $count 個到相冊';
  }

  @override
  String mobileExportFileCount(int count) {
    return '檔案 · $count';
  }

  @override
  String get mobileExportShareError => '分享失敗';

  @override
  String get mobileExportSaveError => '儲存到相冊失敗';

  @override
  String get mobileExportSelectFiles => '先選檔案，再分享或儲存';

  @override
  String mobileExportClipFailed(int clip, String time) {
    return '第 $clip 段（$time）沒成功';
  }

  @override
  String get mobileFailedMerge => '合併沒成功';

  @override
  String get mobileExportDidNotFinish => '匯出沒做完';

  @override
  String get mobileExportCheckingFiles => '正在檢查本機檔案…';

  @override
  String mobileExportSelected(int count, int total) {
    return '已選 $count / $total';
  }

  @override
  String get mobileExportKeepOpen => '請保持本頁打開，不要鎖屏。背景匯出可能中斷。';

  @override
  String get mobileExportWaiting => '等上一次匯出結束';

  @override
  String get mobileExportStopWaiting => '取消等待';

  @override
  String get mobileExportStopUnconfirmed => '還沒確認停下';

  @override
  String get mobileExportCanQueue => '上一次還沒確認停下。新匯出會等它結束。';

  @override
  String get mobileExportRestartHistory => '重啓後可在匯出歷史里查看已有檔案，或接著導未完成的任務。';

  @override
  String get exportContinue => '繼續匯出';

  @override
  String get exportStartNew => '開始新的匯出';

  @override
  String get exportSkip => '略過此項並繼續';

  @override
  String get exportCompletedWithSkips => '匯出完成，有幾段被略過';

  @override
  String get exportRecoveryUnavailable => '這次匯出沒法接著跑了，請重新整理記錄或重新匯出。';

  @override
  String exportRecoveryFailedItem(int number) {
    return '第 $number 段匯出失敗';
  }

  @override
  String exportRecoveryCounts(int succeeded, int failed, int skipped) {
    return '成功 $succeeded · 失敗 $failed · 略過 $skipped';
  }

  @override
  String get portraitStandaloneTitle => '橫式轉直式';

  @override
  String get portraitStandaloneDescription => '選擇一個已剪好的橫式影片，預覽並匯出為 9:16。';

  @override
  String get portraitChooseSource => '選擇橫式影片';

  @override
  String get portraitChangeSource => '更換影片';

  @override
  String get portraitVideoType => '影片';

  @override
  String get portraitInspecting => '正在讀取影片';

  @override
  String get portraitTracking => '正在跟蹤籃球';

  @override
  String get portraitEncoding => '正在生成 9:16 預覽';

  @override
  String get portraitSaving => '正在儲存直式影片';

  @override
  String get portraitCancelling => '正在取消';

  @override
  String get portraitCancelled => '已取消轉換，可重新選擇影片。';

  @override
  String get portraitSaveCancelled => '已取消匯出，可再次匯出預覽。';

  @override
  String get portraitLandscapeRequired => '請選擇橫式影片。直式與方形影片無法轉換。';

  @override
  String get portraitReadFailed => '無法讀取影片，請確認檔案存在且能正常播放。';

  @override
  String get portraitPrepareFailed => '生成直式影片失敗，請重新選擇影片後重試。';

  @override
  String get portraitSaveFailed => '儲存直式影片失敗，請更換目錄後重試。';

  @override
  String get portraitPreviewFailed => '無法播放預覽。';

  @override
  String get portraitNoTracking => '這段沒跟穩籃球，請先預覽看看畫面切得准不准。';

  @override
  String get portraitPreview => '9:16 預覽';

  @override
  String get portraitPlay => '播放';

  @override
  String get portraitPause => '暫停';

  @override
  String get portraitExport => '匯出直式影片';

  @override
  String get portraitExported => '直式影片已儲存';

  @override
  String get mobileExportCancelling => '正在取消匯出…';

  @override
  String mobileExportTrySaveRemaining(int count) {
    return '繼續儲存 $count 個';
  }

  @override
  String get mobileExportSaveAgain => '再次儲存所選檔案';

  @override
  String get mobileExportSaved => '已儲存到相冊';

  @override
  String get mobileExportSavedToday => '已儲存到相冊，按今天時間排最前';

  @override
  String mobileExportMissingFiles(int count) {
    return '$count 個檔案已不存在';
  }

  @override
  String get mobileExportMissingFilesDetails => '失效檔案清單';

  @override
  String mobileExportUnavailableFile(String name) {
    return '本機檔案已不可用：$name';
  }

  @override
  String get mobileExportSelectAll => '全選';

  @override
  String get mobileExportClearSelection => '全不選';

  @override
  String mobileExportSavedSkipped(int count) {
    return '所選里 $count 個存過，不重復存';
  }

  @override
  String mobileExportClipPlan(int count) {
    return '將匯出 $count 段';
  }

  @override
  String get shooterStart => '辨識投籃人';

  @override
  String shooterCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 段可辨識',
      zero: '暫無可辨識的片段',
    );
    return '$_temp0';
  }

  @override
  String get shooterNone => '不選名單';

  @override
  String get shooterRoster => '本場名單';

  @override
  String get shooterGroups => '查看分組';

  @override
  String get shooterPending => '待辨認';

  @override
  String get shooterChange => '換人';

  @override
  String get shooterUndo => '復原糾錯';

  @override
  String get shooterTitle => '投籃人';

  @override
  String get shooterSearch => '搜尋姓名';

  @override
  String get shooterSearchRoster => '搜尋名單或姓名';

  @override
  String get shooterNew => '新建投籃人';

  @override
  String get shooterName => '投籃人姓名';

  @override
  String get shooterRename => '改名字';

  @override
  String get shooterMerge => '整組換人或合併';

  @override
  String get shooterSaveRef => '留作參考圖';

  @override
  String get shooterReferenceHint => '確認是本人再儲存，方便下次自動認出他。';

  @override
  String get shooterRerun => '重新辨識投籃人';

  @override
  String get shooterRerunTitle => '重新辨識投籃人？';

  @override
  String get shooterRerunImpact => '會重新自動分組，你手動分好的人和片段都會保留。';

  @override
  String get shooterRetry => '重試';

  @override
  String get shooterCancel => '取消';

  @override
  String get shooterClose => '關閉';

  @override
  String get shooterDone => '完成';

  @override
  String get shooterExport => '按投籃人匯出';

  @override
  String get shooterLegacy => '按篩選匯出';

  @override
  String get shooterExportHint => '每人匯出一個影片，略過未進和待辨認片段';

  @override
  String get shooterAll => '全部投籃人';

  @override
  String get shooterNoMatches => '沒有匹配項';

  @override
  String get shooterFailed => '辨識失敗';

  @override
  String get shooterCancelled => '辨識已取消';

  @override
  String get shooterLoading => '正在讀取專案資料';

  @override
  String shooterProgress(int progress) {
    return '正在辨識 · $progress%';
  }

  @override
  String shooterGroupSummary(int count, int pending) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已分成 $count 組',
      zero: '暫無分組',
    );
    return '$_temp0 · $pending 段待辨認';
  }

  @override
  String exportScopeFilterValue(String label, String value) {
    return '$label：$value';
  }

  @override
  String get exportScopeAnyTag => '不限標籤';

  @override
  String get exportScopeNoSelection => '未選';

  @override
  String exportScopeOwners(int assigned, int unknown) {
    return '已分好投籃人 $assigned 段，待辨認 $unknown 段（都會匯出）';
  }

  @override
  String exportScopeShooterFiles(int count) {
    return '共匯出 $count 個 MP4，每人一個影片';
  }

  @override
  String get exportScopeFilename => '以投籃人姓名命名（重名自動加 _2 區分）。';

  @override
  String shooterClips(int count) {
    return '$count 段';
  }

  @override
  String get shooterMore => '顯示全部';

  @override
  String get shooterReload => '重新讀取';

  @override
  String shooterAnonymous(int number) {
    return '球員 $number';
  }

  @override
  String get shooterReviewRef => '核對出手圖';

  @override
  String get shooterRosterPerson => '這是名單里的人';

  @override
  String get shooterBusy => '其他分析或匯出任務正在執行';

  @override
  String get shooterWaitExport => '辨識完成後可開始匯出';

  @override
  String get shooterWatch => '看原影片';

  @override
  String get shooterSourceMissing => '部分影片無法讀取';

  @override
  String get shooterSourceChanged => '片段有變動';

  @override
  String shooterRecheck(String name) {
    return '待復核 · 原投籃人 $name';
  }

  @override
  String get shooterKeepPrevious => '沿用原人';

  @override
  String get shooterKeepPending => '保持待辨認';

  @override
  String shooterOrphans(int count) {
    return '恢復之前分好的人 · $count';
  }

  @override
  String shooterOldDecision(String name) {
    return '之前歸給 $name';
  }

  @override
  String get shooterChooseTarget => '請選擇同一影片中對應的新片段';

  @override
  String get shooterNoTarget => '這段影片里沒有可對應上的待辨認片段。';

  @override
  String shooterOldClip(String clip) {
    return '舊片段 $clip';
  }

  @override
  String get shooterHelp => '怎麼用';

  @override
  String get shooterHelpBody => '按投籃人分組時可能認錯人。看不准的片段會放到待辨認。';

  @override
  String get shooterHelpDetails => '人被擋住、穿同款球衣或拍攝角度變了，都可能分錯。可看原影片，認出投籃人後再換人。';

  @override
  String get shooterShowDetails => '展開分組說明';

  @override
  String get shooterHideDetails => '收起分組說明';

  @override
  String get shooterGotIt => '知道了';

  @override
  String get shooterOptions => '投籃人選項';

  @override
  String get shooterViewImage => '查看大圖';

  @override
  String get shooterImageMissing => '未生成出手圖';

  @override
  String get shooterImageFileMissing => '找不到出手圖';

  @override
  String get shooterImageUnreadable => '出手圖打不開';

  @override
  String get shooterZoomIn => '放大';

  @override
  String get shooterZoomOut => '縮小';

  @override
  String get shooterFit => '適合視窗';

  @override
  String get shooterHelpResults => '分組可能有誤，可以打開核對。看不准的片段會放到待辨認。';

  @override
  String get shooterHelpRunning => '可以繼續審核片段。';

  @override
  String get shooterReadFailed => '暫時讀不到投籃人分組';

  @override
  String get shooterWaitForGroups => '正在等待投籃人分組';

  @override
  String get shooterWaitForRefresh => '任務結束後自動更新。';

  @override
  String get shooterErrorDetails => '查看完整原因';

  @override
  String get shooterWorkspaceTitle => '整理投籃人分組';

  @override
  String shooterBatchTitle(String name) {
    return '建議投籃人 · $name';
  }

  @override
  String get shooterBatchConfirm => '確認這一批';

  @override
  String get shooterIndividual => '逐段辨認';

  @override
  String get shooterBack => '返回';

  @override
  String get shooterBackToGroups => '返回分組';

  @override
  String get shooterLeaveSelection => '要放棄這次選擇並返回嗎？';

  @override
  String get shooterKeepEditing => '繼續整理';

  @override
  String get shooterHelpPreview =>
      '鼠標移到卡片上會放大並循環播放（進球前 3 秒到後 1 秒）。按空白鍵播放或暫停，點右上角可看原影片；卡片左下角的放大鏡可放大看投籃人特寫。';

  @override
  String get shooterHelpMove =>
      '點擊選取片段（Shift 連選、⌘/Ctrl 多選），拖到左側人名、點底部的名單球友，或按分組前的字母鍵歸組，分完自動跳下一段。';

  @override
  String get shooterHelpBatch =>
      '方向鍵切段，Enter 確認推薦人選；頂部出現「很像某人」提示時可勾選核對、一鍵歸入；Esc 取消勾選，⌘/Ctrl+A 全選，⌘/Ctrl+Z 復原。';

  @override
  String shooterWorkspaceHintSelected(int count, String nonShotKey) {
    return '已選 $count 段 · 拖到左側分組，或按分組前的字母鍵 · $nonShotKey 非投籃';
  }

  @override
  String shooterWorkspaceHintShort(String nonShotKey) {
    return '拖曳或按分組前的字母鍵 · 空白鍵播放 · V 看原影片 · $nonShotKey 非投籃';
  }

  @override
  String shooterWorkspaceHint(String undoKey, String nonShotKey) {
    return '拖曳卡片到左側分組，或按分組前的字母鍵 · 空白鍵播放 · V 看原影片 · $nonShotKey 非投籃 · $undoKey 復原';
  }

  @override
  String get shooterSelectAll => '全選';

  @override
  String get shooterInvertSelection => '反選';

  @override
  String get shooterClearSelection => '全不選';

  @override
  String get shooterLoopPreparing => '正在生成預覽';

  @override
  String get shooterLoopPaused => '預覽已暫停';

  @override
  String get shooterLoopLabel => '循環預覽';

  @override
  String get shooterCreateGroup => '新建分組';

  @override
  String shooterDefaultGroupName(int number) {
    return '新分組 $number';
  }

  @override
  String get shooterDropCreateGroup => '鬆手新建分組';

  @override
  String get shooterWorkspaceTarget => '目標投籃人';

  @override
  String get shooterWorkspaceSelect => '選擇片段';

  @override
  String get shooterWorkspaceChange => '更改投籃人';

  @override
  String get shooterWorkspaceConfirm => '確認更改';

  @override
  String get shooterWorkspaceEmpty => '這組還沒有片段';

  @override
  String shooterWorkspaceSelected(int count) {
    return '已選 $count 段';
  }

  @override
  String get shooterWorkspacePickTarget => '在左側選擇目標投籃人';

  @override
  String shooterWorkspaceDestination(int count, String name) {
    return '已選 $count 段 · 改到「$name」';
  }

  @override
  String shooterWorkspaceMoved(int count, String name) {
    return '已將 $count 段改到「$name」';
  }

  @override
  String get shooterRemoveFromGame => '從本場移除';

  @override
  String shooterRemoveTitle(Object name) {
    return '從本場移除“$name”？';
  }

  @override
  String get shooterRemoveImpact => '他的片段會回到「待辨認」，名單和其他比賽里仍會保留。';

  @override
  String shooterRemovedFromGame(Object name) {
    return '已從本場移除“$name”';
  }

  @override
  String get shooterWorkspaceUndone => '已復原更改';

  @override
  String get shooterWorkspaceExportGroup => '匯出目前分組';

  @override
  String shooterWorkspaceVideo(int number) {
    return '影片 $number';
  }

  @override
  String get shooterWorkspaceUnavailable => '原影片無法播放';

  @override
  String get shooterWorkspacePause => '暫停片段';

  @override
  String get shooterWorkspacePlay => '播放片段';

  @override
  String get shooterConfirmPerson => '確認投籃人';

  @override
  String get shooterRejectReference => '圖不是他';

  @override
  String get shooterRestoreReference => '恢復使用這張圖';

  @override
  String shooterSuggestionEnter(String name) {
    return '$name · 按 Enter 確認';
  }

  @override
  String get exportPreviewChoose => '預覽並挑選片段';

  @override
  String get exportPreviewShortcuts =>
      '↑/↓ 上一段/下一段 · 空白鍵 播放/暫停 · C 選取並繼續 · X 不匯出並繼續';

  @override
  String get exportPreviewDone => '完成';

  @override
  String get exportPreviewUndo => '復原移除';

  @override
  String get exportPreviewRemove => '從本次匯出移除';

  @override
  String exportPreviewIncluded(int included, int total) {
    return '已選 $included / $total 段';
  }

  @override
  String get exportPreviewReady => '9:16 直式預覽';

  @override
  String get exportPreviewLoading => '正在生成直式預覽…';

  @override
  String get exportPreviewFailed => '無法播放這段的匯出預覽。';

  @override
  String get exportPreviewRetry => '重試';

  @override
  String get exportPreviewEmpty => '請勾選片段後預覽';

  @override
  String exportPreviewSegment(int number) {
    return '影片 $number';
  }

  @override
  String exportPreviewFileCount(int count) {
    return '$count 個 MP4';
  }

  @override
  String get exportPreviewUntagged => '未標記';

  @override
  String exportPreviewOverlapping(String range) {
    return '合併後時間 $range';
  }

  @override
  String get exportPreviewPrepareAll => '提前準備全部';

  @override
  String get exportPreviewChecking => '正在核對預覽…';

  @override
  String get exportPreviewRemaining => '準備剩餘片段';

  @override
  String exportPreviewPreparing(int done, int total) {
    return '已就緒 $done/$total';
  }

  @override
  String exportPreviewPreloading(int done, int total) {
    return '正在生成預覽 · $done/$total';
  }

  @override
  String exportPreviewPrepared(int done, int total) {
    return '已全部就緒 $done/$total';
  }

  @override
  String exportPreviewPrepareRetry(int retry, int total) {
    return '重試未就緒的 $retry / $total 段';
  }

  @override
  String get exportPreviewPrepareCancel => '取消準備';

  @override
  String get reviewStatusMissed => '未進';

  @override
  String get reviewStatusNonShot => '非投籃';

  @override
  String get reviewMarkNonShot => '非投籃';

  @override
  String reviewMarkNonShotShort(String keys) {
    return '非投籃 ($keys)';
  }

  @override
  String get reviewMarkNonShotTooltip => '標為非投籃（不算投籃、不刪原影片，隨時可找回）';

  @override
  String get reviewRestoreClip => '恢復';

  @override
  String get reviewRestoreClipTooltip => '放回原列表並保留分數';

  @override
  String get reviewRestoreHint => '恢復後會放回原列表並保留分數';

  @override
  String reviewNonShotBanner(int count) {
    return '非投籃 · $count 段（不算投籃，不刪原影片）';
  }

  @override
  String get reviewBackToReview => '返回審核';

  @override
  String get reviewPointsLabel => '分值';

  @override
  String get reviewPointsOne => '1分 (罰球)';

  @override
  String get reviewPointsThree => '3分';

  @override
  String get reviewPointsOneBadge => '1分';

  @override
  String get reviewPointsThreeBadge => '3分';

  @override
  String reviewPointsTooltipOne(String mod) {
    return '標 1 分（罰球），再按或按 ${mod}0 回預設 2 分';
  }

  @override
  String reviewPointsTooltipThree(String mod) {
    return '標 3 分，再按或按 ${mod}0 回預設 2 分';
  }

  @override
  String get reviewTagsLabel => '標籤';

  @override
  String get reviewFrequentTags => '常用標籤';

  @override
  String get reviewAddTag => '+ 標籤';

  @override
  String reviewNeverNearRimGroup(int count) {
    return '沒到籃框 $count 段（不算命中率）';
  }

  @override
  String get reviewNeverNearRimHelp => '這些片段球沒靠近籃框，不算投籃；展開可改回。';

  @override
  String reviewNonShotFirstHint(String keys) {
    return '「未進」會算入命中率；不是投籃可按 V / $keys 標為「非投籃」，不刪原影片，隨時可在頂欄找回。';
  }

  @override
  String get reviewInspectorNavHint => '空白鍵 播放 · ↑↓ 切段';

  @override
  String get reviewDecisionKeep => '進球';

  @override
  String get reviewDecisionMissed => '未進';

  @override
  String shooterWorkspaceMarkedNonShot(int count) {
    return '已將 $count 段標為非投籃';
  }

  @override
  String get shortcutsModalSubtitle => '按目前所在頁面分組查看常用操作';

  @override
  String get shortcutsTabReview => '審核工作台';

  @override
  String get shortcutsTabShooters => '投籃人整理';

  @override
  String get shortcutsTabPortrait => '9:16 直式挑選';

  @override
  String get shortcutsGroupDecision => '判定與狀態';

  @override
  String get shortcutsGroupPointsTags => '分值與標記';

  @override
  String get shortcutsGroupPlayback => '播放與導航';

  @override
  String get shortcutsGroupRange => '調整範圍視窗';

  @override
  String get shortcutsGroupFilterTip => '篩選提示';

  @override
  String get shortcutsFilterTipBody =>
      '未標分的球預設算 2 分。標為「非投籃」的片段放在右側頂欄「非投籃」里，隨時可找回。';

  @override
  String get shortcutsPlatformNote => 'Windows 端 ⌘ 對應 Ctrl，⌥ 對應 Alt';

  @override
  String get shortcutsCloseEsc => '關閉 (Esc)';

  @override
  String get shortcutsReviewKeep => '判為進球';

  @override
  String get shortcutsReviewMissed => '判定為未進（計入命中率）';

  @override
  String get shortcutsReviewNonShot => '標為非投籃（不算投籃，不刪原影片）';

  @override
  String get shortcutsReviewSkip => '略過目前片段';

  @override
  String get shortcutsReviewUndo => '復原上一步操作';

  @override
  String get shortcutsReviewPointOne => '標 1 分（罰球），再按回預設 2 分';

  @override
  String get shortcutsReviewPointThree => '標 3 分，再按回預設 2 分';

  @override
  String get shortcutsReviewPointClear => '清除分值（回預設 2 分）';

  @override
  String get shortcutsReviewTags => '打標籤（0 清除）';

  @override
  String get shortcutsReviewShooters => '快速歸屬投籃人（支援未進片段）';

  @override
  String get shortcutsReviewPlay => '播放 / 暫停目前片段';

  @override
  String get shortcutsReviewPrevNext => '切換上一段 / 下一段';

  @override
  String get shortcutsReviewSeek => '後退 / 前進 2 秒（加 Shift 微調 0.1 秒）';

  @override
  String get shortcutsReviewAnnotations => '顯示 / 隱藏球路標注';

  @override
  String get shortcutsReviewLoop => '開關片段循環播放';

  @override
  String get shortcutsReviewAudio => '靜音 / 音量 -10% / +10%';

  @override
  String get shortcutsShooterMove => '切換片段';

  @override
  String get shortcutsShooterPlay => '播放 / 暫停目前片段';

  @override
  String get shortcutsShooterOriginal => '看原影片';

  @override
  String get shortcutsShooterConfirm => '按推薦歸組';

  @override
  String get shortcutsShooterAssign =>
      '按分組前的字母鍵，快速歸入第 1–18 個投籃人（A S D F G · Q W E R T · H J K L · Y U I O）';

  @override
  String get shortcutsShooterNonShot => '標為非投籃（不算投籃，不刪原影片）';

  @override
  String get shortcutsShooterSelectAll => '全選目前分組卡片';

  @override
  String get shortcutsShooterUndo => '復原上一步操作';

  @override
  String get shortcutsShooterClear => '清除選擇';

  @override
  String get shortcutsPortraitPrevNext => '切換上一段 / 下一段';

  @override
  String get shortcutsPortraitPlay => '播放 / 暫停直式預覽';

  @override
  String get shortcutsPortraitKeep => '匯出這個片段';

  @override
  String get shortcutsPortraitExclude => '不匯出這個片段';

  @override
  String get statsTitle => '比賽資料';

  @override
  String get statsByShooter => '按投籃人';

  @override
  String get statsByTag => '按標籤';

  @override
  String get statsExportCsv => '匯出表格 (CSV)';

  @override
  String get statsCsvTypeLabel => 'CSV 表格';

  @override
  String get statsCsvExported => '比賽資料已匯出';

  @override
  String statsCsvExportFailed(String error) {
    return '匯出表格失敗：$error';
  }

  @override
  String get statsTotalPoints => '總得分';

  @override
  String get statsPointsUnit => '分';

  @override
  String get statsDefaultTwoHint => '未標分的球預設算 2 分';

  @override
  String get statsOverallHitRate => '總命中率';

  @override
  String statsEffectiveAttempts(int made, int attempts) {
    return '進 $made / 共 $attempts 投';
  }

  @override
  String statsFieldGoalRate(String rate) {
    return '兩分+三分 $rate';
  }

  @override
  String get statsShotBreakdown => '投籃分布';

  @override
  String statsMadeCount(int count) {
    return '$count 進球';
  }

  @override
  String statsMissedCount(int count) {
    return '$count 未進';
  }

  @override
  String statsMissedSplit(int manual, int auto) {
    return '手動判沒進 $manual · 系統判沒進 $auto';
  }

  @override
  String get statsFreeThrowLabel => '罰球 (1分)';

  @override
  String get statsTwoPointLabel => '兩分 (預設)';

  @override
  String get statsThreePointLabel => '三分 (3分)';

  @override
  String get statsTableShooterTitle => '按投籃人統計';

  @override
  String get statsTableTagTitle => '按標籤統計';

  @override
  String get statsTableTagNote => '多標籤片段分別計入各標籤，各行不相加匯總';

  @override
  String get statsColShooter => '投籃人';

  @override
  String get statsColTag => '標籤';

  @override
  String get statsColPoints => '得分';

  @override
  String get statsColMadeAttempts => '命中/出手';

  @override
  String get statsColHitRate => '命中率';

  @override
  String get statsColTwoPt => '兩分';

  @override
  String get statsColThreePt => '三分';

  @override
  String get statsColFreeThrow => '罰球';

  @override
  String get statsUnassignedShooter => '未歸屬';

  @override
  String get statsUntagged => '未標記';

  @override
  String get statsTimeBucketsTitle => '每 10 分鐘進球分布';

  @override
  String statsBucketLabel(int start, int end) {
    return '$start–$end 分';
  }

  @override
  String statsBucketSegmentLabel(int segment, int start, int end) {
    return '第 $segment 段 $start–$end 分';
  }

  @override
  String statsBucketCount(int count) {
    return '$count 球';
  }

  @override
  String statsFootnoteWithUnreviewed(int count) {
    return '$count 段疑似還沒看，暫不算命中率 · 未標分的球預設算 2 分';
  }

  @override
  String get statsFootnoteDefaultTwo => '未標分的球預設算 2 分';

  @override
  String statsFootnoteNonShots(int total, int manual, int auto) {
    return '未計入 $total 段非投籃（手動 $manual · 球沒到筐 $auto）';
  }

  @override
  String get mobileReviewHintNonShot =>
      '「未進」算投丟、計命中率；不是投籃的片段可點底部「非投籃」標記，不刪原影片，隨時可在頂欄「非投籃」找回。';

  @override
  String get mobileReviewPointsHint => '預設 2 分';

  @override
  String mobileReviewMoreTitle(int index) {
    return '片段 #$index · 更多操作';
  }

  @override
  String get mobileReviewEditNote => '添加或編輯備注';

  @override
  String get mobileReviewMarkNonShotTitle => '標為非投籃';

  @override
  String get mobileReviewMarkNonShotDesc => '不算入命中率，不刪原影片，隨時能找回';

  @override
  String mobileReviewViewNonShots(int count) {
    return '查看非投籃片段 ($count)';
  }

  @override
  String get mobileReviewGoRestore => '去恢復';

  @override
  String mobileReviewRestoreSheetTitle(int count) {
    return '非投籃片段 ($count)';
  }

  @override
  String get mobileReviewRestoreSheetDesc => '不刪原影片，點恢復放回原列表並保留分數';

  @override
  String mobileReviewRestoreWasStatus(String status) {
    return '原：$status';
  }

  @override
  String get mobileReviewAllNonShotEmpty => '目前沒有可審核片段';

  @override
  String mobileReviewAllNonShotDetail(int count) {
    return '已有 $count 段標為非投籃，隨時可找回。';
  }

  @override
  String get mobileReviewRestoredAll => '已全部恢復';

  @override
  String get mobileReviewGoalButton => '進球';

  @override
  String get mobileReviewMarkGoalButton => '改判進球';

  @override
  String get mobileReviewMarkMissedButton => '改判未進';

  @override
  String get mobileReviewRestoreOriginalButton => '恢復原狀態';

  @override
  String get mobileReviewNonShotEmptyTitle => '還沒有非投籃片段';

  @override
  String get mobileReviewNonShotEmptyDetail =>
      '不是投籃的片段可點底部「非投籃」歸入這裡，不刪原影片，隨時可恢復。';

  @override
  String get mobileReviewMissedDone => '已判未進';

  @override
  String get mobileReviewTileManualMissed => '手動判沒進';

  @override
  String get mobileReviewTileAutoMissed => '系統判沒進';

  @override
  String get mobileReviewTileNotNearRim => '球沒到筐';

  @override
  String get mobileStatsShareCsv => '分享 CSV';

  @override
  String get mobileStatsEntryAction => '查看 / 分享 CSV';

  @override
  String mobileStatsEntrySummary(
    int points,
    String rate,
    int made,
    int attempts,
  ) {
    return '$points 分 · 命中率 $rate ($made/$attempts)';
  }

  @override
  String get mobileStatsEntryEmpty => '0 分 · 命中率 —';

  @override
  String get mobileStatsSortedByPoints => '按得分排序';

  @override
  String mobileStatsMissedSplit(int manual, int auto) {
    return '手動判沒進 $manual · 系統判沒進 $auto';
  }

  @override
  String mobileStatsUnreviewedLine(int count) {
    return '$count 段疑似還沒看，暫不算命中率';
  }

  @override
  String mobileStatsCsvShareFailed(String error) {
    return '分享 CSV 失敗：$error';
  }

  @override
  String mobileStatsTimeBucketsCustom(int minutes) {
    return '每 $minutes 分鐘進球分布';
  }

  @override
  String get mobileExportNonShotExcluded => '已自動略過非投籃片段';

  @override
  String get reviewInspectorEmptyHint => '目前篩選下暫無片段，可切換上方頁簽查看';

  @override
  String get exportTabClips => '匯出精華';

  @override
  String get exportTabStats => '比賽資料';

  @override
  String get exportViewFullStats => '查看完整統計';

  @override
  String get exportStatsEmptyTitle => '暫無比賽資料';

  @override
  String get exportStatsEmptyBody => '分析出片段後，這裡會自動統計得分和命中率。';

  @override
  String get statsShooterUnassignedMissNotice =>
      '自動分組預設只認進球，未進暫未歸人，所以先不顯示個人命中率。';

  @override
  String get statsHitRateHelpBody =>
      '為什麼個人命中率顯示 — ？\n自動投籃人分組預設只辨識進球，投丟的球還在「未歸屬」里；只按進球算會滿屏 100%，沒有參考價值。\n\n想看某位球員的真實命中率，只需兩步：\n1. 去審核頁「未進」里，把他的投丟片段歸到他名下（可用鍵盤 A–L 快速歸人）；\n2. 順手把不是投籃的片段按刪除鍵標為「非投籃」，算出來的命中率就會更准。';

  @override
  String get statsHitRateHelpTooltip => '為什麼顯示 — ？';

  @override
  String statsMadeWithShare(int made, String share) {
    return '$made 球 · $share';
  }

  @override
  String get statsMadeOnlyZero => '0 球';

  @override
  String get statsHighlightsTitle => '本場亮點';

  @override
  String get statsHighlightScoringLeader => '得分王';

  @override
  String statsHighlightScoringLeaderDetail(int points, int made, String share) {
    return '$points 分（$made 球，佔全場 $share）';
  }

  @override
  String get statsHighlightLongestStreak => '全場最長連進';

  @override
  String statsHighlightStreakValue(int count) {
    return '最高連進 $count 球';
  }

  @override
  String statsHighlightStreakSegment(int segment, String range) {
    return '第 $segment 段 $range';
  }

  @override
  String get statsHighlightHottestPeriod => '火力最旺時段';

  @override
  String statsHighlightPeriodValue(String period, int count) {
    return '$period · $count 球';
  }

  @override
  String get statsHighlightThreePointLeader => '三分王';

  @override
  String statsHighlightThreePointValue(String name, int made) {
    return '$name · $made 記三分';
  }

  @override
  String get statsHighlightFreeThrowLeader => '罰球王';

  @override
  String statsHighlightFreeThrowValue(String name, int made) {
    return '$name · $made 記罰球';
  }

  @override
  String get statsHighlightScoringMix => '得分構成';

  @override
  String statsHighlightScoringMixValue(
    String twoShare,
    String threeShare,
    String ftShare,
  ) {
    return '兩分 $twoShare · 三分 $threeShare · 罰球 $ftShare';
  }

  @override
  String get projectTotalClips => '全部片段';

  @override
  String get projectExportReadyClips => '待匯出片段';

  @override
  String get homeStatusUncounted => '未統計';

  @override
  String get privacyNote => '隱私說明';

  @override
  String mobileStatsShowOtherRows(int count) {
    return '展開其餘 $count 行';
  }

  @override
  String get mobileStatsCollapseRows => '收起';

  @override
  String get mobileReviewPlaybackAssist => '播放輔助';

  @override
  String get mobileReviewAutoReplay => '自動重播';

  @override
  String get mobileReviewShowTrajectory => '顯示軌跡';

  @override
  String get mobileExportClipsDetail => '每個片段分別儲存';

  @override
  String get mobileExportMergedDetail => '按時間拼成一條精華';

  @override
  String get mobileExportLabelsDetail => '每個標籤分別生成影片';

  @override
  String mobileExportOmittedClips(int count) {
    return '不匯出 $count 段';
  }

  @override
  String get mobileStatsHighlightTopTag => '最高分標籤';

  @override
  String mobileStatsHighlightTopTagValue(String name, int points, int made) {
    return '$name · $points 分 · $made 球';
  }

  @override
  String get mobileStatsHighlightPrimaryScoring => '主要得分方式';

  @override
  String mobileStatsHighlightPrimaryScoringValue(
    String category,
    int points,
    String share,
  ) {
    return '$category · $points 分（佔 $share）';
  }

  @override
  String get mobileExportOriginalShortDesc => '不裁切，比直式快';

  @override
  String get mobileExportPortraitShortDesc => '逐影格重編，較慢耗電';

  @override
  String get mobileExportPortraitDesktopTip =>
      '整場長片、投籃人自動分組與直式跟球，推薦用 BHE 電腦版（大屏快速鍵審球、匯出更快）';

  @override
  String get mobileDesktopLearnMore => '瞭解電腦版';

  @override
  String get mobileDesktopMenuEntry => '電腦版更高效';

  @override
  String get mobileProjectListDesktopTip => '整場長片或直式跟球，用 BHE 電腦版審球匯出更快';

  @override
  String get mobileDesktopSheetTitle => 'BHE 電腦版';

  @override
  String get mobileDesktopSheetSubtitle =>
      '手機適合隨手剪單場；整場長片和精細整理，用 Mac / Windows 電腦版更省時間。';

  @override
  String get mobileDesktopBenefitReviewTitle => '大屏快速鍵連審';

  @override
  String get mobileDesktopBenefitReviewBody => '左右切段、一鍵判球，幾百段幾分鐘審完。';

  @override
  String get mobileDesktopBenefitShootersTitle => '投籃人自動分組';

  @override
  String get mobileDesktopBenefitShootersBody => '自動區分同場球員，按人整理進球與資料。';

  @override
  String get mobileDesktopBenefitExportTitle => '直式全程跟球與更快匯出';

  @override
  String get mobileDesktopBenefitExportBody => '電腦算力順滑裁切 9:16，批次匯出不發燙。';

  @override
  String get mobileDesktopStoreGuide => '可在 Mac App Store 或電腦端搜尋 BHE';

  @override
  String get mobileDesktopOfficialSiteLabel => '電腦版官網';

  @override
  String get mobileDesktopCopyUrl => '複製官網地址';

  @override
  String get mobileDesktopUrlCopied => '已複製官網地址';

  @override
  String get shooterRememberOption => '儲存到常用名單';

  @override
  String get shooterReferencePickHint => '確認並選擇 1–2 張清晰出手參考照';

  @override
  String shooterReferenceCount(int count) {
    return '已有 $count 張參考照';
  }

  @override
  String get shooterNoReference => '僅姓名，暫無照片';

  @override
  String get shooterRosterNameConflict => '該名單已有同名球友，請修改姓名或明確選擇已有球友。';

  @override
  String get shooterDeleteReference => '刪除這張參考照';

  @override
  String shooterPrepareRosterMembers(String names) {
    return '目前常用球友：$names';
  }

  @override
  String shooterPrepareRosterReady(int count) {
    return '$count 位球友已有參考照；下次同球衣出場更容易自動認出。';
  }

  @override
  String get shooterPrepareRosterEmpty => '目前常用球友名單還沒有參考照。';

  @override
  String get shooterRememberCreateMember => '新建常用球友';

  @override
  String shooterReferencePhotoLabel(int index) {
    return '參考照片 $index';
  }

  @override
  String get shooterRosterHelp =>
      '選擇本場名單用於跨場認人；改名時勾選「儲存到常用名單」儲存參考照，新場或點「重新分組」時才會按參考照自動匹配。切名單不會覆蓋已手動分配的片段。';

  @override
  String get shooterRosterHasReferences => '已有參考照';

  @override
  String get shooterRosterNoReferences => '暫無參考照';

  @override
  String get reviewShooterGuide =>
      '點「換人」，或直接按鍵盤字母鍵（鍵位見「換人」列表），就能給片段標投籃人，不必先辨識，也不必先選名單。跑過自動辨識後，系統會按這場的衣著提示還有哪些片段很像，可勾選核對後一鍵歸入；想把球友存進常用名單並儲存參考照，請到「查看分組」里改名並勾選「儲存到常用名單」。';

  @override
  String get reviewFilterGuide =>
      '可在進球、疑似、未進、非投籃和全部之間切換；全部含所有狀態。三種判定可直接互切，預設只匯出進球。';

  @override
  String get reviewShortcutsGuide =>
      'C 判進球，X 判未進，V 判非投籃；Shift+P 看進筐前後，Shift+F 看完整出手。標籤用 1–9，投籃人用左手單鍵 A–G / Q–T / H–L / Y–O，B 清除目前投籃人歸屬。';

  @override
  String get exportModeGuide =>
      '可合併成一個影片，或每個片段單獨匯出；打過標籤時也可按標籤各出一個。分好投籃人後，還能選擇每人各出一個影片。';

  @override
  String get exportPortraitGuide =>
      '預設橫式保留完整視野；切換到「直式 9:16」會自動跟球居中，適合手機短影片，也可先預覽再微調畫面。';

  @override
  String get filmingGuideButton => '拍攝指南';

  @override
  String get filmingGuideMenu => '怎麼拍更准？';

  @override
  String get shooterNewRoster => '+ 新建名單';

  @override
  String get shooterNewRosterName => '名單名稱';

  @override
  String get shooterSaveNamedAsRoster => '把本場已命名球友存為名單';

  @override
  String get shooterSaveCurrentAsRoster => '存為常用名單';

  @override
  String shooterRosterSavedNamed(String name) {
    return '已存為「$name」，本場已命名球友都在裡面了。';
  }

  @override
  String get shooterNameHint => '輸入球友名字...';

  @override
  String shooterShirtBlack(int n) {
    return '黑衣 $n';
  }

  @override
  String shooterShirtWhite(int n) {
    return '白衣 $n';
  }

  @override
  String shooterShirtGray(int n) {
    return '灰衣 $n';
  }

  @override
  String shooterShirtRed(int n) {
    return '紅衣 $n';
  }

  @override
  String shooterShirtOrange(int n) {
    return '橙衣 $n';
  }

  @override
  String shooterShirtYellow(int n) {
    return '黃衣 $n';
  }

  @override
  String shooterShirtGreen(int n) {
    return '綠衣 $n';
  }

  @override
  String shooterShirtBlue(int n) {
    return '藍衣 $n';
  }

  @override
  String shooterShirtPurple(int n) {
    return '紫衣 $n';
  }

  @override
  String get shooterRosterCreateError => '名單名稱不能為空或已存在，請修改後重試。';

  @override
  String get shooterNoRosterGuide => '選定或新建常用名單後，可跨場復用名字和快速鍵。';

  @override
  String get shooterOpenRoster => '打開本場名單';

  @override
  String get shooterAutoStart => '自動辨識';

  @override
  String get shooterAutoGoals => '自動辨識（僅進球）';

  @override
  String get shooterManual => '手動標人';

  @override
  String get shooterAutoGoalsHint =>
      '預設辨識進球和疑似前面（自動略過可能沒進）；也可以不辨識，直接點「換人」手動標人。';

  @override
  String get shooterManualHint => '選定或新建名單後即可手動標人，無需等待自動辨識。';

  @override
  String get shooterAutoIncludeSuspect => '包含疑似片段（略過可能沒進）';

  @override
  String get shooterAutoSupplement => '有新增片段後，點右側 ⋯ →「重新辨識投籃人」補辨識';

  @override
  String get shooterFoldSmallGroups => '折疊零散';

  @override
  String shooterAcceptSuggestion(String name) {
    return '可能是 $name？點此採納';
  }

  @override
  String get shooterGuideManualAuto =>
      '預設辨識進球和疑似前面（略過可能沒進），也可以不辨識，直接點「換人」或按字母鍵手動標人。';

  @override
  String get shooterNoReferenceAvailable =>
      '本組沒有可用出手參考照。請先選有清晰出手畫面的片段，或取消勾選僅改名。';

  @override
  String shooterLikeBoth(int groups, int clips, String name) {
    return '發現 $groups 個未命名分組、$clips 段待辨認很像 $name';
  }

  @override
  String shooterLikeGroupsOnly(int groups, int total, String name) {
    return '發現 $groups 個未命名分組（共 $total 段）很像 $name';
  }

  @override
  String shooterLikeClipsOnly(int clips, String name) {
    return '發現 $clips 段待辨認很像 $name';
  }

  @override
  String shooterLikeMore(int count) {
    return '另有 $count 位';
  }

  @override
  String get shooterLikeReview => '查看並一鍵歸入';

  @override
  String get shooterLikeCollapse => '收起';

  @override
  String get shooterLikeDismiss => '先不處理';

  @override
  String shooterLikePersonTitle(String name) {
    return '很像 $name';
  }

  @override
  String shooterLikeGroupTile(int count) {
    return '未命名分組 · $count 段';
  }

  @override
  String shooterLikeAssign(String name, int count) {
    return '歸入 $name（$count）';
  }

  @override
  String get shooterLikeSelectAll => '全選';

  @override
  String get shooterLikeClear => '全不選';

  @override
  String get shooterLikeUncheckHint => '認錯的項可取消勾選，其餘一鍵歸入；可復原。';

  @override
  String shooterLikeReviewHint(int count, String name) {
    return '還有 $count 段待辨認很像 $name';
  }

  @override
  String get shooterLikeReviewAction => '查看歸入';

  @override
  String get shooterZoomTooltip => '放大看投籃人';

  @override
  String get shooterQuickAssign => '歸給';

  @override
  String shooterQuickAssignTip(String name) {
    return '把選取的片段歸給 $name';
  }

  @override
  String shooterRosterHiddenHint(int count) {
    return '名單里還有 $count 位常客暫無片段，選取片段後可直接歸給他們。';
  }

  @override
  String get shooterRosterRegulars => '名單常客';

  @override
  String get shooterCreateGroupRegulars => '或直接選名單里的球友';

  @override
  String get shooterRosterChipTip => '切換本場名單';

  @override
  String shooterRosterSyncLabel(int count) {
    return '補進名單 · $count';
  }

  @override
  String shooterRosterSyncTip(int count, String roster) {
    return '把本場 $count 位新球友補進「$roster」';
  }

  @override
  String shooterRosterSynced(int count, String roster) {
    return '已把 $count 位新球友補進「$roster」，名單原有成員不變。';
  }

  @override
  String shooterRosterSwitchedManual(String name) {
    return '已切換為「$name」。現在就能按鍵盤字母鍵（如 A、S、D）給片段標人，不必先辨識。';
  }

  @override
  String shooterRosterSwitchedKeep(String name) {
    return '已切換為「$name」。手動標好的片段已保留，原先自動認出的名字已清空；想按新名單自動匹配，請點「重新辨識投籃人」。';
  }

  @override
  String shooterKeptKeysHint(String keys) {
    return '未出場常客保留鍵位：$keys';
  }

  @override
  String get shooterKeptKeysSeparator => '、';

  @override
  String get shooterRosterDialogTitle => '本場球友名單';

  @override
  String get shooterRosterDialogSubtitle =>
      '選好名單後，常客固定快速鍵直接生效；存過參考照的球友，新場會自動優先匹配';

  @override
  String get shooterRosterSearchPlaceholder => '搜名單名或球友名字...';

  @override
  String get shooterRosterSavedSection => '常用名單';

  @override
  String shooterRosterCount(int count) {
    return '$count 個';
  }

  @override
  String get shooterRosterActiveBadge => '本場在用';

  @override
  String shooterRosterMetaWithRefs(int count, int refs) {
    return '$count 位球友 · $refs 人有參考照';
  }

  @override
  String shooterRosterMetaNoRefs(int count) {
    return '$count 位球友 · 暫無參考照';
  }

  @override
  String get shooterRosterSearchEmpty => '沒搜到匹配的名單或球友';

  @override
  String get shooterRosterNoneTitle => '本場不用名單';

  @override
  String get shooterRosterNoneMeta => '僅按本場臨時名字分組';

  @override
  String get shooterRosterNewButton => '+ 新建常用名單';

  @override
  String get shooterRosterCreateEmpty => '新建空白名單';

  @override
  String shooterRosterDetailCount(int count, int refs) {
    return '$count 位常客 · $refs 人有參考照';
  }

  @override
  String get shooterRosterManage => '管理';

  @override
  String get shooterRosterRename => '重命名名單';

  @override
  String get shooterRosterDelete => '刪除名單';

  @override
  String shooterRosterDeleteBody(String name) {
    return '刪除「$name」後，該名單及已存參考照將被移除；本場已經手動標好的片段不會改動。';
  }

  @override
  String shooterRosterUnsyncedBanner(int count, String name) {
    return '本場有 $count 位已命名球友還沒收進「$name」';
  }

  @override
  String get shooterRosterSyncOneClick => '一鍵補進名單';

  @override
  String get shooterRosterRemoveMember => '從名單移出';

  @override
  String get shooterRosterMembersEmpty => '名單里還沒有球友，可在下方直接添加';

  @override
  String shooterRosterAddPlaceholder(String name) {
    return '輸入球友名字直接添加到「$name」...';
  }

  @override
  String get shooterRosterAddButton => '+ 加人';

  @override
  String shooterRosterDuplicateMember(String name) {
    return '「$name」已經在這個名單里了';
  }

  @override
  String get shooterRosterNoneDetailTitle => '本場不用常用名單';

  @override
  String get shooterRosterNoneLead => '適合偶爾拍一場陌生球局';

  @override
  String get shooterRosterNoneBody1 =>
      '只記錄你在這場里起的名字，不會套用任何常客快速鍵，也不會把這場的人寫進常用名單。';

  @override
  String get shooterRosterNoneBody2 => '如果這場球友以後還會一起打，隨時可以把他們存成新名單。';

  @override
  String get shooterRosterFooterTip => '切換名單不會改動你已經手動標好的片段';

  @override
  String shooterRosterSwitchTo(String name) {
    return '切換到「$name」';
  }

  @override
  String get shooterRosterClearSelection => '本場不套用名單';

  @override
  String get shooterRosterDone => '完成';

  @override
  String shooterZeroRegularsToggle(int count) {
    return '未出場常客（$count 位）';
  }

  @override
  String get shooterRerunFull => '全部重新辨識';

  @override
  String get shooterRerunFullImpact =>
      '會略過舊快取，用新版引擎重新提取所有片段並自動分組；你手動標好的人和片段都會保留。';

  @override
  String get shooterErrNoCandidates => '目前專案還沒有可辨識的進球或疑似片段，請先完成檢測或手動添加片段。';

  @override
  String get shooterErrSourcesFailed => '無法讀取原影片，請檢查影片檔案是否已移動或刪除。';

  @override
  String get shooterErrInterrupted => '上次辨識已中斷，可點重試繼續。';

  @override
  String get shooterSectionPending => '待處理';

  @override
  String shooterSectionRoster(String name) {
    return '常客名單 · $name';
  }

  @override
  String get shooterSectionReorderHint => '拖曳調序';

  @override
  String get shooterSectionNamed => '已命名球友';

  @override
  String get shooterSectionGuests => '本場其他球友';

  @override
  String get shooterSectionGuestsHint => '自動補鍵';

  @override
  String get shooterSectionUnnamed => '未命名分組';

  @override
  String shooterMergeRenameTitle(String name) {
    return '合併到已有的「$name」？';
  }

  @override
  String shooterMergeRenameBody(int count, String name) {
    return '已經有一位叫「$name」的球友。合併後，目前分組的 $count 段會歸到「$name」名下，這個分組不再單獨保留。';
  }

  @override
  String get shooterMergeAction => '合併';

  @override
  String get shooterRerunConfirm => '重新辨識投籃人';

  @override
  String shooterExportPendingSkipped(int count) {
    return '另有 $count 段待辨認，不會匯出';
  }

  @override
  String get shooterExportOrganize => '去整理';

  @override
  String get shooterRosterEmptyList =>
      '還沒有常用名單。點下方「+ 新建常用名單」，把常一起打球的朋友存下來，下次直接用。';

  @override
  String shooterRosterRemoveMemberTitle(String name) {
    return '把「$name」移出名單？';
  }

  @override
  String get shooterRosterRemoveMemberBody => '跨場參考照將一並刪除；本場已標的片段仍保留。';

  @override
  String get shooterRosterRemoveAction => '移出';

  @override
  String get shooterDeleteReferenceTitle => '刪除這張參考照？';

  @override
  String get shooterDeleteReferenceBody =>
      '參考照跨場共用，刪除後之後的比賽不再用它自動認人；本場已標的片段仍保留。';

  @override
  String get shooterDeleteAction => '刪除';

  @override
  String get shooterCancelledKeep => '辨識已取消，之前的分組仍保留';

  @override
  String shooterRosterChipNamed(String name) {
    return '名單 · $name';
  }

  @override
  String get shooterRosterChipEmpty => '選名單';

  @override
  String get projectDetails => '專案詳情';

  @override
  String get openSourceVideoLocation => '打開原影片位置';

  @override
  String get openSourceVideoMissingHint => '原影片已移位';

  @override
  String get openProjectDataFolder => '打開專案資料目錄';

  @override
  String projectInfoMetaCreatedUpdated(String created, String updated) {
    return '建立於 $created · 更新於 $updated';
  }

  @override
  String get projectInfoSourceSection => '原影片資訊';

  @override
  String projectInfoSourceCount(int count) {
    return '原影片資訊（共 $count 段）';
  }

  @override
  String projectInfoExpandVideos(int count) {
    return '展開查看全部 $count 段';
  }

  @override
  String get projectInfoCollapseVideos => '收起';

  @override
  String get projectInfoSourceMovedTitle => '原影片已移位';

  @override
  String get projectInfoSourceMovedDesc =>
      '原影片已被移動或刪除；仍可查看已有分析記錄，重新定位後即可恢復播放與匯出。';

  @override
  String get projectInfoSourceMissingShort => '原路徑未找到檔案';

  @override
  String get projectInfoRelink => '重新定位';

  @override
  String get projectInfoOpenLocation => '打開位置';

  @override
  String get projectInfoCopyPath => '複製路徑';

  @override
  String get projectInfoCopied => '已複製路徑';

  @override
  String get projectInfoLandscape => '橫式';

  @override
  String get projectInfoPortrait => '直式';

  @override
  String projectInfoCodecColor(String codec, String color) {
    return '編碼：$codec · 色彩：$color';
  }

  @override
  String projectInfoCodecOnly(String codec) {
    return '編碼：$codec';
  }

  @override
  String get projectInfoColorDolbyVision => '杜比視界';

  @override
  String get projectInfoAnalysisSection => '分析與辨識記錄';

  @override
  String get projectInfoAnalysisModeLabel => '分析模式';

  @override
  String get projectInfoAnalysisModeStandard => '標準分析';

  @override
  String get projectInfoAnalysisModeFast => '快速分析';

  @override
  String get projectInfoAnalysisDurationLabel => '分析耗時';

  @override
  String get projectInfoAnalysisCompletedLabel => '完成時間';

  @override
  String get projectInfoAnalysisDeviceLabel => '加速設備';

  @override
  String get projectInfoGpuAccelerated => 'GPU 加速';

  @override
  String get projectInfoCpuMode => 'CPU 模式';

  @override
  String get projectInfoNotRecorded => '未記錄';

  @override
  String projectInfoClipsTotal(int count) {
    return '共 $count 段';
  }

  @override
  String projectInfoClipsGoals(int count) {
    return '進球 $count';
  }

  @override
  String projectInfoClipsSuspect(int count) {
    return '疑似 $count';
  }

  @override
  String projectInfoClipsExcluded(int count) {
    return '未進 $count';
  }

  @override
  String projectInfoClipsNonShot(int count) {
    return '非投籃 $count';
  }

  @override
  String projectInfoClipsReviewed(int count) {
    return '已審 $count';
  }

  @override
  String get projectInfoShooterLabel => '投籃人分組';

  @override
  String get projectInfoShooterNotRun => '尚未執行投籃人分組';

  @override
  String projectInfoShooterSummary(int groups, int pending) {
    return '已分 $groups 組 · $pending 段待辨認';
  }

  @override
  String projectInfoShooterSummaryWithTime(
    int groups,
    int pending,
    String time,
  ) {
    return '已分 $groups 組 · $pending 段待辨認 · 用時 $time';
  }

  @override
  String get projectInfoRosterLabel => '本場名單';

  @override
  String get projectInfoNoRoster => '未選名單';

  @override
  String get projectInfoStorageSection => '專案資料與空間佔用';

  @override
  String get projectInfoStorageNote => '不刪除原影片';

  @override
  String get projectInfoOpenDataDir => '打開目錄';

  @override
  String get projectInfoCleanableLabel => '可清理快取';

  @override
  String projectInfoCleanableBreakdown(
    String proxies,
    String portrait,
    String previews,
    String detections,
  ) {
    return '代理影片 $proxies · 直式預覽 $portrait · 審核預覽 $previews · 中間檢測 $detections';
  }

  @override
  String get projectInfoRetainedLabel => '安全保留';

  @override
  String projectInfoRetainedBreakdown(
    String db,
    String shooter,
    String exports,
  ) {
    return '資料庫 $db · 投籃人圖 $shooter · 已匯出成品 $exports';
  }

  @override
  String projectInfoCleanCacheButton(String size) {
    return '清理預覽快取（可釋放 $size）';
  }

  @override
  String get projectInfoCleanCacheZero => '暫無可清理快取';

  @override
  String get projectInfoCleanCacheBusy => '任務執行中，暫不可清理';

  @override
  String get projectInfoCleanConfirmTitle => '清理預覽快取？';

  @override
  String projectInfoCleanConfirmBody(String size) {
    return '將清理可釋放的快取檔案（約 $size），不會刪除審核記錄、投籃人分組和已匯出成品。需要看預覽時會自動重建。';
  }

  @override
  String get projectInfoCleanConfirmMissingWarning =>
      '檢測到原影片已移位：清理本機預覽後，在重新定位原影片前將無法回看快取片段。';

  @override
  String get projectInfoCleanConfirmAction => '確認清理';

  @override
  String projectInfoCleanSuccess(String size) {
    return '已清理預覽快取，釋放 $size';
  }

  @override
  String projectInfoCleanFailed(String error) {
    return '清理快取失敗：$error';
  }

  @override
  String projectInfoRecentExport(
    String mode,
    int count,
    String size,
    String time,
  ) {
    return '最近匯出：$mode · $count 段 · $size · $time';
  }

  @override
  String get projectInfoNoExports => '暫無匯出記錄';

  @override
  String get projectInfoExportModeMerge => '合併匯出';

  @override
  String get projectInfoExportModeSeparate => '分別匯出';

  @override
  String get projectInfoExportModeByShooter => '按投籃人匯出';

  @override
  String get projectInfoExportModeByTag => '按標籤匯出';

  @override
  String projectInfoLoadFailed(String error) {
    return '讀取專案詳情失敗：$error';
  }

  @override
  String get projectInfoRelinkSuccess => '已重新定位原影片';

  @override
  String get projectInfoRelinkSourceChanged =>
      '所選檔案不是此專案原來的影片，請重新選擇原影片檔案；如果要換新影片，請新建專案。';

  @override
  String projectInfoRelinkFailed(String error) {
    return '重新定位失敗：$error';
  }

  @override
  String get projectInfoStatusMissing => '原影片缺失';

  @override
  String get projectInfoStatusExported => '已匯出';

  @override
  String get projectInfoStatusPending => '待審核';

  @override
  String get projectInfoStatusEmpty => '暫無片段';

  @override
  String get projectInfoStatusAnalyzing => '分析中';

  @override
  String get projectInfoLoading => '正在讀取專案詳情…';

  @override
  String get videoRotate90 => '旋轉 90°';

  @override
  String get videoRotateTooltip => '順時針旋轉 90°（不修改原影片檔案）';

  @override
  String get videoRotateDisabledDetectingRoi => '正在辨識籃框，完成後可旋轉';

  @override
  String get videoRotateDisabledBusy => '目前有任務進行中，完成後可旋轉';

  @override
  String get videoRotateRedetectRoi => '自動辨識籃框';

  @override
  String get videoRotateConfirmTitle => '旋轉畫面並清空目前分析結果？';

  @override
  String get videoRotateConfirmBody =>
      '旋轉影片方向後，目前影片已有的候選片段、已審結果、籃框位置、投籃人歸屬與本場儲存的參考照會一併清除，需要重新分析。原始影片檔案不會被修改。';

  @override
  String get videoRotateConfirmAction => '旋轉並清空';

  @override
  String videoRotateNoticeWithRoi(int degrees) {
    return '畫面已旋轉至 $degrees°，請重新確認籃框位置';
  }

  @override
  String get videoRotateNoticeResetWithRoi => '已恢復原方向，請重新確認籃框位置';

  @override
  String videoRotateNoticeAngle(int degrees) {
    return '畫面已旋轉至 $degrees°';
  }

  @override
  String get videoRotateNoticeReset => '已恢復原方向';

  @override
  String projectInfoRotated(int degrees) {
    return '旋轉 $degrees°';
  }

  @override
  String get missingVideoLocateTitle => '找不到原影片檔案';

  @override
  String missingVideoLocateBodyWithName(String fileName) {
    return '找不到原影片「$fileName」（可能已被移動或重新命名）。選擇原來的影片檔案可保留全部審核記錄、籃框位置與投籃人分組；也可以先打開專案查看已有內容。';
  }

  @override
  String get missingVideoLocateBody =>
      '原影片檔案可能已被移動或重新命名。選擇原來的影片檔案可保留全部審核記錄、籃框位置與投籃人分組；也可以先打開專案查看已有內容。';

  @override
  String get missingVideoOpenWithoutRelink => '先打開專案';

  @override
  String get missingVideoLocateAction => '選擇原影片';

  @override
  String get relinkDifferentVideoConfirmTitle => '所選影片與原影片不一致，確認替換並清空？';

  @override
  String get relinkDifferentVideoConfirmBody =>
      '所選檔案不是此專案原來的影片。繼續替換會清空目前影片的候選片段、審核結果、籃框位置、投籃人歸屬與本場儲存的參考照，且無法復原。如需保留已有記錄，請取消並重新選擇原影片檔案。';

  @override
  String get relinkDifferentVideoConfirmAction => '替換並清空';

  @override
  String get importAutoDetectRoiNotFound => '未自動識別到籃框，請在畫面上直接拖框選出籃框區域';

  @override
  String get shooterRosterNameDuplicate => '已有同名名單，請換一個名稱。';

  @override
  String get shooterRosterNameEmpty => '名稱不能為空，請輸入名單名稱。';
}
