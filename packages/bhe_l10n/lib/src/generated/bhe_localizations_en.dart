// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'bhe_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class BheLocalizationsEn extends BheLocalizations {
  BheLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get reviewMomentPreview => 'Moment preview';

  @override
  String get reviewFullClip => 'Full clip';

  @override
  String get reviewInvalidClipRange =>
      'Enter valid times within the video, with a duration of at least 1 second.';

  @override
  String reviewRangeOpenFailed(String error) {
    return 'Could not pause the preview and open the range editor: $error';
  }

  @override
  String get appName => 'BHE';

  @override
  String get navProject => 'Project';

  @override
  String get navImport => 'Import';

  @override
  String get navReview => 'Review';

  @override
  String get prepareOptionsTitle => 'Prepare after analysis';

  @override
  String get preparePortrait => 'Portrait ball tracking';

  @override
  String get prepareShooter => 'Shooter grouping';

  @override
  String get preparePortraitDescription =>
      'Generate 9:16 portrait previews right after analysis. Adds extra processing time.';

  @override
  String get prepareShooterDescription =>
      'Automatically group goals and suspect clips (skipping likely misses) by shooter. Adds processing time.';

  @override
  String get prepareExportLocked =>
      'Export unlocks once analysis and background tasks finish.';

  @override
  String get prepareBackground => 'Processing in background';

  @override
  String get prepareDetails => 'Preparation details';

  @override
  String get prepareKeepReviewing => 'You can keep reviewing';

  @override
  String prepareAnalysisProgress(int done, int total) {
    return 'Video analysis · $done of $total videos complete';
  }

  @override
  String prepareClipProgress(int done, int total) {
    return '$done of $total clips processed';
  }

  @override
  String prepareEstimate(int seconds) {
    return 'About $seconds seconds remaining';
  }

  @override
  String prepareEstimateSecondsShort(int seconds) {
    return 'About $seconds sec left';
  }

  @override
  String prepareEstimateMinutes(int minutes) {
    return 'About $minutes min left';
  }

  @override
  String prepareEstimateHours(int hours, int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: ' $minutes min',
      zero: '',
    );
    return 'About $hours hr$_temp0 left';
  }

  @override
  String get prepareQueued => 'Queued';

  @override
  String get prepareWorking => 'In progress';

  @override
  String get prepareCompleted => 'Complete';

  @override
  String get prepareSkipped => 'No work needed';

  @override
  String get prepareFailed => 'Failed';

  @override
  String get prepareCancelled => 'Cancelled';

  @override
  String get preparePaused => 'Background processing paused';

  @override
  String get preparePausing => 'Pausing after the current video';

  @override
  String get prepareCancelling => 'Stopping preparation';

  @override
  String get prepareCancel => 'Cancel background tasks';

  @override
  String get prepareExitDescription =>
      'Exiting pauses background tasks. Reopen the project to continue from saved progress.';

  @override
  String get prepareExit => 'Exit and keep progress';

  @override
  String get preparePause => 'Pause after this video';

  @override
  String get prepareContinue => 'Continue processing';

  @override
  String get prepareRetry => 'Retry stage';

  @override
  String get prepareFailureTitle => 'Some background tasks failed';

  @override
  String get prepareSourceFailed =>
      'Source video is unavailable or has changed.';

  @override
  String get prepareDiskFailed => 'The project disk is out of space.';

  @override
  String get prepareRoiFailed => 'Confirm the hoop region before continuing.';

  @override
  String get prepareRenderFailed => 'Could not render the portrait preview.';

  @override
  String get prepareGroupingFailed => 'Shooter grouping failed';

  @override
  String get prepareAnalysisFailed =>
      'Analysis of the current video failed. Check the project and retry.';

  @override
  String get navExport => 'Export';

  @override
  String get newProject => 'New project';

  @override
  String get openPackage => 'Open project package';

  @override
  String get deleteProject => 'Delete project';

  @override
  String get renameProject => 'Rename project';

  @override
  String get projectName => 'Project name';

  @override
  String get projectNameHint => 'e.g. Oct 24 practice game';

  @override
  String get projectNameEmpty => 'Project name cannot be empty';

  @override
  String projectNameTooLong(int max) {
    return 'Project name is limited to $max characters';
  }

  @override
  String get projectNameSaveFailed =>
      'Could not save the project name. Try again.';

  @override
  String get projectNameScopeHint =>
      'Only the display name changes. The project folder and exported videos are untouched.';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get close => 'Close';

  @override
  String get workDirectory => 'Storage folder';

  @override
  String get workDirectoryChoose => 'Choose folder';

  @override
  String get workDirectoryAutomatic => 'Restore automatic';

  @override
  String get workDirectoryCurrent => 'Current location';

  @override
  String get workDirectorySelected => 'Selected folder';

  @override
  String get workDirectoryProjects => 'Projects and analysis data';

  @override
  String get workDirectoryTemp => 'Temporary export folder';

  @override
  String get workDirectoryTiming =>
      'Applies to new projects and future exports. Existing projects stay where they are, and exported videos still go to the folder you choose.';

  @override
  String get workDirectoryLocked =>
      'This folder is locked by system configuration and cannot be changed here.';

  @override
  String get workDirectoryUnavailable =>
      'The work folder is unavailable or cannot be written to. Choose another folder in Preferences.';

  @override
  String get workDirectoryInsideProject =>
      'This folder is inside an existing project. Choose a folder outside the project.';

  @override
  String get workDirectorySaveFailed =>
      'Could not save the work folder setting. Choose a folder again.';

  @override
  String get deleteProjectNested =>
      'This project folder contains other projects. Deletion was cancelled to protect their data.';

  @override
  String get workDirectoryPickerFailed =>
      'Could not open the folder picker. Try again.';

  @override
  String get openFolder => 'Open folder';

  @override
  String get projectInfo => 'Project info';

  @override
  String get projectCreatedAt => 'Created';

  @override
  String get projectVideoCount => 'Video segments';

  @override
  String get projectSegmentsUnit => 'segments';

  @override
  String get projectGoalsConfirmed => 'Confirmed goals';

  @override
  String get projectStorageLocation => 'Storage location';

  @override
  String get more => 'More';

  @override
  String get feedback => 'Feedback';

  @override
  String get about => 'About BHE';

  @override
  String get backToProject => 'Back to project';

  @override
  String get localProcessing => 'Local only';

  @override
  String get languageChinese => '简体中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get taskInProgress => 'Task in progress';

  @override
  String get confirmExit => 'Exit BHE?';

  @override
  String get cancelTaskAndExit => 'Cancel task and exit';

  @override
  String get exitApp => 'Exit';

  @override
  String get returnAction => 'Back';

  @override
  String get confirmCloseProject => 'Close current project?';

  @override
  String get closeProjectBusyDescription =>
      'The current task will be cancelled first. Your project and original video will not be deleted.';

  @override
  String get closeProjectDescription =>
      'Your project and original video will be kept and can be reopened from the project list.';

  @override
  String get cancelTaskAndClose => 'Cancel task and close';

  @override
  String get closeProject => 'Close project';

  @override
  String get engineReady => 'Analysis ready';

  @override
  String get engineNotStarted => 'Analysis not started';

  @override
  String get waitingEngine => 'Starting up';

  @override
  String get engineError => 'Analysis error';

  @override
  String get collapseSidebar => 'Collapse sidebar';

  @override
  String get expandSidebar => 'Expand sidebar';

  @override
  String get exitBusyDescription =>
      'A task is still running and must be cancelled before exiting.';

  @override
  String get exitDescription =>
      'Quit BHE? Your saved projects will not be lost.';

  @override
  String get pressBackAgainToExit => 'Press back again to exit BHE';

  @override
  String get homeHeadline => 'Turn the whole game into your highlights.';

  @override
  String get homeSubtitle =>
      'Import fixed-camera footage, find goals automatically, review, and export highlights. Everything stays on this device—nothing is uploaded or altered.';

  @override
  String get openProject => 'Open project';

  @override
  String get startFromVideoDescription =>
      'Choose fixed-camera recordings (you can pick multiple parts of a game together) to detect the hoop and cut shot clips for review and export.';

  @override
  String get videoDuration => 'Video duration';

  @override
  String get recentProjects => 'Recent projects';

  @override
  String get refreshRecentProjects => 'Refresh recent projects';

  @override
  String get deleteProjectQuestion => 'Delete project?';

  @override
  String deleteProjectDescription(Object name) {
    return 'This deletes the analysis records and exported files for “$name”. The original video will not be deleted.';
  }

  @override
  String get deleteProjectRedirected =>
      'This project was opened via a shortcut and cannot be deleted directly. Open it from its original folder to delete it.';

  @override
  String get noProjects => 'No projects yet';

  @override
  String get recentProjectsLoadFailed => 'Could not load recent projects';

  @override
  String get noProjectsDescription =>
      'Create a project to see its analysis records and export history here.';

  @override
  String get exportHighlights => 'Export highlights';

  @override
  String get outputCodec => 'Video format';

  @override
  String get processingMethod => 'Export mode';

  @override
  String get unassigned => 'Unassigned';

  @override
  String get reviewFilterPlayerTags => 'Filter tags';

  @override
  String get reviewAllTags => 'All tags';

  @override
  String get reviewTagged => 'Tagged';

  @override
  String get reviewUntagged => 'Untagged';

  @override
  String reviewBatchRangeScope(int count) {
    return 'Applies to the $count clips in the current list';
  }

  @override
  String reviewFilterCount(int count, int total) {
    return 'Showing $count / $total';
  }

  @override
  String get currentFilter => 'Current filter';

  @override
  String get cancelExport => 'Cancel export';

  @override
  String get analysisStillRunning =>
      'Video is still being analyzed. You can export once it finishes.';

  @override
  String get fastAnalysisRisk =>
      'This result came from fast analysis and may miss clips. Use standard analysis for a more complete result.';

  @override
  String get dismissHint => 'Dismiss hint';

  @override
  String get exportInterrupted =>
      'The previous export was interrupted. You can export again with the same settings.';

  @override
  String get projectWorkspace => 'Project workspace';

  @override
  String get startVideoProject => 'Start a video project';

  @override
  String get selectVideo => 'Choose video';

  @override
  String get configureAnalysisDescription =>
      'Configure the analysis regions to start detection.';

  @override
  String get prepareVideo => 'Preparing video';

  @override
  String get selectMatchVideo => 'Choose a game video';

  @override
  String get mobileCandidateDescription =>
      'BHE finds shot clips locally for quick review.';

  @override
  String get analysisConfig => 'Analysis settings';

  @override
  String get autoSave => 'Auto-saved';

  @override
  String get analysisQuality => 'Analysis quality';

  @override
  String get clipDuration => 'Clip duration';

  @override
  String get roiZones => 'Hoop region';

  @override
  String get notSet => 'Not set';

  @override
  String get roiConfigured => 'Set';

  @override
  String get analysisRange => 'Analysis range';

  @override
  String get noCandidatesAdvice =>
      'No clips were found. Check the hoop region or analysis range and try again.';

  @override
  String get analysisInterrupted =>
      'The previous analysis did not finish. You can start it again.';

  @override
  String get startAnalysis => 'Start analysis';

  @override
  String get redoAnalysis => 'Analyze again';

  @override
  String reviewCount(Object count) {
    return 'Review $count';
  }

  @override
  String lastAnalysisDuration(Object duration) {
    return 'Last analysis took $duration';
  }

  @override
  String get startAnalysisTitle => 'Start analysis';

  @override
  String get foregroundAnalysisWarning =>
      'Keep BHE in the foreground and keep the screen on during analysis. Locking the screen or switching apps may slow down or pause analysis.';

  @override
  String get start => 'Start';

  @override
  String get processingValue => 'Auto hardware acceleration';

  @override
  String get standardQuality => 'Standard (Recommended)';

  @override
  String get highQuality => 'High quality';

  @override
  String get analysisInProgress => 'Analyzing video';

  @override
  String get checkingVideo => 'Check video';

  @override
  String get showTrajectory => 'Show trajectory';

  @override
  String get hideTrajectory => 'Hide trajectory';

  @override
  String get shortcuts => 'Shortcuts';

  @override
  String get moreReviewActions => 'More review actions';

  @override
  String get editClipRange => 'Adjust clip range';

  @override
  String get viewEvidence => 'View evidence';

  @override
  String get exportIncluded => 'Export selected clips';

  @override
  String get replay => 'Replay';

  @override
  String get openAutoReplay => 'Enable auto replay';

  @override
  String get closeAutoReplay => 'Disable auto replay';

  @override
  String get playbackSpeed => 'Playback speed';

  @override
  String get reviewMode => 'Review';

  @override
  String get originalVideo => 'Original video';

  @override
  String currentTime(Object time) {
    return 'Current $time';
  }

  @override
  String clipTime(Object end, Object start) {
    return 'Clip $start — $end';
  }

  @override
  String fullVideoTime(Object duration) {
    return 'Full video $duration';
  }

  @override
  String get include => 'Include';

  @override
  String get exclude => 'Exclude';

  @override
  String candidateCount(Object count) {
    return 'Clips $count';
  }

  @override
  String get reviewComplete => 'Review complete';

  @override
  String reviewCompleteDescription(Object count) {
    return 'Reviewed $count clips. Ready to export.';
  }

  @override
  String get laterExport => 'Export later';

  @override
  String get goExport => 'Go to export';

  @override
  String get productDescription =>
      'Automatically find goals in fixed-camera footage, review quickly, and export personal or full-game highlights.';

  @override
  String get feedbackEmail => 'Feedback email';

  @override
  String get githubComingSoon => 'Coming soon';

  @override
  String get sendFeedback => 'Send feedback';

  @override
  String projectStats(Object candidates, Object duration, Object included) {
    return '$included goals · $candidates clips · $duration';
  }

  @override
  String get analysisLocalSaved =>
      'Analysis runs locally and saves the result automatically when complete.';

  @override
  String elapsed(Object duration) {
    return 'Elapsed $duration';
  }

  @override
  String remaining(Object duration) {
    return 'About $duration left';
  }

  @override
  String get prepareLocalAnalysis => 'Preparing analysis';

  @override
  String processedFrames(Object processed, Object total) {
    return '$processed / $total frames';
  }

  @override
  String get output => 'Output';

  @override
  String get optional => 'Optional';

  @override
  String get outputMode => 'Output mode';

  @override
  String get configureProject => 'Configure analysis project';

  @override
  String get confirmProjectSteps =>
      'Confirm the video, analysis range, and hoop region step by step before starting analysis.';

  @override
  String get chooseVideoLastStep =>
      'Choose a fixed-camera game recording first, then set the range and hoop to start analysis.';

  @override
  String get relinkVideo => 'Relink video';

  @override
  String get replaceVideo => 'Replace video';

  @override
  String get nextStep => 'Next';

  @override
  String get confirmAndStartAnalysis => 'Confirm settings and start analysis';

  @override
  String get detectRegionStep => 'Hoop region';

  @override
  String get confirm => 'Confirm';

  @override
  String get rangeEditorHint =>
      'Clip playback loops inside the range. Drag either end (hold it at the edge to keep extending), or press I / O to set the start / end at the current position. The source video is not modified.';

  @override
  String get rangeManualHint =>
      'Positioned at the current frame. Use I / O to set start and end, then add.';

  @override
  String get rangePlayClip => 'Play clip (Space)';

  @override
  String get rangePause => 'Pause (Space)';

  @override
  String get rangePreviewEnding => 'Preview ending';

  @override
  String get rangeStatusInside => 'In range';

  @override
  String get rangeStatusBefore => 'Before range';

  @override
  String get rangeStatusAfter => 'After range';

  @override
  String rangePosition(String time) {
    return 'Position $time';
  }

  @override
  String rangeSummary(String start, String end, String duration) {
    return 'Clip $start – $end · $duration';
  }

  @override
  String get rangeSetStart => 'Set start (I)';

  @override
  String get rangeSetEnd => 'Set end (O)';

  @override
  String get rangeExtendStart => 'Start −2s';

  @override
  String get rangeExtendEnd => 'End +2s';

  @override
  String get rangeExtendBoth => 'Both ±2s';

  @override
  String get rangeLegendEvent => 'Shot moment';

  @override
  String get rangeLegendOriginal => 'Original range';

  @override
  String get rangeTimelineLabel => 'Clip timeline';

  @override
  String get reviewClearFilters => 'Clear filters';

  @override
  String get reviewMoreActions => 'More actions';

  @override
  String get reviewAddMissed => 'Add missed';

  @override
  String get reviewNeverNearRim => 'Auto non-shot: ball never reached the rim';

  @override
  String get reviewUndoLast => 'Undo last';

  @override
  String get reviewAdjustRange => 'Adjust range';

  @override
  String get reviewNote => 'Note';

  @override
  String get reviewScores => 'Scores';

  @override
  String get reviewSignals => 'Signals';

  @override
  String get reviewCurrentClip => 'Current clip';

  @override
  String get reviewAnalysisDetails => 'Analysis details';

  @override
  String get exportOutputMode => 'Output';

  @override
  String get exportMergeTitle => 'Merge into one video';

  @override
  String get exportMergeDescription =>
      'Joins clips in time order into one MP4, ready to share.';

  @override
  String get exportSeparateTitle => 'Export each clip';

  @override
  String get exportSeparateDescription =>
      'One file per clip in a single folder, ready for further editing.';

  @override
  String exportStartButton(int count) {
    return 'Export $count clips';
  }

  @override
  String get exportRecent => 'Recent exports';

  @override
  String get exportRunningTitle => 'Exporting';

  @override
  String get homeContinueTitle => 'Continue';

  @override
  String get homeContinueReview => 'Continue review';

  @override
  String get homeContinueSetup => 'Continue setup';

  @override
  String get homeNoCurrentProject => 'No project open';

  @override
  String get homeNoCurrentProjectDescription =>
      'Create a project, or open one from recent projects below.';

  @override
  String get homeSupportedFormats =>
      'MP4 · MOV · M4V · AVI · MKV · Original video stays untouched';

  @override
  String get homeCandidates => 'Clips';

  @override
  String get homeKept => 'Goals';

  @override
  String get homeExcluded => 'Missed';

  @override
  String get homeStatusPending => 'To review';

  @override
  String get homeStatusExported => 'Exported';

  @override
  String get homeStatusEmpty => 'No clips';

  @override
  String get homeStatusMissingVideo => 'Video missing';

  @override
  String get homeStatusAnalyzing => 'Analyzing';

  @override
  String get homeProjectActions => 'Project actions';

  @override
  String importNextTo(String step) {
    return 'Next: $step';
  }

  @override
  String get importConfirmStep => 'Confirm & analyze';

  @override
  String get importReplacesCandidates =>
      'Existing clips will be replaced after re-analysis';

  @override
  String get importRangeAnalyzed => 'Analyzed';

  @override
  String get importRangeExcluded => 'Skipped';

  @override
  String importRangeCoverage(String total, int percent) {
    return 'Full video $total · $percent% analyzed';
  }

  @override
  String importQueueAnalyzeReady(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Analyse $count ready parts',
      one: 'Analyse 1 ready part',
    );
    return '$_temp0';
  }

  @override
  String importQueueReadyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count parts ready',
      one: '1 part ready',
    );
    return '$_temp0';
  }

  @override
  String get importQueueNoneReady => 'No parts are ready to analyse yet';

  @override
  String get importQueueAllCompleted => 'Every part has been analysed';

  @override
  String importQueueNeedsHoop(int count, String segments) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Parts $segments need their hoops confirmed and won\'t be analysed this time',
      one:
          'Part $segments needs its hoop confirmed and won\'t be analysed this time',
    );
    return '$_temp0';
  }

  @override
  String importQueueSourceMissing(int count, String segments) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Parts $segments: source videos not found, so they won\'t be analysed this time',
      one:
          'Part $segments: source video not found, so it won\'t be analysed this time',
    );
    return '$_temp0';
  }

  @override
  String importQueueConfirmHoop(int segment) {
    return 'Confirm hoop for part $segment';
  }

  @override
  String importQueueRelink(int segment) {
    return 'Relink part $segment';
  }

  @override
  String importQueueConfirmAfterAnalysis(int segment) {
    return 'You can confirm part $segment once this round of analysis finishes';
  }

  @override
  String importQueueRelinkAfterAnalysis(int segment) {
    return 'You can relink part $segment once this round of analysis finishes';
  }

  @override
  String importQueueConfirmAfterExport(int segment) {
    return 'You can confirm part $segment once the export finishes';
  }

  @override
  String importQueueRelinkAfterExport(int segment) {
    return 'You can relink part $segment once the export finishes';
  }

  @override
  String get importSegmentSeparator => ', ';

  @override
  String get importSetStart => 'Set start';

  @override
  String get importSetEnd => 'Set end';

  @override
  String get importSummaryTitle => 'Summary';

  @override
  String get importEdit => 'Edit';

  @override
  String get importAnalysisMode => 'Analysis mode';

  @override
  String get importStandardDescription => 'Full detection with fewer misses.';

  @override
  String get importFastDescription =>
      'Scans faster at lower resolution; saves time, but may miss a few goals.';

  @override
  String get importRecommended => 'Recommended';

  @override
  String get importClipLengthHint =>
      'Each clip can still be adjusted during review';

  @override
  String importClipTotal(int seconds) {
    return '${seconds}s per clip';
  }

  @override
  String importEstimate(String estimate) {
    return 'Estimated $estimate (actual time depends on video quality and computer performance)';
  }

  @override
  String reviewProgress(int done, int total) {
    return 'Reviewed $done / $total';
  }

  @override
  String get homeDropHint => 'Or drop one or more videos here';

  @override
  String get homeDropActive => 'Release to create a project';

  @override
  String get homeDropUnsupported =>
      'Unsupported file. Drop an MP4, MOV, M4V, AVI or MKV video.';

  @override
  String get mobileWhatToExport => 'What to export';

  @override
  String get mobileAllTags => 'All tags';

  @override
  String get mobileOnePerClip => 'One video per clip';

  @override
  String get mobileOneMerged => 'One merged video';

  @override
  String get mobileOnePerTag => 'One video per tag';

  @override
  String get mobileCropGuide => 'How does it crop?';

  @override
  String mobileClipsTotal(String time) {
    return 'Clip total $time';
  }

  @override
  String get mobileViewProgress => 'View progress';

  @override
  String mobileExportReady(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos ready',
      one: '1 video ready',
    );
    return '$_temp0';
  }

  @override
  String mobilePortraitReady(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count portrait videos ready',
      one: '1 portrait video ready',
    );
    return '$_temp0';
  }

  @override
  String get mobileHighlightsReady => 'Highlights ready';

  @override
  String mobileExportPartial(int count, int remaining) {
    return '$count exported, $remaining to go';
  }

  @override
  String get mobileExportFailed => 'Nothing was exported';

  @override
  String mobileExportCancelled(int count) {
    return 'Cancelled, kept $count';
  }

  @override
  String get mobileExportAllAgain => 'Export all again';

  @override
  String get mobileChangeExportSettings => 'Change settings';

  @override
  String mobileRetryExportCount(int count) {
    return 'Export $count videos again?';
  }

  @override
  String mobileExistingExportsKept(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count existing files stay in Export history',
      one: 'The existing file stays in Export history',
    );
    return '$_temp0';
  }

  @override
  String mobileSaveExportCount(int count) {
    return 'Save $count to Photos';
  }

  @override
  String mobileExportFileCount(int count) {
    return 'Files · $count';
  }

  @override
  String get mobileExportShareError => 'Sharing failed';

  @override
  String get mobileExportSaveError => 'Could not save to Photos';

  @override
  String get mobileExportSelectFiles => 'Select files to share or save';

  @override
  String mobileExportClipFailed(int clip, String time) {
    return 'Clip $clip ($time) failed';
  }

  @override
  String get mobileFailedMerge => 'Merge failed';

  @override
  String get mobileExportDidNotFinish => 'Export did not finish';

  @override
  String get mobileExportCheckingFiles => 'Checking local files…';

  @override
  String mobileExportSelected(int count, int total) {
    return '$count of $total selected';
  }

  @override
  String get mobileExportKeepOpen =>
      'Keep this page open and do not lock the screen. Export may stop in the background.';

  @override
  String get mobileExportWaiting => 'Waiting for the previous export';

  @override
  String get mobileExportStopWaiting => 'Stop waiting';

  @override
  String get mobileExportStopUnconfirmed => 'Not confirmed stopped';

  @override
  String get mobileExportCanQueue =>
      'The previous export may still be running. A new export will wait for it to finish.';

  @override
  String get mobileExportRestartHistory =>
      'After restarting, check Export history to view saved files or resume unfinished exports.';

  @override
  String get exportContinue => 'Continue export';

  @override
  String get exportStartNew => 'Start a new export';

  @override
  String get exportSkip => 'Skip this item and continue';

  @override
  String get exportCompletedWithSkips =>
      'Export finished with some clips skipped';

  @override
  String get exportRecoveryUnavailable =>
      'This export can\'t be resumed. Refresh history or start a new export.';

  @override
  String exportRecoveryFailedItem(int number) {
    return 'Clip $number failed to export';
  }

  @override
  String exportRecoveryCounts(int succeeded, int failed, int skipped) {
    return '$succeeded succeeded · $failed failed · $skipped skipped';
  }

  @override
  String get portraitStandaloneTitle => 'Landscape to Portrait';

  @override
  String get portraitStandaloneDescription =>
      'Choose one edited landscape video to preview and export in 9:16.';

  @override
  String get portraitChooseSource => 'Choose landscape video';

  @override
  String get portraitChangeSource => 'Choose another video';

  @override
  String get portraitVideoType => 'Video';

  @override
  String get portraitInspecting => 'Reading video';

  @override
  String get portraitTracking => 'Tracking the ball';

  @override
  String get portraitEncoding => 'Preparing 9:16 preview';

  @override
  String get portraitSaving => 'Saving portrait video';

  @override
  String get portraitCancelling => 'Cancelling';

  @override
  String get portraitCancelled =>
      'Conversion cancelled. You can choose the video again.';

  @override
  String get portraitSaveCancelled =>
      'Export cancelled. You can export the preview again.';

  @override
  String get portraitLandscapeRequired =>
      'Choose a landscape video. Portrait and square videos are unsupported.';

  @override
  String get portraitReadFailed =>
      'Could not read the video. Check that the file is available and playable.';

  @override
  String get portraitPrepareFailed =>
      'Could not prepare the portrait video. Choose the video again to retry.';

  @override
  String get portraitSaveFailed =>
      'Could not save the portrait video. Choose another folder and try again.';

  @override
  String get portraitPreviewFailed => 'Could not play the preview.';

  @override
  String get portraitNoTracking =>
      'Couldn\'t track the ball steadily in this clip. Preview to check the framing.';

  @override
  String get portraitPreview => '9:16 preview';

  @override
  String get portraitPlay => 'Play';

  @override
  String get portraitPause => 'Pause';

  @override
  String get portraitExport => 'Export portrait video';

  @override
  String get portraitExported => 'Portrait video saved';

  @override
  String get mobileExportCancelling => 'Cancelling export…';

  @override
  String mobileExportTrySaveRemaining(int count) {
    return 'Save remaining $count';
  }

  @override
  String get mobileExportSaveAgain => 'Save selected again';

  @override
  String get mobileExportSaved => 'Saved to Photos';

  @override
  String get mobileExportSavedToday => 'Saved to Photos under today’s date';

  @override
  String mobileExportMissingFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files are missing',
      one: '1 file is missing',
    );
    return '$_temp0';
  }

  @override
  String get mobileExportMissingFilesDetails => 'Missing file list';

  @override
  String mobileExportUnavailableFile(String name) {
    return 'File is no longer available: $name';
  }

  @override
  String get mobileExportSelectAll => 'Select all';

  @override
  String get mobileExportClearSelection => 'Clear selection';

  @override
  String mobileExportSavedSkipped(int count) {
    return '$count already saved; only new files will be saved';
  }

  @override
  String mobileExportClipPlan(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Will export $count clips',
      one: 'Will export 1 clip',
    );
    return '$_temp0';
  }

  @override
  String get shooterStart => 'Identify shooters';

  @override
  String shooterCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count eligible clips',
      one: '1 eligible clip',
      zero: 'No eligible clips',
    );
    return '$_temp0';
  }

  @override
  String get shooterNone => 'No roster';

  @override
  String get shooterRoster => 'Game roster';

  @override
  String get shooterGroups => 'View groups';

  @override
  String get shooterPending => 'Unidentified';

  @override
  String get shooterChange => 'Change shooter';

  @override
  String get shooterUndo => 'Undo correction';

  @override
  String get shooterTitle => 'Shooter';

  @override
  String get shooterSearch => 'Search by name';

  @override
  String get shooterSearchRoster => 'Search rosters or names';

  @override
  String get shooterNew => 'New shooter';

  @override
  String get shooterName => 'Shooter name';

  @override
  String get shooterRename => 'Rename';

  @override
  String get shooterMerge => 'Reassign or merge group';

  @override
  String get shooterSaveRef => 'Save reference image';

  @override
  String get shooterReferenceHint =>
      'Save only when you\'re sure it\'s them, so future games recognize them automatically.';

  @override
  String get shooterRerun => 'Re-run shooter recognition';

  @override
  String get shooterRerunTitle => 'Re-run shooter recognition?';

  @override
  String get shooterRerunImpact =>
      'Automatic grouping will run again. Your clips and manual shooter assignments will be kept.';

  @override
  String get shooterRetry => 'Retry';

  @override
  String get shooterCancel => 'Cancel';

  @override
  String get shooterClose => 'Close';

  @override
  String get shooterDone => 'Done';

  @override
  String get shooterExport => 'Export by shooter';

  @override
  String get shooterLegacy => 'Export by filter';

  @override
  String get shooterExportHint =>
      'One video per shooter; missed and unidentified clips are skipped.';

  @override
  String get shooterAll => 'All shooters';

  @override
  String get shooterNoMatches => 'No matches';

  @override
  String get shooterFailed => 'Recognition failed';

  @override
  String get shooterCancelled => 'Recognition cancelled';

  @override
  String get shooterLoading => 'Loading project data';

  @override
  String shooterProgress(int progress) {
    return 'Identifying · $progress%';
  }

  @override
  String shooterGroupSummary(int count, int pending) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count groups',
      one: '1 group',
      zero: 'No groups',
    );
    return '$_temp0 · $pending unidentified';
  }

  @override
  String exportScopeFilterValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get exportScopeAnyTag => 'Any tag';

  @override
  String get exportScopeNoSelection => 'None selected';

  @override
  String exportScopeOwners(int assigned, int unknown) {
    return '$assigned grouped by shooter, $unknown unidentified (all included)';
  }

  @override
  String exportScopeShooterFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count MP4 videos',
      one: '1 MP4 video',
    );
    return '$_temp0 · One per shooter';
  }

  @override
  String get exportScopeFilename =>
      'Named after each shooter (duplicates get _2, _3, etc.).';

  @override
  String shooterClips(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips',
      one: '1 clip',
    );
    return '$_temp0';
  }

  @override
  String get shooterMore => 'Show all';

  @override
  String get shooterReload => 'Reload';

  @override
  String shooterAnonymous(int number) {
    return 'Player $number';
  }

  @override
  String get shooterReviewRef => 'Verify shot image';

  @override
  String get shooterRosterPerson => 'Link to roster player';

  @override
  String get shooterBusy => 'Another analysis or export task is running';

  @override
  String get shooterWaitExport =>
      'Export is available when identification finishes';

  @override
  String get shooterWatch => 'Watch original video';

  @override
  String get shooterSourceMissing => 'Some source videos could not be read';

  @override
  String get shooterSourceChanged => 'Clips changed';

  @override
  String shooterRecheck(String name) {
    return 'Needs review · Previously $name';
  }

  @override
  String get shooterKeepPrevious => 'Keep previous shooter';

  @override
  String get shooterKeepPending => 'Keep unidentified';

  @override
  String shooterOrphans(int count) {
    return 'Restore previous assignments · $count';
  }

  @override
  String shooterOldDecision(String name) {
    return 'Previously assigned to $name';
  }

  @override
  String get shooterChooseTarget =>
      'Choose the corresponding clip in the same video';

  @override
  String get shooterNoTarget =>
      'No unidentified clips in this video match previous assignments.';

  @override
  String shooterOldClip(String clip) {
    return 'Previous clip $clip';
  }

  @override
  String get shooterHelp => 'How to use';

  @override
  String get shooterHelpBody =>
      'Shots can be grouped under the wrong player. Unclear clips go to Unidentified.';

  @override
  String get shooterHelpDetails =>
      'Blocked views, matching jerseys, or camera angle changes can cause mix-ups. Watch the original video to verify, then reassign.';

  @override
  String get shooterShowDetails => 'Show grouping details';

  @override
  String get shooterHideDetails => 'Hide grouping details';

  @override
  String get shooterGotIt => 'Got it';

  @override
  String get shooterOptions => 'Shooter options';

  @override
  String get shooterViewImage => 'View full image';

  @override
  String get shooterImageMissing => 'Not generated';

  @override
  String get shooterImageFileMissing => 'Image file missing';

  @override
  String get shooterImageUnreadable => 'Can\'t open shot image';

  @override
  String get shooterZoomIn => 'Zoom in';

  @override
  String get shooterZoomOut => 'Zoom out';

  @override
  String get shooterFit => 'Fit to window';

  @override
  String get shooterHelpResults =>
      'Open a group to check for wrong matches. Unclear clips go to Unidentified.';

  @override
  String get shooterHelpRunning => 'You can keep reviewing clips.';

  @override
  String get shooterReadFailed => 'Can’t load shooter groups';

  @override
  String get shooterWaitForGroups => 'Waiting for shooter groups';

  @override
  String get shooterWaitForRefresh =>
      'Updates automatically when the task ends.';

  @override
  String get shooterErrorDetails => 'View full error';

  @override
  String get shooterWorkspaceTitle => 'Organize shooter groups';

  @override
  String shooterBatchTitle(String name) {
    return 'Suggested shooter · $name';
  }

  @override
  String get shooterBatchConfirm => 'Confirm batch';

  @override
  String get shooterIndividual => 'Review individually';

  @override
  String get shooterBack => 'Back';

  @override
  String get shooterBackToGroups => 'Back to groups';

  @override
  String get shooterLeaveSelection => 'Discard this selection and go back?';

  @override
  String get shooterKeepEditing => 'Keep editing';

  @override
  String get shooterHelpPreview =>
      'Hover over a card to zoom and loop (3s before to 1s after the shot). Press Space to play/pause, or use the top-right button to watch the original video. The magnifier at the bottom left enlarges the shooter close-up.';

  @override
  String get shooterHelpMove =>
      'Click to select clips (Shift for a range, Cmd/Ctrl for multiple). Drag to a name on the left, click a roster player at the bottom, or press the letter shown on a row to assign; jumps to the next clip automatically.';

  @override
  String get shooterHelpBatch =>
      'Use arrow keys to switch clips and Enter to confirm the suggested shooter. When the top bar says some clips look like a player, check them and assign in one step. Esc clears selection, Cmd/Ctrl+A selects all, Cmd/Ctrl+Z undoes.';

  @override
  String shooterWorkspaceHintSelected(int count, String nonShotKey) {
    return '$count selected · Drag to a group on the left or press the letter on its row · $nonShotKey Non-Shot';
  }

  @override
  String shooterWorkspaceHintShort(String nonShotKey) {
    return 'Drag or press a row letter · Space play · V original video · $nonShotKey non-shot';
  }

  @override
  String shooterWorkspaceHint(String undoKey, String nonShotKey) {
    return 'Drag to a group on the left or press the letter on its row · Space play · V original video · $nonShotKey non-shot · $undoKey undo';
  }

  @override
  String get shooterSelectAll => 'Select all';

  @override
  String get shooterInvertSelection => 'Invert selection';

  @override
  String get shooterClearSelection => 'Select none';

  @override
  String get shooterLoopPreparing => 'Preparing preview';

  @override
  String get shooterLoopPaused => 'Preview paused';

  @override
  String get shooterLoopLabel => 'Loop preview';

  @override
  String get shooterCreateGroup => 'New group';

  @override
  String shooterDefaultGroupName(int number) {
    return 'New group $number';
  }

  @override
  String get shooterDropCreateGroup => 'Drop to create a group';

  @override
  String get shooterWorkspaceTarget => 'Target shooter';

  @override
  String get shooterWorkspaceSelect => 'Select clips';

  @override
  String get shooterWorkspaceChange => 'Change shooter';

  @override
  String get shooterWorkspaceConfirm => 'Confirm change';

  @override
  String get shooterWorkspaceEmpty => 'This group has no clips yet';

  @override
  String shooterWorkspaceSelected(int count) {
    return '$count selected';
  }

  @override
  String get shooterWorkspacePickTarget =>
      'Choose the target shooter on the left';

  @override
  String shooterWorkspaceDestination(int count, String name) {
    return '$count selected · Move to $name';
  }

  @override
  String shooterWorkspaceMoved(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Moved $count clips',
      one: 'Moved 1 clip',
    );
    return '$_temp0 to $name';
  }

  @override
  String get shooterRemoveFromGame => 'Remove from this game';

  @override
  String shooterRemoveTitle(Object name) {
    return 'Remove $name from this game?';
  }

  @override
  String get shooterRemoveImpact =>
      'Their clips will move back to Unidentified. They\'ll remain in your roster and other games.';

  @override
  String shooterRemovedFromGame(Object name) {
    return 'Removed $name from this game';
  }

  @override
  String get shooterWorkspaceUndone => 'Change undone';

  @override
  String get shooterWorkspaceExportGroup => 'Export this group';

  @override
  String shooterWorkspaceVideo(int number) {
    return 'Video $number';
  }

  @override
  String get shooterWorkspaceUnavailable => 'Original video unavailable';

  @override
  String get shooterWorkspacePause => 'Pause clip';

  @override
  String get shooterWorkspacePlay => 'Play clip';

  @override
  String get shooterConfirmPerson => 'Confirm shooter';

  @override
  String get shooterRejectReference => 'Wrong person in photo';

  @override
  String get shooterRestoreReference => 'Use this photo again';

  @override
  String shooterSuggestionEnter(String name) {
    return '$name · Press Enter to confirm';
  }

  @override
  String get exportPreviewChoose => 'Preview and select clips';

  @override
  String get exportPreviewShortcuts =>
      '↑/↓ Prev/Next · Space Play/Pause · C Select & next · X Skip & next';

  @override
  String get exportPreviewDone => 'Done';

  @override
  String get exportPreviewUndo => 'Undo removal';

  @override
  String get exportPreviewRemove => 'Remove from this export';

  @override
  String exportPreviewIncluded(int included, int total) {
    return '$included of $total clips selected';
  }

  @override
  String get exportPreviewReady => '9:16 portrait preview';

  @override
  String get exportPreviewLoading => 'Generating portrait preview…';

  @override
  String get exportPreviewFailed => 'Could not play this export preview.';

  @override
  String get exportPreviewRetry => 'Retry';

  @override
  String get exportPreviewEmpty => 'Select a clip to preview';

  @override
  String exportPreviewSegment(int number) {
    return 'Video $number';
  }

  @override
  String exportPreviewFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count MP4 files',
      one: '1 MP4 file',
    );
    return '$_temp0';
  }

  @override
  String get exportPreviewUntagged => 'Untagged';

  @override
  String exportPreviewOverlapping(String range) {
    return 'Merged time $range';
  }

  @override
  String get exportPreviewPrepareAll => 'Prepare all previews';

  @override
  String get exportPreviewChecking => 'Checking previews…';

  @override
  String get exportPreviewRemaining => 'Prepare remaining clips';

  @override
  String exportPreviewPreparing(int done, int total) {
    return '$done/$total ready';
  }

  @override
  String exportPreviewPreloading(int done, int total) {
    return 'Generating previews · $done/$total';
  }

  @override
  String exportPreviewPrepared(int done, int total) {
    return 'All ready $done/$total';
  }

  @override
  String exportPreviewPrepareRetry(int retry, int total) {
    return 'Retry $retry unready / $total';
  }

  @override
  String get exportPreviewPrepareCancel => 'Cancel preparation';

  @override
  String get reviewStatusMissed => 'Missed';

  @override
  String get reviewStatusNonShot => 'Non-Shot';

  @override
  String get reviewMarkNonShot => 'Non-Shot';

  @override
  String reviewMarkNonShotShort(String keys) {
    return 'Non-Shot ($keys)';
  }

  @override
  String get reviewMarkNonShotTooltip =>
      'Mark as Non-Shot (not counted as a shot, keeps original video, restorable anytime)';

  @override
  String get reviewRestoreClip => 'Restore';

  @override
  String get reviewRestoreClipTooltip =>
      'Restore to original list and keep points';

  @override
  String get reviewRestoreHint =>
      'Restores the clip to its original list and keeps its points';

  @override
  String reviewNonShotBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Non-Shot · $count clips (not counted as a shot, original video kept)',
      one: 'Non-Shot · 1 clip (not counted as a shot, original video kept)',
    );
    return '$_temp0';
  }

  @override
  String get reviewBackToReview => 'Back to review';

  @override
  String get reviewPointsLabel => 'Points';

  @override
  String get reviewPointsOne => '1PT (FT)';

  @override
  String get reviewPointsThree => '3PT';

  @override
  String get reviewPointsOneBadge => '1PT';

  @override
  String get reviewPointsThreeBadge => '3PT';

  @override
  String reviewPointsTooltipOne(String mod) {
    return 'Mark 1PT (FT); press again or ${mod}0 for default 2PT';
  }

  @override
  String reviewPointsTooltipThree(String mod) {
    return 'Mark 3PT; press again or ${mod}0 for default 2PT';
  }

  @override
  String get reviewTagsLabel => 'Tags';

  @override
  String get reviewFrequentTags => 'Quick tags';

  @override
  String get reviewAddTag => '+ Tag';

  @override
  String reviewNeverNearRimGroup(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips didn\'t reach the rim (not in hit rate)',
      one: '1 clip didn\'t reach the rim (not in hit rate)',
    );
    return '$_temp0';
  }

  @override
  String get reviewNeverNearRimHelp =>
      'The ball never came near the rim in these clips, so they don\'t count as shots. Expand to change them back.';

  @override
  String reviewNonShotFirstHint(String keys) {
    return '\"Missed\" counts toward hit rate. Press V / $keys to mark non-shots—this won\'t delete the original video, and you can restore them anytime from the top bar.';
  }

  @override
  String get reviewInspectorNavHint => 'Space play · ↑↓ nav';

  @override
  String get reviewDecisionKeep => 'Goal';

  @override
  String get reviewDecisionMissed => 'Missed';

  @override
  String shooterWorkspaceMarkedNonShot(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Marked $count clips as Non-Shot',
      one: 'Marked 1 clip as Non-Shot',
    );
    return '$_temp0';
  }

  @override
  String get shortcutsModalSubtitle => 'Grouped by workspace';

  @override
  String get shortcutsTabReview => 'Review';

  @override
  String get shortcutsTabShooters => 'Shooters';

  @override
  String get shortcutsTabPortrait => '9:16 Portrait';

  @override
  String get shortcutsGroupDecision => 'Decisions & Status';

  @override
  String get shortcutsGroupPointsTags => 'Points & Tags';

  @override
  String get shortcutsGroupPlayback => 'Playback & Navigation';

  @override
  String get shortcutsGroupRange => 'Range Editor';

  @override
  String get shortcutsGroupFilterTip => 'Filter Tip';

  @override
  String get shortcutsFilterTipBody =>
      'Unmarked shots count as 2 pts by default. Clips marked as Non-Shot stay in the top Non-Shot tab on the right and can be restored anytime.';

  @override
  String get shortcutsPlatformNote =>
      'On Windows, ⌘ maps to Ctrl and ⌥ maps to Alt';

  @override
  String get shortcutsCloseEsc => 'Close (Esc)';

  @override
  String get shortcutsReviewKeep => 'Mark as goal';

  @override
  String get shortcutsReviewMissed => 'Mark as Missed (counts in hit rate)';

  @override
  String get shortcutsReviewNonShot =>
      'Mark as Non-Shot (not counted as a shot, keeps original video)';

  @override
  String get shortcutsReviewSkip => 'Skip current clip';

  @override
  String get shortcutsReviewUndo => 'Undo last action';

  @override
  String get shortcutsReviewPointOne =>
      'Mark 1PT (FT); press again for default 2PT';

  @override
  String get shortcutsReviewPointThree =>
      'Mark 3PT; press again for default 2PT';

  @override
  String get shortcutsReviewPointClear => 'Clear points (back to default 2PT)';

  @override
  String get shortcutsReviewTags => 'Toggle tags (0 clears)';

  @override
  String get shortcutsReviewShooters => 'Assign shooter (also works on Missed)';

  @override
  String get shortcutsReviewPlay => 'Play / pause current clip';

  @override
  String get shortcutsReviewPrevNext => 'Previous / next clip';

  @override
  String get shortcutsReviewSeek => 'Seek -2s / +2s (add Shift for 0.1s)';

  @override
  String get shortcutsReviewAnnotations => 'Show / hide ball path overlay';

  @override
  String get shortcutsReviewLoop => 'Toggle clip loop';

  @override
  String get shortcutsReviewAudio => 'Mute / volume -10% / +10%';

  @override
  String get shortcutsShooterMove => 'Switch clip';

  @override
  String get shortcutsShooterPlay => 'Play / pause current clip';

  @override
  String get shortcutsShooterOriginal => 'Watch original video';

  @override
  String get shortcutsShooterConfirm => 'Confirm suggested group';

  @override
  String get shortcutsShooterAssign =>
      'Press the letter on a group to assign to shooter 1–18 (A S D F G · Q W E R T · H J K L · Y U I O)';

  @override
  String get shortcutsShooterNonShot =>
      'Mark as Non-Shot (not counted as a shot, keeps original video)';

  @override
  String get shortcutsShooterSelectAll => 'Select all in current group';

  @override
  String get shortcutsShooterUndo => 'Undo last action';

  @override
  String get shortcutsShooterClear => 'Clear selection';

  @override
  String get shortcutsPortraitPrevNext => 'Previous / next clip';

  @override
  String get shortcutsPortraitPlay => 'Play / pause portrait preview';

  @override
  String get shortcutsPortraitKeep => 'Export this clip';

  @override
  String get shortcutsPortraitExclude => 'Skip this clip from export';

  @override
  String get statsTitle => 'Game Stats';

  @override
  String get statsByShooter => 'By Shooter';

  @override
  String get statsByTag => 'By Tag';

  @override
  String get statsExportCsv => 'Export Table (CSV)';

  @override
  String get statsCsvTypeLabel => 'CSV Table';

  @override
  String get statsCsvExported => 'Game stats exported';

  @override
  String statsCsvExportFailed(String error) {
    return 'Could not export CSV: $error';
  }

  @override
  String get statsTotalPoints => 'Total Points';

  @override
  String get statsPointsUnit => 'pts';

  @override
  String get statsDefaultTwoHint => 'Unmarked shots count as 2 pts';

  @override
  String get statsOverallHitRate => 'Overall Hit Rate';

  @override
  String statsEffectiveAttempts(int made, int attempts) {
    return '$made made / $attempts shots';
  }

  @override
  String statsFieldGoalRate(String rate) {
    return '2PT + 3PT $rate';
  }

  @override
  String get statsShotBreakdown => 'Shot breakdown';

  @override
  String statsMadeCount(int count) {
    return '$count Made';
  }

  @override
  String statsMissedCount(int count) {
    return '$count Missed';
  }

  @override
  String statsMissedSplit(int manual, int auto) {
    return 'Marked missed $manual · System missed $auto';
  }

  @override
  String get statsFreeThrowLabel => 'Free Throws (1PT)';

  @override
  String get statsTwoPointLabel => '2-Point (Default)';

  @override
  String get statsThreePointLabel => '3-Point (3PT)';

  @override
  String get statsTableShooterTitle => 'By Shooter';

  @override
  String get statsTableTagTitle => 'By Tag';

  @override
  String get statsTableTagNote =>
      'Multi-tag clips count under each tag; rows do not sum to total';

  @override
  String get statsColShooter => 'Shooter';

  @override
  String get statsColTag => 'Tag';

  @override
  String get statsColPoints => 'Pts';

  @override
  String get statsColMadeAttempts => 'M / A';

  @override
  String get statsColHitRate => 'Hit%';

  @override
  String get statsColTwoPt => '2PT';

  @override
  String get statsColThreePt => '3PT';

  @override
  String get statsColFreeThrow => '1PT';

  @override
  String get statsUnassignedShooter => 'Unassigned';

  @override
  String get statsUntagged => 'Untagged';

  @override
  String get statsTimeBucketsTitle => 'Goals per 10 Minutes';

  @override
  String statsBucketLabel(int start, int end) {
    return '$start–${end}m';
  }

  @override
  String statsBucketSegmentLabel(int segment, int start, int end) {
    return 'Seg $segment $start–${end}m';
  }

  @override
  String statsBucketCount(int count) {
    return '$count';
  }

  @override
  String statsFootnoteWithUnreviewed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count uncertain clips not reviewed yet, excluded from hit rate',
      one: '1 uncertain clip not reviewed yet, excluded from hit rate',
    );
    return '$_temp0 · Unmarked shots count as 2 pts';
  }

  @override
  String get statsFootnoteDefaultTwo =>
      'Unmarked shots count as 2 pts by default';

  @override
  String statsFootnoteNonShots(int total, int manual, int auto) {
    return 'Not counted: $total non-shots ($manual manual · $auto didn\'t reach rim)';
  }

  @override
  String get mobileReviewHintNonShot =>
      '\"Missed\" counts in hit rate. Tap \"Non-Shot\" below for non-shots—keeps the original video, restorable anytime from the \"Non-Shot\" tab above.';

  @override
  String get mobileReviewPointsHint => 'Default 2PT';

  @override
  String mobileReviewMoreTitle(int index) {
    return 'Clip #$index · More Actions';
  }

  @override
  String get mobileReviewEditNote => 'Add or edit note';

  @override
  String get mobileReviewMarkNonShotTitle => 'Mark as Non-Shot';

  @override
  String get mobileReviewMarkNonShotDesc =>
      'Not counted in hit rate, keeps original video, restorable anytime';

  @override
  String mobileReviewViewNonShots(int count) {
    return 'View Non-Shot clips ($count)';
  }

  @override
  String get mobileReviewGoRestore => 'Restore';

  @override
  String mobileReviewRestoreSheetTitle(int count) {
    return 'Non-Shot Clips ($count)';
  }

  @override
  String get mobileReviewRestoreSheetDesc =>
      'Original video is kept. Tap Restore to return clips to their original list with points intact.';

  @override
  String mobileReviewRestoreWasStatus(String status) {
    return 'Was: $status';
  }

  @override
  String get mobileReviewAllNonShotEmpty => 'No active clips to review';

  @override
  String mobileReviewAllNonShotDetail(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips are marked as Non-Shot and can be restored anytime.',
      one: '1 clip is marked as Non-Shot and can be restored anytime.',
    );
    return '$_temp0';
  }

  @override
  String get mobileReviewRestoredAll => 'All clips restored';

  @override
  String get mobileReviewGoalButton => 'Goal';

  @override
  String get mobileReviewMarkGoalButton => 'Mark Goal';

  @override
  String get mobileReviewMarkMissedButton => 'Mark Missed';

  @override
  String get mobileReviewRestoreOriginalButton => 'Restore';

  @override
  String get mobileReviewNonShotEmptyTitle => 'No Non-Shot clips';

  @override
  String get mobileReviewNonShotEmptyDetail =>
      'Tap \"Non-Shot\" below to move non-shot clips here. Original video is kept and clips can be restored anytime.';

  @override
  String get mobileReviewMissedDone => 'Missed';

  @override
  String get mobileReviewTileManualMissed => 'Marked missed';

  @override
  String get mobileReviewTileAutoMissed => 'System missed';

  @override
  String get mobileReviewTileNotNearRim => 'Didn\'t reach rim';

  @override
  String get mobileStatsShareCsv => 'Share CSV';

  @override
  String get mobileStatsEntryAction => 'View / Share CSV';

  @override
  String mobileStatsEntrySummary(
    int points,
    String rate,
    int made,
    int attempts,
  ) {
    return '$points pts · Hit $rate ($made/$attempts)';
  }

  @override
  String get mobileStatsEntryEmpty => '0 pts · Hit —';

  @override
  String get mobileStatsSortedByPoints => 'Sorted by pts';

  @override
  String mobileStatsMissedSplit(int manual, int auto) {
    return 'Marked missed $manual · System missed $auto';
  }

  @override
  String mobileStatsUnreviewedLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count uncertain clips not reviewed yet, excluded from hit rate',
      one: '1 uncertain clip not reviewed yet, excluded from hit rate',
    );
    return '$_temp0';
  }

  @override
  String mobileStatsCsvShareFailed(String error) {
    return 'Could not share CSV: $error';
  }

  @override
  String mobileStatsTimeBucketsCustom(int minutes) {
    return 'Goals per $minutes Minutes';
  }

  @override
  String get mobileExportNonShotExcluded =>
      'Non-shot clips skipped automatically';

  @override
  String get reviewInspectorEmptyHint =>
      'No clips match this filter. Switch tabs above to view others.';

  @override
  String get exportTabClips => 'Export Clips';

  @override
  String get exportTabStats => 'Game Stats';

  @override
  String get exportViewFullStats => 'Full stats';

  @override
  String get exportStatsEmptyTitle => 'No game stats yet';

  @override
  String get exportStatsEmptyBody =>
      'Points and hit rate will appear here once clips are found.';

  @override
  String get statsShooterUnassignedMissNotice =>
      'Auto-grouping only covers made shots, so individual hit rates stay hidden while misses are unassigned.';

  @override
  String get statsHitRateHelpBody =>
      'Why do individual hit rates show —?\nAuto shooter grouping only detects made shots, so missed shots stay under Unassigned. Counting makes alone would show 100% for everyone, which isn\'t useful.\n\nTo see a player\'s real hit rate, just two steps:\n1. Open the Missed tab in Review and assign their missed shots (use A–L keys for quick assignment);\n2. Press Delete on clips that aren\'t shots to mark them as Non-Shot for cleaner numbers.';

  @override
  String get statsHitRateHelpTooltip => 'Why does this show —?';

  @override
  String statsMadeWithShare(int made, String share) {
    return '$made made · $share';
  }

  @override
  String get statsMadeOnlyZero => '0 made';

  @override
  String get statsHighlightsTitle => 'Game Highlights';

  @override
  String get statsHighlightScoringLeader => 'Top Scorer';

  @override
  String statsHighlightScoringLeaderDetail(int points, int made, String share) {
    return '$points pts ($made made, $share of team)';
  }

  @override
  String get statsHighlightLongestStreak => 'Longest Make Streak';

  @override
  String statsHighlightStreakValue(int count) {
    return '$count in a row';
  }

  @override
  String statsHighlightStreakSegment(int segment, String range) {
    return 'Part $segment · $range';
  }

  @override
  String get statsHighlightHottestPeriod => 'Hottest Stretch';

  @override
  String statsHighlightPeriodValue(String period, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count made',
      one: '1 made',
    );
    return '$period · $_temp0';
  }

  @override
  String get statsHighlightThreePointLeader => '3PT Leader';

  @override
  String statsHighlightThreePointValue(String name, int made) {
    String _temp0 = intl.Intl.pluralLogic(
      made,
      locale: localeName,
      other: '$made threes',
      one: '1 three',
    );
    return '$name · $_temp0';
  }

  @override
  String get statsHighlightFreeThrowLeader => 'Free Throw Leader';

  @override
  String statsHighlightFreeThrowValue(String name, int made) {
    String _temp0 = intl.Intl.pluralLogic(
      made,
      locale: localeName,
      other: '$made FTs',
      one: '1 FT',
    );
    return '$name · $_temp0';
  }

  @override
  String get statsHighlightScoringMix => 'Scoring Mix';

  @override
  String statsHighlightScoringMixValue(
    String twoShare,
    String threeShare,
    String ftShare,
  ) {
    return '2PT $twoShare · 3PT $threeShare · FT $ftShare';
  }

  @override
  String get projectTotalClips => 'All clips';

  @override
  String get projectExportReadyClips => 'Ready to export';

  @override
  String get homeStatusUncounted => 'Uncounted';

  @override
  String get privacyNote => 'Privacy';

  @override
  String mobileStatsShowOtherRows(int count) {
    return 'Show $count more rows';
  }

  @override
  String get mobileStatsCollapseRows => 'Show fewer';

  @override
  String get mobileReviewPlaybackAssist => 'Playback tools';

  @override
  String get mobileReviewAutoReplay => 'Auto replay';

  @override
  String get mobileReviewShowTrajectory => 'Show trajectory';

  @override
  String get mobileExportClipsDetail => 'Save each clip separately';

  @override
  String get mobileExportMergedDetail => 'Join clips in time order';

  @override
  String get mobileExportLabelsDetail => 'Create a video for each selected tag';

  @override
  String mobileExportOmittedClips(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips not exported',
      one: '1 clip not exported',
    );
    return '$_temp0';
  }

  @override
  String get mobileStatsHighlightTopTag => 'Top Scoring Tag';

  @override
  String mobileStatsHighlightTopTagValue(String name, int points, int made) {
    return '$name · $points pts · $made made';
  }

  @override
  String get mobileStatsHighlightPrimaryScoring => 'Primary Scoring';

  @override
  String mobileStatsHighlightPrimaryScoringValue(
    String category,
    int points,
    String share,
  ) {
    return '$category · $points pts ($share)';
  }

  @override
  String get mobileExportOriginalShortDesc => 'No crop · faster';

  @override
  String get mobileExportPortraitShortDesc => 'Re-encodes · slower';

  @override
  String get mobileExportPortraitDesktopTip =>
      'For full games, auto shooter grouping & faster portrait export, try BHE Desktop';

  @override
  String get mobileDesktopLearnMore => 'Desktop app';

  @override
  String get mobileDesktopMenuEntry => 'Better on Desktop';

  @override
  String get mobileProjectListDesktopTip =>
      'Long game or portrait tracking? Review & export faster on BHE Desktop';

  @override
  String get mobileDesktopSheetTitle => 'BHE Desktop';

  @override
  String get mobileDesktopSheetSubtitle =>
      'Phone is great for quick clips; for full games and heavy edits, BHE Desktop saves time on Mac & Windows.';

  @override
  String get mobileDesktopBenefitReviewTitle => 'Big-screen keyboard review';

  @override
  String get mobileDesktopBenefitReviewBody =>
      'Step through clips and mark shots with shortcuts in minutes.';

  @override
  String get mobileDesktopBenefitShootersTitle => 'Auto shooter grouping';

  @override
  String get mobileDesktopBenefitShootersBody =>
      'Group shots by player automatically for per-player highlights and stats.';

  @override
  String get mobileDesktopBenefitExportTitle =>
      'Smooth portrait tracking & faster export';

  @override
  String get mobileDesktopBenefitExportBody =>
      'Hardware-accelerated 9:16 ball tracking and rapid full-game exports.';

  @override
  String get mobileDesktopStoreGuide =>
      'Search \"BHE\" on the Mac App Store or on your computer';

  @override
  String get mobileDesktopOfficialSiteLabel => 'Official website';

  @override
  String get mobileDesktopCopyUrl => 'Copy website';

  @override
  String get mobileDesktopUrlCopied => 'Website copied';

  @override
  String get shooterRememberOption => 'Save to regular roster';

  @override
  String get shooterReferencePickHint =>
      'Confirm and choose 1–2 clear shot reference photos';

  @override
  String shooterReferenceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reference photos saved',
      one: '$count reference photo saved',
    );
    return '$_temp0';
  }

  @override
  String get shooterNoReference => 'Name only · no photos yet';

  @override
  String get shooterRosterNameConflict =>
      'This list already has a player with that name. Change the name or explicitly choose the existing player.';

  @override
  String get shooterDeleteReference => 'Delete this reference photo';

  @override
  String shooterPrepareRosterMembers(String names) {
    return 'Current regular players: $names';
  }

  @override
  String shooterPrepareRosterReady(int count) {
    return '$count players have reference photos. They are easier to recognize next time in the same jerseys.';
  }

  @override
  String get shooterPrepareRosterEmpty =>
      'The current regular player list has no reference photos yet.';

  @override
  String get shooterRememberCreateMember => 'Create a regular player';

  @override
  String shooterReferencePhotoLabel(int index) {
    return 'Reference photo $index';
  }

  @override
  String get shooterRosterHelp =>
      'Choose a game roster to recognize players across games. When renaming a group, select “Save to regular roster” to add reference photos; matching uses them in a new game or after you choose “Regroup”. Switching rosters does not change clips assigned manually.';

  @override
  String get shooterRosterHasReferences => 'Reference photos available';

  @override
  String get shooterRosterNoReferences => 'No reference photos yet';

  @override
  String get reviewShooterGuide =>
      'Tap “Change shooter”, or just press a letter key (the keys are listed in the Change shooter menu), to label a clip, with no recognition or roster needed first. After automatic recognition, similar clips from this game are suggested so you can check and assign them in one step. To save a player to your regular roster with reference photos, open “View groups”, rename the group and select “Save to regular roster”.';

  @override
  String get reviewFilterGuide =>
      'Switch between Goals, Suspect, Missed, Non-Shot, and All. All includes every status. The three decisions can be switched directly; exports default to Goals only.';

  @override
  String get reviewShortcutsGuide =>
      'C marks Goal, X marks Missed, and V marks Non-Shot. Shift+P previews around the rim; Shift+F shows the full attempt. Tags use 1–9; shooter keys are A–G / Q–T / H–L / Y–O; B clears the shooter assignment.';

  @override
  String get exportModeGuide =>
      'Merge clips into one video or export each clip separately. Tagged clips can also be exported by tag. After grouping by shooter, you can export one video per shooter.';

  @override
  String get exportPortraitGuide =>
      'Landscape keeps the full view by default. Choose “9:16 Portrait” to keep the ball centered for phone videos; preview first to fine-tune the framing.';

  @override
  String get filmingGuideButton => 'Filming guide';

  @override
  String get filmingGuideMenu => 'How to film better';

  @override
  String get shooterNewRoster => '+ New roster';

  @override
  String get shooterNewRosterName => 'Roster name';

  @override
  String get shooterSaveNamedAsRoster =>
      'Save named players from this game as a roster';

  @override
  String get shooterSaveCurrentAsRoster => 'Save as roster';

  @override
  String shooterRosterSavedNamed(String name) {
    return 'Saved as “$name” with this game\'s named players.';
  }

  @override
  String get shooterNameHint => 'Enter player name...';

  @override
  String shooterShirtBlack(int n) {
    return 'Black $n';
  }

  @override
  String shooterShirtWhite(int n) {
    return 'White $n';
  }

  @override
  String shooterShirtGray(int n) {
    return 'Gray $n';
  }

  @override
  String shooterShirtRed(int n) {
    return 'Red $n';
  }

  @override
  String shooterShirtOrange(int n) {
    return 'Orange $n';
  }

  @override
  String shooterShirtYellow(int n) {
    return 'Yellow $n';
  }

  @override
  String shooterShirtGreen(int n) {
    return 'Green $n';
  }

  @override
  String shooterShirtBlue(int n) {
    return 'Blue $n';
  }

  @override
  String shooterShirtPurple(int n) {
    return 'Purple $n';
  }

  @override
  String get shooterRosterCreateError =>
      'Enter a unique roster name and try again.';

  @override
  String get shooterNoRosterGuide =>
      'Choose or create a regular roster to reuse names and shortcuts across games.';

  @override
  String get shooterOpenRoster => 'Open game roster';

  @override
  String get shooterAutoStart => 'Auto-ID';

  @override
  String get shooterAutoGoals => 'Auto-ID (Goals)';

  @override
  String get shooterManual => 'Manual';

  @override
  String get shooterAutoGoalsHint =>
      'Defaults to goals and top suspect clips (skipping likely misses). You can also label clips by hand with Change shooter.';

  @override
  String get shooterManualHint =>
      'Choose or create a roster to assign players without automatic recognition.';

  @override
  String get shooterAutoIncludeSuspect =>
      'Include suspect clips (skip likely misses)';

  @override
  String get shooterAutoSupplement =>
      'New clips? Open ⋯ → “Run shooter recognition again” to cover them.';

  @override
  String get shooterFoldSmallGroups => 'Fold small';

  @override
  String shooterAcceptSuggestion(String name) {
    return 'Could this be $name? Apply';
  }

  @override
  String get shooterGuideManualAuto =>
      'Defaults to goals and top suspect clips (skipping likely misses), or skip recognition and label players by hand with Change shooter or letter keys.';

  @override
  String get shooterNoReferenceAvailable =>
      'No clear shot reference is available in this group. Select a clip with a clear shot, or turn off saving to the roster.';

  @override
  String shooterLikeBoth(int groups, int clips, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      groups,
      locale: localeName,
      other: '$groups unnamed groups',
      one: '1 unnamed group',
    );
    String _temp1 = intl.Intl.pluralLogic(
      clips,
      locale: localeName,
      other: '$clips pending clips',
      one: '1 pending clip',
    );
    return '$_temp0 and $_temp1 may be $name';
  }

  @override
  String shooterLikeGroupsOnly(int groups, int total, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      groups,
      locale: localeName,
      other: '$groups unnamed groups',
      one: '1 unnamed group',
    );
    String _temp1 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total clips',
      one: '1 clip',
    );
    return '$_temp0 ($_temp1) may be $name';
  }

  @override
  String shooterLikeClipsOnly(int clips, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      clips,
      locale: localeName,
      other: '$clips pending clips',
      one: '1 pending clip',
    );
    return '$_temp0 may be $name';
  }

  @override
  String shooterLikeMore(int count) {
    return '$count more';
  }

  @override
  String get shooterLikeReview => 'Review and assign';

  @override
  String get shooterLikeCollapse => 'Hide';

  @override
  String get shooterLikeDismiss => 'Not now';

  @override
  String shooterLikePersonTitle(String name) {
    return 'Looks like $name';
  }

  @override
  String shooterLikeGroupTile(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips',
      one: '1 clip',
    );
    return 'Unnamed group · $_temp0';
  }

  @override
  String shooterLikeAssign(String name, int count) {
    return 'Assign to $name ($count)';
  }

  @override
  String get shooterLikeSelectAll => 'Select all';

  @override
  String get shooterLikeClear => 'Clear';

  @override
  String get shooterLikeUncheckHint =>
      'Uncheck any that look wrong and assign the rest in one step. You can undo it.';

  @override
  String shooterLikeReviewHint(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more pending clips',
      one: '1 more pending clip',
    );
    return '$_temp0 may be $name';
  }

  @override
  String get shooterLikeReviewAction => 'Review';

  @override
  String get shooterZoomTooltip => 'Enlarge the shooter close-up';

  @override
  String get shooterQuickAssign => 'Assign to';

  @override
  String shooterQuickAssignTip(String name) {
    return 'Move the selected clips to $name';
  }

  @override
  String shooterRosterHiddenHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more roster regulars have no clips yet.',
      one: '1 more roster regular has no clips yet.',
    );
    return '$_temp0 Select clips to assign them directly.';
  }

  @override
  String get shooterRosterRegulars => 'Roster regulars';

  @override
  String get shooterCreateGroupRegulars => 'Or pick a roster player';

  @override
  String get shooterRosterChipTip => 'Change game roster';

  @override
  String shooterRosterSyncLabel(int count) {
    return 'Add to roster · $count';
  }

  @override
  String shooterRosterSyncTip(int count, String roster) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'this game\'s $count new players',
      one: 'this game\'s new player',
    );
    return 'Add $_temp0 to “$roster”';
  }

  @override
  String shooterRosterSynced(int count, String roster) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new players',
      one: '1 new player',
    );
    return 'Added $_temp0 to “$roster”. Existing members are unchanged.';
  }

  @override
  String shooterRosterSwitchedManual(String name) {
    return 'Switched to “$name”. You can already assign players with letter keys such as A, S, D, no recognition needed.';
  }

  @override
  String shooterRosterSwitchedKeep(String name) {
    return 'Switched to “$name”. Clips you labeled by hand are kept and automatic names are cleared. To auto-match with the new roster, choose “Re-run shooter recognition”.';
  }

  @override
  String shooterKeptKeysHint(String keys) {
    return 'Kept keys: $keys';
  }

  @override
  String get shooterKeptKeysSeparator => ', ';

  @override
  String get shooterRosterDialogTitle => 'Game Roster';

  @override
  String get shooterRosterDialogSubtitle =>
      'Regulars get fixed shortcuts right away. Players with saved photos match first in new games.';

  @override
  String get shooterRosterSearchPlaceholder => 'Search rosters or players...';

  @override
  String get shooterRosterSavedSection => 'Saved rosters';

  @override
  String shooterRosterCount(int count) {
    return '$count';
  }

  @override
  String get shooterRosterActiveBadge => 'Active';

  @override
  String shooterRosterMetaWithRefs(int count, int refs) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count players',
      one: '1 player',
    );
    return '$_temp0 · $refs with photo';
  }

  @override
  String shooterRosterMetaNoRefs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count players',
      one: '1 player',
    );
    return '$_temp0 · No photos';
  }

  @override
  String get shooterRosterSearchEmpty => 'No matching rosters or players';

  @override
  String get shooterRosterNoneTitle => 'No roster for this game';

  @override
  String get shooterRosterNoneMeta => 'Temporary names for this game';

  @override
  String get shooterRosterNewButton => '+ New roster';

  @override
  String get shooterRosterCreateEmpty => 'Create empty roster';

  @override
  String shooterRosterDetailCount(int count, int refs) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count regulars',
      one: '1 regular',
    );
    return '$_temp0 · $refs with photo';
  }

  @override
  String get shooterRosterManage => 'Manage';

  @override
  String get shooterRosterRename => 'Rename roster';

  @override
  String get shooterRosterDelete => 'Delete roster';

  @override
  String shooterRosterDeleteBody(String name) {
    return 'Deleting “$name” removes this roster and its saved reference photos. Clips already labeled in this game stay unchanged.';
  }

  @override
  String shooterRosterUnsyncedBanner(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count named players aren\'t in “$name” yet',
      one: '1 named player isn\'t in “$name” yet',
    );
    return '$_temp0';
  }

  @override
  String get shooterRosterSyncOneClick => 'Add to roster';

  @override
  String get shooterRosterRemoveMember => 'Remove from roster';

  @override
  String get shooterRosterMembersEmpty => 'No players yet. Add one below.';

  @override
  String shooterRosterAddPlaceholder(String name) {
    return 'Add a player to “$name”...';
  }

  @override
  String get shooterRosterAddButton => '+ Add';

  @override
  String shooterRosterDuplicateMember(String name) {
    return '“$name” is already in this roster.';
  }

  @override
  String get shooterRosterNoneDetailTitle => 'No roster selected';

  @override
  String get shooterRosterNoneLead => 'Best for one-off pickup games';

  @override
  String get shooterRosterNoneBody1 =>
      'Names stay in this game only. No regular shortcuts apply, and players won\'t be added to any saved roster.';

  @override
  String get shooterRosterNoneBody2 =>
      'If you\'ll play together again, save them as a new roster anytime.';

  @override
  String get shooterRosterFooterTip =>
      'Switching rosters won\'t change clips you already labeled';

  @override
  String shooterRosterSwitchTo(String name) {
    return 'Switch to “$name”';
  }

  @override
  String get shooterRosterClearSelection => 'Use no roster';

  @override
  String get shooterRosterDone => 'Done';

  @override
  String shooterZeroRegularsToggle(int count) {
    return 'Absent regulars ($count)';
  }

  @override
  String get shooterRerunFull => 'Re-run all (full)';

  @override
  String get shooterRerunFullImpact =>
      'Skips old cached features and re-extracts every clip with the latest engine. Your clips and manual shooter assignments will be kept.';

  @override
  String get shooterErrNoCandidates =>
      'No goal or suspect clips are ready for recognition yet. Finish detection or add clips first.';

  @override
  String get shooterErrSourcesFailed =>
      'Could not read the source video. Check whether the file was moved or deleted.';

  @override
  String get shooterErrInterrupted =>
      'The last recognition run was interrupted. Try again to continue.';

  @override
  String get shooterSectionPending => 'To review';

  @override
  String shooterSectionRoster(String name) {
    return 'Regulars · $name';
  }

  @override
  String get shooterSectionReorderHint => 'Drag to reorder';

  @override
  String get shooterSectionNamed => 'Named players';

  @override
  String get shooterSectionGuests => 'Other players';

  @override
  String get shooterSectionGuestsHint => 'Auto keys';

  @override
  String get shooterSectionUnnamed => 'Unnamed groups';

  @override
  String shooterMergeRenameTitle(String name) {
    return 'Merge into existing “$name”?';
  }

  @override
  String shooterMergeRenameBody(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips',
      one: '1 clip',
    );
    return '“$name” already exists. If you merge, the $_temp0 in this group move to “$name” and this group is removed.';
  }

  @override
  String get shooterMergeAction => 'Merge';

  @override
  String get shooterRerunConfirm => 'Re-run shooter recognition';

  @override
  String shooterExportPendingSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more clips are unidentified and will not be exported',
      one: '1 more clip is unidentified and will not be exported',
    );
    return '$_temp0';
  }

  @override
  String get shooterExportOrganize => 'Organize';

  @override
  String get shooterRosterEmptyList =>
      'No saved rosters yet. Tap “+ New roster” below to save the people you play with, then reuse them next time.';

  @override
  String shooterRosterRemoveMemberTitle(String name) {
    return 'Remove “$name” from the roster?';
  }

  @override
  String get shooterRosterRemoveMemberBody =>
      'Reference photos shared across games are deleted too. Clips already labeled in this game stay.';

  @override
  String get shooterRosterRemoveAction => 'Remove';

  @override
  String get shooterDeleteReferenceTitle => 'Delete this reference photo?';

  @override
  String get shooterDeleteReferenceBody =>
      'This photo is shared across games and will no longer be used to recognize them automatically. Clips already labeled in this game stay.';

  @override
  String get shooterDeleteAction => 'Delete';

  @override
  String get shooterCancelledKeep =>
      'Recognition cancelled. Your earlier groups are kept.';

  @override
  String shooterRosterChipNamed(String name) {
    return 'Roster · $name';
  }

  @override
  String get shooterRosterChipEmpty => 'Pick roster';

  @override
  String get projectDetails => 'Project details';

  @override
  String get openSourceVideoLocation => 'Open video location';

  @override
  String get openSourceVideoMissingHint => 'Original video moved';

  @override
  String get openProjectDataFolder => 'Open data folder';

  @override
  String projectInfoMetaCreatedUpdated(String created, String updated) {
    return 'Created $created · Updated $updated';
  }

  @override
  String get projectInfoSourceSection => 'Source video';

  @override
  String projectInfoSourceCount(int count) {
    return 'Source videos ($count)';
  }

  @override
  String projectInfoExpandVideos(int count) {
    return 'Show all $count videos';
  }

  @override
  String get projectInfoCollapseVideos => 'Collapse';

  @override
  String get projectInfoSourceMovedTitle => 'Original video moved';

  @override
  String get projectInfoSourceMovedDesc =>
      'The original file was moved or deleted. Analysis records are kept; relink it to restore playback and export.';

  @override
  String get projectInfoSourceMissingShort => 'File not found at original path';

  @override
  String get projectInfoRelink => 'Relink';

  @override
  String get projectInfoOpenLocation => 'Reveal';

  @override
  String get projectInfoCopyPath => 'Copy path';

  @override
  String get projectInfoCopied => 'Path copied';

  @override
  String get projectInfoLandscape => 'Landscape';

  @override
  String get projectInfoPortrait => 'Portrait';

  @override
  String projectInfoCodecColor(String codec, String color) {
    return 'Codec: $codec · Color: $color';
  }

  @override
  String projectInfoCodecOnly(String codec) {
    return 'Codec: $codec';
  }

  @override
  String get projectInfoColorDolbyVision => 'Dolby Vision';

  @override
  String get projectInfoAnalysisSection => 'Analysis & recognition';

  @override
  String get projectInfoAnalysisModeLabel => 'Analysis mode';

  @override
  String get projectInfoAnalysisModeStandard => 'Standard analysis';

  @override
  String get projectInfoAnalysisModeFast => 'Fast analysis';

  @override
  String get projectInfoAnalysisDurationLabel => 'Analysis time';

  @override
  String get projectInfoAnalysisCompletedLabel => 'Completed';

  @override
  String get projectInfoAnalysisDeviceLabel => 'Device';

  @override
  String get projectInfoGpuAccelerated => 'GPU accelerated';

  @override
  String get projectInfoCpuMode => 'CPU mode';

  @override
  String get projectInfoNotRecorded => 'Not recorded';

  @override
  String projectInfoClipsTotal(int count) {
    return '$count clips';
  }

  @override
  String projectInfoClipsGoals(int count) {
    return '$count made';
  }

  @override
  String projectInfoClipsSuspect(int count) {
    return '$count unsure';
  }

  @override
  String projectInfoClipsExcluded(int count) {
    return '$count missed';
  }

  @override
  String projectInfoClipsNonShot(int count) {
    return '$count non-shot';
  }

  @override
  String projectInfoClipsReviewed(int count) {
    return '$count reviewed';
  }

  @override
  String get projectInfoShooterLabel => 'Shooter groups';

  @override
  String get projectInfoShooterNotRun => 'Not grouped yet';

  @override
  String projectInfoShooterSummary(int groups, int pending) {
    return '$groups groups · $pending pending';
  }

  @override
  String projectInfoShooterSummaryWithTime(
    int groups,
    int pending,
    String time,
  ) {
    return '$groups groups · $pending pending · $time';
  }

  @override
  String get projectInfoRosterLabel => 'Roster';

  @override
  String get projectInfoNoRoster => 'No roster';

  @override
  String get projectInfoStorageSection => 'Project data & storage';

  @override
  String get projectInfoStorageNote => 'Original video untouched';

  @override
  String get projectInfoOpenDataDir => 'Open folder';

  @override
  String get projectInfoCleanableLabel => 'Cleanable cache';

  @override
  String projectInfoCleanableBreakdown(
    String proxies,
    String portrait,
    String previews,
    String detections,
  ) {
    return 'Proxies $proxies · Portrait $portrait · Previews $previews · Detections $detections';
  }

  @override
  String get projectInfoRetainedLabel => 'Kept safe';

  @override
  String projectInfoRetainedBreakdown(
    String db,
    String shooter,
    String exports,
  ) {
    return 'Database $db · Shooters $shooter · Exports $exports';
  }

  @override
  String projectInfoCleanCacheButton(String size) {
    return 'Clean preview cache (free $size)';
  }

  @override
  String get projectInfoCleanCacheZero => 'Nothing to clean';

  @override
  String get projectInfoCleanCacheBusy => 'Wait for active jobs to finish';

  @override
  String get projectInfoCleanConfirmTitle => 'Clean preview cache?';

  @override
  String projectInfoCleanConfirmBody(String size) {
    return 'This removes about $size of cache files. Review decisions, shooter groups, and exported videos are kept. Previews rebuild automatically when needed.';
  }

  @override
  String get projectInfoCleanConfirmMissingWarning =>
      'Original video moved: after cleaning local previews, cached clips cannot be played until you relink the original video.';

  @override
  String get projectInfoCleanConfirmAction => 'Clean cache';

  @override
  String projectInfoCleanSuccess(String size) {
    return 'Preview cache cleaned, freed $size';
  }

  @override
  String projectInfoCleanFailed(String error) {
    return 'Failed to clean cache: $error';
  }

  @override
  String projectInfoRecentExport(
    String mode,
    int count,
    String size,
    String time,
  ) {
    return 'Latest export: $mode · $count clips · $size · $time';
  }

  @override
  String get projectInfoNoExports => 'No exports yet';

  @override
  String get projectInfoExportModeMerge => 'Merged';

  @override
  String get projectInfoExportModeSeparate => 'Separate';

  @override
  String get projectInfoExportModeByShooter => 'By shooter';

  @override
  String get projectInfoExportModeByTag => 'By tag';

  @override
  String projectInfoLoadFailed(String error) {
    return 'Could not load project details: $error';
  }

  @override
  String get projectInfoRelinkSuccess => 'Original video relinked';

  @override
  String get projectInfoRelinkSourceChanged =>
      'The selected file does not match the original video for this project. Please select the original file, or create a new project to use a different video.';

  @override
  String projectInfoRelinkFailed(String error) {
    return 'Failed to relink: $error';
  }

  @override
  String get projectInfoStatusMissing => 'Video missing';

  @override
  String get projectInfoStatusExported => 'Exported';

  @override
  String get projectInfoStatusPending => 'Pending review';

  @override
  String get projectInfoStatusEmpty => 'No clips';

  @override
  String get projectInfoStatusAnalyzing => 'Analyzing';

  @override
  String get projectInfoLoading => 'Loading project details…';

  @override
  String get videoRotate90 => 'Rotate 90°';

  @override
  String get videoRotateTooltip =>
      'Rotate 90° clockwise (original video is not modified)';

  @override
  String get videoRotateDisabledDetectingRoi =>
      'Detecting hoop area; rotation will be available once finished';

  @override
  String get videoRotateDisabledBusy =>
      'Another task is running; rotation will be available once finished';

  @override
  String get videoRotateRedetectRoi => 'Auto-detect hoop';

  @override
  String get videoRotateConfirmTitle =>
      'Rotate video and clear analysis results?';

  @override
  String get videoRotateConfirmBody =>
      'Rotating the video clears existing clips, review results, hoop regions, shooter assignments, and reference photos saved from this game for this video so you can re-analyze with the new orientation. Your original video file will not be modified.';

  @override
  String get videoRotateConfirmAction => 'Rotate & Clear';

  @override
  String videoRotateNoticeWithRoi(int degrees) {
    return 'Rotated to $degrees°. Please confirm the hoop area again.';
  }

  @override
  String get videoRotateNoticeResetWithRoi =>
      'Restored original orientation. Please confirm the hoop area again.';

  @override
  String videoRotateNoticeAngle(int degrees) {
    return 'Rotated to $degrees°';
  }

  @override
  String get videoRotateNoticeReset => 'Restored original orientation';

  @override
  String projectInfoRotated(int degrees) {
    return 'Rotated $degrees°';
  }

  @override
  String get missingVideoLocateTitle => 'Original video not found';

  @override
  String missingVideoLocateBodyWithName(String fileName) {
    return 'Could not find \"$fileName\" (it may have been moved or renamed). Select the original video file to keep all review decisions, hoop region, and shooter assignments, or open the project first to view existing records.';
  }

  @override
  String get missingVideoLocateBody =>
      'The original video file may have been moved or renamed. Select the original video file to keep all review decisions, hoop region, and shooter assignments, or open the project first to view existing records.';

  @override
  String get missingVideoOpenWithoutRelink => 'Open project anyway';

  @override
  String get missingVideoLocateAction => 'Locate original video';

  @override
  String get relinkDifferentVideoConfirmTitle =>
      'Selected video differs from original — replace and clear?';

  @override
  String get relinkDifferentVideoConfirmBody =>
      'The selected file is not the original video for this project. Replacing it will permanently clear existing clips, review results, hoop region, shooter assignments, and reference photos saved from this game. Cancel and select the original video file if you want to keep your work.';

  @override
  String get relinkDifferentVideoConfirmAction => 'Replace and clear';

  @override
  String get importAutoDetectRoiNotFound =>
      'No hoop detected automatically. Drag directly on the frame to select the hoop area.';

  @override
  String get shooterRosterNameDuplicate =>
      'A roster with that name already exists. Please choose another name.';

  @override
  String get shooterRosterNameEmpty => 'Roster name cannot be empty.';
}
