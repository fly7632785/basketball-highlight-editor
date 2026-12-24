import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'bhe_localizations_en.dart';
import 'bhe_localizations_ja.dart';
import 'bhe_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of BheLocalizations
/// returned by `BheLocalizations.of(context)`.
///
/// Applications need to include `BheLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/bhe_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: BheLocalizations.localizationsDelegates,
///   supportedLocales: BheLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the BheLocalizations.supportedLocales
/// property.
abstract class BheLocalizations {
  BheLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static BheLocalizations of(BuildContext context) {
    return Localizations.of<BheLocalizations>(context, BheLocalizations)!;
  }

  static const LocalizationsDelegate<BheLocalizations> delegate =
      _BheLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ja'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  ];

  /// No description provided for @reviewMomentPreview.
  ///
  /// In zh, this message translates to:
  /// **'先看进筐前后'**
  String get reviewMomentPreview;

  /// No description provided for @reviewFullClip.
  ///
  /// In zh, this message translates to:
  /// **'看完整出手'**
  String get reviewFullClip;

  /// No description provided for @reviewInvalidClipRange.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效时间：范围须在视频内，且时长至少为 1 秒。'**
  String get reviewInvalidClipRange;

  /// No description provided for @reviewRangeOpenFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法暂停预览并打开范围编辑：{error}'**
  String reviewRangeOpenFailed(String error);

  /// No description provided for @appName.
  ///
  /// In zh, this message translates to:
  /// **'BHE'**
  String get appName;

  /// No description provided for @navProject.
  ///
  /// In zh, this message translates to:
  /// **'项目'**
  String get navProject;

  /// No description provided for @navImport.
  ///
  /// In zh, this message translates to:
  /// **'导入'**
  String get navImport;

  /// No description provided for @navReview.
  ///
  /// In zh, this message translates to:
  /// **'审核'**
  String get navReview;

  /// No description provided for @prepareOptionsTitle.
  ///
  /// In zh, this message translates to:
  /// **'分析后顺便准备'**
  String get prepareOptionsTitle;

  /// No description provided for @preparePortrait.
  ///
  /// In zh, this message translates to:
  /// **'竖屏跟球'**
  String get preparePortrait;

  /// No description provided for @prepareShooter.
  ///
  /// In zh, this message translates to:
  /// **'投篮人分组'**
  String get prepareShooter;

  /// No description provided for @preparePortraitDescription.
  ///
  /// In zh, this message translates to:
  /// **'分析完顺便生成 9:16 竖屏预览，会增加分析时间'**
  String get preparePortraitDescription;

  /// No description provided for @prepareShooterDescription.
  ///
  /// In zh, this message translates to:
  /// **'自动把进球和疑似片段（跳过可能没进）按投篮人分组，会增加分析时间'**
  String get prepareShooterDescription;

  /// No description provided for @prepareExportLocked.
  ///
  /// In zh, this message translates to:
  /// **'等分析与后台处理完即可导出'**
  String get prepareExportLocked;

  /// No description provided for @prepareBackground.
  ///
  /// In zh, this message translates to:
  /// **'后台处理中'**
  String get prepareBackground;

  /// No description provided for @prepareDetails.
  ///
  /// In zh, this message translates to:
  /// **'准备明细'**
  String get prepareDetails;

  /// No description provided for @prepareKeepReviewing.
  ///
  /// In zh, this message translates to:
  /// **'仍可审核'**
  String get prepareKeepReviewing;

  /// No description provided for @prepareAnalysisProgress.
  ///
  /// In zh, this message translates to:
  /// **'视频分析 · 已完成 {done} / {total} 段'**
  String prepareAnalysisProgress(int done, int total);

  /// No description provided for @prepareClipProgress.
  ///
  /// In zh, this message translates to:
  /// **'已处理 {done} / {total} 段'**
  String prepareClipProgress(int done, int total);

  /// No description provided for @prepareEstimate.
  ///
  /// In zh, this message translates to:
  /// **'剩余约 {seconds} 秒'**
  String prepareEstimate(int seconds);

  /// No description provided for @prepareEstimateSecondsShort.
  ///
  /// In zh, this message translates to:
  /// **'剩余约 {seconds} 秒'**
  String prepareEstimateSecondsShort(int seconds);

  /// No description provided for @prepareEstimateMinutes.
  ///
  /// In zh, this message translates to:
  /// **'剩余约 {minutes} 分钟'**
  String prepareEstimateMinutes(int minutes);

  /// No description provided for @prepareEstimateHours.
  ///
  /// In zh, this message translates to:
  /// **'剩余约 {hours} 小时{minutes, plural, =0{} other{ {minutes} 分钟}}'**
  String prepareEstimateHours(int hours, int minutes);

  /// No description provided for @prepareQueued.
  ///
  /// In zh, this message translates to:
  /// **'排队中'**
  String get prepareQueued;

  /// No description provided for @prepareWorking.
  ///
  /// In zh, this message translates to:
  /// **'正在处理'**
  String get prepareWorking;

  /// No description provided for @prepareCompleted.
  ///
  /// In zh, this message translates to:
  /// **'已完成'**
  String get prepareCompleted;

  /// No description provided for @prepareSkipped.
  ///
  /// In zh, this message translates to:
  /// **'无需处理'**
  String get prepareSkipped;

  /// No description provided for @prepareFailed.
  ///
  /// In zh, this message translates to:
  /// **'失败'**
  String get prepareFailed;

  /// No description provided for @prepareCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消'**
  String get prepareCancelled;

  /// No description provided for @preparePaused.
  ///
  /// In zh, this message translates to:
  /// **'后台处理已暂停'**
  String get preparePaused;

  /// No description provided for @preparePausing.
  ///
  /// In zh, this message translates to:
  /// **'当前视频分析结束后暂停'**
  String get preparePausing;

  /// No description provided for @prepareCancelling.
  ///
  /// In zh, this message translates to:
  /// **'正在停止准备'**
  String get prepareCancelling;

  /// No description provided for @prepareCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消后台处理'**
  String get prepareCancel;

  /// No description provided for @prepareExitDescription.
  ///
  /// In zh, this message translates to:
  /// **'退出会暂停后台处理，重新打开项目后可以继续。'**
  String get prepareExitDescription;

  /// No description provided for @prepareExit.
  ///
  /// In zh, this message translates to:
  /// **'退出并保留进度'**
  String get prepareExit;

  /// No description provided for @preparePause.
  ///
  /// In zh, this message translates to:
  /// **'分析完本段后暂停'**
  String get preparePause;

  /// No description provided for @prepareContinue.
  ///
  /// In zh, this message translates to:
  /// **'继续处理'**
  String get prepareContinue;

  /// No description provided for @prepareRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试此项'**
  String get prepareRetry;

  /// No description provided for @prepareFailureTitle.
  ///
  /// In zh, this message translates to:
  /// **'部分后台处理失败'**
  String get prepareFailureTitle;

  /// No description provided for @prepareSourceFailed.
  ///
  /// In zh, this message translates to:
  /// **'原视频无法读取或已变化。'**
  String get prepareSourceFailed;

  /// No description provided for @prepareDiskFailed.
  ///
  /// In zh, this message translates to:
  /// **'项目磁盘空间不足。'**
  String get prepareDiskFailed;

  /// No description provided for @prepareRoiFailed.
  ///
  /// In zh, this message translates to:
  /// **'请确认篮筐区域。'**
  String get prepareRoiFailed;

  /// No description provided for @prepareRenderFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法生成竖屏预览。'**
  String get prepareRenderFailed;

  /// No description provided for @prepareGroupingFailed.
  ///
  /// In zh, this message translates to:
  /// **'投篮人分组失败'**
  String get prepareGroupingFailed;

  /// No description provided for @prepareAnalysisFailed.
  ///
  /// In zh, this message translates to:
  /// **'当前视频分析失败，请检查项目后重试。'**
  String get prepareAnalysisFailed;

  /// No description provided for @navExport.
  ///
  /// In zh, this message translates to:
  /// **'导出'**
  String get navExport;

  /// No description provided for @newProject.
  ///
  /// In zh, this message translates to:
  /// **'新建项目'**
  String get newProject;

  /// No description provided for @openPackage.
  ///
  /// In zh, this message translates to:
  /// **'打开项目包'**
  String get openPackage;

  /// No description provided for @deleteProject.
  ///
  /// In zh, this message translates to:
  /// **'删除项目'**
  String get deleteProject;

  /// No description provided for @renameProject.
  ///
  /// In zh, this message translates to:
  /// **'重命名项目'**
  String get renameProject;

  /// No description provided for @projectName.
  ///
  /// In zh, this message translates to:
  /// **'项目名称'**
  String get projectName;

  /// No description provided for @projectNameHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：10 月 24 日 训练赛'**
  String get projectNameHint;

  /// No description provided for @projectNameEmpty.
  ///
  /// In zh, this message translates to:
  /// **'项目名称不能为空'**
  String get projectNameEmpty;

  /// No description provided for @projectNameTooLong.
  ///
  /// In zh, this message translates to:
  /// **'项目名称最多 {max} 个字符'**
  String projectNameTooLong(int max);

  /// No description provided for @projectNameSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'项目名称保存失败，请重试'**
  String get projectNameSaveFailed;

  /// No description provided for @projectNameScopeHint.
  ///
  /// In zh, this message translates to:
  /// **'只修改显示名称，项目文件夹和已导出的视频不受影响。'**
  String get projectNameScopeHint;

  /// No description provided for @save.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get cancel;

  /// No description provided for @close.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get close;

  /// No description provided for @workDirectory.
  ///
  /// In zh, this message translates to:
  /// **'文件存放位置'**
  String get workDirectory;

  /// No description provided for @workDirectoryChoose.
  ///
  /// In zh, this message translates to:
  /// **'选择文件夹'**
  String get workDirectoryChoose;

  /// No description provided for @workDirectoryAutomatic.
  ///
  /// In zh, this message translates to:
  /// **'恢复自动'**
  String get workDirectoryAutomatic;

  /// No description provided for @workDirectoryCurrent.
  ///
  /// In zh, this message translates to:
  /// **'当前生效位置'**
  String get workDirectoryCurrent;

  /// No description provided for @workDirectorySelected.
  ///
  /// In zh, this message translates to:
  /// **'已选择的文件夹'**
  String get workDirectorySelected;

  /// No description provided for @workDirectoryProjects.
  ///
  /// In zh, this message translates to:
  /// **'项目与分析数据'**
  String get workDirectoryProjects;

  /// No description provided for @workDirectoryTemp.
  ///
  /// In zh, this message translates to:
  /// **'导出临时文件夹'**
  String get workDirectoryTemp;

  /// No description provided for @workDirectoryTiming.
  ///
  /// In zh, this message translates to:
  /// **'新项目和后续导出会使用这里的目录；已有项目位置不变，导出成片仍按导出时选择的位置保存。'**
  String get workDirectoryTiming;

  /// No description provided for @workDirectoryLocked.
  ///
  /// In zh, this message translates to:
  /// **'当前目录由系统配置锁定，无法在此修改'**
  String get workDirectoryLocked;

  /// No description provided for @workDirectoryUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'工作目录无法访问或写入，请在偏好设置中重新选择文件夹。'**
  String get workDirectoryUnavailable;

  /// No description provided for @workDirectoryInsideProject.
  ///
  /// In zh, this message translates to:
  /// **'工作目录位于已有项目内，请重新选择项目之外的文件夹。'**
  String get workDirectoryInsideProject;

  /// No description provided for @workDirectorySaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法保存工作目录设置，请重新选择文件夹。'**
  String get workDirectorySaveFailed;

  /// No description provided for @deleteProjectNested.
  ///
  /// In zh, this message translates to:
  /// **'该项目文件夹内还有其他项目，已取消删除以保护其中的数据。'**
  String get deleteProjectNested;

  /// No description provided for @workDirectoryPickerFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法打开文件夹选择窗口，请重试。'**
  String get workDirectoryPickerFailed;

  /// No description provided for @openFolder.
  ///
  /// In zh, this message translates to:
  /// **'打开文件夹'**
  String get openFolder;

  /// No description provided for @projectInfo.
  ///
  /// In zh, this message translates to:
  /// **'项目信息'**
  String get projectInfo;

  /// No description provided for @projectCreatedAt.
  ///
  /// In zh, this message translates to:
  /// **'创建时间'**
  String get projectCreatedAt;

  /// No description provided for @projectVideoCount.
  ///
  /// In zh, this message translates to:
  /// **'视频段数'**
  String get projectVideoCount;

  /// No description provided for @projectSegmentsUnit.
  ///
  /// In zh, this message translates to:
  /// **'段'**
  String get projectSegmentsUnit;

  /// No description provided for @projectGoalsConfirmed.
  ///
  /// In zh, this message translates to:
  /// **'已确认进球'**
  String get projectGoalsConfirmed;

  /// No description provided for @projectStorageLocation.
  ///
  /// In zh, this message translates to:
  /// **'存储位置'**
  String get projectStorageLocation;

  /// No description provided for @more.
  ///
  /// In zh, this message translates to:
  /// **'更多'**
  String get more;

  /// No description provided for @feedback.
  ///
  /// In zh, this message translates to:
  /// **'反馈'**
  String get feedback;

  /// No description provided for @about.
  ///
  /// In zh, this message translates to:
  /// **'关于 BHE'**
  String get about;

  /// No description provided for @backToProject.
  ///
  /// In zh, this message translates to:
  /// **'返回项目'**
  String get backToProject;

  /// No description provided for @localProcessing.
  ///
  /// In zh, this message translates to:
  /// **'本地处理'**
  String get localProcessing;

  /// No description provided for @languageChinese.
  ///
  /// In zh, this message translates to:
  /// **'简体中文'**
  String get languageChinese;

  /// No description provided for @languageEnglish.
  ///
  /// In zh, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @taskInProgress.
  ///
  /// In zh, this message translates to:
  /// **'任务仍在进行'**
  String get taskInProgress;

  /// No description provided for @confirmExit.
  ///
  /// In zh, this message translates to:
  /// **'退出 BHE？'**
  String get confirmExit;

  /// No description provided for @cancelTaskAndExit.
  ///
  /// In zh, this message translates to:
  /// **'取消任务并退出'**
  String get cancelTaskAndExit;

  /// No description provided for @exitApp.
  ///
  /// In zh, this message translates to:
  /// **'退出软件'**
  String get exitApp;

  /// No description provided for @returnAction.
  ///
  /// In zh, this message translates to:
  /// **'返回'**
  String get returnAction;

  /// No description provided for @confirmCloseProject.
  ///
  /// In zh, this message translates to:
  /// **'关闭当前项目？'**
  String get confirmCloseProject;

  /// No description provided for @closeProjectBusyDescription.
  ///
  /// In zh, this message translates to:
  /// **'关闭前会先取消当前任务，项目和原视频都不会删。'**
  String get closeProjectBusyDescription;

  /// No description provided for @closeProjectDescription.
  ///
  /// In zh, this message translates to:
  /// **'项目和原视频都会保留，下次可从列表重新打开。'**
  String get closeProjectDescription;

  /// No description provided for @cancelTaskAndClose.
  ///
  /// In zh, this message translates to:
  /// **'取消任务并关闭'**
  String get cancelTaskAndClose;

  /// No description provided for @closeProject.
  ///
  /// In zh, this message translates to:
  /// **'关闭项目'**
  String get closeProject;

  /// No description provided for @engineReady.
  ///
  /// In zh, this message translates to:
  /// **'分析就绪'**
  String get engineReady;

  /// No description provided for @engineNotStarted.
  ///
  /// In zh, this message translates to:
  /// **'分析未启动'**
  String get engineNotStarted;

  /// No description provided for @waitingEngine.
  ///
  /// In zh, this message translates to:
  /// **'正在启动'**
  String get waitingEngine;

  /// No description provided for @engineError.
  ///
  /// In zh, this message translates to:
  /// **'分析异常'**
  String get engineError;

  /// No description provided for @collapseSidebar.
  ///
  /// In zh, this message translates to:
  /// **'收起侧边栏'**
  String get collapseSidebar;

  /// No description provided for @expandSidebar.
  ///
  /// In zh, this message translates to:
  /// **'展开侧边栏'**
  String get expandSidebar;

  /// No description provided for @exitBusyDescription.
  ///
  /// In zh, this message translates to:
  /// **'当前任务还在进行，退出前需要先取消任务。'**
  String get exitBusyDescription;

  /// No description provided for @exitDescription.
  ///
  /// In zh, this message translates to:
  /// **'确认退出 BHE？已保存的项目不会丢失。'**
  String get exitDescription;

  /// No description provided for @pressBackAgainToExit.
  ///
  /// In zh, this message translates to:
  /// **'再按一次返回键退出 BHE'**
  String get pressBackAgainToExit;

  /// No description provided for @homeHeadline.
  ///
  /// In zh, this message translates to:
  /// **'把整场比赛，变成你的高光。'**
  String get homeHeadline;

  /// No description provided for @homeSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'导入固定机位录像，自动找出进球，挑完直接导出集锦。全程本机处理，不上传、不改原视频。'**
  String get homeSubtitle;

  /// No description provided for @openProject.
  ///
  /// In zh, this message translates to:
  /// **'打开项目'**
  String get openProject;

  /// No description provided for @startFromVideoDescription.
  ///
  /// In zh, this message translates to:
  /// **'选择固定机位录像（同场多段可一起选），自动找篮筐并切出进球片段供审核导出。'**
  String get startFromVideoDescription;

  /// No description provided for @videoDuration.
  ///
  /// In zh, this message translates to:
  /// **'视频时长'**
  String get videoDuration;

  /// No description provided for @recentProjects.
  ///
  /// In zh, this message translates to:
  /// **'最近项目'**
  String get recentProjects;

  /// No description provided for @refreshRecentProjects.
  ///
  /// In zh, this message translates to:
  /// **'刷新最近项目'**
  String get refreshRecentProjects;

  /// No description provided for @deleteProjectQuestion.
  ///
  /// In zh, this message translates to:
  /// **'删除项目？'**
  String get deleteProjectQuestion;

  /// No description provided for @deleteProjectDescription.
  ///
  /// In zh, this message translates to:
  /// **'将删除「{name}」的分析记录和导出文件，原视频不会被删除。'**
  String deleteProjectDescription(Object name);

  /// No description provided for @deleteProjectRedirected.
  ///
  /// In zh, this message translates to:
  /// **'项目位置经过快捷方式，无法直接删除。请到原文件夹打开后再删。'**
  String get deleteProjectRedirected;

  /// No description provided for @noProjects.
  ///
  /// In zh, this message translates to:
  /// **'还没有项目'**
  String get noProjects;

  /// No description provided for @recentProjectsLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载最近项目失败'**
  String get recentProjectsLoadFailed;

  /// No description provided for @noProjectsDescription.
  ///
  /// In zh, this message translates to:
  /// **'新建一个项目后，分析记录和导出历史会显示在这里。'**
  String get noProjectsDescription;

  /// No description provided for @exportHighlights.
  ///
  /// In zh, this message translates to:
  /// **'导出集锦'**
  String get exportHighlights;

  /// No description provided for @outputCodec.
  ///
  /// In zh, this message translates to:
  /// **'视频格式'**
  String get outputCodec;

  /// No description provided for @processingMethod.
  ///
  /// In zh, this message translates to:
  /// **'导出方式'**
  String get processingMethod;

  /// No description provided for @unassigned.
  ///
  /// In zh, this message translates to:
  /// **'未标记'**
  String get unassigned;

  /// No description provided for @reviewFilterPlayerTags.
  ///
  /// In zh, this message translates to:
  /// **'筛选标签'**
  String get reviewFilterPlayerTags;

  /// No description provided for @reviewAllTags.
  ///
  /// In zh, this message translates to:
  /// **'全部标签'**
  String get reviewAllTags;

  /// No description provided for @reviewTagged.
  ///
  /// In zh, this message translates to:
  /// **'已标记'**
  String get reviewTagged;

  /// No description provided for @reviewUntagged.
  ///
  /// In zh, this message translates to:
  /// **'未标记'**
  String get reviewUntagged;

  /// No description provided for @reviewBatchRangeScope.
  ///
  /// In zh, this message translates to:
  /// **'将作用于当前列表的 {count} 个片段'**
  String reviewBatchRangeScope(int count);

  /// No description provided for @reviewFilterCount.
  ///
  /// In zh, this message translates to:
  /// **'显示 {count} / {total}'**
  String reviewFilterCount(int count, int total);

  /// No description provided for @currentFilter.
  ///
  /// In zh, this message translates to:
  /// **'当前筛选'**
  String get currentFilter;

  /// No description provided for @cancelExport.
  ///
  /// In zh, this message translates to:
  /// **'取消导出'**
  String get cancelExport;

  /// No description provided for @analysisStillRunning.
  ///
  /// In zh, this message translates to:
  /// **'视频还在分析中，完成后就能导出。'**
  String get analysisStillRunning;

  /// No description provided for @fastAnalysisRisk.
  ///
  /// In zh, this message translates to:
  /// **'当前结果来自快速分析，可能漏检；如需更完整结果，建议先用标准模式重新分析。'**
  String get fastAnalysisRisk;

  /// No description provided for @dismissHint.
  ///
  /// In zh, this message translates to:
  /// **'关闭提示'**
  String get dismissHint;

  /// No description provided for @exportInterrupted.
  ///
  /// In zh, this message translates to:
  /// **'上次导出已中断，可以从原设置重新导出。'**
  String get exportInterrupted;

  /// No description provided for @projectWorkspace.
  ///
  /// In zh, this message translates to:
  /// **'项目工作台'**
  String get projectWorkspace;

  /// No description provided for @startVideoProject.
  ///
  /// In zh, this message translates to:
  /// **'开始一个视频项目'**
  String get startVideoProject;

  /// No description provided for @selectVideo.
  ///
  /// In zh, this message translates to:
  /// **'选择视频'**
  String get selectVideo;

  /// No description provided for @configureAnalysisDescription.
  ///
  /// In zh, this message translates to:
  /// **'配置好分析区域后即可开始识别。'**
  String get configureAnalysisDescription;

  /// No description provided for @prepareVideo.
  ///
  /// In zh, this message translates to:
  /// **'正在准备视频'**
  String get prepareVideo;

  /// No description provided for @selectMatchVideo.
  ///
  /// In zh, this message translates to:
  /// **'选择一段比赛视频'**
  String get selectMatchVideo;

  /// No description provided for @mobileCandidateDescription.
  ///
  /// In zh, this message translates to:
  /// **'BHE 会在本机找出进球片段，之后由你快速审核。'**
  String get mobileCandidateDescription;

  /// No description provided for @analysisConfig.
  ///
  /// In zh, this message translates to:
  /// **'分析配置'**
  String get analysisConfig;

  /// No description provided for @autoSave.
  ///
  /// In zh, this message translates to:
  /// **'自动保存'**
  String get autoSave;

  /// No description provided for @analysisQuality.
  ///
  /// In zh, this message translates to:
  /// **'分析质量'**
  String get analysisQuality;

  /// No description provided for @clipDuration.
  ///
  /// In zh, this message translates to:
  /// **'片段时长'**
  String get clipDuration;

  /// No description provided for @roiZones.
  ///
  /// In zh, this message translates to:
  /// **'篮筐区域'**
  String get roiZones;

  /// No description provided for @notSet.
  ///
  /// In zh, this message translates to:
  /// **'尚未设置'**
  String get notSet;

  /// No description provided for @roiConfigured.
  ///
  /// In zh, this message translates to:
  /// **'已设置'**
  String get roiConfigured;

  /// No description provided for @analysisRange.
  ///
  /// In zh, this message translates to:
  /// **'分析范围'**
  String get analysisRange;

  /// No description provided for @noCandidatesAdvice.
  ///
  /// In zh, this message translates to:
  /// **'没有找到片段。建议检查篮筐区域或分析范围后重新分析。'**
  String get noCandidatesAdvice;

  /// No description provided for @analysisInterrupted.
  ///
  /// In zh, this message translates to:
  /// **'上次分析未完成，可以重新开始。'**
  String get analysisInterrupted;

  /// No description provided for @startAnalysis.
  ///
  /// In zh, this message translates to:
  /// **'开始分析'**
  String get startAnalysis;

  /// No description provided for @redoAnalysis.
  ///
  /// In zh, this message translates to:
  /// **'重新分析'**
  String get redoAnalysis;

  /// No description provided for @reviewCount.
  ///
  /// In zh, this message translates to:
  /// **'审核 {count}'**
  String reviewCount(Object count);

  /// No description provided for @lastAnalysisDuration.
  ///
  /// In zh, this message translates to:
  /// **'上次分析耗时 {duration}'**
  String lastAnalysisDuration(Object duration);

  /// No description provided for @startAnalysisTitle.
  ///
  /// In zh, this message translates to:
  /// **'开始分析'**
  String get startAnalysisTitle;

  /// No description provided for @foregroundAnalysisWarning.
  ///
  /// In zh, this message translates to:
  /// **'分析期间请保持 BHE 在前台并保持屏幕亮起。锁屏或切到后台可能导致分析变慢或暂停。'**
  String get foregroundAnalysisWarning;

  /// No description provided for @start.
  ///
  /// In zh, this message translates to:
  /// **'开始'**
  String get start;

  /// No description provided for @processingValue.
  ///
  /// In zh, this message translates to:
  /// **'自动硬件加速'**
  String get processingValue;

  /// No description provided for @standardQuality.
  ///
  /// In zh, this message translates to:
  /// **'标准（推荐）'**
  String get standardQuality;

  /// No description provided for @highQuality.
  ///
  /// In zh, this message translates to:
  /// **'高质量'**
  String get highQuality;

  /// No description provided for @analysisInProgress.
  ///
  /// In zh, this message translates to:
  /// **'正在分析视频'**
  String get analysisInProgress;

  /// No description provided for @checkingVideo.
  ///
  /// In zh, this message translates to:
  /// **'检查视频'**
  String get checkingVideo;

  /// No description provided for @showTrajectory.
  ///
  /// In zh, this message translates to:
  /// **'显示轨迹'**
  String get showTrajectory;

  /// No description provided for @hideTrajectory.
  ///
  /// In zh, this message translates to:
  /// **'隐藏轨迹'**
  String get hideTrajectory;

  /// No description provided for @shortcuts.
  ///
  /// In zh, this message translates to:
  /// **'操作提示'**
  String get shortcuts;

  /// No description provided for @moreReviewActions.
  ///
  /// In zh, this message translates to:
  /// **'更多审核操作'**
  String get moreReviewActions;

  /// No description provided for @editClipRange.
  ///
  /// In zh, this message translates to:
  /// **'调整片段范围'**
  String get editClipRange;

  /// No description provided for @viewEvidence.
  ///
  /// In zh, this message translates to:
  /// **'查看判断依据'**
  String get viewEvidence;

  /// No description provided for @exportIncluded.
  ///
  /// In zh, this message translates to:
  /// **'导出选中片段'**
  String get exportIncluded;

  /// No description provided for @replay.
  ///
  /// In zh, this message translates to:
  /// **'重播'**
  String get replay;

  /// No description provided for @openAutoReplay.
  ///
  /// In zh, this message translates to:
  /// **'打开自动重播'**
  String get openAutoReplay;

  /// No description provided for @closeAutoReplay.
  ///
  /// In zh, this message translates to:
  /// **'关闭自动重播'**
  String get closeAutoReplay;

  /// No description provided for @playbackSpeed.
  ///
  /// In zh, this message translates to:
  /// **'播放速度'**
  String get playbackSpeed;

  /// No description provided for @reviewMode.
  ///
  /// In zh, this message translates to:
  /// **'审核'**
  String get reviewMode;

  /// No description provided for @originalVideo.
  ///
  /// In zh, this message translates to:
  /// **'原视频'**
  String get originalVideo;

  /// No description provided for @currentTime.
  ///
  /// In zh, this message translates to:
  /// **'当前 {time}'**
  String currentTime(Object time);

  /// No description provided for @clipTime.
  ///
  /// In zh, this message translates to:
  /// **'片段 {start} — {end}'**
  String clipTime(Object end, Object start);

  /// No description provided for @fullVideoTime.
  ///
  /// In zh, this message translates to:
  /// **'全片 {duration}'**
  String fullVideoTime(Object duration);

  /// No description provided for @include.
  ///
  /// In zh, this message translates to:
  /// **'选中'**
  String get include;

  /// No description provided for @exclude.
  ///
  /// In zh, this message translates to:
  /// **'不选'**
  String get exclude;

  /// No description provided for @candidateCount.
  ///
  /// In zh, this message translates to:
  /// **'片段 {count}'**
  String candidateCount(Object count);

  /// No description provided for @reviewComplete.
  ///
  /// In zh, this message translates to:
  /// **'审核完成'**
  String get reviewComplete;

  /// No description provided for @reviewCompleteDescription.
  ///
  /// In zh, this message translates to:
  /// **'已看完 {count} 个片段，可以去导出了。'**
  String reviewCompleteDescription(Object count);

  /// No description provided for @laterExport.
  ///
  /// In zh, this message translates to:
  /// **'稍后导出'**
  String get laterExport;

  /// No description provided for @goExport.
  ///
  /// In zh, this message translates to:
  /// **'去导出'**
  String get goExport;

  /// No description provided for @productDescription.
  ///
  /// In zh, this message translates to:
  /// **'从固定机位录像中自动找进球，快速挑完导出个人或全场集锦。'**
  String get productDescription;

  /// No description provided for @feedbackEmail.
  ///
  /// In zh, this message translates to:
  /// **'反馈邮箱'**
  String get feedbackEmail;

  /// No description provided for @githubComingSoon.
  ///
  /// In zh, this message translates to:
  /// **'即将开放'**
  String get githubComingSoon;

  /// No description provided for @sendFeedback.
  ///
  /// In zh, this message translates to:
  /// **'发送反馈'**
  String get sendFeedback;

  /// No description provided for @projectStats.
  ///
  /// In zh, this message translates to:
  /// **'{included} 进球 · 共 {candidates} 段 · {duration}'**
  String projectStats(Object candidates, Object duration, Object included);

  /// No description provided for @analysisLocalSaved.
  ///
  /// In zh, this message translates to:
  /// **'分析在本机运行，完成后会自动保存结果。'**
  String get analysisLocalSaved;

  /// No description provided for @elapsed.
  ///
  /// In zh, this message translates to:
  /// **'已用 {duration}'**
  String elapsed(Object duration);

  /// No description provided for @remaining.
  ///
  /// In zh, this message translates to:
  /// **'还需 {duration}'**
  String remaining(Object duration);

  /// No description provided for @prepareLocalAnalysis.
  ///
  /// In zh, this message translates to:
  /// **'准备分析'**
  String get prepareLocalAnalysis;

  /// No description provided for @processedFrames.
  ///
  /// In zh, this message translates to:
  /// **'{processed} / {total} 帧'**
  String processedFrames(Object processed, Object total);

  /// No description provided for @output.
  ///
  /// In zh, this message translates to:
  /// **'输出'**
  String get output;

  /// No description provided for @optional.
  ///
  /// In zh, this message translates to:
  /// **'可选'**
  String get optional;

  /// No description provided for @outputMode.
  ///
  /// In zh, this message translates to:
  /// **'输出方式'**
  String get outputMode;

  /// No description provided for @configureProject.
  ///
  /// In zh, this message translates to:
  /// **'配置分析项目'**
  String get configureProject;

  /// No description provided for @confirmProjectSteps.
  ///
  /// In zh, this message translates to:
  /// **'按步骤确认视频、分析范围和篮筐区域，最后再开始分析。'**
  String get confirmProjectSteps;

  /// No description provided for @chooseVideoLastStep.
  ///
  /// In zh, this message translates to:
  /// **'先选一段固定机位比赛录像，配好范围和篮筐就能开始分析。'**
  String get chooseVideoLastStep;

  /// No description provided for @relinkVideo.
  ///
  /// In zh, this message translates to:
  /// **'重新定位视频'**
  String get relinkVideo;

  /// No description provided for @replaceVideo.
  ///
  /// In zh, this message translates to:
  /// **'更换视频'**
  String get replaceVideo;

  /// No description provided for @nextStep.
  ///
  /// In zh, this message translates to:
  /// **'下一步'**
  String get nextStep;

  /// No description provided for @confirmAndStartAnalysis.
  ///
  /// In zh, this message translates to:
  /// **'确认配置并开始分析'**
  String get confirmAndStartAnalysis;

  /// No description provided for @detectRegionStep.
  ///
  /// In zh, this message translates to:
  /// **'篮筐区域'**
  String get detectRegionStep;

  /// No description provided for @confirm.
  ///
  /// In zh, this message translates to:
  /// **'确认'**
  String get confirm;

  /// No description provided for @rangeEditorHint.
  ///
  /// In zh, this message translates to:
  /// **'播放片段会在范围内循环；拖动两端、拖到边缘可继续延长，或用 I / O 把当前位置设为开始 / 结束。原视频不会被修改。'**
  String get rangeEditorHint;

  /// No description provided for @rangeManualHint.
  ///
  /// In zh, this message translates to:
  /// **'已定位到当前画面，用 I / O 定好起止时间后添加。'**
  String get rangeManualHint;

  /// No description provided for @rangePlayClip.
  ///
  /// In zh, this message translates to:
  /// **'播放片段（Space）'**
  String get rangePlayClip;

  /// No description provided for @rangePause.
  ///
  /// In zh, this message translates to:
  /// **'暂停（Space）'**
  String get rangePause;

  /// No description provided for @rangePreviewEnding.
  ///
  /// In zh, this message translates to:
  /// **'预览结尾'**
  String get rangePreviewEnding;

  /// No description provided for @rangeStatusInside.
  ///
  /// In zh, this message translates to:
  /// **'范围内'**
  String get rangeStatusInside;

  /// No description provided for @rangeStatusBefore.
  ///
  /// In zh, this message translates to:
  /// **'范围前'**
  String get rangeStatusBefore;

  /// No description provided for @rangeStatusAfter.
  ///
  /// In zh, this message translates to:
  /// **'范围后'**
  String get rangeStatusAfter;

  /// No description provided for @rangePosition.
  ///
  /// In zh, this message translates to:
  /// **'当前位置 {time}'**
  String rangePosition(String time);

  /// No description provided for @rangeSummary.
  ///
  /// In zh, this message translates to:
  /// **'片段 {start} – {end} · {duration}'**
  String rangeSummary(String start, String end, String duration);

  /// No description provided for @rangeSetStart.
  ///
  /// In zh, this message translates to:
  /// **'设为开始（I）'**
  String get rangeSetStart;

  /// No description provided for @rangeSetEnd.
  ///
  /// In zh, this message translates to:
  /// **'设为结束（O）'**
  String get rangeSetEnd;

  /// No description provided for @rangeExtendStart.
  ///
  /// In zh, this message translates to:
  /// **'开头 −2 秒'**
  String get rangeExtendStart;

  /// No description provided for @rangeExtendEnd.
  ///
  /// In zh, this message translates to:
  /// **'结尾 +2 秒'**
  String get rangeExtendEnd;

  /// No description provided for @rangeExtendBoth.
  ///
  /// In zh, this message translates to:
  /// **'前后各 +2 秒'**
  String get rangeExtendBoth;

  /// No description provided for @rangeLegendEvent.
  ///
  /// In zh, this message translates to:
  /// **'进球时刻'**
  String get rangeLegendEvent;

  /// No description provided for @rangeLegendOriginal.
  ///
  /// In zh, this message translates to:
  /// **'原范围'**
  String get rangeLegendOriginal;

  /// No description provided for @rangeTimelineLabel.
  ///
  /// In zh, this message translates to:
  /// **'片段时间轴'**
  String get rangeTimelineLabel;

  /// No description provided for @reviewClearFilters.
  ///
  /// In zh, this message translates to:
  /// **'清除筛选'**
  String get reviewClearFilters;

  /// No description provided for @reviewMoreActions.
  ///
  /// In zh, this message translates to:
  /// **'更多操作'**
  String get reviewMoreActions;

  /// No description provided for @reviewAddMissed.
  ///
  /// In zh, this message translates to:
  /// **'补漏片段'**
  String get reviewAddMissed;

  /// No description provided for @reviewNeverNearRim.
  ///
  /// In zh, this message translates to:
  /// **'系统判非投篮：球没到篮筐'**
  String get reviewNeverNearRim;

  /// No description provided for @reviewUndoLast.
  ///
  /// In zh, this message translates to:
  /// **'撤销上一步'**
  String get reviewUndoLast;

  /// No description provided for @reviewAdjustRange.
  ///
  /// In zh, this message translates to:
  /// **'调整范围'**
  String get reviewAdjustRange;

  /// No description provided for @reviewNote.
  ///
  /// In zh, this message translates to:
  /// **'备注'**
  String get reviewNote;

  /// No description provided for @reviewScores.
  ///
  /// In zh, this message translates to:
  /// **'评分'**
  String get reviewScores;

  /// No description provided for @reviewSignals.
  ///
  /// In zh, this message translates to:
  /// **'信号'**
  String get reviewSignals;

  /// No description provided for @reviewCurrentClip.
  ///
  /// In zh, this message translates to:
  /// **'当前片段'**
  String get reviewCurrentClip;

  /// No description provided for @reviewAnalysisDetails.
  ///
  /// In zh, this message translates to:
  /// **'分析详情'**
  String get reviewAnalysisDetails;

  /// No description provided for @exportOutputMode.
  ///
  /// In zh, this message translates to:
  /// **'输出方式'**
  String get exportOutputMode;

  /// No description provided for @exportMergeTitle.
  ///
  /// In zh, this message translates to:
  /// **'合并成一个视频'**
  String get exportMergeTitle;

  /// No description provided for @exportMergeDescription.
  ///
  /// In zh, this message translates to:
  /// **'按时间顺序拼接为一个 MP4，适合直接分享。'**
  String get exportMergeDescription;

  /// No description provided for @exportSeparateTitle.
  ///
  /// In zh, this message translates to:
  /// **'每个片段单独导出'**
  String get exportSeparateTitle;

  /// No description provided for @exportSeparateDescription.
  ///
  /// In zh, this message translates to:
  /// **'每段一个文件，放进同一个文件夹，适合二次剪辑。'**
  String get exportSeparateDescription;

  /// No description provided for @exportStartButton.
  ///
  /// In zh, this message translates to:
  /// **'导出 {count} 个片段'**
  String exportStartButton(int count);

  /// No description provided for @exportRecent.
  ///
  /// In zh, this message translates to:
  /// **'最近导出'**
  String get exportRecent;

  /// No description provided for @exportRunningTitle.
  ///
  /// In zh, this message translates to:
  /// **'正在导出'**
  String get exportRunningTitle;

  /// No description provided for @homeContinueTitle.
  ///
  /// In zh, this message translates to:
  /// **'继续上次'**
  String get homeContinueTitle;

  /// No description provided for @homeContinueReview.
  ///
  /// In zh, this message translates to:
  /// **'继续审核'**
  String get homeContinueReview;

  /// No description provided for @homeContinueSetup.
  ///
  /// In zh, this message translates to:
  /// **'继续配置'**
  String get homeContinueSetup;

  /// No description provided for @homeNoCurrentProject.
  ///
  /// In zh, this message translates to:
  /// **'还没有打开的项目'**
  String get homeNoCurrentProject;

  /// No description provided for @homeNoCurrentProjectDescription.
  ///
  /// In zh, this message translates to:
  /// **'新建项目，或从下方最近项目中打开一个继续。'**
  String get homeNoCurrentProjectDescription;

  /// No description provided for @homeSupportedFormats.
  ///
  /// In zh, this message translates to:
  /// **'MP4 · MOV · M4V · AVI · MKV · 不改原视频'**
  String get homeSupportedFormats;

  /// No description provided for @homeCandidates.
  ///
  /// In zh, this message translates to:
  /// **'片段'**
  String get homeCandidates;

  /// No description provided for @homeKept.
  ///
  /// In zh, this message translates to:
  /// **'进球'**
  String get homeKept;

  /// No description provided for @homeExcluded.
  ///
  /// In zh, this message translates to:
  /// **'未进'**
  String get homeExcluded;

  /// No description provided for @homeStatusPending.
  ///
  /// In zh, this message translates to:
  /// **'待审核'**
  String get homeStatusPending;

  /// No description provided for @homeStatusExported.
  ///
  /// In zh, this message translates to:
  /// **'已导出'**
  String get homeStatusExported;

  /// No description provided for @homeStatusEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无片段'**
  String get homeStatusEmpty;

  /// No description provided for @homeStatusMissingVideo.
  ///
  /// In zh, this message translates to:
  /// **'视频缺失'**
  String get homeStatusMissingVideo;

  /// No description provided for @homeStatusAnalyzing.
  ///
  /// In zh, this message translates to:
  /// **'分析中'**
  String get homeStatusAnalyzing;

  /// No description provided for @homeProjectActions.
  ///
  /// In zh, this message translates to:
  /// **'项目操作'**
  String get homeProjectActions;

  /// No description provided for @importNextTo.
  ///
  /// In zh, this message translates to:
  /// **'下一步：{step}'**
  String importNextTo(String step);

  /// No description provided for @importConfirmStep.
  ///
  /// In zh, this message translates to:
  /// **'确认并分析'**
  String get importConfirmStep;

  /// No description provided for @importReplacesCandidates.
  ///
  /// In zh, this message translates to:
  /// **'重新分析后会替换现有片段'**
  String get importReplacesCandidates;

  /// No description provided for @importRangeAnalyzed.
  ///
  /// In zh, this message translates to:
  /// **'分析时长'**
  String get importRangeAnalyzed;

  /// No description provided for @importRangeExcluded.
  ///
  /// In zh, this message translates to:
  /// **'跳过时长'**
  String get importRangeExcluded;

  /// No description provided for @importRangeCoverage.
  ///
  /// In zh, this message translates to:
  /// **'全片 {total} · 分析其中 {percent}%'**
  String importRangeCoverage(String total, int percent);

  /// No description provided for @importQueueAnalyzeReady.
  ///
  /// In zh, this message translates to:
  /// **'分析已就绪的 {count} 段'**
  String importQueueAnalyzeReady(int count);

  /// No description provided for @importQueueReadyCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 段已就绪'**
  String importQueueReadyCount(int count);

  /// No description provided for @importQueueNoneReady.
  ///
  /// In zh, this message translates to:
  /// **'暂时没有可分析的段'**
  String get importQueueNoneReady;

  /// No description provided for @importQueueAllCompleted.
  ///
  /// In zh, this message translates to:
  /// **'所有视频段都已分析完成'**
  String get importQueueAllCompleted;

  /// No description provided for @importQueueNeedsHoop.
  ///
  /// In zh, this message translates to:
  /// **'第 {segments} 段待确认篮筐，本次暂不分析'**
  String importQueueNeedsHoop(int count, String segments);

  /// No description provided for @importQueueSourceMissing.
  ///
  /// In zh, this message translates to:
  /// **'第 {segments} 段原视频找不到，本次暂不分析'**
  String importQueueSourceMissing(int count, String segments);

  /// No description provided for @importQueueConfirmHoop.
  ///
  /// In zh, this message translates to:
  /// **'确认第 {segment} 段篮筐'**
  String importQueueConfirmHoop(int segment);

  /// No description provided for @importQueueRelink.
  ///
  /// In zh, this message translates to:
  /// **'重新定位第 {segment} 段'**
  String importQueueRelink(int segment);

  /// No description provided for @importQueueConfirmAfterAnalysis.
  ///
  /// In zh, this message translates to:
  /// **'本轮分析结束后可确认第 {segment} 段'**
  String importQueueConfirmAfterAnalysis(int segment);

  /// No description provided for @importQueueRelinkAfterAnalysis.
  ///
  /// In zh, this message translates to:
  /// **'本轮分析结束后可重新定位第 {segment} 段'**
  String importQueueRelinkAfterAnalysis(int segment);

  /// No description provided for @importQueueConfirmAfterExport.
  ///
  /// In zh, this message translates to:
  /// **'导出结束后可确认第 {segment} 段'**
  String importQueueConfirmAfterExport(int segment);

  /// No description provided for @importQueueRelinkAfterExport.
  ///
  /// In zh, this message translates to:
  /// **'导出结束后可重新定位第 {segment} 段'**
  String importQueueRelinkAfterExport(int segment);

  /// No description provided for @importSegmentSeparator.
  ///
  /// In zh, this message translates to:
  /// **'、'**
  String get importSegmentSeparator;

  /// No description provided for @importSetStart.
  ///
  /// In zh, this message translates to:
  /// **'设为起点'**
  String get importSetStart;

  /// No description provided for @importSetEnd.
  ///
  /// In zh, this message translates to:
  /// **'设为终点'**
  String get importSetEnd;

  /// No description provided for @importSummaryTitle.
  ///
  /// In zh, this message translates to:
  /// **'配置摘要'**
  String get importSummaryTitle;

  /// No description provided for @importEdit.
  ///
  /// In zh, this message translates to:
  /// **'修改'**
  String get importEdit;

  /// No description provided for @importAnalysisMode.
  ///
  /// In zh, this message translates to:
  /// **'分析模式'**
  String get importAnalysisMode;

  /// No description provided for @importStandardDescription.
  ///
  /// In zh, this message translates to:
  /// **'完整检测，漏检更少。'**
  String get importStandardDescription;

  /// No description provided for @importFastDescription.
  ///
  /// In zh, this message translates to:
  /// **'降低画质快速扫描，耗时更短，但可能漏掉少量进球。'**
  String get importFastDescription;

  /// No description provided for @importRecommended.
  ///
  /// In zh, this message translates to:
  /// **'推荐'**
  String get importRecommended;

  /// No description provided for @importClipLengthHint.
  ///
  /// In zh, this message translates to:
  /// **'审核时仍可单独调整每个片段'**
  String get importClipLengthHint;

  /// No description provided for @importClipTotal.
  ///
  /// In zh, this message translates to:
  /// **'每段 {seconds} 秒'**
  String importClipTotal(int seconds);

  /// No description provided for @importEstimate.
  ///
  /// In zh, this message translates to:
  /// **'预计耗时 {estimate}（实际受视频清晰度和电脑性能影响）'**
  String importEstimate(String estimate);

  /// No description provided for @reviewProgress.
  ///
  /// In zh, this message translates to:
  /// **'已审核 {done} / {total}'**
  String reviewProgress(int done, int total);

  /// No description provided for @homeDropHint.
  ///
  /// In zh, this message translates to:
  /// **'也可以把一段或多段视频拖到这里'**
  String get homeDropHint;

  /// No description provided for @homeDropActive.
  ///
  /// In zh, this message translates to:
  /// **'松开即可新建项目'**
  String get homeDropActive;

  /// No description provided for @homeDropUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'不支持这个文件，请拖入 MP4、MOV、M4V、AVI 或 MKV 视频'**
  String get homeDropUnsupported;

  /// No description provided for @mobileWhatToExport.
  ///
  /// In zh, this message translates to:
  /// **'导出哪些'**
  String get mobileWhatToExport;

  /// No description provided for @mobileAllTags.
  ///
  /// In zh, this message translates to:
  /// **'全部标签'**
  String get mobileAllTags;

  /// No description provided for @mobileOnePerClip.
  ///
  /// In zh, this message translates to:
  /// **'每段一个视频'**
  String get mobileOnePerClip;

  /// No description provided for @mobileOneMerged.
  ///
  /// In zh, this message translates to:
  /// **'合成一个视频'**
  String get mobileOneMerged;

  /// No description provided for @mobileOnePerTag.
  ///
  /// In zh, this message translates to:
  /// **'每个标签一个视频'**
  String get mobileOnePerTag;

  /// No description provided for @mobileCropGuide.
  ///
  /// In zh, this message translates to:
  /// **'怎么裁的'**
  String get mobileCropGuide;

  /// No description provided for @mobileClipsTotal.
  ///
  /// In zh, this message translates to:
  /// **'片段共 {time}'**
  String mobileClipsTotal(String time);

  /// No description provided for @mobileViewProgress.
  ///
  /// In zh, this message translates to:
  /// **'查看进度'**
  String get mobileViewProgress;

  /// No description provided for @mobileExportReady.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个视频导出好了'**
  String mobileExportReady(int count);

  /// No description provided for @mobilePortraitReady.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个竖屏视频导出好了'**
  String mobilePortraitReady(int count);

  /// No description provided for @mobileHighlightsReady.
  ///
  /// In zh, this message translates to:
  /// **'集锦导出好了'**
  String get mobileHighlightsReady;

  /// No description provided for @mobileExportPartial.
  ///
  /// In zh, this message translates to:
  /// **'导出了 {count} 个，还差 {remaining} 个'**
  String mobileExportPartial(int count, int remaining);

  /// No description provided for @mobileExportFailed.
  ///
  /// In zh, this message translates to:
  /// **'没有导出成功'**
  String get mobileExportFailed;

  /// No description provided for @mobileExportCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消，留下了 {count} 个'**
  String mobileExportCancelled(int count);

  /// No description provided for @mobileExportAllAgain.
  ///
  /// In zh, this message translates to:
  /// **'全部重新导出'**
  String get mobileExportAllAgain;

  /// No description provided for @mobileChangeExportSettings.
  ///
  /// In zh, this message translates to:
  /// **'换设置再导'**
  String get mobileChangeExportSettings;

  /// No description provided for @mobileRetryExportCount.
  ///
  /// In zh, this message translates to:
  /// **'重新导出 {count} 个视频？'**
  String mobileRetryExportCount(int count);

  /// No description provided for @mobileExistingExportsKept.
  ///
  /// In zh, this message translates to:
  /// **'已有的 {count} 个留在导出历史'**
  String mobileExistingExportsKept(int count);

  /// No description provided for @mobileSaveExportCount.
  ///
  /// In zh, this message translates to:
  /// **'保存 {count} 个到相册'**
  String mobileSaveExportCount(int count);

  /// No description provided for @mobileExportFileCount.
  ///
  /// In zh, this message translates to:
  /// **'文件 · {count}'**
  String mobileExportFileCount(int count);

  /// No description provided for @mobileExportShareError.
  ///
  /// In zh, this message translates to:
  /// **'分享失败'**
  String get mobileExportShareError;

  /// No description provided for @mobileExportSaveError.
  ///
  /// In zh, this message translates to:
  /// **'保存到相册失败'**
  String get mobileExportSaveError;

  /// No description provided for @mobileExportSelectFiles.
  ///
  /// In zh, this message translates to:
  /// **'先选文件，再分享或保存'**
  String get mobileExportSelectFiles;

  /// No description provided for @mobileExportClipFailed.
  ///
  /// In zh, this message translates to:
  /// **'第 {clip} 段（{time}）没成功'**
  String mobileExportClipFailed(int clip, String time);

  /// No description provided for @mobileFailedMerge.
  ///
  /// In zh, this message translates to:
  /// **'合并没成功'**
  String get mobileFailedMerge;

  /// No description provided for @mobileExportDidNotFinish.
  ///
  /// In zh, this message translates to:
  /// **'导出没做完'**
  String get mobileExportDidNotFinish;

  /// No description provided for @mobileExportCheckingFiles.
  ///
  /// In zh, this message translates to:
  /// **'正在检查本机文件…'**
  String get mobileExportCheckingFiles;

  /// No description provided for @mobileExportSelected.
  ///
  /// In zh, this message translates to:
  /// **'已选 {count} / {total}'**
  String mobileExportSelected(int count, int total);

  /// No description provided for @mobileExportKeepOpen.
  ///
  /// In zh, this message translates to:
  /// **'请保持本页打开，不要锁屏。后台导出可能中断。'**
  String get mobileExportKeepOpen;

  /// No description provided for @mobileExportWaiting.
  ///
  /// In zh, this message translates to:
  /// **'等上一次导出结束'**
  String get mobileExportWaiting;

  /// No description provided for @mobileExportStopWaiting.
  ///
  /// In zh, this message translates to:
  /// **'取消等待'**
  String get mobileExportStopWaiting;

  /// No description provided for @mobileExportStopUnconfirmed.
  ///
  /// In zh, this message translates to:
  /// **'还没确认停下'**
  String get mobileExportStopUnconfirmed;

  /// No description provided for @mobileExportCanQueue.
  ///
  /// In zh, this message translates to:
  /// **'上一次还没确认停下。新导出会等它结束。'**
  String get mobileExportCanQueue;

  /// No description provided for @mobileExportRestartHistory.
  ///
  /// In zh, this message translates to:
  /// **'重启后可在导出历史里查看已有文件，或接着导未完成的任务。'**
  String get mobileExportRestartHistory;

  /// No description provided for @exportContinue.
  ///
  /// In zh, this message translates to:
  /// **'继续导出'**
  String get exportContinue;

  /// No description provided for @exportStartNew.
  ///
  /// In zh, this message translates to:
  /// **'开始新的导出'**
  String get exportStartNew;

  /// No description provided for @exportSkip.
  ///
  /// In zh, this message translates to:
  /// **'跳过此项并继续'**
  String get exportSkip;

  /// No description provided for @exportCompletedWithSkips.
  ///
  /// In zh, this message translates to:
  /// **'导出完成，有几段被跳过'**
  String get exportCompletedWithSkips;

  /// No description provided for @exportRecoveryUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'这次导出没法接着跑了，请刷新记录或重新导出。'**
  String get exportRecoveryUnavailable;

  /// No description provided for @exportRecoveryFailedItem.
  ///
  /// In zh, this message translates to:
  /// **'第 {number} 段导出失败'**
  String exportRecoveryFailedItem(int number);

  /// No description provided for @exportRecoveryCounts.
  ///
  /// In zh, this message translates to:
  /// **'成功 {succeeded} · 失败 {failed} · 跳过 {skipped}'**
  String exportRecoveryCounts(int succeeded, int failed, int skipped);

  /// No description provided for @portraitStandaloneTitle.
  ///
  /// In zh, this message translates to:
  /// **'横屏转竖屏'**
  String get portraitStandaloneTitle;

  /// No description provided for @portraitStandaloneDescription.
  ///
  /// In zh, this message translates to:
  /// **'选择一个已剪好的横屏视频，预览并导出为 9:16。'**
  String get portraitStandaloneDescription;

  /// No description provided for @portraitChooseSource.
  ///
  /// In zh, this message translates to:
  /// **'选择横屏视频'**
  String get portraitChooseSource;

  /// No description provided for @portraitChangeSource.
  ///
  /// In zh, this message translates to:
  /// **'更换视频'**
  String get portraitChangeSource;

  /// No description provided for @portraitVideoType.
  ///
  /// In zh, this message translates to:
  /// **'视频'**
  String get portraitVideoType;

  /// No description provided for @portraitInspecting.
  ///
  /// In zh, this message translates to:
  /// **'正在读取视频'**
  String get portraitInspecting;

  /// No description provided for @portraitTracking.
  ///
  /// In zh, this message translates to:
  /// **'正在跟踪篮球'**
  String get portraitTracking;

  /// No description provided for @portraitEncoding.
  ///
  /// In zh, this message translates to:
  /// **'正在生成 9:16 预览'**
  String get portraitEncoding;

  /// No description provided for @portraitSaving.
  ///
  /// In zh, this message translates to:
  /// **'正在保存竖屏视频'**
  String get portraitSaving;

  /// No description provided for @portraitCancelling.
  ///
  /// In zh, this message translates to:
  /// **'正在取消'**
  String get portraitCancelling;

  /// No description provided for @portraitCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消转换，可重新选择视频。'**
  String get portraitCancelled;

  /// No description provided for @portraitSaveCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消导出，可再次导出预览。'**
  String get portraitSaveCancelled;

  /// No description provided for @portraitLandscapeRequired.
  ///
  /// In zh, this message translates to:
  /// **'请选择横屏视频。竖屏与方形视频无法转换。'**
  String get portraitLandscapeRequired;

  /// No description provided for @portraitReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法读取视频，请确认文件存在且能正常播放。'**
  String get portraitReadFailed;

  /// No description provided for @portraitPrepareFailed.
  ///
  /// In zh, this message translates to:
  /// **'生成竖屏视频失败，请重新选择视频后重试。'**
  String get portraitPrepareFailed;

  /// No description provided for @portraitSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'保存竖屏视频失败，请更换目录后重试。'**
  String get portraitSaveFailed;

  /// No description provided for @portraitPreviewFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法播放预览。'**
  String get portraitPreviewFailed;

  /// No description provided for @portraitNoTracking.
  ///
  /// In zh, this message translates to:
  /// **'这段没跟稳篮球，请先预览看看画面切得准不准。'**
  String get portraitNoTracking;

  /// No description provided for @portraitPreview.
  ///
  /// In zh, this message translates to:
  /// **'9:16 预览'**
  String get portraitPreview;

  /// No description provided for @portraitPlay.
  ///
  /// In zh, this message translates to:
  /// **'播放'**
  String get portraitPlay;

  /// No description provided for @portraitPause.
  ///
  /// In zh, this message translates to:
  /// **'暂停'**
  String get portraitPause;

  /// No description provided for @portraitExport.
  ///
  /// In zh, this message translates to:
  /// **'导出竖屏视频'**
  String get portraitExport;

  /// No description provided for @portraitExported.
  ///
  /// In zh, this message translates to:
  /// **'竖屏视频已保存'**
  String get portraitExported;

  /// No description provided for @mobileExportCancelling.
  ///
  /// In zh, this message translates to:
  /// **'正在取消导出…'**
  String get mobileExportCancelling;

  /// No description provided for @mobileExportTrySaveRemaining.
  ///
  /// In zh, this message translates to:
  /// **'继续保存 {count} 个'**
  String mobileExportTrySaveRemaining(int count);

  /// No description provided for @mobileExportSaveAgain.
  ///
  /// In zh, this message translates to:
  /// **'再次保存所选文件'**
  String get mobileExportSaveAgain;

  /// No description provided for @mobileExportSaved.
  ///
  /// In zh, this message translates to:
  /// **'已保存到相册'**
  String get mobileExportSaved;

  /// No description provided for @mobileExportSavedToday.
  ///
  /// In zh, this message translates to:
  /// **'已保存到相册，按今天时间排最前'**
  String get mobileExportSavedToday;

  /// No description provided for @mobileExportMissingFiles.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个文件已不存在'**
  String mobileExportMissingFiles(int count);

  /// No description provided for @mobileExportMissingFilesDetails.
  ///
  /// In zh, this message translates to:
  /// **'失效文件清单'**
  String get mobileExportMissingFilesDetails;

  /// No description provided for @mobileExportUnavailableFile.
  ///
  /// In zh, this message translates to:
  /// **'本机文件已不可用：{name}'**
  String mobileExportUnavailableFile(String name);

  /// No description provided for @mobileExportSelectAll.
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get mobileExportSelectAll;

  /// No description provided for @mobileExportClearSelection.
  ///
  /// In zh, this message translates to:
  /// **'全不选'**
  String get mobileExportClearSelection;

  /// No description provided for @mobileExportSavedSkipped.
  ///
  /// In zh, this message translates to:
  /// **'所选里 {count} 个存过，不重复存'**
  String mobileExportSavedSkipped(int count);

  /// No description provided for @mobileExportClipPlan.
  ///
  /// In zh, this message translates to:
  /// **'将导出 {count} 段'**
  String mobileExportClipPlan(int count);

  /// No description provided for @shooterStart.
  ///
  /// In zh, this message translates to:
  /// **'识别投篮人'**
  String get shooterStart;

  /// No description provided for @shooterCount.
  ///
  /// In zh, this message translates to:
  /// **'{count, plural, =0{暂无可识别的片段} other{{count} 段可识别}}'**
  String shooterCount(int count);

  /// No description provided for @shooterNone.
  ///
  /// In zh, this message translates to:
  /// **'不选名单'**
  String get shooterNone;

  /// No description provided for @shooterRoster.
  ///
  /// In zh, this message translates to:
  /// **'本场名单'**
  String get shooterRoster;

  /// No description provided for @shooterGroups.
  ///
  /// In zh, this message translates to:
  /// **'查看分组'**
  String get shooterGroups;

  /// No description provided for @shooterPending.
  ///
  /// In zh, this message translates to:
  /// **'待辨认'**
  String get shooterPending;

  /// No description provided for @shooterChange.
  ///
  /// In zh, this message translates to:
  /// **'换人'**
  String get shooterChange;

  /// No description provided for @shooterUndo.
  ///
  /// In zh, this message translates to:
  /// **'撤销纠错'**
  String get shooterUndo;

  /// No description provided for @shooterTitle.
  ///
  /// In zh, this message translates to:
  /// **'投篮人'**
  String get shooterTitle;

  /// No description provided for @shooterSearch.
  ///
  /// In zh, this message translates to:
  /// **'搜索姓名'**
  String get shooterSearch;

  /// No description provided for @shooterSearchRoster.
  ///
  /// In zh, this message translates to:
  /// **'搜索名单或姓名'**
  String get shooterSearchRoster;

  /// No description provided for @shooterNew.
  ///
  /// In zh, this message translates to:
  /// **'新建投篮人'**
  String get shooterNew;

  /// No description provided for @shooterName.
  ///
  /// In zh, this message translates to:
  /// **'投篮人姓名'**
  String get shooterName;

  /// No description provided for @shooterRename.
  ///
  /// In zh, this message translates to:
  /// **'改名字'**
  String get shooterRename;

  /// No description provided for @shooterMerge.
  ///
  /// In zh, this message translates to:
  /// **'整组换人或合并'**
  String get shooterMerge;

  /// No description provided for @shooterSaveRef.
  ///
  /// In zh, this message translates to:
  /// **'留作参考图'**
  String get shooterSaveRef;

  /// No description provided for @shooterReferenceHint.
  ///
  /// In zh, this message translates to:
  /// **'确认是本人再保存，方便下次自动认出他。'**
  String get shooterReferenceHint;

  /// No description provided for @shooterRerun.
  ///
  /// In zh, this message translates to:
  /// **'重新识别投篮人'**
  String get shooterRerun;

  /// No description provided for @shooterRerunTitle.
  ///
  /// In zh, this message translates to:
  /// **'重新识别投篮人？'**
  String get shooterRerunTitle;

  /// No description provided for @shooterRerunImpact.
  ///
  /// In zh, this message translates to:
  /// **'会重新自动分组，你手动分好的人和片段都会保留。'**
  String get shooterRerunImpact;

  /// No description provided for @shooterRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get shooterRetry;

  /// No description provided for @shooterCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get shooterCancel;

  /// No description provided for @shooterClose.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get shooterClose;

  /// No description provided for @shooterDone.
  ///
  /// In zh, this message translates to:
  /// **'完成'**
  String get shooterDone;

  /// No description provided for @shooterExport.
  ///
  /// In zh, this message translates to:
  /// **'按投篮人导出'**
  String get shooterExport;

  /// No description provided for @shooterLegacy.
  ///
  /// In zh, this message translates to:
  /// **'按筛选导出'**
  String get shooterLegacy;

  /// No description provided for @shooterExportHint.
  ///
  /// In zh, this message translates to:
  /// **'每人导出一个视频，跳过未进和待辨认片段'**
  String get shooterExportHint;

  /// No description provided for @shooterAll.
  ///
  /// In zh, this message translates to:
  /// **'全部投篮人'**
  String get shooterAll;

  /// No description provided for @shooterNoMatches.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配项'**
  String get shooterNoMatches;

  /// No description provided for @shooterFailed.
  ///
  /// In zh, this message translates to:
  /// **'识别失败'**
  String get shooterFailed;

  /// No description provided for @shooterCancelled.
  ///
  /// In zh, this message translates to:
  /// **'识别已取消'**
  String get shooterCancelled;

  /// No description provided for @shooterLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在读取项目数据'**
  String get shooterLoading;

  /// No description provided for @shooterProgress.
  ///
  /// In zh, this message translates to:
  /// **'正在识别 · {progress}%'**
  String shooterProgress(int progress);

  /// No description provided for @shooterGroupSummary.
  ///
  /// In zh, this message translates to:
  /// **'{count, plural, =0{暂无分组} other{已分成 {count} 组}} · {pending} 段待辨认'**
  String shooterGroupSummary(int count, int pending);

  /// No description provided for @exportScopeFilterValue.
  ///
  /// In zh, this message translates to:
  /// **'{label}：{value}'**
  String exportScopeFilterValue(String label, String value);

  /// No description provided for @exportScopeAnyTag.
  ///
  /// In zh, this message translates to:
  /// **'不限标签'**
  String get exportScopeAnyTag;

  /// No description provided for @exportScopeNoSelection.
  ///
  /// In zh, this message translates to:
  /// **'未选'**
  String get exportScopeNoSelection;

  /// No description provided for @exportScopeOwners.
  ///
  /// In zh, this message translates to:
  /// **'已分好投篮人 {assigned} 段，待辨认 {unknown} 段（都会导出）'**
  String exportScopeOwners(int assigned, int unknown);

  /// No description provided for @exportScopeShooterFiles.
  ///
  /// In zh, this message translates to:
  /// **'共导出 {count} 个 MP4，每人一个视频'**
  String exportScopeShooterFiles(int count);

  /// No description provided for @exportScopeFilename.
  ///
  /// In zh, this message translates to:
  /// **'以投篮人姓名命名（重名自动加 _2 区分）。'**
  String get exportScopeFilename;

  /// No description provided for @shooterClips.
  ///
  /// In zh, this message translates to:
  /// **'{count} 段'**
  String shooterClips(int count);

  /// No description provided for @shooterMore.
  ///
  /// In zh, this message translates to:
  /// **'显示全部'**
  String get shooterMore;

  /// No description provided for @shooterReload.
  ///
  /// In zh, this message translates to:
  /// **'重新读取'**
  String get shooterReload;

  /// No description provided for @shooterAnonymous.
  ///
  /// In zh, this message translates to:
  /// **'球员 {number}'**
  String shooterAnonymous(int number);

  /// No description provided for @shooterReviewRef.
  ///
  /// In zh, this message translates to:
  /// **'核对出手图'**
  String get shooterReviewRef;

  /// No description provided for @shooterRosterPerson.
  ///
  /// In zh, this message translates to:
  /// **'这是名单里的人'**
  String get shooterRosterPerson;

  /// No description provided for @shooterBusy.
  ///
  /// In zh, this message translates to:
  /// **'其他分析或导出任务正在运行'**
  String get shooterBusy;

  /// No description provided for @shooterWaitExport.
  ///
  /// In zh, this message translates to:
  /// **'识别完成后可开始导出'**
  String get shooterWaitExport;

  /// No description provided for @shooterWatch.
  ///
  /// In zh, this message translates to:
  /// **'看原视频'**
  String get shooterWatch;

  /// No description provided for @shooterSourceMissing.
  ///
  /// In zh, this message translates to:
  /// **'部分视频无法读取'**
  String get shooterSourceMissing;

  /// No description provided for @shooterSourceChanged.
  ///
  /// In zh, this message translates to:
  /// **'片段有变动'**
  String get shooterSourceChanged;

  /// No description provided for @shooterRecheck.
  ///
  /// In zh, this message translates to:
  /// **'待复核 · 原投篮人 {name}'**
  String shooterRecheck(String name);

  /// No description provided for @shooterKeepPrevious.
  ///
  /// In zh, this message translates to:
  /// **'沿用原人'**
  String get shooterKeepPrevious;

  /// No description provided for @shooterKeepPending.
  ///
  /// In zh, this message translates to:
  /// **'保持待辨认'**
  String get shooterKeepPending;

  /// No description provided for @shooterOrphans.
  ///
  /// In zh, this message translates to:
  /// **'恢复之前分好的人 · {count}'**
  String shooterOrphans(int count);

  /// No description provided for @shooterOldDecision.
  ///
  /// In zh, this message translates to:
  /// **'之前归给 {name}'**
  String shooterOldDecision(String name);

  /// No description provided for @shooterChooseTarget.
  ///
  /// In zh, this message translates to:
  /// **'请选择同一视频中对应的新片段'**
  String get shooterChooseTarget;

  /// No description provided for @shooterNoTarget.
  ///
  /// In zh, this message translates to:
  /// **'这段视频里没有可对应上的待辨认片段。'**
  String get shooterNoTarget;

  /// No description provided for @shooterOldClip.
  ///
  /// In zh, this message translates to:
  /// **'旧片段 {clip}'**
  String shooterOldClip(String clip);

  /// No description provided for @shooterHelp.
  ///
  /// In zh, this message translates to:
  /// **'怎么用'**
  String get shooterHelp;

  /// No description provided for @shooterHelpBody.
  ///
  /// In zh, this message translates to:
  /// **'按投篮人分组时可能认错人。看不准的片段会放到待辨认。'**
  String get shooterHelpBody;

  /// No description provided for @shooterHelpDetails.
  ///
  /// In zh, this message translates to:
  /// **'人被挡住、穿同款球衣或拍摄角度变了，都可能分错。可看原视频，认出投篮人后再换人。'**
  String get shooterHelpDetails;

  /// No description provided for @shooterShowDetails.
  ///
  /// In zh, this message translates to:
  /// **'展开分组说明'**
  String get shooterShowDetails;

  /// No description provided for @shooterHideDetails.
  ///
  /// In zh, this message translates to:
  /// **'收起分组说明'**
  String get shooterHideDetails;

  /// No description provided for @shooterGotIt.
  ///
  /// In zh, this message translates to:
  /// **'知道了'**
  String get shooterGotIt;

  /// No description provided for @shooterOptions.
  ///
  /// In zh, this message translates to:
  /// **'投篮人选项'**
  String get shooterOptions;

  /// No description provided for @shooterViewImage.
  ///
  /// In zh, this message translates to:
  /// **'查看大图'**
  String get shooterViewImage;

  /// No description provided for @shooterImageMissing.
  ///
  /// In zh, this message translates to:
  /// **'未生成出手图'**
  String get shooterImageMissing;

  /// No description provided for @shooterImageFileMissing.
  ///
  /// In zh, this message translates to:
  /// **'找不到出手图'**
  String get shooterImageFileMissing;

  /// No description provided for @shooterImageUnreadable.
  ///
  /// In zh, this message translates to:
  /// **'出手图打不开'**
  String get shooterImageUnreadable;

  /// No description provided for @shooterZoomIn.
  ///
  /// In zh, this message translates to:
  /// **'放大'**
  String get shooterZoomIn;

  /// No description provided for @shooterZoomOut.
  ///
  /// In zh, this message translates to:
  /// **'缩小'**
  String get shooterZoomOut;

  /// No description provided for @shooterFit.
  ///
  /// In zh, this message translates to:
  /// **'适合窗口'**
  String get shooterFit;

  /// No description provided for @shooterHelpResults.
  ///
  /// In zh, this message translates to:
  /// **'分组可能有误，可以打开核对。看不准的片段会放到待辨认。'**
  String get shooterHelpResults;

  /// No description provided for @shooterHelpRunning.
  ///
  /// In zh, this message translates to:
  /// **'可以继续审核片段。'**
  String get shooterHelpRunning;

  /// No description provided for @shooterReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'暂时读不到投篮人分组'**
  String get shooterReadFailed;

  /// No description provided for @shooterWaitForGroups.
  ///
  /// In zh, this message translates to:
  /// **'正在等待投篮人分组'**
  String get shooterWaitForGroups;

  /// No description provided for @shooterWaitForRefresh.
  ///
  /// In zh, this message translates to:
  /// **'任务结束后自动更新。'**
  String get shooterWaitForRefresh;

  /// No description provided for @shooterErrorDetails.
  ///
  /// In zh, this message translates to:
  /// **'查看完整原因'**
  String get shooterErrorDetails;

  /// No description provided for @shooterWorkspaceTitle.
  ///
  /// In zh, this message translates to:
  /// **'整理投篮人分组'**
  String get shooterWorkspaceTitle;

  /// No description provided for @shooterBatchTitle.
  ///
  /// In zh, this message translates to:
  /// **'建议投篮人 · {name}'**
  String shooterBatchTitle(String name);

  /// No description provided for @shooterBatchConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确认这一批'**
  String get shooterBatchConfirm;

  /// No description provided for @shooterIndividual.
  ///
  /// In zh, this message translates to:
  /// **'逐段辨认'**
  String get shooterIndividual;

  /// No description provided for @shooterBack.
  ///
  /// In zh, this message translates to:
  /// **'返回'**
  String get shooterBack;

  /// No description provided for @shooterBackToGroups.
  ///
  /// In zh, this message translates to:
  /// **'返回分组'**
  String get shooterBackToGroups;

  /// No description provided for @shooterLeaveSelection.
  ///
  /// In zh, this message translates to:
  /// **'要放弃这次选择并返回吗？'**
  String get shooterLeaveSelection;

  /// No description provided for @shooterKeepEditing.
  ///
  /// In zh, this message translates to:
  /// **'继续整理'**
  String get shooterKeepEditing;

  /// No description provided for @shooterHelpPreview.
  ///
  /// In zh, this message translates to:
  /// **'鼠标移到卡片上会放大并循环播放（进球前 3 秒到后 1 秒）。按空格播放或暂停，点右上角可看原视频；卡片左下角的放大镜可放大看投篮人特写。'**
  String get shooterHelpPreview;

  /// No description provided for @shooterHelpMove.
  ///
  /// In zh, this message translates to:
  /// **'点击选中片段（Shift 连选、⌘/Ctrl 多选），拖到左侧人名、点底部的名单球友，或按分组前的字母键归组，分完自动跳下一段。'**
  String get shooterHelpMove;

  /// No description provided for @shooterHelpBatch.
  ///
  /// In zh, this message translates to:
  /// **'方向键切段，Enter 确认推荐人选；顶部出现「很像某人」提示时可勾选核对、一键归入；Esc 取消勾选，⌘/Ctrl+A 全选，⌘/Ctrl+Z 撤销。'**
  String get shooterHelpBatch;

  /// No description provided for @shooterWorkspaceHintSelected.
  ///
  /// In zh, this message translates to:
  /// **'已选 {count} 段 · 拖到左侧分组，或按分组前的字母键 · {nonShotKey} 非投篮'**
  String shooterWorkspaceHintSelected(int count, String nonShotKey);

  /// No description provided for @shooterWorkspaceHintShort.
  ///
  /// In zh, this message translates to:
  /// **'拖拽或按分组前的字母键 · 空格播放 · V 看原视频 · {nonShotKey} 非投篮'**
  String shooterWorkspaceHintShort(String nonShotKey);

  /// No description provided for @shooterWorkspaceHint.
  ///
  /// In zh, this message translates to:
  /// **'拖拽卡片到左侧分组，或按分组前的字母键 · 空格播放 · V 看原视频 · {nonShotKey} 非投篮 · {undoKey} 撤销'**
  String shooterWorkspaceHint(String undoKey, String nonShotKey);

  /// No description provided for @shooterSelectAll.
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get shooterSelectAll;

  /// No description provided for @shooterInvertSelection.
  ///
  /// In zh, this message translates to:
  /// **'反选'**
  String get shooterInvertSelection;

  /// No description provided for @shooterClearSelection.
  ///
  /// In zh, this message translates to:
  /// **'全不选'**
  String get shooterClearSelection;

  /// No description provided for @shooterLoopPreparing.
  ///
  /// In zh, this message translates to:
  /// **'正在生成预览'**
  String get shooterLoopPreparing;

  /// No description provided for @shooterLoopPaused.
  ///
  /// In zh, this message translates to:
  /// **'预览已暂停'**
  String get shooterLoopPaused;

  /// No description provided for @shooterLoopLabel.
  ///
  /// In zh, this message translates to:
  /// **'循环预览'**
  String get shooterLoopLabel;

  /// No description provided for @shooterCreateGroup.
  ///
  /// In zh, this message translates to:
  /// **'新建分组'**
  String get shooterCreateGroup;

  /// No description provided for @shooterDefaultGroupName.
  ///
  /// In zh, this message translates to:
  /// **'新分组 {number}'**
  String shooterDefaultGroupName(int number);

  /// No description provided for @shooterDropCreateGroup.
  ///
  /// In zh, this message translates to:
  /// **'松手新建分组'**
  String get shooterDropCreateGroup;

  /// No description provided for @shooterWorkspaceTarget.
  ///
  /// In zh, this message translates to:
  /// **'目标投篮人'**
  String get shooterWorkspaceTarget;

  /// No description provided for @shooterWorkspaceSelect.
  ///
  /// In zh, this message translates to:
  /// **'选择片段'**
  String get shooterWorkspaceSelect;

  /// No description provided for @shooterWorkspaceChange.
  ///
  /// In zh, this message translates to:
  /// **'更改投篮人'**
  String get shooterWorkspaceChange;

  /// No description provided for @shooterWorkspaceConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确认更改'**
  String get shooterWorkspaceConfirm;

  /// No description provided for @shooterWorkspaceEmpty.
  ///
  /// In zh, this message translates to:
  /// **'这组还没有片段'**
  String get shooterWorkspaceEmpty;

  /// No description provided for @shooterWorkspaceSelected.
  ///
  /// In zh, this message translates to:
  /// **'已选 {count} 段'**
  String shooterWorkspaceSelected(int count);

  /// No description provided for @shooterWorkspacePickTarget.
  ///
  /// In zh, this message translates to:
  /// **'在左侧选择目标投篮人'**
  String get shooterWorkspacePickTarget;

  /// No description provided for @shooterWorkspaceDestination.
  ///
  /// In zh, this message translates to:
  /// **'已选 {count} 段 · 改到「{name}」'**
  String shooterWorkspaceDestination(int count, String name);

  /// No description provided for @shooterWorkspaceMoved.
  ///
  /// In zh, this message translates to:
  /// **'已将 {count} 段改到「{name}」'**
  String shooterWorkspaceMoved(int count, String name);

  /// No description provided for @shooterRemoveFromGame.
  ///
  /// In zh, this message translates to:
  /// **'从本场移除'**
  String get shooterRemoveFromGame;

  /// No description provided for @shooterRemoveTitle.
  ///
  /// In zh, this message translates to:
  /// **'从本场移除“{name}”？'**
  String shooterRemoveTitle(Object name);

  /// No description provided for @shooterRemoveImpact.
  ///
  /// In zh, this message translates to:
  /// **'他的片段会回到「待辨认」，名单和其他比赛里仍会保留。'**
  String get shooterRemoveImpact;

  /// No description provided for @shooterRemovedFromGame.
  ///
  /// In zh, this message translates to:
  /// **'已从本场移除“{name}”'**
  String shooterRemovedFromGame(Object name);

  /// No description provided for @shooterWorkspaceUndone.
  ///
  /// In zh, this message translates to:
  /// **'已撤销更改'**
  String get shooterWorkspaceUndone;

  /// No description provided for @shooterWorkspaceExportGroup.
  ///
  /// In zh, this message translates to:
  /// **'导出当前分组'**
  String get shooterWorkspaceExportGroup;

  /// No description provided for @shooterWorkspaceVideo.
  ///
  /// In zh, this message translates to:
  /// **'视频 {number}'**
  String shooterWorkspaceVideo(int number);

  /// No description provided for @shooterWorkspaceUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'原视频无法播放'**
  String get shooterWorkspaceUnavailable;

  /// No description provided for @shooterWorkspacePause.
  ///
  /// In zh, this message translates to:
  /// **'暂停片段'**
  String get shooterWorkspacePause;

  /// No description provided for @shooterWorkspacePlay.
  ///
  /// In zh, this message translates to:
  /// **'播放片段'**
  String get shooterWorkspacePlay;

  /// No description provided for @shooterConfirmPerson.
  ///
  /// In zh, this message translates to:
  /// **'确认投篮人'**
  String get shooterConfirmPerson;

  /// No description provided for @shooterRejectReference.
  ///
  /// In zh, this message translates to:
  /// **'图不是他'**
  String get shooterRejectReference;

  /// No description provided for @shooterRestoreReference.
  ///
  /// In zh, this message translates to:
  /// **'恢复使用这张图'**
  String get shooterRestoreReference;

  /// No description provided for @shooterSuggestionEnter.
  ///
  /// In zh, this message translates to:
  /// **'{name} · 按 Enter 确认'**
  String shooterSuggestionEnter(String name);

  /// No description provided for @exportPreviewChoose.
  ///
  /// In zh, this message translates to:
  /// **'预览并挑选片段'**
  String get exportPreviewChoose;

  /// No description provided for @exportPreviewShortcuts.
  ///
  /// In zh, this message translates to:
  /// **'↑/↓ 上一段/下一段 · 空格 播放/暂停 · C 选中并继续 · X 不导出并继续'**
  String get exportPreviewShortcuts;

  /// No description provided for @exportPreviewDone.
  ///
  /// In zh, this message translates to:
  /// **'完成'**
  String get exportPreviewDone;

  /// No description provided for @exportPreviewUndo.
  ///
  /// In zh, this message translates to:
  /// **'撤销移除'**
  String get exportPreviewUndo;

  /// No description provided for @exportPreviewRemove.
  ///
  /// In zh, this message translates to:
  /// **'从本次导出移除'**
  String get exportPreviewRemove;

  /// No description provided for @exportPreviewIncluded.
  ///
  /// In zh, this message translates to:
  /// **'已选 {included} / {total} 段'**
  String exportPreviewIncluded(int included, int total);

  /// No description provided for @exportPreviewReady.
  ///
  /// In zh, this message translates to:
  /// **'9:16 竖屏预览'**
  String get exportPreviewReady;

  /// No description provided for @exportPreviewLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在生成竖屏预览…'**
  String get exportPreviewLoading;

  /// No description provided for @exportPreviewFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法播放这段的导出预览。'**
  String get exportPreviewFailed;

  /// No description provided for @exportPreviewRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get exportPreviewRetry;

  /// No description provided for @exportPreviewEmpty.
  ///
  /// In zh, this message translates to:
  /// **'请勾选片段后预览'**
  String get exportPreviewEmpty;

  /// No description provided for @exportPreviewSegment.
  ///
  /// In zh, this message translates to:
  /// **'视频 {number}'**
  String exportPreviewSegment(int number);

  /// No description provided for @exportPreviewFileCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个 MP4'**
  String exportPreviewFileCount(int count);

  /// No description provided for @exportPreviewUntagged.
  ///
  /// In zh, this message translates to:
  /// **'未标记'**
  String get exportPreviewUntagged;

  /// No description provided for @exportPreviewOverlapping.
  ///
  /// In zh, this message translates to:
  /// **'合并后时间 {range}'**
  String exportPreviewOverlapping(String range);

  /// No description provided for @exportPreviewPrepareAll.
  ///
  /// In zh, this message translates to:
  /// **'提前准备全部'**
  String get exportPreviewPrepareAll;

  /// No description provided for @exportPreviewChecking.
  ///
  /// In zh, this message translates to:
  /// **'正在核对预览…'**
  String get exportPreviewChecking;

  /// No description provided for @exportPreviewRemaining.
  ///
  /// In zh, this message translates to:
  /// **'准备剩余片段'**
  String get exportPreviewRemaining;

  /// No description provided for @exportPreviewPreparing.
  ///
  /// In zh, this message translates to:
  /// **'已就绪 {done}/{total}'**
  String exportPreviewPreparing(int done, int total);

  /// No description provided for @exportPreviewPreloading.
  ///
  /// In zh, this message translates to:
  /// **'正在生成预览 · {done}/{total}'**
  String exportPreviewPreloading(int done, int total);

  /// No description provided for @exportPreviewPrepared.
  ///
  /// In zh, this message translates to:
  /// **'已全部就绪 {done}/{total}'**
  String exportPreviewPrepared(int done, int total);

  /// No description provided for @exportPreviewPrepareRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试未就绪的 {retry} / {total} 段'**
  String exportPreviewPrepareRetry(int retry, int total);

  /// No description provided for @exportPreviewPrepareCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消准备'**
  String get exportPreviewPrepareCancel;

  /// No description provided for @reviewStatusMissed.
  ///
  /// In zh, this message translates to:
  /// **'未进'**
  String get reviewStatusMissed;

  /// No description provided for @reviewStatusNonShot.
  ///
  /// In zh, this message translates to:
  /// **'非投篮'**
  String get reviewStatusNonShot;

  /// No description provided for @reviewMarkNonShot.
  ///
  /// In zh, this message translates to:
  /// **'非投篮'**
  String get reviewMarkNonShot;

  /// No description provided for @reviewMarkNonShotShort.
  ///
  /// In zh, this message translates to:
  /// **'非投篮 ({keys})'**
  String reviewMarkNonShotShort(String keys);

  /// No description provided for @reviewMarkNonShotTooltip.
  ///
  /// In zh, this message translates to:
  /// **'标为非投篮（不算投篮、不删原视频，随时可找回）'**
  String get reviewMarkNonShotTooltip;

  /// No description provided for @reviewRestoreClip.
  ///
  /// In zh, this message translates to:
  /// **'恢复'**
  String get reviewRestoreClip;

  /// No description provided for @reviewRestoreClipTooltip.
  ///
  /// In zh, this message translates to:
  /// **'放回原列表并保留分数'**
  String get reviewRestoreClipTooltip;

  /// No description provided for @reviewRestoreHint.
  ///
  /// In zh, this message translates to:
  /// **'恢复后会放回原列表并保留分数'**
  String get reviewRestoreHint;

  /// No description provided for @reviewNonShotBanner.
  ///
  /// In zh, this message translates to:
  /// **'非投篮 · {count} 段（不算投篮，不删原视频）'**
  String reviewNonShotBanner(int count);

  /// No description provided for @reviewBackToReview.
  ///
  /// In zh, this message translates to:
  /// **'返回审核'**
  String get reviewBackToReview;

  /// No description provided for @reviewPointsLabel.
  ///
  /// In zh, this message translates to:
  /// **'分值'**
  String get reviewPointsLabel;

  /// No description provided for @reviewPointsOne.
  ///
  /// In zh, this message translates to:
  /// **'1分 (罚球)'**
  String get reviewPointsOne;

  /// No description provided for @reviewPointsThree.
  ///
  /// In zh, this message translates to:
  /// **'3分'**
  String get reviewPointsThree;

  /// No description provided for @reviewPointsOneBadge.
  ///
  /// In zh, this message translates to:
  /// **'1分'**
  String get reviewPointsOneBadge;

  /// No description provided for @reviewPointsThreeBadge.
  ///
  /// In zh, this message translates to:
  /// **'3分'**
  String get reviewPointsThreeBadge;

  /// No description provided for @reviewPointsTooltipOne.
  ///
  /// In zh, this message translates to:
  /// **'标 1 分（罚球），再按或按 {mod}0 回默认 2 分'**
  String reviewPointsTooltipOne(String mod);

  /// No description provided for @reviewPointsTooltipThree.
  ///
  /// In zh, this message translates to:
  /// **'标 3 分，再按或按 {mod}0 回默认 2 分'**
  String reviewPointsTooltipThree(String mod);

  /// No description provided for @reviewTagsLabel.
  ///
  /// In zh, this message translates to:
  /// **'标签'**
  String get reviewTagsLabel;

  /// No description provided for @reviewFrequentTags.
  ///
  /// In zh, this message translates to:
  /// **'常用标签'**
  String get reviewFrequentTags;

  /// No description provided for @reviewAddTag.
  ///
  /// In zh, this message translates to:
  /// **'+ 标签'**
  String get reviewAddTag;

  /// No description provided for @reviewNeverNearRimGroup.
  ///
  /// In zh, this message translates to:
  /// **'没到篮筐 {count} 段（不算命中率）'**
  String reviewNeverNearRimGroup(int count);

  /// No description provided for @reviewNeverNearRimHelp.
  ///
  /// In zh, this message translates to:
  /// **'这些片段球没靠近篮筐，不算投篮；展开可改回。'**
  String get reviewNeverNearRimHelp;

  /// No description provided for @reviewNonShotFirstHint.
  ///
  /// In zh, this message translates to:
  /// **'「未进」会算入命中率；不是投篮可按 V / {keys} 标为「非投篮」，不删原视频，随时可在顶栏找回。'**
  String reviewNonShotFirstHint(String keys);

  /// No description provided for @reviewInspectorNavHint.
  ///
  /// In zh, this message translates to:
  /// **'空格 播放 · ↑↓ 切段'**
  String get reviewInspectorNavHint;

  /// No description provided for @reviewDecisionKeep.
  ///
  /// In zh, this message translates to:
  /// **'进球'**
  String get reviewDecisionKeep;

  /// No description provided for @reviewDecisionMissed.
  ///
  /// In zh, this message translates to:
  /// **'未进'**
  String get reviewDecisionMissed;

  /// No description provided for @shooterWorkspaceMarkedNonShot.
  ///
  /// In zh, this message translates to:
  /// **'已将 {count} 段标为非投篮'**
  String shooterWorkspaceMarkedNonShot(int count);

  /// No description provided for @shortcutsModalSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'按当前所在页面分组查看常用操作'**
  String get shortcutsModalSubtitle;

  /// No description provided for @shortcutsTabReview.
  ///
  /// In zh, this message translates to:
  /// **'审核工作台'**
  String get shortcutsTabReview;

  /// No description provided for @shortcutsTabShooters.
  ///
  /// In zh, this message translates to:
  /// **'投篮人整理'**
  String get shortcutsTabShooters;

  /// No description provided for @shortcutsTabPortrait.
  ///
  /// In zh, this message translates to:
  /// **'9:16 竖屏挑选'**
  String get shortcutsTabPortrait;

  /// No description provided for @shortcutsGroupDecision.
  ///
  /// In zh, this message translates to:
  /// **'判定与状态'**
  String get shortcutsGroupDecision;

  /// No description provided for @shortcutsGroupPointsTags.
  ///
  /// In zh, this message translates to:
  /// **'分值与标记'**
  String get shortcutsGroupPointsTags;

  /// No description provided for @shortcutsGroupPlayback.
  ///
  /// In zh, this message translates to:
  /// **'播放与导航'**
  String get shortcutsGroupPlayback;

  /// No description provided for @shortcutsGroupRange.
  ///
  /// In zh, this message translates to:
  /// **'调整范围窗口'**
  String get shortcutsGroupRange;

  /// No description provided for @shortcutsGroupFilterTip.
  ///
  /// In zh, this message translates to:
  /// **'筛选提示'**
  String get shortcutsGroupFilterTip;

  /// No description provided for @shortcutsFilterTipBody.
  ///
  /// In zh, this message translates to:
  /// **'未标分的球默认算 2 分。标为「非投篮」的片段放在右侧顶栏「非投篮」里，随时可找回。'**
  String get shortcutsFilterTipBody;

  /// No description provided for @shortcutsPlatformNote.
  ///
  /// In zh, this message translates to:
  /// **'Windows 端 ⌘ 对应 Ctrl，⌥ 对应 Alt'**
  String get shortcutsPlatformNote;

  /// No description provided for @shortcutsCloseEsc.
  ///
  /// In zh, this message translates to:
  /// **'关闭 (Esc)'**
  String get shortcutsCloseEsc;

  /// No description provided for @shortcutsReviewKeep.
  ///
  /// In zh, this message translates to:
  /// **'判为进球'**
  String get shortcutsReviewKeep;

  /// No description provided for @shortcutsReviewMissed.
  ///
  /// In zh, this message translates to:
  /// **'判定为未进（计入命中率）'**
  String get shortcutsReviewMissed;

  /// No description provided for @shortcutsReviewNonShot.
  ///
  /// In zh, this message translates to:
  /// **'标为非投篮（不算投篮，不删原视频）'**
  String get shortcutsReviewNonShot;

  /// No description provided for @shortcutsReviewSkip.
  ///
  /// In zh, this message translates to:
  /// **'跳过当前片段'**
  String get shortcutsReviewSkip;

  /// No description provided for @shortcutsReviewUndo.
  ///
  /// In zh, this message translates to:
  /// **'撤销上一步操作'**
  String get shortcutsReviewUndo;

  /// No description provided for @shortcutsReviewPointOne.
  ///
  /// In zh, this message translates to:
  /// **'标 1 分（罚球），再按回默认 2 分'**
  String get shortcutsReviewPointOne;

  /// No description provided for @shortcutsReviewPointThree.
  ///
  /// In zh, this message translates to:
  /// **'标 3 分，再按回默认 2 分'**
  String get shortcutsReviewPointThree;

  /// No description provided for @shortcutsReviewPointClear.
  ///
  /// In zh, this message translates to:
  /// **'清除分值（回默认 2 分）'**
  String get shortcutsReviewPointClear;

  /// No description provided for @shortcutsReviewTags.
  ///
  /// In zh, this message translates to:
  /// **'打标签（0 清除）'**
  String get shortcutsReviewTags;

  /// No description provided for @shortcutsReviewShooters.
  ///
  /// In zh, this message translates to:
  /// **'快速归属投篮人（支持未进片段）'**
  String get shortcutsReviewShooters;

  /// No description provided for @shortcutsReviewPlay.
  ///
  /// In zh, this message translates to:
  /// **'播放 / 暂停当前片段'**
  String get shortcutsReviewPlay;

  /// No description provided for @shortcutsReviewPrevNext.
  ///
  /// In zh, this message translates to:
  /// **'切换上一段 / 下一段'**
  String get shortcutsReviewPrevNext;

  /// No description provided for @shortcutsReviewSeek.
  ///
  /// In zh, this message translates to:
  /// **'后退 / 前进 2 秒（加 Shift 微调 0.1 秒）'**
  String get shortcutsReviewSeek;

  /// No description provided for @shortcutsReviewAnnotations.
  ///
  /// In zh, this message translates to:
  /// **'显示 / 隐藏球路标注'**
  String get shortcutsReviewAnnotations;

  /// No description provided for @shortcutsReviewLoop.
  ///
  /// In zh, this message translates to:
  /// **'开关片段循环播放'**
  String get shortcutsReviewLoop;

  /// No description provided for @shortcutsReviewAudio.
  ///
  /// In zh, this message translates to:
  /// **'静音 / 音量 -10% / +10%'**
  String get shortcutsReviewAudio;

  /// No description provided for @shortcutsShooterMove.
  ///
  /// In zh, this message translates to:
  /// **'切换片段'**
  String get shortcutsShooterMove;

  /// No description provided for @shortcutsShooterPlay.
  ///
  /// In zh, this message translates to:
  /// **'播放 / 暂停当前片段'**
  String get shortcutsShooterPlay;

  /// No description provided for @shortcutsShooterOriginal.
  ///
  /// In zh, this message translates to:
  /// **'看原视频'**
  String get shortcutsShooterOriginal;

  /// No description provided for @shortcutsShooterConfirm.
  ///
  /// In zh, this message translates to:
  /// **'按推荐归组'**
  String get shortcutsShooterConfirm;

  /// No description provided for @shortcutsShooterAssign.
  ///
  /// In zh, this message translates to:
  /// **'按分组前的字母键，快速归入第 1–18 个投篮人（A S D F G · Q W E R T · H J K L · Y U I O）'**
  String get shortcutsShooterAssign;

  /// No description provided for @shortcutsShooterNonShot.
  ///
  /// In zh, this message translates to:
  /// **'标为非投篮（不算投篮，不删原视频）'**
  String get shortcutsShooterNonShot;

  /// No description provided for @shortcutsShooterSelectAll.
  ///
  /// In zh, this message translates to:
  /// **'全选当前分组卡片'**
  String get shortcutsShooterSelectAll;

  /// No description provided for @shortcutsShooterUndo.
  ///
  /// In zh, this message translates to:
  /// **'撤销上一步操作'**
  String get shortcutsShooterUndo;

  /// No description provided for @shortcutsShooterClear.
  ///
  /// In zh, this message translates to:
  /// **'清除选择'**
  String get shortcutsShooterClear;

  /// No description provided for @shortcutsPortraitPrevNext.
  ///
  /// In zh, this message translates to:
  /// **'切换上一段 / 下一段'**
  String get shortcutsPortraitPrevNext;

  /// No description provided for @shortcutsPortraitPlay.
  ///
  /// In zh, this message translates to:
  /// **'播放 / 暂停竖屏预览'**
  String get shortcutsPortraitPlay;

  /// No description provided for @shortcutsPortraitKeep.
  ///
  /// In zh, this message translates to:
  /// **'导出这个片段'**
  String get shortcutsPortraitKeep;

  /// No description provided for @shortcutsPortraitExclude.
  ///
  /// In zh, this message translates to:
  /// **'不导出这个片段'**
  String get shortcutsPortraitExclude;

  /// No description provided for @statsTitle.
  ///
  /// In zh, this message translates to:
  /// **'比赛数据'**
  String get statsTitle;

  /// No description provided for @statsByShooter.
  ///
  /// In zh, this message translates to:
  /// **'按投篮人'**
  String get statsByShooter;

  /// No description provided for @statsByTag.
  ///
  /// In zh, this message translates to:
  /// **'按标签'**
  String get statsByTag;

  /// No description provided for @statsExportCsv.
  ///
  /// In zh, this message translates to:
  /// **'导出表格 (CSV)'**
  String get statsExportCsv;

  /// No description provided for @statsCsvTypeLabel.
  ///
  /// In zh, this message translates to:
  /// **'CSV 表格'**
  String get statsCsvTypeLabel;

  /// No description provided for @statsCsvExported.
  ///
  /// In zh, this message translates to:
  /// **'比赛数据已导出'**
  String get statsCsvExported;

  /// No description provided for @statsCsvExportFailed.
  ///
  /// In zh, this message translates to:
  /// **'导出表格失败：{error}'**
  String statsCsvExportFailed(String error);

  /// No description provided for @statsTotalPoints.
  ///
  /// In zh, this message translates to:
  /// **'总得分'**
  String get statsTotalPoints;

  /// No description provided for @statsPointsUnit.
  ///
  /// In zh, this message translates to:
  /// **'分'**
  String get statsPointsUnit;

  /// No description provided for @statsDefaultTwoHint.
  ///
  /// In zh, this message translates to:
  /// **'未标分的球默认算 2 分'**
  String get statsDefaultTwoHint;

  /// No description provided for @statsOverallHitRate.
  ///
  /// In zh, this message translates to:
  /// **'总命中率'**
  String get statsOverallHitRate;

  /// No description provided for @statsEffectiveAttempts.
  ///
  /// In zh, this message translates to:
  /// **'进 {made} / 共 {attempts} 投'**
  String statsEffectiveAttempts(int made, int attempts);

  /// No description provided for @statsFieldGoalRate.
  ///
  /// In zh, this message translates to:
  /// **'两分+三分 {rate}'**
  String statsFieldGoalRate(String rate);

  /// No description provided for @statsShotBreakdown.
  ///
  /// In zh, this message translates to:
  /// **'投篮分布'**
  String get statsShotBreakdown;

  /// No description provided for @statsMadeCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 进球'**
  String statsMadeCount(int count);

  /// No description provided for @statsMissedCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 未进'**
  String statsMissedCount(int count);

  /// No description provided for @statsMissedSplit.
  ///
  /// In zh, this message translates to:
  /// **'手动判没进 {manual} · 系统判没进 {auto}'**
  String statsMissedSplit(int manual, int auto);

  /// No description provided for @statsFreeThrowLabel.
  ///
  /// In zh, this message translates to:
  /// **'罚球 (1分)'**
  String get statsFreeThrowLabel;

  /// No description provided for @statsTwoPointLabel.
  ///
  /// In zh, this message translates to:
  /// **'两分 (默认)'**
  String get statsTwoPointLabel;

  /// No description provided for @statsThreePointLabel.
  ///
  /// In zh, this message translates to:
  /// **'三分 (3分)'**
  String get statsThreePointLabel;

  /// No description provided for @statsTableShooterTitle.
  ///
  /// In zh, this message translates to:
  /// **'按投篮人统计'**
  String get statsTableShooterTitle;

  /// No description provided for @statsTableTagTitle.
  ///
  /// In zh, this message translates to:
  /// **'按标签统计'**
  String get statsTableTagTitle;

  /// No description provided for @statsTableTagNote.
  ///
  /// In zh, this message translates to:
  /// **'多标签片段分别计入各标签，各行不相加汇总'**
  String get statsTableTagNote;

  /// No description provided for @statsColShooter.
  ///
  /// In zh, this message translates to:
  /// **'投篮人'**
  String get statsColShooter;

  /// No description provided for @statsColTag.
  ///
  /// In zh, this message translates to:
  /// **'标签'**
  String get statsColTag;

  /// No description provided for @statsColPoints.
  ///
  /// In zh, this message translates to:
  /// **'得分'**
  String get statsColPoints;

  /// No description provided for @statsColMadeAttempts.
  ///
  /// In zh, this message translates to:
  /// **'命中/出手'**
  String get statsColMadeAttempts;

  /// No description provided for @statsColHitRate.
  ///
  /// In zh, this message translates to:
  /// **'命中率'**
  String get statsColHitRate;

  /// No description provided for @statsColTwoPt.
  ///
  /// In zh, this message translates to:
  /// **'两分'**
  String get statsColTwoPt;

  /// No description provided for @statsColThreePt.
  ///
  /// In zh, this message translates to:
  /// **'三分'**
  String get statsColThreePt;

  /// No description provided for @statsColFreeThrow.
  ///
  /// In zh, this message translates to:
  /// **'罚球'**
  String get statsColFreeThrow;

  /// No description provided for @statsUnassignedShooter.
  ///
  /// In zh, this message translates to:
  /// **'未归属'**
  String get statsUnassignedShooter;

  /// No description provided for @statsUntagged.
  ///
  /// In zh, this message translates to:
  /// **'未标记'**
  String get statsUntagged;

  /// No description provided for @statsTimeBucketsTitle.
  ///
  /// In zh, this message translates to:
  /// **'每 10 分钟进球分布'**
  String get statsTimeBucketsTitle;

  /// No description provided for @statsBucketLabel.
  ///
  /// In zh, this message translates to:
  /// **'{start}–{end} 分'**
  String statsBucketLabel(int start, int end);

  /// No description provided for @statsBucketSegmentLabel.
  ///
  /// In zh, this message translates to:
  /// **'第 {segment} 段 {start}–{end} 分'**
  String statsBucketSegmentLabel(int segment, int start, int end);

  /// No description provided for @statsBucketCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 球'**
  String statsBucketCount(int count);

  /// No description provided for @statsFootnoteWithUnreviewed.
  ///
  /// In zh, this message translates to:
  /// **'{count} 段疑似还没看，暂不算命中率 · 未标分的球默认算 2 分'**
  String statsFootnoteWithUnreviewed(int count);

  /// No description provided for @statsFootnoteDefaultTwo.
  ///
  /// In zh, this message translates to:
  /// **'未标分的球默认算 2 分'**
  String get statsFootnoteDefaultTwo;

  /// No description provided for @statsFootnoteNonShots.
  ///
  /// In zh, this message translates to:
  /// **'未计入 {total} 段非投篮（手动 {manual} · 球没到筐 {auto}）'**
  String statsFootnoteNonShots(int total, int manual, int auto);

  /// No description provided for @mobileReviewHintNonShot.
  ///
  /// In zh, this message translates to:
  /// **'「未进」算投丢、计命中率；不是投篮的片段可点底部「非投篮」标记，不删原视频，随时可在顶栏「非投篮」找回。'**
  String get mobileReviewHintNonShot;

  /// No description provided for @mobileReviewPointsHint.
  ///
  /// In zh, this message translates to:
  /// **'默认 2 分'**
  String get mobileReviewPointsHint;

  /// No description provided for @mobileReviewMoreTitle.
  ///
  /// In zh, this message translates to:
  /// **'片段 #{index} · 更多操作'**
  String mobileReviewMoreTitle(int index);

  /// No description provided for @mobileReviewEditNote.
  ///
  /// In zh, this message translates to:
  /// **'添加或编辑备注'**
  String get mobileReviewEditNote;

  /// No description provided for @mobileReviewMarkNonShotTitle.
  ///
  /// In zh, this message translates to:
  /// **'标为非投篮'**
  String get mobileReviewMarkNonShotTitle;

  /// No description provided for @mobileReviewMarkNonShotDesc.
  ///
  /// In zh, this message translates to:
  /// **'不算入命中率，不删原视频，随时能找回'**
  String get mobileReviewMarkNonShotDesc;

  /// No description provided for @mobileReviewViewNonShots.
  ///
  /// In zh, this message translates to:
  /// **'查看非投篮片段 ({count})'**
  String mobileReviewViewNonShots(int count);

  /// No description provided for @mobileReviewGoRestore.
  ///
  /// In zh, this message translates to:
  /// **'去恢复'**
  String get mobileReviewGoRestore;

  /// No description provided for @mobileReviewRestoreSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'非投篮片段 ({count})'**
  String mobileReviewRestoreSheetTitle(int count);

  /// No description provided for @mobileReviewRestoreSheetDesc.
  ///
  /// In zh, this message translates to:
  /// **'不删原视频，点恢复放回原列表并保留分数'**
  String get mobileReviewRestoreSheetDesc;

  /// No description provided for @mobileReviewRestoreWasStatus.
  ///
  /// In zh, this message translates to:
  /// **'原：{status}'**
  String mobileReviewRestoreWasStatus(String status);

  /// No description provided for @mobileReviewAllNonShotEmpty.
  ///
  /// In zh, this message translates to:
  /// **'当前没有可审核片段'**
  String get mobileReviewAllNonShotEmpty;

  /// No description provided for @mobileReviewAllNonShotDetail.
  ///
  /// In zh, this message translates to:
  /// **'已有 {count} 段标为非投篮，随时可找回。'**
  String mobileReviewAllNonShotDetail(int count);

  /// No description provided for @mobileReviewRestoredAll.
  ///
  /// In zh, this message translates to:
  /// **'已全部恢复'**
  String get mobileReviewRestoredAll;

  /// No description provided for @mobileReviewGoalButton.
  ///
  /// In zh, this message translates to:
  /// **'进球'**
  String get mobileReviewGoalButton;

  /// No description provided for @mobileReviewMarkGoalButton.
  ///
  /// In zh, this message translates to:
  /// **'改判进球'**
  String get mobileReviewMarkGoalButton;

  /// No description provided for @mobileReviewMarkMissedButton.
  ///
  /// In zh, this message translates to:
  /// **'改判未进'**
  String get mobileReviewMarkMissedButton;

  /// No description provided for @mobileReviewRestoreOriginalButton.
  ///
  /// In zh, this message translates to:
  /// **'恢复原状态'**
  String get mobileReviewRestoreOriginalButton;

  /// No description provided for @mobileReviewNonShotEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'还没有非投篮片段'**
  String get mobileReviewNonShotEmptyTitle;

  /// No description provided for @mobileReviewNonShotEmptyDetail.
  ///
  /// In zh, this message translates to:
  /// **'不是投篮的片段可点底部「非投篮」归入这里，不删原视频，随时可恢复。'**
  String get mobileReviewNonShotEmptyDetail;

  /// No description provided for @mobileReviewMissedDone.
  ///
  /// In zh, this message translates to:
  /// **'已判未进'**
  String get mobileReviewMissedDone;

  /// No description provided for @mobileReviewTileManualMissed.
  ///
  /// In zh, this message translates to:
  /// **'手动判没进'**
  String get mobileReviewTileManualMissed;

  /// No description provided for @mobileReviewTileAutoMissed.
  ///
  /// In zh, this message translates to:
  /// **'系统判没进'**
  String get mobileReviewTileAutoMissed;

  /// No description provided for @mobileReviewTileNotNearRim.
  ///
  /// In zh, this message translates to:
  /// **'球没到筐'**
  String get mobileReviewTileNotNearRim;

  /// No description provided for @mobileStatsShareCsv.
  ///
  /// In zh, this message translates to:
  /// **'分享 CSV'**
  String get mobileStatsShareCsv;

  /// No description provided for @mobileStatsEntryAction.
  ///
  /// In zh, this message translates to:
  /// **'查看 / 分享 CSV'**
  String get mobileStatsEntryAction;

  /// No description provided for @mobileStatsEntrySummary.
  ///
  /// In zh, this message translates to:
  /// **'{points} 分 · 命中率 {rate} ({made}/{attempts})'**
  String mobileStatsEntrySummary(
    int points,
    String rate,
    int made,
    int attempts,
  );

  /// No description provided for @mobileStatsEntryEmpty.
  ///
  /// In zh, this message translates to:
  /// **'0 分 · 命中率 —'**
  String get mobileStatsEntryEmpty;

  /// No description provided for @mobileStatsSortedByPoints.
  ///
  /// In zh, this message translates to:
  /// **'按得分排序'**
  String get mobileStatsSortedByPoints;

  /// No description provided for @mobileStatsMissedSplit.
  ///
  /// In zh, this message translates to:
  /// **'手动判没进 {manual} · 系统判没进 {auto}'**
  String mobileStatsMissedSplit(int manual, int auto);

  /// No description provided for @mobileStatsUnreviewedLine.
  ///
  /// In zh, this message translates to:
  /// **'{count} 段疑似还没看，暂不算命中率'**
  String mobileStatsUnreviewedLine(int count);

  /// No description provided for @mobileStatsCsvShareFailed.
  ///
  /// In zh, this message translates to:
  /// **'分享 CSV 失败：{error}'**
  String mobileStatsCsvShareFailed(String error);

  /// No description provided for @mobileStatsTimeBucketsCustom.
  ///
  /// In zh, this message translates to:
  /// **'每 {minutes} 分钟进球分布'**
  String mobileStatsTimeBucketsCustom(int minutes);

  /// No description provided for @mobileExportNonShotExcluded.
  ///
  /// In zh, this message translates to:
  /// **'已自动跳过非投篮片段'**
  String get mobileExportNonShotExcluded;

  /// No description provided for @reviewInspectorEmptyHint.
  ///
  /// In zh, this message translates to:
  /// **'当前筛选下暂无片段，可切换上方页签查看'**
  String get reviewInspectorEmptyHint;

  /// No description provided for @exportTabClips.
  ///
  /// In zh, this message translates to:
  /// **'导出集锦'**
  String get exportTabClips;

  /// No description provided for @exportTabStats.
  ///
  /// In zh, this message translates to:
  /// **'比赛数据'**
  String get exportTabStats;

  /// No description provided for @exportViewFullStats.
  ///
  /// In zh, this message translates to:
  /// **'查看完整统计'**
  String get exportViewFullStats;

  /// No description provided for @exportStatsEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'暂无比赛数据'**
  String get exportStatsEmptyTitle;

  /// No description provided for @exportStatsEmptyBody.
  ///
  /// In zh, this message translates to:
  /// **'分析出片段后，这里会自动统计得分和命中率。'**
  String get exportStatsEmptyBody;

  /// No description provided for @statsShooterUnassignedMissNotice.
  ///
  /// In zh, this message translates to:
  /// **'自动分组默认只认进球，未进暂未归人，所以先不显示个人命中率。'**
  String get statsShooterUnassignedMissNotice;

  /// No description provided for @statsHitRateHelpBody.
  ///
  /// In zh, this message translates to:
  /// **'为什么个人命中率显示 — ？\n自动投篮人分组默认只识别进球，投丢的球还在「未归属」里；只按进球算会满屏 100%，没有参考价值。\n\n想看某位球员的真实命中率，只需两步：\n1. 去审核页「未进」里，把他的投丢片段归到他名下（可用键盘 A–L 快速归人）；\n2. 顺手把不是投篮的片段按删除键标为「非投篮」，算出来的命中率就会更准。'**
  String get statsHitRateHelpBody;

  /// No description provided for @statsHitRateHelpTooltip.
  ///
  /// In zh, this message translates to:
  /// **'为什么显示 — ？'**
  String get statsHitRateHelpTooltip;

  /// No description provided for @statsMadeWithShare.
  ///
  /// In zh, this message translates to:
  /// **'{made} 球 · {share}'**
  String statsMadeWithShare(int made, String share);

  /// No description provided for @statsMadeOnlyZero.
  ///
  /// In zh, this message translates to:
  /// **'0 球'**
  String get statsMadeOnlyZero;

  /// No description provided for @statsHighlightsTitle.
  ///
  /// In zh, this message translates to:
  /// **'本场亮点'**
  String get statsHighlightsTitle;

  /// No description provided for @statsHighlightScoringLeader.
  ///
  /// In zh, this message translates to:
  /// **'得分王'**
  String get statsHighlightScoringLeader;

  /// No description provided for @statsHighlightScoringLeaderDetail.
  ///
  /// In zh, this message translates to:
  /// **'{points} 分（{made} 球，占全场 {share}）'**
  String statsHighlightScoringLeaderDetail(int points, int made, String share);

  /// No description provided for @statsHighlightLongestStreak.
  ///
  /// In zh, this message translates to:
  /// **'全场最长连进'**
  String get statsHighlightLongestStreak;

  /// No description provided for @statsHighlightStreakValue.
  ///
  /// In zh, this message translates to:
  /// **'最高连进 {count} 球'**
  String statsHighlightStreakValue(int count);

  /// No description provided for @statsHighlightStreakSegment.
  ///
  /// In zh, this message translates to:
  /// **'第 {segment} 段 {range}'**
  String statsHighlightStreakSegment(int segment, String range);

  /// No description provided for @statsHighlightHottestPeriod.
  ///
  /// In zh, this message translates to:
  /// **'火力最旺时段'**
  String get statsHighlightHottestPeriod;

  /// No description provided for @statsHighlightPeriodValue.
  ///
  /// In zh, this message translates to:
  /// **'{period} · {count} 球'**
  String statsHighlightPeriodValue(String period, int count);

  /// No description provided for @statsHighlightThreePointLeader.
  ///
  /// In zh, this message translates to:
  /// **'三分王'**
  String get statsHighlightThreePointLeader;

  /// No description provided for @statsHighlightThreePointValue.
  ///
  /// In zh, this message translates to:
  /// **'{name} · {made} 记三分'**
  String statsHighlightThreePointValue(String name, int made);

  /// No description provided for @statsHighlightFreeThrowLeader.
  ///
  /// In zh, this message translates to:
  /// **'罚球王'**
  String get statsHighlightFreeThrowLeader;

  /// No description provided for @statsHighlightFreeThrowValue.
  ///
  /// In zh, this message translates to:
  /// **'{name} · {made} 记罚球'**
  String statsHighlightFreeThrowValue(String name, int made);

  /// No description provided for @statsHighlightScoringMix.
  ///
  /// In zh, this message translates to:
  /// **'得分构成'**
  String get statsHighlightScoringMix;

  /// No description provided for @statsHighlightScoringMixValue.
  ///
  /// In zh, this message translates to:
  /// **'两分 {twoShare} · 三分 {threeShare} · 罚球 {ftShare}'**
  String statsHighlightScoringMixValue(
    String twoShare,
    String threeShare,
    String ftShare,
  );

  /// No description provided for @projectTotalClips.
  ///
  /// In zh, this message translates to:
  /// **'全部片段'**
  String get projectTotalClips;

  /// No description provided for @projectExportReadyClips.
  ///
  /// In zh, this message translates to:
  /// **'待导出片段'**
  String get projectExportReadyClips;

  /// No description provided for @homeStatusUncounted.
  ///
  /// In zh, this message translates to:
  /// **'未统计'**
  String get homeStatusUncounted;

  /// No description provided for @privacyNote.
  ///
  /// In zh, this message translates to:
  /// **'隐私说明'**
  String get privacyNote;

  /// No description provided for @mobileStatsShowOtherRows.
  ///
  /// In zh, this message translates to:
  /// **'展开其余 {count} 行'**
  String mobileStatsShowOtherRows(int count);

  /// No description provided for @mobileStatsCollapseRows.
  ///
  /// In zh, this message translates to:
  /// **'收起'**
  String get mobileStatsCollapseRows;

  /// No description provided for @mobileReviewPlaybackAssist.
  ///
  /// In zh, this message translates to:
  /// **'播放辅助'**
  String get mobileReviewPlaybackAssist;

  /// No description provided for @mobileReviewAutoReplay.
  ///
  /// In zh, this message translates to:
  /// **'自动重播'**
  String get mobileReviewAutoReplay;

  /// No description provided for @mobileReviewShowTrajectory.
  ///
  /// In zh, this message translates to:
  /// **'显示轨迹'**
  String get mobileReviewShowTrajectory;

  /// No description provided for @mobileExportClipsDetail.
  ///
  /// In zh, this message translates to:
  /// **'每个片段分别保存'**
  String get mobileExportClipsDetail;

  /// No description provided for @mobileExportMergedDetail.
  ///
  /// In zh, this message translates to:
  /// **'按时间拼成一条集锦'**
  String get mobileExportMergedDetail;

  /// No description provided for @mobileExportLabelsDetail.
  ///
  /// In zh, this message translates to:
  /// **'每个标签分别生成视频'**
  String get mobileExportLabelsDetail;

  /// No description provided for @mobileExportOmittedClips.
  ///
  /// In zh, this message translates to:
  /// **'不导出 {count} 段'**
  String mobileExportOmittedClips(int count);

  /// No description provided for @mobileStatsHighlightTopTag.
  ///
  /// In zh, this message translates to:
  /// **'最高分标签'**
  String get mobileStatsHighlightTopTag;

  /// No description provided for @mobileStatsHighlightTopTagValue.
  ///
  /// In zh, this message translates to:
  /// **'{name} · {points} 分 · {made} 球'**
  String mobileStatsHighlightTopTagValue(String name, int points, int made);

  /// No description provided for @mobileStatsHighlightPrimaryScoring.
  ///
  /// In zh, this message translates to:
  /// **'主要得分方式'**
  String get mobileStatsHighlightPrimaryScoring;

  /// No description provided for @mobileStatsHighlightPrimaryScoringValue.
  ///
  /// In zh, this message translates to:
  /// **'{category} · {points} 分（占 {share}）'**
  String mobileStatsHighlightPrimaryScoringValue(
    String category,
    int points,
    String share,
  );

  /// No description provided for @mobileExportOriginalShortDesc.
  ///
  /// In zh, this message translates to:
  /// **'不裁切，比竖屏快'**
  String get mobileExportOriginalShortDesc;

  /// No description provided for @mobileExportPortraitShortDesc.
  ///
  /// In zh, this message translates to:
  /// **'逐帧重编，较慢耗电'**
  String get mobileExportPortraitShortDesc;

  /// No description provided for @mobileExportPortraitDesktopTip.
  ///
  /// In zh, this message translates to:
  /// **'整场长片、投篮人自动分组与竖屏跟球，推荐用 BHE 电脑版（大屏快捷键审球、导出更快）'**
  String get mobileExportPortraitDesktopTip;

  /// No description provided for @mobileDesktopLearnMore.
  ///
  /// In zh, this message translates to:
  /// **'了解电脑版'**
  String get mobileDesktopLearnMore;

  /// No description provided for @mobileDesktopMenuEntry.
  ///
  /// In zh, this message translates to:
  /// **'电脑版更高效'**
  String get mobileDesktopMenuEntry;

  /// No description provided for @mobileProjectListDesktopTip.
  ///
  /// In zh, this message translates to:
  /// **'整场长片或竖屏跟球，用 BHE 电脑版审球导出更快'**
  String get mobileProjectListDesktopTip;

  /// No description provided for @mobileDesktopSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'BHE 电脑版'**
  String get mobileDesktopSheetTitle;

  /// No description provided for @mobileDesktopSheetSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'手机适合随手剪单场；整场长片和精细整理，用 Mac / Windows 电脑版更省时间。'**
  String get mobileDesktopSheetSubtitle;

  /// No description provided for @mobileDesktopBenefitReviewTitle.
  ///
  /// In zh, this message translates to:
  /// **'大屏快捷键连审'**
  String get mobileDesktopBenefitReviewTitle;

  /// No description provided for @mobileDesktopBenefitReviewBody.
  ///
  /// In zh, this message translates to:
  /// **'左右切段、一键判球，几百段几分钟审完。'**
  String get mobileDesktopBenefitReviewBody;

  /// No description provided for @mobileDesktopBenefitShootersTitle.
  ///
  /// In zh, this message translates to:
  /// **'投篮人自动分组'**
  String get mobileDesktopBenefitShootersTitle;

  /// No description provided for @mobileDesktopBenefitShootersBody.
  ///
  /// In zh, this message translates to:
  /// **'自动区分同场球员，按人整理进球与数据。'**
  String get mobileDesktopBenefitShootersBody;

  /// No description provided for @mobileDesktopBenefitExportTitle.
  ///
  /// In zh, this message translates to:
  /// **'竖屏全程跟球与更快导出'**
  String get mobileDesktopBenefitExportTitle;

  /// No description provided for @mobileDesktopBenefitExportBody.
  ///
  /// In zh, this message translates to:
  /// **'电脑算力顺滑裁切 9:16，批量导出不发烫。'**
  String get mobileDesktopBenefitExportBody;

  /// No description provided for @mobileDesktopStoreGuide.
  ///
  /// In zh, this message translates to:
  /// **'可在 Mac App Store 或电脑端搜索 BHE'**
  String get mobileDesktopStoreGuide;

  /// No description provided for @mobileDesktopOfficialSiteLabel.
  ///
  /// In zh, this message translates to:
  /// **'电脑版官网'**
  String get mobileDesktopOfficialSiteLabel;

  /// No description provided for @mobileDesktopCopyUrl.
  ///
  /// In zh, this message translates to:
  /// **'复制官网地址'**
  String get mobileDesktopCopyUrl;

  /// No description provided for @mobileDesktopUrlCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制官网地址'**
  String get mobileDesktopUrlCopied;

  /// No description provided for @shooterRememberOption.
  ///
  /// In zh, this message translates to:
  /// **'保存到常用名单'**
  String get shooterRememberOption;

  /// No description provided for @shooterReferencePickHint.
  ///
  /// In zh, this message translates to:
  /// **'确认并选择 1–2 张清晰出手参考照'**
  String get shooterReferencePickHint;

  /// No description provided for @shooterReferenceCount.
  ///
  /// In zh, this message translates to:
  /// **'已有 {count} 张参考照'**
  String shooterReferenceCount(int count);

  /// No description provided for @shooterNoReference.
  ///
  /// In zh, this message translates to:
  /// **'仅姓名，暂无照片'**
  String get shooterNoReference;

  /// No description provided for @shooterRosterNameConflict.
  ///
  /// In zh, this message translates to:
  /// **'该名单已有同名球友，请修改姓名或明确选择已有球友。'**
  String get shooterRosterNameConflict;

  /// No description provided for @shooterDeleteReference.
  ///
  /// In zh, this message translates to:
  /// **'删除这张参考照'**
  String get shooterDeleteReference;

  /// No description provided for @shooterPrepareRosterMembers.
  ///
  /// In zh, this message translates to:
  /// **'当前常用球友：{names}'**
  String shooterPrepareRosterMembers(String names);

  /// No description provided for @shooterPrepareRosterReady.
  ///
  /// In zh, this message translates to:
  /// **'{count} 位球友已有参考照；下次同球衣出场更容易自动认出。'**
  String shooterPrepareRosterReady(int count);

  /// No description provided for @shooterPrepareRosterEmpty.
  ///
  /// In zh, this message translates to:
  /// **'当前常用球友名单还没有参考照。'**
  String get shooterPrepareRosterEmpty;

  /// No description provided for @shooterRememberCreateMember.
  ///
  /// In zh, this message translates to:
  /// **'新建常用球友'**
  String get shooterRememberCreateMember;

  /// No description provided for @shooterReferencePhotoLabel.
  ///
  /// In zh, this message translates to:
  /// **'参考照片 {index}'**
  String shooterReferencePhotoLabel(int index);

  /// No description provided for @shooterRosterHelp.
  ///
  /// In zh, this message translates to:
  /// **'选择本场名单用于跨场认人；改名时勾选「保存到常用名单」保存参考照，新场或点「重新分组」时才会按参考照自动匹配。切名单不会覆盖已手动分配的片段。'**
  String get shooterRosterHelp;

  /// No description provided for @shooterRosterHasReferences.
  ///
  /// In zh, this message translates to:
  /// **'已有参考照'**
  String get shooterRosterHasReferences;

  /// No description provided for @shooterRosterNoReferences.
  ///
  /// In zh, this message translates to:
  /// **'暂无参考照'**
  String get shooterRosterNoReferences;

  /// No description provided for @reviewShooterGuide.
  ///
  /// In zh, this message translates to:
  /// **'点「换人」，或直接按键盘字母键（键位见「换人」列表），就能给片段标投篮人，不必先识别，也不必先选名单。跑过自动识别后，系统会按这场的衣着提示还有哪些片段很像，可勾选核对后一键归入；想把球友存进常用名单并保存参考照，请到「查看分组」里改名并勾选「保存到常用名单」。'**
  String get reviewShooterGuide;

  /// No description provided for @reviewFilterGuide.
  ///
  /// In zh, this message translates to:
  /// **'可在进球、疑似、未进、非投篮和全部之间切换；全部含所有状态。三种判定可直接互切，默认只导出进球。'**
  String get reviewFilterGuide;

  /// No description provided for @reviewShortcutsGuide.
  ///
  /// In zh, this message translates to:
  /// **'C 判进球，X 判未进，V 判非投篮；Shift+P 看进筐前后，Shift+F 看完整出手。标签用 1–9，投篮人用左手单键 A–G / Q–T / H–L / Y–O，B 清除当前投篮人归属。'**
  String get reviewShortcutsGuide;

  /// No description provided for @exportModeGuide.
  ///
  /// In zh, this message translates to:
  /// **'可合并成一个视频，或每个片段单独导出；打过标签时也可按标签各出一个。分好投篮人后，还能选择每人各出一个视频。'**
  String get exportModeGuide;

  /// No description provided for @exportPortraitGuide.
  ///
  /// In zh, this message translates to:
  /// **'默认横屏保留完整视野；切换到「竖屏 9:16」会自动跟球居中，适合手机短视频，也可先预览再微调画面。'**
  String get exportPortraitGuide;

  /// No description provided for @filmingGuideButton.
  ///
  /// In zh, this message translates to:
  /// **'拍摄指南'**
  String get filmingGuideButton;

  /// No description provided for @filmingGuideMenu.
  ///
  /// In zh, this message translates to:
  /// **'怎么拍更准？'**
  String get filmingGuideMenu;

  /// No description provided for @shooterNewRoster.
  ///
  /// In zh, this message translates to:
  /// **'+ 新建名单'**
  String get shooterNewRoster;

  /// No description provided for @shooterNewRosterName.
  ///
  /// In zh, this message translates to:
  /// **'名单名称'**
  String get shooterNewRosterName;

  /// No description provided for @shooterSaveNamedAsRoster.
  ///
  /// In zh, this message translates to:
  /// **'把本场已命名球友存为名单'**
  String get shooterSaveNamedAsRoster;

  /// No description provided for @shooterSaveCurrentAsRoster.
  ///
  /// In zh, this message translates to:
  /// **'存为常用名单'**
  String get shooterSaveCurrentAsRoster;

  /// No description provided for @shooterRosterSavedNamed.
  ///
  /// In zh, this message translates to:
  /// **'已存为「{name}」，本场已命名球友都在里面了。'**
  String shooterRosterSavedNamed(String name);

  /// No description provided for @shooterNameHint.
  ///
  /// In zh, this message translates to:
  /// **'输入球友名字...'**
  String get shooterNameHint;

  /// No description provided for @shooterShirtBlack.
  ///
  /// In zh, this message translates to:
  /// **'黑衣 {n}'**
  String shooterShirtBlack(int n);

  /// No description provided for @shooterShirtWhite.
  ///
  /// In zh, this message translates to:
  /// **'白衣 {n}'**
  String shooterShirtWhite(int n);

  /// No description provided for @shooterShirtGray.
  ///
  /// In zh, this message translates to:
  /// **'灰衣 {n}'**
  String shooterShirtGray(int n);

  /// No description provided for @shooterShirtRed.
  ///
  /// In zh, this message translates to:
  /// **'红衣 {n}'**
  String shooterShirtRed(int n);

  /// No description provided for @shooterShirtOrange.
  ///
  /// In zh, this message translates to:
  /// **'橙衣 {n}'**
  String shooterShirtOrange(int n);

  /// No description provided for @shooterShirtYellow.
  ///
  /// In zh, this message translates to:
  /// **'黄衣 {n}'**
  String shooterShirtYellow(int n);

  /// No description provided for @shooterShirtGreen.
  ///
  /// In zh, this message translates to:
  /// **'绿衣 {n}'**
  String shooterShirtGreen(int n);

  /// No description provided for @shooterShirtBlue.
  ///
  /// In zh, this message translates to:
  /// **'蓝衣 {n}'**
  String shooterShirtBlue(int n);

  /// No description provided for @shooterShirtPurple.
  ///
  /// In zh, this message translates to:
  /// **'紫衣 {n}'**
  String shooterShirtPurple(int n);

  /// No description provided for @shooterRosterCreateError.
  ///
  /// In zh, this message translates to:
  /// **'名单名称不能为空或已存在，请修改后重试。'**
  String get shooterRosterCreateError;

  /// No description provided for @shooterNoRosterGuide.
  ///
  /// In zh, this message translates to:
  /// **'选定或新建常用名单后，可跨场复用名字和快捷键。'**
  String get shooterNoRosterGuide;

  /// No description provided for @shooterOpenRoster.
  ///
  /// In zh, this message translates to:
  /// **'打开本场名单'**
  String get shooterOpenRoster;

  /// No description provided for @shooterAutoStart.
  ///
  /// In zh, this message translates to:
  /// **'自动识别'**
  String get shooterAutoStart;

  /// No description provided for @shooterAutoGoals.
  ///
  /// In zh, this message translates to:
  /// **'自动识别（仅进球）'**
  String get shooterAutoGoals;

  /// No description provided for @shooterManual.
  ///
  /// In zh, this message translates to:
  /// **'手动标人'**
  String get shooterManual;

  /// No description provided for @shooterAutoGoalsHint.
  ///
  /// In zh, this message translates to:
  /// **'默认识别进球和疑似前面（自动跳过可能没进）；也可以不识别，直接点「换人」手动标人。'**
  String get shooterAutoGoalsHint;

  /// No description provided for @shooterManualHint.
  ///
  /// In zh, this message translates to:
  /// **'选定或新建名单后即可手动标人，无需等待自动识别。'**
  String get shooterManualHint;

  /// No description provided for @shooterAutoIncludeSuspect.
  ///
  /// In zh, this message translates to:
  /// **'包含疑似片段（跳过可能没进）'**
  String get shooterAutoIncludeSuspect;

  /// No description provided for @shooterAutoSupplement.
  ///
  /// In zh, this message translates to:
  /// **'有新增片段后，点右侧 ⋯ →「重新识别投篮人」补识别'**
  String get shooterAutoSupplement;

  /// No description provided for @shooterFoldSmallGroups.
  ///
  /// In zh, this message translates to:
  /// **'折叠零散'**
  String get shooterFoldSmallGroups;

  /// No description provided for @shooterAcceptSuggestion.
  ///
  /// In zh, this message translates to:
  /// **'可能是 {name}？点此采纳'**
  String shooterAcceptSuggestion(String name);

  /// No description provided for @shooterGuideManualAuto.
  ///
  /// In zh, this message translates to:
  /// **'默认识别进球和疑似前面（跳过可能没进），也可以不识别，直接点「换人」或按字母键手动标人。'**
  String get shooterGuideManualAuto;

  /// No description provided for @shooterNoReferenceAvailable.
  ///
  /// In zh, this message translates to:
  /// **'本组没有可用出手参考照。请先选有清晰出手画面的片段，或取消勾选仅改名。'**
  String get shooterNoReferenceAvailable;

  /// No description provided for @shooterLikeBoth.
  ///
  /// In zh, this message translates to:
  /// **'发现 {groups} 个未命名分组、{clips} 段待辨认很像 {name}'**
  String shooterLikeBoth(int groups, int clips, String name);

  /// No description provided for @shooterLikeGroupsOnly.
  ///
  /// In zh, this message translates to:
  /// **'发现 {groups} 个未命名分组（共 {total} 段）很像 {name}'**
  String shooterLikeGroupsOnly(int groups, int total, String name);

  /// No description provided for @shooterLikeClipsOnly.
  ///
  /// In zh, this message translates to:
  /// **'发现 {clips} 段待辨认很像 {name}'**
  String shooterLikeClipsOnly(int clips, String name);

  /// No description provided for @shooterLikeMore.
  ///
  /// In zh, this message translates to:
  /// **'另有 {count} 位'**
  String shooterLikeMore(int count);

  /// No description provided for @shooterLikeReview.
  ///
  /// In zh, this message translates to:
  /// **'查看并一键归入'**
  String get shooterLikeReview;

  /// No description provided for @shooterLikeCollapse.
  ///
  /// In zh, this message translates to:
  /// **'收起'**
  String get shooterLikeCollapse;

  /// No description provided for @shooterLikeDismiss.
  ///
  /// In zh, this message translates to:
  /// **'先不处理'**
  String get shooterLikeDismiss;

  /// No description provided for @shooterLikePersonTitle.
  ///
  /// In zh, this message translates to:
  /// **'很像 {name}'**
  String shooterLikePersonTitle(String name);

  /// No description provided for @shooterLikeGroupTile.
  ///
  /// In zh, this message translates to:
  /// **'未命名分组 · {count} 段'**
  String shooterLikeGroupTile(int count);

  /// No description provided for @shooterLikeAssign.
  ///
  /// In zh, this message translates to:
  /// **'归入 {name}（{count}）'**
  String shooterLikeAssign(String name, int count);

  /// No description provided for @shooterLikeSelectAll.
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get shooterLikeSelectAll;

  /// No description provided for @shooterLikeClear.
  ///
  /// In zh, this message translates to:
  /// **'全不选'**
  String get shooterLikeClear;

  /// No description provided for @shooterLikeUncheckHint.
  ///
  /// In zh, this message translates to:
  /// **'认错的项可取消勾选，其余一键归入；可撤销。'**
  String get shooterLikeUncheckHint;

  /// No description provided for @shooterLikeReviewHint.
  ///
  /// In zh, this message translates to:
  /// **'还有 {count} 段待辨认很像 {name}'**
  String shooterLikeReviewHint(int count, String name);

  /// No description provided for @shooterLikeReviewAction.
  ///
  /// In zh, this message translates to:
  /// **'查看归入'**
  String get shooterLikeReviewAction;

  /// No description provided for @shooterZoomTooltip.
  ///
  /// In zh, this message translates to:
  /// **'放大看投篮人'**
  String get shooterZoomTooltip;

  /// No description provided for @shooterQuickAssign.
  ///
  /// In zh, this message translates to:
  /// **'归给'**
  String get shooterQuickAssign;

  /// No description provided for @shooterQuickAssignTip.
  ///
  /// In zh, this message translates to:
  /// **'把选中的片段归给 {name}'**
  String shooterQuickAssignTip(String name);

  /// No description provided for @shooterRosterHiddenHint.
  ///
  /// In zh, this message translates to:
  /// **'名单里还有 {count} 位常客暂无片段，选中片段后可直接归给他们。'**
  String shooterRosterHiddenHint(int count);

  /// No description provided for @shooterRosterRegulars.
  ///
  /// In zh, this message translates to:
  /// **'名单常客'**
  String get shooterRosterRegulars;

  /// No description provided for @shooterCreateGroupRegulars.
  ///
  /// In zh, this message translates to:
  /// **'或直接选名单里的球友'**
  String get shooterCreateGroupRegulars;

  /// No description provided for @shooterRosterChipTip.
  ///
  /// In zh, this message translates to:
  /// **'切换本场名单'**
  String get shooterRosterChipTip;

  /// No description provided for @shooterRosterSyncLabel.
  ///
  /// In zh, this message translates to:
  /// **'补进名单 · {count}'**
  String shooterRosterSyncLabel(int count);

  /// No description provided for @shooterRosterSyncTip.
  ///
  /// In zh, this message translates to:
  /// **'把本场 {count} 位新球友补进「{roster}」'**
  String shooterRosterSyncTip(int count, String roster);

  /// No description provided for @shooterRosterSynced.
  ///
  /// In zh, this message translates to:
  /// **'已把 {count} 位新球友补进「{roster}」，名单原有成员不变。'**
  String shooterRosterSynced(int count, String roster);

  /// No description provided for @shooterRosterSwitchedManual.
  ///
  /// In zh, this message translates to:
  /// **'已切换为「{name}」。现在就能按键盘字母键（如 A、S、D）给片段标人，不必先识别。'**
  String shooterRosterSwitchedManual(String name);

  /// No description provided for @shooterRosterSwitchedKeep.
  ///
  /// In zh, this message translates to:
  /// **'已切换为「{name}」。手动标好的片段已保留，原先自动认出的名字已清空；想按新名单自动匹配，请点「重新识别投篮人」。'**
  String shooterRosterSwitchedKeep(String name);

  /// No description provided for @shooterKeptKeysHint.
  ///
  /// In zh, this message translates to:
  /// **'未出场常客保留键位：{keys}'**
  String shooterKeptKeysHint(String keys);

  /// No description provided for @shooterKeptKeysSeparator.
  ///
  /// In zh, this message translates to:
  /// **'、'**
  String get shooterKeptKeysSeparator;

  /// No description provided for @shooterRosterDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'本场球友名单'**
  String get shooterRosterDialogTitle;

  /// No description provided for @shooterRosterDialogSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'选好名单后，常客固定快捷键直接生效；存过参考照的球友，新场会自动优先匹配'**
  String get shooterRosterDialogSubtitle;

  /// No description provided for @shooterRosterSearchPlaceholder.
  ///
  /// In zh, this message translates to:
  /// **'搜名单名或球友名字...'**
  String get shooterRosterSearchPlaceholder;

  /// No description provided for @shooterRosterSavedSection.
  ///
  /// In zh, this message translates to:
  /// **'常用名单'**
  String get shooterRosterSavedSection;

  /// No description provided for @shooterRosterCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个'**
  String shooterRosterCount(int count);

  /// No description provided for @shooterRosterActiveBadge.
  ///
  /// In zh, this message translates to:
  /// **'本场在用'**
  String get shooterRosterActiveBadge;

  /// No description provided for @shooterRosterMetaWithRefs.
  ///
  /// In zh, this message translates to:
  /// **'{count} 位球友 · {refs} 人有参考照'**
  String shooterRosterMetaWithRefs(int count, int refs);

  /// No description provided for @shooterRosterMetaNoRefs.
  ///
  /// In zh, this message translates to:
  /// **'{count} 位球友 · 暂无参考照'**
  String shooterRosterMetaNoRefs(int count);

  /// No description provided for @shooterRosterSearchEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没搜到匹配的名单或球友'**
  String get shooterRosterSearchEmpty;

  /// No description provided for @shooterRosterNoneTitle.
  ///
  /// In zh, this message translates to:
  /// **'本场不用名单'**
  String get shooterRosterNoneTitle;

  /// No description provided for @shooterRosterNoneMeta.
  ///
  /// In zh, this message translates to:
  /// **'仅按本场临时名字分组'**
  String get shooterRosterNoneMeta;

  /// No description provided for @shooterRosterNewButton.
  ///
  /// In zh, this message translates to:
  /// **'+ 新建常用名单'**
  String get shooterRosterNewButton;

  /// No description provided for @shooterRosterCreateEmpty.
  ///
  /// In zh, this message translates to:
  /// **'新建空白名单'**
  String get shooterRosterCreateEmpty;

  /// No description provided for @shooterRosterDetailCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 位常客 · {refs} 人有参考照'**
  String shooterRosterDetailCount(int count, int refs);

  /// No description provided for @shooterRosterManage.
  ///
  /// In zh, this message translates to:
  /// **'管理'**
  String get shooterRosterManage;

  /// No description provided for @shooterRosterRename.
  ///
  /// In zh, this message translates to:
  /// **'重命名名单'**
  String get shooterRosterRename;

  /// No description provided for @shooterRosterDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除名单'**
  String get shooterRosterDelete;

  /// No description provided for @shooterRosterDeleteBody.
  ///
  /// In zh, this message translates to:
  /// **'删除「{name}」后，该名单及已存参考照将被移除；本场已经手动标好的片段不会改动。'**
  String shooterRosterDeleteBody(String name);

  /// No description provided for @shooterRosterUnsyncedBanner.
  ///
  /// In zh, this message translates to:
  /// **'本场有 {count} 位已命名球友还没收进「{name}」'**
  String shooterRosterUnsyncedBanner(int count, String name);

  /// No description provided for @shooterRosterSyncOneClick.
  ///
  /// In zh, this message translates to:
  /// **'一键补进名单'**
  String get shooterRosterSyncOneClick;

  /// No description provided for @shooterRosterRemoveMember.
  ///
  /// In zh, this message translates to:
  /// **'从名单移出'**
  String get shooterRosterRemoveMember;

  /// No description provided for @shooterRosterMembersEmpty.
  ///
  /// In zh, this message translates to:
  /// **'名单里还没有球友，可在下方直接添加'**
  String get shooterRosterMembersEmpty;

  /// No description provided for @shooterRosterAddPlaceholder.
  ///
  /// In zh, this message translates to:
  /// **'输入球友名字直接添加到「{name}」...'**
  String shooterRosterAddPlaceholder(String name);

  /// No description provided for @shooterRosterAddButton.
  ///
  /// In zh, this message translates to:
  /// **'+ 加人'**
  String get shooterRosterAddButton;

  /// No description provided for @shooterRosterDuplicateMember.
  ///
  /// In zh, this message translates to:
  /// **'「{name}」已经在这个名单里了'**
  String shooterRosterDuplicateMember(String name);

  /// No description provided for @shooterRosterNoneDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'本场不用常用名单'**
  String get shooterRosterNoneDetailTitle;

  /// No description provided for @shooterRosterNoneLead.
  ///
  /// In zh, this message translates to:
  /// **'适合偶尔拍一场陌生球局'**
  String get shooterRosterNoneLead;

  /// No description provided for @shooterRosterNoneBody1.
  ///
  /// In zh, this message translates to:
  /// **'只记录你在这场里起的名字，不会套用任何常客快捷键，也不会把这场的人写进常用名单。'**
  String get shooterRosterNoneBody1;

  /// No description provided for @shooterRosterNoneBody2.
  ///
  /// In zh, this message translates to:
  /// **'如果这场球友以后还会一起打，随时可以把他们存成新名单。'**
  String get shooterRosterNoneBody2;

  /// No description provided for @shooterRosterFooterTip.
  ///
  /// In zh, this message translates to:
  /// **'切换名单不会改动你已经手动标好的片段'**
  String get shooterRosterFooterTip;

  /// No description provided for @shooterRosterSwitchTo.
  ///
  /// In zh, this message translates to:
  /// **'切换到「{name}」'**
  String shooterRosterSwitchTo(String name);

  /// No description provided for @shooterRosterClearSelection.
  ///
  /// In zh, this message translates to:
  /// **'本场不套用名单'**
  String get shooterRosterClearSelection;

  /// No description provided for @shooterRosterDone.
  ///
  /// In zh, this message translates to:
  /// **'完成'**
  String get shooterRosterDone;

  /// No description provided for @shooterZeroRegularsToggle.
  ///
  /// In zh, this message translates to:
  /// **'未出场常客（{count} 位）'**
  String shooterZeroRegularsToggle(int count);

  /// No description provided for @shooterRerunFull.
  ///
  /// In zh, this message translates to:
  /// **'全部重新识别'**
  String get shooterRerunFull;

  /// No description provided for @shooterRerunFullImpact.
  ///
  /// In zh, this message translates to:
  /// **'会跳过旧缓存，用新版引擎重新提取所有片段并自动分组；你手动标好的人和片段都会保留。'**
  String get shooterRerunFullImpact;

  /// No description provided for @shooterErrNoCandidates.
  ///
  /// In zh, this message translates to:
  /// **'当前项目还没有可识别的进球或疑似片段，请先完成检测或手动添加片段。'**
  String get shooterErrNoCandidates;

  /// No description provided for @shooterErrSourcesFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法读取原视频，请检查视频文件是否已移动或删除。'**
  String get shooterErrSourcesFailed;

  /// No description provided for @shooterErrInterrupted.
  ///
  /// In zh, this message translates to:
  /// **'上次识别已中断，可点重试继续。'**
  String get shooterErrInterrupted;

  /// No description provided for @shooterSectionPending.
  ///
  /// In zh, this message translates to:
  /// **'待处理'**
  String get shooterSectionPending;

  /// No description provided for @shooterSectionRoster.
  ///
  /// In zh, this message translates to:
  /// **'常客名单 · {name}'**
  String shooterSectionRoster(String name);

  /// No description provided for @shooterSectionReorderHint.
  ///
  /// In zh, this message translates to:
  /// **'拖动调序'**
  String get shooterSectionReorderHint;

  /// No description provided for @shooterSectionNamed.
  ///
  /// In zh, this message translates to:
  /// **'已命名球友'**
  String get shooterSectionNamed;

  /// No description provided for @shooterSectionGuests.
  ///
  /// In zh, this message translates to:
  /// **'本场其他球友'**
  String get shooterSectionGuests;

  /// No description provided for @shooterSectionGuestsHint.
  ///
  /// In zh, this message translates to:
  /// **'自动补键'**
  String get shooterSectionGuestsHint;

  /// No description provided for @shooterSectionUnnamed.
  ///
  /// In zh, this message translates to:
  /// **'未命名分组'**
  String get shooterSectionUnnamed;

  /// No description provided for @shooterMergeRenameTitle.
  ///
  /// In zh, this message translates to:
  /// **'合并到已有的「{name}」？'**
  String shooterMergeRenameTitle(String name);

  /// No description provided for @shooterMergeRenameBody.
  ///
  /// In zh, this message translates to:
  /// **'已经有一位叫「{name}」的球友。合并后，当前分组的 {count} 段会归到「{name}」名下，这个分组不再单独保留。'**
  String shooterMergeRenameBody(int count, String name);

  /// No description provided for @shooterMergeAction.
  ///
  /// In zh, this message translates to:
  /// **'合并'**
  String get shooterMergeAction;

  /// No description provided for @shooterRerunConfirm.
  ///
  /// In zh, this message translates to:
  /// **'重新识别投篮人'**
  String get shooterRerunConfirm;

  /// No description provided for @shooterExportPendingSkipped.
  ///
  /// In zh, this message translates to:
  /// **'另有 {count} 段待辨认，不会导出'**
  String shooterExportPendingSkipped(int count);

  /// No description provided for @shooterExportOrganize.
  ///
  /// In zh, this message translates to:
  /// **'去整理'**
  String get shooterExportOrganize;

  /// No description provided for @shooterRosterEmptyList.
  ///
  /// In zh, this message translates to:
  /// **'还没有常用名单。点下方「+ 新建常用名单」，把常一起打球的朋友存下来，下次直接用。'**
  String get shooterRosterEmptyList;

  /// No description provided for @shooterRosterRemoveMemberTitle.
  ///
  /// In zh, this message translates to:
  /// **'把「{name}」移出名单？'**
  String shooterRosterRemoveMemberTitle(String name);

  /// No description provided for @shooterRosterRemoveMemberBody.
  ///
  /// In zh, this message translates to:
  /// **'跨场参考照将一并删除；本场已标的片段仍保留。'**
  String get shooterRosterRemoveMemberBody;

  /// No description provided for @shooterRosterRemoveAction.
  ///
  /// In zh, this message translates to:
  /// **'移出'**
  String get shooterRosterRemoveAction;

  /// No description provided for @shooterDeleteReferenceTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除这张参考照？'**
  String get shooterDeleteReferenceTitle;

  /// No description provided for @shooterDeleteReferenceBody.
  ///
  /// In zh, this message translates to:
  /// **'参考照跨场共用，删除后之后的比赛不再用它自动认人；本场已标的片段仍保留。'**
  String get shooterDeleteReferenceBody;

  /// No description provided for @shooterDeleteAction.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get shooterDeleteAction;

  /// No description provided for @shooterCancelledKeep.
  ///
  /// In zh, this message translates to:
  /// **'识别已取消，之前的分组仍保留'**
  String get shooterCancelledKeep;

  /// No description provided for @shooterRosterChipNamed.
  ///
  /// In zh, this message translates to:
  /// **'名单 · {name}'**
  String shooterRosterChipNamed(String name);

  /// No description provided for @shooterRosterChipEmpty.
  ///
  /// In zh, this message translates to:
  /// **'选名单'**
  String get shooterRosterChipEmpty;

  /// No description provided for @projectDetails.
  ///
  /// In zh, this message translates to:
  /// **'项目详情'**
  String get projectDetails;

  /// No description provided for @openSourceVideoLocation.
  ///
  /// In zh, this message translates to:
  /// **'打开原视频位置'**
  String get openSourceVideoLocation;

  /// No description provided for @openSourceVideoMissingHint.
  ///
  /// In zh, this message translates to:
  /// **'原视频已移位'**
  String get openSourceVideoMissingHint;

  /// No description provided for @openProjectDataFolder.
  ///
  /// In zh, this message translates to:
  /// **'打开项目数据目录'**
  String get openProjectDataFolder;

  /// No description provided for @projectInfoMetaCreatedUpdated.
  ///
  /// In zh, this message translates to:
  /// **'创建于 {created} · 更新于 {updated}'**
  String projectInfoMetaCreatedUpdated(String created, String updated);

  /// No description provided for @projectInfoSourceSection.
  ///
  /// In zh, this message translates to:
  /// **'原视频信息'**
  String get projectInfoSourceSection;

  /// No description provided for @projectInfoSourceCount.
  ///
  /// In zh, this message translates to:
  /// **'原视频信息（共 {count} 段）'**
  String projectInfoSourceCount(int count);

  /// No description provided for @projectInfoExpandVideos.
  ///
  /// In zh, this message translates to:
  /// **'展开查看全部 {count} 段'**
  String projectInfoExpandVideos(int count);

  /// No description provided for @projectInfoCollapseVideos.
  ///
  /// In zh, this message translates to:
  /// **'收起'**
  String get projectInfoCollapseVideos;

  /// No description provided for @projectInfoSourceMovedTitle.
  ///
  /// In zh, this message translates to:
  /// **'原视频已移位'**
  String get projectInfoSourceMovedTitle;

  /// No description provided for @projectInfoSourceMovedDesc.
  ///
  /// In zh, this message translates to:
  /// **'原视频已被移动或删除；仍可查看已有分析记录，重新定位后即可恢复播放与导出。'**
  String get projectInfoSourceMovedDesc;

  /// No description provided for @projectInfoSourceMissingShort.
  ///
  /// In zh, this message translates to:
  /// **'原路径未找到文件'**
  String get projectInfoSourceMissingShort;

  /// No description provided for @projectInfoRelink.
  ///
  /// In zh, this message translates to:
  /// **'重新定位'**
  String get projectInfoRelink;

  /// No description provided for @projectInfoOpenLocation.
  ///
  /// In zh, this message translates to:
  /// **'打开位置'**
  String get projectInfoOpenLocation;

  /// No description provided for @projectInfoCopyPath.
  ///
  /// In zh, this message translates to:
  /// **'复制路径'**
  String get projectInfoCopyPath;

  /// No description provided for @projectInfoCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制路径'**
  String get projectInfoCopied;

  /// No description provided for @projectInfoLandscape.
  ///
  /// In zh, this message translates to:
  /// **'横屏'**
  String get projectInfoLandscape;

  /// No description provided for @projectInfoPortrait.
  ///
  /// In zh, this message translates to:
  /// **'竖屏'**
  String get projectInfoPortrait;

  /// No description provided for @projectInfoCodecColor.
  ///
  /// In zh, this message translates to:
  /// **'编码：{codec} · 色彩：{color}'**
  String projectInfoCodecColor(String codec, String color);

  /// No description provided for @projectInfoCodecOnly.
  ///
  /// In zh, this message translates to:
  /// **'编码：{codec}'**
  String projectInfoCodecOnly(String codec);

  /// No description provided for @projectInfoColorDolbyVision.
  ///
  /// In zh, this message translates to:
  /// **'杜比视界'**
  String get projectInfoColorDolbyVision;

  /// No description provided for @projectInfoAnalysisSection.
  ///
  /// In zh, this message translates to:
  /// **'分析与识别记录'**
  String get projectInfoAnalysisSection;

  /// No description provided for @projectInfoAnalysisModeLabel.
  ///
  /// In zh, this message translates to:
  /// **'分析模式'**
  String get projectInfoAnalysisModeLabel;

  /// No description provided for @projectInfoAnalysisModeStandard.
  ///
  /// In zh, this message translates to:
  /// **'标准分析'**
  String get projectInfoAnalysisModeStandard;

  /// No description provided for @projectInfoAnalysisModeFast.
  ///
  /// In zh, this message translates to:
  /// **'快速分析'**
  String get projectInfoAnalysisModeFast;

  /// No description provided for @projectInfoAnalysisDurationLabel.
  ///
  /// In zh, this message translates to:
  /// **'分析耗时'**
  String get projectInfoAnalysisDurationLabel;

  /// No description provided for @projectInfoAnalysisCompletedLabel.
  ///
  /// In zh, this message translates to:
  /// **'完成时间'**
  String get projectInfoAnalysisCompletedLabel;

  /// No description provided for @projectInfoAnalysisDeviceLabel.
  ///
  /// In zh, this message translates to:
  /// **'加速设备'**
  String get projectInfoAnalysisDeviceLabel;

  /// No description provided for @projectInfoGpuAccelerated.
  ///
  /// In zh, this message translates to:
  /// **'GPU 加速'**
  String get projectInfoGpuAccelerated;

  /// No description provided for @projectInfoCpuMode.
  ///
  /// In zh, this message translates to:
  /// **'CPU 模式'**
  String get projectInfoCpuMode;

  /// No description provided for @projectInfoNotRecorded.
  ///
  /// In zh, this message translates to:
  /// **'未记录'**
  String get projectInfoNotRecorded;

  /// No description provided for @projectInfoClipsTotal.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 段'**
  String projectInfoClipsTotal(int count);

  /// No description provided for @projectInfoClipsGoals.
  ///
  /// In zh, this message translates to:
  /// **'进球 {count}'**
  String projectInfoClipsGoals(int count);

  /// No description provided for @projectInfoClipsSuspect.
  ///
  /// In zh, this message translates to:
  /// **'疑似 {count}'**
  String projectInfoClipsSuspect(int count);

  /// No description provided for @projectInfoClipsExcluded.
  ///
  /// In zh, this message translates to:
  /// **'未进 {count}'**
  String projectInfoClipsExcluded(int count);

  /// No description provided for @projectInfoClipsNonShot.
  ///
  /// In zh, this message translates to:
  /// **'非投篮 {count}'**
  String projectInfoClipsNonShot(int count);

  /// No description provided for @projectInfoClipsReviewed.
  ///
  /// In zh, this message translates to:
  /// **'已审 {count}'**
  String projectInfoClipsReviewed(int count);

  /// No description provided for @projectInfoShooterLabel.
  ///
  /// In zh, this message translates to:
  /// **'投篮人分组'**
  String get projectInfoShooterLabel;

  /// No description provided for @projectInfoShooterNotRun.
  ///
  /// In zh, this message translates to:
  /// **'尚未运行投篮人分组'**
  String get projectInfoShooterNotRun;

  /// No description provided for @projectInfoShooterSummary.
  ///
  /// In zh, this message translates to:
  /// **'已分 {groups} 组 · {pending} 段待辨认'**
  String projectInfoShooterSummary(int groups, int pending);

  /// No description provided for @projectInfoShooterSummaryWithTime.
  ///
  /// In zh, this message translates to:
  /// **'已分 {groups} 组 · {pending} 段待辨认 · 用时 {time}'**
  String projectInfoShooterSummaryWithTime(
    int groups,
    int pending,
    String time,
  );

  /// No description provided for @projectInfoRosterLabel.
  ///
  /// In zh, this message translates to:
  /// **'本场名单'**
  String get projectInfoRosterLabel;

  /// No description provided for @projectInfoNoRoster.
  ///
  /// In zh, this message translates to:
  /// **'未选名单'**
  String get projectInfoNoRoster;

  /// No description provided for @projectInfoStorageSection.
  ///
  /// In zh, this message translates to:
  /// **'项目数据与空间占用'**
  String get projectInfoStorageSection;

  /// No description provided for @projectInfoStorageNote.
  ///
  /// In zh, this message translates to:
  /// **'不删除原视频'**
  String get projectInfoStorageNote;

  /// No description provided for @projectInfoOpenDataDir.
  ///
  /// In zh, this message translates to:
  /// **'打开目录'**
  String get projectInfoOpenDataDir;

  /// No description provided for @projectInfoCleanableLabel.
  ///
  /// In zh, this message translates to:
  /// **'可清理缓存'**
  String get projectInfoCleanableLabel;

  /// No description provided for @projectInfoCleanableBreakdown.
  ///
  /// In zh, this message translates to:
  /// **'代理视频 {proxies} · 竖屏预览 {portrait} · 审核预览 {previews} · 中间检测 {detections}'**
  String projectInfoCleanableBreakdown(
    String proxies,
    String portrait,
    String previews,
    String detections,
  );

  /// No description provided for @projectInfoRetainedLabel.
  ///
  /// In zh, this message translates to:
  /// **'安全保留'**
  String get projectInfoRetainedLabel;

  /// No description provided for @projectInfoRetainedBreakdown.
  ///
  /// In zh, this message translates to:
  /// **'数据库 {db} · 投篮人图 {shooter} · 已导出成品 {exports}'**
  String projectInfoRetainedBreakdown(
    String db,
    String shooter,
    String exports,
  );

  /// No description provided for @projectInfoCleanCacheButton.
  ///
  /// In zh, this message translates to:
  /// **'清理预览缓存（可释放 {size}）'**
  String projectInfoCleanCacheButton(String size);

  /// No description provided for @projectInfoCleanCacheZero.
  ///
  /// In zh, this message translates to:
  /// **'暂无可清理缓存'**
  String get projectInfoCleanCacheZero;

  /// No description provided for @projectInfoCleanCacheBusy.
  ///
  /// In zh, this message translates to:
  /// **'任务运行中，暂不可清理'**
  String get projectInfoCleanCacheBusy;

  /// No description provided for @projectInfoCleanConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'清理预览缓存？'**
  String get projectInfoCleanConfirmTitle;

  /// No description provided for @projectInfoCleanConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'将清理可释放的缓存文件（约 {size}），不会删除审核记录、投篮人分组和已导出成品。需要看预览时会自动重建。'**
  String projectInfoCleanConfirmBody(String size);

  /// No description provided for @projectInfoCleanConfirmMissingWarning.
  ///
  /// In zh, this message translates to:
  /// **'检测到原视频已移位：清理本地预览后，在重新定位原视频前将无法回看缓存片段。'**
  String get projectInfoCleanConfirmMissingWarning;

  /// No description provided for @projectInfoCleanConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'确认清理'**
  String get projectInfoCleanConfirmAction;

  /// No description provided for @projectInfoCleanSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已清理预览缓存，释放 {size}'**
  String projectInfoCleanSuccess(String size);

  /// No description provided for @projectInfoCleanFailed.
  ///
  /// In zh, this message translates to:
  /// **'清理缓存失败：{error}'**
  String projectInfoCleanFailed(String error);

  /// No description provided for @projectInfoRecentExport.
  ///
  /// In zh, this message translates to:
  /// **'最近导出：{mode} · {count} 段 · {size} · {time}'**
  String projectInfoRecentExport(
    String mode,
    int count,
    String size,
    String time,
  );

  /// No description provided for @projectInfoNoExports.
  ///
  /// In zh, this message translates to:
  /// **'暂无导出记录'**
  String get projectInfoNoExports;

  /// No description provided for @projectInfoExportModeMerge.
  ///
  /// In zh, this message translates to:
  /// **'合并导出'**
  String get projectInfoExportModeMerge;

  /// No description provided for @projectInfoExportModeSeparate.
  ///
  /// In zh, this message translates to:
  /// **'分别导出'**
  String get projectInfoExportModeSeparate;

  /// No description provided for @projectInfoExportModeByShooter.
  ///
  /// In zh, this message translates to:
  /// **'按投篮人导出'**
  String get projectInfoExportModeByShooter;

  /// No description provided for @projectInfoExportModeByTag.
  ///
  /// In zh, this message translates to:
  /// **'按标签导出'**
  String get projectInfoExportModeByTag;

  /// No description provided for @projectInfoLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'读取项目详情失败：{error}'**
  String projectInfoLoadFailed(String error);

  /// No description provided for @projectInfoRelinkSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已重新定位原视频'**
  String get projectInfoRelinkSuccess;

  /// No description provided for @projectInfoRelinkSourceChanged.
  ///
  /// In zh, this message translates to:
  /// **'所选文件不是该项目原来的视频，请重新选择原视频文件；如果要换新视频，请新建项目。'**
  String get projectInfoRelinkSourceChanged;

  /// No description provided for @projectInfoRelinkFailed.
  ///
  /// In zh, this message translates to:
  /// **'重新定位失败：{error}'**
  String projectInfoRelinkFailed(String error);

  /// No description provided for @projectInfoStatusMissing.
  ///
  /// In zh, this message translates to:
  /// **'原视频缺失'**
  String get projectInfoStatusMissing;

  /// No description provided for @projectInfoStatusExported.
  ///
  /// In zh, this message translates to:
  /// **'已导出'**
  String get projectInfoStatusExported;

  /// No description provided for @projectInfoStatusPending.
  ///
  /// In zh, this message translates to:
  /// **'待审核'**
  String get projectInfoStatusPending;

  /// No description provided for @projectInfoStatusEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无片段'**
  String get projectInfoStatusEmpty;

  /// No description provided for @projectInfoStatusAnalyzing.
  ///
  /// In zh, this message translates to:
  /// **'分析中'**
  String get projectInfoStatusAnalyzing;

  /// No description provided for @projectInfoLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在读取项目详情…'**
  String get projectInfoLoading;

  /// No description provided for @videoRotate90.
  ///
  /// In zh, this message translates to:
  /// **'旋转 90°'**
  String get videoRotate90;

  /// No description provided for @videoRotateTooltip.
  ///
  /// In zh, this message translates to:
  /// **'顺时针旋转 90°（不修改原视频文件）'**
  String get videoRotateTooltip;

  /// No description provided for @videoRotateDisabledDetectingRoi.
  ///
  /// In zh, this message translates to:
  /// **'正在识别篮筐，完成后可旋转'**
  String get videoRotateDisabledDetectingRoi;

  /// No description provided for @videoRotateDisabledBusy.
  ///
  /// In zh, this message translates to:
  /// **'当前有任务进行中，完成后可旋转'**
  String get videoRotateDisabledBusy;

  /// No description provided for @videoRotateRedetectRoi.
  ///
  /// In zh, this message translates to:
  /// **'自动识别篮筐'**
  String get videoRotateRedetectRoi;

  /// No description provided for @videoRotateConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'旋转画面并清空当前分析结果？'**
  String get videoRotateConfirmTitle;

  /// No description provided for @videoRotateConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'旋转视频方向后，当前视频已有的候选片段、已审结果、篮筐位置、投篮人归属与本场保存的参考照会一并清除，需要重新分析。原始视频文件不会被修改。'**
  String get videoRotateConfirmBody;

  /// No description provided for @videoRotateConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'旋转并清空'**
  String get videoRotateConfirmAction;

  /// No description provided for @videoRotateNoticeWithRoi.
  ///
  /// In zh, this message translates to:
  /// **'画面已旋转至 {degrees}°，请重新确认篮筐位置'**
  String videoRotateNoticeWithRoi(int degrees);

  /// No description provided for @videoRotateNoticeResetWithRoi.
  ///
  /// In zh, this message translates to:
  /// **'已恢复原方向，请重新确认篮筐位置'**
  String get videoRotateNoticeResetWithRoi;

  /// No description provided for @videoRotateNoticeAngle.
  ///
  /// In zh, this message translates to:
  /// **'画面已旋转至 {degrees}°'**
  String videoRotateNoticeAngle(int degrees);

  /// No description provided for @videoRotateNoticeReset.
  ///
  /// In zh, this message translates to:
  /// **'已恢复原方向'**
  String get videoRotateNoticeReset;

  /// No description provided for @projectInfoRotated.
  ///
  /// In zh, this message translates to:
  /// **'旋转 {degrees}°'**
  String projectInfoRotated(int degrees);

  /// No description provided for @missingVideoLocateTitle.
  ///
  /// In zh, this message translates to:
  /// **'找不到原视频文件'**
  String get missingVideoLocateTitle;

  /// No description provided for @missingVideoLocateBodyWithName.
  ///
  /// In zh, this message translates to:
  /// **'找不到原视频「{fileName}」（可能已被移动或重命名）。选择原来的视频文件可保留全部审核记录、篮筐位置与投篮人分组；也可以先打开项目查看已有内容。'**
  String missingVideoLocateBodyWithName(String fileName);

  /// No description provided for @missingVideoLocateBody.
  ///
  /// In zh, this message translates to:
  /// **'原视频文件可能已被移动或重命名。选择原来的视频文件可保留全部审核记录、篮筐位置与投篮人分组；也可以先打开项目查看已有内容。'**
  String get missingVideoLocateBody;

  /// No description provided for @missingVideoOpenWithoutRelink.
  ///
  /// In zh, this message translates to:
  /// **'先打开项目'**
  String get missingVideoOpenWithoutRelink;

  /// No description provided for @missingVideoLocateAction.
  ///
  /// In zh, this message translates to:
  /// **'选择原视频'**
  String get missingVideoLocateAction;

  /// No description provided for @relinkDifferentVideoConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'所选视频与原视频不一致，确认替换并清空？'**
  String get relinkDifferentVideoConfirmTitle;

  /// No description provided for @relinkDifferentVideoConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'所选文件不是该项目原来的视频。继续替换会清空当前视频的候选片段、审核结果、篮筐位置、投篮人归属与本场保存的参考照，且无法撤销。如需保留已有记录，请取消并重新选择原视频文件。'**
  String get relinkDifferentVideoConfirmBody;

  /// No description provided for @relinkDifferentVideoConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'替换并清空'**
  String get relinkDifferentVideoConfirmAction;

  /// No description provided for @importAutoDetectRoiNotFound.
  ///
  /// In zh, this message translates to:
  /// **'未自动识别到篮筐，请在画面上直接拖框选出篮筐区域'**
  String get importAutoDetectRoiNotFound;

  /// No description provided for @shooterRosterNameDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'已有同名名单，请换一个名称。'**
  String get shooterRosterNameDuplicate;

  /// No description provided for @shooterRosterNameEmpty.
  ///
  /// In zh, this message translates to:
  /// **'名称不能为空，请输入名单名称。'**
  String get shooterRosterNameEmpty;
}

class _BheLocalizationsDelegate
    extends LocalizationsDelegate<BheLocalizations> {
  const _BheLocalizationsDelegate();

  @override
  Future<BheLocalizations> load(Locale locale) {
    return SynchronousFuture<BheLocalizations>(lookupBheLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_BheLocalizationsDelegate old) => false;
}

BheLocalizations lookupBheLocalizations(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hant':
            return BheLocalizationsZhHant();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return BheLocalizationsEn();
    case 'ja':
      return BheLocalizationsJa();
    case 'zh':
      return BheLocalizationsZh();
  }

  throw FlutterError(
    'BheLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
