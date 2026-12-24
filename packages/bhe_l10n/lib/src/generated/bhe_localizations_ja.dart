// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'bhe_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class BheLocalizationsJa extends BheLocalizations {
  BheLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get reviewMomentPreview => 'ゴール前後を確認';

  @override
  String get reviewFullClip => 'シュート全体を見る';

  @override
  String get reviewInvalidClipRange =>
      '有効な時間を入力してください。範囲は動画内で、長さは1秒以上である必要があります。';

  @override
  String reviewRangeOpenFailed(String error) {
    return 'プレビューを一時停止して範囲編集を開けませんでした：$error';
  }

  @override
  String get appName => 'BHE';

  @override
  String get navProject => 'プロジェクト';

  @override
  String get navImport => '読み込み';

  @override
  String get navReview => '確認';

  @override
  String get prepareOptionsTitle => '解析後にまとめて準備';

  @override
  String get preparePortrait => '縦型ボール追跡';

  @override
  String get prepareShooter => 'シューター分け';

  @override
  String get preparePortraitDescription => '解析後に9:16の縦型プレビューを作成します（解析時間が増えます）';

  @override
  String get prepareShooterDescription =>
      'ゴールと要確認クリップ（ミス可能性は除く）をシューターごとに自動分類します（解析時間が増えます）';

  @override
  String get prepareExportLocked => '解析とバックグラウンド処理が完了すると書き出せます';

  @override
  String get prepareBackground => 'バックグラウンド処理中';

  @override
  String get prepareDetails => '準備の詳細';

  @override
  String get prepareKeepReviewing => '確認を続けられます';

  @override
  String prepareAnalysisProgress(int done, int total) {
    return '動画解析 · $done / $total 本完了';
  }

  @override
  String prepareClipProgress(int done, int total) {
    return '$done / $total クリップ処理済み';
  }

  @override
  String prepareEstimate(int seconds) {
    return '残り約 $seconds 秒';
  }

  @override
  String prepareEstimateSecondsShort(int seconds) {
    return '残り約 $seconds 秒';
  }

  @override
  String prepareEstimateMinutes(int minutes) {
    return '残り約 $minutes 分';
  }

  @override
  String prepareEstimateHours(int hours, int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: ' $minutes 分',
      zero: '',
    );
    return '残り約 $hours 時間$_temp0';
  }

  @override
  String get prepareQueued => '待機中';

  @override
  String get prepareWorking => '処理中';

  @override
  String get prepareCompleted => '完了';

  @override
  String get prepareSkipped => '処理不要';

  @override
  String get prepareFailed => '失敗';

  @override
  String get prepareCancelled => 'キャンセル済み';

  @override
  String get preparePaused => 'バックグラウンド処理を一時停止中';

  @override
  String get preparePausing => '現在の動画の解析終了後に一時停止';

  @override
  String get prepareCancelling => '準備を停止しています';

  @override
  String get prepareCancel => 'バックグラウンド処理をキャンセル';

  @override
  String get prepareExitDescription =>
      '終了するとバックグラウンド処理を一時停止します。プロジェクトを再度開くと続行できます。';

  @override
  String get prepareExit => '進捗を保存して終了';

  @override
  String get preparePause => 'この動画の解析後に一時停止';

  @override
  String get prepareContinue => '処理を続行';

  @override
  String get prepareRetry => '再試行';

  @override
  String get prepareFailureTitle => '一部のバックグラウンド処理に失敗しました';

  @override
  String get prepareSourceFailed => '元動画を読み込めないか、変更されています。';

  @override
  String get prepareDiskFailed => 'プロジェクトの空き容量が不足しています。';

  @override
  String get prepareRoiFailed => 'リング領域を確認してください。';

  @override
  String get prepareRenderFailed => '縦型プレビューを作成できませんでした。';

  @override
  String get prepareGroupingFailed => 'シューター分けに失敗しました';

  @override
  String get prepareAnalysisFailed => '現在の動画の解析に失敗しました。プロジェクトを確認して再試行してください。';

  @override
  String get navExport => '書き出し';

  @override
  String get newProject => '新規プロジェクト';

  @override
  String get openPackage => 'プロジェクトを開く';

  @override
  String get deleteProject => 'プロジェクトを削除';

  @override
  String get renameProject => 'プロジェクト名を変更';

  @override
  String get projectName => 'プロジェクト名';

  @override
  String get projectNameHint => '例：10月24日 練習試合';

  @override
  String get projectNameEmpty => 'プロジェクト名を入力してください';

  @override
  String projectNameTooLong(int max) {
    return 'プロジェクト名は最大 $max 文字までです';
  }

  @override
  String get projectNameSaveFailed => 'プロジェクト名を保存できませんでした。再試行してください';

  @override
  String get projectNameScopeHint => '表示名のみ変更されます。フォルダや書き出し済み動画には影響しません。';

  @override
  String get save => '保存';

  @override
  String get cancel => 'キャンセル';

  @override
  String get close => '閉じる';

  @override
  String get workDirectory => 'ファイル保存先';

  @override
  String get workDirectoryChoose => 'フォルダを選択';

  @override
  String get workDirectoryAutomatic => '自動に戻す';

  @override
  String get workDirectoryCurrent => '現在の保存先';

  @override
  String get workDirectorySelected => '選択されたフォルダ';

  @override
  String get workDirectoryProjects => 'プロジェクトと解析データ';

  @override
  String get workDirectoryTemp => '書き出し一時フォルダ';

  @override
  String get workDirectoryTiming =>
      '新規プロジェクトと以降の書き出しに適用されます。既存プロジェクトの場所は変わらず、書き出し先は毎回選択した場所に保存されます。';

  @override
  String get workDirectoryLocked => 'このディレクトリはシステム設定でロックされているため変更できません';

  @override
  String get workDirectoryUnavailable =>
      '作業ディレクトリにアクセスまたは書き込みできません。環境設定でフォルダを選び直してください。';

  @override
  String get workDirectoryInsideProject =>
      '作業ディレクトリが既存プロジェクト内にあります。プロジェクト外のフォルダを選んでください。';

  @override
  String get workDirectorySaveFailed => '作業ディレクトリ設定を保存できませんでした。フォルダを選び直してください。';

  @override
  String get deleteProjectNested =>
      'このフォルダ内に他のプロジェクトが含まれているため、データ保護のため削除を中止しました。';

  @override
  String get workDirectoryPickerFailed => 'フォルダ選択画面を開けませんでした。再試行してください。';

  @override
  String get openFolder => 'フォルダを開く';

  @override
  String get projectInfo => 'プロジェクト情報';

  @override
  String get projectCreatedAt => '作成日時';

  @override
  String get projectVideoCount => '動画本数';

  @override
  String get projectSegmentsUnit => '本';

  @override
  String get projectGoalsConfirmed => '確定ゴール';

  @override
  String get projectStorageLocation => '保存場所';

  @override
  String get more => 'その他';

  @override
  String get feedback => 'フィードバック';

  @override
  String get about => 'BHEについて';

  @override
  String get backToProject => 'プロジェクトに戻る';

  @override
  String get localProcessing => 'ローカル処理';

  @override
  String get languageChinese => '简体中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get taskInProgress => '処理を実行中';

  @override
  String get confirmExit => 'BHEを終了しますか？';

  @override
  String get cancelTaskAndExit => '処理をキャンセルして終了';

  @override
  String get exitApp => 'アプリを終了';

  @override
  String get returnAction => '戻る';

  @override
  String get confirmCloseProject => '現在のプロジェクトを閉じますか？';

  @override
  String get closeProjectBusyDescription =>
      '閉じる前に現在の処理をキャンセルします。プロジェクトと元動画は削除されません。';

  @override
  String get closeProjectDescription => 'プロジェクトと元動画は保持され、次回また一覧から開けます。';

  @override
  String get cancelTaskAndClose => '処理をキャンセルして閉じる';

  @override
  String get closeProject => 'プロジェクトを閉じる';

  @override
  String get engineReady => '解析準備完了';

  @override
  String get engineNotStarted => '解析未起動';

  @override
  String get waitingEngine => '起動中';

  @override
  String get engineError => '解析エラー';

  @override
  String get collapseSidebar => 'サイドバーを折りたたむ';

  @override
  String get expandSidebar => 'サイドバーを展開';

  @override
  String get exitBusyDescription => '処理を実行中です。終了する前にキャンセルする必要があります。';

  @override
  String get exitDescription => 'BHEを終了しますか？保存済みプロジェクトは失われません。';

  @override
  String get pressBackAgainToExit => 'もう一度戻るを押すとBHEを終了します';

  @override
  String get homeHeadline => '試合まるごとを、あなたのハイライトに。';

  @override
  String get homeSubtitle =>
      '固定カメラの動画を読み込むだけでゴールを自動検出し、選んですぐハイライトを書き出せます。すべて端末内で処理され、元動画のアップロードや変更はしません。';

  @override
  String get openProject => 'プロジェクトを開く';

  @override
  String get startFromVideoDescription =>
      '固定カメラの動画を選択（同じ試合の複数動画も可）。リングを自動検出してゴールクリップを切り出します。';

  @override
  String get videoDuration => '動画の長さ';

  @override
  String get recentProjects => '最近のプロジェクト';

  @override
  String get refreshRecentProjects => '最近のプロジェクトを更新';

  @override
  String get deleteProjectQuestion => 'プロジェクトを削除しますか？';

  @override
  String deleteProjectDescription(Object name) {
    return '「$name」の解析記録と書き出しファイルを削除します。元動画は削除されません。';
  }

  @override
  String get deleteProjectRedirected =>
      'このプロジェクトはシンボリックリンク経由のため直接削除できません。元のフォルダから開いて削除してください。';

  @override
  String get noProjects => 'プロジェクトがありません';

  @override
  String get recentProjectsLoadFailed => '最近のプロジェクトを読み込めませんでした';

  @override
  String get noProjectsDescription => '新規プロジェクトを作成すると、解析記録や書き出し履歴がここに表示されます。';

  @override
  String get exportHighlights => 'ハイライトを書き出し';

  @override
  String get outputCodec => '動画フォーマット';

  @override
  String get processingMethod => '書き出し方法';

  @override
  String get unassigned => '未分類';

  @override
  String get reviewFilterPlayerTags => 'タグで絞り込み';

  @override
  String get reviewAllTags => 'すべてのタグ';

  @override
  String get reviewTagged => 'タグあり';

  @override
  String get reviewUntagged => 'タグなし';

  @override
  String reviewBatchRangeScope(int count) {
    return '現在の一覧の $count クリップに適用されます';
  }

  @override
  String reviewFilterCount(int count, int total) {
    return '$count / $total 件を表示';
  }

  @override
  String get currentFilter => '現在の絞り込み';

  @override
  String get cancelExport => '書き出しをキャンセル';

  @override
  String get analysisStillRunning => '動画を解析中です。完了すると書き出せます。';

  @override
  String get fastAnalysisRisk =>
      '現在の結果は高速解析によるもので、取りこぼしがある可能性があります。より正確な結果が必要な場合は標準モードで再解析してください。';

  @override
  String get dismissHint => 'ヒントを閉じる';

  @override
  String get exportInterrupted => '前回の書き出しが中断されました。同じ設定で再書き出しできます。';

  @override
  String get projectWorkspace => 'プロジェクトワークスペース';

  @override
  String get startVideoProject => '動画プロジェクトを開始';

  @override
  String get selectVideo => '動画を選択';

  @override
  String get configureAnalysisDescription => '解析エリアを設定すると検出を開始できます。';

  @override
  String get prepareVideo => '動画を準備中';

  @override
  String get selectMatchVideo => '試合動画を選択';

  @override
  String get mobileCandidateDescription => 'BHEが端末内でゴール候補を検出し、すばやく確認できます。';

  @override
  String get analysisConfig => '解析設定';

  @override
  String get autoSave => '自動保存';

  @override
  String get analysisQuality => '解析品質';

  @override
  String get clipDuration => 'クリップの長さ';

  @override
  String get roiZones => 'リング領域';

  @override
  String get notSet => '未設定';

  @override
  String get roiConfigured => '設定済み';

  @override
  String get analysisRange => '解析範囲';

  @override
  String get noCandidatesAdvice =>
      'クリップが見つかりませんでした。リング領域または解析範囲を確認して再解析してください。';

  @override
  String get analysisInterrupted => '前回の解析が未完了です。やり直せます。';

  @override
  String get startAnalysis => '解析を開始';

  @override
  String get redoAnalysis => '再解析';

  @override
  String reviewCount(Object count) {
    return '確認 $count';
  }

  @override
  String lastAnalysisDuration(Object duration) {
    return '前回の解析時間：$duration';
  }

  @override
  String get startAnalysisTitle => '解析を開始';

  @override
  String get foregroundAnalysisWarning =>
      '解析中はBHEを前面に表示し、画面を点灯させたままにしてください。ロックやバックグラウンドでは遅くなったり一時停止する場合があります。';

  @override
  String get start => '開始';

  @override
  String get processingValue => '自動ハードウェアアクセラレーション';

  @override
  String get standardQuality => '標準（推奨）';

  @override
  String get highQuality => '高品質';

  @override
  String get analysisInProgress => '動画を解析中';

  @override
  String get checkingVideo => '動画を確認中';

  @override
  String get showTrajectory => '軌道を表示';

  @override
  String get hideTrajectory => '軌道を非表示';

  @override
  String get shortcuts => '操作ヒント';

  @override
  String get moreReviewActions => 'その他の確認操作';

  @override
  String get editClipRange => 'クリップ範囲を調整';

  @override
  String get viewEvidence => '判定根拠を見る';

  @override
  String get exportIncluded => '選択したクリップを書き出し';

  @override
  String get replay => 'リプレイ';

  @override
  String get openAutoReplay => '自動リプレイをオン';

  @override
  String get closeAutoReplay => '自動リプレイをオフ';

  @override
  String get playbackSpeed => '再生速度';

  @override
  String get reviewMode => '確認';

  @override
  String get originalVideo => '元動画';

  @override
  String currentTime(Object time) {
    return '現在 $time';
  }

  @override
  String clipTime(Object end, Object start) {
    return 'クリップ $start — $end';
  }

  @override
  String fullVideoTime(Object duration) {
    return '全体 $duration';
  }

  @override
  String get include => '採用';

  @override
  String get exclude => '除外';

  @override
  String candidateCount(Object count) {
    return 'クリップ $count';
  }

  @override
  String get reviewComplete => '確認完了';

  @override
  String reviewCompleteDescription(Object count) {
    return '$count 件のクリップを確認しました。書き出しに進めます。';
  }

  @override
  String get laterExport => 'あとで書き出し';

  @override
  String get goExport => '書き出しへ';

  @override
  String get productDescription =>
      '固定カメラの動画からゴールを自動検出し、すばやく選んで個人・試合全体のハイライトを書き出せます。';

  @override
  String get feedbackEmail => 'フィードバック用メール';

  @override
  String get githubComingSoon => '近日公開';

  @override
  String get sendFeedback => 'フィードバックを送信';

  @override
  String projectStats(Object candidates, Object duration, Object included) {
    return '$included ゴール · 計 $candidates 件 · $duration';
  }

  @override
  String get analysisLocalSaved => '解析は端末内で実行され、完了後に自動保存されます。';

  @override
  String elapsed(Object duration) {
    return '経過 $duration';
  }

  @override
  String remaining(Object duration) {
    return '残り $duration';
  }

  @override
  String get prepareLocalAnalysis => '解析を準備中';

  @override
  String processedFrames(Object processed, Object total) {
    return '$processed / $total フレーム';
  }

  @override
  String get output => '出力';

  @override
  String get optional => '任意';

  @override
  String get outputMode => '出力方式';

  @override
  String get configureProject => '解析プロジェクトを設定';

  @override
  String get confirmProjectSteps => '手順に沿って動画・解析範囲・リング領域を確認し、解析を開始します。';

  @override
  String get chooseVideoLastStep => '固定カメラの試合動画を選び、範囲とリングを設定して解析を開始します。';

  @override
  String get relinkVideo => '動画を再リンク';

  @override
  String get replaceVideo => '動画を変更';

  @override
  String get nextStep => '次へ';

  @override
  String get confirmAndStartAnalysis => '設定を確認して解析を開始';

  @override
  String get detectRegionStep => 'リング領域';

  @override
  String get confirm => '確認';

  @override
  String get rangeEditorHint =>
      'クリップは範囲内でループ再生されます。両端をドラッグするか、I / Oキーで現在位置を開始 / 終了に設定できます。元動画は変更されません。';

  @override
  String get rangeManualHint => '現在のフレームに移動しました。I / Oキーで開始・終了時刻を決めて追加してください。';

  @override
  String get rangePlayClip => 'クリップを再生（Space）';

  @override
  String get rangePause => '一時停止（Space）';

  @override
  String get rangePreviewEnding => '終了付近をプレビュー';

  @override
  String get rangeStatusInside => '範囲内';

  @override
  String get rangeStatusBefore => '範囲前';

  @override
  String get rangeStatusAfter => '範囲後';

  @override
  String rangePosition(String time) {
    return '現在位置 $time';
  }

  @override
  String rangeSummary(String start, String end, String duration) {
    return 'クリップ $start – $end · $duration';
  }

  @override
  String get rangeSetStart => '開始に設定（I）';

  @override
  String get rangeSetEnd => '終了に設定（O）';

  @override
  String get rangeExtendStart => '先頭 −2秒';

  @override
  String get rangeExtendEnd => '末尾 +2秒';

  @override
  String get rangeExtendBoth => '前後 +2秒';

  @override
  String get rangeLegendEvent => 'ゴール瞬間';

  @override
  String get rangeLegendOriginal => '元の範囲';

  @override
  String get rangeTimelineLabel => 'クリップタイムライン';

  @override
  String get reviewClearFilters => '絞り込みを解除';

  @override
  String get reviewMoreActions => 'その他の操作';

  @override
  String get reviewAddMissed => '見逃し補完';

  @override
  String get reviewNeverNearRim => '非シュート判定：ボールがリングに届かず';

  @override
  String get reviewUndoLast => '直前の操作を取り消す';

  @override
  String get reviewAdjustRange => '範囲を調整';

  @override
  String get reviewNote => 'メモ';

  @override
  String get reviewScores => 'スコア';

  @override
  String get reviewSignals => 'シグナル';

  @override
  String get reviewCurrentClip => '現在のクリップ';

  @override
  String get reviewAnalysisDetails => '解析の詳細';

  @override
  String get exportOutputMode => '出力方式';

  @override
  String get exportMergeTitle => '1本の動画に結合';

  @override
  String get exportMergeDescription => '時系列順に1本のMP4に結合します。そのまま共有するのに便利です。';

  @override
  String get exportSeparateTitle => 'クリップごとに個別書き出し';

  @override
  String get exportSeparateDescription => '1クリップ1ファイルで同じフォルダに出力します。再編集に向いています。';

  @override
  String exportStartButton(int count) {
    return '$count 件のクリップを書き出し';
  }

  @override
  String get exportRecent => '最近の書き出し';

  @override
  String get exportRunningTitle => '書き出し中';

  @override
  String get homeContinueTitle => '前回の続き';

  @override
  String get homeContinueReview => '確認を続ける';

  @override
  String get homeContinueSetup => '設定を続ける';

  @override
  String get homeNoCurrentProject => '開いているプロジェクトがありません';

  @override
  String get homeNoCurrentProjectDescription =>
      '新規プロジェクトを作成するか、下の最近のプロジェクトから開いてください。';

  @override
  String get homeSupportedFormats => 'MP4 · MOV · M4V · AVI · MKV · 元動画は変更しません';

  @override
  String get homeCandidates => 'クリップ';

  @override
  String get homeKept => 'ゴール';

  @override
  String get homeExcluded => 'ミス';

  @override
  String get homeStatusPending => '未確認';

  @override
  String get homeStatusExported => '書き出し済み';

  @override
  String get homeStatusEmpty => 'クリップなし';

  @override
  String get homeStatusMissingVideo => '動画が見つかりません';

  @override
  String get homeStatusAnalyzing => '解析中';

  @override
  String get homeProjectActions => 'プロジェクト操作';

  @override
  String importNextTo(String step) {
    return '次へ：$step';
  }

  @override
  String get importConfirmStep => '確認して解析';

  @override
  String get importReplacesCandidates => '再解析すると既存のクリップは置き換えられます';

  @override
  String get importRangeAnalyzed => '解析時間';

  @override
  String get importRangeExcluded => 'スキップ時間';

  @override
  String importRangeCoverage(String total, int percent) {
    return '全体 $total · $percent% を解析';
  }

  @override
  String importQueueAnalyzeReady(int count) {
    return '準備完了の $count 本を解析';
  }

  @override
  String importQueueReadyCount(int count) {
    return '$count 本準備完了';
  }

  @override
  String get importQueueNoneReady => '解析可能な動画がありません';

  @override
  String get importQueueAllCompleted => 'すべての動画の解析が完了しました';

  @override
  String importQueueNeedsHoop(int count, String segments) {
    return '第 $segments 本はリング未確認のため今回は解析しません';
  }

  @override
  String importQueueSourceMissing(int count, String segments) {
    return '第 $segments 本は元動画が見つからないため今回は解析しません';
  }

  @override
  String importQueueConfirmHoop(int segment) {
    return '第 $segment 本のリングを確認';
  }

  @override
  String importQueueRelink(int segment) {
    return '第 $segment 本を再リンク';
  }

  @override
  String importQueueConfirmAfterAnalysis(int segment) {
    return 'この解析終了後に第 $segment 本を確認できます';
  }

  @override
  String importQueueRelinkAfterAnalysis(int segment) {
    return 'この解析終了後に第 $segment 本を再リンクできます';
  }

  @override
  String importQueueConfirmAfterExport(int segment) {
    return '書き出し終了後に第 $segment 本を確認できます';
  }

  @override
  String importQueueRelinkAfterExport(int segment) {
    return '書き出し終了後に第 $segment 本を再リンクできます';
  }

  @override
  String get importSegmentSeparator => '、';

  @override
  String get importSetStart => '開始に設定';

  @override
  String get importSetEnd => '終了に設定';

  @override
  String get importSummaryTitle => '設定概要';

  @override
  String get importEdit => '変更';

  @override
  String get importAnalysisMode => '解析モード';

  @override
  String get importStandardDescription => '高精度で検出し、取りこぼしを減らします。';

  @override
  String get importFastDescription =>
      '画質を落として高速スキャンします。短時間で終わりますが、少数のゴールを見逃す可能性があります。';

  @override
  String get importRecommended => '推奨';

  @override
  String get importClipLengthHint => '確認時にクリップごと個別に調整できます';

  @override
  String importClipTotal(int seconds) {
    return '各 $seconds 秒';
  }

  @override
  String importEstimate(String estimate) {
    return '予想時間 $estimate（動画の画質とPC性能によって変動します）';
  }

  @override
  String reviewProgress(int done, int total) {
    return '確認済み $done / $total';
  }

  @override
  String get homeDropHint => '1本以上の動画をここにドラッグ＆ドロップすることもできます';

  @override
  String get homeDropActive => '離して新規プロジェクトを作成';

  @override
  String get homeDropUnsupported =>
      'このファイルは非対応です。MP4、MOV、M4V、AVI、またはMKV動画をドロップしてください';

  @override
  String get mobileWhatToExport => '書き出し内容';

  @override
  String get mobileAllTags => 'すべてのタグ';

  @override
  String get mobileOnePerClip => 'クリップごとに1本';

  @override
  String get mobileOneMerged => '1本に結合';

  @override
  String get mobileOnePerTag => 'タグごとに1本';

  @override
  String get mobileCropGuide => '切り抜き方法';

  @override
  String mobileClipsTotal(String time) {
    return 'クリップ合計 $time';
  }

  @override
  String get mobileViewProgress => '進捗を見る';

  @override
  String mobileExportReady(int count) {
    return '$count 本の動画の書き出しが完了しました';
  }

  @override
  String mobilePortraitReady(int count) {
    return '$count 本の縦型動画の書き出しが完了しました';
  }

  @override
  String get mobileHighlightsReady => 'ハイライトの書き出しが完了しました';

  @override
  String mobileExportPartial(int count, int remaining) {
    return '$count 本書き出し済み、残り $remaining 本';
  }

  @override
  String get mobileExportFailed => '書き出しに失敗しました';

  @override
  String mobileExportCancelled(int count) {
    return 'キャンセルしました（$count 本を保持）';
  }

  @override
  String get mobileExportAllAgain => 'すべて再書き出し';

  @override
  String get mobileChangeExportSettings => '設定を変えて再書き出し';

  @override
  String mobileRetryExportCount(int count) {
    return '$count 本の動画を再書き出ししますか？';
  }

  @override
  String mobileExistingExportsKept(int count) {
    return '既存の $count 本は書き出し履歴に残ります';
  }

  @override
  String mobileSaveExportCount(int count) {
    return '$count 本を写真に保存';
  }

  @override
  String mobileExportFileCount(int count) {
    return 'ファイル · $count';
  }

  @override
  String get mobileExportShareError => '共有に失敗しました';

  @override
  String get mobileExportSaveError => '写真への保存に失敗しました';

  @override
  String get mobileExportSelectFiles => '共有または保存する前にファイルを選択してください';

  @override
  String mobileExportClipFailed(int clip, String time) {
    return '第 $clip クリップ（$time）に失敗しました';
  }

  @override
  String get mobileFailedMerge => '結合に失敗しました';

  @override
  String get mobileExportDidNotFinish => '書き出しが完了しませんでした';

  @override
  String get mobileExportCheckingFiles => '端末内のファイルを確認中…';

  @override
  String mobileExportSelected(int count, int total) {
    return '$count / $total 選択中';
  }

  @override
  String get mobileExportKeepOpen =>
      'この画面を開いたまま、画面をロックしないでください。バックグラウンドでは中断される場合があります。';

  @override
  String get mobileExportWaiting => '前回の書き出し終了を待機中';

  @override
  String get mobileExportStopWaiting => '待機をキャンセル';

  @override
  String get mobileExportStopUnconfirmed => '停止未確認';

  @override
  String get mobileExportCanQueue => '前回の停止が確認できていません。新しい書き出しは終了を待ってから開始します。';

  @override
  String get mobileExportRestartHistory =>
      '再起動後、書き出し履歴から既存ファイルを確認したり未完了の書き出しを続けられます。';

  @override
  String get exportContinue => '書き出しを続行';

  @override
  String get exportStartNew => '新しい書き出しを開始';

  @override
  String get exportSkip => 'この項目をスキップして続行';

  @override
  String get exportCompletedWithSkips => '書き出し完了（一部スキップ）';

  @override
  String get exportRecoveryUnavailable => 'この書き出しは続行できません。履歴を更新するか再書き出ししてください。';

  @override
  String exportRecoveryFailedItem(int number) {
    return '第 $number クリップの書き出しに失敗しました';
  }

  @override
  String exportRecoveryCounts(int succeeded, int failed, int skipped) {
    return '成功 $succeeded · 失敗 $failed · スキップ $skipped';
  }

  @override
  String get portraitStandaloneTitle => '横型から縦型に変換';

  @override
  String get portraitStandaloneDescription =>
      '編集済みの横型動画を選び、9:16でプレビューして書き出します。';

  @override
  String get portraitChooseSource => '横型動画を選択';

  @override
  String get portraitChangeSource => '動画を変更';

  @override
  String get portraitVideoType => '動画';

  @override
  String get portraitInspecting => '動画を読み込み中';

  @override
  String get portraitTracking => 'ボールを追跡中';

  @override
  String get portraitEncoding => '9:16プレビューを作成中';

  @override
  String get portraitSaving => '縦型動画を保存中';

  @override
  String get portraitCancelling => 'キャンセル中';

  @override
  String get portraitCancelled => '変換をキャンセルしました。動画を選び直せます。';

  @override
  String get portraitSaveCancelled => '書き出しをキャンセルしました。プレビューから再度書き出せます。';

  @override
  String get portraitLandscapeRequired => '横型動画を選択してください。縦型・正方形動画は変換できません。';

  @override
  String get portraitReadFailed => '動画を読み込めませんでした。ファイルが存在し再生可能か確認してください。';

  @override
  String get portraitPrepareFailed => '縦型動画の作成に失敗しました。動画を選び直して再試行してください。';

  @override
  String get portraitSaveFailed => '縦型動画の保存に失敗しました。保存先を変更して再試行してください。';

  @override
  String get portraitPreviewFailed => 'プレビューを再生できませんでした。';

  @override
  String get portraitNoTracking => 'このクリップはボール追跡が不安定です。切り抜き位置をプレビューで確認してください。';

  @override
  String get portraitPreview => '9:16 プレビュー';

  @override
  String get portraitPlay => '再生';

  @override
  String get portraitPause => '一時停止';

  @override
  String get portraitExport => '縦型動画を書き出し';

  @override
  String get portraitExported => '縦型動画を保存しました';

  @override
  String get mobileExportCancelling => '書き出しをキャンセル中…';

  @override
  String mobileExportTrySaveRemaining(int count) {
    return '残り $count 本を続けて保存';
  }

  @override
  String get mobileExportSaveAgain => '選択ファイルをもう一度保存';

  @override
  String get mobileExportSaved => '写真に保存しました';

  @override
  String get mobileExportSavedToday => '写真に保存しました（今日の日付で先頭に表示）';

  @override
  String mobileExportMissingFiles(int count) {
    return '$count 個のファイルが見つかりません';
  }

  @override
  String get mobileExportMissingFilesDetails => '見つからないファイル一覧';

  @override
  String mobileExportUnavailableFile(String name) {
    return '端末内のファイルが利用できません：$name';
  }

  @override
  String get mobileExportSelectAll => 'すべて選択';

  @override
  String get mobileExportClearSelection => '選択解除';

  @override
  String mobileExportSavedSkipped(int count) {
    return '選択中の $count 本は保存済みのためスキップしました';
  }

  @override
  String mobileExportClipPlan(int count) {
    return '$count クリップを書き出します';
  }

  @override
  String get shooterStart => 'シューターを認識';

  @override
  String shooterCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count クリップ認識可能',
      zero: '認識可能なクリップはありません',
    );
    return '$_temp0';
  }

  @override
  String get shooterNone => 'リストを使わない';

  @override
  String get shooterRoster => '今回のメンバー';

  @override
  String get shooterGroups => 'グループを見る';

  @override
  String get shooterPending => '未判別';

  @override
  String get shooterChange => '変更';

  @override
  String get shooterUndo => '修正を取り消す';

  @override
  String get shooterTitle => 'シューター';

  @override
  String get shooterSearch => '名前を検索';

  @override
  String get shooterSearchRoster => 'リストまたは名前を検索';

  @override
  String get shooterNew => '新しいシューター';

  @override
  String get shooterName => 'シューター名';

  @override
  String get shooterRename => '名前を変更';

  @override
  String get shooterMerge => 'グループごと変更・統合';

  @override
  String get shooterSaveRef => '参照画像として保存';

  @override
  String get shooterReferenceHint => '本人であることを確認してから保存すると、次回以降自動で認識しやすくなります。';

  @override
  String get shooterRerun => 'シューターを再認識';

  @override
  String get shooterRerunTitle => 'シューターを再認識しますか？';

  @override
  String get shooterRerunImpact => '自動グループ分けをやり直します。手動で割り当てた人やクリップは保持されます。';

  @override
  String get shooterRetry => '再試行';

  @override
  String get shooterCancel => 'キャンセル';

  @override
  String get shooterClose => '閉じる';

  @override
  String get shooterDone => '完了';

  @override
  String get shooterExport => 'シューター別に書き出し';

  @override
  String get shooterLegacy => 'フィルターで書き出し';

  @override
  String get shooterExportHint => '1人1本で書き出します（ミスと未判別クリップはスキップ）';

  @override
  String get shooterAll => 'すべてのシューター';

  @override
  String get shooterNoMatches => '一致する項目がありません';

  @override
  String get shooterFailed => '認識に失敗しました';

  @override
  String get shooterCancelled => '認識をキャンセルしました';

  @override
  String get shooterLoading => 'プロジェクトデータを読み込み中';

  @override
  String shooterProgress(int progress) {
    return '認識中 · $progress%';
  }

  @override
  String shooterGroupSummary(int count, int pending) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count グループに分類済み',
      zero: 'グループなし',
    );
    return '$_temp0 · $pending クリップ未判別';
  }

  @override
  String exportScopeFilterValue(String label, String value) {
    return '$label：$value';
  }

  @override
  String get exportScopeAnyTag => 'すべてのタグ';

  @override
  String get exportScopeNoSelection => '未選択';

  @override
  String exportScopeOwners(int assigned, int unknown) {
    return '分類済み $assigned クリップ、未判別 $unknown クリップ（すべて書き出します）';
  }

  @override
  String exportScopeShooterFiles(int count) {
    return '計 $count 本のMP4を書き出し（1人1本）';
  }

  @override
  String get exportScopeFilename => 'シューター名でファイル名を付けます（同名は _2 を自動付与）。';

  @override
  String shooterClips(int count) {
    return '$count クリップ';
  }

  @override
  String get shooterMore => 'すべて表示';

  @override
  String get shooterReload => '再読み込み';

  @override
  String shooterAnonymous(int number) {
    return '選手 $number';
  }

  @override
  String get shooterReviewRef => 'シュート画像を確認';

  @override
  String get shooterRosterPerson => 'リストのメンバーです';

  @override
  String get shooterBusy => '他の解析または書き出しを実行中です';

  @override
  String get shooterWaitExport => '認識完了後に書き出しを開始できます';

  @override
  String get shooterWatch => '元動画を見る';

  @override
  String get shooterSourceMissing => '一部の動画を読み込めません';

  @override
  String get shooterSourceChanged => 'クリップに変更があります';

  @override
  String shooterRecheck(String name) {
    return '要再確認 · 元のシューター $name';
  }

  @override
  String get shooterKeepPrevious => '元のまま';

  @override
  String get shooterKeepPending => '未判別のまま';

  @override
  String shooterOrphans(int count) {
    return '以前の割り当てを復元 · $count';
  }

  @override
  String shooterOldDecision(String name) {
    return '以前は $name';
  }

  @override
  String get shooterChooseTarget => '同じ動画内で対応する新しいクリップを選択してください';

  @override
  String get shooterNoTarget => 'この動画には対応できる未判別クリップがありません。';

  @override
  String shooterOldClip(String clip) {
    return '旧クリップ $clip';
  }

  @override
  String get shooterHelp => '使い方';

  @override
  String get shooterHelpBody =>
      'シューター分けでは誤認識が起きることがあります。判断しにくいクリップは「未判別」に入ります。';

  @override
  String get shooterHelpDetails =>
      '選手が重なった、同じユニフォームを着ている、撮影角度が変わったなどの場合に誤分類されることがあります。元動画で確認してから変更してください。';

  @override
  String get shooterShowDetails => '分類の説明を展開';

  @override
  String get shooterHideDetails => '分類の説明を折りたたむ';

  @override
  String get shooterGotIt => '了解';

  @override
  String get shooterOptions => 'シューターオプション';

  @override
  String get shooterViewImage => '拡大画像を見る';

  @override
  String get shooterImageMissing => 'シュート画像未生成';

  @override
  String get shooterImageFileMissing => 'シュート画像が見つかりません';

  @override
  String get shooterImageUnreadable => 'シュート画像を開けません';

  @override
  String get shooterZoomIn => '拡大';

  @override
  String get shooterZoomOut => '縮小';

  @override
  String get shooterFit => 'ウィンドウに合わせる';

  @override
  String get shooterHelpResults =>
      '誤分類がある場合があります。開いて確認してください。判断しにくいものは未判別に分類されます。';

  @override
  String get shooterHelpRunning => 'クリップの確認を続けられます。';

  @override
  String get shooterReadFailed => 'シューター分けを読み込めませんでした';

  @override
  String get shooterWaitForGroups => 'シューター分けを待機中';

  @override
  String get shooterWaitForRefresh => '処理終了後に自動更新されます。';

  @override
  String get shooterErrorDetails => '詳細な原因を見る';

  @override
  String get shooterWorkspaceTitle => 'シューター分けを整理';

  @override
  String shooterBatchTitle(String name) {
    return 'おすすめシューター · $name';
  }

  @override
  String get shooterBatchConfirm => 'このまとまりを確認';

  @override
  String get shooterIndividual => '1件ずつ判別';

  @override
  String get shooterBack => '戻る';

  @override
  String get shooterBackToGroups => 'グループに戻る';

  @override
  String get shooterLeaveSelection => '選択を破棄して戻りますか？';

  @override
  String get shooterKeepEditing => '整理を続ける';

  @override
  String get shooterHelpPreview =>
      'カードにカーソルを合わせると拡大してループ再生されます（ゴール3秒前〜1秒後）。Spaceで再生/一時停止、右上から元動画を確認でき、左下の虫眼鏡でシューターを拡大表示できます。';

  @override
  String get shooterHelpMove =>
      'クリックで選択（Shiftで範囲選択、⌘/Ctrlで複数選択）し、左の名前へドラッグ、下部のメンバーをタップ、またはグループ前の英字キーで割り当てると次のクリップに進みます。';

  @override
  String get shooterHelpBatch =>
      '矢印キーで移動、Enterで推奨メンバーに確定。上部に「似ている選手」のヒントが出たら確認して一括割り当てできます。Escで解除、⌘/Ctrl+Aで全選択、⌘/Ctrl+Zで取り消し。';

  @override
  String shooterWorkspaceHintSelected(int count, String nonShotKey) {
    return '$count クリップ選択中 · 左のグループにドラッグ、または英字キー · $nonShotKey 非シュート';
  }

  @override
  String shooterWorkspaceHintShort(String nonShotKey) {
    return 'ドラッグまたは英字キー · Space 再生 · V 元動画 · $nonShotKey 非シュート';
  }

  @override
  String shooterWorkspaceHint(String undoKey, String nonShotKey) {
    return 'カードを左のグループにドラッグ、または英字キー · Space 再生 · V 元動画 · $nonShotKey 非シュート · $undoKey 取り消し';
  }

  @override
  String get shooterSelectAll => 'すべて選択';

  @override
  String get shooterInvertSelection => '選択を反転';

  @override
  String get shooterClearSelection => '選択解除';

  @override
  String get shooterLoopPreparing => 'プレビューを作成中';

  @override
  String get shooterLoopPaused => 'プレビューを一時停止';

  @override
  String get shooterLoopLabel => 'ループプレビュー';

  @override
  String get shooterCreateGroup => '新規グループ';

  @override
  String shooterDefaultGroupName(int number) {
    return '新規グループ $number';
  }

  @override
  String get shooterDropCreateGroup => '離して新規グループを作成';

  @override
  String get shooterWorkspaceTarget => '移動先のシューター';

  @override
  String get shooterWorkspaceSelect => 'クリップを選択';

  @override
  String get shooterWorkspaceChange => 'シューターを変更';

  @override
  String get shooterWorkspaceConfirm => '変更を確定';

  @override
  String get shooterWorkspaceEmpty => 'このグループにはまだクリップがありません';

  @override
  String shooterWorkspaceSelected(int count) {
    return '$count クリップ選択中';
  }

  @override
  String get shooterWorkspacePickTarget => '左側で移動先のシューターを選択してください';

  @override
  String shooterWorkspaceDestination(int count, String name) {
    return '$count クリップ選択中 · 「$name」へ移動';
  }

  @override
  String shooterWorkspaceMoved(int count, String name) {
    return '$count クリップを「$name」へ移動しました';
  }

  @override
  String get shooterRemoveFromGame => 'この試合から外す';

  @override
  String shooterRemoveTitle(Object name) {
    return '「$name」をこの試合から外しますか？';
  }

  @override
  String get shooterRemoveImpact => '該当クリップは「未判別」に戻りますが、リストや他の試合には残ります。';

  @override
  String shooterRemovedFromGame(Object name) {
    return '「$name」をこの試合から外しました';
  }

  @override
  String get shooterWorkspaceUndone => '変更を取り消しました';

  @override
  String get shooterWorkspaceExportGroup => 'このグループを書き出し';

  @override
  String shooterWorkspaceVideo(int number) {
    return '動画 $number';
  }

  @override
  String get shooterWorkspaceUnavailable => '元動画を再生できません';

  @override
  String get shooterWorkspacePause => 'クリップを一時停止';

  @override
  String get shooterWorkspacePlay => 'クリップを再生';

  @override
  String get shooterConfirmPerson => 'シューターを確定';

  @override
  String get shooterRejectReference => '本人ではない';

  @override
  String get shooterRestoreReference => 'この画像を再び使う';

  @override
  String shooterSuggestionEnter(String name) {
    return '$name · Enterで確定';
  }

  @override
  String get exportPreviewChoose => 'プレビューしてクリップを選択';

  @override
  String get exportPreviewShortcuts =>
      '↑/↓ 前/次のクリップ · Space 再生/一時停止 · C 採用して次へ · X 除外して次へ';

  @override
  String get exportPreviewDone => '完了';

  @override
  String get exportPreviewUndo => '削除を取り消す';

  @override
  String get exportPreviewRemove => '今回の書き出しから外す';

  @override
  String exportPreviewIncluded(int included, int total) {
    return '$included / $total クリップ選択中';
  }

  @override
  String get exportPreviewReady => '9:16 縦型プレビュー';

  @override
  String get exportPreviewLoading => '縦型プレビューを作成中…';

  @override
  String get exportPreviewFailed => 'このクリップの書き出しプレビューを再生できませんでした。';

  @override
  String get exportPreviewRetry => '再試行';

  @override
  String get exportPreviewEmpty => 'クリップにチェックを入れてプレビューしてください';

  @override
  String exportPreviewSegment(int number) {
    return '動画 $number';
  }

  @override
  String exportPreviewFileCount(int count) {
    return '$count 本のMP4';
  }

  @override
  String get exportPreviewUntagged => '未分類';

  @override
  String exportPreviewOverlapping(String range) {
    return '結合後の時刻 $range';
  }

  @override
  String get exportPreviewPrepareAll => 'すべて事前に準備';

  @override
  String get exportPreviewChecking => 'プレビューを確認中…';

  @override
  String get exportPreviewRemaining => '残りのクリップを準備';

  @override
  String exportPreviewPreparing(int done, int total) {
    return '準備完了 $done/$total';
  }

  @override
  String exportPreviewPreloading(int done, int total) {
    return 'プレビューを作成中 · $done/$total';
  }

  @override
  String exportPreviewPrepared(int done, int total) {
    return 'すべて準備完了 $done/$total';
  }

  @override
  String exportPreviewPrepareRetry(int retry, int total) {
    return '未完了の $retry / $total クリップを再試行';
  }

  @override
  String get exportPreviewPrepareCancel => '準備をキャンセル';

  @override
  String get reviewStatusMissed => 'ミス';

  @override
  String get reviewStatusNonShot => '非シュート';

  @override
  String get reviewMarkNonShot => '非シュート';

  @override
  String reviewMarkNonShotShort(String keys) {
    return '非シュート ($keys)';
  }

  @override
  String get reviewMarkNonShotTooltip =>
      '非シュートとしてマーク（シュート数に含めず、元動画も削除しません。いつでも復元できます）';

  @override
  String get reviewRestoreClip => '復元';

  @override
  String get reviewRestoreClipTooltip => '元の一覧に戻してスコアも保持';

  @override
  String get reviewRestoreHint => '復元すると元の一覧に戻り、スコアも保持されます';

  @override
  String reviewNonShotBanner(int count) {
    return '非シュート · $count クリップ（シュート数に含めず、元動画は保持）';
  }

  @override
  String get reviewBackToReview => '確認に戻る';

  @override
  String get reviewPointsLabel => '得点';

  @override
  String get reviewPointsOne => '1点 (FT)';

  @override
  String get reviewPointsThree => '3点';

  @override
  String get reviewPointsOneBadge => '1点';

  @override
  String get reviewPointsThreeBadge => '3点';

  @override
  String reviewPointsTooltipOne(String mod) {
    return '1点（フリースロー）に設定。もう一度押すか ${mod}0 で標準の2点に戻ります';
  }

  @override
  String reviewPointsTooltipThree(String mod) {
    return '3点に設定。もう一度押すか ${mod}0 で標準の2点に戻ります';
  }

  @override
  String get reviewTagsLabel => 'タグ';

  @override
  String get reviewFrequentTags => 'よく使うタグ';

  @override
  String get reviewAddTag => '+ タグ';

  @override
  String reviewNeverNearRimGroup(int count) {
    return 'リング未到達 $count クリップ（成功率除外）';
  }

  @override
  String get reviewNeverNearRimHelp => 'ボールがリングに近づかなかったクリップです（シュート外）。展開して戻せます。';

  @override
  String reviewNonShotFirstHint(String keys) {
    return '「ミス」は成功率に計上されます。シュートでない場合は V / $keys で「非シュート」にできます（元動画は保持され、いつでも復元可能）。';
  }

  @override
  String get reviewInspectorNavHint => 'Space 再生 · ↑↓ 移動';

  @override
  String get reviewDecisionKeep => 'ゴール';

  @override
  String get reviewDecisionMissed => 'ミス';

  @override
  String shooterWorkspaceMarkedNonShot(int count) {
    return '$count クリップを非シュートにしました';
  }

  @override
  String get shortcutsModalSubtitle => '現在の画面ごとに主な操作を表示';

  @override
  String get shortcutsTabReview => '確認画面';

  @override
  String get shortcutsTabShooters => 'シューター整理';

  @override
  String get shortcutsTabPortrait => '9:16 縦型選択';

  @override
  String get shortcutsGroupDecision => '判定とステータス';

  @override
  String get shortcutsGroupPointsTags => '得点とタグ';

  @override
  String get shortcutsGroupPlayback => '再生と移動';

  @override
  String get shortcutsGroupRange => '範囲の調整';

  @override
  String get shortcutsGroupFilterTip => '絞り込みのヒント';

  @override
  String get shortcutsFilterTipBody =>
      '得点が未設定のシュートは標準で2点扱いになります。「非シュート」は右上バーの「非シュート」からいつでも復元できます。';

  @override
  String get shortcutsPlatformNote => 'Windows では ⌘ は Ctrl、⌥ は Alt に対応します';

  @override
  String get shortcutsCloseEsc => '閉じる (Esc)';

  @override
  String get shortcutsReviewKeep => 'ゴールと判定';

  @override
  String get shortcutsReviewMissed => 'ミスと判定（成功率に計上）';

  @override
  String get shortcutsReviewNonShot => '非シュートとしてマーク（元動画は保持）';

  @override
  String get shortcutsReviewSkip => 'このクリップをスキップ';

  @override
  String get shortcutsReviewUndo => '直前の操作を取り消す';

  @override
  String get shortcutsReviewPointOne => '1点（フリースロー）に設定。再押しで2点に戻る';

  @override
  String get shortcutsReviewPointThree => '3点に設定。再押しで2点に戻る';

  @override
  String get shortcutsReviewPointClear => '得点をクリア（標準の2点に戻す）';

  @override
  String get shortcutsReviewTags => 'タグ付け（0 でクリア）';

  @override
  String get shortcutsReviewShooters => 'シューターをすばやく割り当て（ミスも対応）';

  @override
  String get shortcutsReviewPlay => '再生 / 一時停止';

  @override
  String get shortcutsReviewPrevNext => '前 / 次のクリップへ移動';

  @override
  String get shortcutsReviewSeek => '2秒戻る / 進む（Shift併用で0.1秒微調整）';

  @override
  String get shortcutsReviewAnnotations => '軌道表示のオン / オフ';

  @override
  String get shortcutsReviewLoop => 'ループ再生の切り替え';

  @override
  String get shortcutsReviewAudio => 'ミュート / 音量 -10% / +10%';

  @override
  String get shortcutsShooterMove => 'クリップを移動';

  @override
  String get shortcutsShooterPlay => '再生 / 一時停止';

  @override
  String get shortcutsShooterOriginal => '元動画を見る';

  @override
  String get shortcutsShooterConfirm => 'おすすめグループに確定';

  @override
  String get shortcutsShooterAssign =>
      'グループ前の英字キーで1〜18番目のシューターに素早く割り当て（A S D F G · Q W E R T · H J K L · Y U I O）';

  @override
  String get shortcutsShooterNonShot => '非シュートとしてマーク（元動画は保持）';

  @override
  String get shortcutsShooterSelectAll => '現在のグループカードをすべて選択';

  @override
  String get shortcutsShooterUndo => '直前の操作を取り消す';

  @override
  String get shortcutsShooterClear => '選択を解除';

  @override
  String get shortcutsPortraitPrevNext => '前 / 次のクリップへ移動';

  @override
  String get shortcutsPortraitPlay => '縦型プレビューを再生 / 一時停止';

  @override
  String get shortcutsPortraitKeep => 'このクリップを書き出す';

  @override
  String get shortcutsPortraitExclude => 'このクリップを書き出さない';

  @override
  String get statsTitle => '試合スタッツ';

  @override
  String get statsByShooter => 'シューター別';

  @override
  String get statsByTag => 'タグ別';

  @override
  String get statsExportCsv => '表を書き出し (CSV)';

  @override
  String get statsCsvTypeLabel => 'CSV 表';

  @override
  String get statsCsvExported => '試合スタッツを書き出しました';

  @override
  String statsCsvExportFailed(String error) {
    return '表の書き出しに失敗しました：$error';
  }

  @override
  String get statsTotalPoints => '総得点';

  @override
  String get statsPointsUnit => '点';

  @override
  String get statsDefaultTwoHint => '得点未設定のシュートは標準で2点扱い';

  @override
  String get statsOverallHitRate => '全体成功率';

  @override
  String statsEffectiveAttempts(int made, int attempts) {
    return '成功 $made / 計 $attempts 本';
  }

  @override
  String statsFieldGoalRate(String rate) {
    return 'FG成功率 $rate';
  }

  @override
  String get statsShotBreakdown => 'シュート内訳';

  @override
  String statsMadeCount(int count) {
    return '$count ゴール';
  }

  @override
  String statsMissedCount(int count) {
    return '$count ミス';
  }

  @override
  String statsMissedSplit(int manual, int auto) {
    return '手動ミス $manual · 自動ミス $auto';
  }

  @override
  String get statsFreeThrowLabel => 'フリースロー (1点)';

  @override
  String get statsTwoPointLabel => '2点シュート (標準)';

  @override
  String get statsThreePointLabel => '3点シュート (3点)';

  @override
  String get statsTableShooterTitle => 'シューター別スタッツ';

  @override
  String get statsTableTagTitle => 'タグ別スタッツ';

  @override
  String get statsTableTagNote => '複数タグのクリップは各タグにそれぞれ集計されます（合計行とは一致しません）';

  @override
  String get statsColShooter => 'シューター';

  @override
  String get statsColTag => 'タグ';

  @override
  String get statsColPoints => '得点';

  @override
  String get statsColMadeAttempts => '成功/試投';

  @override
  String get statsColHitRate => '成功率';

  @override
  String get statsColTwoPt => '2点';

  @override
  String get statsColThreePt => '3点';

  @override
  String get statsColFreeThrow => 'FT';

  @override
  String get statsUnassignedShooter => '未分類';

  @override
  String get statsUntagged => '未分類';

  @override
  String get statsTimeBucketsTitle => '10分ごとのゴール分布';

  @override
  String statsBucketLabel(int start, int end) {
    return '$start–$end 分';
  }

  @override
  String statsBucketSegmentLabel(int segment, int start, int end) {
    return '第 $segment 本 $start–$end 分';
  }

  @override
  String statsBucketCount(int count) {
    return '$count 本';
  }

  @override
  String statsFootnoteWithUnreviewed(int count) {
    return '未確認の要確認クリップが $count 件あります（成功率から暫定除外） · 得点未設定は標準2点';
  }

  @override
  String get statsFootnoteDefaultTwo => '得点未設定のシュートは標準で2点扱い';

  @override
  String statsFootnoteNonShots(int total, int manual, int auto) {
    return '非シュート $total 件を除外（手動 $manual · リング未到達 $auto）';
  }

  @override
  String get mobileReviewHintNonShot =>
      '「ミス」は成功率に計上されます。シュートでない場合は下部の「非シュート」をタップしてください（元動画は削除されず、右上バーから復元可能）。';

  @override
  String get mobileReviewPointsHint => '標準 2点';

  @override
  String mobileReviewMoreTitle(int index) {
    return 'クリップ #$index · その他の操作';
  }

  @override
  String get mobileReviewEditNote => 'メモを追加・編集';

  @override
  String get mobileReviewMarkNonShotTitle => '非シュートにする';

  @override
  String get mobileReviewMarkNonShotDesc => '成功率に含めず、元動画も削除しません。いつでも戻せます';

  @override
  String mobileReviewViewNonShots(int count) {
    return '非シュートクリップを見る ($count)';
  }

  @override
  String get mobileReviewGoRestore => '復元する';

  @override
  String mobileReviewRestoreSheetTitle(int count) {
    return '非シュートクリップ ($count)';
  }

  @override
  String get mobileReviewRestoreSheetDesc =>
      '元動画は削除されません。復元すると元の一覧に戻りスコアも保持されます';

  @override
  String mobileReviewRestoreWasStatus(String status) {
    return '元：$status';
  }

  @override
  String get mobileReviewAllNonShotEmpty => '確認できるクリップがありません';

  @override
  String mobileReviewAllNonShotDetail(int count) {
    return '$count 件が非シュートにマークされています。いつでも復元できます。';
  }

  @override
  String get mobileReviewRestoredAll => 'すべて復元しました';

  @override
  String get mobileReviewGoalButton => 'ゴール';

  @override
  String get mobileReviewMarkGoalButton => 'ゴールに変更';

  @override
  String get mobileReviewMarkMissedButton => 'ミスに変更';

  @override
  String get mobileReviewRestoreOriginalButton => '元の状態に戻す';

  @override
  String get mobileReviewNonShotEmptyTitle => '非シュートクリップはありません';

  @override
  String get mobileReviewNonShotEmptyDetail =>
      'シュートでないクリップは下部の「非シュート」からここへ移動できます（元動画は保持、いつでも復元可能）。';

  @override
  String get mobileReviewMissedDone => 'ミスにしました';

  @override
  String get mobileReviewTileManualMissed => '手動ミス';

  @override
  String get mobileReviewTileAutoMissed => '自動ミス';

  @override
  String get mobileReviewTileNotNearRim => 'リング未到達';

  @override
  String get mobileStatsShareCsv => 'CSVを共有';

  @override
  String get mobileStatsEntryAction => '表示 / CSV共有';

  @override
  String mobileStatsEntrySummary(
    int points,
    String rate,
    int made,
    int attempts,
  ) {
    return '$points 点 · 成功率 $rate ($made/$attempts)';
  }

  @override
  String get mobileStatsEntryEmpty => '0 点 · 成功率 —';

  @override
  String get mobileStatsSortedByPoints => '得点順';

  @override
  String mobileStatsMissedSplit(int manual, int auto) {
    return '手動ミス $manual · 自動ミス $auto';
  }

  @override
  String mobileStatsUnreviewedLine(int count) {
    return '未確認の要確認クリップ $count 件（成功率から暫定除外）';
  }

  @override
  String mobileStatsCsvShareFailed(String error) {
    return 'CSVの共有に失敗しました：$error';
  }

  @override
  String mobileStatsTimeBucketsCustom(int minutes) {
    return '$minutes 分ごとのゴール分布';
  }

  @override
  String get mobileExportNonShotExcluded => '非シュートクリップは自動でスキップされます';

  @override
  String get reviewInspectorEmptyHint => '現在の絞り込みにはクリップがありません。上のタブを切り替えてください';

  @override
  String get exportTabClips => 'ハイライト書き出し';

  @override
  String get exportTabStats => '試合スタッツ';

  @override
  String get exportViewFullStats => '詳細な統計を見る';

  @override
  String get exportStatsEmptyTitle => '試合スタッツがありません';

  @override
  String get exportStatsEmptyBody => 'クリップが検出されると、ここに得点と成功率が自動で集計されます。';

  @override
  String get statsShooterUnassignedMissNotice =>
      '自動分類はデフォルトでゴールのみ対象のため、ミスはまだ未分類です。個人の成功率は非表示にしています。';

  @override
  String get statsHitRateHelpBody =>
      'なぜ個人の成功率が — と表示されるのですか？\n自動シューター分けはデフォルトでゴールのみ認識し、ミスは「未分類」に残ります。ゴールだけで計算すると100%になってしまうため非表示にしています。\n\n正確な個人成功率を見る手順：\n1. 確認画面の「ミス」で、本人のミスクリップを割り当てます（A–Lキーで素早く割り当て可能）。\n2. シュートでないクリップはDeleteキーで「非シュート」にすると、より正確な成功率が出ます。';

  @override
  String get statsHitRateHelpTooltip => '— が表示される理由';

  @override
  String statsMadeWithShare(int made, String share) {
    return '$made 本 · $share';
  }

  @override
  String get statsMadeOnlyZero => '0 本';

  @override
  String get statsHighlightsTitle => 'この試合のハイライト';

  @override
  String get statsHighlightScoringLeader => '得点王';

  @override
  String statsHighlightScoringLeaderDetail(int points, int made, String share) {
    return '$points 点（$made 本、全体の $share）';
  }

  @override
  String get statsHighlightLongestStreak => '最長連続ゴール';

  @override
  String statsHighlightStreakValue(int count) {
    return '最大 $count 連続ゴール';
  }

  @override
  String statsHighlightStreakSegment(int segment, String range) {
    return '第 $segment 本 $range';
  }

  @override
  String get statsHighlightHottestPeriod => '最も好調な時間帯';

  @override
  String statsHighlightPeriodValue(String period, int count) {
    return '$period · $count 本';
  }

  @override
  String get statsHighlightThreePointLeader => '3ポイント王';

  @override
  String statsHighlightThreePointValue(String name, int made) {
    return '$name · 3P $made 本';
  }

  @override
  String get statsHighlightFreeThrowLeader => 'フリースロー王';

  @override
  String statsHighlightFreeThrowValue(String name, int made) {
    return '$name · FT $made 本';
  }

  @override
  String get statsHighlightScoringMix => '得点内訳';

  @override
  String statsHighlightScoringMixValue(
    String twoShare,
    String threeShare,
    String ftShare,
  ) {
    return '2点 $twoShare · 3点 $threeShare · FT $ftShare';
  }

  @override
  String get projectTotalClips => '全クリップ';

  @override
  String get projectExportReadyClips => '書き出し対象';

  @override
  String get homeStatusUncounted => '未集計';

  @override
  String get privacyNote => 'プライバシー説明';

  @override
  String mobileStatsShowOtherRows(int count) {
    return '残り $count 行を表示';
  }

  @override
  String get mobileStatsCollapseRows => '折りたたむ';

  @override
  String get mobileReviewPlaybackAssist => '再生アシスト';

  @override
  String get mobileReviewAutoReplay => '自動リプレイ';

  @override
  String get mobileReviewShowTrajectory => '軌道を表示';

  @override
  String get mobileExportClipsDetail => '各クリップを個別に保存';

  @override
  String get mobileExportMergedDetail => '時系列順に1本のハイライトに結合';

  @override
  String get mobileExportLabelsDetail => 'タグごとに動画を生成';

  @override
  String mobileExportOmittedClips(int count) {
    return '$count クリップを書き出さない';
  }

  @override
  String get mobileStatsHighlightTopTag => '最高得点タグ';

  @override
  String mobileStatsHighlightTopTagValue(String name, int points, int made) {
    return '$name · $points 点 · $made 本';
  }

  @override
  String get mobileStatsHighlightPrimaryScoring => '主な得点源';

  @override
  String mobileStatsHighlightPrimaryScoringValue(
    String category,
    int points,
    String share,
  ) {
    return '$category · $points 点（$share）';
  }

  @override
  String get mobileExportOriginalShortDesc => 'クロップなし、縦型より高速';

  @override
  String get mobileExportPortraitShortDesc => 'フレーム再エンコードのため低速・電力消費大';

  @override
  String get mobileExportPortraitDesktopTip =>
      'フルゲーム動画、シューター自動分類、縦型ボール追跡はBHEデスクトップ版がおすすめです（大画面ショートカット・高速書き出し）';

  @override
  String get mobileDesktopLearnMore => 'デスクトップ版を見る';

  @override
  String get mobileDesktopMenuEntry => 'デスクトップ版でより快適に';

  @override
  String get mobileProjectListDesktopTip =>
      'フルゲーム動画や縦型ボール追跡は、BHEデスクトップ版の方が高速です';

  @override
  String get mobileDesktopSheetTitle => 'BHE デスクトップ版';

  @override
  String get mobileDesktopSheetSubtitle =>
      'スマホは1試合の手軽な編集に、長尺試合や細かい整理にはMac / Windowsデスクトップ版が便利です。';

  @override
  String get mobileDesktopBenefitReviewTitle => '大画面ショートカット確認';

  @override
  String get mobileDesktopBenefitReviewBody => '左右移動・ワンキー判定で数百クリップも数分で確認できます。';

  @override
  String get mobileDesktopBenefitShootersTitle => 'シューター自動分類';

  @override
  String get mobileDesktopBenefitShootersBody =>
      '選手を自動で見分け、個人ごとにゴールとスタッツを整理します。';

  @override
  String get mobileDesktopBenefitExportTitle => '縦型ボール追跡＆高速書き出し';

  @override
  String get mobileDesktopBenefitExportBody =>
      'PCパワーで滑らかに9:16クロップし、一括書き出しも快適です。';

  @override
  String get mobileDesktopStoreGuide => 'Mac App StoreまたはPCで「BHE」を検索してください';

  @override
  String get mobileDesktopOfficialSiteLabel => '公式サイト';

  @override
  String get mobileDesktopCopyUrl => '公式サイトURLをコピー';

  @override
  String get mobileDesktopUrlCopied => 'URLをコピーしました';

  @override
  String get shooterRememberOption => '定番リストに保存';

  @override
  String get shooterReferencePickHint => '本人確認のうえ、鮮明なシュート写真を1〜2枚選択';

  @override
  String shooterReferenceCount(int count) {
    return '参照写真 $count 枚';
  }

  @override
  String get shooterNoReference => '名前のみ（写真なし）';

  @override
  String get shooterRosterNameConflict =>
      '同名のメンバーが既にいます。名前を変更するか既存メンバーを選択してください。';

  @override
  String get shooterDeleteReference => 'この参照写真を削除';

  @override
  String shooterPrepareRosterMembers(String names) {
    return '現在の定番メンバー：$names';
  }

  @override
  String shooterPrepareRosterReady(int count) {
    return '$count 名に参照写真あり。次回同じユニフォームで出場時に自動認識しやすくなります。';
  }

  @override
  String get shooterPrepareRosterEmpty => 'この定番リストにはまだ参照写真がありません。';

  @override
  String get shooterRememberCreateMember => '新規定番メンバーを作成';

  @override
  String shooterReferencePhotoLabel(int index) {
    return '参照写真 $index';
  }

  @override
  String get shooterRosterHelp =>
      '今回のリストを選ぶと試合をまたいで選手を認識できます。名前変更時に「定番リストに保存」にチェックすると参照写真を保存し、次回以降自動で照合します。リスト変更で手動割り当て済みクリップは上書きされません。';

  @override
  String get shooterRosterHasReferences => '参照写真あり';

  @override
  String get shooterRosterNoReferences => '参照写真なし';

  @override
  String get reviewShooterGuide =>
      '「変更」をクリックするかキーボードの英字キー（一覧に表示）を押すだけで、事前の自動認識やリスト選択なしでもシューターを付けられます。自動認識後は服装から似ているクリップを提案します。定番リストに写真付きで保存するには「グループを見る」で名前変更時に保存にチェックしてください。';

  @override
  String get reviewFilterGuide =>
      'ゴール・要確認・ミス・非シュート・すべてを切り替えられます。判定同士はいつでも変更でき、書き出しの初期設定はゴールのみです。';

  @override
  String get reviewShortcutsGuide =>
      'C＝ゴール、X＝ミス、V＝非シュート。Shift+Pでゴール前後、Shift+Fでシュート全体。タグは1–9、シューターは左手キー A–G / Q–T / H–L / Y–O、Bで割り当て解除。';

  @override
  String get exportModeGuide =>
      '1本に結合、またはクリップごとの個別書き出しが可能。タグ付け済みならタグ別、シューター分け済みなら個人別でも書き出せます。';

  @override
  String get exportPortraitGuide =>
      '標準の横型は全体視野を保持。「縦型 9:16」は自動でボールを追跡して中央に収め、ショート動画に最適です。プレビューで微調整もできます。';

  @override
  String get filmingGuideButton => '撮影ガイド';

  @override
  String get filmingGuideMenu => 'より正確に撮るコツ';

  @override
  String get shooterNewRoster => '+ 新規リスト';

  @override
  String get shooterNewRosterName => 'リスト名';

  @override
  String get shooterSaveNamedAsRoster => 'この試合の名前付きメンバーをリストに保存';

  @override
  String get shooterSaveCurrentAsRoster => 'リストとして保存';

  @override
  String shooterRosterSavedNamed(String name) {
    return '「$name」として保存しました。この試合の名前付きメンバーが入っています。';
  }

  @override
  String get shooterNameHint => '選手名を入力...';

  @override
  String shooterShirtBlack(int n) {
    return '黒シャツ $n';
  }

  @override
  String shooterShirtWhite(int n) {
    return '白シャツ $n';
  }

  @override
  String shooterShirtGray(int n) {
    return 'グレー $n';
  }

  @override
  String shooterShirtRed(int n) {
    return '赤シャツ $n';
  }

  @override
  String shooterShirtOrange(int n) {
    return 'オレンジ $n';
  }

  @override
  String shooterShirtYellow(int n) {
    return '黄シャツ $n';
  }

  @override
  String shooterShirtGreen(int n) {
    return '緑シャツ $n';
  }

  @override
  String shooterShirtBlue(int n) {
    return '青シャツ $n';
  }

  @override
  String shooterShirtPurple(int n) {
    return '紫シャツ $n';
  }

  @override
  String get shooterRosterCreateError => 'リスト名が空か既に存在します。変更して再試行してください。';

  @override
  String get shooterNoRosterGuide =>
      '定番リストを選択または作成すると、試合をまたいで名前とショートカットを再利用できます。';

  @override
  String get shooterOpenRoster => '今回のリストを開く';

  @override
  String get shooterAutoStart => '自動認識';

  @override
  String get shooterAutoGoals => '自動認識（ゴールのみ）';

  @override
  String get shooterManual => '手動で指定';

  @override
  String get shooterAutoGoalsHint =>
      'デフォルトでゴールと要確認を認識（ミス可能性はスキップ）。自動認識を使わず「変更」で手動指定もできます。';

  @override
  String get shooterManualHint => 'リストを選択・作成すると、自動認識を待たずに手動で指定できます。';

  @override
  String get shooterAutoIncludeSuspect => '要確認クリップを含める（ミス可能性はスキップ）';

  @override
  String get shooterAutoSupplement => 'クリップ追加後は右の ⋯ →「シューターを再認識」で追加認識できます';

  @override
  String get shooterFoldSmallGroups => '少数グループを折る';

  @override
  String shooterAcceptSuggestion(String name) {
    return '$name の可能性あり（クリックで採用）';
  }

  @override
  String get shooterGuideManualAuto =>
      'デフォルトでゴールと要確認を認識（ミス可能性はスキップ）。「変更」や英字キーで直接手動割り当てもできます。';

  @override
  String get shooterNoReferenceAvailable =>
      'このグループには利用可能な参照写真がありません。鮮明なシュート画面を選ぶか、チェックを外して名前のみ変更してください。';

  @override
  String shooterLikeBoth(int groups, int clips, String name) {
    return '$name に似ている未命名グループ $groups 件・未判別 $clips クリップを検出';
  }

  @override
  String shooterLikeGroupsOnly(int groups, int total, String name) {
    return '$name に似ている未命名グループ $groups 件（計 $total クリップ）を検出';
  }

  @override
  String shooterLikeClipsOnly(int clips, String name) {
    return '$name に似ている未判別 $clips クリップを検出';
  }

  @override
  String shooterLikeMore(int count) {
    return 'ほか $count 名';
  }

  @override
  String get shooterLikeReview => '確認して一括割り当て';

  @override
  String get shooterLikeCollapse => '折りたたむ';

  @override
  String get shooterLikeDismiss => 'あとで';

  @override
  String shooterLikePersonTitle(String name) {
    return '$name に似ています';
  }

  @override
  String shooterLikeGroupTile(int count) {
    return '未命名グループ · $count クリップ';
  }

  @override
  String shooterLikeAssign(String name, int count) {
    return '$name に割り当て（$count）';
  }

  @override
  String get shooterLikeSelectAll => 'すべて選択';

  @override
  String get shooterLikeClear => '選択解除';

  @override
  String get shooterLikeUncheckHint => '違うものはチェックを外し、残りを一括割り当てできます（取り消し可能）。';

  @override
  String shooterLikeReviewHint(int count, String name) {
    return 'ほか $count クリップも $name に似ています';
  }

  @override
  String get shooterLikeReviewAction => '確認して割り当て';

  @override
  String get shooterZoomTooltip => 'シューターを拡大表示';

  @override
  String get shooterQuickAssign => '割り当て';

  @override
  String shooterQuickAssignTip(String name) {
    return '選択したクリップを $name に割り当て';
  }

  @override
  String shooterRosterHiddenHint(int count) {
    return 'リスト内の $count 名はまだクリップがありません。クリップ選択後に直接割り当てできます。';
  }

  @override
  String get shooterRosterRegulars => '定番メンバー';

  @override
  String get shooterCreateGroupRegulars => 'またはリストのメンバーを選択';

  @override
  String get shooterRosterChipTip => '今回のリストを切り替え';

  @override
  String shooterRosterSyncLabel(int count) {
    return 'リストに追加 · $count';
  }

  @override
  String shooterRosterSyncTip(int count, String roster) {
    return '今回の新しいメンバー $count 名を「$roster」に追加';
  }

  @override
  String shooterRosterSynced(int count, String roster) {
    return '$count 名を「$roster」に追加しました（既存メンバーはそのまま）。';
  }

  @override
  String shooterRosterSwitchedManual(String name) {
    return '「$name」に切り替えました。自動認識しなくても英字キー（A、S、Dなど）ですぐ割り当てできます。';
  }

  @override
  String shooterRosterSwitchedKeep(String name) {
    return '「$name」に切り替えました。手動割り当ては保持され、自動認識名はクリアされました。新リストで再照合するには「シューターを再認識」を押してください。';
  }

  @override
  String shooterKeptKeysHint(String keys) {
    return '未出場メンバーの保持キー：$keys';
  }

  @override
  String get shooterKeptKeysSeparator => '、';

  @override
  String get shooterRosterDialogTitle => '今回のメンバーリスト';

  @override
  String get shooterRosterDialogSubtitle =>
      'リストを選ぶと固定ショートカットが有効になり、参照写真のある選手は次回から優先的に自動照合されます';

  @override
  String get shooterRosterSearchPlaceholder => 'リスト名やメンバー名を検索...';

  @override
  String get shooterRosterSavedSection => '定番リスト';

  @override
  String shooterRosterCount(int count) {
    return '$count 件';
  }

  @override
  String get shooterRosterActiveBadge => '使用中';

  @override
  String shooterRosterMetaWithRefs(int count, int refs) {
    return '$count 名 · $refs 名に参照写真あり';
  }

  @override
  String shooterRosterMetaNoRefs(int count) {
    return '$count 名 · 参照写真なし';
  }

  @override
  String get shooterRosterSearchEmpty => '一致するリストやメンバーが見つかりません';

  @override
  String get shooterRosterNoneTitle => '今回はリストを使わない';

  @override
  String get shooterRosterNoneMeta => '今回の仮の名前だけでグループ分け';

  @override
  String get shooterRosterNewButton => '+ 新規定番リスト';

  @override
  String get shooterRosterCreateEmpty => '空のリストを作成';

  @override
  String shooterRosterDetailCount(int count, int refs) {
    return '$count 名 · $refs 名に参照写真あり';
  }

  @override
  String get shooterRosterManage => '管理';

  @override
  String get shooterRosterRename => 'リスト名を変更';

  @override
  String get shooterRosterDelete => 'リストを削除';

  @override
  String shooterRosterDeleteBody(String name) {
    return '「$name」を削除すると、リストと保存済み参照写真が削除されます。今回の手動割り当てクリップは変更されません。';
  }

  @override
  String shooterRosterUnsyncedBanner(int count, String name) {
    return '今回の名前付きメンバー $count 名が「$name」に未登録です';
  }

  @override
  String get shooterRosterSyncOneClick => 'まとめてリストに追加';

  @override
  String get shooterRosterRemoveMember => 'リストから外す';

  @override
  String get shooterRosterMembersEmpty => 'メンバーがまだいません。下から追加できます';

  @override
  String shooterRosterAddPlaceholder(String name) {
    return 'メンバー名を入力して「$name」に追加...';
  }

  @override
  String get shooterRosterAddButton => '+ 追加';

  @override
  String shooterRosterDuplicateMember(String name) {
    return '「$name」はすでにこのリストにいます';
  }

  @override
  String get shooterRosterNoneDetailTitle => '今回は定番リストを使いません';

  @override
  String get shooterRosterNoneLead => '単発の試合や初対面のゲーム向け';

  @override
  String get shooterRosterNoneBody1 =>
      '今回付けた名前のみ記録され、定番ショートカットや定番リストには反映されません。';

  @override
  String get shooterRosterNoneBody2 => '今後も一緒にプレーする場合は、いつでも新しいリストとして保存できます。';

  @override
  String get shooterRosterFooterTip => 'リストを切り替えても手動割り当て済みクリップは変更されません';

  @override
  String shooterRosterSwitchTo(String name) {
    return '「$name」に切り替え';
  }

  @override
  String get shooterRosterClearSelection => '今回はリストを適用しない';

  @override
  String get shooterRosterDone => '完了';

  @override
  String shooterZeroRegularsToggle(int count) {
    return '未出場メンバー（$count 名）';
  }

  @override
  String get shooterRerunFull => 'すべて再認識';

  @override
  String get shooterRerunFullImpact =>
      '旧キャッシュをスキップして最新エンジンで全クリップを再抽出・自動分類します。手動割り当ては保持されます。';

  @override
  String get shooterErrNoCandidates =>
      '認識できるゴールまたは要確認クリップがありません。先に検出を完了するかクリップを手動追加してください。';

  @override
  String get shooterErrSourcesFailed =>
      '元動画を読み込めません。ファイルが移動または削除されていないか確認してください。';

  @override
  String get shooterErrInterrupted => '前回の認識が中断されました。再試行で続けられます。';

  @override
  String get shooterSectionPending => '未処理';

  @override
  String shooterSectionRoster(String name) {
    return '定番リスト · $name';
  }

  @override
  String get shooterSectionReorderHint => 'ドラッグで並替';

  @override
  String get shooterSectionNamed => '名前付きメンバー';

  @override
  String get shooterSectionGuests => 'その他の選手';

  @override
  String get shooterSectionGuestsHint => 'キー自動割当';

  @override
  String get shooterSectionUnnamed => '未命名グループ';

  @override
  String shooterMergeRenameTitle(String name) {
    return '既存の「$name」と統合しますか？';
  }

  @override
  String shooterMergeRenameBody(int count, String name) {
    return '「$name」はすでに存在します。統合すると現在の $count クリップは「$name」にまとめられ、このグループはなくなります。';
  }

  @override
  String get shooterMergeAction => '統合';

  @override
  String get shooterRerunConfirm => 'シューターを再認識';

  @override
  String shooterExportPendingSkipped(int count) {
    return '未判別 $count クリップは書き出されません';
  }

  @override
  String get shooterExportOrganize => '整理する';

  @override
  String get shooterRosterEmptyList =>
      '定番リストがまだありません。下の「+ 新規定番リスト」からよく一緒にプレーする仲間を保存できます。';

  @override
  String shooterRosterRemoveMemberTitle(String name) {
    return '「$name」をリストから外しますか？';
  }

  @override
  String get shooterRosterRemoveMemberBody =>
      '保存済み参照写真も削除されます。今回割り当て済みのクリップは保持されます。';

  @override
  String get shooterRosterRemoveAction => '外す';

  @override
  String get shooterDeleteReferenceTitle => 'この参照写真を削除しますか？';

  @override
  String get shooterDeleteReferenceBody =>
      '参照写真は試合間で共有されています。削除すると次回以降の自動認識に使われなくなりますが、今回割り当て済みのクリップは保持されます。';

  @override
  String get shooterDeleteAction => '削除';

  @override
  String get shooterCancelledKeep => '認識をキャンセルしました。以前のグループは保持されます';

  @override
  String shooterRosterChipNamed(String name) {
    return 'リスト · $name';
  }

  @override
  String get shooterRosterChipEmpty => 'リスト選択';

  @override
  String get projectDetails => 'プロジェクト詳細';

  @override
  String get openSourceVideoLocation => '元動画の場所を開く';

  @override
  String get openSourceVideoMissingHint => '元動画が移動されています';

  @override
  String get openProjectDataFolder => 'プロジェクトデータフォルダを開く';

  @override
  String projectInfoMetaCreatedUpdated(String created, String updated) {
    return '作成 $created · 更新 $updated';
  }

  @override
  String get projectInfoSourceSection => '元動画情報';

  @override
  String projectInfoSourceCount(int count) {
    return '元動画情報（計 $count 本）';
  }

  @override
  String projectInfoExpandVideos(int count) {
    return 'すべて展開（$count 本）';
  }

  @override
  String get projectInfoCollapseVideos => '折りたたむ';

  @override
  String get projectInfoSourceMovedTitle => '元動画が移動されています';

  @override
  String get projectInfoSourceMovedDesc =>
      '元動画が移動または削除されました。既存の解析記録は閲覧できますが、再生と書き出しには再リンクが必要です。';

  @override
  String get projectInfoSourceMissingShort => '元のパスにファイルが見つかりません';

  @override
  String get projectInfoRelink => '再リンク';

  @override
  String get projectInfoOpenLocation => '場所を開く';

  @override
  String get projectInfoCopyPath => 'パスをコピー';

  @override
  String get projectInfoCopied => 'パスをコピーしました';

  @override
  String get projectInfoLandscape => '横型';

  @override
  String get projectInfoPortrait => '縦型';

  @override
  String projectInfoCodecColor(String codec, String color) {
    return 'コーデック：$codec · カラー：$color';
  }

  @override
  String projectInfoCodecOnly(String codec) {
    return 'コーデック：$codec';
  }

  @override
  String get projectInfoColorDolbyVision => 'Dolby Vision';

  @override
  String get projectInfoAnalysisSection => '解析・認識履歴';

  @override
  String get projectInfoAnalysisModeLabel => '解析モード';

  @override
  String get projectInfoAnalysisModeStandard => '標準解析';

  @override
  String get projectInfoAnalysisModeFast => '高速解析';

  @override
  String get projectInfoAnalysisDurationLabel => '解析時間';

  @override
  String get projectInfoAnalysisCompletedLabel => '完了日時';

  @override
  String get projectInfoAnalysisDeviceLabel => 'アクセラレーション';

  @override
  String get projectInfoGpuAccelerated => 'GPUアクセラレーション';

  @override
  String get projectInfoCpuMode => 'CPUモード';

  @override
  String get projectInfoNotRecorded => '未記録';

  @override
  String projectInfoClipsTotal(int count) {
    return '計 $count クリップ';
  }

  @override
  String projectInfoClipsGoals(int count) {
    return 'ゴール $count';
  }

  @override
  String projectInfoClipsSuspect(int count) {
    return '要確認 $count';
  }

  @override
  String projectInfoClipsExcluded(int count) {
    return 'ミス $count';
  }

  @override
  String projectInfoClipsNonShot(int count) {
    return '非シュート $count';
  }

  @override
  String projectInfoClipsReviewed(int count) {
    return '確認済み $count';
  }

  @override
  String get projectInfoShooterLabel => 'シューター分け';

  @override
  String get projectInfoShooterNotRun => 'シューター分け未実行';

  @override
  String projectInfoShooterSummary(int groups, int pending) {
    return '$groups組 · 未判別$pending件';
  }

  @override
  String projectInfoShooterSummaryWithTime(
    int groups,
    int pending,
    String time,
  ) {
    return '$groups組 · 未判別$pending件 · $time';
  }

  @override
  String get projectInfoRosterLabel => '今回のリスト';

  @override
  String get projectInfoNoRoster => 'リスト未選択';

  @override
  String get projectInfoStorageSection => 'プロジェクトデータと容量';

  @override
  String get projectInfoStorageNote => '元動画は削除されません';

  @override
  String get projectInfoOpenDataDir => 'フォルダを開く';

  @override
  String get projectInfoCleanableLabel => '削除可能なキャッシュ';

  @override
  String projectInfoCleanableBreakdown(
    String proxies,
    String portrait,
    String previews,
    String detections,
  ) {
    return 'プロキシ $proxies · 縦型 $portrait · 確認 $previews · 検出 $detections';
  }

  @override
  String get projectInfoRetainedLabel => '安全に保持';

  @override
  String projectInfoRetainedBreakdown(
    String db,
    String shooter,
    String exports,
  ) {
    return 'データベース $db · シューター画像 $shooter · 書き出し済み動画 $exports';
  }

  @override
  String projectInfoCleanCacheButton(String size) {
    return 'プレビューキャッシュを削除（約 $size 解放）';
  }

  @override
  String get projectInfoCleanCacheZero => '削除可能なキャッシュはありません';

  @override
  String get projectInfoCleanCacheBusy => '処理実行中のため削除できません';

  @override
  String get projectInfoCleanConfirmTitle => 'プレビューキャッシュを削除しますか？';

  @override
  String projectInfoCleanConfirmBody(String size) {
    return '解放可能なキャッシュファイル（約 $size）を削除します。確認履歴、シューター分け、書き出し済み動画は削除されません。必要なときに自動再生成されます。';
  }

  @override
  String get projectInfoCleanConfirmMissingWarning =>
      '元動画の移動が検出されました。ローカルプレビューを削除すると、再リンクするまでキャッシュ済みクリップを再生できなくなります。';

  @override
  String get projectInfoCleanConfirmAction => '削除を実行';

  @override
  String projectInfoCleanSuccess(String size) {
    return 'プレビューキャッシュを削除し、$size 解放しました';
  }

  @override
  String projectInfoCleanFailed(String error) {
    return 'キャッシュの削除に失敗しました：$error';
  }

  @override
  String projectInfoRecentExport(
    String mode,
    int count,
    String size,
    String time,
  ) {
    return '最近の書き出し：$mode · $count クリップ · $size · $time';
  }

  @override
  String get projectInfoNoExports => '書き出し履歴がありません';

  @override
  String get projectInfoExportModeMerge => '結合書き出し';

  @override
  String get projectInfoExportModeSeparate => '個別書き出し';

  @override
  String get projectInfoExportModeByShooter => 'シューター別に書き出し';

  @override
  String get projectInfoExportModeByTag => 'タグ別に書き出し';

  @override
  String projectInfoLoadFailed(String error) {
    return 'プロジェクト詳細の読み込みに失敗しました：$error';
  }

  @override
  String get projectInfoRelinkSuccess => '元動画を再リンクしました';

  @override
  String get projectInfoRelinkSourceChanged =>
      '選択したファイルはこのプロジェクトの元動画と一致しません。元の動画ファイルを選び直すか、別の動画を使う場合は新規プロジェクトを作成してください。';

  @override
  String projectInfoRelinkFailed(String error) {
    return '再リンクに失敗しました：$error';
  }

  @override
  String get projectInfoStatusMissing => '元動画なし';

  @override
  String get projectInfoStatusExported => '書き出し済み';

  @override
  String get projectInfoStatusPending => '未確認';

  @override
  String get projectInfoStatusEmpty => 'クリップなし';

  @override
  String get projectInfoStatusAnalyzing => '解析中';

  @override
  String get projectInfoLoading => 'プロジェクト詳細を読み込み中…';

  @override
  String get videoRotate90 => '90° 回転';

  @override
  String get videoRotateTooltip => '時計回りに 90° 回転（元動画ファイルは変更されません）';

  @override
  String get videoRotateDisabledDetectingRoi => 'リングを認識中です。完了後に回転できます';

  @override
  String get videoRotateDisabledBusy => '処理を実行中です。完了後に回転できます';

  @override
  String get videoRotateRedetectRoi => 'リングを自動認識';

  @override
  String get videoRotateConfirmTitle => '動画を回転して解析結果をクリアしますか？';

  @override
  String get videoRotateConfirmBody =>
      '動画の向きを回転すると、この動画の既存クリップ、審査結果、リング領域、シューター割り当て、およびこの試合から保存した参照写真はすべて消去され、再解析が必要になります。元動画ファイルは変更されません。';

  @override
  String get videoRotateConfirmAction => '回転してクリア';

  @override
  String videoRotateNoticeWithRoi(int degrees) {
    return '$degrees° に回転しました。リング領域を再確認してください。';
  }

  @override
  String get videoRotateNoticeResetWithRoi => '元の向きに戻しました。リング領域を再確認してください。';

  @override
  String videoRotateNoticeAngle(int degrees) {
    return '$degrees° に回転しました';
  }

  @override
  String get videoRotateNoticeReset => '元の向きに戻しました';

  @override
  String projectInfoRotated(int degrees) {
    return '回転 $degrees°';
  }

  @override
  String get missingVideoLocateTitle => '元動画ファイルが見つかりません';

  @override
  String missingVideoLocateBodyWithName(String fileName) {
    return '元動画「$fileName」が見つかりません（移動または名前が変更された可能性があります）。元の動画ファイルを選び直すと、審査結果・リング領域・シューター割り当てをすべて保持できます。先にプロジェクトを開いて既存の記録を確認することもできます。';
  }

  @override
  String get missingVideoLocateBody =>
      '元動画ファイルが移動または名前変更された可能性があります。元の動画ファイルを選び直すと、審査結果・リング領域・シューター割り当てをすべて保持できます。先にプロジェクトを開いて既存の記録を確認することもできます。';

  @override
  String get missingVideoOpenWithoutRelink => 'このまま開く';

  @override
  String get missingVideoLocateAction => '元動画を選択';

  @override
  String get relinkDifferentVideoConfirmTitle =>
      '選択した動画が元動画と異なります。置き換えてクリアしますか？';

  @override
  String get relinkDifferentVideoConfirmBody =>
      '選択したファイルはこのプロジェクトの元動画ではありません。置き換えると、この動画の候補クリップ、審査結果、リング領域、シューター割り当て、この試合から保存した参照写真がすべて消去され、元に戻せません。記録を残す場合はキャンセルして元動画を選び直してください。';

  @override
  String get relinkDifferentVideoConfirmAction => '置き換えてクリア';

  @override
  String get importAutoDetectRoiNotFound =>
      'リングを自動検出できませんでした。画面上で直接ドラッグしてリング領域を囲んでください。';

  @override
  String get shooterRosterNameDuplicate => '同じ名前のリストが既にあります。別の名前を入力してください。';

  @override
  String get shooterRosterNameEmpty => 'リスト名を入力してください。';
}
