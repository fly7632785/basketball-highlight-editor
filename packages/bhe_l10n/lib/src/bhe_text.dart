import '../src/generated/bhe_localizations.dart';
import 'package:flutter/widgets.dart';

import 'bhe_locale.dart';

/// Translates legacy status/error text that is persisted by the engine or
/// emitted by native plugins before the UI localization layer can see it.
/// New user-facing copy should use an ARB getter instead.
extension BheLocalizedText on BheLocalizations {
  String text(String source) {
    final code = BheLocale.codeForLocaleName(localeName);
    if (code == 'zh') return source;
    if (code == 'zh_Hant') return _textZhHant(source);
    if (code == 'ja') return _textJa(source);
    return _textEn(source);
  }

  String _textZhHant(String source) {
    final direct = _traditionalChineseText[source];
    if (direct != null) return direct;
    const exceptionPrefix = 'Exception: ';
    final normalized = source.startsWith(exceptionPrefix)
        ? source.substring(exceptionPrefix.length)
        : source;
    final normalizedDirect = _traditionalChineseText[normalized];
    if (normalizedDirect != null) return normalizedDirect;
    final newline = normalized.indexOf('\n');
    if (newline >= 0) {
      final first = normalized.substring(0, newline);
      final translated = _textZhHant(first);
      if (translated != first) {
        return '$translated${normalized.substring(newline)}';
      }
    }
    final codedError = RegExp(
      r'^([A-Z][A-Z0-9_]+): (.+)$',
    ).firstMatch(normalized);
    if (codedError != null) {
      return '${codedError.group(1)}: ${_textZhHant(codedError.group(2)!)}';
    }
    final errorWithDetail = RegExp(
      r'^(视频预览加载失败|自动切换标记画面失败|标记画面切换失败|任务状态加载失败|导出记录加载失败|关闭项目失败|退出前保存项目失败|候选片段加载失败|开始记录审核耗时失败)：(.+)$',
    ).firstMatch(normalized);
    if (errorWithDetail != null) {
      const labels = <String, String>{
        '视频预览加载失败': '影片預覽載入失敗',
        '自动切换标记画面失败': '自動切換標記畫面失敗',
        '标记画面切换失败': '標記畫面切換失敗',
        '任务状态加载失败': '任務狀態載入失敗',
        '导出记录加载失败': '匯出記錄載入失敗',
        '关闭项目失败': '關閉專案失敗',
        '退出前保存项目失败': '退出前儲存專案失敗',
        '候选片段加载失败': '候選片段載入失敗',
        '开始记录审核耗时失败': '開始記錄審核耗時失敗',
      };
      return '${labels[errorWithDetail.group(1)]}：${_textZhHant(errorWithDetail.group(2)!)}';
    }
    final engineDetail = RegExp(
      r'^(无法向 Engine 发送请求|请求处理超时)：(.+)$',
    ).firstMatch(normalized);
    if (engineDetail != null) {
      final label = engineDetail.group(1) == '请求处理超时'
          ? '請求處理逾時'
          : '無法向 Engine 發送請求';
      return '$label：${_textZhHant(engineDetail.group(2)!)}';
    }
    final exited = RegExp(
      r'^Engine 进程已退出（exitCode=(\d+)）(?:[：:](.+))?$',
    ).firstMatch(normalized);
    if (exited != null) {
      return 'Engine 處理程序已結束（exitCode=${exited.group(1)}）${exited.group(2) == null ? '' : '：${_textZhHant(exited.group(2)!.trim())}'}';
    }
    final missingId = RegExp(r'^Engine 返回的 (.+) 缺少 id$').firstMatch(normalized);
    if (missingId != null) {
      return 'Engine 返回的 ${missingId.group(1)} 缺少 id';
    }
    final dyn = _translateDynamicZhHant(normalized, _textZhHant);
    if (dyn != null) return dyn;
    for (final entry in _traditionalChineseText.entries) {
      if (entry.key.endsWith('：') && normalized.startsWith(entry.key)) {
        return '${entry.value}${normalized.substring(entry.key.length)}';
      }
    }
    return source;
  }

  String _textJa(String source) {
    final direct = _japaneseText[source];
    if (direct != null) return direct;
    const exceptionPrefix = 'Exception: ';
    final normalized = source.startsWith(exceptionPrefix)
        ? source.substring(exceptionPrefix.length)
        : source;
    final normalizedDirect = _japaneseText[normalized];
    if (normalizedDirect != null) return normalizedDirect;
    final newline = normalized.indexOf('\n');
    if (newline >= 0) {
      final first = normalized.substring(0, newline);
      final translated = _textJa(first);
      if (translated != first) {
        return '$translated${normalized.substring(newline)}';
      }
    }
    final codedError = RegExp(
      r'^([A-Z][A-Z0-9_]+): (.+)$',
    ).firstMatch(normalized);
    if (codedError != null) {
      return '${codedError.group(1)}: ${_textJa(codedError.group(2)!)}';
    }
    final errorWithDetail = RegExp(
      r'^(视频预览加载失败|自动切换标记画面失败|标记画面切换失败|任务状态加载失败|导出记录加载失败|关闭项目失败|退出前保存项目失败|候选片段加载失败|开始记录审核耗时失败)：(.+)$',
    ).firstMatch(normalized);
    if (errorWithDetail != null) {
      const labels = <String, String>{
        '视频预览加载失败': '動画プレビューの読み込みに失敗しました',
        '自动切换标记画面失败': 'マーク画面の自動切り替えに失敗しました',
        '标记画面切换失败': 'マーク画面の切り替えに失敗しました',
        '任务状态加载失败': 'タスク状態の読み込みに失敗しました',
        '导出记录加载失败': '書き出し履歴の読み込みに失敗しました',
        '关闭项目失败': 'プロジェクトを閉じられませんでした',
        '退出前保存项目失败': '終了前のプロジェクト保存に失敗しました',
        '候选片段加载失败': '候補クリップの読み込みに失敗しました',
        '开始记录审核耗时失败': '確認時間の計測を開始できませんでした',
      };
      return '${labels[errorWithDetail.group(1)]}：${_textJa(errorWithDetail.group(2)!)}';
    }
    final engineDetail = RegExp(
      r'^(无法向 Engine 发送请求|请求处理超时)：(.+)$',
    ).firstMatch(normalized);
    if (engineDetail != null) {
      final label = engineDetail.group(1) == '请求处理超时'
          ? 'リクエストがタイムアウトしました'
          : 'Engine にリクエストを送信できませんでした';
      return '$label：${_textJa(engineDetail.group(2)!)}';
    }
    final exited = RegExp(
      r'^Engine 进程已退出（exitCode=(\d+)）(?:[：:](.+))?$',
    ).firstMatch(normalized);
    if (exited != null) {
      return 'Engine プロセスが終了しました（exitCode=${exited.group(1)}）${exited.group(2) == null ? '' : '：${_textJa(exited.group(2)!.trim())}'}';
    }
    final missingId = RegExp(r'^Engine 返回的 (.+) 缺少 id$').firstMatch(normalized);
    if (missingId != null) {
      return 'Engine の応答（${missingId.group(1)}）に id がありません';
    }
    final dyn = _translateDynamicJa(normalized, _textJa);
    if (dyn != null) return dyn;
    for (final entry in _japaneseText.entries) {
      if (entry.key.endsWith('：') && normalized.startsWith(entry.key)) {
        return '${entry.value}${normalized.substring(entry.key.length)}';
      }
    }
    return _textEn(source);
  }

  String _textEn(String source) {
    if (source == '工作目录无法访问或写入，请在偏好设置中重新选择文件夹。') {
      return workDirectoryUnavailable;
    }
    if (source == '工作目录位于已有项目内，请重新选择项目之外的文件夹。') {
      return workDirectoryInsideProject;
    }
    if (source == '该项目文件夹内还有其他项目，已取消删除以保护其中的数据。') {
      return deleteProjectNested;
    }
    if (source == '此路径经过目录链接或无法验证。请从项目的原始位置打开后再删除。' ||
        source == '项目路径异常（可能经过快捷方式/链接），请从原始位置打开后再删除' ||
        source == '项目位置经过快捷方式，无法直接删除。请到原文件夹打开后再删。') {
      return deleteProjectRedirected;
    }
    if (source == '先看进筐前后') return reviewMomentPreview;
    if (source == '看完整出手') return reviewFullClip;
    final direct = _englishText[source];
    if (direct != null) return direct;
    final exceptionPrefix = 'Exception: ';
    final normalized = source.startsWith(exceptionPrefix)
        ? source.substring(exceptionPrefix.length)
        : source;
    final normalizedDirect = _englishText[normalized];
    if (normalizedDirect != null) return normalizedDirect;
    final newline = normalized.indexOf('\n');
    if (newline >= 0) {
      final first = normalized.substring(0, newline);
      final translated = text(first);
      if (translated != first) {
        return '$translated${normalized.substring(newline)}';
      }
    }
    final codedError = RegExp(
      r'^([A-Z][A-Z0-9_]+): (.+)$',
    ).firstMatch(normalized);
    if (codedError != null) {
      return '${codedError.group(1)}: ${text(codedError.group(2)!)}';
    }
    final errorWithDetail = RegExp(
      r'^(视频预览加载失败|自动切换标记画面失败|标记画面切换失败|任务状态加载失败|导出记录加载失败|关闭项目失败|退出前保存项目失败|候选片段加载失败|开始记录审核耗时失败)：(.+)$',
    ).firstMatch(normalized);
    if (errorWithDetail != null) {
      const labels = <String, String>{
        '视频预览加载失败': 'Video preview failed',
        '自动切换标记画面失败': 'Could not switch the marked frame',
        '标记画面切换失败': 'Could not switch the marked frame',
        '任务状态加载失败': 'Could not load task status',
        '导出记录加载失败': 'Could not load export history',
        '关闭项目失败': 'Could not close the project',
        '退出前保存项目失败': 'Could not save the project before exit',
        '候选片段加载失败': 'Could not load candidate clips',
        '开始记录审核耗时失败': 'Could not start review timing',
      };
      return '${labels[errorWithDetail.group(1)]}: ${text(errorWithDetail.group(2)!)}';
    }
    final engineDetail = RegExp(
      r'^(无法向 Engine 发送请求|请求处理超时)：(.+)$',
    ).firstMatch(normalized);
    if (engineDetail != null) {
      final label = engineDetail.group(1) == '请求处理超时'
          ? 'Request timed out'
          : 'Could not send the request to Engine';
      return '$label: ${text(engineDetail.group(2)!)}';
    }
    final exited = RegExp(
      r'^Engine 进程已退出（exitCode=(\d+)）(?:[：:](.+))?$',
    ).firstMatch(normalized);
    if (exited != null) {
      return 'Engine process exited (exitCode=${exited.group(1)})${exited.group(2) == null ? '' : ': ${text(exited.group(2)!.trim())}'}';
    }
    final missingId = RegExp(r'^Engine 返回的 (.+) 缺少 id$').firstMatch(normalized);
    if (missingId != null) {
      return 'Engine response for ${missingId.group(1)} is missing an id';
    }
    final dynamicText = _translateDynamic(normalized);
    if (dynamicText != null) return dynamicText;
    for (final entry in _englishText.entries) {
      if (entry.key.endsWith('：') && normalized.startsWith(entry.key)) {
        return '${entry.value}${normalized.substring(entry.key.length)}';
      }
    }
    return source;
  }
}

/// Transitional bridge for copy that is assembled by the current UI. It lets
/// persisted/native messages and the remaining legacy labels follow the
/// selected locale while they are moved to ARB getters incrementally.
extension BheBuildContextText on BuildContext {
  String bheText(String source) {
    final l10n = Localizations.of<BheLocalizations>(this, BheLocalizations);
    return l10n?.text(source) ?? source;
  }
}

final _mobileCountCopy = <(RegExp, String Function(String))>[
  (
    RegExp(r'^将导出 (\d+) 个竖屏视频$'),
    (n) => n == '1'
        ? 'Will export 1 portrait video'
        : 'Will export $n portrait videos',
  ),
  (
    RegExp(r'^已导出 (\d+) 个竖屏视频$'),
    (n) =>
        n == '1' ? 'Exported 1 portrait video' : 'Exported $n portrait videos',
  ),
  (
    RegExp(r'^(\d+) 段没找到球，画面可能不准$'),
    (n) =>
        'Ball not found in $n ${n == "1" ? "clip" : "clips"}; framing may be off',
  ),
  (RegExp(r'^第 (\d+) 段没导出成功，已停下$'), (n) => 'Clip $n failed. Export stopped.'),
  (RegExp(r'^很可能没进 (\d+)$'), (n) => 'Likely missed $n'),
  (RegExp(r'^可能没进 (\d+) 段$'), (n) => 'Maybe missed $n clips'),
  (RegExp(r'^看折叠的 (\d+)$'), (n) => 'View $n folded'),
  (RegExp(r'^把 (\d+) 段标为没进？$'), (n) => 'Mark $n clips as missed?'),
  (
    RegExp(r'^把这 (\d+) 段还没审的片段都标为未进？可随时撤销。$'),
    (n) =>
        'Mark these $n unreviewed clips as missed? You can undo this anytime.',
  ),
  (
    RegExp(r'^(\d+) 段已标为没进，点左下角可撤销$'),
    (n) => '$n clips marked as missed. Undo at bottom left',
  ),
  (RegExp(r'^导出 (\d+) 段进球$'), (n) => 'Export $n goals'),
  (RegExp(r'^去审 (\d+) 段疑似$'), (n) => 'Review $n uncertain'),
  (RegExp(r'^看 (\d+) 段$'), (n) => 'View $n clips'),
  (RegExp(r'^将导出 (\d+) 段$'), (n) => 'Will export $n clips'),
  (RegExp(r'^其中很可能没进 (\d+)$'), (n) => '$n of them likely missed'),
  (RegExp(r'^其中可能没进 (\d+) 段$'), (n) => '$n of them maybe missed'),
  (RegExp(r'^没标签的 (\d+) 段不导出$'), (n) => '$n untagged clips skipped'),
  (RegExp(r'^进球 (\d+)$'), (n) => '$n goals'),
  (RegExp(r'^疑似 (\d+)$'), (n) => '$n uncertain'),
  (RegExp(r'^排除 (\d+)$'), (n) => '$n excluded'),
  (RegExp(r'^未进 (\d+)$'), (n) => '$n missed'),
];

String? _translateDynamic(String source) {
  final mergeTiming = RegExp(
    r'^「(.+)」在 (\S+) 秒的视频时间戳无法用于合并。请选择有画面的时间段，或从原设备重新导出该视频后再试。$',
  ).firstMatch(source);
  if (mergeTiming != null) {
    return 'Video timing in “${mergeTiming[1]}” at ${mergeTiming[2]} seconds '
        'cannot be used for this merge. Choose a range with playable video '
        'or export the video again from its original device.';
  }
  final mobileReviewProgress = RegExp(
    r'^疑似剩 (\d+) · 已审 (\d+)$',
  ).firstMatch(source);
  if (mobileReviewProgress != null) {
    return '${mobileReviewProgress[1]} uncertain left · ${mobileReviewProgress[2]} reviewed';
  }
  final groupedExport = RegExp(
    r'^将导出 (\d+) 个视频 · 共 (\d+) 段$',
  ).firstMatch(source);
  if (groupedExport != null) {
    final videos = groupedExport[1]!;
    final clips = groupedExport[2]!;
    return 'Will export $videos ${videos == '1' ? 'video' : 'videos'}'
        ' · $clips ${clips == '1' ? 'clip' : 'clips'}';
  }
  for (final (pattern, translate) in _mobileCountCopy) {
    final match = pattern.firstMatch(source);
    if (match != null) return translate(match[1]!);
  }
  final tierExport = RegExp(r'^将导出 (\d+) 段 · (.+)$').firstMatch(source);
  if (tierExport != null)
    return 'Will export ${tierExport.group(1)} clips · ${tierExport.group(2)}';
  final tierInspect = RegExp(r'^去审核页看这 (\d+) 段 →$').firstMatch(source);
  if (tierInspect != null)
    return 'Review these ${tierInspect.group(1)} clips →';
  final likelyMissCount = RegExp(r'^可能没进 (\d+) · 没看到球穿过篮筐$').firstMatch(source);
  if (likelyMissCount != null) {
    return 'Maybe missed ${likelyMissCount.group(1)} · ball not seen going through the rim';
  }
  final likelyMissCountNew = RegExp(
    r'^可能没进 (\d+) 段 · 没看到进筐$',
  ).firstMatch(source);
  if (likelyMissCountNew != null) {
    return 'Maybe missed ${likelyMissCountNew.group(1)} clips · not seen going in';
  }
  final suspectProgress = RegExp(
    r'^疑似 (\d+) 段 · 已审 (\d+)（判进 (\d+) · 判没进 (\d+)） · 剩 (\d+)$',
  ).firstMatch(source);
  if (suspectProgress != null) {
    return 'Uncertain ${suspectProgress.group(1)} · reviewed ${suspectProgress.group(2)} (goals ${suspectProgress.group(3)} · missed ${suspectProgress.group(4)}) · left ${suspectProgress.group(5)}';
  }
  final suspectProgressCompact = RegExp(
    r'^疑似 (\d+) 段 · 已审 (\d+)（进 (\d+) / 没进 (\d+)）· 剩 (\d+)$',
  ).firstMatch(source);
  if (suspectProgressCompact != null) {
    return 'Uncertain ${suspectProgressCompact.group(1)} · reviewed ${suspectProgressCompact.group(2)} (goals ${suspectProgressCompact.group(3)} / missed ${suspectProgressCompact.group(4)}) · left ${suspectProgressCompact.group(5)}';
  }
  final exportFilterBanner = RegExp(
    r'^导出筛选中：(.+)（(\d+) 段）$',
  ).firstMatch(source);
  if (exportFilterBanner != null) {
    return 'Export filter: ${exportFilterBanner.group(1)} (${exportFilterBanner.group(2)} clips)';
  }
  final tagPlus = RegExp(r'^标签 \+(\d+)$').firstMatch(source);
  if (tagPlus != null) return 'Tags +${tagPlus.group(1)}';

  final storage = RegExp(r'^手机空间不足，还需要约 ([0-9.]+) GB。$').firstMatch(source);
  if (storage != null)
    return 'Not enough phone storage. Free about ${storage.group(1)} GB and try again.';

  final missingOpened = RegExp(
    r'^第 ([\d、]+) 段的原视频找不到，请在导入页重新定位$',
  ).firstMatch(source);
  if (missingOpened != null) {
    return 'The original video for part ${missingOpened.group(1)!.replaceAll('、', ', ')} is missing - relink it on the Import page';
  }
  final missingSkipped = RegExp(
    r'^第 ([\d、]+) 段的原视频找不到，已跳过；请在导入页重新定位后再分析$',
  ).firstMatch(source);
  if (missingSkipped != null) {
    return 'The original video for part ${missingSkipped.group(1)!.replaceAll('、', ', ')} is missing, so it was skipped - relink it on the Import page, then analyse';
  }
  final volumePercent = RegExp(r'^音量 (\d+)%$').firstMatch(source);
  if (volumePercent != null) return 'Volume ${volumePercent.group(1)}%';
  final exportElapsed = RegExp(r'^已用 (\d+:\d+(?::\d+)?)$').firstMatch(source);
  if (exportElapsed != null) return 'Elapsed ${exportElapsed.group(1)}';
  final savedPath = RegExp(
    r'^项目(可能)?保存在：([\s\S]+)，可在首页「打开项目」选择该文件夹。$',
  ).firstMatch(source);
  if (savedPath != null) {
    final prefix = savedPath.group(1) == null
        ? 'Project saved at'
        : 'Project may have been saved at';
    return '$prefix: ${savedPath.group(2)}. Select this folder using “Open project” on the home screen.';
  }
  final historyMore = RegExp(r'^查看全部 (\d+) 条$').firstMatch(source);
  if (historyMore != null) return 'View all ${historyMore.group(1)} entries';
  final labelBatch = RegExp(r'^已完成 (\d+)/(\d+) 个标签$').firstMatch(source);
  if (labelBatch != null)
    return '${labelBatch.group(1)}/${labelBatch.group(2)} labels completed';
  final labelProgress = RegExp(r'^正在合成标签 (\d+)/(\d+)：(.+)$').firstMatch(source);
  if (labelProgress != null)
    return 'Merging label ${labelProgress.group(1)}/${labelProgress.group(2)}: ${labelProgress.group(3) == '未标记' ? 'Unlabelled' : labelProgress.group(3)}';
  final mobileFormat = RegExp(r'^这个视频的格式（(.+)）手机无法处理。$').firstMatch(source);
  if (mobileFormat != null)
    return 'This phone cannot process this video format (${mobileFormat.group(1)}).';
  final mobileFormatNew = RegExp(
    r'^手机不支持这个视频格式（(.+)），建议先转成普通 MP4 再导入。$',
  ).firstMatch(source);
  if (mobileFormatNew != null)
    return 'This phone does not support this video format (${mobileFormatNew.group(1)}). Convert it to a standard MP4 and try again.';
  final mediaReadinessTimeout = RegExp(
    r'^视频读取超时（已等 (\d+) 秒）。如果视频在网盘或共享文件夹里，请检查网络后点「重新加载视频」。$',
  ).firstMatch(source);
  if (mediaReadinessTimeout != null) {
    return 'Timed out reading the video (waited ${mediaReadinessTimeout.group(1)}s). If the file is on cloud storage or a shared folder, check your network and tap “Reload video”.';
  }

  final gameStatsSummary = RegExp(
    r'^保留 (\d+) 个(?: · 命中率估算 (\d+)%)?$',
  ).firstMatch(source);
  if (gameStatsSummary != null) {
    final rate = gameStatsSummary.group(2);
    return rate == null
        ? '${gameStatsSummary.group(1)} kept'
        : '${gameStatsSummary.group(1)} kept · est. hit rate $rate%';
  }
  final untaggedReminder = RegExp(r'^还有 (\d+) 个片段未标标签$').firstMatch(source);
  if (untaggedReminder != null) {
    final n = untaggedReminder.group(1);
    return n == '1'
        ? '1 clip is still untagged'
        : '$n clips are still untagged';
  }
  final historyPartial = RegExp(r'^部分完成 (\d+)/(\d+)$').firstMatch(source);
  if (historyPartial != null) {
    return 'Partial ${historyPartial.group(1)}/${historyPartial.group(2)}';
  }
  final historyDone = RegExp(r'^全部完成 (\d+)$').firstMatch(source);
  if (historyDone != null) return 'Done · ${historyDone.group(1)}';
  final excludedSplit = RegExp(r'^手动 (\d+) · 复核 (\d+)$').firstMatch(source);
  if (excludedSplit != null) {
    return 'Manual ${excludedSplit.group(1)} · Rim ${excludedSplit.group(2)}';
  }
  final reducedClips = RegExp(r'^合并后减少了 (\d+) 个片段$').firstMatch(source);
  if (reducedClips != null) {
    return 'Merging reduced the clip count by ${reducedClips.group(1)}.';
  }
  final mergedOverlap = RegExp(r'^有 (\d+) 个重叠片段已合并为一段$').firstMatch(source);
  if (mergedOverlap != null) {
    return '${mergedOverlap.group(1)} overlapping clips merged into continuous segments';
  }
  final minutes = RegExp(r'^(?:第 (\d+) 段 )?(\d+)–(\d+) 分钟$').firstMatch(source);
  if (minutes != null) {
    final range = '${minutes.group(2)}–${minutes.group(3)} min';
    return minutes.group(1) == null ? range : 'Part ${minutes.group(1)} $range';
  }
  final missingFile = RegExp(r'^找不到文件或文件夹：(.+)$').firstMatch(source);
  if (missingFile != null)
    return 'File or folder not found: ${missingFile.group(1)}';
  final accessDenied = RegExp(r'^没有权限访问：(.+)$').firstMatch(source);
  if (accessDenied != null) return 'Access denied: ${accessDenied.group(1)}';
  final newVersion = RegExp(r'^(发现新版本|新版本) v(.+)$').firstMatch(source);
  if (newVersion != null) {
    return '${newVersion.group(1) == '发现新版本' ? 'New version available' : 'New version'}: v${newVersion.group(2)}';
  }
  final latest = RegExp(r'^已经是最新版本（v(.+)）$').firstMatch(source);
  if (latest != null)
    return 'You are on the latest version (v${latest.group(1)})';
  final downloaded = RegExp(r'^已下载 (\d+) / (\d+) MB$').firstMatch(source);
  if (downloaded != null) {
    return 'Downloaded ${downloaded.group(1)} / ${downloaded.group(2)} MB';
  }
  final httpFailure = RegExp(
    r'^(获取更新信息失败|下载失败)（HTTP (\d+)）$',
  ).firstMatch(source);
  if (httpFailure != null) {
    return '${httpFailure.group(1) == '下载失败' ? 'Download failed' : 'Could not get update information'} (HTTP ${httpFailure.group(2)})';
  }
  final updateServiceFailure = RegExp(
    r'^连不上更新服务（状态码 (\d+)），请稍后再试$',
  ).firstMatch(source);
  if (updateServiceFailure != null) {
    return 'Could not connect to the update service (status ${updateServiceFailure.group(1)}). Please try again later.';
  }
  final downloadStatusFailure = RegExp(
    r'^下载失败（状态码 (\d+)），请稍后再试$',
  ).firstMatch(source);
  if (downloadStatusFailure != null) {
    return 'Download failed (status ${downloadStatusFailure.group(1)}). Please try again later.';
  }
  final portraitStep = RegExp(r'^第 (\d+) / (\d+) 段$').firstMatch(source);
  if (portraitStep != null) {
    return 'Clip ${portraitStep.group(1)} of ${portraitStep.group(2)}';
  }
  final segment = RegExp(r'^第 (\d+) 段$').firstMatch(source);
  if (segment != null) return 'Part ${segment.group(1)}';
  final partCount = RegExp(r'^共 (\d+) 段$').firstMatch(source);
  if (partCount != null) return '${partCount.group(1)} parts';
  final segmentDone = RegExp(r'^第 (\d+) 段分析完成$').firstMatch(source);
  if (segmentDone != null) return 'Part ${segmentDone.group(1)} analysed';
  final segmentStart = RegExp(r'^正在启动第 (\d+) 段分析…$').firstMatch(source);
  if (segmentStart != null) return 'Starting part ${segmentStart.group(1)}…';
  final adding = RegExp(r'^正在添加第 (\d+)/(\d+) 段视频…$').firstMatch(source);
  if (adding != null) {
    return 'Adding part ${adding.group(1)} of ${adding.group(2)}…';
  }
  final added = RegExp(r'^已添加 (\d+) 段视频$').firstMatch(source);
  if (added != null) return 'Added ${added.group(1)} videos';
  final allCandidates = RegExp(r'^全部 (\d+) 个(?:候选)?片段$').firstMatch(source);
  if (allCandidates != null) {
    return 'All ${allCandidates.group(1)} ${source.contains('候选') ? 'candidate clips' : 'clips'}';
  }
  final reviewProgress = RegExp(r'^已审核 (\d+) / (\d+)$').firstMatch(source);
  if (reviewProgress != null) {
    return 'Reviewed ${reviewProgress.group(1)} / ${reviewProgress.group(2)}';
  }
  final shownCandidates = RegExp(r'^显示 (\d+) / (\d+)$').firstMatch(source);
  if (shownCandidates != null) {
    return 'Showing ${shownCandidates.group(1)} / ${shownCandidates.group(2)}';
  }
  final filteredCandidates = RegExp(
    r'^当前筛选的 (\d+) 个(?:候选)?片段$',
  ).firstMatch(source);
  if (filteredCandidates != null) {
    return '${filteredCandidates.group(1)} filtered ${source.contains('候选') ? 'candidate clips' : 'clips'}';
  }
  final overwriteFiltered = RegExp(
    r'^将覆盖筛选出的 (\d+) 个片段，其中 (\d+) 个曾手动调整。$',
  ).firstMatch(source);
  if (overwriteFiltered != null) {
    return 'Overwrite ${overwriteFiltered.group(1)} filtered clips; ${overwriteFiltered.group(2)} were manually adjusted.';
  }
  final candidateCount = RegExp(r'^候选 (\d+)$').firstMatch(source);
  if (candidateCount != null) return 'Candidates ${candidateCount.group(1)}';
  final applyToClips = RegExp(r'^应用到 (\d+) 个片段$').firstMatch(source);
  if (applyToClips != null) return 'Apply to ${applyToClips.group(1)} clips';
  final batchRangeSummary = RegExp(
    r'^将更新 (\d+) 个片段，保留 (\d+) 个手动调整片段。$',
  ).firstMatch(source);
  if (batchRangeSummary != null) {
    return 'Update ${batchRangeSummary.group(1)} clips; keep ${batchRangeSummary.group(2)} manually adjusted clips.';
  }
  final skippedBatchRange = RegExp(
    r'^已更新片段时长，(\d+) 个片段靠近视频结尾未调整$',
  ).firstMatch(source);
  if (skippedBatchRange != null) {
    return 'Clip duration updated; ${skippedBatchRange.group(1)} clips near the end of the video were left unchanged';
  }
  final overwriteBatchRangeSummary = RegExp(
    r'^将覆盖全部 (\d+) 个片段，其中 (\d+) 个曾手动调整。$',
  ).firstMatch(source);
  if (overwriteBatchRangeSummary != null) {
    return 'Overwrite all ${overwriteBatchRangeSummary.group(1)} clips; ${overwriteBatchRangeSummary.group(2)} were manually adjusted.';
  }
  final itemCount = RegExp(r'^(\d+) 个$').firstMatch(source);
  if (itemCount != null) return '${itemCount.group(1)} items';
  final reviewCount = RegExp(r'^审核 (\d+)/(\d+)$').firstMatch(source);
  if (reviewCount != null)
    return 'Review ${reviewCount.group(1)}/${reviewCount.group(2)}';
  final includedCount = RegExp(r'^(?:已选|保留) (\d+) / (\d+)$').firstMatch(source);
  if (includedCount != null) {
    return 'Included ${includedCount.group(1)} / ${includedCount.group(2)}';
  }
  final exportCount = RegExp(r'^导出 (\d+) 个片段$').firstMatch(source);
  if (exportCount != null) return 'Export ${exportCount.group(1)} clips';
  final exported = RegExp(r'^已导出 (\d+) 个片段$').firstMatch(source);
  if (exported != null) return 'Exported ${exported.group(1)} clips';
  final deleteCurrent = RegExp(r'^“(.+)”及其审核记录会从本机移除。$').firstMatch(source);
  if (deleteCurrent != null) {
    return '“${deleteCurrent.group(1)}” and its review records will be removed from this device.';
  }
  final deletePlayer = RegExp(
    r'^删除“(.+)”后，用到这个标签的候选只去掉这个标签，其他标签不变。$',
  ).firstMatch(source);
  if (deletePlayer != null) {
    return 'Deleting “${deletePlayer.group(1)}” only removes that tag; clips keep their other tags.';
  }
  final deleteTagNew = RegExp(
    r'^删除「(.+)」只会从片段上移除该标签，其他标签不变。$',
  ).firstMatch(source);
  if (deleteTagNew != null) {
    return 'Deleting “${deleteTagNew.group(1)}” only removes that tag from clips; other tags stay.';
  }
  final exportPlayer = RegExp(r'^导出 (.+) 的片段$').firstMatch(source);
  if (exportPlayer != null) return 'Export ${exportPlayer.group(1)} clips';
  final mergePlayer = RegExp(r'^合并导出 (.+) 的片段$').firstMatch(source);
  if (mergePlayer != null) return 'Merge ${mergePlayer.group(1)} clips';
  final currentPlayer = RegExp(r'^球员：(.+)$').firstMatch(source);
  if (currentPlayer != null) return 'Player: ${currentPlayer.group(1)}';
  final currentTags = RegExp(r'^标签：(.+)$').firstMatch(source);
  if (currentTags != null) return 'Tags: ${currentTags.group(1)}';
  final pointCount = RegExp(r'^轨迹点 (\d+) 个$').firstMatch(source);
  if (pointCount != null) return 'Trajectory points: ${pointCount.group(1)}';
  final seconds = RegExp(r'^(\d+(?:\.\d+)?) 秒$').firstMatch(source);
  if (seconds != null) return '${seconds.group(1)} sec';
  final savingPhoto = RegExp(r'^正在保存到相册 (\d+)/(\d+)$').firstMatch(source);
  if (savingPhoto != null) {
    return 'Saving to photos ${savingPhoto.group(1)}/${savingPhoto.group(2)}';
  }
  final savedPhotos = RegExp(r'^已保存 (\d+) 个片段到相册$').firstMatch(source);
  if (savedPhotos != null)
    return 'Saved ${savedPhotos.group(1)} clips to photos';
  final decodeIncomplete = RegExp(r'^视频解码不完整 (\d+)/(\d+)$').firstMatch(source);
  if (decodeIncomplete != null) {
    return 'Video decoding incomplete ${decodeIncomplete.group(1)}/${decodeIncomplete.group(2)}';
  }
  final processing = RegExp(r'^处理 (.+)$').firstMatch(source);
  if (processing != null) return 'Processing ${processing.group(1)}';
  final exportingRange = RegExp(r'^正在导出 (\d+)-(\d+)/(\d+)$').firstMatch(source);
  if (exportingRange != null) {
    return 'Exporting ${exportingRange.group(1)}-${exportingRange.group(2)}/${exportingRange.group(3)}';
  }
  final exportedRange = RegExp(r'^已导出 (\d+)/(\d+)$').firstMatch(source);
  if (exportedRange != null) {
    return 'Exported ${exportedRange.group(1)}/${exportedRange.group(2)}';
  }
  final heavyImport = RegExp(
    r'^(.+)。若只是想减少等待，建议先压缩为 1080p MP4 再导入；分析期间不要关闭应用。$',
  ).firstMatch(source);
  if (heavyImport != null) {
    return '${_localizeVideoLabel(heavyImport.group(1)!)}. To reduce waiting, compress it to a 1080p MP4 before importing; keep the app open during analysis.';
  }
  final heavyImportNew = RegExp(
    r'^(.+)。想更快可先转成 1080p MP4 再导入；分析期间不要关闭应用。$',
  ).firstMatch(source);
  if (heavyImportNew != null) {
    return '${_localizeVideoLabel(heavyImportNew.group(1)!)}. Convert it to a 1080p MP4 first for faster processing; keep the app open during analysis.';
  }
  final elevatedImport = RegExp(
    r'^(.+)。建议保持电源和磁盘空间充足，想加快速度可先压缩后导入。$',
  ).firstMatch(source);
  if (elevatedImport != null) {
    return '${_localizeVideoLabel(elevatedImport.group(1)!)}. Keep the device powered and ensure enough disk space; compress the video first to speed things up.';
  }
  final elevatedImportNew = RegExp(
    r'^(.+)。建议保持电源和磁盘空间充足，想更快可先转成 1080p 再导入。$',
  ).firstMatch(source);
  if (elevatedImportNew != null) {
    return '${_localizeVideoLabel(elevatedImportNew.group(1)!)}. Keep your device plugged in with enough free space, or convert to 1080p first for faster processing.';
  }
  if (source == '分析会在本地进行，耗时主要取决于视频时长、分辨率和文件码率。') {
    return 'Analysis runs locally. Time depends mainly on video length, resolution, and bitrate.';
  }
  if (source == '全程本机分析，耗时取决于视频时长和清晰度。') {
    return 'All analysis runs locally. Time depends on video length and resolution.';
  }
  final exportSummary = RegExp(
    r'^(合并导出|分别导出|按标签导出|按投篮人导出) · (\d+) 个片段$',
  ).firstMatch(source);
  if (exportSummary != null) {
    final mode = switch (exportSummary.group(1)) {
      '合并导出' => 'Merged export',
      '按投篮人导出' => 'Export by shooter',
      '按标签导出' => 'Per-tag export',
      _ => 'Separate exports',
    };
    final count = exportSummary.group(2)!;
    return '$mode · $count ${count == '1' ? 'clip' : 'clips'}';
  }
  final exportProcessing = RegExp(r'^(?:(.+) · )?处理 (.+)$').firstMatch(source);
  if (exportProcessing != null) {
    final prefix = exportProcessing.group(1);
    final detail = 'Processing ${_englishDuration(exportProcessing.group(2)!)}';
    return prefix == null ? detail : '$prefix · $detail';
  }
  final applyConfig = RegExp(
    r'^当前已有 (\d+) 个候选片段。应用后会按新配置重新生成候选，原始视频不会被删除。$',
  ).firstMatch(source);
  if (applyConfig != null) {
    return 'There are ${applyConfig.group(1)} existing candidate clips. Applying the new setup will regenerate them; the source video will not be deleted.';
  }
  final applyConfigNew = RegExp(
    r'^当前已有 (\d+) 个片段。重新分析后会替换现有结果，原视频不变。$',
  ).firstMatch(source);
  if (applyConfigNew != null) {
    return 'There are ${applyConfigNew.group(1)} existing clips. Re-analyzing will replace them; the original video stays untouched.';
  }
  final clipRange = RegExp(r'^片段 (.+) - (.+) · 时长 (.+)$').firstMatch(source);
  if (clipRange != null) {
    return 'Clip ${clipRange.group(1)} - ${clipRange.group(2)} · Duration ${_englishDuration(clipRange.group(3)!)}';
  }
  final candidateAria = RegExp(
    r'^候选 (\d+)，(.+)，(已排除|自动排除|已保留)$',
  ).firstMatch(source);
  if (candidateAria != null) {
    final status = switch (candidateAria.group(3)) {
      '已排除' => 'excluded',
      '自动排除' => 'auto-excluded',
      _ => 'included',
    };
    return 'Candidate ${candidateAria.group(1)}, ${candidateAria.group(2)}, $status';
  }
  final clipAria = RegExp(
    r'^片段 (\d+)，(.+)，(系统判未进|已判未进|已判进球)$',
  ).firstMatch(source);
  if (clipAria != null) {
    final status = switch (clipAria.group(3)) {
      '系统判未进' => 'missed by system',
      '已判未进' => 'marked missed',
      _ => 'marked goal',
    };
    return 'Clip ${clipAria.group(1)}, ${clipAria.group(2)}, $status';
  }
  final candidateAt = RegExp(r'^候选 (.+)$').firstMatch(source);
  if (candidateAt != null) return 'Candidate ${candidateAt.group(1)}';
  final clipAt = RegExp(r'^片段 (\d+:\d+(?::\d+)?)$').firstMatch(source);
  if (clipAt != null) return 'Clip ${clipAt.group(1)}';
  final duration = RegExp(r'^时长 (.+)$').firstMatch(source);
  if (duration != null)
    return 'Duration ${_englishDuration(duration.group(1)!)}';
  final selectedCount = RegExp(r'^已选 (\d+) / (\d+)$').firstMatch(source);
  if (selectedCount != null) {
    return 'Included ${selectedCount.group(1)} / ${selectedCount.group(2)}';
  }
  final timeWithUnit = RegExp(r'^(\d+) 秒$').firstMatch(source);
  if (timeWithUnit != null) return '${timeWithUnit.group(1)} sec';
  final estimatedMinutes = RegExp(r'^约 (.+) 分钟$').firstMatch(source);
  if (estimatedMinutes != null) {
    return 'About ${estimatedMinutes.group(1)} min';
  }
  final minutesWithUnit = RegExp(r'^(\d+) 分 (\d+) 秒$').firstMatch(source);
  if (minutesWithUnit != null)
    return '${minutesWithUnit.group(1)} min ${minutesWithUnit.group(2)} sec';
  final analysisDetail = RegExp(r'^分析详情：(.+)$').firstMatch(source);
  if (analysisDetail != null) {
    var detail = analysisDetail.group(1)!;
    const stageLabels = <String, String>{
      '环境检查': 'Environment check',
      '预处理': 'Prep',
      '快速扫描': 'Quick scan',
      '筛选片段': 'Clip filtering',
      '精细分析': 'Detailed analysis',
      '篮筐确认': 'Rim check',
      '生成封面': 'Covers',
      '保存结果': 'Save results',
      '加速': 'Accel',
      '代理': 'Proxy',
      '粗扫': 'Coarse scan',
      '候选': 'Candidates',
      '精筛': 'Refinement',
      '篮筐复核': 'Rim check',
      '封面': 'Covers',
      '落库': 'Save results',
    };
    for (final entry in stageLabels.entries) {
      detail = detail.replaceAll(entry.key, entry.value);
    }
    detail = detail.replaceAllMapped(
      RegExp(r'缓存命中 (\d+)'),
      (match) => 'Cache hits ${match.group(1)}',
    );
    detail = _englishDuration(detail);
    return 'Analysis details: $detail';
  }
  final cacheHit = RegExp(r'^缓存命中 (\d+)$').firstMatch(source);
  if (cacheHit != null) return 'Cache hits ${cacheHit.group(1)}';
  final processingDuration = RegExp(r'^处理 (.+)$').firstMatch(source);
  if (processingDuration != null) {
    return 'Processing ${_englishDuration(processingDuration.group(1)!)}';
  }
  final completed = RegExp(
    r'^(快速分析 · 可能漏检|标准分析) · (\d+) 个(?:候选|片段)(?: · 用时 (.+))?$',
  ).firstMatch(source);
  if (completed != null) {
    final mode = completed.group(1) == '标准分析'
        ? 'Standard analysis'
        : 'Fast analysis · may miss clips';
    final unit = source.contains('个候选') ? 'candidates' : 'clips';
    final elapsed = completed.group(3);
    return '$mode · ${completed.group(2)} $unit${elapsed == null ? '' : ' · Elapsed ${_englishDuration(elapsed)}'}';
  }
  final rangeHint = RegExp(r'^仅扫描 (.+) - (.+)。$').firstMatch(source);
  if (rangeHint != null) {
    return 'Scan only ${rangeHint.group(1)} - ${rangeHint.group(2)}.';
  }
  final startEnd = RegExp(r'^(起点|终点) (.+)$').firstMatch(source);
  if (startEnd != null) {
    return '${startEnd.group(1) == '起点' ? 'Start' : 'End'} ${startEnd.group(2)}';
  }
  final currentPosition = RegExp(r'^当前位置 (.+)$').firstMatch(source);
  if (currentPosition != null)
    return 'Current position ${currentPosition.group(1)}';
  final currentRegion = RegExp(r'^当前区域 (.+)$').firstMatch(source);
  if (currentRegion != null) return 'Current region ${currentRegion.group(1)}';
  final currentTime = RegExp(r'^当前 (.+)$').firstMatch(source);
  if (currentTime != null) return 'Current ${currentTime.group(1)}';
  final compactEvidence = RegExp(
    r'^置信度 (.+)  ·  轨迹 (.+)  ·  穿框 (.+)  ·  篮网 (.+)$',
  ).firstMatch(source);
  if (compactEvidence != null) {
    return 'Confidence ${compactEvidence.group(1)}  ·  Trajectory ${compactEvidence.group(2)}  ·  Crossing ${compactEvidence.group(3)}  ·  Net ${compactEvidence.group(4)}';
  }
  final compactEvidenceNew = RegExp(
    r'^把握度 (.+)  ·  进筐 (.+)  ·  篮网 (.+)$',
  ).firstMatch(source);
  if (compactEvidenceNew != null) {
    return 'Confidence ${compactEvidenceNew.group(1)}  ·  Rim ${compactEvidenceNew.group(2)}  ·  Net ${compactEvidenceNew.group(3)}';
  }
  final stageTiming = RegExp(r'^(代理|粗扫|候选|精筛|封面|落库) (.+)$').firstMatch(source);
  if (stageTiming != null) {
    const labels = <String, String>{
      '代理': 'Proxy',
      '粗扫': 'Coarse scan',
      '候选': 'Candidates',
      '精筛': 'Refinement',
      '封面': 'Covers',
      '落库': 'Save results',
    };
    return '${labels[stageTiming.group(1)]} ${_englishDuration(stageTiming.group(2)!)}';
  }
  final stepStatus = RegExp(r'^(.+)，(已完成|未完成)$').firstMatch(source);
  if (stepStatus != null) {
    return '${stepStatus.group(1)}, ${stepStatus.group(2) == '已完成' ? 'complete' : 'incomplete'}';
  }
  final autoFrame = RegExp(r'^系统已自动选择 (.+) 作为标记画面$').firstMatch(source);
  if (autoFrame != null)
    return 'Automatically selected ${autoFrame.group(1)} as the marked frame';
  final autoFrameNew = RegExp(r'^已自动挑好 (.+) 的画面用来框篮筐$').firstMatch(source);
  if (autoFrameNew != null)
    return 'Automatically picked the frame at ${autoFrameNew.group(1)} for marking the hoop';
  final videoWithoutAudio = RegExp(r'^(.+ / )无音频$').firstMatch(source);
  if (videoWithoutAudio != null) {
    return '${videoWithoutAudio.group(1)}No audio';
  }
  return null;
}

String _localizeVideoLabel(String value) => value
    .replaceAll('分辨率未知', 'unknown resolution')
    .replaceAll('文件大小未知', 'unknown file size');

String _englishDuration(String value) => value
    .replaceAll('小时', ' hr ')
    .replaceAll('分', ' min ')
    .replaceAll('秒', ' sec')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

const _englishText = <String, String>{
  '这个视频本来就是竖屏，不需要跟球':
      'This video is already portrait. Follow-ball cropping is unnecessary.',
  '规划取景': 'Plan framing',
  '第三方许可': 'Third-party notices',
  '怎么拍更容易认准？': 'How to film for easier detection',
  '怎么看/调橙框与白框': 'Orange and white boxes',
  '半场怎么架手机': 'Half-court setup',
  '全场 2 台手机怎么拍': 'Full court with 2 phones',
  '用啥球、光线与清晰度': 'Ball, light & video quality',
  '从开拍到导出 4 步走': 'From filming to export: 4 steps',
  '一般用系统自动框好的默认框就行，位置大差不差不用自己重画；只有明显框歪或差太多时再拉一下。':
      'The auto detected default boxes are usually good enough. Leave them alone unless they are clearly off or much too large or small.',
  '一般用系统自动框好的默认框就行，位置大差不差不用自己重画；只有明显框歪或差太多时再拉一下。橙色区域跟住球从飞来、进筐到落下，白色区域只看篮网摆动。':
      'The auto detected default boxes are usually good enough. Leave them alone unless they are clearly off or much too large or small. The orange area follows the ball as it approaches, enters, and drops; the white area only watches the net motion.',
  '第一步：橙色框，跟住球从飞来、进筐到落下。':
      'Step 1: The orange box follows the ball as it approaches, enters, and drops.',
  '这样框刚好': 'This is the right size',
  '框要比整块篮板宽一圈；上面高过篮板，下面低过网底，别框进地板和旁边的人。':
      'Make it about one backboard wider; leave room above the backboard and below the net, but keep out the floor and nearby people.',
  '拉太大了': 'Too large',
  '别把半场、地板和两旁的人都框进去，旁边的动作会被误当成投篮。':
      'Do not include the whole half court, floor, or people; nearby motion may look like a shot.',
  '缩太小了': 'Too small',
  '别只框着篮圈；球飞进来或落出网时容易跑出框，可能漏掉进球。':
      'Do not hug the rim; the ball may leave the box on the way in or out and the goal can be missed.',
  '第二步：白色虚线框，只包住篮圈下面会晃的网。':
      'Step 2: The white dashed box covers only the net below the rim.',
  '上沿对着篮圈，下沿比网底多留一点点，就能看清球有没有把网顶动。':
      'Line up the top with the rim and leave a little room below the net so net motion is visible.',
  '框太大了': 'Too large',
  '别把整块篮板和篮下的人也框进去，影子和反光会被当成网在动。':
      'Keep out the backboard and people below it; shadows and reflections can look like net motion.',
  '框太小了': 'Too small',
  '别只框住网口，下面的网兜也要放进去，球擦网时才能看见。':
      'Include the net pocket below the rim so a swish is visible.',
  '最省心：架在边线外或 45° 侧前方，斜着对准篮筐':
      'Easiest setup: outside the sideline or 45° to the side, angled at the hoop',
  '手机架稳，镜头大约斜 30°～45°，高度尽量过肩；弧顶正中或两侧 45° 侧前方也一样好用，架稳过肩对准篮筐，避开篮板正后方和遮挡即可。这样能看见篮圈和网，也更容易看清是谁在投。':
      'Keep the phone steady, angled about 30°–45° and above shoulder height. Straight on from the top of the arc or 45° to either side works just as well — keep it steady above shoulder height, aim at the hoop, and avoid standing directly behind the backboard or anything blocking the view. You will see the rim and net, and players are easier to tell apart.',
  '45° 侧前方：斜着拍，篮圈和出手都看得见':
      '45° from the side: rim and release both in view',
  '三脚架放在边线外，相对底线往篮筐斜约 45°，不是正对篮板、更不是篮板正后面。这个角度篮圈和投篮人的出手都能看见，比站在底线正中更容易认出是谁在投。':
      'Put the tripod outside the sideline, about 45° from the baseline toward the hoop — not square to the backboard, and never directly behind it. This angle shows both the rim and the shooter, so telling who shot is easier than from straight on.',
  '这几种摆法容易拍不清': 'These setups often fail',
  '别站在篮板正后面，别对着太阳或刺眼的大灯，也别拿手机边走边拍；篮圈被挡、画面太暗或一直晃，都会影响识别。':
      'Do not stand directly behind the backboard, point into the sun or a harsh light, or walk while filming. A blocked rim, dark image, or shaky camera hurts detection.',
  '三脚架别放太远': 'Do not put the tripod too far away',
  '用普通 1× 镜头，把半场三分线到篮筐拍进去就够了。':
      'Use the normal 1× lens and include the three-point line through the hoop.',
  '避开隔壁场的篮筐': 'Keep the next court out',
  '镜头稍微往自己这边转，少拍进隔壁的篮筐和飞来的球。':
      'Turn the camera slightly toward your court so the other hoop and stray balls stay out.',
  'Turn the camera slightly toward your court so the other hoop and stray balls stay out.':
      'Turn the camera slightly toward your court so the other hoop and stray balls stay out.',
  '打全场：两台手机各看一头，都架稳': 'Full court: one steady phone per hoop',
  '一台在左边线外斜着拍左篮筐，另一台在右边线外拍右篮筐。全程固定、不转镜头、不变焦；别让人拿着手机追着球跑，也别一台手机远拍全场。':
      'Place one phone outside each sideline, angled at its hoop. Keep both fixed: no panning or zooming. Do not have someone chase the ball, and do not film the whole court from far away with one phone.',
  '不用同一秒开录': 'They do not have to start at the same second',
  '两边录完一起选进同一个项目；左右篮筐位置不同，记得分别看一下各自的默认框。':
      'Import both videos into one project; the hoops are in different places, so check each default box separately.',
  '两边录完需在电脑端合入同一项目；左右篮筐位置不同，电脑端记得分别看一下各自的默认框。':
      'After recording, combine both videos into one project on desktop; the hoops are in different places, so check each default box separately on desktop.',
  'Import both videos into one project; the hoops are in different places, so check each default box separately.':
      'Import both videos into one project; the hoops are in different places, so check each default box separately.',
  '亮橙色篮球、光线够亮，软件更容易认':
      'A bright orange ball and good light are easier to detect',
  '黑球、暗色花纹球，或迎着太阳拍时，球容易和背景混在一起。尽量选颜色鲜亮的球，手机顺着光拍。':
      'A black or dark patterned ball, or filming into the sun, blends into the background. Use a bright ball and film with the light behind the phone.',
  '视频怎么设置？': 'How should I set the video?',
  '横屏选 1080p、30fps 及以上；手机支持的话可以用 60fps，画面更清楚。':
      'Use landscape 1080p at 30fps or higher. If available, 60fps makes motion clearer.',
  '不用特意开 4K': 'You do not need 4K',
  '4K 文件更大、分析也更慢；一般 1080p 就够用。':
      '4K files are larger and slower to analyse; 1080p is usually enough.',
  '架稳手机再开录': 'Mount the phone, then start recording',
  '半场用 1 台，全场用 2 台。横屏、1080p 30fps 及以上，开录后别再碰手机。':
      'Use 1 phone for half court and 2 for full court. Film landscape at 1080p 30fps or higher, then leave the phones alone.',
  '中途自动分段没关系': 'Automatic file splits are fine',
  '只要三脚架没挪，分出来的后续视频也能接着用，不用每段重画框。':
      'As long as the tripod did not move, later files can reuse the same boxes.',
  '选好视频，看看自动框': 'Choose the videos and check the defaults',
  '一般沿用系统的默认框就行；只在明显歪了或大小差很多时才拉一下，然后开始分析。':
      'The default boxes are usually fine. Adjust only when they are clearly off or very different in size, then start analysis.',
  '传到电脑或本机标记': 'Review on phone or move to desktop',
  '手机端可直接标记进球并导出集锦；需要自动框选与本地分析时，可将视频传到电脑端处理。':
      'Mark goals and export highlights on your phone; for automatic hoop detection and local analysis, transfer the video to the desktop app.',
  '挑好片段，导出集锦': 'Review the clips and export highlights',
  '分析结束后检查进球片段，再按需要导出整场或自己的集锦。':
      'After analysis, check the goal clips and export the full game or your own highlights.',
  '橙色区域跟住球从飞来、进筐到落下，白色区域只看篮网摆动。':
      'The orange area follows the ball as it approaches, enters, and drops; the white area only watches the net motion.',
  "已有重型任务正在运行": "Another analysis or export task is running.",
  "请先恢复或取消未完成的任务": "Resume or cancel the unfinished task first.",
  "没有可识别的候选片段": "There are no eligible clips to identify.",
  "无法启动识别任务": "Could not start shooter identification.",
  "所有原视频均不可读取或已变化": "All original videos are unavailable or have changed.",
  "所有原视频均已变化": "All original videos have changed.",
  "上次识别已中断，可以重新识别": "The last identification was interrupted. Run it again.",
  "无法解码候选片段，请重新关联可读取的原视频。":
      "These clips could not be decoded. Relink a readable original video.",
  "投手模型未安装或无法读取。请重新安装含投手模型的桌面运行时；源码安装可运行 scripts/prepare_shooter_models.py --output models/shooter。":
      "The shooter models are missing or unreadable. Reinstall the desktop runtime with the models. For a source installation, run scripts/prepare_shooter_models.py --output models/shooter.",
  "该片段没有可留存的出手图": "This clip has no shot image to keep.",
  "出手图已失效": "The shot image is no longer available.",
  "出手图为空": "The shot image is empty.",
  "名单中已有同名球友": "This roster already has a player with that name.",
  "候选已发生变化，请刷新": "The clips have changed. Reload the project data.",
  "球友名称已被修改": "The player name has changed.",
  "投篮人不存在": "This shooter no longer exists.",
  "请先关联到本场名单中的球友": "Link the shooter to a member of this roster first.",
  "没有可撤销的纠错": "There is no correction to undo.",
  '必进': 'Goals',
  '进球': 'Goals',
  '已确认 → 进球': 'Confirmed → Goals',
  '疑似': 'Uncertain',

  // ---- 分档（tiers）界面 ----
  '本页已审完': 'All clips on this page have been reviewed',
  '更多筛选': 'More filters',
  '依据详情': 'Details',
  '可能没进 · 没看到球穿过篮筐': 'Maybe missed · ball not seen going through the rim',
  '人工确认：进': 'Confirmed by you: goal',
  '人工确认：未进': 'Confirmed by you: missed',
  '人工确认：排除': 'Confirmed by you: excluded',
  '篮筐复核：进': 'Rim check: made',
  '，球从网底落下': ', the ball dropped from the bottom of the net',
  '篮筐复核：进 · 篮网明显': 'Rim check: made · clear net motion',
  '篮筐复核：进 · 待确认分档': 'Rim check: made · tier unconfirmed',
  '篮筐复核：没进': 'Rim check: missed',
  '篮筐复核：未通过': 'Rim check: failed',
  '疑似：网动偏弱': 'Uncertain: weak net motion',
  '疑似：校准样本不足': 'Uncertain: not enough calibration samples',
  '疑似：缺少篮网证据': 'Uncertain: missing net evidence',
  '疑似：快速分析待确认': 'Uncertain: fast analysis needs a check',
  '疑似：缺少精筛证据': 'Uncertain: missing refined evidence',
  '疑似：证据冲突': 'Uncertain: conflicting evidence',
  '疑似：存在反证': 'Uncertain: contrary evidence',
  '疑似：未确认穿筐': 'Uncertain: crossing unconfirmed',
  '疑似：规则版本待确认': 'Uncertain: rule version needs a check',
  '疑似：证据不足，待确认': 'Uncertain: insufficient evidence, needs a check',
  '篮网明显摆动': 'clear net motion',
  '已确认穿筐': 'crossing confirmed',
  '篮筐复核未通过': 'Rim check failed',
  '篮筐复核待确认': 'Rim check needs confirmation',
  '没有看到球穿过篮筐': 'no ball was seen crossing the rim',
  '球未从篮筐上方进入': 'the ball did not enter from above the rim',
  '球偏离篮筐口': 'the ball missed the rim opening',
  '球从篮网侧面出来': 'the ball left from the side of the net',
  '球在篮筐附近弹起': 'the ball bounced up near the rim',
  '没看清球从网底落下': 'the ball was not clearly seen leaving the bottom of the net',
  '球从篮筐前方经过': 'the ball passed in front of the rim',
  '球落下时篮网没有动': 'the net did not move when the ball came down',
  '篮筐太小，请人工确认': 'the rim is too small, please review manually',
  '可能没进 N · 没看到球穿过篮筐': 'Maybe missed N · ball not seen going through the rim',
  '显示当前档位里的全部片段。': 'Show every clip in the current tier.',
  '只看已经加了标签的片段。': 'Only clips that already have a tag.',
  '只看还没加标签的片段，方便补标签。': 'Only clips without a tag, to make tagging easier.',
  '显示所有篮筐复核结果。': 'Show every rim check result.',
  '放大篮筐逐帧看过，球从网里穿过落下。':
      'Zoomed in frame by frame; the ball dropped through the net.',
  '篮筐附近没看清（被挡住、球太小），没法判断。':
      'The rim area was unclear (blocked or the ball too small), so no verdict.',
  '看到球没进，或者球根本没从篮筐上方落下。':
      'The ball was seen missing, or never came down over the rim.',
  '本次分析找到的所有片段，不分档。': 'Every clip found in this analysis, regardless of tier.',
  '系统有把握的进球：篮筐复核看到球进了，篮网也有明显摆动；你点过 ✓ 的也在这里。导出默认就用这一档。':
      'Goals the app is confident about: the rim check saw the ball go in with clear net motion, plus the ones you confirmed with ✓. Exports use this tier by default.',
  '系统拿不准的，需要你看一眼：可能被人挡住、离得远看不清，或者证据互相矛盾。点 ✓ 进「进球」，点 ✕ 进「排除」。':
      'The app is unsure and wants your eyes: the view may be blocked, too far away, or the evidence conflicts. ✓ moves a clip to Goals; ✕ moves it to Excluded.',
  '系统亲眼看到没进的（弹出来、偏到筐外、从侧边飞出），加上你点过 ✕ 的。默认不导出，可以随时恢复。':
      'Clips the app clearly saw missing (bounced out, off target, or flew past sideways), plus the ones you rejected with ✕. Not exported by default; restore anytime.',
  '按标签、篮筐复核结果再细分。': 'Narrow further by tag or rim check result.',
  '整个片段里没看到球穿过篮筐，大多数没进；为了不漏掉真进球没有直接排除，收在最底下，想看再点开。':
      'The ball was not seen going through the rim in this clip; most of these are misses. To avoid dropping real goals, they are not auto-excluded; they sit at the bottom. Open them if you want to check.',
  '整个片段里没看到球穿过篮筐，大多数没进；为了不漏掉真进球先收在最底下，想看再点开。':
      'The ball was not seen going through the rim in this clip; most of these are misses. To avoid dropping real goals, they sit at the bottom. Open them if you want to check.',
  '不限': 'Any tag',
  '档位': 'Tier',
  '＋标签': '+ Tags',
  '保留 · 进': 'Keep · Scored',
  '排除 · 没进': 'Exclude · Miss',
  '跳过 Z': 'Skip Z',
  '指定投篮人，按住 {modifier} 使用第二组键位':
      'Assign the shooter. Hold {modifier} for the second set of keys.',
  '跳过 (Z)': 'Skip (Z)',
  '回到导出 →': 'Back to export →',
  '选择标签 · 可多选': 'Choose tags · Multiple allowed',
  '跳过（留在疑似）': 'Skip (keep uncertain)',
  '切换第 N 个标签；Shift+数字只留一个': 'Toggle tag N; Shift+number keeps only this tag',
  '勾选档位和标签决定导哪些；想细调，就去审核页看着视频改。':
      'Choose tiers and tags to export; fine-tune clips on the Review page.',
  '先勾档位，再按标签缩小（可不选）': 'Choose tiers, then optionally narrow by tags',
  '下一步选择保存位置。': 'Choose a save location next.',
  '判没进': 'Marked missed',
  '已确认 → 必进': 'Confirmed → Goals',
  '判没进 → 排除': 'Missed → Excluded',

  '请在弹出的窗口中选择保存位置': 'Please choose where to save in the window that opens',
  '找回保存窗口': 'Bring save window to front',
  '第三方开源许可': 'Third-party notices',
  '已调整': 'Edited',
  '重叠': 'Overlap',
  '诊断信息暂时不可用。': 'Diagnostics are temporarily unavailable.',
  '反馈与诊断': 'Feedback and diagnostics',
  '遇到问题时，把下面的信息发给我们。已隐藏你的用户名和文件路径。':
      'If you encounter a problem, send us the information below. Your username and file paths have been hidden.',
  '已复制': 'Copied',
  '在 GitHub 反馈': 'Report on GitHub',
  '反馈': 'Feedback',
  'BHE 诊断信息': 'BHE diagnostics',
  'App 版本': 'App version',
  '安卓版本': 'Android version',
  'SDK': 'SDK',
  '厂商': 'Manufacturer',
  '手机型号': 'Device model',
  'CPU 架构': 'CPU architecture',
  '总内存': 'Total memory',
  '可用内存': 'Available memory',
  '可用存储': 'Available storage',
  '屏幕尺寸': 'Screen size',
  '语言': 'Language',
  '未知': 'Unknown',
  '当前错误': 'Current error',
  '最近的运行日志': 'Recent logs',
  '没有找到运行日志': 'No logs found',
  '运行日志暂不可用': 'Logs are temporarily unavailable',
  '复制失败，请重试。': 'Could not copy. Please try again.',
  '无法打开反馈入口，请先复制诊断信息。':
      'Could not open the feedback destination. Please copy the diagnostics first.',
  '手机存储空间不足，请清理后重试。':
      'Your phone is running out of storage. Free up space and try again.',
  '没有读取这个文件的权限，请重新选择。':
      'There is no permission to read this file. Please choose it again.',
  '更新安装包找不到了，请重新下载。':
      'The update package is missing. Please download it again.',
  '文件找不到了，请重新选择。': 'The file is missing. Please choose it again.',
  '设置无效，请检查视频范围后重试。':
      'The settings are invalid. Check the video range and try again.',
  '这个视频的格式手机无法处理。': 'This phone cannot process this video format.',
  '出错了：视频分析未完成，请重试。':
      'Something went wrong: video analysis did not finish. Please try again.',
  '出错了：视频导出未完成，请重试。':
      'Something went wrong: video export did not finish. Please try again.',
  '无法打开分享面板，请重试。': "Couldn't open the share sheet. Please try again.",
  '无法保存到相册，请重试。': "Couldn't save to Photos. Please try again.",
  '没有相册保存权限，请在系统设置中允许 BHE 添加照片。':
      'BHE does not have permission to save to Photos. Allow photo access in Settings and try again.',
  '出错了：更新操作未完成，请重试。':
      'Something went wrong: the update did not finish. Please try again.',
  '出错了：操作未完成，请重试。':
      'Something went wrong: the operation did not finish. Please try again.',
  '项目信息': 'Project information',
  '原视频文件名': 'Original video filename',
  '拍摄时间': 'Recorded at',
  '分辨率 / 帧率': 'Resolution / frame rate',
  '视频格式': 'Video format',
  '文件大小': 'File size',
  '所在位置': 'File location',
  '分析时间': 'Analyzed at',
  '候选数': 'Candidates',
  '杜比视界': 'Dolby Vision',
  '杜比视界视频转码失败，无法导出画面。':
      'Dolby Vision conversion failed, so the video could not be exported.',
  '时长': 'Duration',
  '项目名称': 'Project name',
  '视频导入失败，请重新选择': 'Could not import the video. Please choose it again.',
  '重命名项目': 'Rename project',
  '项目列表': 'Projects',
  '还没有项目': 'No projects yet',
  '重试': 'Retry',
  '关闭项目': 'Close project',
  '最近修改': 'Last modified',
  '当前': 'Current',
  '片段': 'Clips',
  '已分析': 'Analyzed',
  '分析中断': 'Analysis interrupted',
  '加载项目失败': 'Could not load projects',
  '删除未完成，部分文件可能已移除，请刷新项目列表。':
      'Deletion did not finish. Some files may already be removed; refresh the project list.',
  '部分项目读取失败，查看反馈': 'Some projects could not be read; view diagnostics',
  '新建项目，或从最近项目中打开一个': 'Create a project or open one from recent projects.',
  '将删除项目及应用内视频副本、封面和导出文件；不会删除原视频或相册中的文件。':
      'This removes the project and its app-owned video copy, cover, and exports. The original video and files in your gallery are not deleted.',
  '输出方式': 'Output mode',
  '导出历史': 'Export history',
  '暂无导出记录': 'No export history',
  '查看最近 3 条': 'Show latest 3',
  '本机文件不可用': 'Local file unavailable',
  '已保存到相册，请在相册查看': 'Saved to gallery. View it in your gallery.',
  '已保存到相册': 'Saved to gallery',
  '视频已导出，历史记录保存失败。': 'Video exported, but the history could not be saved.',
  '已保存到相册，历史记录更新失败。': 'Saved to gallery, but the history could not be updated.',
  '标签': 'Label',
  '开始导出': 'Start export',
  '每个片段原样导出': 'Export each clip separately',
  '分别保存每个保留片段': 'Save each included clip separately',
  '合并成一个视频': 'Merge into one video',
  '按时间拼成一条集锦': 'Join clips in time order',
  '按标签合成，含未标记': 'Merge by label, including unlabelled clips',
  '分享全部': 'Share all',
  '保存全部到相册': 'Save all to gallery',
  '按标签合成完成': 'Merged by label',
  '部分导出已完成': 'Some exports are complete',
  '部分完成': 'Partially complete',
  '全部完成': 'All complete',

  '重命名球员': 'Rename player',
  '重命名标签': 'Rename tag',
  '确认移除标签？': 'Remove this tag?',
  '名称不能为空': 'Name cannot be empty',
  '已有同名名单，请换一个名称': 'A roster with that name already exists. Please choose another name.',
  '该名单已有同名球友，请修改姓名或选择已有球友。': 'A player with that name already exists in this roster. Please rename or pick the existing player.',
  '正在切换项目，请稍候': 'Switching projects, please wait',
  '本次审核未保存': 'This review was not saved',
  '操作已取消': 'Action canceled',
  '已有同名球员': 'A player with this name already exists',
  '重命名': 'Rename',
  '已标记的': 'The',
  '个片段会变成未标记。': 'tagged clips will become untagged.',

  '撤销上一步': 'Undo last action',
  '撤销': 'Undo',
  '已保留': 'Kept',
  '已设标签': 'Player assigned',
  '已改时长': 'Duration changed',
  '已改备注': 'Note changed',
  '已撤销': 'Undone',
  '保存失败，请重试': 'Could not save. Try again.',

  '检查分析引擎': 'Checking analysis engine',
  '收起': 'Collapse',
  '可多选': 'Multi-select',
  '本次导出会包含这些片段。': 'This export will include them.',
  '仍然导出': 'Export anyway',
  '展开': 'Expand',
  '从视频开头算起': 'From the start of the video',
  '保留 ÷ 候选，粗略估算，非真实命中率': 'Kept ÷ candidates. Rough estimate, not a real rate.',
  '引擎自检': 'Engine check',
  '分析引擎缺少模型加载依赖，请安装最新版本的应用，仍然不行请发送诊断信息。':
      'The analysis engine is missing a dependency required to load the model. Install the latest version of the app. If the problem persists, send us diagnostic information.',
  '分析引擎在这台电脑上无法启动（运行库初始化失败）。请先安装最新的 VC++ 运行库后重启电脑，仍然不行请把 CPU 型号和诊断信息发给我们。':
      'The analysis engine could not start on this computer (runtime initialization failed). Install the latest Visual C++ Redistributable and restart your computer. If the problem persists, send us your CPU model and diagnostic information.',
  '分析引擎在这台电脑上无法启动（运行库初始化失败）。请检查或重新安装应用，仍然不行请把系统版本、CPU 型号和诊断信息发给我们。':
      'The analysis engine could not start on this computer (runtime initialization failed). Check or reinstall the app. If the problem persists, send us your OS version, CPU model, and diagnostic information.',

  '已调整时长': 'Duration adjusted',
  '与上一段重叠': 'Overlaps the previous kept clip',
  '视频不可用': 'Video unavailable',
  '正在读取视频信息，大文件可能需要几秒。':
      'Reading video information. Large files may take a few seconds.',
  '正在保存视频到本机，大文件可能需要几秒。':
      'Saving the video locally. Large files may take a few seconds.',
  '正在识别篮筐区域，大文件可能需要几秒。':
      'Detecting the hoop region. Large files may take a few seconds.',

  '导出成功，部分音轨无法保留': 'Export complete. Some audio tracks could not be kept.',
  '视频文件找不到了，请重新选择原视频。':
      'The video file is missing. Choose the original video again.',
  '这个视频无法播放，请重新选择原视频。':
      'This video cannot be played. Choose the original video again.',
  '所选视频与项目记录不一致，请选择原始视频。':
      'The selected video does not match this project. Choose the original video.',
  '重新选择视频': 'Choose video again',
  '正在重新选择视频': 'Choosing the source video',
  '正在取消': 'Cancelling',

  '如果 BHE 对你有帮助': 'If BHE has been helpful',
  '如果 BHE 帮你省下了一些剪辑时间，欢迎在 GitHub 点个 Star，也可以分享给球友，让更多人知道这个项目。谢谢支持！':
      'If BHE has saved you some editing time, please consider starring it on GitHub or sharing it with your basketball friends. It helps more people discover the project. Thank you for your support!',
  '以后再说': 'Maybe later',
  '分享给球友': 'Share with friends',
  '去 GitHub 点个 Star': 'Star BHE on GitHub',
  '我在用 BHE 整理篮球比赛集锦，推荐你看看：':
      'I use BHE to put together basketball highlights. Take a look:',
  '分析完成': 'Analysis complete',
  '推理': 'Inference',
  '退出 BHE？': 'Exit BHE?',
  '分析失败': 'Analysis failed',
  '添加标签': 'Add tag',
  '例如：科比、罗斯': 'For example: Kobe, Rose',
  '上一个候选': 'Previous candidate',
  '下一个候选': 'Next candidate',
  '如果方便，建议先用剪辑工具压缩后再导入。也可以继续，原视频不会被修改。':
      'If convenient, compress the video with an editing tool before importing. You can also continue; the source video will not be modified.',
  '进球前后时间会以每个候选的进球时刻为中心计算。':
      'The before and after durations are calculated around each candidate event time.',
  '关闭时自动保留手动调整的范围': 'When off, manually adjusted ranges are kept',
  '检测区域': 'Detection regions',
  '选中': 'Include',
  '以下是自动生成候选的默认范围，审核时仍可单独调整片段。':
      'These are the default ranges for generated candidates. You can adjust clips during review.',
  '−5 秒': '−5 sec',
  '+5 秒': '+5 sec',
  '恢复默认': 'Restore defaults',
  '重新加载视频': 'Reload video',
  '补漏': 'Add missing clip',
  '重新配置分析区域和范围': 'Reconfigure analysis regions and range',
  '重新分析当前视频': 'Analyze this video again',
  '快速分析 · 可能漏检': 'Fast analysis · may miss clips',
  '快速分析未找到候选 · 可能漏检':
      'Fast analysis found no candidates · clips may have been missed',
  '候选片段没有成功恢复，请重试加载，不需要重新分析视频。':
      'Candidate clips could not be restored. Retry loading; the video does not need to be analyzed again.',
  '快速分析未计算': 'Not calculated in fast analysis',
  '快速分析不会拟合完整轨迹；切换到标准分析后才会计算。':
      'Fast analysis does not fit the full trajectory; switch to standard analysis to calculate it.',
  '标准分析未获得足够的有效轨迹点，无法可靠预测落点。':
      'Standard analysis did not find enough valid trajectory points to reliably predict the landing point.',
  '默认片段总长': 'Default clip length',
  '未设置': 'Not set',
  '已设置': 'Set',
  '自动推荐': 'Auto suggested',
  '默认扫描完整视频。播放视频后设定起点和终点，可排除热身或结束部分。':
      'The full video is scanned by default. Play the video, then set the start and end to exclude warm-ups or the ending.',
  '跳过热身或无关片段，修改会自动保存。':
      'Skip warm-ups or unrelated clips; changes are saved automatically.',
  '视频加载失败，请重新进入此步骤。':
      'The video could not be loaded. Reopen this step and try again.',
  '拖动下方两个手柄，视频会跳到正在调整的位置。':
      'Drag the two handles below to jump the video to the range being adjusted.',
  '预览加载失败，请重新生成。': 'Preview loading failed. Generate it again.',
  '起点': 'Start',
  '终点': 'End',
  '投篮区': 'Shot area',
  '篮网': 'Net',
  '还没有视频': 'No video yet',
  '切换视频来源': 'Switch video source',
  '正在查看': 'Viewing ',
  '切换到': 'Switch to ',
  '已选': 'Included',
  '全部': 'All',
  '正在恢复项目': 'Restoring project',
  '正在加载候选片段和审核记录。': 'Loading candidate clips and review records.',
  '项目数据加载失败': 'Could not load project data',
  '正在等待候选片段': 'Waiting for candidate clips',
  '分析完成后会显示候选片段。': 'Candidate clips will appear when analysis finishes.',
  '没有匹配的候选': 'No matching candidates',
  '当前筛选条件下没有片段。': 'No clips match the current filter.',
  '暂未找到候选片段': 'No candidate clips found yet',
  '还没有分析结果': 'No analysis results yet',
  '快速模式可能漏检，建议用标准模式重新分析。':
      'Fast mode may miss clips. Analyze again in standard mode.',
  '重新分析直接使用当前配置；重新配置可以修改分析范围和篮筐区域。':
      'Analyze again with the current setup, or reconfigure the analysis range and hoop region.',
  '先导入视频并完成配置，再开始分析。': 'Import a video and finish setup before analyzing.',
  '重新配置': 'Reconfigure',
  '去导入视频': 'Import a video',
  '保留片段 (C / Enter)': 'Include clip (C / Enter)',
  '排除片段 (X / ` / Backspace)': 'Exclude clip (X / ` / Backspace)',
  '设置标签': 'Set tags',
  '未标记': 'Untagged',
  '上次分析没有完成': 'The previous analysis did not finish',
  '已有候选可以继续使用，也可以重新分析': 'Existing candidates can be used or analyzed again',
  '分析进行中': 'Analysis in progress',
  '已用': 'Elapsed',
  '剩余约': 'About',
  '重试分析': 'Retry analysis',
  '上滑 / 下滑': 'Swipe up / down',
  '切换上一个 / 下一个候选片段': 'Switch to the previous / next candidate',
  '左右拖动视频': 'Drag the video left / right',
  '拖动预览位置，松手后跳转到对应时间': 'Drag the preview and release to seek to that time',
  '点击视频': 'Tap the video',
  '播放或暂停当前片段': 'Play or pause the current clip',
  '选中 / 不选': 'Include / exclude',
  '完成当前候选后自动进入下一个': 'Finish this candidate and move to the next',
  '检查视频': 'Check video',
  '准备本地模型': 'Prepare local model',
  '扫描视频': 'Scan video',
  '生成候选': 'Generate candidates',
  '精筛候选': 'Refine candidates',
  '保存结果': 'Save results',
  '分析已取消': 'Analysis cancelled',
  '正在检查视频': 'Checking video',
  '上次分析尚未确认停止，暂时不能导出。':
      'The previous analysis has not been confirmed stopped. Export is unavailable.',
  '正在分析，请等待分析结束。': 'Analysis is running. Wait for it to finish.',
  '正在导出，请等待导出结束。': 'Export is running. Wait for it to finish.',
  '上次任务尚未确认结束，请先确认停止。':
      'The previous task has not been confirmed stopped. Check its status first.',
  '正在准备本地模型': 'Preparing the local model',
  '上次分析尚未确认停止，暂时不能开始新分析。':
      'The previous analysis may still be running. A new analysis cannot start yet.',
  '请先复制诊断信息；若仍无法确认，请在系统设置中强制停止 BHE，重新打开后检查项目。':
      'Copy diagnostics first. If the status remains unknown, force stop BHE in system settings, reopen it, and check the project.',
  '正在准备本地分析': 'Preparing local analysis',
  '正在分析视频': 'Analyzing video',
  '正在生成低分辨率代理视频': 'Generating a low-resolution proxy video',
  '正在快速扫描视频': 'Scanning the video',
  '快速扫描完成，未发现候选': 'Scan complete; no candidates found',
  '正在分析候选': 'Analyzing candidates',
  '正在写入分析结果': 'Saving analysis results',
  '正在保存项目': 'Saving project',
  '正在保存视频到本机': 'Saving video on this device',
  '大文件可能需要几秒': 'Large files may take a few seconds',
  '正在准备合并导出': 'Preparing merged export',
  '正在结束上一次导出': 'Finishing the previous export',
  '上次任务尚未确认结束，暂时不能开始新的同类任务。':
      'The previous task may still be running. A new task of this kind cannot start yet.',
  '请先复制诊断信息；若仍无法确认，请在系统设置中强制停止 BHE，重新打开后检查项目和已导出文件。':
      'Copy the diagnostics first. If the status remains unknown, force stop BHE in system settings, reopen it, and check your project and exported files.',
  '再次尝试停止': 'Try stopping again',
  '检查停止状态': 'Check status',
  '诊断与复制': 'Diagnostics and copy',
  '上次任务仍在运行，请稍候或再次尝试停止。':
      'The previous task is still running. Please wait or try stopping it again.',
  '无法确认上次任务是否停止。': 'Could not confirm whether the previous task has stopped.',
  '这个输出文件正在导出，请稍后重试。':
      'This output is already being exported. Please try again later.',
  '上一次导出尚未结束，请稍后重试。':
      'The previous export has not finished. Please try again later.',
  '合并导出完成': 'Merged export complete',
  '导出已取消': 'Export cancelled',
  '已导出': 'Exported',
  '已保存': 'Saved',
  '当前平台尚未注册视频导出模块。': 'Video export is not registered on this platform.',
  '当前平台尚未注册合并导出模块。': 'Merged export is not registered on this platform.',
  '当前平台尚未注册相册保存模块。': 'Photo library saving is not registered on this platform.',
  '正在取消任务并关闭项目…': 'Cancelling active tasks and closing the project…',
  '移动端分析失败': 'Mobile analysis failed',
  '移动端本地分析引擎尚未接入，请先完成 ONNX/Rust 运行时集成。':
      'The mobile analysis engine is unavailable. Complete the ONNX/Rust runtime integration first.',
  '移动端视频剪辑引擎尚未接入。': 'The mobile video editing engine is unavailable.',
  '视频检查未通过或耗时过长，请重新选择可正常播放的原视频。':
      'Video validation failed or took too long. Choose a playable source video and try again.',
  '项目包无法打开：': 'Could not open project package: ',
  '读取本地项目失败：': 'Could not read the local project: ',
  '无法恢复原生分析任务：': 'Could not recover the native analysis task: ',
  '所选视频的分辨率或时长与项目记录不一致，请选择同一段原视频。':
      'The selected video resolution or duration does not match the project record. Choose the same source video.',
  '所选视频文件与项目记录不一致，请选择原始视频。':
      'The selected video file does not match the project record. Choose the original video.',
  '请先重新选择原视频。': 'Choose the source video again first.',
  '没有符合条件的保留片段。': 'There are no included clips matching the current filter.',
  '请先选择视频并设置投篮分析区、篮网检测区。':
      'Choose a video and set the shot and net regions first.',
  '没有找到候选片段。建议检查检测区域或分析范围后重新分析。':
      'No candidate clips were found. Check the detection regions or analysis range and try again.',
  '上次分析未完成，可以重新开始。':
      'The previous analysis did not finish. You can start it again.',
  '请先等待当前操作结束或取消正在运行的任务':
      'Wait for the current operation to finish or cancel the running task first.',
  '分析期间请保持 BHE 在前台并保持屏幕亮起。锁屏或切到后台可能导致分析变慢或暂停。':
      'Keep BHE in the foreground with the screen on during analysis. Locking the screen or switching apps may slow down or pause analysis.',
  '视频已就绪': 'Video ready',
  '视频检查未通过': 'Video validation failed',
  '读取视频信息': 'Reading video information',
  '读取文件大小': 'Reading file size',
  '正在识别篮筐区域': 'Detecting the hoop region',
  '无法读取该视频，请换一个视频重试。':
      'Could not read this video. Choose another and try again.',
  '项目已打开，请重新选择原视频后继续。':
      'The project is open. Choose the source video again to continue.',
  '项目已打开，请重新选择原视频后继续':
      'The project is open. Choose the source video again to continue.',
  '项目已打开，但当前原视频与项目记录不一致，请重新选择原视频。':
      'The source video does not match the project record. Choose the original video again.',
  '未找到仍在运行的原生分析任务，可重新分析。':
      'No running native analysis task was found. You can analyze again.',
  '本地模型准备超过 60 秒，请检查存储空间后重试。':
      'Preparing the local model took over 60 seconds. Check storage and try again.',
  '本地模型准备超时，请检查设备存储空间后重试。':
      'Preparing the local model timed out. Check device storage and try again.',
  '本地模型复制不完整，请重试。': 'The local model copy is incomplete. Try again.',
  '当前设备未注册移动端分析模块。':
      'The mobile analysis module is not registered on this device.',
  '项目数据太大，无法在手机上导入。':
      'This project contains too much data to import on your phone.',
  '无法导入项目，请重新选择 .bhe 或 .json 文件。':
      'Could not import the project. Select a .bhe or .json file and try again.',
  '项目包缺少 project.json': 'The project package is missing project.json.',
  '当前平台不支持打开文件目录': 'Opening folders is not supported on this platform.',
  '配置草稿加载失败': 'Could not load the setup draft',
  '配置草稿保存失败': 'Could not save the setup draft',
  '确认后保存检测区域并开始分析；已有候选将被当前配置替换。':
      'Confirm to save detection regions and start analysis; existing candidates will be replaced.',
  '支持 MP4、MOV、M4V、AVI、MKV。原始视频不会被修改或上传。':
      'Supports MP4, MOV, M4V, AVI, and MKV. The source video is not modified or uploaded.',
  '篮网检测区': 'Net detection area',
  '当前编辑白色篮网区域：覆盖篮圈下方到网底，尽量不要包含篮板、球员或地面。':
      'Editing the white net region: cover the area below the rim down to the bottom of the net; avoid the backboard, players, and floor.',
  '当前编辑橙色投篮分析区域：覆盖来球轨迹、篮圈和篮网下方的落球范围。':
      'Editing the orange shot analysis region: cover the incoming ball path, rim, and the area below the net where the ball falls.',
  '恢复篮网区': 'Reset net region',
  '恢复投篮区': 'Reset shot region',
  '暂无法估算': 'Estimate unavailable',
  '重试加载': 'Retry loading',
  '显示全部': 'Show all',
  '全部候选': 'All candidates',
  '保留': 'Included',
  '排除': 'Excluded',
  '待审核': 'Pending review',
  '已确认': 'Confirmed',
  '已排除': 'Excluded',
  '低置信度': 'Low confidence',
  '保留片段': 'Included clips',
  '排除片段': 'Excluded clips',
  '当前候选被纳入审核列表的主要原因。':
      'The main reason this candidate was added to the review list.',
  '撤销上一次审核 (Cmd/Ctrl+Z)': 'Undo the previous review (Cmd/Ctrl+Z)',
  '调整片段范围': 'Adjust clip range',
  '筛选候选': 'Filter candidates',
  '候选预览': 'Candidate preview',
  '原视频': 'Original video',
  'ONNX Runtime 初始化失败': 'ONNX Runtime initialization failed',
  'Android 原生推理库无法加载':
      'The Android native inference library could not be loaded',
  'Rust Runtime 无法加载模型或 ONNX Runtime':
      'Rust Runtime could not load the model or ONNX Runtime',
  '视频解码不完整': 'Video decoding was incomplete',
  '已有分析任务正在运行': 'An analysis task is already running',
  '分析参数无效': 'Invalid analysis arguments',
  '视频片段参数无效': 'Invalid video clip arguments',
  '媒体路径无效': 'Invalid media path',
  '没有保存到相册的权限': 'Permission to save to the photo library was denied',
  '保存到相册失败': 'Could not save to the photo library',
  '导出失败': 'Export failed',
  '合并导出失败': 'Merged export failed',
  '关闭': 'Close',
  '最小化': 'Minimize',
  '最大化 / 还原': 'Maximize / restore',
  '取消': 'Cancel',
  '切换浅色主题': 'Switch to light theme',
  '切换深色主题': 'Switch to dark theme',
  '更多操作': 'More actions',
  '添加': 'Add',
  '保存': 'Save',
  '删除项目？': 'Delete project?',
  '删除项目': 'Delete project',
  '删除': 'Delete',
  '删除标签？': 'Delete tag?',
  '删除“': 'Deleting “',
  '删除当前项目？': 'Delete the current project?',
  '当前项目': 'Current project',
  '当前项目没有视频': 'The current project has no video',
  '项目': 'Project',
  '导入': 'Import',
  '审核': 'Review',
  '分析': 'Analysis',
  '导出': 'Export',
  '重试导出': 'Retry export',
  '合并导出': 'Merge export',
  '分别导出': 'Export separately',
  '返回审核': 'Back to review',
  '分别保存每个片段': 'Save every clip on its own',
  '只为选中的标签生成视频，不限时按全部标签分组':
      'Only selected tags get videos. Any tag groups by all tags.',
  '不导出': 'Not exported:',
  '没有可导出的片段': 'No clips to export',
  '默认只导进球': 'Goals only by default',
  '还不能自动判进球，先含疑似': "Can't auto-detect goals yet, includes uncertain",
  '清除': 'Clear',
  '筛选': 'Filter',
  '没有片段': 'No clips',
  '没有符合筛选的片段': 'No clips match the filter',
  '已按球员标签筛选': 'Filtered by player tag',
  '已按篮筐复核筛选': 'Filtered by rim check',
  '已按球员标签和篮筐复核筛选': 'Filtered by player tag and rim check',
  '这台手机的分析还不能自动确认进球。你在「疑似」里点「选中」的会出现在这里。':
      "This phone can't confirm goals automatically yet. Clips you Include in Uncertain appear here.",
  '这台手机的分析还不能自动确认进球。你在「疑似」里点「进球」的会出现在这里。':
      "This phone can't confirm goals automatically yet. Clips you mark as Goal in Uncertain appear here.",
  '已判进球': 'Marked as goal',
  '已标分值': 'Points updated',
  '改判进球': 'Mark Goal',
  '手动未进': 'Marked missed',
  '复核未进': 'Auto missed',
  '未近筐': 'Not near rim',
  '进球 / 未进': 'Goal / Missed',
  '只处理你还没判过的片段，标完进「未进」，点左下角撤销可以一次全部恢复。':
      "Only clips you haven't judged. They move to Missed. Undo (bottom left) restores all of them at once.",
  '还没有进球': 'No goals yet',
  '恢复·算进球': 'Restore as goal',
  '疑似审完了': 'All uncertain clips reviewed',
  '先扫一眼': 'Take a look first',
  '折叠区约 5–15% 仍可能是真进球，建议先扫一眼。':
      'About 5–15% of this group may still be real goals. Take a quick look first.',
  '只处理你还没判过的片段，标完进「排除」，点左下角撤销可以一次全部恢复。':
      "Only clips you haven't judged. They move to Excluded. Undo (bottom left) restores all of them at once.",
  '全部标为没进': 'Mark all as missed',
  '全部标为非投篮': 'Mark all as non-shots',
  '按投篮人分组': 'Group by shooter',
  '竖屏 9:16 跟球': 'Portrait 9:16 (follow ball)',
  '清除投篮人归属': 'Clear shooter assignment',
  '归属投篮人 1–10': 'Assign shooters 1–10',
  '归属投篮人 11–18': 'Assign shooters 11–18',
  '先看进筐前后': 'Preview around the rim',
  '看完整出手': 'View the full attempt',
  '拖动调整投篮人顺序': 'Drag to reorder shooters',
  '导出范围': 'Export scope',
  '当前保留': 'Included',
  '播放/暂停': 'Play / pause',
  '播放位置': 'Position',
  '范围': 'Range',
  '前': 'before',
  '后': 'after',
  '播放': 'Play',
  '暂停': 'Pause',
  '后退': 'Rewind',
  '前进': 'Forward',
  '重播': 'Replay',
  '重播当前片段': 'Replay current clip',
  '秒': 'sec',
  '循环播放': 'Loop playback',
  '开启循环播放': 'Enable loop playback',
  '关闭循环播放': 'Disable loop playback',
  '批量设置片段时长': 'Set clip duration in bulk',
  '进球前': 'Before shot',
  '进球后': 'After shot',
  '覆盖手动调整过的片段': 'Overwrite manually adjusted clips',
  '关闭时会保留手动调整的范围': 'When off, keep manually adjusted ranges',
  '应用': 'Apply',
  '补漏候选': 'Add candidate',
  '补漏片段': 'Add clip',
  '已定位到原视频当前时间。调整起止时间后加入候选。':
      'The current source-video time is selected. Adjust the range and add it as a candidate.',
  '加入候选': 'Add candidate',
  '候选备注': 'Candidate note',
  '例如：补篮、擦框、镜头遮挡': 'e.g. put-back, rim hit, or camera obstruction',
  '重新分析当前视频？': 'Analyze the current video again?',
  '快速分析可能漏检，建议改用标准模式重新分析。当前候选会在新结果成功后替换，原始视频不会被删除。':
      'Fast analysis may miss clips. Standard mode is recommended; current candidates will be replaced only after the new result succeeds.',
  '重新分析会替换当前候选列表，但不会删除原始视频。':
      'Analyzing again replaces the current candidate list but does not delete the source video.',
  '用标准模式重新分析': 'Analyze again in standard mode',
  '重新分析': 'Analyze again',
  '用视频控制确认时间，再拖动两端确定要审核的片段。':
      'Use the video controls to confirm the moment, then drag both ends to set the clip.',
  '加入审核列表': 'Add to review list',
  '先用上方视频找到位置，再拖动滑杆两端微调片段起止。':
      'Find the moment in the video above, then drag both slider handles to fine-tune the clip.',
  '松手后继续播放': 'Resume after release',
  '松手后定位并暂停': 'Seek and pause after release',
  '候选片段': 'Clips',
  '候选置信度': 'Confidence',
  '轨迹评分': 'Trajectory score',
  '预测评分': 'Prediction score',
  '轨迹穿框': 'Trajectory crossing',
  '反弹判断': 'Rebound check',
  '收起候选列表': 'Collapse candidate list',
  '打开候选列表': 'Open candidate list',
  '关闭标注': 'Hide annotations',
  '打开标注': 'Show annotations',
  '退出横屏审核': 'Exit landscape review',
  '播放速度': 'Playback speed',
  '静音': 'Mute',
  '静音 / 取消静音': 'Mute / unmute',
  '取消静音': 'Unmute',
  '音量 -10%': 'Volume -10%',
  '音量 +10%': 'Volume +10%',
  '选择球员标签': 'Choose player tag',
  '不选': 'Exclude',
  '还没有候选片段': 'No candidate clips yet',
  '先完成视频分析，结果会自动出现在这里。':
      'Finish video analysis first; results will appear here automatically.',
  '分析没有找到候选，也可以手动补一个片段。':
      'Analysis found no candidates. You can add a clip manually.',
  '返回项目': 'Back to project',
  '候选判断依据': 'Candidate evidence',
  '综合置信度': 'Overall confidence',
  '轨迹分数': 'Trajectory score',
  '穿框分数': 'Crossing score',
  '篮网运动': 'Net motion',
  '轨迹点': 'Trajectory points',
  '算法结论': 'Algorithm verdict',
  '审核提示': 'Review hint',
  '颜色说明': 'Color legend',
  '绿色：确认穿框点': 'Green: confirmed crossing point',
  '橙色：篮球轨迹、当前位置或推定穿框点':
      'Orange: ball trajectory, current position, or estimated crossing point',
  '最终是否保留由你审核决定，算法结果只是候选建议。':
      'You decide whether to keep the clip; algorithm results are only suggestions.',
  '快捷键\nSpace  播放/暂停\nL  循环当前\nA  显示/关闭标注\n↑ / ↓  切换候选\n← / →  快退/快进 2 秒 · 加 Shift 每次 0.1 秒\nC / Enter  保留\nX / ` / Backspace  排除\n1–9、Q–P  设置球员标签 · 0  清除\nCmd/Ctrl+Z  撤销':
      'Shortcuts\nSpace  Play/pause\nL  Loop current\nA  Show/hide annotations\n↑ / ↓  Switch candidates\n← / →  Rewind/forward 2 sec · with Shift 0.1 sec\nC / Enter  Include\nX / ` / Backspace  Exclude\n1–9, Q–P  Set player tag · 0  Clear\nCmd/Ctrl+Z  Undo',
  '未命名项目': 'Untitled project',
  '新建项目': 'New project',
  '原始视频不可用，无法预览片段范围':
      'The source video is unavailable, so the clip range cannot be previewed.',
  '预测篮球继续下落后的落点是否接近篮筐中心，不是进球概率。':
      'Whether the ball would land near the hoop center if it continued downward; this is not a make probability.',
  '补漏片段没有模型预测评分。': 'Manually added clips have no model prediction score.',
  '复核': 'Review',
  '系统说明': 'System note',
  '写备注': 'Add note',
  '编辑备注': 'Edit note',
  '球员标签': 'Player tags',
  '球员：': 'Player: ',
  '备注': 'Note',
  '记录这个候选的情况': 'Record details about this candidate',
  '保存备注': 'Save note',
  '新建球员标签': 'Create player tag',
  '例如 #10 Kobe': 'e.g. #10 Kobe',
  '还没有球员标签。': 'No player tags yet.',
  '选择球员': 'Choose player',
  '完成管理': 'Finish managing',
  '管理': 'Manage',
  '清除标签': 'Clear tags',
  '应用标签': 'Apply tags',
  '移除此标签的片段数': 'Affected clips',
  '多标签片段分别计入各标签': 'Clips with multiple tags count under each tag.',
  '疑似进球': 'Likely made shot',
  '疑似未进': 'Likely missed shot',
  '需要审核': 'Needs review',
  '篮网运动较弱': 'Weak net motion',
  '可能反弹': 'Possible rebound',
  '可能横向离开': 'May have left sideways',
  '投篮轨迹不足': 'Insufficient shot trajectory',
  '可能擦框偏出': 'May have hit the rim and missed',
  '证据不足，建议人工确认': 'Insufficient evidence; verify manually',
  '分享': 'Share',
  '保存到相册': 'Save to photos',
  '最近导出': 'Recent exports',
  '还没有导出记录': 'No export history yet',
  '完成一次导出后，历史记录会出现在这里。':
      'Export something once and its history will appear here.',
  '本次输出使用启动导出时的片段列表，之后的审核修改用于下一次导出。':
      'This export uses the clip list captured when it started. Later review changes apply to the next export.',
  '导出任务在后台运行，返回审核后仍可继续修改候选。':
      'The export is running in the background. You can continue editing candidates in Review.',
  '导出会包含所有当前保留的候选；已排除片段不会进入输出。':
      'Exports include all currently included candidates; excluded clips are not output.',
  '视频': 'Video',
  '打开目录': 'Open folder',
  '无法打开目录': 'Could not open folder',
  '知道了': 'Got it',
  '选择视频': 'Choose video',
  '继续选择': 'Choose another',
  '更换当前视频？': 'Replace the current video?',
  '更换视频会创建一个新的分析项目，当前项目和审核记录会保留。':
      'Replacing the video creates a new analysis project; the current project and review records are kept.',
  '这个视频可能需要较长时间': 'This video may take a while',
  '先取消': 'Cancel',
  '继续导入': 'Continue import',
  '应用新配置？': 'Apply the new setup?',
  '放弃草稿': 'Discard draft',
  '继续配置': 'Continue setup',
  '选择原始视频': 'Choose source video',
  '应用并重新分析': 'Apply and analyze again',
  '检测到上次未完成的配置。': 'An unfinished setup was found.',
  '视频已准备好': 'Video is ready',
  '视频体量偏大，处理时间会比普通视频更长': 'This video is large and will take longer than usual.',
  '视频体量较大，后续处理可能需要较长时间':
      'This video is large and later processing may take a while.',
  '默认分析全片。拖动范围手柄排除热身、暂停或比赛结束部分，修改会自动保存在当前草稿。':
      'The full video is analyzed by default. Drag the range handles to exclude warm-up, pauses, or the end; changes save automatically.',
  '系统会先自动识别篮筐。橙色区域用于球轨迹，白色区域只覆盖篮网摆动范围；拖动或缩放后会自动保存到草稿。':
      'The hoop is detected automatically. The orange region tracks the ball and the white region covers net motion; changes save to the draft automatically.',
  '候选片段长度': 'Candidate clip length',
  '标准分析': 'Standard analysis',
  '快速分析': 'Fast analysis',
  '快速分析使用低规格代理，可能漏检少量片段。':
      'Fast analysis uses a lower-resolution proxy and may miss some clips.',
  '确认配置': 'Confirm setup',
  '确认并分析': 'Confirm and analyze',
  '使用全片': 'Use full video',
  '播放进度': 'Playback progress',
  '画面': 'Picture',
  '原比例': 'Original aspect',
  '竖屏 9:16': 'Portrait 9:16',
  '竖屏 9:16（跟球）': 'Portrait 9:16 (follow ball)',
  '导出中': 'Exporting',
  '导出结果': 'Export results',
  '重新导出': 'Export again',
  '取消导出': 'Cancel export',
  '当前平台尚未接入竖屏导出。': 'Portrait export is unavailable on this platform.',
  '改用原比例导出': 'Use original aspect',
  '合并没成功，已停下': 'Merge failed. Export stopped.',
  '竖屏导出没成功，已停下': 'Portrait export failed. Export stopped.',
  '手机可能发热。请保持本页打开。': 'Your phone may get warm. Keep this page open.',
  '裁切并生成画面': 'Crop and render',
  '找球和篮筐': 'Find ball and rim',
  '正在导出竖屏视频': 'Exporting portrait video',
  '需逐帧生成，比原比例慢且费电': 'Re-renders every frame, taking more time and battery',
  '将转为普通画质导出，颜色会比原片略平':
      'Exports in standard dynamic range. Colors may look flatter than the original.',
  '逐帧重新生成，慢且费电。建议插电并保持本页打开。1080p 原片裁切放大后会变糊一些。':
      'Re-renders every frame. Keep this page open and plug in if possible. Cropping and upscaling 1080p footage may soften the picture.',
  '橙框内为保留画面，框外会裁掉。输出 1080 × 1920。':
      'Keeps the picture inside the orange frame. Output: 1080 × 1920.',
  '从横屏里裁出竖条，镜头跟着球走': 'Crops a vertical strip that follows the ball',
  '不裁切，比竖屏快': 'No crop, faster than portrait',
  '标记画面': 'Mark frame',
  '缩小': 'Zoom out',
  '放大': 'Zoom in',
  '适应画面': 'Fit to view',
  '横屏全屏': 'Landscape full screen',
  '返回上一步': 'Back',
  '从分析范围起点重播': 'Replay from analysis start',
  '缩小画面': 'Zoom out',
  '放大画面': 'Zoom in',
  '复位': 'Reset view',
  '重置当前': 'Reset current',
  '完成': 'Done',
  '设置检测区域': 'Set detection regions',
  '覆盖投篮发生区域': 'Cover the shot area',
  '覆盖白色篮网区域': 'Cover the white net area',
  '投篮分析区': 'Shot analysis area',
  '篮网区域': 'Net area',
  '拖动重画中': 'Redrawing',
  '重新画框': 'Redraw region',
  '拖动出一个新矩形来重新设置当前区域。': 'Drag a new rectangle to replace the current region.',
  '拖动框角调整大小，拖动画面移动区域；双指捏合放大画面。':
      'Drag corners to resize, drag the canvas to move, and pinch to zoom.',
  '分析质量': 'Analysis quality',
  '分析范围': 'Analysis range',
  '标准': 'Standard',
  '高质量': 'High quality',
  '640 输入 / 10fps，候选窗口精筛': '640 input / 10fps, refined candidate scan',
  '640 输入 / 10fps，更高质量代理': '640 input / 10fps, higher-quality proxy',
  '片段时长': 'Clip duration',
  '重新生成预览': 'Regenerate preview',
  '生成预览': 'Generate preview',
  '请先选择视频': 'Choose a video first',
  '预览帧不可用': 'Preview frame unavailable',
  '正在准备视频预览': 'Preparing video preview',
  '选择输出目录': 'Choose output folder',
  '处理方式': 'Processing',
  '输出编码': 'Output codec',
  '合计时长': 'Total duration',
  '当前筛选': 'Current filter',
  '分析结果默认保留，导出时只排除你打叉的片段。':
      'Analysis results are included by default. Export only excludes clips you reject.',
  '视频仍在分析，分析完成后才能导出新的候选结果。':
      'The video is still being analyzed. New candidates can be exported when analysis finishes.',
  '当前结果来自快速分析，可能漏检；如需更完整结果，建议先用标准模式重新分析。':
      'This result came from fast analysis and may miss clips. Use standard analysis for a more complete result.',
  '上次导出已中断，可以从原设置重新导出。':
      'The previous export was interrupted. You can export again with the same settings.',
  '文件大小未知': 'Unknown file size',
  '分辨率未知': 'Unknown resolution',
  '确认配置并开始分析': 'Confirm setup and start analysis',
  '开始': 'Start',
  '结束': 'End',
  '时:分:秒': 'hh:mm:ss',
  '投篮分析区太小': 'Shot analysis area is too small',
  '检测区域无法保存': 'Detection region could not be saved',
  '检测区域超出画面': 'Detection region is outside the frame',
  '导入未确认，项目已保留；稍后打开检查，请勿重复导入':
      'Import not confirmed. The project is saved; reopen it later to check. Do not import it again.',
  '项目可能已创建；稍后打开检查，请勿重复导入':
      'The project may have been created. Reopen it later to check; do not import it again.',
  '无法记住项目目录': 'Could not remember the project folder',
  '项目正在读取，请稍后重试': 'The project is being read. Please try again shortly.',
  '请求队列已满，请稍后重试': 'The request queue is full. Please try again shortly.',
  '导入失败，项目已保留': 'Import failed. The project was kept',
  '校验原视频': 'Checking source video',
  '复核原视频': 'Rechecking source video',
  '导出启动结果尚未确认，请重新连接后检查现有任务。':
      'Export start is unconfirmed. Reconnect and check existing tasks.',
  '导出任务保护状态读取失败，已忽略':
      'Could not read export protection status; it was ignored.',
  '上一次导出启动结果未确认，请先查看导出任务':
      'The previous export start is unconfirmed. Check export tasks first.',
  '未找到可确认的导出任务，请检查后再决定是否允许重新导出。':
      'No matching export task was found. Check before allowing another export.',
  '查看导出任务': 'Check export tasks',
  '导出任务状态无法保存，请下次打开项目时重新检查。':
      'Could not save export status. Check again when reopening the project.',
  '无法保存导出任务状态，未开始导出。':
      'Could not save export status. The export was not started.',
  '允许再次导出？': 'Allow another export?',
  '请先检查导出任务和已生成的文件。上一次导出可能仍在运行或已经完成。':
      'Check export tasks and generated files first. The previous export may still be running or may have finished.',
  '已检查，允许再次导出': 'Checked, allow another export',
  '原项目没有视频指纹，无法比对原视频内容。':
      'This project has no video fingerprint; the source content cannot be compared.',
  '项目正在导出，请等待完成或取消':
      'The project is exporting. Wait for it to finish or cancel it.',
  '导入未确认，项目已保留': 'Import was not confirmed. The project was kept',
  '项目可能已创建': 'The project may have been created',
  '复制项目路径': 'Copy project path',
  '导入失败，项目已保留；稍后可从最近项目打开。':
      'Import failed. The project is saved; you can open it later from recent projects.',
  '无法记住项目目录，请记下项目保存位置。':
      'Could not remember the project folder. Please note where the project was saved.',
  '处理时间较长': 'Processing may take a while',
  '请从左上向右下拖出一个有效矩形，再松开鼠标。':
      'Drag a valid rectangle from top left to bottom right, then release the mouse.',
  '请把四个手柄拖回预览画面内。': 'Move all four handles back inside the preview.',
  '请扩大橙色区域，覆盖篮筐、篮网和球落下的位置。':
      'Expand the orange region to cover the hoop, net, and the ball landing area.',
  '请稍候查看任务状态，原始视频不会被修改。':
      'Check the task status in a moment. The source video will not be modified.',
  '暂无标签': 'No tags yet',
  '新建标签': 'New tag',
  '球员分组': 'Player groups',
  '标签分组': 'Tag groups',
  '这场比赛的视频': 'Videos of this game',
  '篮筐已设置的段会按顺序逐段分析，分析完的段可以先去审核。':
      'Parts with a hoop set are analysed one after another. You can review a part as soon as it finishes.',
  '添加视频': 'Add videos',
  '分析设置': 'Analysis settings',
  '队列已暂停': 'Queue paused',
  '还有': '',
  '段待分析': 'parts left',
  '正在排队分析': 'Analysing in order',
  '导出排在这段之后': 'Export runs after this part',
  '继续排队': 'Resume queue',
  '暂停队列': 'Pause queue',
  '暂停后，正在分析的这段会继续完成，之后不再开始新的一段。':
      'Pausing lets the current part finish and then stops before the next one.',
  '需要设置篮筐': 'Hoop not set',
  '请确认自动识别的篮筐': 'Confirm detected hoop',
  '确认篮筐': 'Confirm hoop',
  '沿用上一段的篮筐': 'Hoop from previous part',
  '自动识别篮筐': 'Hoop detected',
  '篮筐已设置': 'Hoop set',
  '分析中': 'Analysing',
  '排队中': 'Queued',
  '个候选': 'candidates',
  '已取消': 'Cancelled',
  '未分析': 'Not analysed',
  '原视频已移动': 'Source video moved',
  '移出队列': 'Remove from queue',
  '上移': 'Move up',
  '下移': 'Move down',
  '设置篮筐': 'Set hoop',
  '调整': 'Adjust',
  '分析全部': 'Analyse all',
  '保存这一段的设置': 'Save this part',
  '支持 MP4、MOV、M4V、AVI、MKV。同一场比赛的多段视频可以一起选，会建成一个项目。原始视频不会被修改或上传。':
      'MP4, MOV, M4V, AVI and MKV are supported. Pick several parts of one game together to make one project. Source videos are never modified or uploaded.',
  '添加同一场的其他视频': 'Add more parts of this game',
  '正在添加视频…': 'Adding videos…',
  '正在识别第 1 段的篮筐…': 'Detecting the hoop in part 1…',
  '正在调整视频顺序…': 'Reordering videos…',
  '没有需要分析的视频段': 'No parts need analysis',
  '全部视频段分析完成': 'All parts analysed',
  '本轮分析完成，列表里还有没分析的段':
      'This round is done. Some parts in the list are not analysed yet.',
  '导出会在当前这段分析完成后开始，之后继续排队':
      'The export starts after the current part, then the queue continues',
  '视频段': 'Parts',
  '按视频段筛选': 'Filter by part',
  '运行日志': 'Logs',
  '打开日志目录': 'Open log folder',
  '无法打开日志目录': 'Could not open log folder',
  '可以复制下面的路径，在文件管理器中手动打开。':
      'Copy the path below to open it manually in your file manager.',
  '复制路径': 'Copy path',
  '存为分组': 'Save as group',
  '例如：周六球队': 'e.g. Saturday team',
  '还没有分组。把当前项目的标签存为分组后，其他项目可以一键导入。':
      'No groups yet. Save this project\'s tags as a group to import them into other projects in one tap.',
  '把当前标签存为分组': 'Save current tags as a group',
  '默认': 'Default',
  '分组已变更，请重新选择': 'The group changed. Choose it again.',
  '球员顺序影响名单显示顺序': 'Player order determines roster order.',
  '确认移除球员？': 'Remove this player?',
  '管理分组': 'Manage groups',
  '确认删除分组？': 'Delete this group?',
  '已有同名分组，是否替换？': 'Replace the existing group?',
  '替换': 'Replace',
  '分组操作未完成': 'Group operation was not completed',
  '分组数据异常，无法修改': 'Tag group data is invalid and cannot be changed.',
  '这个分组还没有标签': 'This group has no tags yet',
  '球员名单': 'Player roster',
  '正在读取标签分组…': 'Loading tag groups…',
  '还没有标签分组，可以在审核页把标签存为分组。':
      'No tag groups yet. Save tags as a group on the review page.',
  '选择标签分组': 'Choose a tag group',
  '不使用': 'None',
  '设为默认': 'Set as default',
  '取消默认': 'Clear default',
  '项目已有标签。选择分组可追加名单，不会删除或调整现有标签。':
      'This project already has tags. Choose a group to add tags without removing or reordering existing ones.',
  '只勾选本次用到的标签，不会修改分组。':
      'Uncheck tags you do not need today. The saved group stays unchanged.',
  '分组名不能为空': 'Enter a group name.',
  '分组名已存在，请使用其他名称': 'This group name already exists. Choose another name.',
  '标签名不能为空': 'Enter a tag name.',
  '分组内的标签不能重名': 'Tag names must be unique within the group.',
  '编辑标签分组': 'Edit tag group',
  '分组名称': 'Group name',
  '标签名称': 'Tag name',
  '拖动调整顺序，顺序对应标签快捷键（1–9）。':
      'Drag to reorder. Tag order determines keyboard shortcuts (1–9).',
  '拖动调整顺序': 'Drag to reorder',
  '移除标签': 'Remove tag',
  '还没有标签，请添加。': 'No tags yet. Add a tag.',
  '标签分组已不存在，请重新选择': 'This tag group no longer exists. Choose another group.',
  '球员名单未完整导入': 'The player roster was not fully imported',
  '请重试导入后再开始分析。': 'Retry importing the roster before starting analysis.',
  '标签已导入': 'Tags imported',
  '正在导入标签…': 'Importing tags…',
  '标注': 'Annotations',
  '标注会显示轨迹与判定点 · 按 Shift+A 可开关':
      'Annotations show the trajectory and decision points · press Shift+A to toggle',
  '暂停（Space）': 'Pause (Space)',
  '播放（Space）': 'Play (Space)',
  '关闭标注（Shift+A）': 'Hide annotations (Shift+A)',
  '显示标注（Shift+A）': 'Show annotations (Shift+A)',
  '循环当前片段 (Shift+L)': 'Loop current clip (Shift+L)',
  '关闭循环播放 (Shift+L)': 'Disable loop playback (Shift+L)',
  '粗扫通过': 'Passed coarse scan',
  '未计算': 'Not calculated',
  '通过': 'Passed',
  '推定穿框': 'Inferred crossing',
  '未通过': 'Not passed',
  '有支持': 'Supported',
  '信号较弱': 'Weak signal',
  '明显': 'Strong',
  '有运动': 'Motion detected',
  '检测到': 'Detected',
  '未发现': 'Not found',
  '可能传球': 'Possible pass',
  '可能未形成投篮': 'Possible no shot',
  '可能擦框/弹出': 'Possible rim-out',
  '篮网信号较弱': 'Weak net signal',
  '证据不确定': 'Uncertain evidence',
  '手动片段': 'Manual clip',
  '轨迹不足': 'Insufficient trajectory',
  '高': 'High',
  '中': 'Medium',
  '低': 'Low',
  '开始前预计耗时：': 'Estimated time before analysis: ',
  '\n实际耗时会受视频编码、磁盘和设备负载影响。':
      '\nActual time depends on video encoding, disk, and device load.',
  '选择原始视频后即可框选篮筐区域。': 'Choose a source video to mark the hoop region.',
  '视频元数据已读取，可以重新生成预览后继续框选。':
      'Video metadata is ready. Regenerate the preview to continue marking the region.',
  '预览准备好后即可拖拽框选篮筐区域。':
      'Drag to mark the hoop region once the preview is ready.',
  '拖动时间轴两端即可调整。视频会跳到正在拖动的一端；原视频不会被修改。':
      'Drag either end of the timeline to adjust. The video seeks to the handle being moved; the source video is not modified.',
  '分析完成后会在这里预览候选片段，点击播放开始':
      'Candidate clips will appear here after analysis. Click play to start.',
  '综合轨迹穿框、篮网运动和反弹等信号得出，只用于排序和辅助审核。':
      'Combines trajectory crossing, net motion, and rebound signals for sorting and review assistance only.',
  '判断篮球轨迹是否从篮筐上方进入，并在篮筐横向范围内向下穿过。':
      'Checks whether the ball enters from above and travels downward through the hoop width.',
  '检测白色篮网区域在球经过后的运动强度；光线、球员遮挡会影响该信号。':
      'Measures motion in the white net area after the ball passes; lighting and player occlusion can affect it.',
  '检测篮球撞框后向上或向外回弹；出现反弹通常降低进球可能性。':
      'Checks whether the ball rebounds upward or outward after hitting the rim; a rebound usually lowers the chance of a make.',
  '从原视频当前时间补漏候选': 'Add a missing candidate at the current source-video time',
  '未找到可用的邮件客户端，请手动联系反馈邮箱。':
      'No mail client is available. Contact the feedback email manually.',
  '篮球高光视频助手': 'Basketball Highlight Editor',
  '本地处理，原始视频不会自动上传':
      'Processed locally; the source video is not uploaded automatically.',
  '关于 BHE': 'About BHE',
  '最近项目': 'Recent projects',
  '打开项目': 'Open project',
  '正在准备视频…': 'Preparing video…',
  '视频已加载，已优先尝试自动识别篮筐区域':
      'Video loaded; automatic hoop detection was attempted first.',
  '分析已开始，完成后会显示候选片段':
      'Analysis started. Candidate clips will appear when it finishes.',
  '导出完成': 'Export complete',
  '视频加载失败': 'Video failed to load',
  '代理': 'Proxy',
  '粗扫': 'Coarse scan',
  '候选': 'Candidates',
  '精筛': 'Refinement',
  '封面': 'Covers',
  '落库': 'Save results',
  '篮筐逐帧复核': 'Frame-by-frame rim check',
  '自动排除': 'Auto-excluded',
  '篮筐复核': 'Rim check',
  '未确认': 'Unsure',
  '按篮筐复核结果筛选': 'Filter by rim check',
  '未审核': 'Unreviewed',
  '没有符合筛选的候选': 'No candidates match the filters',
  '清除筛选': 'Clear filters',
  '球员': 'Player',
  '已标注': 'Tagged',
  '未标注': 'Untagged',
  '按球员筛选': 'Filter by player',
  '播放片段': 'Play clip',
  '预览结尾': 'Preview ending',
  '设为开始': 'Set start here',
  '设为结束': 'Set end here',
  '开头 −2 秒': 'Start −2 s',
  '结尾 +2 秒': 'End +2 s',
  '前后各 +2 秒': '+2 s on both ends',
  '进球时刻': 'Shot moment',
  '原范围': 'Original range',
  '片段时间轴': 'Clip timeline',
  '拖动两端调整范围，点时间轴跳到该位置。':
      'Drag either end to adjust the range; tap the timeline to jump there.',
  '按原视频逐帧放大篮筐区域，确认球从篮筐上方进入、被篮网遮挡并从网底落下。只有看清球没进的候选会自动排除；没看清的保留并标为未确认，都可以随时修改。':
      'Zooms into the rim on every source frame to confirm the ball enters from above, is hidden by the net and drops out of the bottom. Only candidates clearly seen missing are auto-excluded; unclear ones stay and are marked unsure. You can change any of them.',
  '按原视频逐帧放大篮筐区域，确认球从篮筐上方进入、穿过篮网落下。看清没进的会归到未进，没看清的留在疑似，都可以随时改判。':
      'Zooms into the rim frame by frame to confirm the ball enters from above and drops through the net. Clear misses go to Missed, unclear ones stay in Uncertain, and you can change any verdict anytime.',
  '通过：球穿过篮网落下': 'Passed: the ball dropped through the net',
  '未通过：没有看到球穿过篮筐': 'Failed: no ball was seen crossing the rim',
  '未通过：球不是从篮筐上方落下': 'Failed: the ball did not come down from above the rim',
  '未通过：球偏离篮筐口': 'Failed: the ball missed the rim opening',
  '未通过：没有看到球从网底落下':
      'Failed: the ball was not seen leaving the bottom of the net',
  '未通过：球从篮网侧面出来': 'Failed: the ball left from the side of the net',
  '未通过：球在篮筐附近弹起': 'Failed: the ball bounced up near the rim',
  '未通过：球从篮筐前方掠过，没有进网':
      'Failed: the ball passed in front of the rim, not through the net',
  '未通过：球落下时篮网没有动': 'Failed: the net did not move when the ball came down',
  '未确认：没看清球是否穿过篮筐，请人工确认':
      'Unsure: the ball crossing the rim was not seen clearly, please review',
  '未确认：没看清球是否从篮筐上方落下，请人工确认':
      'Unsure: the ball coming down from above the rim was not seen clearly, please review',
  '未确认：没看清球是否从网底落下，请人工确认':
      'Unsure: the ball leaving the bottom of the net was not seen clearly, please review',
  '未确认：球像是偏离篮筐口，但轨迹不像一颗下落的球，请人工确认':
      'Unsure: the ball seems to miss the rim opening, but the track does not look like a falling ball, please review',
  '未确认：球全程可见，这个视频的篮网不一定挡得住球，请人工确认':
      'Unsure: the ball stayed visible, but the net in this video may not hide it, please review',
  '未确认：请人工确认': 'Unsure: please review',
  '未复核：篮筐在画面中太小，请人工确认':
      'Not checked: the rim is too small in the frame, please review manually',
  '未复核': 'Not checked',
  '各项信号只用于排序和辅助审核。': 'Signals only rank and support your review.',
  'C 保留 · X 排除 · Z 跳过 · {undo} 撤销': 'C keep · X exclude · Z skip · {undo} undo',
  '未复核：请人工确认': 'Not checked: please review manually',
  'Engine 返回未知错误': 'Engine returned an unknown error',
  'Engine 已关闭': 'Engine is closed',
  '视频预览加载失败：': 'Video preview failed: ',
  '自动切换标记画面失败：': 'Could not switch the marked frame: ',
  '任务状态加载失败：': 'Could not load task status: ',
  '导出记录加载失败：': 'Could not load export history: ',
  '关闭项目失败：': 'Could not close the project: ',
  '无法向 Engine 发送请求：': 'Could not send the request to Engine: ',
  '请求处理超时：': 'Request timed out: ',
  '当前操作尚未结束，暂时无法退出：':
      'The current operation has not finished, so the app cannot exit yet: ',
  '未找到 Python 运行时。请设置 BHE_PYTHON，或把 Python 放入应用运行时目录。':
      'Python runtime not found. Set BHE_PYTHON or place Python in the app runtime directory.',
  '未找到本地 Engine 运行目录。开发环境请从项目根目录启动，正式版本请先完成运行时打包。':
      'Local Engine runtime directory not found. Start from the project root in development, or package the runtime for a release build.',
  '原始视频已移动，请重新定位后再开始分析或导出。':
      'The source video was moved. Relink it before analyzing or exporting.',
  '篮筐区域已保存': 'Hoop region saved',
  '分析范围已保存': 'Analysis range saved',
  '已重新开始分析': 'Analysis restarted',
  '分析完成，候选片段已准备好': 'Analysis complete; candidate clips are ready',
  '正在取消导出…': 'Cancelling export…',
  '正在取消分析…': 'Cancelling analysis…',
  '正在启动分析…': 'Starting analysis…',
  '正在保存配置…': 'Saving setup…',
  '正在生成视频预览…': 'Generating video preview…',
  '篮筐可见度较高，如被遮挡可调整画面时间。':
      'The hoop is clearly visible. Adjust the frame time if it is obstructed.',
  '正在切换标记画面…': 'Switching the marked frame…',
  '正在自动识别篮筐区域…': 'Detecting the hoop region automatically…',
  '实际耗时会受视频编码、磁盘和设备负载影响。':
      'Actual time depends on video encoding, disk, and device load.',
  '无音频': 'No audio',
  '已完成': 'complete',
  '未完成': 'incomplete',
  '当前已有': 'There are currently',
  '当前区域': 'Current region',
  '引擎': 'Engine',
  '正在识别篮筐区域…': 'Detecting the hoop region…',
  '标记画面切换失败：': 'Could not switch the marked frame: ',
  '视频已重新定位': 'Video relinked',
  '视频内容与原项目不一致，旧候选和 ROI 已清空，请重新设置后分析':
      'The video content does not match the project record. Previous candidates and ROI were cleared; set them again before analyzing.',
  '视频已重新定位，项目数据和审核记录已保留':
      'Video relinked; project data and review records were kept.',
  '项目已删除（原始视频未删除）': 'Project deleted; the source video was not deleted',
  '请先设置投篮分析区': 'Set the shot analysis region first',
  '视频元数据尚未准备好': 'Video metadata is not ready yet',
  '视频分辨率无效': 'The video resolution is invalid',
  '分析任务仍在运行，已恢复状态监听':
      'An analysis task is still running; status monitoring was restored',
  '已保留片段': 'Clip included',
  '已暂缓审核': 'Review deferred',
  '已标记二次复核': 'Marked for a second review',
  '已恢复待审核': 'Restored to pending review',
  '已排除候选': 'Candidate excluded',
  '备注已保存': 'Note saved',
  '已撤销上一次审核': 'The previous review was undone',
  '片段范围已更新': 'Clip range updated',
  '已更新片段时长': 'Clip duration updated',
  '补漏片段已加入候选': 'The missing clip was added to candidates',
  '标签已添加': 'Tag added',
  '正在添加标签…': 'Adding tag…',
  '正在保存标签…': 'Saving tags…',
  '正在删除标签…': 'Deleting tag…',
  '正在保存修改并关闭项目…': 'Saving changes and closing the project…',
  '标签已删除': 'Tag deleted',
  '选择输出位置失败：': 'Could not choose an output location: ',
  '正在准备输出位置…': 'Preparing output location…',
  '跳过': 'Skip',
  '选中一个候选就会播放对应的片段，每个候选前后会多留一点画面。':
      'Pick a candidate to play that clip; each one includes a little footage before and after.',
  '每一行是系统认为可能进球的一段。逐个看一遍，是进球就保留，不是就排除。':
      'Each row is a moment the app thinks may be a made shot. Go through them: keep the goals, exclude the rest.',
  '常用快捷键': 'Common shortcuts',
  '完整列表：右上角「更多」→「快捷键一览」': 'Full list: top-right "More" → "Keyboard shortcuts"',
  '给片段打标签': 'Tag a clip',
  '点这里选标签，可以多选：一段可以同时挂几个标签。没有合适的就新建，也可以从「标签分组」一键导入。导出时可以按标签各出一条视频。':
      'Click here to pick tags; a clip can carry several. Create one if nothing fits, or import a saved tag group. Export can produce one video per tag.',
  '片段前后不对？调范围': 'Clip starts or ends in the wrong place? Adjust the range',
  '点这里打开范围编辑：拖动两端、拖到边缘继续延长，或播放到合适位置按 I 设为开始、O 设为结束。原视频不会被修改。':
      'Open the range editor: drag either end (drag to the edge to extend), or play to the right spot and press I for start, O for end. Your original video is never changed.',
  '候选预览 / 原视频': 'Candidate preview / Original video',
  '切到「原视频」可以看整段录像、补上系统没找到的进球。':
      'Switch to "Original" to watch the whole recording and add goals the app missed.',
  '播放 / 暂停': 'Play / Pause',
  '后退 2 秒': 'Back 2 s',
  '加 Shift 后退 0.1 秒': 'Hold Shift to go back 0.1 s',
  '前进 2 秒': 'Forward 2 s',
  '加 Shift 前进 0.1 秒': 'Hold Shift to go forward 0.1 s',
  '保留这个候选': 'Keep this candidate',
  '排除这个候选': 'Exclude this candidate',
  '撤销上一步审核': 'Undo last review action',
  '循环播放当前片段': 'Loop the current clip',
  '显示 / 隐藏识别标注': 'Show / hide detection overlay',
  '给片段选第 N 个球员': 'Tag with the Nth player',
  '快捷键一览': 'Keyboard shortcuts',
  '审核页': 'Review page',
  '调整范围窗口': 'Range editor window',
  '把当前位置设为开始': 'Set current position as start',
  '把当前位置设为结束': 'Set current position as end',
  '前后 1 秒': '1 s back / forward',
  '按球员标签各出一个视频': 'One video per player tag',
  '给候选打过球员标签后，这里会多出「每个标签各合成一个视频」：每个标签一个 MP4，文件名就是标签名。':
      'Once candidates are tagged with players, "One video per tag" appears here: one MP4 per tag, named after the tag.',
  '按标签各出一个视频': 'One video per tag',
  '给片段打过标签后，这里会多出「每个标签各合成一个视频」：每个标签一个 MP4，文件名就是标签名。':
      'Once clips are tagged, "One video per tag" appears here: one MP4 per tag, named after the tag.',
  '导入分四步': 'Import in four steps',
  '选视频 → 定分析范围 → 设检测区域 → 开始分析。上面的步骤条可以点回已经完成的步骤，设置会自动保存为草稿。':
      'Pick a video → set the analysis range → set detection areas → start analysis. Click a finished step above to go back; settings are saved as a draft automatically.',
  '先选原始视频': 'Pick the original video first',
  '支持 MP4、MOV、M4V、AVI、MKV。同一场的多段视频可以一起选，会建成一个项目。原视频不会被修改或上传。':
      'MP4, MOV, M4V, AVI and MKV are supported. Pick several videos from the same game together to make one project. Your original video is never changed or uploaded.',
  '只分析需要的一段': 'Analyze only the part you need',
  '拖动时间轴两端，选出要分析的范围，比如跳过赛前热身；不确定就保持整段。范围越短，分析越快。':
      'Drag both ends of the timeline to choose the range, e.g. skip the warm-up; keep the whole video if unsure. A shorter range analyzes faster.',
  '框出篮筐': 'Mark the hoop',
  '系统会先自动识别篮筐。不准的话在画面上拖动、缩放；篮筐被挡住时，先换一个画面时间再框。':
      'The app detects the hoop automatically. If it is off, drag or resize on the picture; if the hoop is blocked, change the frame time first.',
  '橙色和白色两个区域': 'Two areas: orange and white',
  '橙色区域覆盖来球轨迹、篮圈和落球范围，用来跟踪球；白色区域只盖篮网摆动范围。点这两个按钮切换要编辑的区域，改动自动保存。':
      "The orange area covers the ball's path, the rim and where the ball lands; the white area covers only the net's swing. Use these two buttons to switch which one you edit; changes save automatically.",
  '每个进球留多长': 'How long is each goal clip',
  '设置进球前、后各保留几秒。后面审核时，每个片段还能单独调整。':
      'Set how many seconds to keep before and after each goal. You can still adjust each clip during review.',
  '标准还是快速': 'Standard or fast',
  '标准分析更完整、漏检少，推荐；快速分析更快，但可能漏掉少量片段。':
      'Standard analysis is more thorough and misses less (recommended); fast analysis is quicker but may miss a few clips.',
  '开始分析': 'Start analysis',
  '点右下角的按钮开始（多段视频先保存这一段的设置，再在列表里「分析全部」）。分析在后台进行，结束后到「审核」页逐个确认候选。':
      "Click the button at the bottom right to start (with several videos, save this one's settings, then \"Analyze all\" in the list). Analysis runs in the background; when done, check candidates one by one on the Review page.",
  '正确：橙色框盖住来球轨迹、篮圈和网下落球范围，白色虚线框只盖篮网':
      "Right: the orange box covers the ball's path, the rim and where the ball lands; the white dashed box covers only the net",
  '太大：别把整块篮板、球员和地面框进去':
      "Too big: don't include the whole backboard, players or floor",
  '太小：只框篮圈，球一靠近或落下就出框':
      "Too small: a box on the rim alone loses the ball as soon as it comes near or drops",
  '框选示例': "Detection area examples",
  "先框投篮分析区（橙色）": "First: shot analysis area (orange)",
  "再框篮网检测区（白色）": "Next: net detection area (white)",
  "橙色框覆盖球靠近篮圈上方、穿过篮圈到落出网下的整段路线。区域要明显大于篮圈，宽约占画面的四分之一以上，太小系统会提示；别框进整块篮板、球员或地面。系统会先自动识别，不准就拖动或缩放；篮筐被挡住先换画面时间。":
      "The orange box covers the ball path from above the rim, through it and below the net. Make it much larger than the rim, at least about one quarter of the frame width; the app warns if it is too small. Exclude the whole backboard, players and floor. The app detects it first; drag or resize if needed. If the hoop is blocked, pick another frame.",
  "点「篮网检测区」切换到白色框，只覆盖篮圈下沿到网底的篮网摆动范围，用来判断球有没有穿网。别框进篮板、球员或地面；改动自动保存。":
      "Click Net detection area to switch to the white box. Cover only the net swing from the bottom of the rim to the bottom of the net to detect whether the ball went through. Exclude the backboard, players and floor. Changes save automatically.",
  "正确：白色框只覆盖篮网摆动范围": "Right: the white box covers only the net swing",
  "太大：别把篮板、球员或地面框进去": "Too big: exclude the backboard, players and floor",
  "太小：只框网口，漏掉网底的摆动":
      "Too small: framing only the opening misses the net bottom",
  "投篮分析区（橙色）": "Shot analysis area (orange)",
  "篮网检测区（白色）": "Net detection area (white)",
  '看示例': "See examples",
  '橙色区域用来跟踪球：从球进入篮圈上方，到落出篮网下方。白色区域只盖篮网摆动范围，用来判断球有没有穿网。系统会先自动识别，不准再拖动或缩放。':
      "The orange area tracks the ball from above the rim to below the net. The white area covers only the net's swing and is used to tell whether the ball went through. The app detects the hoop first; drag or resize only if it is off.",
  '进球 / 疑似 / 排除 / 全部': 'Goals / Uncertain / Excluded / All',
  '打开默认审疑似；判进的片段进入进球，判没进进入排除。打标签不改变档位。导出页默认只勾进球，其他档位可以自己勾选。':
      'Review opens on Uncertain. Mark a clip as scored to move it to Goals, or missed to move it to Excluded. Tags do not change tiers. Export selects Goals by default; you can select other tiers yourself.',
  '全部 / 保留 / 排除': "All / Kept / Excluded",
  '「全部」是系统找到的所有候选；「保留」是还没被排除的（包括你点了保留的和还没审核的）；「排除」是你打了叉的。\n推荐：看完一遍后点「保留」再过一遍，这里的就是最终会导出的；还可以在「保留」里接着按球员标签、篮筐检测结果筛选，挑出要重点检查的。':
      "\"All\" is every candidate the app found; \"Kept\" is everything not excluded (candidates you kept plus ones you have not reviewed yet); \"Excluded\" is what you crossed out.\nTip: after one pass, open \"Kept\" and review it again - that is exactly what gets exported. Inside \"Kept\" you can keep filtering by player tag or rim check result to focus your checks.",
  '想把所有片段统一加长或缩短，点这个按钮，设置每个进球「前」「后」各留几秒。只作用于当前列表里的候选（会随上面的筛选变化），默认不覆盖你手动调整过的片段。':
      "To lengthen or shorten every clip at once, click this and set how many seconds to keep before and after each goal. It applies only to the candidates in the current list (it follows the filters above) and by default does not overwrite clips you adjusted by hand.",
  '补漏：系统漏掉的进球': "Add missed goals",
  '先切到「原视频」，播放到漏掉的进球附近，再点「补漏片段」：会以当前位置作为进球时刻新建一个候选，在弹出的窗口里用 I / O 或拖动定好开始和结束，点「加入候选」即可。':
      "Switch to \"Original\", play to near the missed goal, then click \"Add missed\": a new candidate is created with the current position as the goal moment. In the window, set start and end with I / O or by dragging, then click \"Add to candidates\".",
  '快捷键': "Shortcuts",
  '分析队列已结束，有视频段没有分析成功，请在列表里查看':
      'The analysis queue has finished, but some parts did not succeed - check the list',
  '重新定位': 'Relink',
  '本页新手引导': 'Guide for this page',
  '重置新手引导': 'Reset onboarding guide',
  '已重置，下次进入审核页和导出页会再次显示新手引导':
      'Reset. The guide will show again next time you open Review and Export',
  '这里看视频': 'Watch the clip here',
  '这里是找到的候选': 'Candidates found for you',
  '先选输出方式': 'Choose how to export',
  '合并成一个视频，或每个片段单独导出；有球员标签时还能按标签各出一个。':
      'Merge into one video, or export each clip separately; with player tags you can also get one video per tag.',
  '合并成一个视频，或每个片段单独导出；打过标签时还能按标签各出一个。':
      'Merge into one video, or export each clip separately; once tagged, you can also get one video per tag.',
  '点这里导出': 'Export from here',
  '接着选保存位置，已排除的片段不会进入输出。导出在后台进行，期间可以回审核继续看；原视频不会被修改。':
      'Next you pick where to save. Excluded clips are left out. Export runs in the background, so you can go back to Review; your original video is never changed.',
  '接着选保存位置，未选中的片段不会导出。导出在后台进行，期间可以回审核继续看；原视频不会被修改。':
      'Next you pick where to save. Unselected clips won\'t be exported. Export runs in the background, so you can go back to Review; your original video is never changed.',
  '视频画面准备较慢，已直接打开选择窗口':
      'The video view was slow to get ready; opening the picker now',
  '导出任务未返回 id': 'The export task did not return an id',
  '检查视频输入': 'Check video input',
  '生成预览视频': 'Generate preview video',
  '快速扫描候选': 'Scan for candidates',
  '精细分析候选': 'Refine candidates',
  '整理审核片段': 'Prepare review clips',
  '准备候选封面': 'Prepare candidate covers',
  '准备导出': 'Prepare export',
  '生成片段': 'Generate clips',
  '合并片段': 'Merge clips',
  '保存导出记录': 'Save export history',
  '正在导出': 'Exporting',
  '上一步': 'Back',
  '下一步': 'Next',
  '应用到': 'Apply to',
  '全部球员': 'All players',
  '关于': 'About',
  '即将开放': 'Coming soon',
  '收缩侧栏': 'Collapse sidebar',
  '展开侧栏': 'Expand sidebar',
  '关闭当前项目': 'Close current project',
  '关闭当前项目？': 'Close current project?',
  '关闭项目会先取消当前任务，项目数据和原始视频不会被删除。':
      'The current task will be cancelled first. Project data and the source video will not be deleted.',
  '项目数据和原始视频会保留，下次可以从项目列表重新打开。':
      'Project data and the source video will be kept and can be reopened from the project list.',
  '取消任务并关闭': 'Cancel task and close',
  '退出软件': 'Exit',
  '取消任务并退出': 'Cancel task and exit',
  '确认关闭软件吗？本地项目数据不会被删除。':
      'Close the app? Local project data will not be deleted.',
  '任务仍在进行': 'Task in progress',
  '当前任务还在进行，退出前需要先取消任务。':
      'A task is still running and must be cancelled before exiting.',
  '返回': 'Back',
  'Engine 就绪': 'Engine ready',
  'Engine 未启动': 'Engine not started',
  '等待 Engine': 'Waiting for Engine',
  'Engine 错误': 'Engine error',
  '候选片段加载失败：': 'Could not load candidate clips: ',
  '开始记录审核耗时失败：': 'Could not start review timing: ',
  '重新定位视频未返回视频信息': 'Relinking the video returned no video information',
  '最近项目目录不能为空': 'The recent-project directory cannot be empty',
  '当前快照尚未关联视频': 'The current snapshot is not linked to a video',
  '当前会话尚未关联视频': 'The current session is not linked to a video',
  '当前会话尚未创建项目': 'The current session has no project',
  '选择一段固定机位视频，系统会在最后一步统一应用配置。':
      'Choose a fixed-camera video first. Settings will be applied together in the final step.',
  '按步骤确认视频、分析范围和篮筐检测区域，最后再开始分析。':
      'Confirm the video, analysis range, and hoop detection regions step by step before analyzing.',
  '应用配置': 'Apply setup',
  '更换视频': 'Replace video',
  '重新定位视频': 'Relink video',
  '有数值但信号弱': 'A value is available, but the signal is weak',
  '请检查视频后重试': 'Check the video and try again',
  '反馈问题': 'Report a problem',
  '遇到问题或想提建议，两步就行：': 'Found a problem or have an idea? Two steps:',
  '复制诊断信息': 'Copy diagnostics',
  '会带上版本、系统和最近的运行日志，用户名会自动隐藏，不包含视频内容。':
      'Includes the version, system and recent logs. Your user name is hidden and no video content is included.',
  '发给我': 'Send it to me',
  '贴到交流群、小红书私信或邮件都可以，顺便说一下你做了什么操作。':
      'Paste it into the community group, a direct message or an email, and tell me what you were doing.',
  '错误详情': 'Error details',
  '已复制，可以粘贴发给我了': 'Copied. Paste it to me',
  '进交流群（官网扫码）': 'Community (website)',
  '发邮件': 'Email',
  'GitHub 提交': 'GitHub issue',
  '反馈这个问题': 'Report this problem',
  '遇到问题？点这里反馈': 'Something wrong? Report it here',
  '刚才出错了？点这里反馈': 'Just hit an error? Report it here',
  '点「反馈」可以一键复制诊断信息（版本、系统和运行日志），发到交流群或邮件给我，排查会快很多。':
      'Click Feedback to copy diagnostics (version, system and logs) in one step, then send them to me. It makes problems much faster to fix.',
  '现在反馈': 'Report now',
  '版本': 'Version',
  '开发版': 'Dev build',
  '分析引擎版本': 'Analysis engine version',
  '获取失败': 'Unavailable',
  '检查更新': 'Check for updates',
  '正在检查更新…': 'Checking for updates…',
  '重新检查': 'Check again',
  '当前版本': 'Current version',
  '跳过这个版本': 'Skip this version',
  '稍后': 'Later',
  '下载更新': 'Download update',
  '后台下载': 'Download in background',
  '继续下载': 'Resume download',
  '打开安装包': 'Open installer',
  '打开所在文件夹': 'Show in folder',
  '下载完成。退出 BHE，把压缩包解压后替换原来的 BHE 文件夹，再重新打开。项目保存在别的位置，不会丢。':
      'Download complete. Quit BHE, unzip the package, replace the old BHE folder and open it again. Your projects are stored elsewhere and will not be lost.',
  '下载完成。退出 BHE，打开安装包把 BHE 拖进「应用程序」替换旧版本，再重新打开。项目保存在别的位置，不会丢。':
      'Download complete. Quit BHE, open the installer, drag BHE into Applications to replace the old version and open it again. Your projects are stored elsewhere and will not be lost.',
  '现在有分析或导出在进行，等它完成再退出替换。':
      'An analysis or export is running. Wait for it to finish before quitting to replace the app.',
  '点「查看」了解更新内容': 'Click View to see what is new',
  '查看': 'View',
  '连不上更新服务器，请检查网络': 'Cannot reach the update server. Check your network.',
  '更新信息签名校验失败': 'The update information failed its signature check.',
  '更新信息格式无效': 'The update information is invalid.',
  '下载中断，请检查网络后继续':
      'The download was interrupted. Check your network and resume.',
  '安装包校验失败，请重新下载': 'The package failed its checksum. Download it again.',
  '安装更新': 'Install update',
  '安装并重启': 'Install and restart',
  '未能自动安装。可重试或打开所在文件夹手动更新。':
      'Automatic installation failed. Retry or show the package in its folder to update manually.',
  '正在准备更新，请稍候…': 'Preparing the update. Please wait…',
  '请等待当前操作结束后再安装更新':
      'Wait for the current operation to finish before installing the update.',
  '退出前保存未完成，请重试': 'Could not save before exiting. Please try again.',
  '准备更新超时，请打开所在文件夹手动更新':
      'Update preparation timed out. Show the package in its folder to update manually.',
  '此平台请手动打开安装包更新': 'Open the installer to update on this platform.',
  '请在正式发布版 BHE 中安装更新': 'Install updates from a release build of BHE.',
  '下载完成。安装更新会保存当前项目、退出 BHE 并在更新后重新打开。旧版本会保留在原文件夹旁。':
      'Download complete. Installing saves your project, closes BHE and reopens it after the update. The previous version is kept beside the app folder.',
  '视频或项目文件夹可能被移动、改名或删除。请确认它还在原来的位置，必要时到导入页重新定位视频。':
      'The video or project folder may have been moved, renamed or deleted. Check that it is still there, and relink the video on the import page if needed.',
  '请确认文件没有被其它程序占用，或者换一个有读写权限的文件夹。':
      'Make sure no other program is using the file, or choose a folder you can read and write.',
  '磁盘空间不足': 'Not enough disk space',
  '请清理磁盘空间后再试。': 'Free up some disk space and try again.',
  '每个标签各合成一个视频': 'One video per tag',
  '每人各合成一个视频（按投篮人）': 'One video per shooter',
  '每位投篮人一个 MP4': 'One MP4 per shooter',
  '按投篮人分别合成视频，文件名使用投篮人姓名。':
      'One video per shooter, named after the shooter.',
  '只导出选中的标签，每个标签一个 MP4，文件名就是标签名，放进同一个文件夹。':
      'Exports only the selected tags: one MP4 per tag, named after the tag, in one folder.',
  '含非投篮': 'Include non-shots',
  '按标签导出': 'Per-tag export',
  '拼成一个 MP4，适合直接分享': 'One MP4 in time order, ready to share',
  '每段一个文件，适合二次剪辑': 'One file per clip, for further editing',
  '每个标签一个 MP4': 'One MP4 per tag',
  '保持原视频画面': 'Keep the original frame',
  '裁成竖屏，镜头跟着球走': 'Vertical crop that follows the ball',
  '原样导出': 'Clips as they are',
  '进球前 1 秒半速 · 每球多约 1.3 秒':
      'Half speed for the last second · about +1.3 s per goal',
  '片段后重播进框瞬间 · 每球多约 1.6 秒':
      'Replays the goal moment after each clip · about +1.6 s per goal',
  '竖屏下回放沿用跟球画面，不再单独放大篮筐。':
      'In portrait, the replay keeps the follow-ball frame instead of zooming on the hoop.',
  '画面和进球效果可以任意搭配': 'Picture and goal effect can be combined freely',
  '进球效果': 'Goal effect',
  '可选，导出时作用于每个进球片段': 'Optional. Applied to each goal clip when exporting.',
  '不加效果': 'No effect',
  '每个片段原样导出。': 'Clips are exported as they are.',
  '临门慢动作': 'Slow-motion approach',
  '进球前 1 秒放慢到一半速度，球进框后正常速度。人和球都在原画面里，像电影里的慢镜头。每个进球多约 1.3 秒。':
      'Slows down to half speed for the second before the goal, then back to normal once the ball is through. Players and ball stay in the frame, like a film slow-motion shot. Adds about 1.3 s per goal.',
  '慢放特写回放': 'Slow-motion close-up replay',
  '片段播完后，重播入框前后约 0.8 秒的画面：放慢一倍，取景框住篮筐和球的飞行路线，方便看清球进没进。每个进球多约 1.6 秒。':
      'After each clip, replays about 0.8 s around the goal at half speed, framed on the hoop and the ball path so you can see whether it went in. Adds about 1.6 s per goal.',
  '比赛数据': 'Game stats',
  '按当前审核结果统计': 'Based on the current review',
  '进球（保留）': 'Made (kept)',
  '其中未审核': 'Not reviewed yet',
  '你排除的': 'Excluded by you',
  '复核判定没进': 'Rim check: missed',
  '命中率（估算）': 'Hit rate (estimate)',
  '保留的进球 ÷ 全部疑似片段。疑似片段里也有不是投篮的，没碰到篮筐的投篮也不在里面，只是粗略估算。':
      'Kept goals ÷ all suspected clips. Some suspected clips are not shots, and shots that never reach the rim are missing, so this is only a rough estimate.',
  '疑似未审核': 'Unreviewed (not counted)',
  '未进': 'Missed',
  '非投篮': 'Non-Shot',
  '手动标为非投篮的片段（移出统计、不删原片），可在此随时恢复。':
      'Clips manually marked as non-shot (excluded from stats, footage kept). Restore them here anytime.',
  '标为非投篮的片段（不算投篮、不删原视频），随时可在这里找回。':
      'Clips marked as Non-Shot (not counted as shots, original video kept). Restore them here anytime.',
  '已判未进': 'Marked as missed',
  '手动判没进': 'Marked missed',
  '系统判没进': 'System missed',
  '球没到筐': "Didn't reach rim",
  '已标为非投篮': 'Marked as Non-Shot',
  '已恢复片段': 'Clip restored',
  '判没进 → 未进': 'Marked missed → Missed',
  '标为未进': 'Mark as missed',
  '标为非投篮': 'Mark as Non-Shot',
  '标 1 分（罚球）': 'Mark 1PT (FT)',
  '标 3 分': 'Mark 3PT',
  '清除分值（回默认 2 分）': 'Clear points (default 2PT)',
  '未进片段 (X / ` / Backspace)': 'Missed shot (X / ` / Backspace)',
  '未进片段 (X / `)': 'Missed shot (X / `)',
  '系统拿不准的，需要你看一眼：可能被人挡住、离得远看不清，或者证据互相矛盾。点 ✓ 进「进球」，点 ✕ 进「未进」。':
      'Uncertain clips that need a quick look. Click ✓ for Goals, or ✕ for Missed.',
  '系统亲眼看到没进的（弹出来、偏到筐外、从侧边飞出），加上你点过 ✕ 的。默认不导出，可随时改判；未近筐自动过滤收在底部。':
      'Shots seen missing the hoop plus clips you marked ✕. Excluded from export by default; auto-filtered not-near-rim clips are folded at the bottom.',
  '系统看到没进的（弹出来、偏到筐外、从侧边飞出），加上你点过 ✕ 的。默认不导出，可随时改判；球没到筐的片段收在底部。':
      'Shots seen missing the hoop plus clips you marked ✕. Not exported by default and changeable anytime; clips that didn\'t reach the rim are folded at the bottom.',
  'C 保留 · X 未进 · Del 非投篮 · Z 跳过 · {undo} 撤销':
      'C keep · X missed · Del non-shot · Z skip · {undo} undo',
  '进球 / 疑似 / 未进 / 全部': 'Goals / Uncertain / Missed / All',
  '打开默认审疑似；判进的片段进入进球，判没进进入未进，非投篮移出统计不删原片。打标签不改变档位。导出页默认只勾进球，其他档位可以自己勾选。':
      'Review opens on Uncertain. Mark a clip as scored to move it to Goals, missed to Missed, or Non-Shot to exclude from stats without deleting footage. Tags do not change tiers.',
  '每一行是系统认为可能进球的一段。逐个看一遍，是进球就保留，没进就判未进，不是投篮可标为非投篮。':
      'Each row is a detected clip. Keep goals, mark missed shots as Missed, or mark non-shots to exclude them from stats.',
  '你判没进的': 'Missed by your review',
  '命中率': 'Hit rate',
  '进球 ÷ 有效出手（进球加没进）。还没审核的疑似片段、标为非投篮的片段和球没到筐口的片段都不计入。':
      'Goals ÷ valid attempts (goals plus misses). Unreviewed suspected clips, clips marked as non-shots and clips where the ball never reached the rim are not counted.',
  '进球 ÷ 有效出手，未审核、非投篮和球没到筐口的片段不计入':
      'Goals ÷ valid attempts. Unreviewed, non-shot and never-near-rim clips are not counted',
  '每人进球': 'Made shots per player',
  '进球时间分布': 'Made shots over time',
  '源视频找不到，请到导入页重新定位视频':
      'The source video cannot be found. Relink it on the import page.',
  '视频横竖方向已修正，篮筐和候选需要重新确认并分析':
      'The video orientation was corrected. Re-confirm the hoop and candidates, then analyse again.',
  '现在有分析或导出在进行，等它完成再安装，安装时 BHE 会被关闭。':
      'An analysis or export is running. Wait for it to finish; installing closes BHE.',
  '下载完成。安装时 BHE 会被关闭，项目会保留。第一次安装需要允许 BHE「安装未知应用」。':
      'Download complete. Installing closes BHE and keeps your projects. The first time, allow BHE to install unknown apps.',
  '偏好设置': 'Preferences',
  '帮助': 'Help',
  '反馈与版本': 'Feedback & Version',
  '主题': 'Theme',
  '跟随系统': 'System',
  '浅色': 'Light',
  '深色': 'Dark',
  '重播本页引导': 'Replay guide for this page',
  '在导入、审核或导出页可用': 'Available on Import, Review or Export',
  '查看更新状态': 'View update status',
  '最近的报错': 'Recent errors',
  '日志目录': 'Log folder',
  '复制': 'Copy',

  // ---- Full-app plain-language copy rewrite (M1 ~ M8) ----
  '本场标签': 'Game tags',
  '标签未完整导入': 'Tags did not import completely',
  '上次配置读取失败': 'Could not load previous setup',
  '配置保存失败': 'Could not save setup',
  '发现上次未完成的配置。': 'Found an unfinished setup from last time.',
  '放弃上次配置': 'Discard previous setup',
  '选择原视频': 'Choose original video',
  '先选原视频': 'Choose original video first',
  '支持 MP4、MOV、M4V、AVI、MKV。同一场比赛的多段视频可以一起选，会建成一个项目。原视频不会被修改或上传。':
      'Supports MP4, MOV, M4V, AVI, and MKV. Select multiple parts of the same game to create one project. Your original video is never modified or uploaded.',
  '视频较大，分析会久一些': 'Large video—analysis will take longer',
  '视频偏大，分析时间会比普通视频长一些': 'Fairly large video—analysis will take a bit longer',
  '默认分析全片。拖动范围手柄跳过热身、暂停或比赛结束部分，修改会自动保存。':
      'Analyzes the full video by default. Drag the handles to skip warm-ups, timeouts, or post-game footage; changes save automatically.',
  '篮筐区域': 'Hoop region',
  '设置篮筐区域': 'Set hoop region',
  '投篮区（橙色）': 'Shot area (Orange)',
  '篮网区（白色）': 'Net area (White)',
  '篮网区': 'Net area',
  '先框投篮区（橙色）': 'Frame the shot area (Orange)',
  '再框篮网区（白色）': 'Frame the net area (White)',
  '橙框包住篮筐及球飞进、落网的上下范围（比篮圈大一圈，别框进球员和地面）。自动识别不准可直接拖动，篮筐被挡就换一帧。':
      'Cover the hoop and the path above and below the rim (slightly wider than the rim, without players or the floor). Drag to adjust if auto-detection is off, or pick another frame if blocked.',
  '点「篮网区（白色）」切换到白色框，只覆盖篮圈下沿到网底的篮网摆动范围，用来判断球有没有穿网。别框进篮板、球员或地面；改动会自动保存。':
      'Switch to “Net area (White)” to frame just the net below the rim for net motion detection. Avoid the backboard, players, and floor; changes save automatically.',
  '选视频 → 定分析范围 → 设篮筐区域 → 开始分析。上面的步骤条可以点回已经完成的步骤，设置会自动保存。':
      'Choose video → Set range → Set hoop region → Start analysis. Click any completed step above to jump back; settings save automatically.',
  '点右下角的按钮开始（多段视频先保存这一段的设置，再在列表里「分析全部」）。分析在后台进行，结束后到「审核」页逐个确认片段。':
      'Click the button at the bottom right to start (for multi-part games, save this part first, then click “Analyze all”). Analysis runs in the background; review clips on the Review page when done.',
  '当前编辑白色篮网区：覆盖篮圈下方到网底，尽量不要包含篮板、球员或地面。':
      'Editing the white net area: cover from the rim down to the bottom of the net; avoid the backboard, players, and floor.',
  '当前编辑橙色投篮区：覆盖来球路线、篮圈和篮网下方的落球范围。':
      'Editing the orange shot area: cover the incoming path, the rim, and the drop zone below the net.',
  '当前能看清篮筐；如果被挡住，拖进度条换一帧就行。':
      'The hoop is clearly visible here. If blocked, drag the timeline to pick another frame.',
  '正在切换框选画面…': 'Switching frame…',
  '系统会先自动识别篮筐。橙色框住投篮区，白色框住篮网摆动范围；拖动或缩放后会自动保存。':
      'BHE detects the hoop automatically. Orange marks the shot area and white marks the net area; changes save automatically.',
  '框选画面': 'Frame',
  '选择原视频后即可框选篮筐区域。': 'Choose an original video to set the hoop region.',
  '画面暂不可用': 'Frame unavailable',
  '视频信息已读取，点重新生成画面后即可框选篮筐。':
      'Video info loaded. Regenerate the frame to mark the hoop.',
  '重新生成画面': 'Regenerate frame',
  '设好篮筐的段会按顺序分析，先完的可以直接去审核。':
      'Parts with a hoop region are analyzed in order; you can start reviewing finished parts right away.',
  '个片段': 'clips',
  '环境检查': 'Environment check',
  '预处理': 'Prep',
  '快速扫描': 'Quick scan',
  '筛选片段': 'Clip filtering',
  '精细分析': 'Detailed analysis',
  '篮筐确认': 'Rim check',
  '生成封面': 'Covers',
  '加速': 'Accel',
  '检查环境': 'Check environment',
  '准备分析画面': 'Preparing frames',
  '筛选进球片段': 'Finding shot clips',
  '篮筐逐帧确认': 'Checking hoop frame by frame',
  '整理片段': 'Organizing clips',
  '准备分析': 'Preparing analysis',
  '按每球的进球瞬间，统一设定前后各留几秒。':
      'Set how many seconds to keep before and after each shot.',
  '加入列表': 'Add to list',
  '片段备注': 'Clip note',
  '例如：补篮、擦筐、镜头遮挡': 'e.g. putback, rim bounce, blocked view',
  '点一条就播对应片段，前后都会多留几秒。':
      'Click any clip to play it, with a few extra seconds before and after the shot.',
  '找到的投篮片段': 'Detected shot clips',
  '每一行是系统认为可能进球的一段。逐个看一遍，进了点 ✓，没进点 ✕，不是投篮标「非投篮」。':
      'Each row is a possible shot. Mark goals with ✓, misses with ✕, and non-shots as Non-Shot.',
  '默认先审「疑似」：进了点 ✓，没进点 ✕，不是投篮标「非投篮」（不删原视频）。导出默认只导进球。':
      'Starts on Uncertain: ✓ for goals, ✕ for misses, or mark Non-Shot (never deletes the original video). Exports include Goals by default.',
  '想把所有片段统一加长或缩短，点这个按钮，设置每个进球「前」「后」各留几秒。只作用于当前列表里的片段（随上方筛选变化），默认不覆盖你手动调整过的片段。':
      'Adjust seconds before and after every shot in the current list (respecting filters). Manually trimmed clips are kept by default.',
  '单段预览 / 完整原视频': 'Clip preview / Full video',
  '单段预览': 'Clip preview',
  '先切到「原视频」，播放到漏掉的进球附近，再点「补漏片段」：会以当前位置作为进球时刻新建一段，在弹出的窗口里用 I / O 或拖动定好开始和结束，点「加入列表」即可。':
      'Switch to “Original video”, scrub to the missed goal, and click “Add missed shot”. Use I / O or drag handles to set start and end, then click “Add to list”.',
  '上一段': 'Previous clip',
  '下一段': 'Next clip',
  '疑似：篮网晃动不明显': 'Uncertain: subtle net motion',
  '疑似：参考画面不够，请确认': 'Uncertain: not enough reference frames, please check',
  '疑似：没看清篮网，请确认': 'Uncertain: net unclear, please check',
  '疑似：快速模式，建议看一眼': 'Uncertain: fast mode, worth a quick look',
  '疑似：画面细节不够，请确认': 'Uncertain: limited detail, please check',
  '疑似：没看清是否进筐': 'Uncertain: unclear if it went in',
  '疑似：像是进了，请确认': 'Uncertain: looks like a goal, please check',
  '疑似：系统拿不准，请确认': 'Uncertain: system is unsure, please check',
  '系统把握': 'Confidence',
  '综合球路、篮网晃动和反弹等信号得出，仅供参考。':
      'Combined from ball path, net motion, and rebound signals. For reference only.',
  '球路评分': 'Ball path score',
  '落点预判': 'Landing estimate',
  '是否进筐': 'Rim crossing',
  '初筛通过': 'Passed quick scan',
  '疑似进筐': 'Likely went in',
  '已进筐': 'Went in',
  '未进筐': 'Missed rim',
  '判断说明': 'Reasoning',
  '系统给出当前判断的主要原因。': 'Main reason for the system decision.',
  '以上指标仅供参考，以你的判断为准。':
      'These indicators are for reference only—your judgment comes first.',
  '根据球路预判是否落向篮筐中心，仅供参考。':
      'Estimates whether the ball path heads toward the center of the rim. For reference only.',
  '快速分析不会计算落点预判；切换到标准分析后才会计算。':
      'Fast analysis skips landing estimates; switch to Standard analysis to compute them.',
  '球路点太少，无法预判落点。': 'Too few ball path points to estimate landing.',
  '可能擦筐/弹出': 'Possible rim-out',
  '检测篮球撞筐后向上或向外回弹；出现反弹通常降低进球可能性。':
      'Detects upward or outward rebounds off the rim, which usually indicates a miss.',
  '在当前时间补录一段进球': 'Add a missed shot at the current time',
  '判进': 'Made',
  '拿不准': 'Unsure',
  '判进：球穿过篮网落下': 'Made: ball dropped through the net',
  '判没进：没有看到球穿过篮筐': 'Missed: ball not seen crossing the rim',
  '判没进：球不是从篮筐上方落下': 'Missed: ball did not enter from above the rim',
  '判没进：球偏离篮筐口': 'Missed: ball missed the rim opening',
  '判没进：没有看到球从网底落下': 'Missed: ball not seen leaving the net',
  '判没进：球从篮网侧面出来': 'Missed: ball exited the side of the net',
  '判没进：球在篮筐附近弹起': 'Missed: ball bounced near the rim',
  '判没进：球从篮筐前方掠过，没有进网': 'Missed: ball passed in front of the rim',
  '判没进：球落下时篮网没有动': 'Missed: net did not move as the ball dropped',
  '没看清球是否进筐，请手动确认': 'Could not clearly see if it went in—please check',
  '拿不准：没看清球是否从篮筐上方落下，请手动确认':
      'Unsure: unclear if ball entered from above—please check',
  '拿不准：没看清球是否从网底落下，请手动确认':
      'Unsure: unclear if ball exited the net—please check',
  '篮网可能没挡住球，请手动确认': 'Net may not have obscured the ball—please check',
  '拿不准：请手动确认': 'Unsure: please check manually',
  '正在加载片段和审核记录。': 'Loading clips and review history.',
  '片段读取失败，点重试即可，不用重新分析。':
      'Could not load clips. Tap Retry—no need to re-analyze.',
  '等待分析出片段': 'Waiting for clips',
  '分析完成后会显示片段。': 'Clips will appear here once analysis finishes.',
  '当前筛选下没有片段': 'No clips match this filter',
  '没找到进球片段': 'No shot clips found',
  '快速分析没找到进球（可能漏检）': 'Fast analysis found no goals (may have missed some)',
  '判为进球 (C / Enter)': 'Mark as goal (C / Enter)',
  '判为进球': 'Mark as goal',
  '显示 / 隐藏球路标注': 'Show / hide ball path overlay',
  '归属投篮人（按住 {modifier} 选第 10–18 位）':
      'Assign shooter (hold {modifier} for shooters 10–18)',
  '打/取消第 N 个标签（Shift+数字单选）': 'Toggle tag N (Shift+number for single tag)',
  '系统确认进了的球，加上你点过 ✓ 的。导出默认选这一档。':
      'Confirmed goals plus clips you marked ✓. Selected for export by default.',
  '系统拿不准、需要你看一眼的球。点 ✓ 算进球，点 ✕ 算未进。':
      'Clips that need a quick look. Tap ✓ for Goal or ✕ for Missed.',
  '系统看到没进的，加上你点过 ✕ 的。默认不导出，随时可改判。':
      'Missed shots plus clips you marked ✕. Not exported by default; changeable anytime.',
  '没看到球进筐，大多没进；怕漏掉真进球先收在底部，想看可展开。':
      'Ball was not seen going in (mostly misses). Folded at the bottom so real goals aren\'t lost—expand to review.',
  '确认重新导出？': 'Start another export?',
  '上次导出可能还在进行或已完成，请先看看输出文件夹。':
      'The previous export may still be running or already finished. Check the output folder first.',
  '确认，重新导出': 'Yes, export again',
  '上次导出状态没确认，请先检查是否还在跑':
      'Previous export status is unconfirmed—check if it is still running.',
  '导出状态读取异常，请自行确认输出文件':
      'Could not read export status—please check the output folder.',
  '导出状态保存失败，本次未开始，请重试。':
      'Could not save export status. Export did not start—please try again.',
  '导出在后台进行，你可以回审核页继续看。':
      'Export runs in the background; you can go back to Review anytime.',
  '本次按开始导出时的勾选来导出，之后的修改会在下次导出生效。':
      'This export uses the clips selected when it started. Later changes apply to the next export.',
  '勾好分类和标签就能导出；想逐段调整可去审核页。':
      'Pick categories and tags to export, or visit Review to adjust individual clips.',
  '先选导出哪些球，也可按标签筛选': 'Pick shots to export, or filter by tag',
  '旧版项目缺少校验信息，无法确认原视频是否被改动。':
      'This older project lacks verification info, so BHE cannot confirm if the original video changed.',
  '无法自动转换 HDR 色彩，导出画面可能偏亮或发灰':
      'Could not convert HDR color automatically; the exported video may look bright or washed out.',
  '原视频色彩信息不完整，HDR 画面可能偏亮':
      'Original video color info is incomplete; HDR footage may look too bright.',
  '进球前 1 秒半速慢放，进筐后恢复原速（每球多约 1.3 秒）。':
      'Slows to half speed 1s before the shot, then normal after it goes in (+~1.3s per goal).',
  '片段后重播进筐瞬间 · 每球多约 1.6 秒': 'Replays the make in close-up · +~1.6s per goal',
  '片段播完后，半速特写回放进筐瞬间（每球多约 1.6 秒）。':
      'After the clip, replays the make at half speed in close-up (+~1.6s per goal).',
  '分析服务意外退出了，请重试或重启 BHE':
      'Analysis service exited unexpectedly. Please retry or restart BHE.',
  '分析服务还没启动好，请稍等几秒再试':
      'Analysis service is still starting up. Wait a few seconds and try again.',
  '分析服务连接中断，请重试或重启 BHE':
      'Lost connection to the analysis service. Please retry or restart BHE.',
  '操作超时，请稍后重试': 'Operation timed out. Please try again.',
  '服务返回异常，请重试': 'Unexpected service response. Please try again.',
  '分析服务已关闭': 'Analysis service has stopped.',
  '当前项目还没选视频，请先去导入页选择':
      'No video selected for this project yet. Choose one on the Import page.',
  '缺少内置分析组件，请重新安装 BHE；仍不行请点「反馈」发给我们。':
      'Built-in analysis components are missing. Reinstall BHE, or click “Feedback” to report this.',
  '缺少投篮人识别组件，请重新安装完整版 BHE 后再试。':
      'Shooter identification components are missing. Reinstall the full version of BHE and try again.',
  '分析组件不完整，请重装最新版 BHE；仍不行请点「反馈」发给我们。':
      'Analysis components are incomplete. Reinstall the latest BHE, or click “Feedback” to report this.',
  '分析服务无法启动。请先安装微软 VC++ 运行库并重启电脑；仍不行请点「反馈」把诊断信息发给我们。':
      'Analysis service could not start. Install Microsoft VC++ Redistributable and restart your PC, or send diagnostics via “Feedback”.',
  '分析服务无法启动。请重装最新版 BHE；仍不行请点「反馈」把诊断信息发给我们。':
      'Analysis service could not start. Reinstall the latest BHE, or send diagnostics via “Feedback”.',
  '有其他分析或导出正在跑，请等它结束再试':
      'Another analysis or export is running. Wait for it to finish and try again.',
  '请先框好篮筐再开始分析': 'Mark the hoop region before starting analysis.',
  '分析完了但没检测到篮球，请把橙框拉大些或检查画面':
      'Analysis finished, but no basketball was detected. Try expanding the orange box or checking the video.',
  '无法读取这个视频，请确认文件没损坏':
      'Could not read this video. Check that the file is not corrupted.',
  '项目文件已损坏，无法打开': 'This project file is damaged and cannot be opened.',
  '保存路径太长（超过 Windows 限制），请选更靠外层的文件夹或改短文件名':
      'Save path is too long for Windows. Choose a shallower folder or shorten the file name.',
  '该时间段画面异常，无法合并，请微调起止时间或重导原视频':
      'Video timing in this range cannot be merged. Adjust the clip range slightly or re-export the original video.',
  '合并后的视频校验失败，请重试或改用单独导出':
      'Merged video check failed. Retry or export clips separately.',
  '上次导出记录已过期，请重新导出': 'Previous export record expired. Please export again.',
  '片段列表已更新，请重新确认导出范围':
      'Clip list updated. Confirm your export selection again.',
  '选中的视频和之前不是同一段，已清空旧片段和篮筐框选，请重新设置后再分析。':
      'The selected video does not match the previous one. Old clips and hoop regions were cleared—set up and analyze again.',
  '无法打开文件夹，请复制路径手动打开':
      'Could not open folder. Copy the path and open it manually.',
  '自动更新失败，请打开所在文件夹手动安装':
      'Automatic update failed. Open the folder and install manually.',
  '全程本机处理，原视频不会上传': 'Runs locally—your original video is never uploaded',
  '更新文件校验未通过，请稍后重试': 'Update verification failed. Please try again later.',
  '安装包下载不完整，请重新下载':
      'Installer download is incomplete. Please download it again.',
  '上一个文件窗口还没关，请先关掉再试。':
      'The previous file dialog is still open. Close it first and try again.',
  '已下载好。退出 BHE 后打开安装包，把 BHE 拖进「应用程序」覆盖安装即可，已有项目不会丢。':
      'Downloaded. Quit BHE, open the installer, and drag BHE into Applications to replace it. Your projects will stay safe.',
  '标准（推荐）': 'Standard (Recommended)',
  '速度与准确度均衡，适合大多数比赛': 'Balanced speed and accuracy for most games',
  '画面细节更清楚，耗时更长更费电': 'Sharper detail, takes longer and uses more battery',
  '拖动可调整顺序': 'Drag to reorder',
  '分组内不能有重名标签': 'Duplicate tag names are not allowed in a group',
  '还没有分组。把当前标签存成一组，以后新项目可一键导入。':
      'No groups yet. Save your current tags as a group to reuse in future projects.',
  '只勾选本次用到的标签，不会改动原分组。':
      'Check only the tags needed for this game. The original group stays unchanged.',
  '这组还没有标签': 'This group has no tags yet',
  '已有标签会保留，选择分组只会追加。':
      'Existing tags are kept; choosing a group only adds new ones.',
  '还没有标签': 'No tags yet',
  '已有同名标签': 'A tag with this name already exists',
  '已按标签和篮筐复核筛选': 'Filtered by tags and rim check',
  '已按标签筛选': 'Filtered by tags',
  '选择标签': 'Choose tags',
  '系统判断依据': 'System reasoning',
  '进筐评分': 'Rim crossing score',
  '系统判断': 'System verdict',
  '球路点数': 'Ball path points',
  '绿色：进筐位置': 'Green: rim crossing point',
  '橙色：球路与位置': 'Orange: ball path and position',
  '系统判断仅供参考，是否算进球由你决定。':
      'System verdicts are for reference only—you decide what counts as a goal.',
  '片段数': 'Clips',
  '上一次导出可能还没完全结束，请先点「检查状态」确认。':
      'The previous export may still be finishing. Tap “Check status” to confirm.',
  '上次分析还没完全停下，请先点「检查状态」确认。':
      'The previous analysis may still be stopping. Tap “Check status” to confirm.',
  '上次任务还没完全停下，请先点「检查状态」确认。':
      'The previous task may still be stopping. Tap “Check status” to confirm.',
  '上次分析已中断，可以重新开始。': 'Previous analysis was interrupted. You can start again.',
  '上次分析还没完全停下，请先确认停止后再导出。':
      'Previous analysis has not fully stopped yet. Confirm it has stopped before exporting.',
  '当前设备暂不支持本地分析，请升级或重装应用。':
      'Local analysis is not supported on this device. Update or reinstall the app.',
  '当前设备暂不支持导出，请重装应用后重试。':
      'Export is not supported on this device. Reinstall the app and try again.',
  '当前设备暂不支持保存到相册，请重装应用后重试。':
      'Saving to Photos is not supported on this device. Reinstall the app and try again.',
  '项目包已损坏或不完整，无法导入。':
      'Project package is damaged or incomplete and cannot be imported.',
  '每个标签各导一个视频（不选标签则按全部标签分别导出）':
      'One video per tag (exports all tags separately if none are selected)',
  '橙框内是要留下的竖屏画面（输出 1080×1920）。':
      'Everything inside the orange frame is kept for portrait output (1080×1920).',
  '竖屏需重新生成画面，耗时费电，建议插电并保持亮屏；1080p 原视频裁切后会略微变糊。':
      'Portrait export re-renders frames and uses more battery. Plug in and keep the screen on; cropped 1080p footage may look slightly softer.',
  '将转为普通色彩导出，颜色会比原视频略淡':
      'Exported in standard color; tones may look slightly flatter than the original.',
  '切换上一段 / 下一段': 'Switch to previous / next clip',
  '判定后自动跳到下一段': 'Automatically move to next clip after review',
  '还没有片段': 'No clips yet',
  '分析没有找到片段，也可以手动补一个片段。':
      'No clips were found. You can still add one manually.',
  '文件选择器还没关掉，请稍等几秒或重启 App 再试。':
      'The file picker is still open. Wait a few seconds or restart the app and try again.',
  '手机不支持这个视频格式，建议先转成普通 MP4 再导入。':
      'This phone does not support this video format. Convert it to a standard MP4 and try again.',
  '会删除这个项目和里面的导出文件，不会删相册里的原视频。':
      'Deletes this project and its exported files. The original video in your library will not be deleted.',
  '离开导入页时未能保存这次改动': 'Could not save changes when leaving the Import page',
  '编辑': 'Edit',
};


String? _translateDynamicZhHant(
  String source,
  String Function(String) translate,
) {
  final mergeTiming = RegExp(
    r'^「(.+)」在 (\S+) 秒的视频时间戳无法用于合并。请选择有画面的时间段，或从原设备重新导出该视频后再试。$',
  ).firstMatch(source);
  if (mergeTiming != null) {
    return '「${mergeTiming[1]}」在 ${mergeTiming[2]} 秒的影片時間戳無法用於合併。請選擇有畫面的時間段，或從原裝置重新匯出該影片後再試。';
  }
  final mobileReviewProgress = RegExp(
    r'^疑似剩 (\d+) · 已审 (\d+)$',
  ).firstMatch(source);
  if (mobileReviewProgress != null) {
    return '疑似剩 ${mobileReviewProgress[1]} · 已審 ${mobileReviewProgress[2]}';
  }
  final groupedExport = RegExp(
    r'^将导出 (\d+) 个视频 · 共 (\d+) 段$',
  ).firstMatch(source);
  if (groupedExport != null) {
    return '將匯出 ${groupedExport[1]} 個影片 · 共 ${groupedExport[2]} 段';
  }
  final willExpP = RegExp(r'^将导出 (\d+) 个竖屏视频$').firstMatch(source);
  if (willExpP != null) return '將匯出 ${willExpP[1]} 個直式影片';
  final doneExpP = RegExp(r'^已导出 (\d+) 个竖屏视频$').firstMatch(source);
  if (doneExpP != null) return '已匯出 ${doneExpP[1]} 個直式影片';
  final noBall = RegExp(r'^(\d+) 段没找到球，画面可能不准$').firstMatch(source);
  if (noBall != null) return '${noBall[1]} 段沒找到球，畫面可能不準';
  final failClip = RegExp(r'^第 (\d+) 段没导出成功，已停下$').firstMatch(source);
  if (failClip != null) return '第 ${failClip[1]} 段沒匯出成功，已停下';
  final likelyMiss = RegExp(r'^很可能没进 (\d+)$').firstMatch(source);
  if (likelyMiss != null) return '很可能沒進 ${likelyMiss[1]}';
  final maybeMiss = RegExp(r'^可能没进 (\d+) 段$').firstMatch(source);
  if (maybeMiss != null) return '可能沒進 ${maybeMiss[1]} 段';
  final folded = RegExp(r'^看折叠的 (\d+)$').firstMatch(source);
  if (folded != null) return '看摺疊的 ${folded[1]}';
  final markMissQ = RegExp(r'^把 (\d+) 段标为没进？$').firstMatch(source);
  if (markMissQ != null) return '把 ${markMissQ[1]} 段標為沒進？';
  final markMissBatch = RegExp(
    r'^把这 (\d+) 段还没审的片段都标为未进？可随时撤销。$',
  ).firstMatch(source);
  if (markMissBatch != null) {
    return '把這 ${markMissBatch[1]} 段還沒審的片段都標為未進？可隨時復原。';
  }
  final markNonShotBatch = RegExp(
    r'^仅将这 (\d+) 段尚未标定的片段标为非投篮？可随时撤销。$',
  ).firstMatch(source);
  if (markNonShotBatch != null) {
    return '僅將這 ${markNonShotBatch[1]} 段尚未標定的片段標為非投籃？可隨時復原。';
  }
  final markedMiss = RegExp(r'^(\d+) 段已标为没进，点左下角可撤销$').firstMatch(source);
  if (markedMiss != null) return '${markedMiss[1]} 段已標為沒進，點左下角可復原';
  final expGoals = RegExp(r'^导出 (\d+) 段进球$').firstMatch(source);
  if (expGoals != null) return '匯出 ${expGoals[1]} 段進球';
  final revSus = RegExp(r'^去审 (\d+) 段疑似$').firstMatch(source);
  if (revSus != null) return '去審 ${revSus[1]} 段疑似';
  final viewClips = RegExp(r'^看 (\d+) 段$').firstMatch(source);
  if (viewClips != null) return '看 ${viewClips[1]} 段';
  final expClips = RegExp(r'^将导出 (\d+) 段$').firstMatch(source);
  if (expClips != null) return '將匯出 ${expClips[1]} 段';
  final subLikely = RegExp(r'^其中很可能没进 (\d+)$').firstMatch(source);
  if (subLikely != null) return '其中很可能沒進 ${subLikely[1]}';
  final subMaybe = RegExp(r'^其中可能没进 (\d+) 段$').firstMatch(source);
  if (subMaybe != null) return '其中可能沒進 ${subMaybe[1]} 段';
  final untaggedSkip = RegExp(r'^没标签的 (\d+) 段不导出$').firstMatch(source);
  if (untaggedSkip != null) return '沒標籤的 ${untaggedSkip[1]} 段不匯出';
  final goalsCount = RegExp(r'^进球 (\d+)$').firstMatch(source);
  if (goalsCount != null) return '進球 ${goalsCount[1]}';
  final suspectCount = RegExp(r'^疑似 (\d+)$').firstMatch(source);
  if (suspectCount != null) return '疑似 ${suspectCount[1]}';
  final exclCount = RegExp(r'^排除 (\d+)$').firstMatch(source);
  if (exclCount != null) return '排除 ${exclCount[1]}';
  final missCount = RegExp(r'^未进 (\d+)$').firstMatch(source);
  if (missCount != null) return '未進 ${missCount[1]}';
  final tierExport = RegExp(r'^将导出 (\d+) 段 · (.+)$').firstMatch(source);
  if (tierExport != null) {
    return '將匯出 ${tierExport.group(1)} 段 · ${translate(tierExport.group(2)!)}';
  }
  final tierInspect = RegExp(r'^去审核页看这 (\d+) 段 →$').firstMatch(source);
  if (tierInspect != null) {
    return '去審核頁看這 ${tierInspect.group(1)} 段 →';
  }
  final likelyMissCount = RegExp(r'^可能没进 (\d+) · 没看到球穿过篮筐$').firstMatch(source);
  if (likelyMissCount != null) {
    return '可能沒進 ${likelyMissCount.group(1)} · 沒看到球穿過籃框';
  }
  final likelyMissCountNew = RegExp(
    r'^可能没进 (\d+) 段 · 没看到进筐$',
  ).firstMatch(source);
  if (likelyMissCountNew != null) {
    return '可能沒進 ${likelyMissCountNew.group(1)} 段 · 沒看到進框';
  }
  final suspectProgress = RegExp(
    r'^疑似 (\d+) 段 · 已审 (\d+)（判进 (\d+) · 判没进 (\d+)） · 剩 (\d+)$',
  ).firstMatch(source);
  if (suspectProgress != null) {
    return '疑似 ${suspectProgress.group(1)} 段 · 已審 ${suspectProgress.group(2)}（判進 ${suspectProgress.group(3)} · 判沒進 ${suspectProgress.group(4)}） · 剩 ${suspectProgress.group(5)}';
  }
  final suspectProgressCompact = RegExp(
    r'^疑似 (\d+) 段 · 已审 (\d+)（进 (\d+) / 没进 (\d+)）· 剩 (\d+)$',
  ).firstMatch(source);
  if (suspectProgressCompact != null) {
    return '疑似 ${suspectProgressCompact.group(1)} 段 · 已審 ${suspectProgressCompact.group(2)}（進 ${suspectProgressCompact.group(3)} / 沒進 ${suspectProgressCompact.group(4)}）· 剩 ${suspectProgressCompact.group(5)}';
  }
  final exportFilterBanner = RegExp(
    r'^导出筛选中：(.+)（(\d+) 段）$',
  ).firstMatch(source);
  if (exportFilterBanner != null) {
    return '匯出篩選中：${translate(exportFilterBanner.group(1)!)}（${exportFilterBanner.group(2)} 段）';
  }
  final tagPlus = RegExp(r'^标签 \+(\d+)$').firstMatch(source);
  if (tagPlus != null) return '標籤 +${tagPlus.group(1)}';
  final storage = RegExp(r'^手机空间不足，还需要约 ([0-9.]+) GB。$').firstMatch(source);
  if (storage != null) {
    return '手機空間不足，還需要約 ${storage.group(1)} GB。';
  }
  final missingOpened = RegExp(
    r'^第 ([\d、]+) 段的原视频找不到，请在导入页重新定位$',
  ).firstMatch(source);
  if (missingOpened != null) {
    return '第 ${missingOpened.group(1)} 段的原影片找不到，請在匯入頁重新定位';
  }
  final missingSkipped = RegExp(
    r'^第 ([\d、]+) 段的原视频找不到，已跳过；请在导入页重新定位后再分析$',
  ).firstMatch(source);
  if (missingSkipped != null) {
    return '第 ${missingSkipped.group(1)} 段的原影片找不到，已略過；請在匯入頁重新定位後再分析';
  }
  final volumePercent = RegExp(r'^音量 (\d+)%$').firstMatch(source);
  if (volumePercent != null) return '音量 ${volumePercent.group(1)}%';
  final exportElapsed = RegExp(r'^已用 (\d+:\d+(?::\d+)?)$').firstMatch(source);
  if (exportElapsed != null) return '已用 ${exportElapsed.group(1)}';
  final savedPath = RegExp(
    r'^项目(可能)?保存在：([\s\S]+)，可在首页「打开项目」选择该文件夹。$',
  ).firstMatch(source);
  if (savedPath != null) {
    final prefix = savedPath.group(1) == null ? '專案儲存在' : '專案可能儲存在';
    return '$prefix：${savedPath.group(2)}，可在首頁「打開專案」選擇該資料夾。';
  }
  final historyMore = RegExp(r'^查看全部 (\d+) 条$').firstMatch(source);
  if (historyMore != null) return '查看全部 ${historyMore.group(1)} 條';
  final labelBatch = RegExp(r'^已完成 (\d+)/(\d+) 个标签$').firstMatch(source);
  if (labelBatch != null) {
    return '已完成 ${labelBatch.group(1)}/${labelBatch.group(2)} 個標籤';
  }
  final labelProgress = RegExp(r'^正在合成标签 (\d+)/(\d+)：(.+)$').firstMatch(source);
  if (labelProgress != null) {
    return '正在合成標籤 ${labelProgress.group(1)}/${labelProgress.group(2)}：${labelProgress.group(3) == '未标记' ? '未標記' : labelProgress.group(3)}';
  }
  final mobileFormat = RegExp(r'^这个视频的格式（(.+)）手机无法处理。$').firstMatch(source);
  if (mobileFormat != null) {
    return '這個影片的格式（${mobileFormat.group(1)}）手機無法處理。';
  }
  final mobileFormatNew = RegExp(
    r'^手机不支持这个视频格式（(.+)），建议先转成普通 MP4 再导入。$',
  ).firstMatch(source);
  if (mobileFormatNew != null) {
    return '手機不支援這個影片格式（${mobileFormatNew.group(1)}），建議先轉成普通 MP4 再匯入。';
  }
  final mediaReadinessTimeout = RegExp(
    r'^视频读取超时（已等 (\d+) 秒）。如果视频在网盘或共享文件夹里，请检查网络后点「重新加载视频」。$',
  ).firstMatch(source);
  if (mediaReadinessTimeout != null) {
    return '影片讀取逾時（已等 ${mediaReadinessTimeout.group(1)} 秒）。如果影片在雲端硬碟或共享資料夾裡，請檢查網路後點「重新載入影片」。';
  }
  final gameStatsSummary = RegExp(
    r'^保留 (\d+) 个(?: · 命中率估算 (\d+)%)?$',
  ).firstMatch(source);
  if (gameStatsSummary != null) {
    final rate = gameStatsSummary.group(2);
    return rate == null
        ? '保留 ${gameStatsSummary.group(1)} 個'
        : '保留 ${gameStatsSummary.group(1)} 個 · 命中率估算 $rate%';
  }
  final untaggedReminder = RegExp(r'^还有 (\d+) 个片段未标标签$').firstMatch(source);
  if (untaggedReminder != null) {
    return '還有 ${untaggedReminder.group(1)} 個片段未標標籤';
  }
  final historyPartial = RegExp(r'^部分完成 (\d+)/(\d+)$').firstMatch(source);
  if (historyPartial != null) {
    return '部分完成 ${historyPartial.group(1)}/${historyPartial.group(2)}';
  }
  final historyDone = RegExp(r'^全部完成 (\d+)$').firstMatch(source);
  if (historyDone != null) return '全部完成 ${historyDone.group(1)}';
  final excludedSplit = RegExp(r'^手动 (\d+) · 复核 (\d+)$').firstMatch(source);
  if (excludedSplit != null) {
    return '手動 ${excludedSplit.group(1)} · 復核 ${excludedSplit.group(2)}';
  }
  final reducedClips = RegExp(r'^合并后减少了 (\d+) 个片段$').firstMatch(source);
  if (reducedClips != null) {
    return '合併後減少了 ${reducedClips.group(1)} 個片段';
  }
  final mergedOverlap = RegExp(r'^有 (\d+) 个重叠片段已合并为一段$').firstMatch(source);
  if (mergedOverlap != null) {
    return '有 ${mergedOverlap.group(1)} 個重疊片段已合併為一段';
  }
  final minutes = RegExp(r'^(?:第 (\d+) 段 )?(\d+)–(\d+) 分钟$').firstMatch(source);
  if (minutes != null) {
    final range = '${minutes.group(2)}–${minutes.group(3)} 分鐘';
    return minutes.group(1) == null ? range : '第 ${minutes.group(1)} 段 $range';
  }
  final missingFile = RegExp(r'^找不到文件或文件夹：(.+)$').firstMatch(source);
  if (missingFile != null) {
    return '找不到檔案或資料夾：${missingFile.group(1)}';
  }
  final accessDenied = RegExp(r'^没有权限访问：(.+)$').firstMatch(source);
  if (accessDenied != null) return '沒有權限存取：${accessDenied.group(1)}';
  final newVersion = RegExp(r'^(发现新版本|新版本) v(.+)$').firstMatch(source);
  if (newVersion != null) {
    return '${newVersion.group(1) == '发现新版本' ? '發現新版本' : '新版本'} v${newVersion.group(2)}';
  }
  final latest = RegExp(r'^已经是最新版本（v(.+)）$').firstMatch(source);
  if (latest != null) return '已經是最新版本（v${latest.group(1)}）';
  final downloaded = RegExp(r'^已下载 (\d+) / (\d+) MB$').firstMatch(source);
  if (downloaded != null) {
    return '已下載 ${downloaded.group(1)} / ${downloaded.group(2)} MB';
  }
  final httpFailure = RegExp(
    r'^(获取更新信息失败|下载失败)（HTTP (\d+)）$',
  ).firstMatch(source);
  if (httpFailure != null) {
    return '${httpFailure.group(1) == '下载失败' ? '下載失敗' : '取得更新資訊失敗'}（HTTP ${httpFailure.group(2)}）';
  }
  final updateServiceFailure = RegExp(
    r'^连不上更新服务（状态码 (\d+)），请稍后再试$',
  ).firstMatch(source);
  if (updateServiceFailure != null) {
    return '連不上更新服務（狀態碼 ${updateServiceFailure.group(1)}），請稍後再試';
  }
  final downloadStatusFailure = RegExp(
    r'^下载失败（状态码 (\d+)），请稍后再试$',
  ).firstMatch(source);
  if (downloadStatusFailure != null) {
    return '下載失敗（狀態碼 ${downloadStatusFailure.group(1)}），請稍後再試';
  }
  final outLocFail = RegExp(r'^选择输出位置失败：(.+)$').firstMatch(source);
  if (outLocFail != null) return '選擇輸出位置失敗：${outLocFail[1]}';
  final portraitStep = RegExp(r'^第 (\d+) / (\d+) 段$').firstMatch(source);
  if (portraitStep != null) {
    return '第 ${portraitStep.group(1)} / ${portraitStep.group(2)} 段';
  }
  final segment = RegExp(r'^第 (\d+) 段$').firstMatch(source);
  if (segment != null) return '第 ${segment.group(1)} 段';
  final partCount = RegExp(r'^共 (\d+) 段$').firstMatch(source);
  if (partCount != null) return '共 ${partCount.group(1)} 段';
  final segmentDone = RegExp(r'^第 (\d+) 段分析完成$').firstMatch(source);
  if (segmentDone != null) return '第 ${segmentDone.group(1)} 段分析完成';
  final segmentStart = RegExp(r'^正在启动第 (\d+) 段分析…$').firstMatch(source);
  if (segmentStart != null) return '正在啟動第 ${segmentStart.group(1)} 段分析…';
  final adding = RegExp(r'^正在添加第 (\d+)/(\d+) 段视频…$').firstMatch(source);
  if (adding != null) {
    return '正在加入第 ${adding.group(1)}/${adding.group(2)} 段影片…';
  }
  final added = RegExp(r'^已添加 (\d+) 段视频$').firstMatch(source);
  if (added != null) return '已加入 ${added.group(1)} 段影片';
  final allCandidates = RegExp(r'^全部 (\d+) 个(?:候选)?片段$').firstMatch(source);
  if (allCandidates != null) {
    return '全部 ${allCandidates.group(1)} 個${source.contains('候选') ? '候選' : ''}片段';
  }
  final reviewProgress = RegExp(r'^已审核 (\d+) / (\d+)$').firstMatch(source);
  if (reviewProgress != null) {
    return '已審核 ${reviewProgress.group(1)} / ${reviewProgress.group(2)}';
  }
  final shownCandidates = RegExp(r'^显示 (\d+) / (\d+)$').firstMatch(source);
  if (shownCandidates != null) {
    return '顯示 ${shownCandidates.group(1)} / ${shownCandidates.group(2)}';
  }
  final filteredCandidates = RegExp(
    r'^当前筛选的 (\d+) 个(?:候选)?片段$',
  ).firstMatch(source);
  if (filteredCandidates != null) {
    return '目前篩選的 ${filteredCandidates.group(1)} 個${source.contains('候选') ? '候選' : ''}片段';
  }
  final overwriteFiltered = RegExp(
    r'^将覆盖筛选出的 (\d+) 个片段，其中 (\d+) 个曾手动调整。$',
  ).firstMatch(source);
  if (overwriteFiltered != null) {
    return '將覆蓋篩選出的 ${overwriteFiltered.group(1)} 個片段，其中 ${overwriteFiltered.group(2)} 個曾手動調整。';
  }
  final candidateCount = RegExp(r'^候选 (\d+)$').firstMatch(source);
  if (candidateCount != null) return '候選 ${candidateCount.group(1)}';
  final applyToClips = RegExp(r'^应用到 (\d+) 个片段$').firstMatch(source);
  if (applyToClips != null) return '套用到 ${applyToClips.group(1)} 個片段';
  final batchRangeSummary = RegExp(
    r'^将更新 (\d+) 个片段，保留 (\d+) 个手动调整片段。$',
  ).firstMatch(source);
  if (batchRangeSummary != null) {
    return '將更新 ${batchRangeSummary.group(1)} 個片段，保留 ${batchRangeSummary.group(2)} 個手動調整片段。';
  }
  final skippedBatchRange = RegExp(
    r'^已更新片段时长，(\d+) 个片段靠近视频结尾未调整$',
  ).firstMatch(source);
  if (skippedBatchRange != null) {
    return '已更新片段時長，${skippedBatchRange.group(1)} 個片段靠近影片結尾未調整';
  }
  final overwriteBatchRangeSummary = RegExp(
    r'^将覆盖全部 (\d+) 个片段，其中 (\d+) 个曾手动调整。$',
  ).firstMatch(source);
  if (overwriteBatchRangeSummary != null) {
    return '將覆蓋全部 ${overwriteBatchRangeSummary.group(1)} 個片段，其中 ${overwriteBatchRangeSummary.group(2)} 個曾手動調整。';
  }
  final itemCount = RegExp(r'^(\d+) 个$').firstMatch(source);
  if (itemCount != null) return '${itemCount.group(1)} 個';
  final reviewCount = RegExp(r'^审核 (\d+)/(\d+)$').firstMatch(source);
  if (reviewCount != null) {
    return '審核 ${reviewCount.group(1)}/${reviewCount.group(2)}';
  }
  final includedCount = RegExp(r'^(?:已选|保留) (\d+) / (\d+)$').firstMatch(source);
  if (includedCount != null) {
    return '${source.startsWith('已选') ? '已選' : '保留'} ${includedCount.group(1)} / ${includedCount.group(2)}';
  }
  final exportCount = RegExp(r'^导出 (\d+) 个片段$').firstMatch(source);
  if (exportCount != null) return '匯出 ${exportCount.group(1)} 個片段';
  final exported = RegExp(r'^已导出 (\d+) 个片段$').firstMatch(source);
  if (exported != null) return '已匯出 ${exported.group(1)} 個片段';
  final deleteCurrent = RegExp(r'^“(.+)”及其审核记录会从本机移除。$').firstMatch(source);
  if (deleteCurrent != null) {
    return '「${deleteCurrent.group(1)}」及其審核記錄會從本機移除。';
  }
  final deletePlayer = RegExp(
    r'^删除“(.+)”后，用到这个标签的候选只去掉这个标签，其他标签不变。$',
  ).firstMatch(source);
  if (deletePlayer != null) {
    return '刪除「${deletePlayer.group(1)}」後，用到這個標籤的候選只去掉這個標籤，其他標籤不變。';
  }
  final deleteTagNew = RegExp(
    r'^删除「(.+)」只会从片段上移除该标签，其他标签不变。$',
  ).firstMatch(source);
  if (deleteTagNew != null) {
    return '刪除「${deleteTagNew.group(1)}」只會從片段上移除該標籤，其他標籤不變。';
  }
  final exportPlayer = RegExp(r'^导出 (.+) 的片段$').firstMatch(source);
  if (exportPlayer != null) return '匯出 ${exportPlayer.group(1)} 的片段';
  final mergePlayer = RegExp(r'^合并导出 (.+) 的片段$').firstMatch(source);
  if (mergePlayer != null) return '合併匯出 ${mergePlayer.group(1)} 的片段';
  final currentPlayer = RegExp(r'^球员：(.+)$').firstMatch(source);
  if (currentPlayer != null) return '球員：${currentPlayer.group(1)}';
  final currentTags = RegExp(r'^标签：(.+)$').firstMatch(source);
  if (currentTags != null) return '標籤：${currentTags.group(1)}';
  final pointCount = RegExp(r'^轨迹点 (\d+) 个$').firstMatch(source);
  if (pointCount != null) return '軌跡點 ${pointCount.group(1)} 個';
  final seconds = RegExp(r'^(\d+(?:\.\d+)?) 秒$').firstMatch(source);
  if (seconds != null) return '${seconds.group(1)} 秒';
  final savingPhoto = RegExp(r'^正在保存到相册 (\d+)/(\d+)$').firstMatch(source);
  if (savingPhoto != null) {
    return '正在儲存到相簿 ${savingPhoto.group(1)}/${savingPhoto.group(2)}';
  }
  final savedPhotos = RegExp(r'^已保存 (\d+) 个片段到相册$').firstMatch(source);
  if (savedPhotos != null) {
    return '已儲存 ${savedPhotos.group(1)} 個片段到相簿';
  }
  final decodeIncomplete = RegExp(r'^视频解码不完整 (\d+)/(\d+)$').firstMatch(source);
  if (decodeIncomplete != null) {
    return '影片解碼不完整 ${decodeIncomplete.group(1)}/${decodeIncomplete.group(2)}';
  }
  final exportingRange = RegExp(r'^正在导出 (\d+)-(\d+)/(\d+)$').firstMatch(source);
  if (exportingRange != null) {
    return '正在匯出 ${exportingRange.group(1)}-${exportingRange.group(2)}/${exportingRange.group(3)}';
  }
  final exportedRange = RegExp(r'^已导出 (\d+)/(\d+)$').firstMatch(source);
  if (exportedRange != null) {
    return '已匯出 ${exportedRange.group(1)}/${exportedRange.group(2)}';
  }
  final heavyImport = RegExp(
    r'^(.+)。若只是想减少等待，建议先压缩为 1080p MP4 再导入；分析期间不要关闭应用。$',
  ).firstMatch(source);
  if (heavyImport != null) {
    return '${_localizeVideoLabelZhHant(heavyImport.group(1)!)}。若只是想減少等待，建議先壓縮為 1080p MP4 再匯入；分析期間不要關閉應用。';
  }
  final heavyImportNew = RegExp(
    r'^(.+)。想更快可先转成 1080p MP4 再导入；分析期间不要关闭应用。$',
  ).firstMatch(source);
  if (heavyImportNew != null) {
    return '${_localizeVideoLabelZhHant(heavyImportNew.group(1)!)}。想更快可先轉成 1080p MP4 再匯入；分析期間不要關閉應用。';
  }
  final elevatedImport = RegExp(
    r'^(.+)。建议保持电源和磁盘空间充足，想加快速度可先压缩后导入。$',
  ).firstMatch(source);
  if (elevatedImport != null) {
    return '${_localizeVideoLabelZhHant(elevatedImport.group(1)!)}。建議保持電源和磁碟空間充足，想加快速度可先壓縮後匯入。';
  }
  final elevatedImportNew = RegExp(
    r'^(.+)。建议保持电源和磁盘空间充足，想更快可先转成 1080p 再导入。$',
  ).firstMatch(source);
  if (elevatedImportNew != null) {
    return '${_localizeVideoLabelZhHant(elevatedImportNew.group(1)!)}。建議保持電源和磁碟空間充足，想更快可先轉成 1080p 再匯入。';
  }
  if (source == '分析会在本地进行，耗时主要取决于视频时长、分辨率和文件码率。') {
    return '分析會在本機進行，耗時主要取決於影片時長、解析度和檔案位元率。';
  }
  if (source == '全程本机分析，耗时取决于视频时长和清晰度。') {
    return '全程本機分析，耗時取決於影片時長和清晰度。';
  }
  final exportSummary = RegExp(
    r'^(合并导出|分别导出|按标签导出|按投篮人导出) · (\d+) 个片段$',
  ).firstMatch(source);
  if (exportSummary != null) {
    final mode = switch (exportSummary.group(1)) {
      '合并导出' => '合併匯出',
      '按投篮人导出' => '按投籃人匯出',
      '按标签导出' => '按標籤匯出',
      _ => '分別匯出',
    };
    return '$mode · ${exportSummary.group(2)} 個片段';
  }
  final exportProcessing = RegExp(r'^(?:(.+) · )?处理 (.+)$').firstMatch(source);
  if (exportProcessing != null) {
    final prefix = exportProcessing.group(1);
    final detail = '處理 ${_zhHantDuration(exportProcessing.group(2)!)}';
    return prefix == null ? detail : '$prefix · $detail';
  }
  final processing = RegExp(r'^处理 (.+)$').firstMatch(source);
  if (processing != null) {
    return '處理 ${_zhHantDuration(processing.group(1)!)}';
  }
  final applyConfig = RegExp(
    r'^当前已有 (\d+) 个候选片段。应用后会按新配置重新生成候选，原始视频不会被删除。$',
  ).firstMatch(source);
  if (applyConfig != null) {
    return '目前已有 ${applyConfig.group(1)} 個候選片段。套用後會按新設定重新產生候選，原始影片不會被刪除。';
  }
  final applyConfigNew = RegExp(
    r'^当前已有 (\d+) 个片段。重新分析后会替换现有结果，原视频不变。$',
  ).firstMatch(source);
  if (applyConfigNew != null) {
    return '目前已有 ${applyConfigNew.group(1)} 個片段。重新分析後會替換現有結果，原影片不變。';
  }
  final clipRange = RegExp(r'^片段 (.+) - (.+) · 时长 (.+)$').firstMatch(source);
  if (clipRange != null) {
    return '片段 ${clipRange.group(1)} - ${clipRange.group(2)} · 時長 ${_zhHantDuration(clipRange.group(3)!)}';
  }
  final candidateAria = RegExp(
    r'^候选 (\d+)，(.+)，(已排除|自动排除|已保留)$',
  ).firstMatch(source);
  if (candidateAria != null) {
    final status = switch (candidateAria.group(3)) {
      '已排除' => '已排除',
      '自动排除' => '自動排除',
      _ => '已保留',
    };
    return '候選 ${candidateAria.group(1)}，${candidateAria.group(2)}，$status';
  }
  final clipAria = RegExp(
    r'^片段 (\d+)，(.+)，(系统判未进|已判未进|已判进球)$',
  ).firstMatch(source);
  if (clipAria != null) {
    final status = switch (clipAria.group(3)) {
      '系统判未进' => '系統判未進',
      '已判未进' => '已判未進',
      _ => '已判進球',
    };
    return '片段 ${clipAria.group(1)}，${clipAria.group(2)}，$status';
  }
  final candidateAt = RegExp(r'^候选 (.+)$').firstMatch(source);
  if (candidateAt != null) return '候選 ${candidateAt.group(1)}';
  final clipAt = RegExp(r'^片段 (\d+:\d+(?::\d+)?)$').firstMatch(source);
  if (clipAt != null) return '片段 ${clipAt.group(1)}';
  final duration = RegExp(r'^时长 (.+)$').firstMatch(source);
  if (duration != null) return '時長 ${_zhHantDuration(duration.group(1)!)}';
  final selectedCount = RegExp(r'^已选 (\d+) / (\d+)$').firstMatch(source);
  if (selectedCount != null) {
    return '已選 ${selectedCount.group(1)} / ${selectedCount.group(2)}';
  }
  final timeWithUnit = RegExp(r'^(\d+) 秒$').firstMatch(source);
  if (timeWithUnit != null) return '${timeWithUnit.group(1)} 秒';
  final estimatedMinutes = RegExp(r'^约 (.+) 分钟$').firstMatch(source);
  if (estimatedMinutes != null) {
    return '約 ${estimatedMinutes.group(1)} 分鐘';
  }
  final minutesWithUnit = RegExp(r'^(\d+) 分 (\d+) 秒$').firstMatch(source);
  if (minutesWithUnit != null) {
    return '${minutesWithUnit.group(1)} 分 ${minutesWithUnit.group(2)} 秒';
  }
  final analysisDetail = RegExp(r'^分析详情：(.+)$').firstMatch(source);
  if (analysisDetail != null) {
    var detail = analysisDetail.group(1)!;
    const stageLabels = <String, String>{
      '环境检查': '環境檢查',
      '预处理': '前處理',
      '快速扫描': '快速掃描',
      '筛选片段': '篩選片段',
      '精细分析': '精細分析',
      '篮筐确认': '籃框確認',
      '生成封面': '產生封面',
      '保存结果': '儲存結果',
      '加速': '加速',
      '代理': '代理',
      '粗扫': '粗掃',
      '候选': '候選',
      '精筛': '精篩',
      '篮筐复核': '籃框復核',
      '封面': '封面',
      '落库': '儲存結果',
    };
    for (final entry in stageLabels.entries) {
      detail = detail.replaceAll(entry.key, entry.value);
    }
    detail = detail.replaceAllMapped(
      RegExp(r'缓存命中 (\d+)'),
      (match) => '快取命中 ${match.group(1)}',
    );
    detail = _zhHantDuration(detail);
    return '分析詳情：$detail';
  }
  final cacheHit = RegExp(r'^缓存命中 (\d+)$').firstMatch(source);
  if (cacheHit != null) return '快取命中 ${cacheHit.group(1)}';
  final processingDuration = RegExp(r'^处理 (.+)$').firstMatch(source);
  if (processingDuration != null) {
    return '處理 ${_zhHantDuration(processingDuration.group(1)!)}';
  }
  final completed = RegExp(
    r'^(快速分析 · 可能漏检|标准分析) · (\d+) 个(?:候选|片段)(?: · 用时 (.+))?$',
  ).firstMatch(source);
  if (completed != null) {
    final mode = completed.group(1) == '标准分析' ? '標準分析' : '快速分析 · 可能漏檢';
    final unit = source.contains('个候选') ? '個候選' : '個片段';
    final elapsed = completed.group(3);
    return '$mode · ${completed.group(2)} $unit${elapsed == null ? '' : ' · 用時 ${_zhHantDuration(elapsed)}'}';
  }
  final rangeHint = RegExp(r'^仅扫描 (.+) - (.+)。$').firstMatch(source);
  if (rangeHint != null) {
    return '僅掃描 ${rangeHint.group(1)} - ${rangeHint.group(2)}。';
  }
  final startEnd = RegExp(r'^(起点|终点) (.+)$').firstMatch(source);
  if (startEnd != null) {
    return '${startEnd.group(1) == '起点' ? '起點' : '終點'} ${startEnd.group(2)}';
  }
  final currentPosition = RegExp(r'^当前位置 (.+)$').firstMatch(source);
  if (currentPosition != null) return '目前位置 ${currentPosition.group(1)}';
  final currentRegion = RegExp(r'^当前区域 (.+)$').firstMatch(source);
  if (currentRegion != null) return '目前區域 ${currentRegion.group(1)}';
  final currentTime = RegExp(r'^当前 (.+)$').firstMatch(source);
  if (currentTime != null) return '目前 ${currentTime.group(1)}';
  final compactEvidence = RegExp(
    r'^置信度 (.+)  ·  轨迹 (.+)  ·  穿框 (.+)  ·  篮网 (.+)$',
  ).firstMatch(source);
  if (compactEvidence != null) {
    return '信心度 ${compactEvidence.group(1)}  ·  軌跡 ${compactEvidence.group(2)}  ·  穿框 ${compactEvidence.group(3)}  ·  籃網 ${compactEvidence.group(4)}';
  }
  final compactEvidenceNew = RegExp(
    r'^把握度 (.+)  ·  进筐 (.+)  ·  篮网 (.+)$',
  ).firstMatch(source);
  if (compactEvidenceNew != null) {
    return '把握度 ${compactEvidenceNew.group(1)}  ·  進框 ${compactEvidenceNew.group(2)}  ·  籃網 ${compactEvidenceNew.group(3)}';
  }
  final stageTiming = RegExp(r'^(代理|粗扫|候选|精筛|封面|落库) (.+)$').firstMatch(source);
  if (stageTiming != null) {
    const labels = <String, String>{
      '代理': '代理',
      '粗扫': '粗掃',
      '候选': '候選',
      '精筛': '精篩',
      '封面': '封面',
      '落库': '儲存結果',
    };
    return '${labels[stageTiming.group(1)]} ${_zhHantDuration(stageTiming.group(2)!)}';
  }
  final stepStatus = RegExp(r'^(.+)，(已完成|未完成)$').firstMatch(source);
  if (stepStatus != null) {
    return '${translate(stepStatus.group(1)!)}，${stepStatus.group(2) == '已完成' ? '已完成' : '未完成'}';
  }
  final autoFrame = RegExp(r'^系统已自动选择 (.+) 作为标记画面$').firstMatch(source);
  if (autoFrame != null) {
    return '系統已自動選擇 ${autoFrame.group(1)} 作為標記畫面';
  }
  final autoFrameNew = RegExp(r'^已自动挑好 (.+) 的画面用来框篮筐$').firstMatch(source);
  if (autoFrameNew != null) {
    return '已自動挑好 ${autoFrameNew.group(1)} 的畫面用來框籃框';
  }
  final videoWithoutAudio = RegExp(r'^(.+ / )无音频$').firstMatch(source);
  if (videoWithoutAudio != null) {
    return '${videoWithoutAudio.group(1)}無音訊';
  }
  return null;
}

String _localizeVideoLabelZhHant(String value) => value
    .replaceAll('分辨率未知', '解析度未知')
    .replaceAll('文件大小未知', '檔案大小未知');

String _zhHantDuration(String value) => value
    .replaceAll('小时', '小時')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String? _translateDynamicJa(
  String source,
  String Function(String) translate,
) {
  final mergeTiming = RegExp(
    r'^「(.+)」在 (\S+) 秒的视频时间戳无法用于合并。请选择有画面的时间段，或从原设备重新导出该视频后再试。$',
  ).firstMatch(source);
  if (mergeTiming != null) {
    return '「${mergeTiming[1]}」の ${mergeTiming[2]} 秒の動画タイムスタンプは結合に使用できません。映像のある範囲を選ぶか、元の端末から動画を書き出し直してください。';
  }
  final mobileReviewProgress = RegExp(
    r'^疑似剩 (\d+) · 已审 (\d+)$',
  ).firstMatch(source);
  if (mobileReviewProgress != null) {
    return '要確認残り ${mobileReviewProgress[1]} · 確認済 ${mobileReviewProgress[2]}';
  }
  final groupedExport = RegExp(
    r'^将导出 (\d+) 个视频 · 共 (\d+) 段$',
  ).firstMatch(source);
  if (groupedExport != null) {
    return '${groupedExport[1]} 本の動画を書き出し · 計 ${groupedExport[2]} 件';
  }
  final willExpP = RegExp(r'^将导出 (\d+) 个竖屏视频$').firstMatch(source);
  if (willExpP != null) return '${willExpP[1]} 本の縦型動画を書き出します';
  final doneExpP = RegExp(r'^已导出 (\d+) 个竖屏视频$').firstMatch(source);
  if (doneExpP != null) return '${doneExpP[1]} 本の縦型動画を書き出しました';
  final noBall = RegExp(r'^(\d+) 段没找到球，画面可能不准$').firstMatch(source);
  if (noBall != null) {
    return '${noBall[1]} クリップでボールが見つかりません。切り抜き位置が不正確な可能性があります';
  }
  final failClip = RegExp(r'^第 (\d+) 段没导出成功，已停下$').firstMatch(source);
  if (failClip != null) return '第 ${failClip[1]} クリップの書き出しに失敗し、停止しました';
  final likelyMiss = RegExp(r'^很可能没进 (\d+)$').firstMatch(source);
  if (likelyMiss != null) return 'ミスの可能性高 ${likelyMiss[1]}';
  final maybeMiss = RegExp(r'^可能没进 (\d+) 段$').firstMatch(source);
  if (maybeMiss != null) return 'ミス可能性 ${maybeMiss[1]} クリップ';
  final folded = RegExp(r'^看折叠的 (\d+)$').firstMatch(source);
  if (folded != null) return '折りたたみの ${folded[1]} 件を見る';
  final markMissQ = RegExp(r'^把 (\d+) 段标为没进？$').firstMatch(source);
  if (markMissQ != null) return '${markMissQ[1]} クリップをミスにしますか？';
  final markMissBatch = RegExp(
    r'^把这 (\d+) 段还没审的片段都标为未进？可随时撤销。$',
  ).firstMatch(source);
  if (markMissBatch != null) {
    return '未確認の ${markMissBatch[1]} クリップをすべてミスにしますか？いつでも取り消せます。';
  }
  final markNonShotBatch = RegExp(
    r'^仅将这 (\d+) 段尚未标定的片段标为非投篮？可随时撤销。$',
  ).firstMatch(source);
  if (markNonShotBatch != null) {
    return '未分類の ${markNonShotBatch[1]} クリップを非シュートにしますか？いつでも取り消せます。';
  }
  final markedMiss = RegExp(r'^(\d+) 段已标为没进，点左下角可撤销$').firstMatch(source);
  if (markedMiss != null) {
    return '${markedMiss[1]} クリップをミスにしました（左下から取り消し可能）';
  }
  final expGoals = RegExp(r'^导出 (\d+) 段进球$').firstMatch(source);
  if (expGoals != null) return '${expGoals[1]} 件のゴールを書き出し';
  final revSus = RegExp(r'^去审 (\d+) 段疑似$').firstMatch(source);
  if (revSus != null) return '要確認 ${revSus[1]} クリップを確認';
  final viewClips = RegExp(r'^看 (\d+) 段$').firstMatch(source);
  if (viewClips != null) return '${viewClips[1]} クリップを見る';
  final expClips = RegExp(r'^将导出 (\d+) 段$').firstMatch(source);
  if (expClips != null) return '${expClips[1]} クリップを書き出します';
  final subLikely = RegExp(r'^其中很可能没进 (\d+)$').firstMatch(source);
  if (subLikely != null) return 'うちミス可能性高 ${subLikely[1]}';
  final subMaybe = RegExp(r'^其中可能没进 (\d+) 段$').firstMatch(source);
  if (subMaybe != null) return 'うちミス可能性 ${subMaybe[1]} クリップ';
  final untaggedSkip = RegExp(r'^没标签的 (\d+) 段不导出$').firstMatch(source);
  if (untaggedSkip != null) return 'タグなしの ${untaggedSkip[1]} クリップは書き出しません';
  final goalsCount = RegExp(r'^进球 (\d+)$').firstMatch(source);
  if (goalsCount != null) return 'ゴール ${goalsCount[1]}';
  final suspectCount = RegExp(r'^疑似 (\d+)$').firstMatch(source);
  if (suspectCount != null) return '要確認 ${suspectCount[1]}';
  final exclCount = RegExp(r'^排除 (\d+)$').firstMatch(source);
  if (exclCount != null) return '除外 ${exclCount[1]}';
  final missCount = RegExp(r'^未进 (\d+)$').firstMatch(source);
  if (missCount != null) return 'ミス ${missCount[1]}';
  final tierExport = RegExp(r'^将导出 (\d+) 段 · (.+)$').firstMatch(source);
  if (tierExport != null) {
    return '${tierExport.group(1)} 件を書き出します · ${translate(tierExport.group(2)!)}';
  }
  final tierInspect = RegExp(r'^去审核页看这 (\d+) 段 →$').firstMatch(source);
  if (tierInspect != null) {
    return 'この ${tierInspect.group(1)} 件を確認画面で見る →';
  }
  final likelyMissCount = RegExp(r'^可能没进 (\d+) · 没看到球穿过篮筐$').firstMatch(source);
  if (likelyMissCount != null) {
    return 'ミス可能性 ${likelyMissCount.group(1)} · ボールのリング通過を確認できず';
  }
  final likelyMissCountNew = RegExp(
    r'^可能没进 (\d+) 段 · 没看到进筐$',
  ).firstMatch(source);
  if (likelyMissCountNew != null) {
    return 'ミス可能性 ${likelyMissCountNew.group(1)} 件 · ゴールを確認できず';
  }
  final suspectProgress = RegExp(
    r'^疑似 (\d+) 段 · 已审 (\d+)（判进 (\d+) · 判没进 (\d+)） · 剩 (\d+)$',
  ).firstMatch(source);
  if (suspectProgress != null) {
    return '要確認 ${suspectProgress.group(1)} · 確認済 ${suspectProgress.group(2)}（ゴール ${suspectProgress.group(3)} · ミス ${suspectProgress.group(4)}）· 残 ${suspectProgress.group(5)}';
  }
  final suspectProgressCompact = RegExp(
    r'^疑似 (\d+) 段 · 已审 (\d+)（进 (\d+) / 没进 (\d+)）· 剩 (\d+)$',
  ).firstMatch(source);
  if (suspectProgressCompact != null) {
    return '要確認 ${suspectProgressCompact.group(1)} · 確認済 ${suspectProgressCompact.group(2)}（ゴール ${suspectProgressCompact.group(3)} / ミス ${suspectProgressCompact.group(4)}）· 残 ${suspectProgressCompact.group(5)}';
  }
  final exportFilterBanner = RegExp(
    r'^导出筛选中：(.+)（(\d+) 段）$',
  ).firstMatch(source);
  if (exportFilterBanner != null) {
    return '書き出し絞り込み：${translate(exportFilterBanner.group(1)!)}（${exportFilterBanner.group(2)} 件）';
  }
  final tagPlus = RegExp(r'^标签 \+(\d+)$').firstMatch(source);
  if (tagPlus != null) return 'タグ +${tagPlus.group(1)}';
  final storage = RegExp(r'^手机空间不足，还需要约 ([0-9.]+) GB。$').firstMatch(source);
  if (storage != null) {
    return '端末の空き容量が不足しています。あと約 ${storage.group(1)} GB 必要です。';
  }
  final missingOpened = RegExp(
    r'^第 ([\d、]+) 段的原视频找不到，请在导入页重新定位$',
  ).firstMatch(source);
  if (missingOpened != null) {
    return '第 ${missingOpened.group(1)} 本の元動画が見つかりません。読み込みページで再指定してください';
  }
  final missingSkipped = RegExp(
    r'^第 ([\d、]+) 段的原视频找不到，已跳过；请在导入页重新定位后再分析$',
  ).firstMatch(source);
  if (missingSkipped != null) {
    return '第 ${missingSkipped.group(1)} 本の元動画が見つからないためスキップしました。再指定してから解析してください';
  }
  final volumePercent = RegExp(r'^音量 (\d+)%$').firstMatch(source);
  if (volumePercent != null) return '音量 ${volumePercent.group(1)}%';
  final exportElapsed = RegExp(r'^已用 (\d+:\d+(?::\d+)?)$').firstMatch(source);
  if (exportElapsed != null) return '経過 ${exportElapsed.group(1)}';
  final savedPath = RegExp(
    r'^项目(可能)?保存在：([\s\S]+)，可在首页「打开项目」选择该文件夹。$',
  ).firstMatch(source);
  if (savedPath != null) {
    final prefix = savedPath.group(1) == null
        ? 'プロジェクトの保存先'
        : 'プロジェクトの保存先（候補）';
    return '$prefix：${savedPath.group(2)}。ホームの「プロジェクトを開く」からこのフォルダを選択できます。';
  }
  final historyMore = RegExp(r'^查看全部 (\d+) 条$').firstMatch(source);
  if (historyMore != null) return '全 ${historyMore.group(1)} 件を表示';
  final labelBatch = RegExp(r'^已完成 (\d+)/(\d+) 个标签$').firstMatch(source);
  if (labelBatch != null) {
    return 'タグ ${labelBatch.group(1)}/${labelBatch.group(2)} 完了';
  }
  final labelProgress = RegExp(r'^正在合成标签 (\d+)/(\d+)：(.+)$').firstMatch(source);
  if (labelProgress != null) {
    return 'タグを結合中 ${labelProgress.group(1)}/${labelProgress.group(2)}：${labelProgress.group(3) == '未标记' ? 'タグなし' : labelProgress.group(3)}';
  }
  final mobileFormat = RegExp(r'^这个视频的格式（(.+)）手机无法处理。$').firstMatch(source);
  if (mobileFormat != null) {
    return 'この動画形式（${mobileFormat.group(1)}）はこの端末で処理できません。';
  }
  final mobileFormatNew = RegExp(
    r'^手机不支持这个视频格式（(.+)），建议先转成普通 MP4 再导入。$',
  ).firstMatch(source);
  if (mobileFormatNew != null) {
    return 'この動画形式（${mobileFormatNew.group(1)}）は未対応です。標準 MP4 に変換してから読み込んでください。';
  }
  final mediaReadinessTimeout = RegExp(
    r'^视频读取超时（已等 (\d+) 秒）。如果视频在网盘或共享文件夹里，请检查网络后点「重新加载视频」。$',
  ).firstMatch(source);
  if (mediaReadinessTimeout != null) {
    return '動画の読み込みがタイムアウトしました（${mediaReadinessTimeout.group(1)} 秒待機）。クラウドや共有フォルダにある場合はネットワークを確認して「動画を再読み込み」を押してください。';
  }
  final gameStatsSummary = RegExp(
    r'^保留 (\d+) 个(?: · 命中率估算 (\d+)%)?$',
  ).firstMatch(source);
  if (gameStatsSummary != null) {
    final rate = gameStatsSummary.group(2);
    return rate == null
        ? '採用 ${gameStatsSummary.group(1)} 件'
        : '採用 ${gameStatsSummary.group(1)} 件 · 推定成功率 $rate%';
  }
  final untaggedReminder = RegExp(r'^还有 (\d+) 个片段未标标签$').firstMatch(source);
  if (untaggedReminder != null) {
    return 'タグ未設定のクリップが ${untaggedReminder.group(1)} 件あります';
  }
  final historyPartial = RegExp(r'^部分完成 (\d+)/(\d+)$').firstMatch(source);
  if (historyPartial != null) {
    return '一部完了 ${historyPartial.group(1)}/${historyPartial.group(2)}';
  }
  final historyDone = RegExp(r'^全部完成 (\d+)$').firstMatch(source);
  if (historyDone != null) return 'すべて完了 ${historyDone.group(1)}';
  final excludedSplit = RegExp(r'^手动 (\d+) · 复核 (\d+)$').firstMatch(source);
  if (excludedSplit != null) {
    return '手動 ${excludedSplit.group(1)} · 確認 ${excludedSplit.group(2)}';
  }
  final reducedClips = RegExp(r'^合并后减少了 (\d+) 个片段$').firstMatch(source);
  if (reducedClips != null) {
    return '結合によりクリップ数が ${reducedClips.group(1)} 件減りました。';
  }
  final mergedOverlap = RegExp(r'^有 (\d+) 个重叠片段已合并为一段$').firstMatch(source);
  if (mergedOverlap != null) {
    return '重複する ${mergedOverlap.group(1)} 件のクリップを 1 本に結合しました';
  }
  final minutes = RegExp(r'^(?:第 (\d+) 段 )?(\d+)–(\d+) 分钟$').firstMatch(source);
  if (minutes != null) {
    final range = '${minutes.group(2)}–${minutes.group(3)} 分';
    return minutes.group(1) == null ? range : '第 ${minutes.group(1)} 本 $range';
  }
  final missingFile = RegExp(r'^找不到文件或文件夹：(.+)$').firstMatch(source);
  if (missingFile != null) {
    return 'ファイルまたはフォルダが見つかりません：${missingFile.group(1)}';
  }
  final accessDenied = RegExp(r'^没有权限访问：(.+)$').firstMatch(source);
  if (accessDenied != null) {
    return 'アクセス権限がありません：${accessDenied.group(1)}';
  }
  final newVersion = RegExp(r'^(发现新版本|新版本) v(.+)$').firstMatch(source);
  if (newVersion != null) {
    return '${newVersion.group(1) == '发现新版本' ? '新しいバージョンが利用可能' : '新バージョン'} v${newVersion.group(2)}';
  }
  final latest = RegExp(r'^已经是最新版本（v(.+)）$').firstMatch(source);
  if (latest != null) return '最新バージョンです（v${latest.group(1)}）';
  final downloaded = RegExp(r'^已下载 (\d+) / (\d+) MB$').firstMatch(source);
  if (downloaded != null) {
    return 'ダウンロード済み ${downloaded.group(1)} / ${downloaded.group(2)} MB';
  }
  final httpFailure = RegExp(
    r'^(获取更新信息失败|下载失败)（HTTP (\d+)）$',
  ).firstMatch(source);
  if (httpFailure != null) {
    return '${httpFailure.group(1) == '下载失败' ? 'ダウンロードに失敗しました' : '更新情報を取得できませんでした'}（HTTP ${httpFailure.group(2)}）';
  }
  final updateServiceFailure = RegExp(
    r'^连不上更新服务（状态码 (\d+)），请稍后再试$',
  ).firstMatch(source);
  if (updateServiceFailure != null) {
    return '更新サービスに接続できません（ステータス ${updateServiceFailure.group(1)}）。しばらくしてから再試行してください';
  }
  final downloadStatusFailure = RegExp(
    r'^下载失败（状态码 (\d+)），请稍后再试$',
  ).firstMatch(source);
  if (downloadStatusFailure != null) {
    return 'ダウンロードに失敗しました（ステータス ${downloadStatusFailure.group(1)}）。しばらくしてから再試行してください';
  }
  final outLocFail = RegExp(r'^选择输出位置失败：(.+)$').firstMatch(source);
  if (outLocFail != null) return '出力先を選択できませんでした：${outLocFail[1]}';
  final portraitStep = RegExp(r'^第 (\d+) / (\d+) 段$').firstMatch(source);
  if (portraitStep != null) {
    return '${portraitStep.group(1)} / ${portraitStep.group(2)} 件目';
  }
  final segment = RegExp(r'^第 (\d+) 段$').firstMatch(source);
  if (segment != null) return '第 ${segment.group(1)} 本';
  final partCount = RegExp(r'^共 (\d+) 段$').firstMatch(source);
  if (partCount != null) return '計 ${partCount.group(1)} 本';
  final segmentDone = RegExp(r'^第 (\d+) 段分析完成$').firstMatch(source);
  if (segmentDone != null) return '第 ${segmentDone.group(1)} 本の解析完了';
  final segmentStart = RegExp(r'^正在启动第 (\d+) 段分析…$').firstMatch(source);
  if (segmentStart != null) return '第 ${segmentStart.group(1)} 本の解析を開始中…';
  final adding = RegExp(r'^正在添加第 (\d+)/(\d+) 段视频…$').firstMatch(source);
  if (adding != null) {
    return '${adding.group(1)}/${adding.group(2)} 本目の動画を追加中…';
  }
  final added = RegExp(r'^已添加 (\d+) 段视频$').firstMatch(source);
  if (added != null) return '${added.group(1)} 本の動画を追加しました';
  final allCandidates = RegExp(r'^全部 (\d+) 个(?:候选)?片段$').firstMatch(source);
  if (allCandidates != null) {
    return '全 ${allCandidates.group(1)} 件の${source.contains('候选') ? '候補クリップ' : 'クリップ'}';
  }
  final reviewProgress = RegExp(r'^已审核 (\d+) / (\d+)$').firstMatch(source);
  if (reviewProgress != null) {
    return '確認済 ${reviewProgress.group(1)} / ${reviewProgress.group(2)}';
  }
  final shownCandidates = RegExp(r'^显示 (\d+) / (\d+)$').firstMatch(source);
  if (shownCandidates != null) {
    return '表示 ${shownCandidates.group(1)} / ${shownCandidates.group(2)}';
  }
  final filteredCandidates = RegExp(
    r'^当前筛选的 (\d+) 个(?:候选)?片段$',
  ).firstMatch(source);
  if (filteredCandidates != null) {
    return '絞り込み中の ${filteredCandidates.group(1)} 件';
  }
  final overwriteFiltered = RegExp(
    r'^将覆盖筛选出的 (\d+) 个片段，其中 (\d+) 个曾手动调整。$',
  ).firstMatch(source);
  if (overwriteFiltered != null) {
    return '絞り込み中の ${overwriteFiltered.group(1)} 件を上書きします（うち手動調整 ${overwriteFiltered.group(2)} 件）。';
  }
  final candidateCount = RegExp(r'^候选 (\d+)$').firstMatch(source);
  if (candidateCount != null) return '候補 ${candidateCount.group(1)}';
  final applyToClips = RegExp(r'^应用到 (\d+) 个片段$').firstMatch(source);
  if (applyToClips != null) return '${applyToClips.group(1)} 件に適用';
  final batchRangeSummary = RegExp(
    r'^将更新 (\d+) 个片段，保留 (\d+) 个手动调整片段。$',
  ).firstMatch(source);
  if (batchRangeSummary != null) {
    return '${batchRangeSummary.group(1)} 件を更新し、手動調整済みの ${batchRangeSummary.group(2)} 件を保持します。';
  }
  final skippedBatchRange = RegExp(
    r'^已更新片段时长，(\d+) 个片段靠近视频结尾未调整$',
  ).firstMatch(source);
  if (skippedBatchRange != null) {
    return 'クリップ長を更新しました（動画末尾に近い ${skippedBatchRange.group(1)} 件は未変更）';
  }
  final overwriteBatchRangeSummary = RegExp(
    r'^将覆盖全部 (\d+) 个片段，其中 (\d+) 个曾手动调整。$',
  ).firstMatch(source);
  if (overwriteBatchRangeSummary != null) {
    return '全 ${overwriteBatchRangeSummary.group(1)} 件を上書きします（うち手動調整 ${overwriteBatchRangeSummary.group(2)} 件）。';
  }
  final itemCount = RegExp(r'^(\d+) 个$').firstMatch(source);
  if (itemCount != null) return '${itemCount.group(1)} 件';
  final reviewCount = RegExp(r'^审核 (\d+)/(\d+)$').firstMatch(source);
  if (reviewCount != null) {
    return '確認 ${reviewCount.group(1)}/${reviewCount.group(2)}';
  }
  final includedCount = RegExp(r'^(?:已选|保留) (\d+) / (\d+)$').firstMatch(source);
  if (includedCount != null) {
    return '採用 ${includedCount.group(1)} / ${includedCount.group(2)}';
  }
  final exportCount = RegExp(r'^导出 (\d+) 个片段$').firstMatch(source);
  if (exportCount != null) return '${exportCount.group(1)} 件を書き出す';
  final exported = RegExp(r'^已导出 (\d+) 个片段$').firstMatch(source);
  if (exported != null) return '${exported.group(1)} 件を書き出しました';
  final deleteCurrent = RegExp(r'^“(.+)”及其审核记录会从本机移除。$').firstMatch(source);
  if (deleteCurrent != null) {
    return '「${deleteCurrent.group(1)}」と確認履歴をこの端末から削除します。';
  }
  final deletePlayer = RegExp(
    r'^删除“(.+)”后，用到这个标签的候选只去掉这个标签，其他标签不变。$',
  ).firstMatch(source);
  if (deletePlayer != null) {
    return '「${deletePlayer.group(1)}」を削除すると、該当クリップからこのタグだけを取り除きます。';
  }
  final deleteTagNew = RegExp(
    r'^删除「(.+)」只会从片段上移除该标签，其他标签不变。$',
  ).firstMatch(source);
  if (deleteTagNew != null) {
    return '「${deleteTagNew.group(1)}」を削除すると、クリップからこのタグだけを取り除きます。';
  }
  final exportPlayer = RegExp(r'^导出 (.+) 的片段$').firstMatch(source);
  if (exportPlayer != null) return '${exportPlayer.group(1)} のクリップを書き出す';
  final mergePlayer = RegExp(r'^合并导出 (.+) 的片段$').firstMatch(source);
  if (mergePlayer != null) return '${mergePlayer.group(1)} のクリップを結合書き出し';
  final currentPlayer = RegExp(r'^球员：(.+)$').firstMatch(source);
  if (currentPlayer != null) return '選手：${currentPlayer.group(1)}';
  final currentTags = RegExp(r'^标签：(.+)$').firstMatch(source);
  if (currentTags != null) return 'タグ：${currentTags.group(1)}';
  final pointCount = RegExp(r'^轨迹点 (\d+) 个$').firstMatch(source);
  if (pointCount != null) return '軌跡点 ${pointCount.group(1)}';
  final seconds = RegExp(r'^(\d+(?:\.\d+)?) 秒$').firstMatch(source);
  if (seconds != null) return '${seconds.group(1)} 秒';
  final savingPhoto = RegExp(r'^正在保存到相册 (\d+)/(\d+)$').firstMatch(source);
  if (savingPhoto != null) {
    return '写真アプリに保存中 ${savingPhoto.group(1)}/${savingPhoto.group(2)}';
  }
  final savedPhotos = RegExp(r'^已保存 (\d+) 个片段到相册$').firstMatch(source);
  if (savedPhotos != null) {
    return '${savedPhotos.group(1)} 件を写真アプリに保存しました';
  }
  final decodeIncomplete = RegExp(r'^视频解码不完整 (\d+)/(\d+)$').firstMatch(source);
  if (decodeIncomplete != null) {
    return '動画のデコードが不完全です ${decodeIncomplete.group(1)}/${decodeIncomplete.group(2)}';
  }
  final exportingRange = RegExp(r'^正在导出 (\d+)-(\d+)/(\d+)$').firstMatch(source);
  if (exportingRange != null) {
    return '書き出し中 ${exportingRange.group(1)}-${exportingRange.group(2)}/${exportingRange.group(3)}';
  }
  final exportedRange = RegExp(r'^已导出 (\d+)/(\d+)$').firstMatch(source);
  if (exportedRange != null) {
    return '書き出し済み ${exportedRange.group(1)}/${exportedRange.group(2)}';
  }
  final heavyImport = RegExp(
    r'^(.+)。若只是想减少等待，建议先压缩为 1080p MP4 再导入；分析期间不要关闭应用。$',
  ).firstMatch(source);
  if (heavyImport != null) {
    return '${_localizeVideoLabelJa(heavyImport.group(1)!)}。待ち時間を減らすには 1080p MP4 に圧縮してから読み込んでください。解析中はアプリを閉じないでください。';
  }
  final heavyImportNew = RegExp(
    r'^(.+)。想更快可先转成 1080p MP4 再导入；分析期间不要关闭应用。$',
  ).firstMatch(source);
  if (heavyImportNew != null) {
    return '${_localizeVideoLabelJa(heavyImportNew.group(1)!)}。高速化するには先に 1080p MP4 に変換してください。解析中はアプリを閉じないでください。';
  }
  final elevatedImport = RegExp(
    r'^(.+)。建议保持电源和磁盘空间充足，想加快速度可先压缩后导入。$',
  ).firstMatch(source);
  if (elevatedImport != null) {
    return '${_localizeVideoLabelJa(elevatedImport.group(1)!)}。電源と空き容量を確保してください。圧縮してから読み込むと高速です。';
  }
  final elevatedImportNew = RegExp(
    r'^(.+)。建议保持电源和磁盘空间充足，想更快可先转成 1080p 再导入。$',
  ).firstMatch(source);
  if (elevatedImportNew != null) {
    return '${_localizeVideoLabelJa(elevatedImportNew.group(1)!)}。電源と空き容量を確保してください。先に 1080p に変換すると高速です。';
  }
  if (source == '分析会在本地进行，耗时主要取决于视频时长、分辨率和文件码率。') {
    return '解析はローカルで実行されます。所要時間は主に動画の長さ・解像度・ビットレートに依存します。';
  }
  if (source == '全程本机分析，耗时取决于视频时长和清晰度。') {
    return '解析はすべてこの端末で実行されます。所要時間は動画の長さと解像度に依存します。';
  }
  final exportSummary = RegExp(
    r'^(合并导出|分别导出|按标签导出|按投篮人导出) · (\d+) 个片段$',
  ).firstMatch(source);
  if (exportSummary != null) {
    final mode = switch (exportSummary.group(1)) {
      '合并导出' => '結合書き出し',
      '按投篮人导出' => 'シューター別書き出し',
      '按标签导出' => 'タグ別書き出し',
      _ => '個別書き出し',
    };
    return '$mode · ${exportSummary.group(2)} 件';
  }
  final exportProcessing = RegExp(r'^(?:(.+) · )?处理 (.+)$').firstMatch(source);
  if (exportProcessing != null) {
    final prefix = exportProcessing.group(1);
    final detail = '処理 ${_jaDuration(exportProcessing.group(2)!)}';
    return prefix == null ? detail : '$prefix · $detail';
  }
  final processing = RegExp(r'^处理 (.+)$').firstMatch(source);
  if (processing != null) return '処理 ${_jaDuration(processing.group(1)!)}';
  final applyConfig = RegExp(
    r'^当前已有 (\d+) 个候选片段。应用后会按新配置重新生成候选，原始视频不会被删除。$',
  ).firstMatch(source);
  if (applyConfig != null) {
    return '現在 ${applyConfig.group(1)} 件の候補があります。適用すると新しい設定で再生成されますが、元動画は削除されません。';
  }
  final applyConfigNew = RegExp(
    r'^当前已有 (\d+) 个片段。重新分析后会替换现有结果，原视频不变。$',
  ).firstMatch(source);
  if (applyConfigNew != null) {
    return '現在 ${applyConfigNew.group(1)} 件のクリップがあります。再解析すると結果が置き換えられますが、元動画は変更されません。';
  }
  final clipRange = RegExp(r'^片段 (.+) - (.+) · 时长 (.+)$').firstMatch(source);
  if (clipRange != null) {
    return 'クリップ ${clipRange.group(1)} - ${clipRange.group(2)} · 長さ ${_jaDuration(clipRange.group(3)!)}';
  }
  final candidateAria = RegExp(
    r'^候选 (\d+)，(.+)，(已排除|自动排除|已保留)$',
  ).firstMatch(source);
  if (candidateAria != null) {
    final status = switch (candidateAria.group(3)) {
      '已排除' => '除外済み',
      '自动排除' => '自動除外',
      _ => '採用済み',
    };
    return '候補 ${candidateAria.group(1)}、${candidateAria.group(2)}、$status';
  }
  final clipAria = RegExp(
    r'^片段 (\d+)，(.+)，(系统判未进|已判未进|已判进球)$',
  ).firstMatch(source);
  if (clipAria != null) {
    final status = switch (clipAria.group(3)) {
      '系统判未进' => 'システム判定ミス',
      '已判未进' => 'ミス',
      _ => 'ゴール',
    };
    return 'クリップ ${clipAria.group(1)}、${clipAria.group(2)}、$status';
  }
  final candidateAt = RegExp(r'^候选 (.+)$').firstMatch(source);
  if (candidateAt != null) return '候補 ${candidateAt.group(1)}';
  final clipAt = RegExp(r'^片段 (\d+:\d+(?::\d+)?)$').firstMatch(source);
  if (clipAt != null) return 'クリップ ${clipAt.group(1)}';
  final duration = RegExp(r'^时长 (.+)$').firstMatch(source);
  if (duration != null) return '長さ ${_jaDuration(duration.group(1)!)}';
  final selectedCount = RegExp(r'^已选 (\d+) / (\d+)$').firstMatch(source);
  if (selectedCount != null) {
    return '採用 ${selectedCount.group(1)} / ${selectedCount.group(2)}';
  }
  final timeWithUnit = RegExp(r'^(\d+) 秒$').firstMatch(source);
  if (timeWithUnit != null) return '${timeWithUnit.group(1)} 秒';
  final estimatedMinutes = RegExp(r'^约 (.+) 分钟$').firstMatch(source);
  if (estimatedMinutes != null) return '約 ${estimatedMinutes.group(1)} 分';
  final minutesWithUnit = RegExp(r'^(\d+) 分 (\d+) 秒$').firstMatch(source);
  if (minutesWithUnit != null) {
    return '${minutesWithUnit.group(1)} 分 ${minutesWithUnit.group(2)} 秒';
  }
  final analysisDetail = RegExp(r'^分析详情：(.+)$').firstMatch(source);
  if (analysisDetail != null) {
    var detail = analysisDetail.group(1)!;
    const stageLabels = <String, String>{
      '环境检查': '環境確認',
      '预处理': '前処理',
      '快速扫描': '高速スキャン',
      '筛选片段': 'クリップ絞り込み',
      '精细分析': '詳細解析',
      '篮筐确认': 'リング確認',
      '生成封面': 'サムネイル生成',
      '保存结果': '結果保存',
      '加速': '加速',
      '代理': 'プロキシ',
      '粗扫': '粗スキャン',
      '候选': '候補',
      '精筛': '詳細絞り込み',
      '篮筐复核': 'リング確認',
      '封面': 'サムネイル',
      '落库': '結果保存',
    };
    for (final entry in stageLabels.entries) {
      detail = detail.replaceAll(entry.key, entry.value);
    }
    detail = detail.replaceAllMapped(
      RegExp(r'缓存命中 (\d+)'),
      (match) => 'キャッシュヒット ${match.group(1)}',
    );
    detail = _jaDuration(detail);
    return '解析詳細：$detail';
  }
  final cacheHit = RegExp(r'^缓存命中 (\d+)$').firstMatch(source);
  if (cacheHit != null) return 'キャッシュヒット ${cacheHit.group(1)}';
  final processingDuration = RegExp(r'^处理 (.+)$').firstMatch(source);
  if (processingDuration != null) {
    return '処理 ${_jaDuration(processingDuration.group(1)!)}';
  }
  final completed = RegExp(
    r'^(快速分析 · 可能漏检|标准分析) · (\d+) 个(?:候选|片段)(?: · 用时 (.+))?$',
  ).firstMatch(source);
  if (completed != null) {
    final mode = completed.group(1) == '标准分析' ? '標準解析' : '高速解析 · 見逃しの可能性あり';
    final unit = source.contains('个候选') ? '候補' : '件';
    final elapsed = completed.group(3);
    return '$mode · ${completed.group(2)} $unit${elapsed == null ? '' : ' · 経過 ${_jaDuration(elapsed)}'}';
  }
  final rangeHint = RegExp(r'^仅扫描 (.+) - (.+)。$').firstMatch(source);
  if (rangeHint != null) {
    return '${rangeHint.group(1)} - ${rangeHint.group(2)} のみスキャン。';
  }
  final startEnd = RegExp(r'^(起点|终点) (.+)$').firstMatch(source);
  if (startEnd != null) {
    return '${startEnd.group(1) == '起点' ? '開始' : '終了'} ${startEnd.group(2)}';
  }
  final currentPosition = RegExp(r'^当前位置 (.+)$').firstMatch(source);
  if (currentPosition != null) return '現在位置 ${currentPosition.group(1)}';
  final currentRegion = RegExp(r'^当前区域 (.+)$').firstMatch(source);
  if (currentRegion != null) return '現在の領域 ${currentRegion.group(1)}';
  final currentTime = RegExp(r'^当前 (.+)$').firstMatch(source);
  if (currentTime != null) return '現在 ${currentTime.group(1)}';
  final compactEvidence = RegExp(
    r'^置信度 (.+)  ·  轨迹 (.+)  ·  穿框 (.+)  ·  篮网 (.+)$',
  ).firstMatch(source);
  if (compactEvidence != null) {
    return '信頼度 ${compactEvidence.group(1)}  ·  軌跡 ${compactEvidence.group(2)}  ·  通過 ${compactEvidence.group(3)}  ·  ネット ${compactEvidence.group(4)}';
  }
  final compactEvidenceNew = RegExp(
    r'^把握度 (.+)  ·  进筐 (.+)  ·  篮网 (.+)$',
  ).firstMatch(source);
  if (compactEvidenceNew != null) {
    return '確信度 ${compactEvidenceNew.group(1)}  ·  リング ${compactEvidenceNew.group(2)}  ·  ネット ${compactEvidenceNew.group(3)}';
  }
  final stageTiming = RegExp(r'^(代理|粗扫|候选|精筛|封面|落库) (.+)$').firstMatch(source);
  if (stageTiming != null) {
    const labels = <String, String>{
      '代理': 'プロキシ',
      '粗扫': '粗スキャン',
      '候选': '候補',
      '精筛': '詳細絞り込み',
      '封面': 'サムネイル',
      '落库': '結果保存',
    };
    return '${labels[stageTiming.group(1)]} ${_jaDuration(stageTiming.group(2)!)}';
  }
  final stepStatus = RegExp(r'^(.+)，(已完成|未完成)$').firstMatch(source);
  if (stepStatus != null) {
    return '${translate(stepStatus.group(1)!)}、${stepStatus.group(2) == '已完成' ? '完了' : '未完了'}';
  }
  final autoFrame = RegExp(r'^系统已自动选择 (.+) 作为标记画面$').firstMatch(source);
  if (autoFrame != null) {
    return '${autoFrame.group(1)} をマーク画面として自動選択しました';
  }
  final autoFrameNew = RegExp(r'^已自动挑好 (.+) 的画面用来框篮筐$').firstMatch(source);
  if (autoFrameNew != null) {
    return 'リング枠設定用に ${autoFrameNew.group(1)} のフレームを自動選択しました';
  }
  final videoWithoutAudio = RegExp(r'^(.+ / )无音频$').firstMatch(source);
  if (videoWithoutAudio != null) {
    return '${videoWithoutAudio.group(1)}音声なし';
  }
  return null;
}

String _localizeVideoLabelJa(String value) => value
    .replaceAll('分辨率未知', '解像度不明')
    .replaceAll('文件大小未知', 'ファイルサイズ不明');

String _jaDuration(String value) => value
    .replaceAll('小时', '時間')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();


const _traditionalChineseText = <String, String>{
  '怎么拍更容易认准？': '怎麼拍更容易認准？',
  '怎么看/调橙框与白框': '怎麼看/調橙框與白框',
  '半场怎么架手机': '半場怎麼架手機',
  '全场 2 台手机怎么拍': '全場 2 台手機怎麼拍',
  '用啥球、光线与清晰度': '用啥球、光線與畫質',
  '从开拍到导出 4 步走': '從開拍到匯出 4 步走',
  '一般用系统自动框好的默认框就行，位置大差不差不用自己重画；只有明显框歪或差太多时再拉一下。': '一般用系統自動框好的預設框就行，位置大差不差不用自己重畫；只有明顯框歪或差太多時再拉一下。',
  '一般用系统自动框好的默认框就行，位置大差不差不用自己重画；只有明显框歪或差太多时再拉一下。橙色区域跟住球从飞来、进筐到落下，白色区域只看篮网摆动。': '一般用系統自動框好的預設框就行，位置大差不差不用自己重畫；只有明顯框歪或差太多時再拉一下。橙色區域跟住球從飛來、進筐到落下，白色區域只看籃網擺動。',
  '第一步：橙色框，跟住球从飞来、进筐到落下。': '第一步：橙色框，跟住球從飛來、進筐到落下。',
  '这样框刚好': '這樣框剛好',
  '框要比整块篮板宽一圈；上面高过篮板，下面低过网底，别框进地板和旁边的人。': '框要比整塊籃板寬一圈；上面高過籃板，下面低過網底，別框進地板和旁邊的人。',
  '别把半场、地板和两旁的人都框进去，旁边的动作会被误当成投篮。': '別把半場、地板和兩旁的人都框進去，旁邊的動作會被誤當成投籃。',
  '缩太小了': '縮太小了',
  '别只框着篮圈；球飞进来或落出网时容易跑出框，可能漏掉进球。': '別只框著籃圈；球飛進來或落出網時容易跑出框，可能漏掉進球。',
  '第二步：白色虚线框，只包住篮圈下面会晃的网。': '第二步：白色虛線框，只包住籃圈下面會晃的網。',
  '上沿对着篮圈，下沿比网底多留一点点，就能看清球有没有把网顶动。': '上沿對著籃圈，下沿比網底多留一點點，就能看清球有沒有把網頂動。',
  '别把整块篮板和篮下的人也框进去，影子和反光会被当成网在动。': '別把整塊籃板和籃下的人也框進去，影子和反光會被當成網在動。',
  '别只框住网口，下面的网兜也要放进去，球擦网时才能看见。': '別只框住網口，下面的網兜也要放進去，球擦網時才能看見。',
  '最省心：架在边线外或 45° 侧前方，斜着对准篮筐': '最省心：架在邊線外或 45° 側前方，斜著對準籃框',
  '手机架稳，镜头大约斜 30°～45°，高度尽量过肩；弧顶正中或两侧 45° 侧前方也一样好用，架稳过肩对准篮筐，避开篮板正后方和遮挡即可。这样能看见篮圈和网，也更容易看清是谁在投。': '手機架穩，鏡頭大約斜 30°～45°，高度盡量過肩；弧頂正中或兩側 45° 側前方也一樣好用，架穩過肩對準籃框，避開籃板正後方和遮擋即可。這樣能看見籃圈和網，也更容易看清是誰在投。',
  '45° 侧前方：斜着拍，篮圈和出手都看得见': '45° 側前方：斜著拍，籃圈和出手都看得見',
  '三脚架放在边线外，相对底线往篮筐斜约 45°，不是正对篮板、更不是篮板正后面。这个角度篮圈和投篮人的出手都能看见，比站在底线正中更容易认出是谁在投。': '三腳架放在邊線外，相對底線往籃框斜約 45°，不是正對籃板、更不是籃板正後面。這個角度籃圈和投籃人的出手都能看見，比站在底線正中更容易認出是誰在投。',
  '这几种摆法容易拍不清': '這幾種擺法容易拍不清',
  '别站在篮板正后面，别对着太阳或刺眼的大灯，也别拿手机边走边拍；篮圈被挡、画面太暗或一直晃，都会影响识别。': '別站在籃板正後面，別對著太陽或刺眼的大燈，也別拿手機邊走邊拍；籃圈被擋、畫面太暗或一直晃，都會影響辨識。',
  '三脚架别放太远': '三腳架別放太遠',
  '用普通 1× 镜头，把半场三分线到篮筐拍进去就够了。': '用普通 1× 鏡頭，把半場三分線到籃框拍進去就夠了。',
  '避开隔壁场的篮筐': '避開隔壁場的籃框',
  '镜头稍微往自己这边转，少拍进隔壁的篮筐和飞来的球。': '鏡頭稍微往自己這邊轉，少拍進隔壁的籃框和飛來的球。',
  '打全场：两台手机各看一头，都架稳': '打全場：兩台手機各看一頭，都架穩',
  '一台在左边线外斜着拍左篮筐，另一台在右边线外拍右篮筐。全程固定、不转镜头、不变焦；别让人拿着手机追着球跑，也别一台手机远拍全场。': '一台在左邊線外斜著拍左籃框，另一台在右邊線外拍右籃框。全程固定、不轉鏡頭、不變焦；別讓人拿著手機追著球跑，也別一台手機遠拍全場。',
  '不用同一秒开录': '不用同一秒開錄',
  '两边录完一起选进同一个项目；左右篮筐位置不同，记得分别看一下各自的默认框。': '兩邊錄完一起選進同一個專案；左右籃框位置不同，記得分別看一下各自的預設框。',
  '两边录完需在电脑端合入同一项目；左右篮筐位置不同，电脑端记得分别看一下各自的默认框。': '兩邊錄完需在電腦端合入同一專案；左右籃框位置不同，電腦端記得分別看一下各自的預設框。',
  '亮橙色篮球、光线够亮，软件更容易认': '亮橙色籃球、光線夠亮，軟體更容易認',
  '黑球、暗色花纹球，或迎着太阳拍时，球容易和背景混在一起。尽量选颜色鲜亮的球，手机顺着光拍。': '黑球、暗色花紋球，或迎著太陽拍時，球容易和背景混在一起。盡量選顏色鮮亮的球，手機順著光拍。',
  '视频怎么设置？': '影片怎麼設定？',
  '横屏选 1080p、30fps 及以上；手机支持的话可以用 60fps，画面更清楚。': '橫式選 1080p、30fps 及以上；手機支援的話可以用 60fps，畫面更清楚。',
  '不用特意开 4K': '不用特意開 4K',
  '4K 文件更大、分析也更慢；一般 1080p 就够用。': '4K 檔案更大、分析也更慢；一般 1080p 就夠用。',
  '架稳手机再开录': '架穩手機再開錄',
  '半场用 1 台，全场用 2 台。横屏、1080p 30fps 及以上，开录后别再碰手机。': '半場用 1 台，全場用 2 台。橫式、1080p 30fps 及以上，開錄後別再碰手機。',
  '中途自动分段没关系': '中途自動分段沒關係',
  '只要三脚架没挪，分出来的后续视频也能接着用，不用每段重画框。': '只要三腳架沒挪，分出來的後續影片也能接著用，不用每段重畫框。',
  '选好视频，看看自动框': '選好影片，看看自動框',
  '一般沿用系统的默认框就行；只在明显歪了或大小差很多时才拉一下，然后开始分析。': '一般沿用系統的預設框就行；只在明顯歪了或大小差很多時才拉一下，然後開始分析。',
  '传到电脑或本机标记': '傳到電腦或本機標記',
  '手机端可直接标记进球并导出集锦；需要自动框选与本地分析时，可将视频传到电脑端处理。': '手機端可直接標記進球並匯出精華；需要自動框選與本機分析時，可將影片傳到電腦端處理。',
  '挑好片段，导出集锦': '挑好片段，匯出精華',
  '分析结束后检查进球片段，再按需要导出整场或自己的集锦。': '分析結束後檢查進球片段，再按需要匯出整場或自己的精華。',
  '橙色区域跟住球从飞来、进筐到落下，白色区域只看篮网摆动。': '橙色區域跟住球從飛來、進筐到落下，白色區域只看籃網擺動。',
  '必进': '必進',
  '进球': '進球',
  '已确认 → 进球': '已確認 → 進球',
  '本页已审完': '本頁已審完',
  '更多筛选': '更多篩選',
  '依据详情': '依據詳情',
  '可能没进 · 没看到球穿过篮筐': '可能沒進 · 沒看到球穿過籃框',
  '人工确认：进': '人工確認：進',
  '人工确认：未进': '人工確認：未進',
  '人工确认：排除': '人工確認：排除',
  '篮筐复核：进': '籃框復核：進',
  '，球从网底落下': '，球從網底落下',
  '篮筐复核：进 · 篮网明显': '籃框復核：進 · 籃網明顯',
  '篮筐复核：进 · 待确认分档': '籃框復核：進 · 待確認分檔',
  '篮筐复核：没进': '籃框復核：沒進',
  '篮筐复核：未通过': '籃框復核：未透過',
  '疑似：网动偏弱': '疑似：網動偏弱',
  '疑似：校准样本不足': '疑似：校准樣本不足',
  '疑似：缺少篮网证据': '疑似：缺少籃網證據',
  '疑似：快速分析待确认': '疑似：快速分析待確認',
  '疑似：缺少精筛证据': '疑似：缺少精篩證據',
  '疑似：证据冲突': '疑似：證據衝突',
  '疑似：存在反证': '疑似：存在反證',
  '疑似：未确认穿筐': '疑似：未確認穿筐',
  '疑似：规则版本待确认': '疑似：規則版本待確認',
  '疑似：证据不足，待确认': '疑似：證據不足，待確認',
  '篮网明显摆动': '籃網明顯擺動',
  '已确认穿筐': '已確認穿筐',
  '篮筐复核未通过': '籃框復核未透過',
  '篮筐复核待确认': '籃框復核待確認',
  '没有看到球穿过篮筐': '沒有看到球穿過籃框',
  '球未从篮筐上方进入': '球未從籃框上方進入',
  '球偏离篮筐口': '球偏離籃框口',
  '球从篮网侧面出来': '球從籃網側面出來',
  '球在篮筐附近弹起': '球在籃框附近彈起',
  '没看清球从网底落下': '沒看清球從網底落下',
  '球从篮筐前方经过': '球從籃框前方經過',
  '球落下时篮网没有动': '球落下時籃網沒有動',
  '篮筐太小，请人工确认': '籃框太小，請人工確認',
  '可能没进 N · 没看到球穿过篮筐': '可能沒進 N · 沒看到球穿過籃框',
  '显示当前档位里的全部片段。': '顯示目前檔位里的全部片段。',
  '只看已经加了标签的片段。': '只看已經加了標籤的片段。',
  '只看还没加标签的片段，方便补标签。': '只看還沒加標籤的片段，方便補標籤。',
  '显示所有篮筐复核结果。': '顯示所有籃框復核結果。',
  '放大篮筐逐帧看过，球从网里穿过落下。': '放大籃框逐影格看過，球從網里穿過落下。',
  '篮筐附近没看清（被挡住、球太小），没法判断。': '籃框附近沒看清（被擋住、球太小），沒法判斷。',
  '看到球没进，或者球根本没从篮筐上方落下。': '看到球沒進，或者球根本沒從籃框上方落下。',
  '本次分析找到的所有片段，不分档。': '本次分析找到的所有片段，不分檔。',
  '系统有把握的进球：篮筐复核看到球进了，篮网也有明显摆动；你点过 ✓ 的也在这里。导出默认就用这一档。': '系統有把握的進球：籃框復核看到球進了，籃網也有明顯擺動；你點過 ✓ 的也在這裡。匯出預設就用這一檔。',
  '系统拿不准的，需要你看一眼：可能被人挡住、离得远看不清，或者证据互相矛盾。点 ✓ 进「进球」，点 ✕ 进「排除」。': '系統拿不准的，需要你看一眼：可能被人擋住、離得遠看不清，或者證據互相矛盾。點 ✓ 進「進球」，點 ✕ 進「排除」。',
  '系统亲眼看到没进的（弹出来、偏到筐外、从侧边飞出），加上你点过 ✕ 的。默认不导出，可以随时恢复。': '系統親眼看到沒進的（彈出來、偏到筐外、從側邊飛出），加上你點過 ✕ 的。預設不匯出，可以隨時恢復。',
  '按标签、篮筐复核结果再细分。': '按標籤、籃框復核結果再細分。',
  '整个片段里没看到球穿过篮筐，大多数没进；为了不漏掉真进球没有直接排除，收在最底下，想看再点开。': '整個片段裡沒看到球穿過籃框，大多數沒進；為了不漏掉真進球沒有直接排除，收在最底下，想看再點開。',
  '整个片段里没看到球穿过篮筐，大多数没进；为了不漏掉真进球先收在最底下，想看再点开。': '整個片段裡沒看到球穿過籃框，大多數沒進；為了不漏掉真進球先收在最底下，想看再點開。',
  '档位': '檔位',
  '＋标签': '＋標籤',
  '保留 · 进': '保留 · 進',
  '排除 · 没进': '排除 · 沒進',
  '跳过 Z': '略過 Z',
  '指定投篮人，按住 {modifier} 使用第二组键位': '指定投籃人，按住 {modifier} 使用第二組鍵位',
  '跳过 (Z)': '略過 (Z)',
  '回到导出 →': '回到匯出 →',
  '选择标签 · 可多选': '選擇標籤 · 可多選',
  '跳过（留在疑似）': '略過（留在疑似）',
  '切换第 N 个标签；Shift+数字只留一个': '切換第 N 個標籤；Shift+數字只留一個',
  '勾选档位和标签决定导哪些；想细调，就去审核页看着视频改。': '勾選檔位和標籤決定導哪些；想細調，就去審核頁看著影片改。',
  '先勾档位，再按标签缩小（可不选）': '先勾檔位，再按標籤縮小（可不選）',
  '下一步选择保存位置。': '下一步選擇儲存位置。',
  '判没进': '判沒進',
  '已确认 → 必进': '已確認 → 必進',
  '判没进 → 排除': '判沒進 → 排除',
  '请在弹出的窗口中选择保存位置': '請在彈出的視窗中選擇儲存位置',
  '找回保存窗口': '找回儲存視窗',
  '第三方开源许可': '第三方開源授權',
  '已调整': '已調整',
  '重叠': '重疊',
  '诊断信息暂时不可用。': '診斷資訊暫時不可用。',
  '反馈与诊断': '意見回饋與診斷',
  '遇到问题时，把下面的信息发给我们。已隐藏你的用户名和文件路径。': '遇到問題時，把下面的資訊發給我們。已隱藏你的使用者名和檔案路徑。',
  '已复制': '已複製',
  '在 GitHub 反馈': '在 GitHub 意見回饋',
  '反馈': '意見回饋',
  'BHE 诊断信息': 'BHE 診斷資訊',
  '厂商': '廠商',
  '手机型号': '手機型號',
  'CPU 架构': 'CPU 架構',
  '总内存': '總記憶體',
  '可用内存': '可用記憶體',
  '可用存储': '可用存儲',
  '屏幕尺寸': '螢幕尺寸',
  '语言': '語言',
  '当前错误': '目前錯誤',
  '最近的运行日志': '最近的執行記錄檔',
  '没有找到运行日志': '沒有找到執行記錄檔',
  '运行日志暂不可用': '執行記錄檔暫不可用',
  '复制失败，请重试。': '複製失敗，請重試。',
  '无法打开反馈入口，请先复制诊断信息。': '無法打開意見回饋入口，請先複製診斷資訊。',
  '手机存储空间不足，请清理后重试。': '手機存儲空間不足，請清理後重試。',
  '没有读取这个文件的权限，请重新选择。': '沒有讀取這個檔案的權限，請重新選擇。',
  '更新安装包找不到了，请重新下载。': '更新安裝包找不到了，請重新下載。',
  '文件找不到了，请重新选择。': '檔案找不到了，請重新選擇。',
  '设置无效，请检查视频范围后重试。': '設定無效，請檢查影片範圍後重試。',
  '这个视频的格式手机无法处理。': '這個影片的格式手機無法處理。',
  '出错了：视频分析未完成，请重试。': '出錯了：影片分析未完成，請重試。',
  '出错了：视频导出未完成，请重试。': '出錯了：影片匯出未完成，請重試。',
  '无法打开分享面板，请重试。': '無法打開分享面板，請重試。',
  '无法保存到相册，请重试。': '無法儲存到相冊，請重試。',
  '没有相册保存权限，请在系统设置中允许 BHE 添加照片。': '沒有相冊儲存權限，請在系統設定中允許 BHE 添加照片。',
  '出错了：更新操作未完成，请重试。': '出錯了：更新操作未完成，請重試。',
  '出错了：操作未完成，请重试。': '出錯了：操作未完成，請重試。',
  '项目信息': '專案資訊',
  '原视频文件名': '原影片檔案名',
  '拍摄时间': '拍攝時間',
  '分辨率 / 帧率': '解析度 / 影格率',
  '视频格式': '影片格式',
  '文件大小': '檔案大小',
  '分析时间': '分析時間',
  '候选数': '候選數',
  '杜比视界': '杜比視界',
  '杜比视界视频转码失败，无法导出画面。': '杜比視界影片轉碼失敗，無法匯出畫面。',
  '时长': '時長',
  '项目名称': '專案名稱',
  '视频导入失败，请重新选择': '影片匯入失敗，請重新選擇',
  '重命名项目': '重命名專案',
  '项目列表': '專案列表',
  '还没有项目': '還沒有專案',
  '重试': '重試',
  '关闭项目': '關閉專案',
  '当前': '目前',
  '分析中断': '分析中斷',
  '加载项目失败': '載入專案失敗',
  '删除未完成，部分文件可能已移除，请刷新项目列表。': '刪除未完成，部分檔案可能已移除，請重新整理專案列表。',
  '部分项目读取失败，查看反馈': '部分專案讀取失敗，查看意見回饋',
  '新建项目，或从最近项目中打开一个': '新建專案，或從最近專案中打開一個',
  '将删除项目及应用内视频副本、封面和导出文件；不会删除原视频或相册中的文件。': '將刪除專案及應用內影片副本、封面和匯出檔案；不會刪除原影片或相冊中的檔案。',
  '输出方式': '輸出方式',
  '导出历史': '匯出歷史',
  '暂无导出记录': '暫無匯出記錄',
  '查看最近 3 条': '查看最近 3 條',
  '本机文件不可用': '本機檔案不可用',
  '已保存到相册，请在相册查看': '已儲存到相冊，請在相冊查看',
  '已保存到相册': '已儲存到相冊',
  '视频已导出，历史记录保存失败。': '影片已匯出，歷史記錄儲存失敗。',
  '已保存到相册，历史记录更新失败。': '已儲存到相冊，歷史記錄更新失敗。',
  '标签': '標籤',
  '开始导出': '開始匯出',
  '每个片段原样导出': '每個片段原樣匯出',
  '分别保存每个保留片段': '分別儲存每個保留片段',
  '合并成一个视频': '合併成一個影片',
  '按时间拼成一条集锦': '按時間拼成一條精華',
  '按标签合成，含未标记': '按標籤合成，含未標記',
  '保存全部到相册': '儲存全部到相冊',
  '按标签合成完成': '按標籤合成完成',
  '部分导出已完成': '部分匯出已完成',
  '重命名球员': '重命名球員',
  '重命名标签': '重命名標籤',
  '确认移除标签？': '確認移除標籤？',
  '名称不能为空': '名稱不能為空',
  '已有同名名单，请换一个名称': '已有同名名單，請換一個名稱',
  '该名单已有同名球友，请修改姓名或选择已有球友。': '該名單已有同名球友，請修改姓名或選擇已有球友。',
  '正在切换项目，请稍候': '正在切換專案，請稍候',
  '本次审核未保存': '本次審核未儲存',
  '已有同名球员': '已有同名球員',
  '已标记的': '已標記的',
  '个片段会变成未标记。': '個片段會變成未標記。',
  '撤销上一步': '復原上一步',
  '撤销': '復原',
  '已设标签': '已設標籤',
  '已改时长': '已改時長',
  '已改备注': '已改備注',
  '已撤销': '已復原',
  '保存失败，请重试': '儲存失敗，請重試',
  '检查分析引擎': '檢查分析引擎',
  '可多选': '可多選',
  '本次导出会包含这些片段。': '本次匯出會包含這些片段。',
  '仍然导出': '仍然匯出',
  '展开': '展開',
  '从视频开头算起': '從影片開頭算起',
  '保留 ÷ 候选，粗略估算，非真实命中率': '保留 ÷ 候選，粗略估算，非真實命中率',
  '引擎自检': '引擎自檢',
  '分析引擎缺少模型加载依赖，请安装最新版本的应用，仍然不行请发送诊断信息。': '分析引擎缺少模型載入依賴，請安裝最新版本的應用，仍然不行請發送診斷資訊。',
  '分析引擎在这台电脑上无法启动（运行库初始化失败）。请先安装最新的 VC++ 运行库后重启电脑，仍然不行请把 CPU 型号和诊断信息发给我们。': '分析引擎在這台電腦上無法啓動（執行庫初始化失敗）。請先安裝最新的 VC++ 執行庫後重啓電腦，仍然不行請把 CPU 型號和診斷資訊發給我們。',
  '分析引擎在这台电脑上无法启动（运行库初始化失败）。请检查或重新安装应用，仍然不行请把系统版本、CPU 型号和诊断信息发给我们。': '分析引擎在這台電腦上無法啓動（執行庫初始化失敗）。請檢查或重新安裝應用，仍然不行請把系統版本、CPU 型號和診斷資訊發給我們。',
  '已调整时长': '已調整時長',
  '与上一段重叠': '與上一段重疊',
  '视频不可用': '影片不可用',
  '正在读取视频信息，大文件可能需要几秒。': '正在讀取影片資訊，大檔案可能需要幾秒。',
  '正在保存视频到本机，大文件可能需要几秒。': '正在儲存影片到本機，大檔案可能需要幾秒。',
  '正在识别篮筐区域，大文件可能需要几秒。': '正在辨識籃框區域，大檔案可能需要幾秒。',
  '导出成功，部分音轨无法保留': '匯出成功，部分音軌無法保留',
  '视频文件找不到了，请重新选择原视频。': '影片檔案找不到了，請重新選擇原影片。',
  '这个视频无法播放，请重新选择原视频。': '這個影片無法播放，請重新選擇原影片。',
  '所选视频与项目记录不一致，请选择原始视频。': '所選影片與專案記錄不一致，請選擇原始影片。',
  '重新选择视频': '重新選擇影片',
  '正在重新选择视频': '正在重新選擇影片',
  '如果 BHE 对你有帮助': '如果 BHE 對你有說明',
  '如果 BHE 帮你省下了一些剪辑时间，欢迎在 GitHub 点个 Star，也可以分享给球友，让更多人知道这个项目。谢谢支持！': '如果 BHE 幫你省下了一些剪輯時間，歡迎在 GitHub 點個 Star，也可以分享給球友，讓更多人知道這個專案。謝謝支援！',
  '以后再说': '以後再說',
  '分享给球友': '分享給球友',
  '去 GitHub 点个 Star': '去 GitHub 點個 Star',
  '我在用 BHE 整理篮球比赛集锦，推荐你看看：': '我在用 BHE 整理籃球比賽精華，推薦你看看：',
  '分析失败': '分析失敗',
  '添加标签': '添加標籤',
  '例如：科比、罗斯': '例如：科比、羅斯',
  '上一个候选': '上一個候選',
  '下一个候选': '下一個候選',
  '如果方便，建议先用剪辑工具压缩后再导入。也可以继续，原视频不会被修改。': '如果方便，建議先用剪輯工具壓縮後再匯入。也可以繼續，原影片不會被修改。',
  '进球前后时间会以每个候选的进球时刻为中心计算。': '進球前後時間會以每個候選的進球時刻為中心計算。',
  '关闭时自动保留手动调整的范围': '關閉時自動保留手動調整的範圍',
  '检测区域': '檢測區域',
  '选中': '選取',
  '以下是自动生成候选的默认范围，审核时仍可单独调整片段。': '以下是自動生成候選的預設範圍，審核時仍可單獨調整片段。',
  '恢复默认': '恢復預設',
  '重新加载视频': '重新載入影片',
  '补漏': '補漏',
  '重新配置分析区域和范围': '重新配置分析區域和範圍',
  '重新分析当前视频': '重新分析目前影片',
  '快速分析 · 可能漏检': '快速分析 · 可能漏檢',
  '快速分析未找到候选 · 可能漏检': '快速分析未找到候選 · 可能漏檢',
  '候选片段没有成功恢复，请重试加载，不需要重新分析视频。': '候選片段沒有成功恢復，請重試載入，不需要重新分析影片。',
  '快速分析未计算': '快速分析未計算',
  '快速分析不会拟合完整轨迹；切换到标准分析后才会计算。': '快速分析不會擬合完整軌跡；切換到標準分析後才會計算。',
  '标准分析未获得足够的有效轨迹点，无法可靠预测落点。': '標準分析未獲得足夠的有效軌跡點，無法可靠預測落點。',
  '默认片段总长': '預設片段總長',
  '未设置': '未設定',
  '已设置': '已設定',
  '自动推荐': '自動推薦',
  '默认扫描完整视频。播放视频后设定起点和终点，可排除热身或结束部分。': '預設掃描完整影片。播放影片後設定起點和終點，可排除熱身或結束部分。',
  '跳过热身或无关片段，修改会自动保存。': '略過熱身或無關片段，修改會自動儲存。',
  '视频加载失败，请重新进入此步骤。': '影片載入失敗，請重新進入此步驟。',
  '拖动下方两个手柄，视频会跳到正在调整的位置。': '拖曳下方兩個手柄，影片會跳到正在調整的位置。',
  '预览加载失败，请重新生成。': '預覽載入失敗，請重新生成。',
  '起点': '起點',
  '终点': '終點',
  '投篮区': '投籃區',
  '篮网': '籃網',
  '还没有视频': '還沒有影片',
  '切换视频来源': '切換影片來源',
  '切换到': '切換到',
  '已选': '已選',
  '正在恢复项目': '正在恢復專案',
  '正在加载候选片段和审核记录。': '正在載入候選片段和審核記錄。',
  '项目数据加载失败': '專案資料載入失敗',
  '正在等待候选片段': '正在等待候選片段',
  '分析完成后会显示候选片段。': '分析完成後會顯示候選片段。',
  '没有匹配的候选': '沒有匹配的候選',
  '当前筛选条件下没有片段。': '目前篩選條件下沒有片段。',
  '暂未找到候选片段': '暫未找到候選片段',
  '还没有分析结果': '還沒有分析結果',
  '快速模式可能漏检，建议用标准模式重新分析。': '快速模式可能漏檢，建議用標準模式重新分析。',
  '重新分析直接使用当前配置；重新配置可以修改分析范围和篮筐区域。': '重新分析直接使用目前配置；重新配置可以修改分析範圍和籃框區域。',
  '先导入视频并完成配置，再开始分析。': '先匯入影片並完成配置，再開始分析。',
  '去导入视频': '去匯入影片',
  '设置标签': '設定標籤',
  '未标记': '未標記',
  '上次分析没有完成': '上次分析沒有完成',
  '已有候选可以继续使用，也可以重新分析': '已有候選可以繼續使用，也可以重新分析',
  '分析进行中': '分析進行中',
  '剩余约': '剩餘約',
  '重试分析': '重試分析',
  '切换上一个 / 下一个候选片段': '切換上一個 / 下一個候選片段',
  '左右拖动视频': '左右拖曳影片',
  '拖动预览位置，松手后跳转到对应时间': '拖曳預覽位置，鬆手後跳轉到對應時間',
  '点击视频': '點選影片',
  '播放或暂停当前片段': '播放或暫停目前片段',
  '选中 / 不选': '選取 / 不選',
  '完成当前候选后自动进入下一个': '完成目前候選後自動進入下一個',
  '检查视频': '檢查影片',
  '准备本地模型': '準備本機模型',
  '扫描视频': '掃描影片',
  '生成候选': '生成候選',
  '精筛候选': '精篩候選',
  '保存结果': '儲存結果',
  '正在检查视频': '正在檢查影片',
  '上次分析尚未确认停止，暂时不能导出。': '上次分析尚未確認停止，暫時不能匯出。',
  '正在分析，请等待分析结束。': '正在分析，請等待分析結束。',
  '正在导出，请等待导出结束。': '正在匯出，請等待匯出結束。',
  '上次任务尚未确认结束，请先确认停止。': '上次任務尚未確認結束，請先確認停止。',
  '正在准备本地模型': '正在準備本機模型',
  '上次分析尚未确认停止，暂时不能开始新分析。': '上次分析尚未確認停止，暫時不能開始新分析。',
  '请先复制诊断信息；若仍无法确认，请在系统设置中强制停止 BHE，重新打开后检查项目。': '請先複製診斷資訊；若仍無法確認，請在系統設定中強制停止 BHE，重新打開後檢查專案。',
  '正在准备本地分析': '正在準備本機分析',
  '正在分析视频': '正在分析影片',
  '正在生成低分辨率代理视频': '正在生成低解析度代理影片',
  '正在快速扫描视频': '正在快速掃描影片',
  '快速扫描完成，未发现候选': '快速掃描完成，未發現候選',
  '正在分析候选': '正在分析候選',
  '正在写入分析结果': '正在寫入分析結果',
  '正在保存项目': '正在儲存專案',
  '正在保存视频到本机': '正在儲存影片到本機',
  '大文件可能需要几秒': '大檔案可能需要幾秒',
  '正在准备合并导出': '正在準備合併匯出',
  '正在结束上一次导出': '正在結束上一次匯出',
  '上次任务尚未确认结束，暂时不能开始新的同类任务。': '上次任務尚未確認結束，暫時不能開始新的同類任務。',
  '请先复制诊断信息；若仍无法确认，请在系统设置中强制停止 BHE，重新打开后检查项目和已导出文件。': '請先複製診斷資訊；若仍無法確認，請在系統設定中強制停止 BHE，重新打開後檢查專案和已匯出檔案。',
  '再次尝试停止': '再次嘗試停止',
  '检查停止状态': '檢查停止狀態',
  '诊断与复制': '診斷與複製',
  '上次任务仍在运行，请稍候或再次尝试停止。': '上次任務仍在執行，請稍候或再次嘗試停止。',
  '无法确认上次任务是否停止。': '無法確認上次任務是否停止。',
  '这个输出文件正在导出，请稍后重试。': '這個輸出檔案正在匯出，請稍後重試。',
  '上一次导出尚未结束，请稍后重试。': '上一次匯出尚未結束，請稍後重試。',
  '合并导出完成': '合併匯出完成',
  '导出已取消': '匯出已取消',
  '已导出': '已匯出',
  '已保存': '已儲存',
  '当前平台尚未注册视频导出模块。': '目前平台尚未註冊影片匯出模塊。',
  '当前平台尚未注册合并导出模块。': '目前平台尚未註冊合併匯出模塊。',
  '当前平台尚未注册相册保存模块。': '目前平台尚未註冊相冊儲存模塊。',
  '正在取消任务并关闭项目…': '正在取消任務並關閉專案…',
  '移动端分析失败': '移動端分析失敗',
  '移动端本地分析引擎尚未接入，请先完成 ONNX/Rust 运行时集成。': '移動端本機分析引擎尚未接入，請先完成 ONNX/Rust 執行時集成。',
  '移动端视频剪辑引擎尚未接入。': '移動端影片剪輯引擎尚未接入。',
  '视频检查未通过或耗时过长，请重新选择可正常播放的原视频。': '影片檢查未透過或耗時過長，請重新選擇可正常播放的原影片。',
  '项目包无法打开：': '專案包無法打開：',
  '读取本地项目失败：': '讀取本機專案失敗：',
  '无法恢复原生分析任务：': '無法恢復原生分析任務：',
  '所选视频的分辨率或时长与项目记录不一致，请选择同一段原视频。': '所選影片的解析度或時長與專案記錄不一致，請選擇同一段原影片。',
  '所选视频文件与项目记录不一致，请选择原始视频。': '所選影片檔案與專案記錄不一致，請選擇原始影片。',
  '请先重新选择原视频。': '請先重新選擇原影片。',
  '没有符合条件的保留片段。': '沒有符合條件的保留片段。',
  '请先选择视频并设置投篮分析区、篮网检测区。': '請先選擇影片並設定投籃分析區、籃網檢測區。',
  '没有找到候选片段。建议检查检测区域或分析范围后重新分析。': '沒有找到候選片段。建議檢查檢測區域或分析範圍後重新分析。',
  '上次分析未完成，可以重新开始。': '上次分析未完成，可以重新開始。',
  '请先等待当前操作结束或取消正在运行的任务': '請先等待目前操作結束或取消正在執行的任務',
  '分析期间请保持 BHE 在前台并保持屏幕亮起。锁屏或切到后台可能导致分析变慢或暂停。': '分析期間請保持 BHE 在前景並保持螢幕亮起。鎖屏或切到背景可能導致分析變慢或暫停。',
  '视频已就绪': '影片已就緒',
  '视频检查未通过': '影片檢查未透過',
  '读取视频信息': '讀取影片資訊',
  '读取文件大小': '讀取檔案大小',
  '正在识别篮筐区域': '正在辨識籃框區域',
  '无法读取该视频，请换一个视频重试。': '無法讀取該影片，請換一個影片重試。',
  '项目已打开，请重新选择原视频后继续。': '專案已打開，請重新選擇原影片後繼續。',
  '项目已打开，请重新选择原视频后继续': '專案已打開，請重新選擇原影片後繼續',
  '项目已打开，但当前原视频与项目记录不一致，请重新选择原视频。': '專案已打開，但目前原影片與專案記錄不一致，請重新選擇原影片。',
  '未找到仍在运行的原生分析任务，可重新分析。': '未找到仍在執行的原生分析任務，可重新分析。',
  '本地模型准备超过 60 秒，请检查存储空间后重试。': '本機模型準備超過 60 秒，請檢查存儲空間後重試。',
  '本地模型准备超时，请检查设备存储空间后重试。': '本機模型準備超時，請檢查設備存儲空間後重試。',
  '本地模型复制不完整，请重试。': '本機模型複製不完整，請重試。',
  '当前设备未注册移动端分析模块。': '目前設備未註冊移動端分析模塊。',
  '项目数据太大，无法在手机上导入。': '專案資料太大，無法在手機上匯入。',
  '无法导入项目，请重新选择 .bhe 或 .json 文件。': '無法匯入專案，請重新選擇 .bhe 或 .json 檔案。',
  '项目包缺少 project.json': '專案包缺少 project.json',
  '当前平台不支持打开文件目录': '目前平台不支援打開檔案目錄',
  '配置草稿加载失败': '配置草稿載入失敗',
  '配置草稿保存失败': '配置草稿儲存失敗',
  '确认后保存检测区域并开始分析；已有候选将被当前配置替换。': '確認後儲存檢測區域並開始分析；已有候選將被目前配置替換。',
  '支持 MP4、MOV、M4V、AVI、MKV。原始视频不会被修改或上传。': '支援 MP4、MOV、M4V、AVI、MKV。原始影片不會被修改或上傳。',
  '篮网检测区': '籃網檢測區',
  '当前编辑白色篮网区域：覆盖篮圈下方到网底，尽量不要包含篮板、球员或地面。': '目前編輯白色籃網區域：覆蓋籃圈下方到網底，盡量不要包含籃板、球員或地面。',
  '当前编辑橙色投篮分析区域：覆盖来球轨迹、篮圈和篮网下方的落球范围。': '目前編輯橙色投籃分析區域：覆蓋來球軌跡、籃圈和籃網下方的落球範圍。',
  '恢复篮网区': '恢復籃網區',
  '恢复投篮区': '恢復投籃區',
  '暂无法估算': '暫無法估算',
  '重试加载': '重試載入',
  '显示全部': '顯示全部',
  '全部候选': '全部候選',
  '待审核': '待審核',
  '已确认': '已確認',
  '当前候选被纳入审核列表的主要原因。': '目前候選被納入審核列表的主要原因。',
  '撤销上一次审核 (Cmd/Ctrl+Z)': '復原上一次審核 (Cmd/Ctrl+Z)',
  '调整片段范围': '調整片段範圍',
  '筛选候选': '篩選候選',
  '候选预览': '候選預覽',
  '原视频': '原影片',
  'ONNX Runtime 初始化失败': 'ONNX Runtime 初始化失敗',
  'Android 原生推理库无法加载': 'Android 原生推理庫無法載入',
  'Rust Runtime 无法加载模型或 ONNX Runtime': 'Rust Runtime 無法載入模型或 ONNX Runtime',
  '视频解码不完整': '影片解碼不完整',
  '已有分析任务正在运行': '已有分析任務正在執行',
  '分析参数无效': '分析參數無效',
  '视频片段参数无效': '影片片段參數無效',
  '媒体路径无效': '媒體路徑無效',
  '没有保存到相册的权限': '沒有儲存到相冊的權限',
  '保存到相册失败': '儲存到相冊失敗',
  '导出失败': '匯出失敗',
  '合并导出失败': '合併匯出失敗',
  '关闭': '關閉',
  '最大化 / 还原': '最大化 / 還原',
  '切换浅色主题': '切換淺色主題',
  '切换深色主题': '切換深色主題',
  '保存': '儲存',
  '删除项目？': '刪除專案？',
  '删除项目': '刪除專案',
  '删除': '刪除',
  '删除标签？': '刪除標籤？',
  '删除“': '刪除“',
  '删除当前项目？': '刪除目前專案？',
  '当前项目': '目前專案',
  '当前项目没有视频': '目前專案沒有影片',
  '项目': '專案',
  '导入': '匯入',
  '审核': '審核',
  '导出': '匯出',
  '重试导出': '重試匯出',
  '合并导出': '合併匯出',
  '分别导出': '分別匯出',
  '返回审核': '返回審核',
  '分别保存每个片段': '分別儲存每個片段',
  '只为选中的标签生成视频，不限时按全部标签分组': '只為選取的標籤生成影片，不限時按全部標籤分組',
  '不导出': '不匯出',
  '没有可导出的片段': '沒有可匯出的片段',
  '默认只导进球': '預設只導進球',
  '还不能自动判进球，先含疑似': '還不能自動判進球，先含疑似',
  '筛选': '篩選',
  '没有片段': '沒有片段',
  '没有符合筛选的片段': '沒有符合篩選的片段',
  '已按球员标签筛选': '已按球員標籤篩選',
  '已按篮筐复核筛选': '已按籃框復核篩選',
  '已按球员标签和篮筐复核筛选': '已按球員標籤和籃框復核篩選',
  '这台手机的分析还不能自动确认进球。你在「疑似」里点「选中」的会出现在这里。': '這台手機的分析還不能自動確認進球。你在「疑似」里點「選取」的會出現在這裡。',
  '这台手机的分析还不能自动确认进球。你在「疑似」里点「进球」的会出现在这里。': '這台手機的分析還不能自動確認進球。你在「疑似」里點「進球」的會出現在這裡。',
  '已判进球': '已判進球',
  '已标分值': '已標分值',
  '改判进球': '改判進球',
  '手动未进': '手動未進',
  '复核未进': '復核未進',
  '进球 / 未进': '進球 / 未進',
  '只处理你还没判过的片段，标完进「未进」，点左下角撤销可以一次全部恢复。': '只處理你還沒判過的片段，標完進「未進」，點左下角復原可以一次全部恢復。',
  '还没有进球': '還沒有進球',
  '恢复·算进球': '恢復·算進球',
  '疑似审完了': '疑似審完了',
  '先扫一眼': '先掃一眼',
  '折叠区约 5–15% 仍可能是真进球，建议先扫一眼。': '折疊區約 5–15% 仍可能是真進球，建議先掃一眼。',
  '只处理你还没判过的片段，标完进「排除」，点左下角撤销可以一次全部恢复。': '只處理你還沒判過的片段，標完進「排除」，點左下角復原可以一次全部恢復。',
  '全部标为没进': '全部標為沒進',
  '全部标为非投篮': '全部標為非投籃',
  '按投篮人分组': '按投籃人分組',
  '竖屏 9:16 跟球': '直式 9:16 跟球',
  '清除投篮人归属': '清除投籃人歸屬',
  '归属投篮人 1–10': '歸屬投籃人 1–10',
  '归属投篮人 11–18': '歸屬投籃人 11–18',
  '先看进筐前后': '先看進筐前後',
  '拖动调整投篮人顺序': '拖曳調整投籃人順序',
  '导出范围': '匯出範圍',
  '当前保留': '目前保留',
  '播放/暂停': '播放/暫停',
  '范围': '範圍',
  '后': '後',
  '暂停': '暫停',
  '后退': '後退',
  '前进': '前進',
  '重播当前片段': '重播目前片段',
  '循环播放': '循環播放',
  '开启循环播放': '開啓循環播放',
  '关闭循环播放': '關閉循環播放',
  '批量设置片段时长': '批次設定片段時長',
  '进球前': '進球前',
  '进球后': '進球後',
  '覆盖手动调整过的片段': '覆蓋手動調整過的片段',
  '关闭时会保留手动调整的范围': '關閉時會保留手動調整的範圍',
  '应用': '應用',
  '补漏候选': '補漏候選',
  '补漏片段': '補漏片段',
  '已定位到原视频当前时间。调整起止时间后加入候选。': '已定位到原影片目前時間。調整起止時間後加入候選。',
  '加入候选': '加入候選',
  '候选备注': '候選備注',
  '例如：补篮、擦框、镜头遮挡': '例如：補籃、擦框、鏡頭遮擋',
  '重新分析当前视频？': '重新分析目前影片？',
  '快速分析可能漏检，建议改用标准模式重新分析。当前候选会在新结果成功后替换，原始视频不会被删除。': '快速分析可能漏檢，建議改用標準模式重新分析。目前候選會在新結果成功後替換，原始影片不會被刪除。',
  '重新分析会替换当前候选列表，但不会删除原始视频。': '重新分析會替換目前候選列表，但不會刪除原始影片。',
  '用标准模式重新分析': '用標準模式重新分析',
  '用视频控制确认时间，再拖动两端确定要审核的片段。': '用影片控制確認時間，再拖曳兩端確定要審核的片段。',
  '加入审核列表': '加入審核列表',
  '先用上方视频找到位置，再拖动滑杆两端微调片段起止。': '先用上方影片找到位置，再拖曳滑桿兩端微調片段起止。',
  '松手后继续播放': '鬆手後繼續播放',
  '松手后定位并暂停': '鬆手後定位並暫停',
  '候选片段': '候選片段',
  '候选置信度': '候選置信度',
  '轨迹评分': '軌跡評分',
  '预测评分': '預測評分',
  '轨迹穿框': '軌跡穿框',
  '反弹判断': '反彈判斷',
  '收起候选列表': '收起候選列表',
  '打开候选列表': '打開候選列表',
  '关闭标注': '關閉標注',
  '打开标注': '打開標注',
  '退出横屏审核': '退出橫式審核',
  '静音': '靜音',
  '静音 / 取消静音': '靜音 / 取消靜音',
  '取消静音': '取消靜音',
  '选择球员标签': '選擇球員標籤',
  '不选': '不選',
  '还没有候选片段': '還沒有候選片段',
  '先完成视频分析，结果会自动出现在这里。': '先完成影片分析，結果會自動出現在這裡。',
  '分析没有找到候选，也可以手动补一个片段。': '分析沒有找到候選，也可以手動補一個片段。',
  '返回项目': '返回專案',
  '候选判断依据': '候選判斷依據',
  '综合置信度': '綜合置信度',
  '轨迹分数': '軌跡分數',
  '穿框分数': '穿框分數',
  '篮网运动': '籃網運動',
  '轨迹点': '軌跡點',
  '算法结论': '算法結論',
  '审核提示': '審核提示',
  '颜色说明': '顏色說明',
  '绿色：确认穿框点': '綠色：確認穿框點',
  '橙色：篮球轨迹、当前位置或推定穿框点': '橙色：籃球軌跡、目前位置或推定穿框點',
  '最终是否保留由你审核决定，算法结果只是候选建议。': '最終是否保留由你審核決定，算法結果只是候選建議。',
  '快捷键\\nSpace  播放/暂停\\nL  循环当前\\nA  显示/关闭标注\\n↑ / ↓  切换候选\\n← / →  快退/快进 2 秒 · 加 Shift 每次 0.1 秒\\nC / Enter  保留\\nX / ` / Backspace  排除\\n1–9、Q–P  设置球员标签 · 0  清除\\nCmd/Ctrl+Z  撤销': '快速鍵\\nSpace  播放/暫停\\nL  循環目前\\nA  顯示/關閉標注\\n↑ / ↓  切換候選\\n← / →  快退/快進 2 秒 · 加 Shift 每次 0.1 秒\\nC / Enter  保留\\nX / ` / Backspace  排除\\n1–9、Q–P  設定球員標籤 · 0  清除\\nCmd/Ctrl+Z  復原',
  '未命名项目': '未命名專案',
  '新建项目': '新建專案',
  '原始视频不可用，无法预览片段范围': '原始影片不可用，無法預覽片段範圍',
  '预测篮球继续下落后的落点是否接近篮筐中心，不是进球概率。': '預測籃球繼續下落後的落點是否接近籃框中心，不是進球概率。',
  '补漏片段没有模型预测评分。': '補漏片段沒有模型預測評分。',
  '复核': '復核',
  '系统说明': '系統說明',
  '写备注': '寫備注',
  '编辑备注': '編輯備注',
  '球员标签': '球員標籤',
  '球员：': '球員：',
  '备注': '備注',
  '记录这个候选的情况': '記錄這個候選的情況',
  '保存备注': '儲存備注',
  '新建球员标签': '新建球員標籤',
  '还没有球员标签。': '還沒有球員標籤。',
  '选择球员': '選擇球員',
  '清除标签': '清除標籤',
  '应用标签': '應用標籤',
  '移除此标签的片段数': '移除此標籤的片段數',
  '多标签片段分别计入各标签': '多標籤片段分別計入各標籤',
  '疑似进球': '疑似進球',
  '疑似未进': '疑似未進',
  '需要审核': '需要審核',
  '篮网运动较弱': '籃網運動較弱',
  '可能反弹': '可能反彈',
  '可能横向离开': '可能橫向離開',
  '投篮轨迹不足': '投籃軌跡不足',
  '证据不足，建议人工确认': '證據不足，建議人工確認',
  '保存到相册': '儲存到相冊',
  '最近导出': '最近匯出',
  '还没有导出记录': '還沒有匯出記錄',
  '完成一次导出后，历史记录会出现在这里。': '完成一次匯出後，歷史記錄會出現在這裡。',
  '本次输出使用启动导出时的片段列表，之后的审核修改用于下一次导出。': '本次輸出使用啓動匯出時的片段列表，之後的審核修改用於下一次匯出。',
  '导出任务在后台运行，返回审核后仍可继续修改候选。': '匯出任務在背景執行，返回審核後仍可繼續修改候選。',
  '导出会包含所有当前保留的候选；已排除片段不会进入输出。': '匯出會包含所有目前保留的候選；已排除片段不會進入輸出。',
  '视频': '影片',
  '打开目录': '打開目錄',
  '无法打开目录': '無法打開目錄',
  '选择视频': '選擇影片',
  '继续选择': '繼續選擇',
  '更换当前视频？': '更換目前影片？',
  '更换视频会创建一个新的分析项目，当前项目和审核记录会保留。': '更換影片會建立一個新的分析專案，目前專案和審核記錄會保留。',
  '这个视频可能需要较长时间': '這個影片可能需要較長時間',
  '继续导入': '繼續匯入',
  '应用新配置？': '應用新配置？',
  '放弃草稿': '放棄草稿',
  '继续配置': '繼續配置',
  '选择原始视频': '選擇原始影片',
  '应用并重新分析': '應用並重新分析',
  '检测到上次未完成的配置。': '檢測到上次未完成的配置。',
  '视频已准备好': '影片已準備好',
  '视频体量偏大，处理时间会比普通视频更长': '影片體量偏大，處理時間會比普通影片更長',
  '视频体量较大，后续处理可能需要较长时间': '影片體量較大，後續處理可能需要較長時間',
  '默认分析全片。拖动范围手柄排除热身、暂停或比赛结束部分，修改会自动保存在当前草稿。': '預設分析全片。拖曳範圍手柄排除熱身、暫停或比賽結束部分，修改會自動儲存在目前草稿。',
  '系统会先自动识别篮筐。橙色区域用于球轨迹，白色区域只覆盖篮网摆动范围；拖动或缩放后会自动保存到草稿。': '系統會先自動辨識籃框。橙色區域用於球軌跡，白色區域只覆蓋籃網擺動範圍；拖曳或縮放後會自動儲存到草稿。',
  '候选片段长度': '候選片段長度',
  '标准分析': '標準分析',
  '快速分析使用低规格代理，可能漏检少量片段。': '快速分析使用低規格代理，可能漏檢少量片段。',
  '确认配置': '確認配置',
  '确认并分析': '確認並分析',
  '播放进度': '播放進度',
  '画面': '畫面',
  '竖屏 9:16': '直式 9:16',
  '竖屏 9:16（跟球）': '直式 9:16（跟球）',
  '导出中': '匯出中',
  '导出结果': '匯出結果',
  '重新导出': '重新匯出',
  '取消导出': '取消匯出',
  '当前平台尚未接入竖屏导出。': '目前平台尚未接入直式匯出。',
  '改用原比例导出': '改用原比例匯出',
  '合并没成功，已停下': '合併沒成功，已停下',
  '竖屏导出没成功，已停下': '直式匯出沒成功，已停下',
  '手机可能发热。请保持本页打开。': '手機可能發熱。請保持本頁打開。',
  '裁切并生成画面': '裁切並生成畫面',
  '找球和篮筐': '找球和籃框',
  '正在导出竖屏视频': '正在匯出直式影片',
  '需逐帧生成，比原比例慢且费电': '需逐影格生成，比原比例慢且費電',
  '将转为普通画质导出，颜色会比原片略平': '將轉為普通畫質匯出，顏色會比原片略平',
  '逐帧重新生成，慢且费电。建议插电并保持本页打开。1080p 原片裁切放大后会变糊一些。': '逐影格重新生成，慢且費電。建議插電並保持本頁打開。1080p 原片裁切放大後會變糊一些。',
  '橙框内为保留画面，框外会裁掉。输出 1080 × 1920。': '橙框內為保留畫面，框外會裁掉。輸出 1080 × 1920。',
  '从横屏里裁出竖条，镜头跟着球走': '從橫式里裁出直條，鏡頭跟著球走',
  '不裁切，比竖屏快': '不裁切，比直式快',
  '标记画面': '標記畫面',
  '缩小': '縮小',
  '适应画面': '適應畫面',
  '横屏全屏': '橫式全螢幕',
  '从分析范围起点重播': '從分析範圍起點重播',
  '缩小画面': '縮小畫面',
  '放大画面': '放大畫面',
  '复位': '復位',
  '重置当前': '重置目前',
  '设置检测区域': '設定檢測區域',
  '覆盖投篮发生区域': '覆蓋投籃發生區域',
  '覆盖白色篮网区域': '覆蓋白色籃網區域',
  '投篮分析区': '投籃分析區',
  '篮网区域': '籃網區域',
  '拖动重画中': '拖曳重畫中',
  '重新画框': '重新畫框',
  '拖动出一个新矩形来重新设置当前区域。': '拖曳出一個新矩形來重新設定目前區域。',
  '拖动框角调整大小，拖动画面移动区域；双指捏合放大画面。': '拖曳框角調整大小，拖曳畫面移動區域；雙指捏合放大畫面。',
  '分析质量': '分析品質',
  '分析范围': '分析範圍',
  '标准': '標準',
  '高质量': '高品質',
  '640 输入 / 10fps，候选窗口精筛': '640 輸入 / 10fps，候選視窗精篩',
  '640 输入 / 10fps，更高质量代理': '640 輸入 / 10fps，更高品質代理',
  '片段时长': '片段時長',
  '重新生成预览': '重新生成預覽',
  '生成预览': '生成預覽',
  '请先选择视频': '請先選擇影片',
  '预览帧不可用': '預覽影格不可用',
  '正在准备视频预览': '正在準備影片預覽',
  '选择输出目录': '選擇輸出目錄',
  '处理方式': '處理方式',
  '输出编码': '輸出編碼',
  '合计时长': '合計時長',
  '当前筛选': '目前篩選',
  '分析结果默认保留，导出时只排除你打叉的片段。': '分析結果預設保留，匯出時只排除你打叉的片段。',
  '视频仍在分析，分析完成后才能导出新的候选结果。': '影片仍在分析，分析完成後才能匯出新的候選結果。',
  '当前结果来自快速分析，可能漏检；如需更完整结果，建议先用标准模式重新分析。': '目前結果來自快速分析，可能漏檢；如需更完整結果，建議先用標準模式重新分析。',
  '上次导出已中断，可以从原设置重新导出。': '上次匯出已中斷，可以從原設定重新匯出。',
  '文件大小未知': '檔案大小未知',
  '分辨率未知': '解析度未知',
  '确认配置并开始分析': '確認配置並開始分析',
  '开始': '開始',
  '结束': '結束',
  '时:分:秒': '時:分:秒',
  '投篮分析区太小': '投籃分析區太小',
  '检测区域无法保存': '檢測區域無法儲存',
  '检测区域超出画面': '檢測區域超出畫面',
  '导入未确认，项目已保留；稍后打开检查，请勿重复导入': '匯入未確認，專案已保留；稍後打開檢查，請勿重復匯入',
  '项目可能已创建；稍后打开检查，请勿重复导入': '專案可能已建立；稍後打開檢查，請勿重復匯入',
  '无法记住项目目录': '無法記住專案目錄',
  '项目正在读取，请稍后重试': '專案正在讀取，請稍後重試',
  '请求队列已满，请稍后重试': '請求隊列已滿，請稍後重試',
  '导入失败，项目已保留': '匯入失敗，專案已保留',
  '校验原视频': '驗證原影片',
  '复核原视频': '復核原影片',
  '导出启动结果尚未确认，请重新连接后检查现有任务。': '匯出啓動結果尚未確認，請重新連接後檢查現有任務。',
  '导出任务保护状态读取失败，已忽略': '匯出任務保護狀態讀取失敗，已忽略',
  '上一次导出启动结果未确认，请先查看导出任务': '上一次匯出啓動結果未確認，請先查看匯出任務',
  '未找到可确认的导出任务，请检查后再决定是否允许重新导出。': '未找到可確認的匯出任務，請檢查後再決定是否允許重新匯出。',
  '查看导出任务': '查看匯出任務',
  '导出任务状态无法保存，请下次打开项目时重新检查。': '匯出任務狀態無法儲存，請下次打開專案時重新檢查。',
  '无法保存导出任务状态，未开始导出。': '無法儲存匯出任務狀態，未開始匯出。',
  '允许再次导出？': '允許再次匯出？',
  '请先检查导出任务和已生成的文件。上一次导出可能仍在运行或已经完成。': '請先檢查匯出任務和已生成的檔案。上一次匯出可能仍在執行或已經完成。',
  '已检查，允许再次导出': '已檢查，允許再次匯出',
  '原项目没有视频指纹，无法比对原视频内容。': '原專案沒有影片指紋，無法比對原影片內容。',
  '项目正在导出，请等待完成或取消': '專案正在匯出，請等待完成或取消',
  '导入未确认，项目已保留': '匯入未確認，專案已保留',
  '项目可能已创建': '專案可能已建立',
  '复制项目路径': '複製專案路徑',
  '导入失败，项目已保留；稍后可从最近项目打开。': '匯入失敗，專案已保留；稍後可從最近專案打開。',
  '无法记住项目目录，请记下项目保存位置。': '無法記住專案目錄，請記下專案儲存位置。',
  '处理时间较长': '處理時間較長',
  '请从左上向右下拖出一个有效矩形，再松开鼠标。': '請從左上向右下拖出一個有效矩形，再松開鼠標。',
  '请把四个手柄拖回预览画面内。': '請把四個手柄拖回預覽畫面內。',
  '请扩大橙色区域，覆盖篮筐、篮网和球落下的位置。': '請擴大橙色區域，覆蓋籃框、籃網和球落下的位置。',
  '请稍候查看任务状态，原始视频不会被修改。': '請稍候查看任務狀態，原始影片不會被修改。',
  '暂无标签': '暫無標籤',
  '新建标签': '新建標籤',
  '球员分组': '球員分組',
  '标签分组': '標籤分組',
  '这场比赛的视频': '這場比賽的影片',
  '篮筐已设置的段会按顺序逐段分析，分析完的段可以先去审核。': '籃框已設定的段會按順序逐段分析，分析完的段可以先去審核。',
  '添加视频': '添加影片',
  '分析设置': '分析設定',
  '队列已暂停': '隊列已暫停',
  '还有': '還有',
  '正在排队分析': '正在排隊分析',
  '导出排在这段之后': '匯出排在這段之後',
  '继续排队': '繼續排隊',
  '暂停队列': '暫停隊列',
  '暂停后，正在分析的这段会继续完成，之后不再开始新的一段。': '暫停後，正在分析的這段會繼續完成，之後不再開始新的一段。',
  '需要设置篮筐': '需要設定籃框',
  '请确认自动识别的篮筐': '請確認自動辨識的籃框',
  '确认篮筐': '確認籃框',
  '沿用上一段的篮筐': '沿用上一段的籃框',
  '自动识别篮筐': '自動辨識籃框',
  '篮筐已设置': '籃框已設定',
  '排队中': '排隊中',
  '个候选': '個候選',
  '原视频已移动': '原影片已移動',
  '移出队列': '移出隊列',
  '设置篮筐': '設定籃框',
  '调整': '調整',
  '保存这一段的设置': '儲存這一段的設定',
  '支持 MP4、MOV、M4V、AVI、MKV。同一场比赛的多段视频可以一起选，会建成一个项目。原始视频不会被修改或上传。': '支援 MP4、MOV、M4V、AVI、MKV。同一場比賽的多段影片可以一起選，會建成一個專案。原始影片不會被修改或上傳。',
  '添加同一场的其他视频': '添加同一場的其他影片',
  '正在添加视频…': '正在添加影片…',
  '正在识别第 1 段的篮筐…': '正在辨識第 1 段的籃框…',
  '正在调整视频顺序…': '正在調整影片順序…',
  '没有需要分析的视频段': '沒有需要分析的影片段',
  '全部视频段分析完成': '全部影片段分析完成',
  '本轮分析完成，列表里还有没分析的段': '本輪分析完成，列表裡還有沒分析的段',
  '导出会在当前这段分析完成后开始，之后继续排队': '匯出會在目前這段分析完成後開始，之後繼續排隊',
  '视频段': '影片段',
  '按视频段筛选': '按影片段篩選',
  '运行日志': '執行記錄檔',
  '打开日志目录': '打開記錄檔目錄',
  '无法打开日志目录': '無法打開記錄檔目錄',
  '可以复制下面的路径，在文件管理器中手动打开。': '可以複製下面的路徑，在檔案管理器中手動打開。',
  '复制路径': '複製路徑',
  '存为分组': '存為分組',
  '例如：周六球队': '例如：週六球隊',
  '还没有分组。把当前项目的标签存为分组后，其他项目可以一键导入。': '還沒有分組。把目前專案的標籤存為分組後，其他專案可以一鍵匯入。',
  '把当前标签存为分组': '把目前標籤存為分組',
  '默认': '預設',
  '分组已变更，请重新选择': '分組已變更，請重新選擇',
  '球员顺序影响名单显示顺序': '球員順序影響名單顯示順序',
  '确认移除球员？': '確認移除球員？',
  '管理分组': '管理分組',
  '确认删除分组？': '確認刪除分組？',
  '已有同名分组，是否替换？': '已有同名分組，是否替換？',
  '替换': '替換',
  '分组操作未完成': '分組操作未完成',
  '分组数据异常，无法修改': '分組資料異常，無法修改',
  '这个分组还没有标签': '這個分組還沒有標籤',
  '球员名单': '球員名單',
  '正在读取标签分组…': '正在讀取標籤分組…',
  '还没有标签分组，可以在审核页把标签存为分组。': '還沒有標籤分組，可以在審核頁把標籤存為分組。',
  '选择标签分组': '選擇標籤分組',
  '设为默认': '設為預設',
  '取消默认': '取消預設',
  '项目已有标签。选择分组可追加名单，不会删除或调整现有标签。': '專案已有標籤。選擇分組可追加名單，不會刪除或調整現有標籤。',
  '只勾选本次用到的标签，不会修改分组。': '只勾選本次用到的標籤，不會修改分組。',
  '分组名不能为空': '分組名不能為空',
  '分组名已存在，请使用其他名称': '分組名已存在，請使用其他名稱',
  '标签名不能为空': '標籤名不能為空',
  '分组内的标签不能重名': '分組內的標籤不能重名',
  '编辑标签分组': '編輯標籤分組',
  '分组名称': '分組名稱',
  '标签名称': '標籤名稱',
  '拖动调整顺序，顺序对应标签快捷键（1–9）。': '拖曳調整順序，順序對應標籤快速鍵（1–9）。',
  '拖动调整顺序': '拖曳調整順序',
  '移除标签': '移除標籤',
  '还没有标签，请添加。': '還沒有標籤，請添加。',
  '标签分组已不存在，请重新选择': '標籤分組已不存在，請重新選擇',
  '球员名单未完整导入': '球員名單未完整匯入',
  '请重试导入后再开始分析。': '請重試匯入後再開始分析。',
  '标签已导入': '標籤已匯入',
  '正在导入标签…': '正在匯入標籤…',
  '标注': '標注',
  '标注会显示轨迹与判定点 · 按 Shift+A 可开关': '標注會顯示軌跡與判定點 · 按 Shift+A 可開關',
  '暂停（Space）': '暫停（Space）',
  '关闭标注（Shift+A）': '關閉標注（Shift+A）',
  '显示标注（Shift+A）': '顯示標注（Shift+A）',
  '循环当前片段 (Shift+L)': '循環目前片段 (Shift+L)',
  '关闭循环播放 (Shift+L)': '關閉循環播放 (Shift+L)',
  '粗扫通过': '粗掃透過',
  '未计算': '未計算',
  '通过': '透過',
  '未通过': '未透過',
  '有支持': '有支援',
  '信号较弱': '信號較弱',
  '明显': '明顯',
  '有运动': '有運動',
  '检测到': '檢測到',
  '未发现': '未發現',
  '可能传球': '可能傳球',
  '可能未形成投篮': '可能未形成投籃',
  '可能擦框/弹出': '可能擦框/彈出',
  '篮网信号较弱': '籃網信號較弱',
  '证据不确定': '證據不確定',
  '手动片段': '手動片段',
  '轨迹不足': '軌跡不足',
  '开始前预计耗时：': '開始前預計耗時：',
  '\\n实际耗时会受视频编码、磁盘和设备负载影响。': '\\n實際耗時會受影片編碼、磁碟和設備負載影響。',
  '选择原始视频后即可框选篮筐区域。': '選擇原始影片後即可框選籃框區域。',
  '视频元数据已读取，可以重新生成预览后继续框选。': '影片元資料已讀取，可以重新生成預覽後繼續框選。',
  '预览准备好后即可拖拽框选篮筐区域。': '預覽準備好後即可拖曳框選籃框區域。',
  '拖动时间轴两端即可调整。视频会跳到正在拖动的一端；原视频不会被修改。': '拖曳時間軸兩端即可調整。影片會跳到正在拖曳的一端；原影片不會被修改。',
  '分析完成后会在这里预览候选片段，点击播放开始': '分析完成後會在這裡預覽候選片段，點選播放開始',
  '综合轨迹穿框、篮网运动和反弹等信号得出，只用于排序和辅助审核。': '綜合軌跡穿框、籃網運動和反彈等信號得出，只用於排序和輔助審核。',
  '判断篮球轨迹是否从篮筐上方进入，并在篮筐横向范围内向下穿过。': '判斷籃球軌跡是否從籃框上方進入，並在籃框橫向範圍內向下穿過。',
  '检测白色篮网区域在球经过后的运动强度；光线、球员遮挡会影响该信号。': '檢測白色籃網區域在球經過後的運動強度；光線、球員遮擋會影響該信號。',
  '检测篮球撞框后向上或向外回弹；出现反弹通常降低进球可能性。': '檢測籃球撞框後向上或向外回彈；出現反彈通常降低進球可能性。',
  '从原视频当前时间补漏候选': '從原影片目前時間補漏候選',
  '未找到可用的邮件客户端，请手动联系反馈邮箱。': '未找到可用的郵件使用者端，請手動聯繫意見回饋郵箱。',
  '篮球高光视频助手': '籃球高光影片助手',
  '本地处理，原始视频不会自动上传': '本機處理，原始影片不會自動上傳',
  '关于 BHE': '關於 BHE',
  '最近项目': '最近專案',
  '打开项目': '打開專案',
  '正在准备视频…': '正在準備影片…',
  '视频已加载，已优先尝试自动识别篮筐区域': '影片已載入，已優先嘗試自動辨識籃框區域',
  '分析已开始，完成后会显示候选片段': '分析已開始，完成後會顯示候選片段',
  '导出完成': '匯出完成',
  '视频加载失败': '影片載入失敗',
  '粗扫': '粗掃',
  '候选': '候選',
  '精筛': '精篩',
  '落库': '落庫',
  '篮筐逐帧复核': '籃框逐影格復核',
  '自动排除': '自動排除',
  '篮筐复核': '籃框復核',
  '未确认': '未確認',
  '按篮筐复核结果筛选': '按籃框復核結果篩選',
  '未审核': '未審核',
  '没有符合筛选的候选': '沒有符合篩選的候選',
  '清除筛选': '清除篩選',
  '球员': '球員',
  '已标注': '已標注',
  '未标注': '未標注',
  '按球员筛选': '按球員篩選',
  '预览结尾': '預覽結尾',
  '设为开始': '設為開始',
  '设为结束': '設為結束',
  '开头 −2 秒': '開頭 −2 秒',
  '结尾 +2 秒': '結尾 +2 秒',
  '前后各 +2 秒': '前後各 +2 秒',
  '进球时刻': '進球時刻',
  '原范围': '原範圍',
  '片段时间轴': '片段時間軸',
  '拖动两端调整范围，点时间轴跳到该位置。': '拖曳兩端調整範圍，點時間軸跳到該位置。',
  '按原视频逐帧放大篮筐区域，确认球从篮筐上方进入、被篮网遮挡并从网底落下。只有看清球没进的候选会自动排除；没看清的保留并标为未确认，都可以随时修改。': '按原影片逐影格放大籃框區域，確認球從籃框上方進入、被籃網遮擋並從網底落下。只有看清球沒進的候選會自動排除；沒看清的保留並標為未確認，都可以隨時修改。',
  '按原视频逐帧放大篮筐区域，确认球从篮筐上方进入、穿过篮网落下。看清没进的会归到未进，没看清的留在疑似，都可以随时改判。': '按原影片逐影格放大籃框區域，確認球從籃框上方進入、穿過籃網落下。看清沒進的會歸到未進，沒看清的留在疑似，都可以隨時改判。',
  '通过：球穿过篮网落下': '透過：球穿過籃網落下',
  '未通过：没有看到球穿过篮筐': '未透過：沒有看到球穿過籃框',
  '未通过：球不是从篮筐上方落下': '未透過：球不是從籃框上方落下',
  '未通过：球偏离篮筐口': '未透過：球偏離籃框口',
  '未通过：没有看到球从网底落下': '未透過：沒有看到球從網底落下',
  '未通过：球从篮网侧面出来': '未透過：球從籃網側面出來',
  '未通过：球在篮筐附近弹起': '未透過：球在籃框附近彈起',
  '未通过：球从篮筐前方掠过，没有进网': '未透過：球從籃框前方掠過，沒有進網',
  '未通过：球落下时篮网没有动': '未透過：球落下時籃網沒有動',
  '未确认：没看清球是否穿过篮筐，请人工确认': '未確認：沒看清球是否穿過籃框，請人工確認',
  '未确认：没看清球是否从篮筐上方落下，请人工确认': '未確認：沒看清球是否從籃框上方落下，請人工確認',
  '未确认：没看清球是否从网底落下，请人工确认': '未確認：沒看清球是否從網底落下，請人工確認',
  '未确认：球像是偏离篮筐口，但轨迹不像一颗下落的球，请人工确认': '未確認：球像是偏離籃框口，但軌跡不像一顆下落的球，請人工確認',
  '未确认：球全程可见，这个视频的篮网不一定挡得住球，请人工确认': '未確認：球全程可見，這個影片的籃網不一定擋得住球，請人工確認',
  '未确认：请人工确认': '未確認：請人工確認',
  '未复核：篮筐在画面中太小，请人工确认': '未復核：籃框在畫面中太小，請人工確認',
  '未复核': '未復核',
  '各项信号只用于排序和辅助审核。': '各項信號只用於排序和輔助審核。',
  'C 保留 · X 排除 · Z 跳过 · {undo} 撤销': 'C 保留 · X 排除 · Z 略過 · {undo} 復原',
  '未复核：请人工确认': '未復核：請人工確認',
  'Engine 返回未知错误': 'Engine 返回未知錯誤',
  'Engine 已关闭': 'Engine 已關閉',
  '视频预览加载失败：': '影片預覽載入失敗：',
  '自动切换标记画面失败：': '自動切換標記畫面失敗：',
  '任务状态加载失败：': '任務狀態載入失敗：',
  '导出记录加载失败：': '匯出記錄載入失敗：',
  '关闭项目失败：': '關閉專案失敗：',
  '无法向 Engine 发送请求：': '無法向 Engine 發送請求：',
  '请求处理超时：': '請求處理超時：',
  '当前操作尚未结束，暂时无法退出：': '目前操作尚未結束，暫時無法退出：',
  '未找到 Python 运行时。请设置 BHE_PYTHON，或把 Python 放入应用运行时目录。': '未找到 Python 執行時。請設定 BHE_PYTHON，或把 Python 放入應用執行時目錄。',
  '未找到本地 Engine 运行目录。开发环境请从项目根目录启动，正式版本请先完成运行时打包。': '未找到本機 Engine 執行目錄。開發環境請從專案根目錄啓動，正式版本請先完成執行時打包。',
  '原始视频已移动，请重新定位后再开始分析或导出。': '原始影片已移動，請重新定位後再開始分析或匯出。',
  '篮筐区域已保存': '籃框區域已儲存',
  '分析范围已保存': '分析範圍已儲存',
  '已重新开始分析': '已重新開始分析',
  '分析完成，候选片段已准备好': '分析完成，候選片段已準備好',
  '正在取消导出…': '正在取消匯出…',
  '正在启动分析…': '正在啓動分析…',
  '正在保存配置…': '正在儲存配置…',
  '正在生成视频预览…': '正在生成影片預覽…',
  '篮筐可见度较高，如被遮挡可调整画面时间。': '籃框可見度較高，如被遮擋可調整畫面時間。',
  '正在切换标记画面…': '正在切換標記畫面…',
  '正在自动识别篮筐区域…': '正在自動辨識籃框區域…',
  '实际耗时会受视频编码、磁盘和设备负载影响。': '實際耗時會受影片編碼、磁碟和設備負載影響。',
  '无音频': '無音頻',
  '当前已有': '目前已有',
  '当前区域': '目前區域',
  '正在识别篮筐区域…': '正在辨識籃框區域…',
  '标记画面切换失败：': '標記畫面切換失敗：',
  '视频已重新定位': '影片已重新定位',
  '视频内容与原项目不一致，旧候选和 ROI 已清空，请重新设置后分析': '影片內容與原專案不一致，舊候選和 ROI 已清空，請重新設定後分析',
  '视频已重新定位，项目数据和审核记录已保留': '影片已重新定位，專案資料和審核記錄已保留',
  '项目已删除（原始视频未删除）': '專案已刪除（原始影片未刪除）',
  '请先设置投篮分析区': '請先設定投籃分析區',
  '视频元数据尚未准备好': '影片元資料尚未準備好',
  '视频分辨率无效': '影片解析度無效',
  '分析任务仍在运行，已恢复状态监听': '分析任務仍在執行，已恢復狀態監聽',
  '已暂缓审核': '已暫緩審核',
  '已标记二次复核': '已標記二次復核',
  '已恢复待审核': '已恢復待審核',
  '已排除候选': '已排除候選',
  '备注已保存': '備注已儲存',
  '已撤销上一次审核': '已復原上一次審核',
  '片段范围已更新': '片段範圍已更新',
  '已更新片段时长': '已更新片段時長',
  '补漏片段已加入候选': '補漏片段已加入候選',
  '标签已添加': '標籤已添加',
  '正在添加标签…': '正在添加標籤…',
  '正在保存标签…': '正在儲存標籤…',
  '正在删除标签…': '正在刪除標籤…',
  '正在保存修改并关闭项目…': '正在儲存修改並關閉專案…',
  '标签已删除': '標籤已刪除',
  '选择输出位置失败：': '選擇輸出位置失敗：',
  '正在准备输出位置…': '正在準備輸出位置…',
  '跳过': '略過',
  '选中一个候选就会播放对应的片段，每个候选前后会多留一点画面。': '選取一個候選就會播放對應的片段，每個候選前後會多留一點畫面。',
  '每一行是系统认为可能进球的一段。逐个看一遍，是进球就保留，不是就排除。': '每一行是系統認為可能進球的一段。逐個看一遍，是進球就保留，不是就排除。',
  '常用快捷键': '常用快速鍵',
  '完整列表：右上角「更多」→「快捷键一览」': '完整列表：右上角「更多」→「快速鍵一覽」',
  '给片段打标签': '給片段打標籤',
  '点这里选标签，可以多选：一段可以同时挂几个标签。没有合适的就新建，也可以从「标签分组」一键导入。导出时可以按标签各出一条视频。': '點這裡選標籤，可以多選：一段可以同時掛幾個標籤。沒有合適的就新建，也可以從「標籤分組」一鍵匯入。匯出時可以按標籤各出一條影片。',
  '片段前后不对？调范围': '片段前後不對？調範圍',
  '点这里打开范围编辑：拖动两端、拖到边缘继续延长，或播放到合适位置按 I 设为开始、O 设为结束。原视频不会被修改。': '點這裡打開範圍編輯：拖曳兩端、拖到邊緣繼續延長，或播放到合適位置按 I 設為開始、O 設為結束。原影片不會被修改。',
  '候选预览 / 原视频': '候選預覽 / 原影片',
  '切到「原视频」可以看整段录像、补上系统没找到的进球。': '切到「原影片」可以看整段錄像、補上系統沒找到的進球。',
  '播放 / 暂停': '播放 / 暫停',
  '后退 2 秒': '後退 2 秒',
  '加 Shift 后退 0.1 秒': '加 Shift 後退 0.1 秒',
  '前进 2 秒': '前進 2 秒',
  '加 Shift 前进 0.1 秒': '加 Shift 前進 0.1 秒',
  '保留这个候选': '保留這個候選',
  '排除这个候选': '排除這個候選',
  '撤销上一步审核': '復原上一步審核',
  '循环播放当前片段': '循環播放目前片段',
  '显示 / 隐藏识别标注': '顯示 / 隱藏辨識標注',
  '给片段选第 N 个球员': '給片段選第 N 個球員',
  '快捷键一览': '快速鍵一覽',
  '审核页': '審核頁',
  '调整范围窗口': '調整範圍視窗',
  '把当前位置设为开始': '把目前位置設為開始',
  '把当前位置设为结束': '把目前位置設為結束',
  '前后 1 秒': '前後 1 秒',
  '按球员标签各出一个视频': '按球員標籤各出一個影片',
  '给候选打过球员标签后，这里会多出「每个标签各合成一个视频」：每个标签一个 MP4，文件名就是标签名。': '給候選打過球員標籤後，這裡會多出「每個標籤各合成一個影片」：每個標籤一個 MP4，檔案名就是標籤名。',
  '按标签各出一个视频': '按標籤各出一個影片',
  '给片段打过标签后，这里会多出「每个标签各合成一个视频」：每个标签一个 MP4，文件名就是标签名。': '給片段打過標籤後，這裡會多出「每個標籤各合成一個影片」：每個標籤一個 MP4，檔案名就是標籤名。',
  '导入分四步': '匯入分四步',
  '选视频 → 定分析范围 → 设检测区域 → 开始分析。上面的步骤条可以点回已经完成的步骤，设置会自动保存为草稿。': '選影片 → 定分析範圍 → 設檢測區域 → 開始分析。上面的步驟條可以點回已經完成的步驟，設定會自動儲存為草稿。',
  '先选原始视频': '先選原始影片',
  '支持 MP4、MOV、M4V、AVI、MKV。同一场的多段视频可以一起选，会建成一个项目。原视频不会被修改或上传。': '支援 MP4、MOV、M4V、AVI、MKV。同一場的多段影片可以一起選，會建成一個專案。原影片不會被修改或上傳。',
  '拖动时间轴两端，选出要分析的范围，比如跳过赛前热身；不确定就保持整段。范围越短，分析越快。': '拖曳時間軸兩端，選出要分析的範圍，比如略過賽前熱身；不確定就保持整段。範圍越短，分析越快。',
  '框出篮筐': '框出籃框',
  '系统会先自动识别篮筐。不准的话在画面上拖动、缩放；篮筐被挡住时，先换一个画面时间再框。': '系統會先自動辨識籃框。不准的話在畫面上拖曳、縮放；籃框被擋住時，先換一個畫面時間再框。',
  '橙色和白色两个区域': '橙色和白色兩個區域',
  '橙色区域覆盖来球轨迹、篮圈和落球范围，用来跟踪球；白色区域只盖篮网摆动范围。点这两个按钮切换要编辑的区域，改动自动保存。': '橙色區域覆蓋來球軌跡、籃圈和落球範圍，用來跟蹤球；白色區域只蓋籃網擺動範圍。點這兩個按鈕切換要編輯的區域，改動自動儲存。',
  '每个进球留多长': '每個進球留多長',
  '设置进球前、后各保留几秒。后面审核时，每个片段还能单独调整。': '設定進球前、後各保留幾秒。後面審核時，每個片段還能單獨調整。',
  '标准还是快速': '標準還是快速',
  '标准分析更完整、漏检少，推荐；快速分析更快，但可能漏掉少量片段。': '標準分析更完整、漏檢少，推薦；快速分析更快，但可能漏掉少量片段。',
  '开始分析': '開始分析',
  '点右下角的按钮开始（多段视频先保存这一段的设置，再在列表里「分析全部」）。分析在后台进行，结束后到「审核」页逐个确认候选。': '點右下角的按鈕開始（多段影片先儲存這一段的設定，再在列表裡「分析全部」）。分析在背景進行，結束後到「審核」頁逐個確認候選。',
  '正确：橙色框盖住来球轨迹、篮圈和网下落球范围，白色虚线框只盖篮网': '正確：橙色框蓋住來球軌跡、籃圈和網下落球範圍，白色虛線框只蓋籃網',
  '太大：别把整块篮板、球员和地面框进去': '太大：別把整塊籃板、球員和地面框進去',
  '太小：只框篮圈，球一靠近或落下就出框': '太小：只框籃圈，球一靠近或落下就出框',
  '框选示例': '框選示例',
  '橙色区域用来跟踪球：从球进入篮圈上方，到落出篮网下方。白色区域只盖篮网摆动范围，用来判断球有没有穿网。系统会先自动识别，不准再拖动或缩放。': '橙色區域用來跟蹤球：從球進入籃圈上方，到落出籃網下方。白色區域只蓋籃網擺動範圍，用來判斷球有沒有穿網。系統會先自動辨識，不准再拖曳或縮放。',
  '进球 / 疑似 / 排除 / 全部': '進球 / 疑似 / 排除 / 全部',
  '打开默认审疑似；判进的片段进入进球，判没进进入排除。打标签不改变档位。导出页默认只勾进球，其他档位可以自己勾选。': '打開預設審疑似；判進的片段進入進球，判沒進進入排除。打標籤不改變檔位。匯出頁預設只勾進球，其他檔位可以自己勾選。',
  '「全部」是系统找到的所有候选；「保留」是还没被排除的（包括你点了保留的和还没审核的）；「排除」是你打了叉的。\\n推荐：看完一遍后点「保留」再过一遍，这里的就是最终会导出的；还可以在「保留」里接着按球员标签、篮筐检测结果筛选，挑出要重点检查的。': '「全部」是系統找到的所有候選；「保留」是還沒被排除的（包括你點了保留的和還沒審核的）；「排除」是你打了叉的。\\n推薦：看完一遍後點「保留」再過一遍，這裡的就是最終會匯出的；還可以在「保留」里接著按球員標籤、籃框檢測結果篩選，挑出要重點檢查的。',
  '想把所有片段统一加长或缩短，点这个按钮，设置每个进球「前」「后」各留几秒。只作用于当前列表里的候选（会随上面的筛选变化），默认不覆盖你手动调整过的片段。': '想把所有片段統一加長或縮短，點這個按鈕，設定每個進球「前」「後」各留幾秒。只作用於目前列表裡的候選（會隨上面的篩選變化），預設不覆蓋你手動調整過的片段。',
  '补漏：系统漏掉的进球': '補漏：系統漏掉的進球',
  '先切到「原视频」，播放到漏掉的进球附近，再点「补漏片段」：会以当前位置作为进球时刻新建一个候选，在弹出的窗口里用 I / O 或拖动定好开始和结束，点「加入候选」即可。': '先切到「原影片」，播放到漏掉的進球附近，再點「補漏片段」：會以目前位置作為進球時刻新建一個候選，在彈出的視窗裡用 I / O 或拖曳定好開始和結束，點「加入候選」即可。',
  '快捷键': '快速鍵',
  '分析队列已结束，有视频段没有分析成功，请在列表里查看': '分析隊列已結束，有影片段沒有分析成功，請在列表裡查看',
  '本页新手引导': '本頁新手引導',
  '重置新手引导': '重置新手引導',
  '已重置，下次进入审核页和导出页会再次显示新手引导': '已重置，下次進入審核頁和匯出頁會再次顯示新手引導',
  '这里看视频': '這裡看影片',
  '这里是找到的候选': '這裡是找到的候選',
  '先选输出方式': '先選輸出方式',
  '合并成一个视频，或每个片段单独导出；有球员标签时还能按标签各出一个。': '合併成一個影片，或每個片段單獨匯出；有球員標籤時還能按標籤各出一個。',
  '合并成一个视频，或每个片段单独导出；打过标签时还能按标签各出一个。': '合併成一個影片，或每個片段單獨匯出；打過標籤時還能按標籤各出一個。',
  '点这里导出': '點這裡匯出',
  '接着选保存位置，已排除的片段不会进入输出。导出在后台进行，期间可以回审核继续看；原视频不会被修改。': '接著選儲存位置，已排除的片段不會進入輸出。匯出在背景進行，期間可以回審核繼續看；原影片不會被修改。',
  '接着选保存位置，未选中的片段不会导出。导出在后台进行，期间可以回审核继续看；原视频不会被修改。': '接著選儲存位置，未選取的片段不會匯出。匯出在背景進行，期間可以回審核繼續看；原影片不會被修改。',
  '视频画面准备较慢，已直接打开选择窗口': '影片畫面準備較慢，已直接打開選擇視窗',
  '导出任务未返回 id': '匯出任務未返回 id',
  '检查视频输入': '檢查影片輸入',
  '生成预览视频': '生成預覽影片',
  '快速扫描候选': '快速掃描候選',
  '精细分析候选': '精細分析候選',
  '整理审核片段': '整理審核片段',
  '准备候选封面': '準備候選封面',
  '准备导出': '準備匯出',
  '合并片段': '合併片段',
  '保存导出记录': '儲存匯出記錄',
  '正在导出': '正在匯出',
  '应用到': '應用到',
  '全部球员': '全部球員',
  '关于': '關於',
  '即将开放': '即將開放',
  '收缩侧栏': '收縮側欄',
  '展开侧栏': '展開側欄',
  '关闭当前项目': '關閉目前專案',
  '关闭当前项目？': '關閉目前專案？',
  '关闭项目会先取消当前任务，项目数据和原始视频不会被删除。': '關閉專案會先取消目前任務，專案資料和原始影片不會被刪除。',
  '项目数据和原始视频会保留，下次可以从项目列表重新打开。': '專案資料和原始影片會保留，下次可以從專案列表重新打開。',
  '取消任务并关闭': '取消任務並關閉',
  '退出软件': '退出軟體',
  '取消任务并退出': '取消任務並退出',
  '确认关闭软件吗？本地项目数据不会被删除。': '確認關閉軟體嗎？本機專案資料不會被刪除。',
  '任务仍在进行': '任務仍在進行',
  '当前任务还在进行，退出前需要先取消任务。': '目前任務還在進行，退出前需要先取消任務。',
  'Engine 就绪': 'Engine 就緒',
  'Engine 未启动': 'Engine 未啓動',
  'Engine 错误': 'Engine 錯誤',
  '候选片段加载失败：': '候選片段載入失敗：',
  '开始记录审核耗时失败：': '開始記錄審核耗時失敗：',
  '重新定位视频未返回视频信息': '重新定位影片未返回影片資訊',
  '最近项目目录不能为空': '最近專案目錄不能為空',
  '当前快照尚未关联视频': '目前快照尚未關聯影片',
  '当前会话尚未关联视频': '目前會話尚未關聯影片',
  '当前会话尚未创建项目': '目前會話尚未建立專案',
  '选择一段固定机位视频，系统会在最后一步统一应用配置。': '選擇一段固定機位影片，系統會在最後一步統一應用配置。',
  '按步骤确认视频、分析范围和篮筐检测区域，最后再开始分析。': '按步驟確認影片、分析範圍和籃框檢測區域，最後再開始分析。',
  '应用配置': '應用配置',
  '更换视频': '更換影片',
  '重新定位视频': '重新定位影片',
  '有数值但信号弱': '有數值但信號弱',
  '请检查视频后重试': '請檢查影片後重試',
  '反馈问题': '意見回饋問題',
  '遇到问题或想提建议，两步就行：': '遇到問題或想提建議，兩步就行：',
  '复制诊断信息': '複製診斷資訊',
  '会带上版本、系统和最近的运行日志，用户名会自动隐藏，不包含视频内容。': '會帶上版本、系統和最近的執行記錄檔，使用者名會自動隱藏，不包含影片內容。',
  '发给我': '發給我',
  '贴到交流群、小红书私信或邮件都可以，顺便说一下你做了什么操作。': '貼到交流群、小紅書私信或郵件都可以，順便說一下你做了什麼操作。',
  '错误详情': '錯誤詳情',
  '已复制，可以粘贴发给我了': '已複製，可以貼上發給我了',
  '进交流群（官网扫码）': '進交流群（官網掃碼）',
  '发邮件': '發郵件',
  '反馈这个问题': '意見回饋這個問題',
  '遇到问题？点这里反馈': '遇到問題？點這裡意見回饋',
  '刚才出错了？点这里反馈': '剛才出錯了？點這裡意見回饋',
  '点「反馈」可以一键复制诊断信息（版本、系统和运行日志），发到交流群或邮件给我，排查会快很多。': '點「意見回饋」可以一鍵複製診斷資訊（版本、系統和執行記錄檔），發到交流群或郵件給我，排查會快很多。',
  '现在反馈': '現在意見回饋',
  '开发版': '開發版',
  '获取失败': '取得失敗',
  '检查更新': '檢查更新',
  '正在检查更新…': '正在檢查更新…',
  '重新检查': '重新檢查',
  '当前版本': '目前版本',
  '跳过这个版本': '略過這個版本',
  '稍后': '稍後',
  '下载更新': '下載更新',
  '后台下载': '背景下載',
  '继续下载': '繼續下載',
  '打开安装包': '打開安裝包',
  '打开所在文件夹': '打開所在資料夾',
  '下载完成。退出 BHE，把压缩包解压后替换原来的 BHE 文件夹，再重新打开。项目保存在别的位置，不会丢。': '下載完成。退出 BHE，把壓縮包解壓後替換原來的 BHE 資料夾，再重新打開。專案儲存在別的位置，不會丟。',
  '下载完成。退出 BHE，打开安装包把 BHE 拖进「应用程序」替换旧版本，再重新打开。项目保存在别的位置，不会丢。': '下載完成。退出 BHE，打開安裝包把 BHE 拖進「應用程式」替換舊版本，再重新打開。專案儲存在別的位置，不會丟。',
  '现在有分析或导出在进行，等它完成再退出替换。': '現在有分析或匯出在進行，等它完成再退出替換。',
  '点「查看」了解更新内容': '點「查看」瞭解更新內容',
  '连不上更新服务器，请检查网络': '連不上更新伺服器，請檢查網路',
  '更新信息签名校验失败': '更新資訊簽名驗證失敗',
  '更新信息格式无效': '更新資訊格式無效',
  '下载中断，请检查网络后继续': '下載中斷，請檢查網路後繼續',
  '安装包校验失败，请重新下载': '安裝包驗證失敗，請重新下載',
  '安装更新': '安裝更新',
  '安装并重启': '安裝並重啓',
  '未能自动安装。可重试或打开所在文件夹手动更新。': '未能自動安裝。可重試或打開所在資料夾手動更新。',
  '正在准备更新，请稍候…': '正在準備更新，請稍候…',
  '请等待当前操作结束后再安装更新': '請等待目前操作結束後再安裝更新',
  '退出前保存未完成，请重试': '退出前儲存未完成，請重試',
  '准备更新超时，请打开所在文件夹手动更新': '準備更新超時，請打開所在資料夾手動更新',
  '此平台请手动打开安装包更新': '此平台請手動打開安裝包更新',
  '请在正式发布版 BHE 中安装更新': '請在正式發佈版 BHE 中安裝更新',
  '下载完成。安装更新会保存当前项目、退出 BHE 并在更新后重新打开。旧版本会保留在原文件夹旁。': '下載完成。安裝更新會儲存目前專案、退出 BHE 並在更新後重新打開。舊版本會保留在原資料夾旁。',
  '视频或项目文件夹可能被移动、改名或删除。请确认它还在原来的位置，必要时到导入页重新定位视频。': '影片或專案資料夾可能被移動、改名或刪除。請確認它還在原來的位置，必要時到匯入頁重新定位影片。',
  '请确认文件没有被其它程序占用，或者换一个有读写权限的文件夹。': '請確認檔案沒有被其它程式佔用，或者換一個有讀寫權限的資料夾。',
  '磁盘空间不足': '磁碟空間不足',
  '请清理磁盘空间后再试。': '請清理磁碟空間後再試。',
  '每个标签各合成一个视频': '每個標籤各合成一個影片',
  '每人各合成一个视频（按投篮人）': '每人各合成一個影片（按投籃人）',
  '每位投篮人一个 MP4': '每位投籃人一個 MP4',
  '按投篮人分别合成视频，文件名使用投篮人姓名。': '按投籃人分別合成影片，檔案名使用投籃人姓名。',
  '只导出选中的标签，每个标签一个 MP4，文件名就是标签名，放进同一个文件夹。': '只匯出選取的標籤，每個標籤一個 MP4，檔案名就是標籤名，放進同一個資料夾。',
  '含非投篮': '含非投籃',
  '按标签导出': '按標籤匯出',
  '拼成一个 MP4，适合直接分享': '拼成一個 MP4，適合直接分享',
  '每段一个文件，适合二次剪辑': '每段一個檔案，適合二次剪輯',
  '每个标签一个 MP4': '每個標籤一個 MP4',
  '保持原视频画面': '保持原影片畫面',
  '裁成竖屏，镜头跟着球走': '裁成直式，鏡頭跟著球走',
  '原样导出': '原樣匯出',
  '进球前 1 秒半速 · 每球多约 1.3 秒': '進球前 1 秒半速 · 每球多約 1.3 秒',
  '片段后重播进框瞬间 · 每球多约 1.6 秒': '片段後重播進框瞬間 · 每球多約 1.6 秒',
  '竖屏下回放沿用跟球画面，不再单独放大篮筐。': '直式下回放沿用跟球畫面，不再單獨放大籃框。',
  '画面和进球效果可以任意搭配': '畫面和進球效果可以任意搭配',
  '进球效果': '進球效果',
  '可选，导出时作用于每个进球片段': '可選，匯出時作用於每個進球片段',
  '每个片段原样导出。': '每個片段原樣匯出。',
  '临门慢动作': '臨門慢動作',
  '进球前 1 秒放慢到一半速度，球进框后正常速度。人和球都在原画面里，像电影里的慢镜头。每个进球多约 1.3 秒。': '進球前 1 秒放慢到一半速度，球進框後正常速度。人和球都在原畫面里，像電影里的慢鏡頭。每個進球多約 1.3 秒。',
  '慢放特写回放': '慢放特寫回放',
  '片段播完后，重播入框前后约 0.8 秒的画面：放慢一倍，取景框住篮筐和球的飞行路线，方便看清球进没进。每个进球多约 1.6 秒。': '片段播完後，重播入框前後約 0.8 秒的畫面：放慢一倍，取景框住籃框和球的飛行路線，方便看清球進沒進。每個進球多約 1.6 秒。',
  '比赛数据': '比賽資料',
  '按当前审核结果统计': '按目前審核結果統計',
  '进球（保留）': '進球（保留）',
  '其中未审核': '其中未審核',
  '复核判定没进': '復核判定沒進',
  '保留的进球 ÷ 全部疑似片段。疑似片段里也有不是投篮的，没碰到篮筐的投篮也不在里面，只是粗略估算。': '保留的進球 ÷ 全部疑似片段。疑似片段裡也有不是投籃的，沒碰到籃框的投籃也不在裡面，只是粗略估算。',
  '疑似未审核': '疑似未審核',
  '未进': '未進',
  '非投篮': '非投籃',
  '手动标为非投篮的片段（移出统计、不删原片），可在此随时恢复。': '手動標為非投籃的片段（移出統計、不刪原片），可在此隨時恢復。',
  '标为非投篮的片段（不算投篮、不删原视频），随时可在这里找回。': '標為非投籃的片段（不算投籃、不刪原影片），隨時可在這裡找回。',
  '已判未进': '已判未進',
  '手动判没进': '手動判沒進',
  '系统判没进': '系統判沒進',
  '球没到筐': '球沒到筐',
  '已标为非投篮': '已標為非投籃',
  '已恢复片段': '已恢復片段',
  '判没进 → 未进': '判沒進 → 未進',
  '标为未进': '標為未進',
  '标为非投篮': '標為非投籃',
  '标 1 分（罚球）': '標 1 分（罰球）',
  '标 3 分': '標 3 分',
  '清除分值（回默认 2 分）': '清除分值（回預設 2 分）',
  '未进片段 (X / ` / Backspace)': '未進片段 (X / ` / Backspace)',
  '未进片段 (X / `)': '未進片段 (X / `)',
  '系统拿不准的，需要你看一眼：可能被人挡住、离得远看不清，或者证据互相矛盾。点 ✓ 进「进球」，点 ✕ 进「未进」。': '系統拿不准的，需要你看一眼：可能被人擋住、離得遠看不清，或者證據互相矛盾。點 ✓ 進「進球」，點 ✕ 進「未進」。',
  '系统亲眼看到没进的（弹出来、偏到筐外、从侧边飞出），加上你点过 ✕ 的。默认不导出，可随时改判；未近筐自动过滤收在底部。': '系統親眼看到沒進的（彈出來、偏到筐外、從側邊飛出），加上你點過 ✕ 的。預設不匯出，可隨時改判；未近筐自動過濾收在底部。',
  '系统看到没进的（弹出来、偏到筐外、从侧边飞出），加上你点过 ✕ 的。默认不导出，可随时改判；球没到筐的片段收在底部。': '系統看到沒進的（彈出來、偏到筐外、從側邊飛出），加上你點過 ✕ 的。預設不匯出，可隨時改判；球沒到筐的片段收在底部。',
  'C 保留 · X 未进 · Del 非投篮 · Z 跳过 · {undo} 撤销': 'C 保留 · X 未進 · Del 非投籃 · Z 略過 · {undo} 復原',
  '进球 / 疑似 / 未进 / 全部': '進球 / 疑似 / 未進 / 全部',
  '打开默认审疑似；判进的片段进入进球，判没进进入未进，非投篮移出统计不删原片。打标签不改变档位。导出页默认只勾进球，其他档位可以自己勾选。': '打開預設審疑似；判進的片段進入進球，判沒進進入未進，非投籃移出統計不刪原片。打標籤不改變檔位。匯出頁預設只勾進球，其他檔位可以自己勾選。',
  '每一行是系统认为可能进球的一段。逐个看一遍，是进球就保留，没进就判未进，不是投篮可标为非投篮。': '每一行是系統認為可能進球的一段。逐個看一遍，是進球就保留，沒進就判未進，不是投籃可標為非投籃。',
  '你判没进的': '你判沒進的',
  '进球 ÷ 有效出手（进球加没进）。还没审核的疑似片段、标为非投篮的片段和球没到筐口的片段都不计入。': '進球 ÷ 有效出手（進球加沒進）。還沒審核的疑似片段、標為非投籃的片段和球沒到筐口的片段都不計入。',
  '进球 ÷ 有效出手，未审核、非投篮和球没到筐口的片段不计入': '進球 ÷ 有效出手，未審核、非投籃和球沒到筐口的片段不計入',
  '每人进球': '每人進球',
  '进球时间分布': '進球時間分布',
  '源视频找不到，请到导入页重新定位视频': '源影片找不到，請到匯入頁重新定位影片',
  '视频横竖方向已修正，篮筐和候选需要重新确认并分析': '影片橫直方向已修正，籃框和候選需要重新確認並分析',
  '现在有分析或导出在进行，等它完成再安装，安装时 BHE 会被关闭。': '現在有分析或匯出在進行，等它完成再安裝，安裝時 BHE 會被關閉。',
  '下载完成。安装时 BHE 会被关闭，项目会保留。第一次安装需要允许 BHE「安装未知应用」。': '下載完成。安裝時 BHE 會被關閉，專案會保留。第一次安裝需要允許 BHE「安裝未知應用」。',
  '偏好设置': '偏好設定',
  '帮助': '說明',
  '反馈与版本': '意見回饋與版本',
  '主题': '主題',
  '跟随系统': '跟隨系統',
  '浅色': '淺色',
  '重播本页引导': '重播本頁引導',
  '在导入、审核或导出页可用': '在匯入、審核或匯出頁可用',
  '查看更新状态': '查看更新狀態',
  '最近的报错': '最近的報錯',
  '日志目录': '記錄檔目錄',
  '复制': '複製',
  '本场标签': '本場標籤',
  '标签未完整导入': '標籤未完整匯入',
  '上次配置读取失败': '上次配置讀取失敗',
  '配置保存失败': '配置儲存失敗',
  '发现上次未完成的配置。': '發現上次未完成的配置。',
  '放弃上次配置': '放棄上次配置',
  '选择原视频': '選擇原影片',
  '先选原视频': '先選原影片',
  '支持 MP4、MOV、M4V、AVI、MKV。同一场比赛的多段视频可以一起选，会建成一个项目。原视频不会被修改或上传。': '支援 MP4、MOV、M4V、AVI、MKV。同一場比賽的多段影片可以一起選，會建成一個專案。原影片不會被修改或上傳。',
  '视频较大，分析会久一些': '影片較大，分析會久一些',
  '视频偏大，分析时间会比普通视频长一些': '影片偏大，分析時間會比普通影片長一些',
  '默认分析全片。拖动范围手柄跳过热身、暂停或比赛结束部分，修改会自动保存。': '預設分析全片。拖曳範圍手柄略過熱身、暫停或比賽結束部分，修改會自動儲存。',
  '篮筐区域': '籃框區域',
  '设置篮筐区域': '設定籃框區域',
  '投篮区（橙色）': '投籃區（橙色）',
  '篮网区（白色）': '籃網區（白色）',
  '篮网区': '籃網區',
  '先框投篮区（橙色）': '先框投籃區（橙色）',
  '再框篮网区（白色）': '再框籃網區（白色）',
  '橙框包住篮筐及球飞进、落网的上下范围（比篮圈大一圈，别框进球员和地面）。自动识别不准可直接拖动，篮筐被挡就换一帧。': '橙框包住籃框及球飛進、落網的上下範圍（比籃圈大一圈，別框進球員和地面）。自動辨識不准可直接拖曳，籃框被擋就換一影格。',
  '点「篮网区（白色）」切换到白色框，只覆盖篮圈下沿到网底的篮网摆动范围，用来判断球有没有穿网。别框进篮板、球员或地面；改动会自动保存。': '點「籃網區（白色）」切換到白色框，只覆蓋籃圈下沿到網底的籃網擺動範圍，用來判斷球有沒有穿網。別框進籃板、球員或地面；改動會自動儲存。',
  '选视频 → 定分析范围 → 设篮筐区域 → 开始分析。上面的步骤条可以点回已经完成的步骤，设置会自动保存。': '選影片 → 定分析範圍 → 設籃框區域 → 開始分析。上面的步驟條可以點回已經完成的步驟，設定會自動儲存。',
  '点右下角的按钮开始（多段视频先保存这一段的设置，再在列表里「分析全部」）。分析在后台进行，结束后到「审核」页逐个确认片段。': '點右下角的按鈕開始（多段影片先儲存這一段的設定，再在列表裡「分析全部」）。分析在背景進行，結束後到「審核」頁逐個確認片段。',
  '当前编辑白色篮网区：覆盖篮圈下方到网底，尽量不要包含篮板、球员或地面。': '目前編輯白色籃網區：覆蓋籃圈下方到網底，盡量不要包含籃板、球員或地面。',
  '当前编辑橙色投篮区：覆盖来球路线、篮圈和篮网下方的落球范围。': '目前編輯橙色投籃區：覆蓋來球路線、籃圈和籃網下方的落球範圍。',
  '当前能看清篮筐；如果被挡住，拖进度条换一帧就行。': '目前能看清籃框；如果被擋住，拖進度條換一影格就行。',
  '正在切换框选画面…': '正在切換框選畫面…',
  '系统会先自动识别篮筐。橙色框住投篮区，白色框住篮网摆动范围；拖动或缩放后会自动保存。': '系統會先自動辨識籃框。橙色框住投籃區，白色框住籃網擺動範圍；拖曳或縮放後會自動儲存。',
  '框选画面': '框選畫面',
  '选择原视频后即可框选篮筐区域。': '選擇原影片後即可框選籃框區域。',
  '画面暂不可用': '畫面暫不可用',
  '视频信息已读取，点重新生成画面后即可框选篮筐。': '影片資訊已讀取，點重新生成畫面後即可框選籃框。',
  '重新生成画面': '重新生成畫面',
  '设好篮筐的段会按顺序分析，先完的可以直接去审核。': '設好籃框的段會按順序分析，先完的可以直接去審核。',
  '个片段': '個片段',
  '环境检查': '環境檢查',
  '预处理': '預處理',
  '快速扫描': '快速掃描',
  '筛选片段': '篩選片段',
  '精细分析': '精細分析',
  '篮筐确认': '籃框確認',
  '检查环境': '檢查環境',
  '准备分析画面': '準備分析畫面',
  '筛选进球片段': '篩選進球片段',
  '篮筐逐帧确认': '籃框逐影格確認',
  '准备分析': '準備分析',
  '按每球的进球瞬间，统一设定前后各留几秒。': '按每球的進球瞬間，統一設定前後各留幾秒。',
  '片段备注': '片段備注',
  '例如：补篮、擦筐、镜头遮挡': '例如：補籃、擦筐、鏡頭遮擋',
  '点一条就播对应片段，前后都会多留几秒。': '點一條就播對應片段，前後都會多留幾秒。',
  '找到的投篮片段': '找到的投籃片段',
  '每一行是系统认为可能进球的一段。逐个看一遍，进了点 ✓，没进点 ✕，不是投篮标「非投篮」。': '每一行是系統認為可能進球的一段。逐個看一遍，進了點 ✓，沒進點 ✕，不是投籃標「非投籃」。',
  '默认先审「疑似」：进了点 ✓，没进点 ✕，不是投篮标「非投篮」（不删原视频）。导出默认只导进球。': '預設先審「疑似」：進了點 ✓，沒進點 ✕，不是投籃標「非投籃」（不刪原影片）。匯出預設只導進球。',
  '想把所有片段统一加长或缩短，点这个按钮，设置每个进球「前」「后」各留几秒。只作用于当前列表里的片段（随上方筛选变化），默认不覆盖你手动调整过的片段。': '想把所有片段統一加長或縮短，點這個按鈕，設定每個進球「前」「後」各留幾秒。只作用於目前列表裡的片段（隨上方篩選變化），預設不覆蓋你手動調整過的片段。',
  '单段预览 / 完整原视频': '單段預覽 / 完整原影片',
  '单段预览': '單段預覽',
  '先切到「原视频」，播放到漏掉的进球附近，再点「补漏片段」：会以当前位置作为进球时刻新建一段，在弹出的窗口里用 I / O 或拖动定好开始和结束，点「加入列表」即可。': '先切到「原影片」，播放到漏掉的進球附近，再點「補漏片段」：會以目前位置作為進球時刻新建一段，在彈出的視窗裡用 I / O 或拖曳定好開始和結束，點「加入列表」即可。',
  '疑似：篮网晃动不明显': '疑似：籃網晃動不明顯',
  '疑似：参考画面不够，请确认': '疑似：參考畫面不夠，請確認',
  '疑似：没看清篮网，请确认': '疑似：沒看清籃網，請確認',
  '疑似：快速模式，建议看一眼': '疑似：快速模式，建議看一眼',
  '疑似：画面细节不够，请确认': '疑似：畫面細節不夠，請確認',
  '疑似：没看清是否进筐': '疑似：沒看清是否進筐',
  '疑似：像是进了，请确认': '疑似：像是進了，請確認',
  '疑似：系统拿不准，请确认': '疑似：系統拿不准，請確認',
  '系统把握': '系統把握',
  '综合球路、篮网晃动和反弹等信号得出，仅供参考。': '綜合球路、籃網晃動和反彈等信號得出，僅供參考。',
  '球路评分': '球路評分',
  '落点预判': '落點預判',
  '是否进筐': '是否進筐',
  '初筛通过': '初篩透過',
  '疑似进筐': '疑似進筐',
  '已进筐': '已進筐',
  '未进筐': '未進筐',
  '判断说明': '判斷說明',
  '系统给出当前判断的主要原因。': '系統給出目前判斷的主要原因。',
  '以上指标仅供参考，以你的判断为准。': '以上指標僅供參考，以你的判斷為準。',
  '根据球路预判是否落向篮筐中心，仅供参考。': '根據球路預判是否落向籃框中心，僅供參考。',
  '快速分析不会计算落点预判；切换到标准分析后才会计算。': '快速分析不會計算落點預判；切換到標準分析後才會計算。',
  '球路点太少，无法预判落点。': '球路點太少，無法預判落點。',
  '可能擦筐/弹出': '可能擦筐/彈出',
  '检测篮球撞筐后向上或向外回弹；出现反弹通常降低进球可能性。': '檢測籃球撞筐後向上或向外回彈；出現反彈通常降低進球可能性。',
  '在当前时间补录一段进球': '在目前時間補錄一段進球',
  '判进': '判進',
  '判进：球穿过篮网落下': '判進：球穿過籃網落下',
  '判没进：没有看到球穿过篮筐': '判沒進：沒有看到球穿過籃框',
  '判没进：球不是从篮筐上方落下': '判沒進：球不是從籃框上方落下',
  '判没进：球偏离篮筐口': '判沒進：球偏離籃框口',
  '判没进：没有看到球从网底落下': '判沒進：沒有看到球從網底落下',
  '判没进：球从篮网侧面出来': '判沒進：球從籃網側面出來',
  '判没进：球在篮筐附近弹起': '判沒進：球在籃框附近彈起',
  '判没进：球从篮筐前方掠过，没有进网': '判沒進：球從籃框前方掠過，沒有進網',
  '判没进：球落下时篮网没有动': '判沒進：球落下時籃網沒有動',
  '没看清球是否进筐，请手动确认': '沒看清球是否進筐，請手動確認',
  '拿不准：没看清球是否从篮筐上方落下，请手动确认': '拿不准：沒看清球是否從籃框上方落下，請手動確認',
  '拿不准：没看清球是否从网底落下，请手动确认': '拿不准：沒看清球是否從網底落下，請手動確認',
  '篮网可能没挡住球，请手动确认': '籃網可能沒擋住球，請手動確認',
  '拿不准：请手动确认': '拿不准：請手動確認',
  '正在加载片段和审核记录。': '正在載入片段和審核記錄。',
  '片段读取失败，点重试即可，不用重新分析。': '片段讀取失敗，點重試即可，不用重新分析。',
  '分析完成后会显示片段。': '分析完成後會顯示片段。',
  '当前筛选下没有片段': '目前篩選下沒有片段',
  '没找到进球片段': '沒找到進球片段',
  '快速分析没找到进球（可能漏检）': '快速分析沒找到進球（可能漏檢）',
  '判为进球 (C / Enter)': '判為進球 (C / Enter)',
  '判为进球': '判為進球',
  '显示 / 隐藏球路标注': '顯示 / 隱藏球路標注',
  '归属投篮人（按住 {modifier} 选第 10–18 位）': '歸屬投籃人（按住 {modifier} 選第 10–18 位）',
  '打/取消第 N 个标签（Shift+数字单选）': '打/取消第 N 個標籤（Shift+數字單選）',
  '系统确认进了的球，加上你点过 ✓ 的。导出默认选这一档。': '系統確認進了的球，加上你點過 ✓ 的。匯出預設選這一檔。',
  '系统拿不准、需要你看一眼的球。点 ✓ 算进球，点 ✕ 算未进。': '系統拿不准、需要你看一眼的球。點 ✓ 算進球，點 ✕ 算未進。',
  '系统看到没进的，加上你点过 ✕ 的。默认不导出，随时可改判。': '系統看到沒進的，加上你點過 ✕ 的。預設不匯出，隨時可改判。',
  '没看到球进筐，大多没进；怕漏掉真进球先收在底部，想看可展开。': '沒看到球進筐，大多沒進；怕漏掉真進球先收在底部，想看可展開。',
  '确认重新导出？': '確認重新匯出？',
  '上次导出可能还在进行或已完成，请先看看输出文件夹。': '上次匯出可能還在進行或已完成，請先看看輸出資料夾。',
  '确认，重新导出': '確認，重新匯出',
  '上次导出状态没确认，请先检查是否还在跑': '上次匯出狀態沒確認，請先檢查是否還在跑',
  '导出状态读取异常，请自行确认输出文件': '匯出狀態讀取異常，請自行確認輸出檔案',
  '导出状态保存失败，本次未开始，请重试。': '匯出狀態儲存失敗，本次未開始，請重試。',
  '导出在后台进行，你可以回审核页继续看。': '匯出在背景進行，你可以回審核頁繼續看。',
  '本次按开始导出时的勾选来导出，之后的修改会在下次导出生效。': '本次按開始匯出時的勾選來匯出，之後的修改會在下次匯出生效。',
  '勾好分类和标签就能导出；想逐段调整可去审核页。': '勾好分類和標籤就能匯出；想逐段調整可去審核頁。',
  '先选导出哪些球，也可按标签筛选': '先選匯出哪些球，也可按標籤篩選',
  '旧版项目缺少校验信息，无法确认原视频是否被改动。': '舊版專案缺少驗證資訊，無法確認原影片是否被改動。',
  '无法自动转换 HDR 色彩，导出画面可能偏亮或发灰': '無法自動轉換 HDR 色彩，匯出畫面可能偏亮或發灰',
  '原视频色彩信息不完整，HDR 画面可能偏亮': '原影片色彩資訊不完整，HDR 畫面可能偏亮',
  '进球前 1 秒半速慢放，进筐后恢复原速（每球多约 1.3 秒）。': '進球前 1 秒半速慢放，進筐後恢復原速（每球多約 1.3 秒）。',
  '片段后重播进筐瞬间 · 每球多约 1.6 秒': '片段後重播進筐瞬間 · 每球多約 1.6 秒',
  '片段播完后，半速特写回放进筐瞬间（每球多约 1.6 秒）。': '片段播完後，半速特寫回放進筐瞬間（每球多約 1.6 秒）。',
  '分析服务意外退出了，请重试或重启 BHE': '分析服務意外退出了，請重試或重啓 BHE',
  '分析服务还没启动好，请稍等几秒再试': '分析服務還沒啓動好，請稍等幾秒再試',
  '分析服务连接中断，请重试或重启 BHE': '分析服務連接中斷，請重試或重啓 BHE',
  '操作超时，请稍后重试': '操作超時，請稍後重試',
  '服务返回异常，请重试': '服務返回異常，請重試',
  '分析服务已关闭': '分析服務已關閉',
  '当前项目还没选视频，请先去导入页选择': '目前專案還沒選影片，請先去匯入頁選擇',
  '缺少内置分析组件，请重新安装 BHE；仍不行请点「反馈」发给我们。': '缺少內建分析組件，請重新安裝 BHE；仍不行請點「意見回饋」發給我們。',
  '缺少投篮人识别组件，请重新安装完整版 BHE 后再试。': '缺少投籃人辨識組件，請重新安裝完整版 BHE 後再試。',
  '分析组件不完整，请重装最新版 BHE；仍不行请点「反馈」发给我们。': '分析組件不完整，請重裝最新版 BHE；仍不行請點「意見回饋」發給我們。',
  '分析服务无法启动。请先安装微软 VC++ 运行库并重启电脑；仍不行请点「反馈」把诊断信息发给我们。': '分析服務無法啓動。請先安裝微軟 VC++ 執行庫並重啓電腦；仍不行請點「意見回饋」把診斷資訊發給我們。',
  '分析服务无法启动。请重装最新版 BHE；仍不行请点「反馈」把诊断信息发给我们。': '分析服務無法啓動。請重裝最新版 BHE；仍不行請點「意見回饋」把診斷資訊發給我們。',
  '有其他分析或导出正在跑，请等它结束再试': '有其他分析或匯出正在跑，請等它結束再試',
  '请先框好篮筐再开始分析': '請先框好籃框再開始分析',
  '分析完了但没检测到篮球，请把橙框拉大些或检查画面': '分析完了但沒檢測到籃球，請把橙框拉大些或檢查畫面',
  '无法读取这个视频，请确认文件没损坏': '無法讀取這個影片，請確認檔案沒損壞',
  '项目文件已损坏，无法打开': '專案檔案已損壞，無法打開',
  '保存路径太长（超过 Windows 限制），请选更靠外层的文件夹或改短文件名': '儲存路徑太長（超過 Windows 限制），請選更靠外層的資料夾或改短檔案名',
  '该时间段画面异常，无法合并，请微调起止时间或重导原视频': '該時間段畫面異常，無法合併，請微調起止時間或重導原影片',
  '合并后的视频校验失败，请重试或改用单独导出': '合併後的影片驗證失敗，請重試或改用單獨匯出',
  '上次导出记录已过期，请重新导出': '上次匯出記錄已過期，請重新匯出',
  '片段列表已更新，请重新确认导出范围': '片段列表已更新，請重新確認匯出範圍',
  '选中的视频和之前不是同一段，已清空旧片段和篮筐框选，请重新设置后再分析。': '選取的影片和之前不是同一段，已清空舊片段和籃框框選，請重新設定後再分析。',
  '无法打开文件夹，请复制路径手动打开': '無法打開資料夾，請複製路徑手動打開',
  '自动更新失败，请打开所在文件夹手动安装': '自動更新失敗，請打開所在資料夾手動安裝',
  '全程本机处理，原视频不会上传': '全程本機處理，原影片不會上傳',
  '更新文件校验未通过，请稍后重试': '更新檔案驗證未透過，請稍後重試',
  '安装包下载不完整，请重新下载': '安裝包下載不完整，請重新下載',
  '上一个文件窗口还没关，请先关掉再试。': '上一個檔案視窗還沒關，請先關掉再試。',
  '已下载好。退出 BHE 后打开安装包，把 BHE 拖进「应用程序」覆盖安装即可，已有项目不会丢。': '已下載好。退出 BHE 後打開安裝包，把 BHE 拖進「應用程式」覆蓋安裝即可，已有專案不會丟。',
  '标准（推荐）': '標準（推薦）',
  '速度与准确度均衡，适合大多数比赛': '速度與準確度均衡，適合大多數比賽',
  '画面细节更清楚，耗时更长更费电': '畫面細節更清楚，耗時更長更費電',
  '拖动可调整顺序': '拖曳可調整順序',
  '分组内不能有重名标签': '分組內不能有重名標籤',
  '还没有分组。把当前标签存成一组，以后新项目可一键导入。': '還沒有分組。把目前標籤存成一組，以後新專案可一鍵匯入。',
  '只勾选本次用到的标签，不会改动原分组。': '只勾選本次用到的標籤，不會改動原分組。',
  '这组还没有标签': '這組還沒有標籤',
  '已有标签会保留，选择分组只会追加。': '已有標籤會保留，選擇分組只會追加。',
  '还没有标签': '還沒有標籤',
  '已有同名标签': '已有同名標籤',
  '已按标签和篮筐复核筛选': '已按標籤和籃框復核篩選',
  '已按标签筛选': '已按標籤篩選',
  '选择标签': '選擇標籤',
  '系统判断依据': '系統判斷依據',
  '进筐评分': '進筐評分',
  '系统判断': '系統判斷',
  '球路点数': '球路點數',
  '绿色：进筐位置': '綠色：進筐位置',
  '橙色：球路与位置': '橙色：球路與位置',
  '系统判断仅供参考，是否算进球由你决定。': '系統判斷僅供參考，是否算進球由你決定。',
  '片段数': '片段數',
  '上一次导出可能还没完全结束，请先点「检查状态」确认。': '上一次匯出可能還沒完全結束，請先點「檢查狀態」確認。',
  '上次分析还没完全停下，请先点「检查状态」确认。': '上次分析還沒完全停下，請先點「檢查狀態」確認。',
  '上次任务还没完全停下，请先点「检查状态」确认。': '上次任務還沒完全停下，請先點「檢查狀態」確認。',
  '上次分析已中断，可以重新开始。': '上次分析已中斷，可以重新開始。',
  '上次分析还没完全停下，请先确认停止后再导出。': '上次分析還沒完全停下，請先確認停止後再匯出。',
  '当前设备暂不支持本地分析，请升级或重装应用。': '目前設備暫不支援本機分析，請升級或重裝應用。',
  '当前设备暂不支持导出，请重装应用后重试。': '目前設備暫不支援匯出，請重裝應用後重試。',
  '当前设备暂不支持保存到相册，请重装应用后重试。': '目前設備暫不支援儲存到相冊，請重裝應用後重試。',
  '项目包已损坏或不完整，无法导入。': '專案包已損壞或不完整，無法匯入。',
  '每个标签各导一个视频（不选标签则按全部标签分别导出）': '每個標籤各導一個影片（不選標籤則按全部標籤分別匯出）',
  '橙框内是要留下的竖屏画面（输出 1080×1920）。': '橙框內是要留下的直式畫面（輸出 1080×1920）。',
  '竖屏需重新生成画面，耗时费电，建议插电并保持亮屏；1080p 原视频裁切后会略微变糊。': '直式需重新生成畫面，耗時費電，建議插電並保持亮屏；1080p 原影片裁切後會略微變糊。',
  '将转为普通色彩导出，颜色会比原视频略淡': '將轉為普通色彩匯出，顏色會比原影片略淡',
  '切换上一段 / 下一段': '切換上一段 / 下一段',
  '判定后自动跳到下一段': '判定後自動跳到下一段',
  '还没有片段': '還沒有片段',
  '分析没有找到片段，也可以手动补一个片段。': '分析沒有找到片段，也可以手動補一個片段。',
  '文件选择器还没关掉，请稍等几秒或重启 App 再试。': '檔案選擇器還沒關掉，請稍等幾秒或重啓 App 再試。',
  '手机不支持这个视频格式，建议先转成普通 MP4 再导入。': '手機不支援這個影片格式，建議先轉成普通 MP4 再匯入。',
  '会删除这个项目和里面的导出文件，不会删相册里的原视频。': '會刪除這個專案和裡面的匯出檔案，不會刪相冊里的原影片。',
  '这个视频本来就是竖屏，不需要跟球': '這個影片本來就是直式，不需要跟球',
  '规划取景': '規劃取景',
  '第三方许可': '第三方授權',
  '拍摄指南': '拍攝指南',
  '投篮人分组': '投籃人分組',
  '导出记录': '匯出記錄',
  '清理预览缓存': '清理預覽快取',
  '项目详情': '專案詳情',
  '拉太大了': '拉太大了',
  '框太大了': '框太大了',
  '框太小了': '框太小了',
  '疑似': '疑似',
  '不限': '不限',
  'App 版本': 'App 版本',
  '安卓版本': 'Android 版本',
  'SDK': 'SDK',
  '未知': '未知',
  '所在位置': '所在位置',
  '最近修改': '最近修改',
  '片段': '片段',
  '已分析': '已分析',
  '部分完成': '部分完成',
  '全部完成': '全部完成',
  '操作已取消': '操作已取消',
  '重命名': '重新命名',
  '已保留': '已保留',
  '收起': '收起',
  '正在取消': '正在取消',
  '分析完成': '分析完成',
  '推理': '推論',
  '退出 BHE？': '離開 BHE？',
  '−5 秒': '−5 秒',
  '+5 秒': '+5 秒',
  '正在查看': '正在檢視',
  '全部': '全部',
  '重新配置': '重新設定',
  '已用': '已用',
  '上滑 / 下滑': '上滑 / 下滑',
  '分析已取消': '分析已取消',
  '保留': '保留',
  '排除': '排除',
  '保留片段': '保留片段',
  '最小化': '最小化',
  '取消': '取消',
  '更多操作': '更多操作',
  '添加': '新增',
  '分析': '分析',
  '清除': '清除',
  '未近筐': '未近框',
  '看完整出手': '看完整出手',
  '播放位置': '播放位置',
  '前': '前',
  '播放': '播放',
  '重播': '重播',
  '秒': '秒',
  '重新分析': '重新分析',
  '播放速度': '播放速度',
  '音量 -10%': '音量 -10%',
  '音量 +10%': '音量 +10%',
  '例如 #10 Kobe': '例如 #10 Kobe',
  '管理': '管理',
  '可能擦框偏出': '可能擦框偏出',
  '分享': '分享',
  '知道了': '知道了',
  '先取消': '先取消',
  '快速分析': '快速分析',
  '使用全片': '使用全片',
  '原比例': '原比例',
  '放大': '放大',
  '返回上一步': '返回上一步',
  '完成': '完成',
  '段待分析': '段待分析',
  '分析中': '分析中',
  '已取消': '已取消',
  '未分析': '未分析',
  '上移': '上移',
  '下移': '下移',
  '分析全部': '分析全部',
  '不使用': '不使用',
  '播放（Space）': '播放（Space）',
  '高': '高',
  '中': '中',
  '低': '低',
  '代理': '代理',
  '封面': '封面',
  '播放片段': '播放片段',
  '正在取消分析…': '正在取消分析…',
  '已完成': '已完成',
  '未完成': '未完成',
  '引擎': '引擎',
  '只分析需要的一段': '只分析需要的一段',
  '正确：白色框只覆盖篮网摆动范围': '正確：白色框只覆蓋籃網擺動範圍',
  '太大：别把篮板、球员或地面框进去': '太大：別把籃板、球員或地面框進去',
  '太小：只框网口，漏掉网底的摆动': '太小：只框網口，漏掉網底的擺動',
  '投篮分析区（橙色）': '投籃分析區（橙色）',
  '篮网检测区（白色）': '籃網偵測區（白色）',
  '看示例': '看範例',
  '重新定位': '重新定位',
  '生成片段': '產生片段',
  '上一步': '上一步',
  '下一步': '下一步',
  '返回': '返回',
  'GitHub 提交': 'GitHub 回報',
  '版本': '版本',
  '分析引擎版本': '分析引擎版本',
  '查看': '檢視',
  '不加效果': '不加效果',
  '命中率': '命中率',
  '深色': '深色',
  '生成封面': '產生封面',
  '加速': '加速',
  '整理片段': '整理片段',
  '加入列表': '加入清單',
  '上一段': '上一段',
  '下一段': '下一段',
  '拿不准': '不確定',
  '等待分析出片段': '等待分析出片段',
  '离开导入页时未能保存这次改动': '離開匯入頁時未能儲存這次變更',
  '编辑': '編輯',
  '\n实际耗时会受视频编码、磁盘和设备负载影响。': '\n實際耗時會受影片編碼、磁碟和裝置負載影響。',
  '「全部」是系统找到的所有候选；「保留」是还没被排除的（包括你点了保留的和还没审核的）；「排除」是你打了叉的。\n推荐：看完一遍后点「保留」再过一遍，这里的就是最终会导出的；还可以在「保留」里接着按球员标签、篮筐检测结果筛选，挑出要重点检查的。': '「全部」是系統找到的所有候選；「保留」是還沒被排除的（包括你點了保留的和還沒審核的）；「排除」是你打了叉的。\n推薦：看完一遍後點「保留」再過一遍，這裡的就是最終會匯出的；還可以在「保留」裡接著按球員標籤、籃框偵測結果篩選，挑出要重點檢查的。',
  '上次识别已中断，可以重新识别': '上次辨識已中斷，可以重新辨識',
  '低置信度': '低信心度',
  '你排除的': '你排除的',
  '保留片段 (C / Enter)': '保留片段 (C / Enter)',
  '候选已发生变化，请刷新': '候選已發生變化，請重新整理',
  '先框投篮分析区（橙色）': '先框投籃分析區（橙色）',
  '全部 / 保留 / 排除': '全部 / 保留 / 排除',
  '再框篮网检测区（白色）': '再框籃網偵測區（白色）',
  '出手图为空': '出手圖為空',
  '出手图已失效': '出手圖已失效',
  '分享全部': '分享全部',
  '名单中已有同名球友': '名單中已有同名球友',
  '命中率（估算）': '命中率（估算）',
  '完成管理': '完成管理',
  '已保留片段': '已保留片段',
  '已排除': '已排除',
  '已有重型任务正在运行': '已有重型任務正在執行',
  '快捷键\nSpace  播放/暂停\nL  循环当前\nA  显示/关闭标注\n↑ / ↓  切换候选\n← / →  快退/快进 2 秒 · 加 Shift 每次 0.1 秒\nC / Enter  保留\nX / ` / Backspace  排除\n1–9、Q–P  设置球员标签 · 0  清除\nCmd/Ctrl+Z  撤销': '快捷鍵\nSpace  播放/暫停\nL  循環目前\nA  顯示/關閉標註\n↑ / ↓  切換候選\n← / →  快退/快進 2 秒 · 加 Shift 每次 0.1 秒\nC / Enter  保留\nX / ` / Backspace  排除\n1–9、Q–P  設定球員標籤 · 0  清除\nCmd/Ctrl+Z  復原',
  '所有原视频均不可读取或已变化': '所有原影片均無法讀取或已變化',
  '所有原视频均已变化': '所有原影片均已變化',
  '投手模型未安装或无法读取。请重新安装含投手模型的桌面运行时；源码安装可运行 scripts/prepare_shooter_models.py --output models/shooter。': '投手模型未安裝或無法讀取。請重新安裝含投手模型的桌面執行環境；原始碼安裝可執行 scripts/prepare_shooter_models.py --output models/shooter。',
  '投篮人不存在': '投籃人不存在',
  '排除片段': '排除片段',
  '排除片段 (X / ` / Backspace)': '排除片段 (X / ` / Backspace)',
  '推定穿框': '推定穿框',
  '无法启动识别任务': '無法啟動辨識任務',
  '无法解码候选片段，请重新关联可读取的原视频。': '無法解碼候選片段，請重新關聯可讀取的原影片。',
  '橙色框覆盖球靠近篮圈上方、穿过篮圈到落出网下的整段路线。区域要明显大于篮圈，宽约占画面的四分之一以上，太小系统会提示；别框进整块篮板、球员或地面。系统会先自动识别，不准就拖动或缩放；篮筐被挡住先换画面时间。': '橙色框覆蓋球靠近籃圈上方、穿過籃圈到落出網下的整段路線。區域要明顯大於籃圈，寬約佔畫面的四分之一以上，太小系統會提示；別框進整塊籃板、球員或地面。系統會先自動辨識，不準就拖動或縮放；籃框被擋住先換畫面時間。',
  '没有可撤销的纠错': '沒有可復原的更正',
  '没有可识别的候选片段': '沒有可辨識的候選片段',
  '点「篮网检测区」切换到白色框，只覆盖篮圈下沿到网底的篮网摆动范围，用来判断球有没有穿网。别框进篮板、球员或地面；改动自动保存。': '點「籃網偵測區」切換到白色框，只覆蓋籃圈下沿到網底的籃網擺動範圍，用來判斷球有沒有穿網。別框進籃板、球員或地面；變更自動儲存。',
  '球友名称已被修改': '球友名稱已被修改',
  '等待 Engine': '等待 Engine',
  '该片段没有可留存的出手图': '該片段沒有可留存的出手圖',
  '请先关联到本场名单中的球友': '請先關聯到本場名單中的球友',
  '请先恢复或取消未完成的任务': '請先恢復或取消未完成的任務',
};

const _japaneseText = <String, String>{
  '先看进筐前后': 'ゴール前後を確認',
  '看完整出手': 'シュート全体を見る',
  '请输入有效时间：范围须在视频内，且时长至少为 1 秒。': '有効な時間を入力してください。範囲は動画内で、長さは1秒以上である必要があります。',
  'BHE': 'BHE',
  '项目': 'プロジェクト',
  '导入': '読み込み',
  '审核': '確認',
  '分析后顺便准备': '解析後にまとめて準備',
  '竖屏跟球': '縦型ボール追跡',
  '投篮人分组': 'シューター分け',
  '分析完顺便生成 9:16 竖屏预览，会增加分析时间': '解析後に9:16の縦型プレビューを作成します（解析時間が増えます）',
  '自动把进球和疑似片段（跳过可能没进）按投篮人分组，会增加分析时间': 'ゴールと要確認クリップ（ミス可能性は除く）をシューターごとに自動分類します（解析時間が増えます）',
  '等分析与后台处理完即可导出': '解析とバックグラウンド処理が完了すると書き出せます',
  '后台处理中': 'バックグラウンド処理中',
  '准备明细': '準備の詳細',
  '仍可审核': '確認を続けられます',
  '排队中': '待機中',
  '正在处理': '処理中',
  '已完成': '完了',
  '无需处理': '処理不要',
  '失败': '失敗',
  '已取消': 'キャンセル済み',
  '后台处理已暂停': 'バックグラウンド処理を一時停止中',
  '当前视频分析结束后暂停': '現在の動画の解析終了後に一時停止',
  '正在停止准备': '準備を停止しています',
  '取消后台处理': 'バックグラウンド処理をキャンセル',
  '退出会暂停后台处理，重新打开项目后可以继续。': '終了するとバックグラウンド処理を一時停止します。プロジェクトを再度開くと続行できます。',
  '退出并保留进度': '進捗を保存して終了',
  '分析完本段后暂停': 'この動画の解析後に一時停止',
  '继续处理': '処理を続行',
  '重试此项': '再試行',
  '部分后台处理失败': '一部のバックグラウンド処理に失敗しました',
  '原视频无法读取或已变化。': '元動画を読み込めないか、変更されています。',
  '项目磁盘空间不足。': 'プロジェクトの空き容量が不足しています。',
  '请确认篮筐区域。': 'リング領域を確認してください。',
  '无法生成竖屏预览。': '縦型プレビューを作成できませんでした。',
  '投篮人分组失败': 'シューター分けに失敗しました',
  '当前视频分析失败，请检查项目后重试。': '現在の動画の解析に失敗しました。プロジェクトを確認して再試行してください。',
  '导出': '書き出し',
  '新建项目': '新規プロジェクト',
  '打开项目包': 'プロジェクトを開く',
  '删除项目': 'プロジェクトを削除',
  '重命名项目': 'プロジェクト名を変更',
  '项目名称': 'プロジェクト名',
  '例如：10 月 24 日 训练赛': '例：10月24日 練習試合',
  '项目名称不能为空': 'プロジェクト名を入力してください',
  '项目名称保存失败，请重试': 'プロジェクト名を保存できませんでした。再試行してください',
  '只修改显示名称，项目文件夹和已导出的视频不受影响。': '表示名のみ変更されます。フォルダや書き出し済み動画には影響しません。',
  '保存': '保存',
  '取消': 'キャンセル',
  '关闭': '閉じる',
  '文件存放位置': 'ファイル保存先',
  '选择文件夹': 'フォルダを選択',
  '恢复自动': '自動に戻す',
  '当前生效位置': '現在の保存先',
  '已选择的文件夹': '選択されたフォルダ',
  '项目与分析数据': 'プロジェクトと解析データ',
  '导出临时文件夹': '書き出し一時フォルダ',
  '新项目和后续导出会使用这里的目录；已有项目位置不变，导出成片仍按导出时选择的位置保存。': '新規プロジェクトと以降の書き出しに適用されます。既存プロジェクトの場所は変わらず、書き出し先は毎回選択した場所に保存されます。',
  '当前目录由系统配置锁定，无法在此修改': 'このディレクトリはシステム設定でロックされているため変更できません',
  '工作目录无法访问或写入，请在偏好设置中重新选择文件夹。': '作業ディレクトリにアクセスまたは書き込みできません。環境設定でフォルダを選び直してください。',
  '工作目录位于已有项目内，请重新选择项目之外的文件夹。': '作業ディレクトリが既存プロジェクト内にあります。プロジェクト外のフォルダを選んでください。',
  '无法保存工作目录设置，请重新选择文件夹。': '作業ディレクトリ設定を保存できませんでした。フォルダを選び直してください。',
  '该项目文件夹内还有其他项目，已取消删除以保护其中的数据。': 'このフォルダ内に他のプロジェクトが含まれているため、データ保護のため削除を中止しました。',
  '无法打开文件夹选择窗口，请重试。': 'フォルダ選択画面を開けませんでした。再試行してください。',
  '打开文件夹': 'フォルダを開く',
  '项目信息': 'プロジェクト情報',
  '创建时间': '作成日時',
  '视频段数': '動画本数',
  '段': '本',
  '已确认进球': '確定ゴール',
  '存储位置': '保存場所',
  '更多': 'その他',
  '反馈': 'フィードバック',
  '关于 BHE': 'BHEについて',
  '返回项目': 'プロジェクトに戻る',
  '本地处理': 'ローカル処理',
  '简体中文': '简体中文',
  'English': 'English',
  '任务仍在进行': '処理を実行中',
  '退出 BHE？': 'BHEを終了しますか？',
  '取消任务并退出': '処理をキャンセルして終了',
  '退出软件': 'アプリを終了',
  '返回': '戻る',
  '关闭当前项目？': '現在のプロジェクトを閉じますか？',
  '关闭前会先取消当前任务，项目和原视频都不会删。': '閉じる前に現在の処理をキャンセルします。プロジェクトと元動画は削除されません。',
  '项目和原视频都会保留，下次可从列表重新打开。': 'プロジェクトと元動画は保持され、次回また一覧から開けます。',
  '取消任务并关闭': '処理をキャンセルして閉じる',
  '关闭项目': 'プロジェクトを閉じる',
  '分析就绪': '解析準備完了',
  '分析未启动': '解析未起動',
  '正在启动': '起動中',
  '分析异常': '解析エラー',
  '收起侧边栏': 'サイドバーを折りたたむ',
  '展开侧边栏': 'サイドバーを展開',
  '当前任务还在进行，退出前需要先取消任务。': '処理を実行中です。終了する前にキャンセルする必要があります。',
  '确认退出 BHE？已保存的项目不会丢失。': 'BHEを終了しますか？保存済みプロジェクトは失われません。',
  '再按一次返回键退出 BHE': 'もう一度戻るを押すとBHEを終了します',
  '把整场比赛，变成你的高光。': '試合まるごとを、あなたのハイライトに。',
  '导入固定机位录像，自动找出进球，挑完直接导出集锦。全程本机处理，不上传、不改原视频。': '固定カメラの動画を読み込むだけでゴールを自動検出し、選んですぐハイライトを書き出せます。すべて端末内で処理され、元動画のアップロードや変更はしません。',
  '打开项目': 'プロジェクトを開く',
  '选择固定机位录像（同场多段可一起选），自动找篮筐并切出进球片段供审核导出。': '固定カメラの動画を選択（同じ試合の複数動画も可）。リングを自動検出してゴールクリップを切り出します。',
  '视频时长': '動画の長さ',
  '最近项目': '最近のプロジェクト',
  '刷新最近项目': '最近のプロジェクトを更新',
  '删除项目？': 'プロジェクトを削除しますか？',
  '项目位置经过快捷方式，无法直接删除。请到原文件夹打开后再删。': 'このプロジェクトはシンボリックリンク経由のため直接削除できません。元のフォルダから開いて削除してください。',
  '还没有项目': 'プロジェクトがありません',
  '加载最近项目失败': '最近のプロジェクトを読み込めませんでした',
  '新建一个项目后，分析记录和导出历史会显示在这里。': '新規プロジェクトを作成すると、解析記録や書き出し履歴がここに表示されます。',
  '导出集锦': 'ハイライトを書き出し',
  '视频格式': '動画フォーマット',
  '导出方式': '書き出し方法',
  '未标记': '未分類',
  '筛选标签': 'タグで絞り込み',
  '全部标签': 'すべてのタグ',
  '已标记': 'タグあり',
  '当前筛选': '現在の絞り込み',
  '取消导出': '書き出しをキャンセル',
  '视频还在分析中，完成后就能导出。': '動画を解析中です。完了すると書き出せます。',
  '当前结果来自快速分析，可能漏检；如需更完整结果，建议先用标准模式重新分析。': '現在の結果は高速解析によるもので、取りこぼしがある可能性があります。より正確な結果が必要な場合は標準モードで再解析してください。',
  '关闭提示': 'ヒントを閉じる',
  '上次导出已中断，可以从原设置重新导出。': '前回の書き出しが中断されました。同じ設定で再書き出しできます。',
  '项目工作台': 'プロジェクトワークスペース',
  '开始一个视频项目': '動画プロジェクトを開始',
  '选择视频': '動画を選択',
  '配置好分析区域后即可开始识别。': '解析エリアを設定すると検出を開始できます。',
  '正在准备视频': '動画を準備中',
  '选择一段比赛视频': '試合動画を選択',
  'BHE 会在本机找出进球片段，之后由你快速审核。': 'BHEが端末内でゴール候補を検出し、すばやく確認できます。',
  '分析配置': '解析設定',
  '自动保存': '自動保存',
  '分析质量': '解析品質',
  '片段时长': 'クリップの長さ',
  '篮筐区域': 'リング領域',
  '尚未设置': '未設定',
  '已设置': '設定済み',
  '分析范围': '解析範囲',
  '没有找到片段。建议检查篮筐区域或分析范围后重新分析。': 'クリップが見つかりませんでした。リング領域または解析範囲を確認して再解析してください。',
  '上次分析未完成，可以重新开始。': '前回の解析が未完了です。やり直せます。',
  '开始分析': '解析を開始',
  '重新分析': '再解析',
  '分析期间请保持 BHE 在前台并保持屏幕亮起。锁屏或切到后台可能导致分析变慢或暂停。': '解析中はBHEを前面に表示し、画面を点灯させたままにしてください。ロックやバックグラウンドでは遅くなったり一時停止する場合があります。',
  '开始': '開始',
  '自动硬件加速': '自動ハードウェアアクセラレーション',
  '标准（推荐）': '標準（推奨）',
  '高质量': '高品質',
  '正在分析视频': '動画を解析中',
  '检查视频': '動画を確認中',
  '显示轨迹': '軌道を表示',
  '隐藏轨迹': '軌道を非表示',
  '操作提示': '操作ヒント',
  '更多审核操作': 'その他の確認操作',
  '调整片段范围': 'クリップ範囲を調整',
  '查看判断依据': '判定根拠を見る',
  '导出选中片段': '選択したクリップを書き出し',
  '重播': 'リプレイ',
  '打开自动重播': '自動リプレイをオン',
  '关闭自动重播': '自動リプレイをオフ',
  '播放速度': '再生速度',
  '原视频': '元動画',
  '选中': '採用',
  '不选': '除外',
  '审核完成': '確認完了',
  '稍后导出': 'あとで書き出し',
  '去导出': '書き出しへ',
  '从固定机位录像中自动找进球，快速挑完导出个人或全场集锦。': '固定カメラの動画からゴールを自動検出し、すばやく選んで個人・試合全体のハイライトを書き出せます。',
  '反馈邮箱': 'フィードバック用メール',
  '即将开放': '近日公開',
  '发送反馈': 'フィードバックを送信',
  '分析在本机运行，完成后会自动保存结果。': '解析は端末内で実行され、完了後に自動保存されます。',
  '准备分析': '解析を準備中',
  '输出': '出力',
  '可选': '任意',
  '输出方式': '出力方式',
  '配置分析项目': '解析プロジェクトを設定',
  '按步骤确认视频、分析范围和篮筐区域，最后再开始分析。': '手順に沿って動画・解析範囲・リング領域を確認し、解析を開始します。',
  '先选一段固定机位比赛录像，配好范围和篮筐就能开始分析。': '固定カメラの試合動画を選び、範囲とリングを設定して解析を開始します。',
  '重新定位视频': '動画を再リンク',
  '更换视频': '動画を変更',
  '下一步': '次へ',
  '确认配置并开始分析': '設定を確認して解析を開始',
  '确认': '確認',
  '播放片段会在范围内循环；拖动两端、拖到边缘可继续延长，或用 I / O 把当前位置设为开始 / 结束。原视频不会被修改。': 'クリップは範囲内でループ再生されます。両端をドラッグするか、I / Oキーで現在位置を開始 / 終了に設定できます。元動画は変更されません。',
  '已定位到当前画面，用 I / O 定好起止时间后添加。': '現在のフレームに移動しました。I / Oキーで開始・終了時刻を決めて追加してください。',
  '播放片段（Space）': 'クリップを再生（Space）',
  '暂停（Space）': '一時停止（Space）',
  '预览结尾': '終了付近をプレビュー',
  '范围内': '範囲内',
  '范围前': '範囲前',
  '范围后': '範囲後',
  '设为开始（I）': '開始に設定（I）',
  '设为结束（O）': '終了に設定（O）',
  '开头 −2 秒': '先頭 −2秒',
  '结尾 +2 秒': '末尾 +2秒',
  '前后各 +2 秒': '前後 +2秒',
  '进球时刻': 'ゴール瞬間',
  '原范围': '元の範囲',
  '片段时间轴': 'クリップタイムライン',
  '清除筛选': '絞り込みを解除',
  '更多操作': 'その他の操作',
  '补漏片段': '見逃し補完',
  '系统判非投篮：球没到篮筐': '非シュート判定：ボールがリングに届かず',
  '撤销上一步': '直前の操作を取り消す',
  '调整范围': '範囲を調整',
  '备注': 'メモ',
  '评分': 'スコア',
  '信号': 'シグナル',
  '当前片段': '現在のクリップ',
  '分析详情': '解析の詳細',
  '合并成一个视频': '1本の動画に結合',
  '按时间顺序拼接为一个 MP4，适合直接分享。': '時系列順に1本のMP4に結合します。そのまま共有するのに便利です。',
  '每个片段单独导出': 'クリップごとに個別書き出し',
  '每段一个文件，放进同一个文件夹，适合二次剪辑。': '1クリップ1ファイルで同じフォルダに出力します。再編集に向いています。',
  '最近导出': '最近の書き出し',
  '正在导出': '書き出し中',
  '继续上次': '前回の続き',
  '继续审核': '確認を続ける',
  '继续配置': '設定を続ける',
  '还没有打开的项目': '開いているプロジェクトがありません',
  '新建项目，或从下方最近项目中打开一个继续。': '新規プロジェクトを作成するか、下の最近のプロジェクトから開いてください。',
  'MP4 · MOV · M4V · AVI · MKV · 不改原视频': 'MP4 · MOV · M4V · AVI · MKV · 元動画は変更しません',
  '片段': 'クリップ',
  '进球': 'ゴール',
  '未进': 'ミス',
  '待审核': '未確認',
  '已导出': '書き出し済み',
  '暂无片段': 'クリップなし',
  '视频缺失': '動画が見つかりません',
  '分析中': '解析中',
  '项目操作': 'プロジェクト操作',
  '确认并分析': '確認して解析',
  '重新分析后会替换现有片段': '再解析すると既存のクリップは置き換えられます',
  '分析时长': '解析時間',
  '跳过时长': 'スキップ時間',
  '暂时没有可分析的段': '解析可能な動画がありません',
  '所有视频段都已分析完成': 'すべての動画の解析が完了しました',
  '、': '、',
  '设为起点': '開始に設定',
  '设为终点': '終了に設定',
  '配置摘要': '設定概要',
  '修改': '変更',
  '分析模式': '解析モード',
  '完整检测，漏检更少。': '高精度で検出し、取りこぼしを減らします。',
  '降低画质快速扫描，耗时更短，但可能漏掉少量进球。': '画質を落として高速スキャンします。短時間で終わりますが、少数のゴールを見逃す可能性があります。',
  '推荐': '推奨',
  '审核时仍可单独调整每个片段': '確認時にクリップごと個別に調整できます',
  '也可以把一段或多段视频拖到这里': '1本以上の動画をここにドラッグ＆ドロップすることもできます',
  '松开即可新建项目': '離して新規プロジェクトを作成',
  '不支持这个文件，请拖入 MP4、MOV、M4V、AVI 或 MKV 视频': 'このファイルは非対応です。MP4、MOV、M4V、AVI、またはMKV動画をドロップしてください',
  '导出哪些': '書き出し内容',
  '每段一个视频': 'クリップごとに1本',
  '合成一个视频': '1本に結合',
  '每个标签一个视频': 'タグごとに1本',
  '怎么裁的': '切り抜き方法',
  '查看进度': '進捗を見る',
  '集锦导出好了': 'ハイライトの書き出しが完了しました',
  '没有导出成功': '書き出しに失敗しました',
  '全部重新导出': 'すべて再書き出し',
  '换设置再导': '設定を変えて再書き出し',
  '分享失败': '共有に失敗しました',
  '保存到相册失败': '写真への保存に失敗しました',
  '先选文件，再分享或保存': '共有または保存する前にファイルを選択してください',
  '合并没成功': '結合に失敗しました',
  '导出没做完': '書き出しが完了しませんでした',
  '正在检查本机文件…': '端末内のファイルを確認中…',
  '请保持本页打开，不要锁屏。后台导出可能中断。': 'この画面を開いたまま、画面をロックしないでください。バックグラウンドでは中断される場合があります。',
  '等上一次导出结束': '前回の書き出し終了を待機中',
  '取消等待': '待機をキャンセル',
  '还没确认停下': '停止未確認',
  '上一次还没确认停下。新导出会等它结束。': '前回の停止が確認できていません。新しい書き出しは終了を待ってから開始します。',
  '重启后可在导出历史里查看已有文件，或接着导未完成的任务。': '再起動後、書き出し履歴から既存ファイルを確認したり未完了の書き出しを続けられます。',
  '继续导出': '書き出しを続行',
  '开始新的导出': '新しい書き出しを開始',
  '跳过此项并继续': 'この項目をスキップして続行',
  '导出完成，有几段被跳过': '書き出し完了（一部スキップ）',
  '这次导出没法接着跑了，请刷新记录或重新导出。': 'この書き出しは続行できません。履歴を更新するか再書き出ししてください。',
  '横屏转竖屏': '横型から縦型に変換',
  '选择一个已剪好的横屏视频，预览并导出为 9:16。': '編集済みの横型動画を選び、9:16でプレビューして書き出します。',
  '选择横屏视频': '横型動画を選択',
  '视频': '動画',
  '正在读取视频': '動画を読み込み中',
  '正在跟踪篮球': 'ボールを追跡中',
  '正在生成 9:16 预览': '9:16プレビューを作成中',
  '正在保存竖屏视频': '縦型動画を保存中',
  '正在取消': 'キャンセル中',
  '已取消转换，可重新选择视频。': '変換をキャンセルしました。動画を選び直せます。',
  '已取消导出，可再次导出预览。': '書き出しをキャンセルしました。プレビューから再度書き出せます。',
  '请选择横屏视频。竖屏与方形视频无法转换。': '横型動画を選択してください。縦型・正方形動画は変換できません。',
  '无法读取视频，请确认文件存在且能正常播放。': '動画を読み込めませんでした。ファイルが存在し再生可能か確認してください。',
  '生成竖屏视频失败，请重新选择视频后重试。': '縦型動画の作成に失敗しました。動画を選び直して再試行してください。',
  '保存竖屏视频失败，请更换目录后重试。': '縦型動画の保存に失敗しました。保存先を変更して再試行してください。',
  '无法播放预览。': 'プレビューを再生できませんでした。',
  '这段没跟稳篮球，请先预览看看画面切得准不准。': 'このクリップはボール追跡が不安定です。切り抜き位置をプレビューで確認してください。',
  '9:16 预览': '9:16 プレビュー',
  '播放': '再生',
  '暂停': '一時停止',
  '导出竖屏视频': '縦型動画を書き出し',
  '竖屏视频已保存': '縦型動画を保存しました',
  '正在取消导出…': '書き出しをキャンセル中…',
  '再次保存所选文件': '選択ファイルをもう一度保存',
  '已保存到相册': '写真に保存しました',
  '已保存到相册，按今天时间排最前': '写真に保存しました（今日の日付で先頭に表示）',
  '失效文件清单': '見つからないファイル一覧',
  '全选': 'すべて選択',
  '全不选': '選択解除',
  '识别投篮人': 'シューターを認識',
  '不选名单': 'リストを使わない',
  '本场名单': '今回のメンバー',
  '查看分组': 'グループを見る',
  '待辨认': '未判別',
  '换人': '変更',
  '撤销纠错': '修正を取り消す',
  '投篮人': 'シューター',
  '搜索姓名': '名前を検索',
  '搜索名单或姓名': 'リストまたは名前を検索',
  '新建投篮人': '新しいシューター',
  '投篮人姓名': 'シューター名',
  '改名字': '名前を変更',
  '整组换人或合并': 'グループごと変更・統合',
  '留作参考图': '参照画像として保存',
  '确认是本人再保存，方便下次自动认出他。': '本人であることを確認してから保存すると、次回以降自動で認識しやすくなります。',
  '重新识别投篮人': 'シューターを再認識',
  '重新识别投篮人？': 'シューターを再認識しますか？',
  '会重新自动分组，你手动分好的人和片段都会保留。': '自動グループ分けをやり直します。手動で割り当てた人やクリップは保持されます。',
  '重试': '再試行',
  '完成': '完了',
  '按投篮人导出': 'シューター別に書き出し',
  '按筛选导出': 'フィルターで書き出し',
  '每人导出一个视频，跳过未进和待辨认片段': '1人1本で書き出します（ミスと未判別クリップはスキップ）',
  '全部投篮人': 'すべてのシューター',
  '没有匹配项': '一致する項目がありません',
  '识别失败': '認識に失敗しました',
  '识别已取消': '認識をキャンセルしました',
  '正在读取项目数据': 'プロジェクトデータを読み込み中',
  '不限标签': 'すべてのタグ',
  '未选': '未選択',
  '以投篮人姓名命名（重名自动加 _2 区分）。': 'シューター名でファイル名を付けます（同名は _2 を自動付与）。',
  '显示全部': 'すべて表示',
  '重新读取': '再読み込み',
  '核对出手图': 'シュート画像を確認',
  '这是名单里的人': 'リストのメンバーです',
  '其他分析或导出任务正在运行': '他の解析または書き出しを実行中です',
  '识别完成后可开始导出': '認識完了後に書き出しを開始できます',
  '看原视频': '元動画を見る',
  '部分视频无法读取': '一部の動画を読み込めません',
  '片段有变动': 'クリップに変更があります',
  '沿用原人': '元のまま',
  '保持待辨认': '未判別のまま',
  '请选择同一视频中对应的新片段': '同じ動画内で対応する新しいクリップを選択してください',
  '这段视频里没有可对应上的待辨认片段。': 'この動画には対応できる未判別クリップがありません。',
  '怎么用': '使い方',
  '按投篮人分组时可能认错人。看不准的片段会放到待辨认。': 'シューター分けでは誤認識が起きることがあります。判断しにくいクリップは「未判別」に入ります。',
  '人被挡住、穿同款球衣或拍摄角度变了，都可能分错。可看原视频，认出投篮人后再换人。': '選手が重なった、同じユニフォームを着ている、撮影角度が変わったなどの場合に誤分類されることがあります。元動画で確認してから変更してください。',
  '展开分组说明': '分類の説明を展開',
  '收起分组说明': '分類の説明を折りたたむ',
  '知道了': '了解',
  '投篮人选项': 'シューターオプション',
  '查看大图': '拡大画像を見る',
  '未生成出手图': 'シュート画像未生成',
  '找不到出手图': 'シュート画像が見つかりません',
  '出手图打不开': 'シュート画像を開けません',
  '放大': '拡大',
  '缩小': '縮小',
  '适合窗口': 'ウィンドウに合わせる',
  '分组可能有误，可以打开核对。看不准的片段会放到待辨认。': '誤分類がある場合があります。開いて確認してください。判断しにくいものは未判別に分類されます。',
  '可以继续审核片段。': 'クリップの確認を続けられます。',
  '暂时读不到投篮人分组': 'シューター分けを読み込めませんでした',
  '正在等待投篮人分组': 'シューター分けを待機中',
  '任务结束后自动更新。': '処理終了後に自動更新されます。',
  '查看完整原因': '詳細な原因を見る',
  '整理投篮人分组': 'シューター分けを整理',
  '确认这一批': 'このまとまりを確認',
  '逐段辨认': '1件ずつ判別',
  '返回分组': 'グループに戻る',
  '要放弃这次选择并返回吗？': '選択を破棄して戻りますか？',
  '继续整理': '整理を続ける',
  '鼠标移到卡片上会放大并循环播放（进球前 3 秒到后 1 秒）。按空格播放或暂停，点右上角可看原视频；卡片左下角的放大镜可放大看投篮人特写。': 'カードにカーソルを合わせると拡大してループ再生されます（ゴール3秒前〜1秒後）。Spaceで再生/一時停止、右上から元動画を確認でき、左下の虫眼鏡でシューターを拡大表示できます。',
  '点击选中片段（Shift 连选、⌘/Ctrl 多选），拖到左侧人名、点底部的名单球友，或按分组前的字母键归组，分完自动跳下一段。': 'クリックで選択（Shiftで範囲選択、⌘/Ctrlで複数選択）し、左の名前へドラッグ、下部のメンバーをタップ、またはグループ前の英字キーで割り当てると次のクリップに進みます。',
  '方向键切段，Enter 确认推荐人选；顶部出现「很像某人」提示时可勾选核对、一键归入；Esc 取消勾选，⌘/Ctrl+A 全选，⌘/Ctrl+Z 撤销。': '矢印キーで移動、Enterで推奨メンバーに確定。上部に「似ている選手」のヒントが出たら確認して一括割り当てできます。Escで解除、⌘/Ctrl+Aで全選択、⌘/Ctrl+Zで取り消し。',
  '反选': '選択を反転',
  '正在生成预览': 'プレビューを作成中',
  '预览已暂停': 'プレビューを一時停止',
  '循环预览': 'ループプレビュー',
  '新建分组': '新規グループ',
  '松手新建分组': '離して新規グループを作成',
  '目标投篮人': '移動先のシューター',
  '选择片段': 'クリップを選択',
  '更改投篮人': 'シューターを変更',
  '确认更改': '変更を確定',
  '这组还没有片段': 'このグループにはまだクリップがありません',
  '在左侧选择目标投篮人': '左側で移動先のシューターを選択してください',
  '从本场移除': 'この試合から外す',
  '他的片段会回到「待辨认」，名单和其他比赛里仍会保留。': '該当クリップは「未判別」に戻りますが、リストや他の試合には残ります。',
  '已撤销更改': '変更を取り消しました',
  '导出当前分组': 'このグループを書き出し',
  '原视频无法播放': '元動画を再生できません',
  '暂停片段': 'クリップを一時停止',
  '播放片段': 'クリップを再生',
  '确认投篮人': 'シューターを確定',
  '图不是他': '本人ではない',
  '恢复使用这张图': 'この画像を再び使う',
  '预览并挑选片段': 'プレビューしてクリップを選択',
  '↑/↓ 上一段/下一段 · 空格 播放/暂停 · C 选中并继续 · X 不导出并继续': '↑/↓ 前/次のクリップ · Space 再生/一時停止 · C 採用して次へ · X 除外して次へ',
  '撤销移除': '削除を取り消す',
  '从本次导出移除': '今回の書き出しから外す',
  '9:16 竖屏预览': '9:16 縦型プレビュー',
  '正在生成竖屏预览…': '縦型プレビューを作成中…',
  '无法播放这段的导出预览。': 'このクリップの書き出しプレビューを再生できませんでした。',
  '请勾选片段后预览': 'クリップにチェックを入れてプレビューしてください',
  '提前准备全部': 'すべて事前に準備',
  '正在核对预览…': 'プレビューを確認中…',
  '准备剩余片段': '残りのクリップを準備',
  '取消准备': '準備をキャンセル',
  '非投篮': '非シュート',
  '标为非投篮（不算投篮、不删原视频，随时可找回）': '非シュートとしてマーク（シュート数に含めず、元動画も削除しません。いつでも復元できます）',
  '恢复': '復元',
  '放回原列表并保留分数': '元の一覧に戻してスコアも保持',
  '恢复后会放回原列表并保留分数': '復元すると元の一覧に戻り、スコアも保持されます',
  '返回审核': '確認に戻る',
  '分值': '得点',
  '1分 (罚球)': '1点 (FT)',
  '3分': '3点',
  '1分': '1点',
  '标签': 'タグ',
  '常用标签': 'よく使うタグ',
  '+ 标签': '+ タグ',
  '这些片段球没靠近篮筐，不算投篮；展开可改回。': 'ボールがリングに近づかなかったクリップです（シュート外）。展開して戻せます。',
  '空格 播放 · ↑↓ 切段': 'Space 再生 · ↑↓ 移動',
  '按当前所在页面分组查看常用操作': '現在の画面ごとに主な操作を表示',
  '审核工作台': '確認画面',
  '投篮人整理': 'シューター整理',
  '9:16 竖屏挑选': '9:16 縦型選択',
  '判定与状态': '判定とステータス',
  '分值与标记': '得点とタグ',
  '播放与导航': '再生と移動',
  '调整范围窗口': '範囲の調整',
  '筛选提示': '絞り込みのヒント',
  '未标分的球默认算 2 分。标为「非投篮」的片段放在右侧顶栏「非投篮」里，随时可找回。': '得点が未設定のシュートは標準で2点扱いになります。「非シュート」は右上バーの「非シュート」からいつでも復元できます。',
  'Windows 端 ⌘ 对应 Ctrl，⌥ 对应 Alt': 'Windows では ⌘ は Ctrl、⌥ は Alt に対応します',
  '关闭 (Esc)': '閉じる (Esc)',
  '判为进球': 'ゴールと判定',
  '判定为未进（计入命中率）': 'ミスと判定（成功率に計上）',
  '标为非投篮（不算投篮，不删原视频）': '非シュートとしてマーク（元動画は保持）',
  '跳过当前片段': 'このクリップをスキップ',
  '撤销上一步操作': '直前の操作を取り消す',
  '标 1 分（罚球），再按回默认 2 分': '1点（フリースロー）に設定。再押しで2点に戻る',
  '标 3 分，再按回默认 2 分': '3点に設定。再押しで2点に戻る',
  '清除分值（回默认 2 分）': '得点をクリア（標準の2点に戻す）',
  '打标签（0 清除）': 'タグ付け（0 でクリア）',
  '快速归属投篮人（支持未进片段）': 'シューターをすばやく割り当て（ミスも対応）',
  '播放 / 暂停当前片段': '再生 / 一時停止',
  '切换上一段 / 下一段': '前 / 次のクリップへ移動',
  '后退 / 前进 2 秒（加 Shift 微调 0.1 秒）': '2秒戻る / 進む（Shift併用で0.1秒微調整）',
  '显示 / 隐藏球路标注': '軌道表示のオン / オフ',
  '开关片段循环播放': 'ループ再生の切り替え',
  '静音 / 音量 -10% / +10%': 'ミュート / 音量 -10% / +10%',
  '切换片段': 'クリップを移動',
  '按推荐归组': 'おすすめグループに確定',
  '按分组前的字母键，快速归入第 1–18 个投篮人（A S D F G · Q W E R T · H J K L · Y U I O）': 'グループ前の英字キーで1〜18番目のシューターに素早く割り当て（A S D F G · Q W E R T · H J K L · Y U I O）',
  '全选当前分组卡片': '現在のグループカードをすべて選択',
  '清除选择': '選択を解除',
  '播放 / 暂停竖屏预览': '縦型プレビューを再生 / 一時停止',
  '导出这个片段': 'このクリップを書き出す',
  '不导出这个片段': 'このクリップを書き出さない',
  '比赛数据': '試合スタッツ',
  '按投篮人': 'シューター別',
  '按标签': 'タグ別',
  '导出表格 (CSV)': '表を書き出し (CSV)',
  'CSV 表格': 'CSV 表',
  '比赛数据已导出': '試合スタッツを書き出しました',
  '总得分': '総得点',
  '分': '点',
  '未标分的球默认算 2 分': '得点未設定のシュートは標準で2点扱い',
  '总命中率': '全体成功率',
  '投篮分布': 'シュート内訳',
  '罚球 (1分)': 'フリースロー (1点)',
  '两分 (默认)': '2点シュート (標準)',
  '三分 (3分)': '3点シュート (3点)',
  '按投篮人统计': 'シューター別スタッツ',
  '按标签统计': 'タグ別スタッツ',
  '多标签片段分别计入各标签，各行不相加汇总': '複数タグのクリップは各タグにそれぞれ集計されます（合計行とは一致しません）',
  '得分': '得点',
  '命中/出手': '成功/試投',
  '命中率': '成功率',
  '两分': '2点',
  '三分': '3点',
  '罚球': 'FT',
  '未归属': '未分類',
  '每 10 分钟进球分布': '10分ごとのゴール分布',
  '「未进」算投丢、计命中率；不是投篮的片段可点底部「非投篮」标记，不删原视频，随时可在顶栏「非投篮」找回。': '「ミス」は成功率に計上されます。シュートでない場合は下部の「非シュート」をタップしてください（元動画は削除されず、右上バーから復元可能）。',
  '默认 2 分': '標準 2点',
  '添加或编辑备注': 'メモを追加・編集',
  '标为非投篮': '非シュートにする',
  '不算入命中率，不删原视频，随时能找回': '成功率に含めず、元動画も削除しません。いつでも戻せます',
  '去恢复': '復元する',
  '不删原视频，点恢复放回原列表并保留分数': '元動画は削除されません。復元すると元の一覧に戻りスコアも保持されます',
  '当前没有可审核片段': '確認できるクリップがありません',
  '已全部恢复': 'すべて復元しました',
  '改判进球': 'ゴールに変更',
  '改判未进': 'ミスに変更',
  '恢复原状态': '元の状態に戻す',
  '还没有非投篮片段': '非シュートクリップはありません',
  '不是投篮的片段可点底部「非投篮」归入这里，不删原视频，随时可恢复。': 'シュートでないクリップは下部の「非シュート」からここへ移動できます（元動画は保持、いつでも復元可能）。',
  '已判未进': 'ミスにしました',
  '手动判没进': '手動ミス',
  '系统判没进': '自動ミス',
  '球没到筐': 'リング未到達',
  '分享 CSV': 'CSVを共有',
  '查看 / 分享 CSV': '表示 / CSV共有',
  '0 分 · 命中率 —': '0 点 · 成功率 —',
  '按得分排序': '得点順',
  '已自动跳过非投篮片段': '非シュートクリップは自動でスキップされます',
  '当前筛选下暂无片段，可切换上方页签查看': '現在の絞り込みにはクリップがありません。上のタブを切り替えてください',
  '查看完整统计': '詳細な統計を見る',
  '暂无比赛数据': '試合スタッツがありません',
  '分析出片段后，这里会自动统计得分和命中率。': 'クリップが検出されると、ここに得点と成功率が自動で集計されます。',
  '自动分组默认只认进球，未进暂未归人，所以先不显示个人命中率。': '自動分類はデフォルトでゴールのみ対象のため、ミスはまだ未分類です。個人の成功率は非表示にしています。',
  '为什么个人命中率显示 — ？\n自动投篮人分组默认只识别进球，投丢的球还在「未归属」里；只按进球算会满屏 100%，没有参考价值。\n\n想看某位球员的真实命中率，只需两步：\n1. 去审核页「未进」里，把他的投丢片段归到他名下（可用键盘 A–L 快速归人）；\n2. 顺手把不是投篮的片段按删除键标为「非投篮」，算出来的命中率就会更准。': 'なぜ個人の成功率が — と表示されるのですか？\n自動シューター分けはデフォルトでゴールのみ認識し、ミスは「未分類」に残ります。ゴールだけで計算すると100%になってしまうため非表示にしています。\n\n正確な個人成功率を見る手順：\n1. 確認画面の「ミス」で、本人のミスクリップを割り当てます（A–Lキーで素早く割り当て可能）。\n2. シュートでないクリップはDeleteキーで「非シュート」にすると、より正確な成功率が出ます。',
  '为什么显示 — ？': '— が表示される理由',
  '0 球': '0 本',
  '本场亮点': 'この試合のハイライト',
  '得分王': '得点王',
  '全场最长连进': '最長連続ゴール',
  '火力最旺时段': '最も好調な時間帯',
  '三分王': '3ポイント王',
  '罚球王': 'フリースロー王',
  '得分构成': '得点内訳',
  '全部片段': '全クリップ',
  '待导出片段': '書き出し対象',
  '未统计': '未集計',
  '隐私说明': 'プライバシー説明',
  '收起': '折りたたむ',
  '播放辅助': '再生アシスト',
  '自动重播': '自動リプレイ',
  '每个片段分别保存': '各クリップを個別に保存',
  '按时间拼成一条集锦': '時系列順に1本のハイライトに結合',
  '每个标签分别生成视频': 'タグごとに動画を生成',
  '最高分标签': '最高得点タグ',
  '主要得分方式': '主な得点源',
  '不裁切，比竖屏快': 'クロップなし、縦型より高速',
  '逐帧重编，较慢耗电': 'フレーム再エンコードのため低速・電力消費大',
  '整场长片、投篮人自动分组与竖屏跟球，推荐用 BHE 电脑版（大屏快捷键审球、导出更快）': 'フルゲーム動画、シューター自動分類、縦型ボール追跡はBHEデスクトップ版がおすすめです（大画面ショートカット・高速書き出し）',
  '了解电脑版': 'デスクトップ版を見る',
  '电脑版更高效': 'デスクトップ版でより快適に',
  '整场长片或竖屏跟球，用 BHE 电脑版审球导出更快': 'フルゲーム動画や縦型ボール追跡は、BHEデスクトップ版の方が高速です',
  'BHE 电脑版': 'BHE デスクトップ版',
  '手机适合随手剪单场；整场长片和精细整理，用 Mac / Windows 电脑版更省时间。': 'スマホは1試合の手軽な編集に、長尺試合や細かい整理にはMac / Windowsデスクトップ版が便利です。',
  '大屏快捷键连审': '大画面ショートカット確認',
  '左右切段、一键判球，几百段几分钟审完。': '左右移動・ワンキー判定で数百クリップも数分で確認できます。',
  '投篮人自动分组': 'シューター自動分類',
  '自动区分同场球员，按人整理进球与数据。': '選手を自動で見分け、個人ごとにゴールとスタッツを整理します。',
  '竖屏全程跟球与更快导出': '縦型ボール追跡＆高速書き出し',
  '电脑算力顺滑裁切 9:16，批量导出不发烫。': 'PCパワーで滑らかに9:16クロップし、一括書き出しも快適です。',
  '可在 Mac App Store 或电脑端搜索 BHE': 'Mac App StoreまたはPCで「BHE」を検索してください',
  '电脑版官网': '公式サイト',
  '复制官网地址': '公式サイトURLをコピー',
  '已复制官网地址': 'URLをコピーしました',
  '保存到常用名单': '定番リストに保存',
  '确认并选择 1–2 张清晰出手参考照': '本人確認のうえ、鮮明なシュート写真を1〜2枚選択',
  '仅姓名，暂无照片': '名前のみ（写真なし）',
  '该名单已有同名球友，请修改姓名或明确选择已有球友。': '同名のメンバーが既にいます。名前を変更するか既存メンバーを選択してください。',
  '删除这张参考照': 'この参照写真を削除',
  '当前常用球友名单还没有参考照。': 'この定番リストにはまだ参照写真がありません。',
  '新建常用球友': '新規定番メンバーを作成',
  '选择本场名单用于跨场认人；改名时勾选「保存到常用名单」保存参考照，新场或点「重新分组」时才会按参考照自动匹配。切名单不会覆盖已手动分配的片段。': '今回のリストを選ぶと試合をまたいで選手を認識できます。名前変更時に「定番リストに保存」にチェックすると参照写真を保存し、次回以降自動で照合します。リスト変更で手動割り当て済みクリップは上書きされません。',
  '已有参考照': '参照写真あり',
  '暂无参考照': '参照写真なし',
  '点「换人」，或直接按键盘字母键（键位见「换人」列表），就能给片段标投篮人，不必先识别，也不必先选名单。跑过自动识别后，系统会按这场的衣着提示还有哪些片段很像，可勾选核对后一键归入；想把球友存进常用名单并保存参考照，请到「查看分组」里改名并勾选「保存到常用名单」。': '「変更」をクリックするかキーボードの英字キー（一覧に表示）を押すだけで、事前の自動認識やリスト選択なしでもシューターを付けられます。自動認識後は服装から似ているクリップを提案します。定番リストに写真付きで保存するには「グループを見る」で名前変更時に保存にチェックしてください。',
  '可在进球、疑似、未进、非投篮和全部之间切换；全部含所有状态。三种判定可直接互切，默认只导出进球。': 'ゴール・要確認・ミス・非シュート・すべてを切り替えられます。判定同士はいつでも変更でき、書き出しの初期設定はゴールのみです。',
  'C 判进球，X 判未进，V 判非投篮；Shift+P 看进筐前后，Shift+F 看完整出手。标签用 1–9，投篮人用左手单键 A–G / Q–T / H–L / Y–O，B 清除当前投篮人归属。': 'C＝ゴール、X＝ミス、V＝非シュート。Shift+Pでゴール前後、Shift+Fでシュート全体。タグは1–9、シューターは左手キー A–G / Q–T / H–L / Y–O、Bで割り当て解除。',
  '可合并成一个视频，或每个片段单独导出；打过标签时也可按标签各出一个。分好投篮人后，还能选择每人各出一个视频。': '1本に結合、またはクリップごとの個別書き出しが可能。タグ付け済みならタグ別、シューター分け済みなら個人別でも書き出せます。',
  '默认横屏保留完整视野；切换到「竖屏 9:16」会自动跟球居中，适合手机短视频，也可先预览再微调画面。': '標準の横型は全体視野を保持。「縦型 9:16」は自動でボールを追跡して中央に収め、ショート動画に最適です。プレビューで微調整もできます。',
  '拍摄指南': '撮影ガイド',
  '怎么拍更准？': 'より正確に撮るコツ',
  '+ 新建名单': '+ 新規リスト',
  '名单名称': 'リスト名',
  '把本场已命名球友存为名单': 'この試合の名前付きメンバーをリストに保存',
  '名单名称不能为空或已存在，请修改后重试。': 'リスト名が空か既に存在します。変更して再試行してください。',
  '选定或新建常用名单后，可跨场复用名字和快捷键。': '定番リストを選択または作成すると、試合をまたいで名前とショートカットを再利用できます。',
  '打开本场名单': '今回のリストを開く',
  '自动识别': '自動認識',
  '自动识别（仅进球）': '自動認識（ゴールのみ）',
  '手动标人': '手動で指定',
  '默认识别进球和疑似前面（自动跳过可能没进）；也可以不识别，直接点「换人」手动标人。': 'デフォルトでゴールと要確認を認識（ミス可能性はスキップ）。自動認識を使わず「変更」で手動指定もできます。',
  '选定或新建名单后即可手动标人，无需等待自动识别。': 'リストを選択・作成すると、自動認識を待たずに手動で指定できます。',
  '包含疑似片段（跳过可能没进）': '要確認クリップを含める（ミス可能性はスキップ）',
  '有新增片段后，点右侧 ⋯ →「重新识别投篮人」补识别': 'クリップ追加後は右の ⋯ →「シューターを再認識」で追加認識できます',
  '折叠零散': '少数グループを折る',
  '默认识别进球和疑似前面（跳过可能没进），也可以不识别，直接点「换人」或按字母键手动标人。': 'デフォルトでゴールと要確認を認識（ミス可能性はスキップ）。「変更」や英字キーで直接手動割り当てもできます。',
  '本组没有可用出手参考照。请先选有清晰出手画面的片段，或取消勾选仅改名。': 'このグループには利用可能な参照写真がありません。鮮明なシュート画面を選ぶか、チェックを外して名前のみ変更してください。',
  '查看并一键归入': '確認して一括割り当て',
  '先不处理': 'あとで',
  '认错的项可取消勾选，其余一键归入；可撤销。': '違うものはチェックを外し、残りを一括割り当てできます（取り消し可能）。',
  '查看归入': '確認して割り当て',
  '放大看投篮人': 'シューターを拡大表示',
  '归给': '割り当て',
  '名单常客': '定番メンバー',
  '或直接选名单里的球友': 'またはリストのメンバーを選択',
  '切换本场名单': '今回のリストを切り替え',
  '本场球友名单': '今回のメンバーリスト',
  '选好名单后，常客固定快捷键直接生效；存过参考照的球友，新场会自动优先匹配': 'リストを選ぶと固定ショートカットが有効になり、参照写真のある選手は次回から優先的に自動照合されます',
  '搜名单名或球友名字...': 'リスト名やメンバー名を検索...',
  '常用名单': '定番リスト',
  '本场在用': '使用中',
  '没搜到匹配的名单或球友': '一致するリストやメンバーが見つかりません',
  '本场不用名单': '今回はリストを使わない',
  '仅按本场临时名字分组': '今回の仮の名前だけでグループ分け',
  '+ 新建常用名单': '+ 新規定番リスト',
  '新建空白名单': '空のリストを作成',
  '管理': '管理',
  '重命名名单': 'リスト名を変更',
  '删除名单': 'リストを削除',
  '一键补进名单': 'まとめてリストに追加',
  '从名单移出': 'リストから外す',
  '名单里还没有球友，可在下方直接添加': 'メンバーがまだいません。下から追加できます',
  '+ 加人': '+ 追加',
  '本场不用常用名单': '今回は定番リストを使いません',
  '适合偶尔拍一场陌生球局': '単発の試合や初対面のゲーム向け',
  '只记录你在这场里起的名字，不会套用任何常客快捷键，也不会把这场的人写进常用名单。': '今回付けた名前のみ記録され、定番ショートカットや定番リストには反映されません。',
  '如果这场球友以后还会一起打，随时可以把他们存成新名单。': '今後も一緒にプレーする場合は、いつでも新しいリストとして保存できます。',
  '切换名单不会改动你已经手动标好的片段': 'リストを切り替えても手動割り当て済みクリップは変更されません',
  '本场不套用名单': '今回はリストを適用しない',
  '全部重新识别': 'すべて再認識',
  '会跳过旧缓存，用新版引擎重新提取所有片段并自动分组；你手动标好的人和片段都会保留。': '旧キャッシュをスキップして最新エンジンで全クリップを再抽出・自動分類します。手動割り当ては保持されます。',
  '当前项目还没有可识别的进球或疑似片段，请先完成检测或手动添加片段。': '認識できるゴールまたは要確認クリップがありません。先に検出を完了するかクリップを手動追加してください。',
  '无法读取原视频，请检查视频文件是否已移动或删除。': '元動画を読み込めません。ファイルが移動または削除されていないか確認してください。',
  '上次识别已中断，可点重试继续。': '前回の認識が中断されました。再試行で続けられます。',
  '待处理': '未処理',
  '拖动调序': 'ドラッグで並替',
  '已命名球友': '名前付きメンバー',
  '本场其他球友': 'その他の選手',
  '自动补键': 'キー自動割当',
  '未命名分组': '未命名グループ',
  '合并': '統合',
  '去整理': '整理する',
  '还没有常用名单。点下方「+ 新建常用名单」，把常一起打球的朋友存下来，下次直接用。': '定番リストがまだありません。下の「+ 新規定番リスト」からよく一緒にプレーする仲間を保存できます。',
  '跨场参考照将一并删除；本场已标的片段仍保留。': '保存済み参照写真も削除されます。今回割り当て済みのクリップは保持されます。',
  '移出': '外す',
  '删除这张参考照？': 'この参照写真を削除しますか？',
  '参考照跨场共用，删除后之后的比赛不再用它自动认人；本场已标的片段仍保留。': '参照写真は試合間で共有されています。削除すると次回以降の自動認識に使われなくなりますが、今回割り当て済みのクリップは保持されます。',
  '删除': '削除',
  '识别已取消，之前的分组仍保留': '認識をキャンセルしました。以前のグループは保持されます',
  '选名单': 'リスト選択',
  '项目详情': 'プロジェクト詳細',
  '打开原视频位置': '元動画の場所を開く',
  '原视频已移位': '元動画が移動されています',
  '打开项目数据目录': 'プロジェクトデータフォルダを開く',
  '原视频信息': '元動画情報',
  '原视频已被移动或删除；仍可查看已有分析记录，重新定位后即可恢复播放与导出。': '元動画が移動または削除されました。既存の解析記録は閲覧できますが、再生と書き出しには再リンクが必要です。',
  '原路径未找到文件': '元のパスにファイルが見つかりません',
  '重新定位': '再リンク',
  '打开位置': '場所を開く',
  '复制路径': 'パスをコピー',
  '已复制路径': 'パスをコピーしました',
  '横屏': '横型',
  '竖屏': '縦型',
  '杜比视界': 'Dolby Vision',
  '分析与识别记录': '解析・認識履歴',
  '标准分析': '標準解析',
  '快速分析': '高速解析',
  '分析耗时': '解析時間',
  '完成时间': '完了日時',
  '加速设备': 'アクセラレーション',
  'GPU 加速': 'GPUアクセラレーション',
  'CPU 模式': 'CPUモード',
  '未记录': '未記録',
  '尚未运行投篮人分组': 'シューター分け未実行',
  '未选名单': 'リスト未選択',
  '项目数据与空间占用': 'プロジェクトデータと容量',
  '不删除原视频': '元動画は削除されません',
  '打开目录': 'フォルダを開く',
  '可清理缓存': '削除可能なキャッシュ',
  '安全保留': '安全に保持',
  '暂无可清理缓存': '削除可能なキャッシュはありません',
  '任务运行中，暂不可清理': '処理実行中のため削除できません',
  '清理预览缓存？': 'プレビューキャッシュを削除しますか？',
  '检测到原视频已移位：清理本地预览后，在重新定位原视频前将无法回看缓存片段。': '元動画の移動が検出されました。ローカルプレビューを削除すると、再リンクするまでキャッシュ済みクリップを再生できなくなります。',
  '确认清理': '削除を実行',
  '暂无导出记录': '書き出し履歴がありません',
  '合并导出': '結合書き出し',
  '分别导出': '個別書き出し',
  '按标签导出': 'タグ別に書き出し',
  '已重新定位原视频': '元動画を再リンクしました',
  '原视频缺失': '元動画なし',
  '正在读取项目详情…': 'プロジェクト詳細を読み込み中…',
  '静音': 'ミュート',
  '取消静音': 'ミュート解除',
  '静音 / 取消静音': 'ミュート / ミュート解除',
  '跟随系统': 'システムに従う',
  '主题': 'テーマ',
  '深色': 'ダーク',
  '浅色': 'ライト',
  '语言': '言語',
  '检查更新': 'アップデートを確認',
  '反馈与诊断': 'フィードバックと診断',
  '第三方许可': 'サードパーティライセンス',
  '这个视频本来就是竖屏，不需要跟球': 'この動画は既に縦型のため、ボール追跡は不要です',
  '规划取景': 'フレーミングを計画',
  '视频解码不完整': '動画のデコードが不完全です',
  '正在添加标签…': 'タグを追加中…',
  '正在保存标签…': 'タグを保存中…',
  '正在删除标签…': 'タグを削除中…',
  '保留': '採用',
  '排除': '除外',
  '跳过': 'スキップ',
  '查看': '表示',
  '正在准备输出位置…': '出力先を準備中…',
  '正在保存修改并关闭项目…': '変更を保存してプロジェクトを閉じています…',
  '正在取消任务并关闭项目…': '処理をキャンセルしてプロジェクトを閉じています…',
  '导入分四步': '読み込みは4ステップ',
  '常用快捷键': 'よく使うショートカット',
  '框出篮筐': 'リングを囲む',
  '先选输出方式': '出力方式を選ぶ',
  '投篮区': 'シュートエリア',
  '篮网': 'ネット',
  '导出会包含所有当前保留的候选；已排除片段不会进入输出。': '現在採用されているすべての候補が書き出されます。除外したクリップは含まれません。',
  '完成一次导出后，历史记录会出现在这里。': '書き出しを実行すると、ここに履歴が表示されます。',
  '导出记录': '書き出し履歴',
  '正在检查更新…': 'アップデートを確認中…',
  '所选视频的分辨率或时长与项目记录不一致，请选择同一段原视频。': '選択した動画の解像度または長さがプロジェクトの記録と一致しません。同じ元動画を選択してください。',
  '所选视频文件与项目记录不一致，请选择原始视频。': '選択した動画ファイルがプロジェクトの記録と一致しません。元動画を選択してください。',
  '当前编辑白色篮网区域：覆盖篮圈下方到网底，尽量不要包含篮板、球员或地面。': '白いネット領域を編集中：リング下からネットの底までを囲み、バックボードや選手、床はなるべく含めないでください。',
  '当前编辑橙色投篮分析区域：覆盖来球轨迹、篮圈和篮网下方的落球范围。': 'オレンジのシュート解析領域を編集中：ボールの軌道、リング、ネット下の落下範囲を囲んでください。',
  '没有找到': '見つかりませんでした',
  '此路径经过目录链接或无法验证。请从项目的原始位置打开后再删除。': 'このパスはシンボリックリンク経由または検証できません。元の場所から開いて削除してください。',
  '项目路径异常（可能经过快捷方式/链接），请从原始位置打开后再删除': 'プロジェクトのパスが異常です（リンク経由の可能性）。元の場所から開いて削除してください。',
  '怎么拍更容易认准？': '認識しやすく撮るコツ',
  '怎么看/调橙框与白框': 'オレンジ枠と白枠の見方・調整',
  '半场怎么架手机': 'ハーフコートでの設置',
  '全场 2 台手机怎么拍': 'フルコート（スマホ2台）での撮影',
  '用啥球、光线与清晰度': 'ボール・照明・画質',
  '从开拍到导出 4 步走': '撮影から書き出しまでの4ステップ',
  '一般用系统自动框好的默认框就行，位置大差不差不用自己重画；只有明显框歪或差太多时再拉一下。': '自動検出された既定の枠で通常は十分です。位置が大きくずれていたり、サイズが不自然な場合だけ調整してください。',
  '一般用系统自动框好的默认框就行，位置大差不差不用自己重画；只有明显框歪或差太多时再拉一下。橙色区域跟住球从飞来、进筐到落下，白色区域只看篮网摆动。': '自動検出された既定の枠で通常は十分です。大きくずれている場合だけ調整してください。オレンジ枠はボールが近づきリングを通って落ちるまでを追い、白枠はネットの揺れだけを見ます。',
  '第一步：橙色框，跟住球从飞来、进筐到落下。': 'ステップ1：オレンジ枠で、ボールの接近・通過・落下を囲みます。',
  '这样框刚好': 'ちょうど良いサイズ',
  '框要比整块篮板宽一圈；上面高过篮板，下面低过网底，别框进地板和旁边的人。': 'バックボード全体より一回り広く、上はボードより上、下はネットの底より下に余白を取ります。床や周囲の人は含めないでください。',
  '拉太大了': '広すぎます',
  '别把半场、地板和两旁的人都框进去，旁边的动作会被误当成投篮。': 'コート全体や床、両側の人まで含めないでください。周囲の動きをシュートと誤認しやすくなります。',
  '缩太小了': '狭すぎます',
  '别只框着篮圈；球飞进来或落出网时容易跑出框，可能漏掉进球。': 'リングだけを囲まないでください。進入時や落下時にボールが枠外へ出やすくなり、ゴールを見逃す恐れがあります。',
  '第二步：白色虚线框，只包住篮圈下面会晃的网。': 'ステップ2：白い破線枠で、リング下で揺れるネットだけを囲みます。',
  '上沿对着篮圈，下沿比网底多留一点点，就能看清球有没有把网顶动。': '上端をリングに合わせ、下端はネットの底より少し下にすると、ネットの揺れを判別しやすくなります。',
  '框太大了': '広すぎます',
  '别把整块篮板和篮下的人也框进去，影子和反光会被当成网在动。': 'バックボード全体やリング下の人は含めないでください。影や反射をネットの揺れと誤認します。',
  '框太小了': '狭すぎます',
  '别只框住网口，下面的网兜也要放进去，球擦网时才能看见。': 'ネットの口だけでなく底まで含めてください。スウィッシュや擦りが見えやすくなります。',
  '最省心：架在边线外或 45° 侧前方，斜着对准篮筐': 'おすすめ：サイドライン外または斜め45°からリングに向ける',
  '手机架稳，镜头大约斜 30°～45°，高度尽量过肩；弧顶正中或两侧 45° 侧前方也一样好用，架稳过肩对准篮筐，避开篮板正后方和遮挡即可。这样能看见篮圈和网，也更容易看清是谁在投。': 'スマホを安定して設置し、角度は約30°〜45°、高さは肩より上が目安です。トップ正面や左右45°からも同様に撮れます。バックボードの真後ろや遮蔽物を避ければ、リングとネットが見やすく、シューターの判別もしやすくなります。',
  '45° 侧前方：斜着拍，篮圈和出手都看得见': '斜め45°：リングとリリースの両方が映る',
  '三脚架放在边线外，相对底线往篮筐斜约 45°，不是正对篮板、更不是篮板正后面。这个角度篮圈和投篮人的出手都能看见，比站在底线正中更容易认出是谁在投。': '三脚をサイドライン外に置き、ベースラインからリングに対して約45°の角度にします。ボードの正面や真後ろは避けてください。リングとシュート動作の両方が見え、シューターを見分けやすくなります。',
  '这几种摆法容易拍不清': '認識精度が落ちやすい設置',
  '别站在篮板正后面，别对着太阳或刺眼的大灯，也别拿手机边走边拍；篮圈被挡、画面太暗或一直晃，都会影响识别。': 'バックボードの真後ろ、逆光や強い照明への正対、手持ちで歩きながらの撮影は避けてください。遮蔽・暗さ・手ブレは検出精度を下げます。',
  '三脚架别放太远': '三脚を離しすぎない',
  '用普通 1× 镜头，把半场三分线到篮筐拍进去就够了。': '通常の1×レンズで、スリーポイントラインからリングまでが収まれば十分です。',
  '避开隔壁场的篮筐': '隣のコートのリングを避ける',
  '镜头稍微往自己这边转，少拍进隔壁的篮筐和飞来的球。': '自分のコート側へ少し向け、隣のリングや別コートのボールが映らないようにします。',
  'Turn the camera slightly toward your court so the other hoop and stray balls stay out.': '自分のコート側へ少し向け、隣のリングや別コートのボールが映らないようにします。',
  '打全场：两台手机各看一头，都架稳': 'フルコート：スマホ2台を両側のリングに固定',
  '一台在左边线外斜着拍左篮筐，另一台在右边线外拍右篮筐。全程固定、不转镜头、不变焦；别让人拿着手机追着球跑，也别一台手机远拍全场。': '1台を左サイドライン外から左リングへ、もう1台を右サイドライン外から右リングへ向けます。パン・ズームせず固定し、ボールを追いかけたり1台で遠景からコート全体を狙ったりしないでください。',
  '不用同一秒开录': '同時に録画開始する必要はありません',
  '两边录完一起选进同一个项目；左右篮筐位置不同，记得分别看一下各自的默认框。': '録画後に両方の動画を同じプロジェクトへ読み込んでください。左右でリング位置が異なるため、それぞれの既定枠を確認してください。',
  '两边录完需在电脑端合入同一项目；左右篮筐位置不同，电脑端记得分别看一下各自的默认框。': '録画後にデスクトップ版で両方の動画を同じプロジェクトにまとめてください。左右それぞれの既定枠を個別に確認してください。',
  'Import both videos into one project; the hoops are in different places, so check each default box separately.': '両方の動画を同じプロジェクトへ読み込んでください。リングの位置が異なるため、それぞれの既定枠を確認してください。',
  '亮橙色篮球、光线够亮，软件更容易认': '明るいオレンジのボールと十分な光量で認識が安定',
  '黑球、暗色花纹球，或迎着太阳拍时，球容易和背景混在一起。尽量选颜色鲜亮的球，手机顺着光拍。': '黒いボールや暗い柄、逆光ではボールが背景に紛れやすくなります。明るい色のボールを使い、順光で撮影してください。',
  '视频怎么设置？': '動画のおすすめ設定',
  '横屏选 1080p、30fps 及以上；手机支持的话可以用 60fps，画面更清楚。': '横向きで1080p・30fps以上がおすすめです。対応端末なら60fpsにすると動きがより鮮明になります。',
  '不用特意开 4K': '4Kは不要です',
  '4K 文件更大、分析也更慢；一般 1080p 就够用。': '4Kは容量が大きく解析も遅くなります。通常は1080pで十分です。',
  '架稳手机再开录': '固定してから録画開始',
  '半场用 1 台，全场用 2 台。横屏、1080p 30fps 及以上，开录后别再碰手机。': 'ハーフコートは1台、フルコートは2台。横向き・1080p・30fps以上で、録画中はスマホに触れないでください。',
  '中途自动分段没关系': 'ファイルが自動分割されても問題ありません',
  '只要三脚架没挪，分出来的后续视频也能接着用，不用每段重画框。': '三脚を動かしていなければ、後続ファイルにも同じ枠をそのまま使えます。',
  '选好视频，看看自动框': '動画を選び、自動枠を確認',
  '一般沿用系统的默认框就行；只在明显歪了或大小差很多时才拉一下，然后开始分析。': '通常は既定の枠のままで構いません。大きくずれている場合だけ調整し、解析を開始します。',
  '传到电脑或本机标记': 'スマホで記録するかデスクトップで解析',
  '手机端可直接标记进球并导出集锦；需要自动框选与本地分析时，可将视频传到电脑端处理。': 'スマホでもゴール記録とハイライト書き出しができます。自動リング検出とローカル解析にはデスクトップ版が便利です。',
  '挑好片段，导出集锦': 'クリップを確認して書き出し',
  '分析结束后检查进球片段，再按需要导出整场或自己的集锦。': '解析後にゴールクリップを確認し、試合全体や好みのハイライトを書き出します。',
  '橙色区域跟住球从飞来、进筐到落下，白色区域只看篮网摆动。': 'オレンジ枠はボールの接近・通過・落下を追い、白枠はネットの揺れだけを見ます。',
  '已有重型任务正在运行': '別の解析または書き出しを実行中です。',
  '请先恢复或取消未完成的任务': '未完了の処理を再開またはキャンセルしてください。',
  '没有可识别的候选片段': '識別できる候補クリップがありません。',
  '无法启动识别任务': 'シューター識別を開始できませんでした。',
  '所有原视频均不可读取或已变化': 'すべての元動画が読み込めないか変更されています。',
  '所有原视频均已变化': 'すべての元動画が変更されています。',
  '上次识别已中断，可以重新识别': '前回の識別が中断されました。再実行できます。',
  '无法解码候选片段，请重新关联可读取的原视频。': '候補クリップをデコードできませんでした。読み込める元動画を再リンクしてください。',
  '投手模型未安装或无法读取。请重新安装含投手模型的桌面运行时；源码安装可运行 scripts/prepare_shooter_models.py --output models/shooter。': 'シューターモデルが見つからないか読み込めません。モデル入りのデスクトップランタイムを再インストールするか、ソース環境では scripts/prepare_shooter_models.py --output models/shooter を実行してください。',
  '该片段没有可留存的出手图': 'このクリップには保存できるシュート画像がありません。',
  '出手图已失效': 'シュート画像が無効になりました。',
  '出手图为空': 'シュート画像が空です。',
  '名单中已有同名球友': 'この名簿には同じ名前の選手がすでにいます。',
  '候选已发生变化，请刷新': '候補が変更されました。再読み込みしてください。',
  '球友名称已被修改': '選手名が変更されています。',
  '投篮人不存在': 'このシューターは存在しません。',
  '请先关联到本场名单中的球友': '先にこの試合の名簿にいる選手と関連付けてください。',
  '没有可撤销的纠错': '取り消せる修正がありません。',
  '必进': 'ゴール',
  '已确认 → 进球': '確認済み → ゴール',
  '疑似': '要確認',
  '本页已审完': 'このページのクリップはすべて確認済みです',
  '更多筛选': '詳細フィルタ',
  '依据详情': '判定の詳細',
  '可能没进 · 没看到球穿过篮筐': 'ミスの可能性 · リング通過が見えませんでした',
  '人工确认：进': '手動確認：ゴール',
  '人工确认：未进': '手動確認：ミス',
  '人工确认：排除': '手動確認：除外',
  '篮筐复核：进': 'リング確認：ゴール',
  '，球从网底落下': '、ネットの底から落下',
  '篮筐复核：进 · 篮网明显': 'リング確認：ゴール · ネット揺れ明確',
  '篮筐复核：进 · 待确认分档': 'リング確認：ゴール · 分類未確認',
  '篮筐复核：没进': 'リング確認：ミス',
  '篮筐复核：未通过': 'リング確認：不合格',
  '疑似：网动偏弱': '要確認：ネットの揺れが弱い',
  '疑似：校准样本不足': '要確認：較正サンプル不足',
  '疑似：缺少篮网证据': '要確認：ネットの根拠が不足',
  '疑似：快速分析待确认': '要確認：高速解析のため確認推奨',
  '疑似：缺少精筛证据': '要確認：詳細解析の根拠が不足',
  '疑似：证据冲突': '要確認：根拠が矛盾',
  '疑似：存在反证': '要確認：反証あり',
  '疑似：未确认穿筐': '要確認：リング通過が未確認',
  '疑似：规则版本待确认': '要確認：ルール版の確認が必要',
  '疑似：证据不足，待确认': '要確認：根拠不足のため確認が必要',
  '篮网明显摆动': 'ネットの揺れが明確',
  '已确认穿筐': 'リング通過を確認',
  '篮筐复核未通过': 'リング確認で不合格',
  '篮筐复核待确认': 'リング確認で要確認',
  '没有看到球穿过篮筐': 'ボールのリング通過が見えませんでした',
  '球未从篮筐上方进入': 'ボールがリングの上から入りませんでした',
  '球偏离篮筐口': 'ボールがリング口から外れました',
  '球从篮网侧面出来': 'ボールがネットの側面から出ました',
  '球在篮筐附近弹起': 'ボールがリング付近で跳ね上がりました',
  '没看清球从网底落下': 'ネットの底からの落下を確認できませんでした',
  '球从篮筐前方经过': 'ボールがリングの前を通過しました',
  '球落下时篮网没有动': 'ボール落下時にネットが動きませんでした',
  '篮筐太小，请人工确认': 'リングが小さいため手動で確認してください',
  '可能没进 N · 没看到球穿过篮筐': 'ミスの可能性 N · リング通過が見えませんでした',
  '显示当前档位里的全部片段。': '現在の分類にあるすべてのクリップを表示します。',
  '只看已经加了标签的片段。': 'タグが付いているクリップのみ表示します。',
  '只看还没加标签的片段，方便补标签。': 'タグ未設定のクリップのみ表示します。',
  '显示所有篮筐复核结果。': 'すべてのリング確認結果を表示します。',
  '放大篮筐逐帧看过，球从网里穿过落下。': 'リング周辺をフレーム単位で確認し、ネットを通過して落下しました。',
  '篮筐附近没看清（被挡住、球太小），没法判断。': 'リング付近が不鮮明（遮蔽・球が小さい）で判定できませんでした。',
  '看到球没进，或者球根本没从篮筐上方落下。': '外れたか、リングの上から落ちていないことを確認しました。',
  '本次分析找到的所有片段，不分档。': '今回の解析で見つかったすべてのクリップを表示します。',
  '系统有把握的进球：篮筐复核看到球进了，篮网也有明显摆动；你点过 ✓ 的也在这里。导出默认就用这一档。': '確実性の高いゴールです。リング通過とネット揺れが確認されたものと、✓で採用したクリップを含みます。書き出しの既定対象です。',
  '系统拿不准的，需要你看一眼：可能被人挡住、离得远看不清，或者证据互相矛盾。点 ✓ 进「进球」，点 ✕ 进「排除」。': '判定が難しいクリップです。✓で「ゴール」、✕で「除外」に移動します。',
  '系统亲眼看到没进的（弹出来、偏到筐外、从侧边飞出），加上你点过 ✕ 的。默认不导出，可以随时恢复。': '外れたと判断されたものと、✕で除外したクリップです。既定では書き出されませんが、いつでも復元できます。',
  '按标签、篮筐复核结果再细分。': 'タグやリング確認結果でさらに絞り込みます。',
  '整个片段里没看到球穿过篮筐，大多数没进；为了不漏掉真进球没有直接排除，收在最底下，想看再点开。': 'クリップ内でリング通過が見えなかったものです。大半はミスですが見逃し防止のため下に折りたたんでいます。',
  '整个片段里没看到球穿过篮筐，大多数没进；为了不漏掉真进球先收在最底下，想看再点开。': 'クリップ内でリング通過が見えなかったものです。大半はミスですが見逃し防止のため下に折りたたんでいます。',
  '不限': '指定なし',
  '档位': '分類',
  '＋标签': '+ タグ',
  '保留 · 进': '採用 · ゴール',
  '排除 · 没进': '除外 · ミス',
  '跳过 Z': 'スキップ Z',
  '指定投篮人，按住 {modifier} 使用第二组键位': 'シューターを割り当てます（{modifier}を押すと2組目のキー）',
  '跳过 (Z)': 'スキップ (Z)',
  '回到导出 →': '書き出しへ戻る →',
  '选择标签 · 可多选': 'タグを選択 · 複数可',
  '跳过（留在疑似）': 'スキップ（要確認のまま）',
  '切换第 N 个标签；Shift+数字只留一个': 'N番目のタグを切替（Shift+数字で単一選択）',
  '勾选档位和标签决定导哪些；想细调，就去审核页看着视频改。': '分類とタグを選んで書き出し対象を決めます。細かな調整は確認画面で行えます。',
  '先勾档位，再按标签缩小（可不选）': '分類を選び、必要ならタグで絞り込みます',
  '下一步选择保存位置。': '次に保存先を選びます。',
  '判没进': 'ミス扱い',
  '已确认 → 必进': '確認済み → ゴール',
  '判没进 → 排除': 'ミス扱い → 除外',
  '请在弹出的窗口中选择保存位置': '開いたウィンドウで保存先を選択してください',
  '找回保存窗口': '保存ウィンドウを前面に表示',
  '第三方开源许可': 'サードパーティライセンス',
  '已调整': '調整済み',
  '重叠': '重複',
  '诊断信息暂时不可用。': '診断情報は一時的に利用できません。',
  '遇到问题时，把下面的信息发给我们。已隐藏你的用户名和文件路径。': '問題が起きた場合は以下の情報を共有してください。ユーザー名とファイルパスは自動で伏せられます。',
  '已复制': 'コピーしました',
  '在 GitHub 反馈': 'GitHub で報告',
  'BHE 诊断信息': 'BHE 診断情報',
  'App 版本': 'アプリバージョン',
  '安卓版本': 'Android バージョン',
  'SDK': 'SDK',
  '厂商': 'メーカー',
  '手机型号': '機種',
  'CPU 架构': 'CPU アーキテクチャ',
  '总内存': '総メモリ',
  '可用内存': '空きメモリ',
  '可用存储': '空き容量',
  '屏幕尺寸': '画面サイズ',
  '未知': '不明',
  '当前错误': '現在のエラー',
  '最近的运行日志': '最近のログ',
  '没有找到运行日志': 'ログが見つかりません',
  '运行日志暂不可用': 'ログは一時的に利用できません',
  '复制失败，请重试。': 'コピーに失敗しました。再試行してください。',
  '无法打开反馈入口，请先复制诊断信息。': '報告先を開けませんでした。先に診断情報をコピーしてください。',
  '手机存储空间不足，请清理后重试。': '端末の空き容量が不足しています。整理して再試行してください。',
  '没有读取这个文件的权限，请重新选择。': 'このファイルの読み取り権限がありません。選び直してください。',
  '更新安装包找不到了，请重新下载。': '更新パッケージが見つかりません。再ダウンロードしてください。',
  '文件找不到了，请重新选择。': 'ファイルが見つかりません。選び直してください。',
  '设置无效，请检查视频范围后重试。': '設定が無効です。動画の範囲を確認して再試行してください。',
  '这个视频的格式手机无法处理。': 'この端末ではこの動画形式を処理できません。',
  '出错了：视频分析未完成，请重试。': 'エラー：動画の解析が完了しませんでした。再試行してください。',
  '出错了：视频导出未完成，请重试。': 'エラー：動画の書き出しが完了しませんでした。再試行してください。',
  '无法打开分享面板，请重试。': '共有シートを開けませんでした。再試行してください。',
  '无法保存到相册，请重试。': '写真ライブラリに保存できませんでした。再試行してください。',
  '没有相册保存权限，请在系统设置中允许 BHE 添加照片。': '写真ライブラリへの保存権限がありません。設定で BHE のアクセスを許可してください。',
  '出错了：更新操作未完成，请重试。': 'エラー：更新を完了できませんでした。再試行してください。',
  '出错了：操作未完成，请重试。': 'エラー：操作を完了できませんでした。再試行してください。',
  '原视频文件名': '元動画のファイル名',
  '拍摄时间': '撮影日時',
  '分辨率 / 帧率': '解像度 / フレームレート',
  '文件大小': 'ファイルサイズ',
  '所在位置': '保存場所',
  '分析时间': '解析日時',
  '候选数': '候補数',
  '杜比视界视频转码失败，无法导出画面。': 'Dolby Vision の変換に失敗したため、動画を書き出せませんでした。',
  '时长': '長さ',
  '视频导入失败，请重新选择': '動画を読み込めませんでした。選び直してください。',
  '项目列表': 'プロジェクト一覧',
  '最近修改': '最終更新',
  '当前': '現在',
  '已分析': '解析済み',
  '分析中断': '解析中断',
  '加载项目失败': 'プロジェクトを読み込めませんでした',
  '删除未完成，部分文件可能已移除，请刷新项目列表。': '削除が完了しませんでした。一部ファイルが削除済みの可能性があります。一覧を更新してください。',
  '部分项目读取失败，查看反馈': '一部プロジェクトを読み込めませんでした。診断情報を確認',
  '新建项目，或从最近项目中打开一个': '新規作成するか、最近のプロジェクトから開いてください。',
  '将删除项目及应用内视频副本、封面和导出文件；不会删除原视频或相册中的文件。': 'プロジェクトとアプリ内のコピー、サムネイル、書き出しファイルを削除します。元動画や写真ライブラリのファイルは削除されません。',
  '导出历史': '書き出し履歴',
  '查看最近 3 条': '最新3件を表示',
  '本机文件不可用': 'ローカルファイルを利用できません',
  '已保存到相册，请在相册查看': '写真ライブラリに保存しました。',
  '视频已导出，历史记录保存失败。': '動画を書き出しましたが、履歴の保存に失敗しました。',
  '已保存到相册，历史记录更新失败。': '写真ライブラリに保存しましたが、履歴の更新に失敗しました。',
  '开始导出': '書き出し開始',
  '每个片段原样导出': '各クリップを個別に書き出し',
  '分别保存每个保留片段': '採用クリップをそれぞれ保存',
  '按标签合成，含未标记': 'タグ別に結合（未設定を含む）',
  '分享全部': 'すべて共有',
  '保存全部到相册': 'すべて写真に保存',
  '按标签合成完成': 'タグ別の結合が完了しました',
  '部分导出已完成': '一部の書き出しが完了しました',
  '部分完成': '一部完了',
  '全部完成': 'すべて完了',
  '重命名球员': '選手名を変更',
  '重命名标签': 'タグ名を変更',
  '确认移除标签？': 'このタグを削除しますか？',
  '名称不能为空': '名前を入力してください',
  '已有同名名单，请换一个名称': '同じ名前のリストが既にあります。別の名前を入力してください',
  '该名单已有同名球友，请修改姓名或选择已有球友。': 'このリストには同じ名前のメンバーが既にいます。名前を変更するか既存のメンバーを選択してください。',
  '正在切换项目，请稍候': 'プロジェクトを切り替えています…',
  '本次审核未保存': 'この確認内容は保存されませんでした',
  '操作已取消': '操作をキャンセルしました',
  '已有同名球员': '同じ名前の選手がすでにいます',
  '重命名': '名前を変更',
  '已标记的': 'タグ済みの',
  '个片段会变成未标记。': '件のクリップが未設定になります。',
  '撤销': '元に戻す',
  '已保留': '採用済み',
  '已设标签': 'タグを設定しました',
  '已改时长': '長さを変更しました',
  '已改备注': 'メモを更新しました',
  '已撤销': '元に戻しました',
  '保存失败，请重试': '保存に失敗しました。再試行してください。',
  '检查分析引擎': '解析エンジンを確認中',
  '可多选': '複数選択可',
  '本次导出会包含这些片段。': '今回の書き出しにこれらのクリップが含まれます。',
  '仍然导出': 'このまま書き出す',
  '展开': '展開',
  '从视频开头算起': '動画の先頭から',
  '保留 ÷ 候选，粗略估算，非真实命中率': '採用 ÷ 候補（目安であり正確な成功率ではありません）',
  '引擎自检': 'エンジン診断',
  '分析引擎缺少模型加载依赖，请安装最新版本的应用，仍然不行请发送诊断信息。': '解析エンジンに必要な依存関係が不足しています。最新版をインストールし、解消しない場合は診断情報を送信してください。',
  '分析引擎在这台电脑上无法启动（运行库初始化失败）。请先安装最新的 VC++ 运行库后重启电脑，仍然不行请把 CPU 型号和诊断信息发给我们。': '解析エンジンを起動できませんでした（ランタイム初期化失敗）。最新の Visual C++ 再頒布可能パッケージをインストールして再起動してください。',
  '分析引擎在这台电脑上无法启动（运行库初始化失败）。请检查或重新安装应用，仍然不行请把系统版本、CPU 型号和诊断信息发给我们。': '解析エンジンを起動できませんでした（ランタイム初期化失敗）。アプリを再インストールし、解消しない場合は OS バージョンと診断情報を送信してください。',
  '已调整时长': '長さを調整済み',
  '与上一段重叠': '前の採用クリップと重複',
  '视频不可用': '動画を利用できません',
  '正在读取视频信息，大文件可能需要几秒。': '動画情報を読み込んでいます（大容量ファイルは数秒かかります）。',
  '正在保存视频到本机，大文件可能需要几秒。': '動画を端末に保存しています（大容量ファイルは数秒かかります）。',
  '正在识别篮筐区域，大文件可能需要几秒。': 'リング領域を検出しています（大容量ファイルは数秒かかります）。',
  '导出成功，部分音轨无法保留': '書き出し完了（一部音声トラックは保持できませんでした）',
  '视频文件找不到了，请重新选择原视频。': '動画ファイルが見つかりません。元動画を選び直してください。',
  '这个视频无法播放，请重新选择原视频。': 'この動画は再生できません。元動画を選び直してください。',
  '所选视频与项目记录不一致，请选择原始视频。': '選択した動画がプロジェクト記録と一致しません。元の動画を選択してください。',
  '重新选择视频': '動画を選び直す',
  '正在重新选择视频': '元動画を選択中',
  '如果 BHE 对你有帮助': 'BHE が役に立ったら',
  '如果 BHE 帮你省下了一些剪辑时间，欢迎在 GitHub 点个 Star，也可以分享给球友，让更多人知道这个项目。谢谢支持！': '編集時間の短縮に役立ったら、GitHub で Star や仲間へのシェアをお願いします！',
  '以后再说': 'あとで',
  '分享给球友': '仲間に共有',
  '去 GitHub 点个 Star': 'GitHub で Star',
  '我在用 BHE 整理篮球比赛集锦，推荐你看看：': 'バスケのハイライト作成に BHE を使っています：',
  '分析完成': '解析完了',
  '推理': '推論',
  '分析失败': '解析失敗',
  '添加标签': 'タグを追加',
  '例如：科比、罗斯': '例：佐藤、鈴木',
  '上一个候选': '前の候補',
  '下一个候选': '次の候補',
  '如果方便，建议先用剪辑工具压缩后再导入。也可以继续，原视频不会被修改。': '可能であれば事前に圧縮して読み込むのがおすすめです。このまま続行しても元動画は変更されません。',
  '进球前后时间会以每个候选的进球时刻为中心计算。': '前後の秒数は各候補のゴール時点を基準に計算されます。',
  '关闭时自动保留手动调整的范围': 'オフにすると手動調整した範囲を保持します',
  '检测区域': '検出領域',
  '以下是自动生成候选的默认范围，审核时仍可单独调整片段。': '候補生成時の既定範囲です。確認時にクリップごとに調整できます。',
  '−5 秒': '−5 秒',
  '+5 秒': '+5 秒',
  '恢复默认': '既定に戻す',
  '重新加载视频': '動画を再読み込み',
  '补漏': 'クリップ追加',
  '重新配置分析区域和范围': '検出領域と範囲を再設定',
  '重新分析当前视频': 'この動画を再解析',
  '快速分析 · 可能漏检': '高速解析 · 見逃しの可能性あり',
  '快速分析未找到候选 · 可能漏检': '高速解析で候補なし · 見逃しの可能性あり',
  '候选片段没有成功恢复，请重试加载，不需要重新分析视频。': '候補クリップを復元できませんでした。再解析は不要なので再読み込みしてください。',
  '快速分析未计算': '高速解析では未計算',
  '快速分析不会拟合完整轨迹；切换到标准分析后才会计算。': '高速解析では軌道全体を計算しません。標準解析に切り替えてください。',
  '标准分析未获得足够的有效轨迹点，无法可靠预测落点。': '有効な軌道点が不足しているため、着地点を予測できませんでした。',
  '默认片段总长': '既定クリップ長',
  '未设置': '未設定',
  '自动推荐': '自動推奨',
  '默认扫描完整视频。播放视频后设定起点和终点，可排除热身或结束部分。': '既定で動画全体をスキャンします。開始・終了位置を指定するとウォームアップ等を省けます。',
  '跳过热身或无关片段，修改会自动保存。': 'ウォームアップや不要な区間をスキップします（自動保存）。',
  '视频加载失败，请重新进入此步骤。': '動画を読み込めませんでした。この手順を開き直してください。',
  '拖动下方两个手柄，视频会跳到正在调整的位置。': '下の2つのハンドルを動かすと該当位置へ移動します。',
  '预览加载失败，请重新生成。': 'プレビューの読み込みに失敗しました。再生成してください。',
  '起点': '開始',
  '终点': '終了',
  '还没有视频': 'まだ動画がありません',
  '切换视频来源': '動画ソースを切替',
  '正在查看': '表示中：',
  '切换到': '切替先：',
  '已选': '採用',
  '全部': 'すべて',
  '正在恢复项目': 'プロジェクトを復元中',
  '正在加载候选片段和审核记录。': '候補クリップと確認履歴を読み込んでいます。',
  '项目数据加载失败': 'プロジェクトデータを読み込めませんでした',
  '正在等待候选片段': '候補クリップを待機中',
  '分析完成后会显示候选片段。': '解析が完了すると候補クリップが表示されます。',
  '没有匹配的候选': '一致する候補がありません',
  '当前筛选条件下没有片段。': '現在の条件に一致するクリップがありません。',
  '暂未找到候选片段': '候補クリップはまだ見つかっていません',
  '还没有分析结果': 'まだ解析結果がありません',
  '快速模式可能漏检，建议用标准模式重新分析。': '高速モードでは見逃しの可能性があります。標準モードでの再解析をおすすめします。',
  '重新分析直接使用当前配置；重新配置可以修改分析范围和篮筐区域。': '再解析は現在の設定を使い、再設定は解析範囲とリング領域を変更できます。',
  '先导入视频并完成配置，再开始分析。': '先に動画を読み込んで設定を完了してください。',
  '重新配置': '再設定',
  '去导入视频': '動画を読み込む',
  '保留片段 (C / Enter)': '採用 (C / Enter)',
  '排除片段 (X / ` / Backspace)': '除外 (X / ` / Backspace)',
  '设置标签': 'タグを設定',
  '上次分析没有完成': '前回の解析が完了しませんでした',
  '已有候选可以继续使用，也可以重新分析': '既存の候補を使うか、再解析できます',
  '分析进行中': '解析中',
  '已用': '経過',
  '剩余约': '残り約',
  '重试分析': '解析を再試行',
  '上滑 / 下滑': '上下スワイプ',
  '切换上一个 / 下一个候选片段': '前後の候補クリップへ移動',
  '左右拖动视频': '動画を左右ドラッグ',
  '拖动预览位置，松手后跳转到对应时间': '位置を調整し、離した時点へジャンプ',
  '点击视频': '動画をタップ',
  '播放或暂停当前片段': '再生 / 一時停止',
  '选中 / 不选': '採用 / 除外',
  '完成当前候选后自动进入下一个': '判定後に自動で次へ進む',
  '准备本地模型': 'ローカルモデルを準備',
  '扫描视频': '動画をスキャン',
  '生成候选': '候補を生成',
  '精筛候选': '候補を精査',
  '保存结果': '結果を保存',
  '分析已取消': '解析をキャンセルしました',
  '正在检查视频': '動画を確認中',
  '上次分析尚未确认停止，暂时不能导出。': '前回の解析停止が未確認のため書き出しできません。',
  '正在分析，请等待分析结束。': '解析中です。完了をお待ちください。',
  '正在导出，请等待导出结束。': '書き出し中です。完了をお待ちください。',
  '上次任务尚未确认结束，请先确认停止。': '前回の処理の停止が未確認です。先に状態を確認してください。',
  '正在准备本地模型': 'ローカルモデルを準備中',
  '上次分析尚未确认停止，暂时不能开始新分析。': '前回の解析停止が未確認のため新しい解析を開始できません。',
  '请先复制诊断信息；若仍无法确认，请在系统设置中强制停止 BHE，重新打开后检查项目。': '先に診断情報をコピーしてください。改善しない場合はシステム設定で BHE を強制停止し、開き直して確認してください。',
  '正在准备本地分析': 'ローカル解析を準備中',
  '正在生成低分辨率代理视频': '低解像度のプロキシ動画を生成中',
  '正在快速扫描视频': '動画を高速スキャン中',
  '快速扫描完成，未发现候选': 'スキャン完了・候補なし',
  '正在分析候选': '候補を解析中',
  '正在写入分析结果': '解析結果を保存中',
  '正在保存项目': 'プロジェクトを保存中',
  '正在保存视频到本机': '動画を端末に保存中',
  '大文件可能需要几秒': '大容量ファイルは数秒かかる場合があります',
  '正在准备合并导出': '結合書き出しを準備中',
  '正在结束上一次导出': '前回の書き出しを終了中',
  '上次任务尚未确认结束，暂时不能开始新的同类任务。': '前回の処理の停止が未確認のため同じ処理を開始できません。',
  '请先复制诊断信息；若仍无法确认，请在系统设置中强制停止 BHE，重新打开后检查项目和已导出文件。': '先に診断情報をコピーしてください。改善しない場合はシステム設定で BHE を強制停止し、開き直して確認してください。',
  '再次尝试停止': '再度停止を試す',
  '检查停止状态': '状態を確認',
  '诊断与复制': '診断とコピー',
  '上次任务仍在运行，请稍候或再次尝试停止。': '前回の処理がまだ実行中です。しばらく待つか停止を再試行してください。',
  '无法确认上次任务是否停止。': '前回の処理が停止したか確認できませんでした。',
  '这个输出文件正在导出，请稍后重试。': 'この出力ファイルは書き出し中です。後でもう一度お試しください。',
  '上一次导出尚未结束，请稍后重试。': '前回の書き出しがまだ終わっていません。後でもう一度お試しください。',
  '合并导出完成': '結合書き出し完了',
  '导出已取消': '書き出しをキャンセルしました',
  '已保存': '保存しました',
  '当前平台尚未注册视频导出模块。': 'このプラットフォームでは動画書き出し機能が未登録です。',
  '当前平台尚未注册合并导出模块。': 'このプラットフォームでは結合書き出し機能が未登録です。',
  '当前平台尚未注册相册保存模块。': 'このプラットフォームでは写真保存機能が未登録です。',
  '移动端分析失败': 'モバイル解析に失敗しました',
  '移动端本地分析引擎尚未接入，请先完成 ONNX/Rust 运行时集成。': 'モバイル解析エンジンが利用できません。',
  '移动端视频剪辑引擎尚未接入。': 'モバイル動画編集エンジンが利用できません。',
  '视频检查未通过或耗时过长，请重新选择可正常播放的原视频。': '動画の検証に失敗したかタイムアウトしました。再生可能な元動画を選び直してください。',
  '项目包无法打开：': 'プロジェクトパッケージを開けませんでした：',
  '读取本地项目失败：': 'ローカルプロジェクトを読み込めませんでした：',
  '无法恢复原生分析任务：': '解析タスクを復元できませんでした：',
  '请先重新选择原视频。': '先に元動画を選び直してください。',
  '没有符合条件的保留片段。': '条件に一致する採用クリップがありません。',
  '请先选择视频并设置投篮分析区、篮网检测区。': '先に動画を選択し、シュートエリアとネット領域を設定してください。',
  '没有找到候选片段。建议检查检测区域或分析范围后重新分析。': '候補クリップが見つかりませんでした。検出領域や解析範囲を確認して再解析してください。',
  '请先等待当前操作结束或取消正在运行的任务': '現在の処理が完了するか、キャンセルしてから操作してください。',
  '视频已就绪': '動画の準備完了',
  '视频检查未通过': '動画検証に失敗',
  '读取视频信息': '動画情報を取得中',
  '读取文件大小': 'ファイルサイズを取得中',
  '正在识别篮筐区域': 'リング領域を検出中',
  '无法读取该视频，请换一个视频重试。': 'この動画を読み込めませんでした。別の動画で再試行してください。',
  '项目已打开，请重新选择原视频后继续。': 'プロジェクトを開きました。続けるには元動画を選び直してください。',
  '项目已打开，请重新选择原视频后继续': 'プロジェクトを開きました。続けるには元動画を選び直してください。',
  '项目已打开，但当前原视频与项目记录不一致，请重新选择原视频。': '選択した動画がプロジェクト記録と一致しません。元の動画を選び直してください。',
  '未找到仍在运行的原生分析任务，可重新分析。': '実行中の解析タスクはありません。再解析できます。',
  '本地模型准备超过 60 秒，请检查存储空间后重试。': 'モデルの準備が60秒を超えました。空き容量を確認して再試行してください。',
  '本地模型准备超时，请检查设备存储空间后重试。': 'モデルの準備がタイムアウトしました。空き容量を確認して再試行してください。',
  '本地模型复制不完整，请重试。': 'モデルのコピーが不完全です。再試行してください。',
  '当前设备未注册移动端分析模块。': 'この端末では解析モジュールが未登録です。',
  '项目数据太大，无法在手机上导入。': 'プロジェクトが大きすぎて端末に読み込めません。',
  '无法导入项目，请重新选择 .bhe 或 .json 文件。': 'プロジェクトを読み込めませんでした。.bhe または .json ファイルを選び直してください。',
  '项目包缺少 project.json': 'プロジェクトパッケージに project.json がありません。',
  '当前平台不支持打开文件目录': 'このプラットフォームではフォルダを開けません。',
  '配置草稿加载失败': '設定の下書きを読み込めませんでした',
  '配置草稿保存失败': '設定の下書きを保存できませんでした',
  '确认后保存检测区域并开始分析；已有候选将被当前配置替换。': '確定すると検出領域を保存して解析を開始し、既存の候補が置き換わります。',
  '支持 MP4、MOV、M4V、AVI、MKV。原始视频不会被修改或上传。': 'MP4・MOV・M4V・AVI・MKV に対応。元動画の変更・アップロードは行いません。',
  '篮网检测区': 'ネット検出領域',
  '恢复篮网区': 'ネット領域をリセット',
  '恢复投篮区': 'シュート領域をリセット',
  '暂无法估算': '推定不可',
  '重试加载': '再読み込み',
  '全部候选': 'すべての候補',
  '已确认': '確認済み',
  '已排除': '除外済み',
  '低置信度': '低信頼度',
  '保留片段': '採用クリップ',
  '排除片段': '除外クリップ',
  '当前候选被纳入审核列表的主要原因。': 'この候補が確認一覧に追加された主な理由です。',
  '撤销上一次审核 (Cmd/Ctrl+Z)': '直前の操作を戻す (Cmd/Ctrl+Z)',
  '筛选候选': '候補を絞り込み',
  '候选预览': '候補プレビュー',
  'ONNX Runtime 初始化失败': 'ONNX Runtime の初期化に失敗しました',
  'Android 原生推理库无法加载': 'Android 推論ライブラリを読み込めませんでした',
  'Rust Runtime 无法加载模型或 ONNX Runtime': 'Rust ランタイムがモデルまたは ONNX Runtime を読み込めませんでした',
  '已有分析任务正在运行': '解析タスクはすでに実行中です',
  '分析参数无效': '解析パラメータが無効です',
  '视频片段参数无效': 'クリップのパラメータが無効です',
  '媒体路径无效': 'メディアパスが無効です',
  '没有保存到相册的权限': '写真ライブラリへの保存権限がありません',
  '导出失败': '書き出し失敗',
  '合并导出失败': '結合書き出し失敗',
  '最小化': '最小化',
  '最大化 / 还原': '最大化 / 元に戻す',
  '切换浅色主题': 'ライトテーマに切替',
  '切换深色主题': 'ダークテーマに切替',
  '添加': '追加',
  '删除标签？': 'タグを削除しますか？',
  '删除“': '削除：',
  '删除当前项目？': '現在のプロジェクトを削除しますか？',
  '当前项目': '現在のプロジェクト',
  '当前项目没有视频': '現在のプロジェクトに動画がありません',
  '分析': '解析',
  '重试导出': '書き出しを再試行',
  '分别保存每个片段': '各クリップを個別に保存',
  '只为选中的标签生成视频，不限时按全部标签分组': '選択したタグのみ作成（指定なしなら全タグで作成）',
  '不导出': '書き出し対象外：',
  '没有可导出的片段': '書き出すクリップがありません',
  '默认只导进球': '既定はゴールのみ',
  '还不能自动判进球，先含疑似': '自動判定前のため要確認を含む',
  '清除': 'クリア',
  '筛选': 'フィルタ',
  '没有片段': 'クリップなし',
  '没有符合筛选的片段': '条件に一致するクリップがありません',
  '已按球员标签筛选': 'タグで絞り込み中',
  '已按篮筐复核筛选': 'リング確認で絞り込み中',
  '已按球员标签和篮筐复核筛选': 'タグとリング確認で絞り込み中',
  '这台手机的分析还不能自动确认进球。你在「疑似」里点「选中」的会出现在这里。': 'この端末では自動ゴール確認に未対応です。「要確認」で採用したクリップがここに表示されます。',
  '这台手机的分析还不能自动确认进球。你在「疑似」里点「进球」的会出现在这里。': 'この端末では自動ゴール確認に未対応です。「要確認」でゴールにしたクリップがここに表示されます。',
  '已判进球': 'ゴールとして採用',
  '已标分值': '得点を更新',
  '手动未进': '手動でミス',
  '复核未进': '自動判定ミス',
  '未近筐': 'リング外',
  '进球 / 未进': 'ゴール / ミス',
  '只处理你还没判过的片段，标完进「未进」，点左下角撤销可以一次全部恢复。': '未判定のクリップのみ「ミス」に移動します。左下の「元に戻す」で一括復元できます。',
  '还没有进球': 'まだゴールがありません',
  '恢复·算进球': 'ゴールに戻す',
  '疑似审完了': '要確認のチェック完了',
  '先扫一眼': '念のため確認',
  '折叠区约 5–15% 仍可能是真进球，建议先扫一眼。': '折りたたみ内にも5〜15%ほど実際のゴールが含まれる場合があります。',
  '只处理你还没判过的片段，标完进「排除」，点左下角撤销可以一次全部恢复。': '未判定のクリップのみ「除外」に移動します。左下の「元に戻す」で一括復元できます。',
  '全部标为没进': 'すべてミスにする',
  '全部标为非投篮': 'すべて非シュートにする',
  '按投篮人分组': 'シューター別に分類',
  '竖屏 9:16 跟球': '縦型 9:16（ボール追跡）',
  '清除投篮人归属': 'シューター割当を解除',
  '归属投篮人 1–10': 'シューター 1〜10 に割当',
  '归属投篮人 11–18': 'シューター 11〜18 に割当',
  '拖动调整投篮人顺序': 'ドラッグでシューター順を変更',
  '导出范围': '書き出し範囲',
  '当前保留': '採用中',
  '播放/暂停': '再生 / 一時停止',
  '播放位置': '再生位置',
  '范围': '範囲',
  '前': '前',
  '后': '後',
  '后退': '戻る',
  '前进': '進む',
  '重播当前片段': '現在のクリップをリプレイ',
  '秒': '秒',
  '循环播放': 'ループ再生',
  '开启循环播放': 'ループ再生をオン',
  '关闭循环播放': 'ループ再生をオフ',
  '批量设置片段时长': 'クリップの長さを一括設定',
  '进球前': 'ゴール前',
  '进球后': 'ゴール後',
  '覆盖手动调整过的片段': '手動調整したクリップも上書き',
  '关闭时会保留手动调整的范围': 'オフにすると手動調整した範囲を保持',
  '应用': '適用',
  '补漏候选': '候補を追加',
  '已定位到原视频当前时间。调整起止时间后加入候选。': '元動画の現在位置を選択しました。開始・終了を調整して追加してください。',
  '加入候选': '候補に追加',
  '候选备注': 'メモ',
  '例如：补篮、擦框、镜头遮挡': '例：チップイン、リング弾き、遮蔽',
  '重新分析当前视频？': 'この動画を再解析しますか？',
  '快速分析可能漏检，建议改用标准模式重新分析。当前候选会在新结果成功后替换，原始视频不会被删除。': '高速解析では見逃しの可能性があるため標準モードをおすすめします。新結果の完了後に候補が置換され、元動画は削除されません。',
  '重新分析会替换当前候选列表，但不会删除原始视频。': '再解析すると現在の候補一覧が置き換わります（元動画は削除されません）。',
  '用标准模式重新分析': '標準モードで再解析',
  '用视频控制确认时间，再拖动两端确定要审核的片段。': '再生位置を確認し、両端をドラッグしてクリップ範囲を決めます。',
  '加入审核列表': '確認一覧に追加',
  '先用上方视频找到位置，再拖动滑杆两端微调片段起止。': '上の動画で位置を探し、スライダー両端で範囲を微調整します。',
  '松手后继续播放': '離した後に再生を続ける',
  '松手后定位并暂停': '離した位置で一時停止',
  '候选片段': 'クリップ',
  '候选置信度': '信頼度',
  '轨迹评分': '軌道スコア',
  '预测评分': '予測スコア',
  '轨迹穿框': '軌道通過',
  '反弹判断': 'リバウンド判定',
  '收起候选列表': '一覧を閉じる',
  '打开候选列表': '一覧を開く',
  '关闭标注': '注釈を隠す',
  '打开标注': '注釈を表示',
  '退出横屏审核': '横画面確認を終了',
  '音量 -10%': '音量 -10%',
  '音量 +10%': '音量 +10%',
  '选择球员标签': 'タグを選択',
  '还没有候选片段': 'まだ候補クリップがありません',
  '先完成视频分析，结果会自动出现在这里。': '動画解析を完了すると結果がここに表示されます。',
  '分析没有找到候选，也可以手动补一个片段。': '候補が見つかりませんでした。手動で追加もできます。',
  '候选判断依据': '判定の根拠',
  '综合置信度': '総合信頼度',
  '轨迹分数': '軌道スコア',
  '穿框分数': '通過スコア',
  '篮网运动': 'ネットの動き',
  '轨迹点': '軌道ポイント',
  '算法结论': '判定結果',
  '审核提示': '確認のヒント',
  '颜色说明': '色の説明',
  '绿色：确认穿框点': '緑：リング通過確認点',
  '橙色：篮球轨迹、当前位置或推定穿框点': 'オレンジ：ボール軌道・現在位置・推定通過点',
  '最终是否保留由你审核决定，算法结果只是候选建议。': '採用するかどうかはあなたの判断が優先されます。',
  '快捷键\nSpace  播放/暂停\nL  循环当前\nA  显示/关闭标注\n↑ / ↓  切换候选\n← / →  快退/快进 2 秒 · 加 Shift 每次 0.1 秒\nC / Enter  保留\nX / ` / Backspace  排除\n1–9、Q–P  设置球员标签 · 0  清除\nCmd/Ctrl+Z  撤销': 'ショートカット\nSpace  再生/一時停止\nL  ループ\nA  注釈表示切替\n↑ / ↓  候補移動\n← / →  2秒戻す/進む（Shiftで0.1秒）\nC / Enter  採用\nX / ` / Backspace  除外\n1–9、Q–P  タグ割当・0 解除\nCmd/Ctrl+Z  元に戻す',
  '未命名项目': '無題のプロジェクト',
  '原始视频不可用，无法预览片段范围': '元動画が利用できないため範囲をプレビューできません',
  '预测篮球继续下落后的落点是否接近篮筐中心，不是进球概率。': '軌道がリング中心付近に落ちるかの推定です（成功確率ではありません）。',
  '补漏片段没有模型预测评分。': '手動追加クリップには予測スコアがありません。',
  '复核': '確認',
  '系统说明': 'システム説明',
  '写备注': 'メモを追加',
  '编辑备注': 'メモを編集',
  '球员标签': '選手タグ',
  '球员：': '選手：',
  '记录这个候选的情况': 'このクリップのメモを入力',
  '保存备注': 'メモを保存',
  '新建球员标签': '新規タグを作成',
  '例如 #10 Kobe': '例：#10 佐藤',
  '还没有球员标签。': 'まだタグがありません。',
  '选择球员': '選手を選択',
  '完成管理': '管理を完了',
  '清除标签': 'タグを解除',
  '应用标签': 'タグを適用',
  '移除此标签的片段数': '対象クリップ数',
  '多标签片段分别计入各标签': '複数タグのクリップは各タグでカウント',
  '疑似进球': 'ゴールの可能性',
  '疑似未进': 'ミスの可能性',
  '需要审核': '要確認',
  '篮网运动较弱': 'ネットの動きが弱い',
  '可能反弹': 'リバウンドの可能性',
  '可能横向离开': '横へ抜けた可能性',
  '投篮轨迹不足': '軌道情報不足',
  '可能擦框偏出': 'リング弾きの可能性',
  '证据不足，建议人工确认': '根拠不足・手動確認推奨',
  '分享': '共有',
  '保存到相册': '写真に保存',
  '还没有导出记录': 'まだ書き出し履歴がありません',
  '本次输出使用启动导出时的片段列表，之后的审核修改用于下一次导出。': '書き出し開始時点のクリップ一覧を使用します。以降の変更は次回に反映されます。',
  '导出任务在后台运行，返回审核后仍可继续修改候选。': '書き出しはバックグラウンドで実行されます。確認画面に戻って編集を続けられます。',
  '无法打开目录': 'フォルダを開けませんでした',
  '继续选择': '別を選ぶ',
  '更换当前视频？': '現在の動画を変更しますか？',
  '更换视频会创建一个新的分析项目，当前项目和审核记录会保留。': '動画を変更すると新しいプロジェクトを作成し、現在の記録は保持されます。',
  '这个视频可能需要较长时间': 'この動画は処理に時間がかかる場合があります',
  '先取消': 'キャンセル',
  '继续导入': '読み込みを続行',
  '应用新配置？': '新しい設定を適用しますか？',
  '放弃草稿': '下書きを破棄',
  '选择原始视频': '元動画を選択',
  '应用并重新分析': '適用して再解析',
  '检测到上次未完成的配置。': '未完了の設定が見つかりました。',
  '视频已准备好': '動画の準備ができました',
  '视频体量偏大，处理时间会比普通视频更长': '動画サイズが大きいため処理に時間がかかります',
  '视频体量较大，后续处理可能需要较长时间': '動画サイズが大きいため後続処理に時間がかかります',
  '默认分析全片。拖动范围手柄排除热身、暂停或比赛结束部分，修改会自动保存在当前草稿。': '既定で全編を解析します。ハンドルで不要な区間を除外でき、自動保存されます。',
  '系统会先自动识别篮筐。橙色区域用于球轨迹，白色区域只覆盖篮网摆动范围；拖动或缩放后会自动保存到草稿。': 'リングを自動検出します。オレンジ枠はボール軌道、白枠はネットの揺れ範囲です（自動保存）。',
  '候选片段长度': 'クリップの長さ',
  '快速分析使用低规格代理，可能漏检少量片段。': '高速解析は低解像度プロキシを使うため一部見逃すことがあります。',
  '确认配置': '設定を確定',
  '使用全片': '全編を使用',
  '播放进度': '再生位置',
  '画面': '映像',
  '原比例': '元の比率',
  '竖屏 9:16': '縦型 9:16',
  '竖屏 9:16（跟球）': '縦型 9:16（ボール追跡）',
  '导出中': '書き出し中',
  '导出结果': '書き出し結果',
  '重新导出': '再書き出し',
  '当前平台尚未接入竖屏导出。': 'このプラットフォームでは縦型書き出しに未対応です。',
  '改用原比例导出': '元の比率で書き出す',
  '合并没成功，已停下': '結合に失敗したため停止しました',
  '竖屏导出没成功，已停下': '縦型書き出しに失敗したため停止しました',
  '手机可能发热。请保持本页打开。': '端末が熱くなる場合があります。この画面を開いたままにしてください。',
  '裁切并生成画面': 'トリミングと生成',
  '找球和篮筐': 'ボールとリングを検出',
  '正在导出竖屏视频': '縦型動画を書き出し中',
  '需逐帧生成，比原比例慢且费电': '全フレームを再生成するため時間と電力を消費します',
  '将转为普通画质导出，颜色会比原片略平': '標準ダイナミックレンジに変換して書き出すため、色味が少し落ち着く場合があります',
  '逐帧重新生成，慢且费电。建议插电并保持本页打开。1080p 原片裁切放大后会变糊一些。': '全フレームを再生成します。充電しながらこの画面を開いたままにしてください。',
  '橙框内为保留画面，框外会裁掉。输出 1080 × 1920。': 'オレンジ枠内を残し、外側を切り抜きます（出力 1080 × 1920）。',
  '从横屏里裁出竖条，镜头跟着球走': '横画面から縦に切り抜き、ボールを追従します',
  '标记画面': 'フレームを指定',
  '适应画面': '画面に合わせる',
  '横屏全屏': '横向き全画面',
  '返回上一步': '戻る',
  '从分析范围起点重播': '解析開始位置から再生',
  '缩小画面': '縮小',
  '放大画面': '拡大',
  '复位': 'リセット',
  '重置当前': '現在をリセット',
  '设置检测区域': '検出領域を設定',
  '覆盖投篮发生区域': 'シュート領域を囲む',
  '覆盖白色篮网区域': '白いネット領域を囲む',
  '投篮分析区': 'シュート解析エリア',
  '篮网区域': 'ネット領域',
  '拖动重画中': '描き直し中',
  '重新画框': '枠を描き直す',
  '拖动出一个新矩形来重新设置当前区域。': 'ドラッグして新しい枠を描いてください。',
  '拖动框角调整大小，拖动画面移动区域；双指捏合放大画面。': '角をドラッグしてリサイズ、背景ドラッグで移動、ピンチで拡大します。',
  '标准': '標準',
  '640 输入 / 10fps，候选窗口精筛': '640入力 / 10fps、候補区間を精査',
  '640 输入 / 10fps，更高质量代理': '640入力 / 10fps、高品質プロキシ',
  '重新生成预览': 'プレビューを再生成',
  '生成预览': 'プレビューを生成',
  '请先选择视频': '先に動画を選択してください',
  '预览帧不可用': 'プレビューフレームを利用できません',
  '正在准备视频预览': 'プレビューを準備中',
  '选择输出目录': '保存先フォルダを選択',
  '处理方式': '処理方式',
  '输出编码': '出力コーデック',
  '合计时长': '合計時間',
  '分析结果默认保留，导出时只排除你打叉的片段。': '解析結果は既定で採用され、除外したクリップのみ省かれます。',
  '视频仍在分析，分析完成后才能导出新的候选结果。': '解析中です。完了後に新しい候補を書き出せます。',
  '文件大小未知': 'ファイルサイズ不明',
  '分辨率未知': '解像度不明',
  '结束': '終了',
  '时:分:秒': '時:分:秒',
  '投篮分析区太小': 'シュートエリアが小さすぎます',
  '检测区域无法保存': '検出領域を保存できませんでした',
  '检测区域超出画面': '検出領域が画面外にはみ出しています',
  '导入未确认，项目已保留；稍后打开检查，请勿重复导入': '読み込み結果が未確認です。プロジェクトは保持されているため、再読み込みせず確認してください。',
  '项目可能已创建；稍后打开检查，请勿重复导入': 'プロジェクトが作成済みの可能性があります。重複して読み込まずに確認してください。',
  '无法记住项目目录': 'プロジェクトフォルダを記録できませんでした',
  '项目正在读取，请稍后重试': 'プロジェクトを読み込み中です。後で再試行してください。',
  '请求队列已满，请稍后重试': 'リクエストが混雑しています。後で再試行してください。',
  '导入失败，项目已保留': '読み込み失敗（プロジェクトは保持）',
  '校验原视频': '元動画を検証中',
  '复核原视频': '元動画を再検証中',
  '导出启动结果尚未确认，请重新连接后检查现有任务。': '書き出し開始が未確認です。再接続して状態を確認してください。',
  '导出任务保护状态读取失败，已忽略': '書き出し保護状態の読み取りに失敗したためスキップしました。',
  '上一次导出启动结果未确认，请先查看导出任务': '前回の書き出し開始が未確認です。先にタスクを確認してください。',
  '未找到可确认的导出任务，请检查后再决定是否允许重新导出。': '一致する書き出しタスクが見つかりませんでした。確認のうえ再実行してください。',
  '查看导出任务': '書き出しタスクを確認',
  '导出任务状态无法保存，请下次打开项目时重新检查。': '書き出し状態を保存できませんでした。次回開いた際に確認してください。',
  '无法保存导出任务状态，未开始导出。': '書き出し状態を保存できないため開始しませんでした。',
  '允许再次导出？': '再書き出しを許可しますか？',
  '请先检查导出任务和已生成的文件。上一次导出可能仍在运行或已经完成。': '先に書き出しタスクと生成ファイルを確認してください。',
  '已检查，允许再次导出': '確認済み・再書き出しを許可',
  '原项目没有视频指纹，无法比对原视频内容。': '動画フィンガープリントがないため内容を照合できません。',
  '项目正在导出，请等待完成或取消': '書き出し中です。完了またはキャンセルをお待ちください。',
  '导入未确认，项目已保留': '読み込み未確認（プロジェクトは保持）',
  '项目可能已创建': 'プロジェクト作成済みの可能性',
  '复制项目路径': 'プロジェクトパスをコピー',
  '导入失败，项目已保留；稍后可从最近项目打开。': '読み込みに失敗しましたが、プロジェクトは保持されています。',
  '无法记住项目目录，请记下项目保存位置。': 'フォルダを記録できませんでした。保存場所を控えてください。',
  '处理时间较长': '処理に時間がかかります',
  '请从左上向右下拖出一个有效矩形，再松开鼠标。': '左上から右下へドラッグして枠を作成してください。',
  '请把四个手柄拖回预览画面内。': '4つのハンドルをすべてプレビュー内に戻してください。',
  '请扩大橙色区域，覆盖篮筐、篮网和球落下的位置。': 'オレンジ枠を広げてリング・ネット・落下位置を囲んでください。',
  '请稍候查看任务状态，原始视频不会被修改。': 'しばらくして状態を確認してください。元動画は変更されません。',
  '暂无标签': 'タグはまだありません',
  '新建标签': '新規タグ',
  '球员分组': '選手グループ',
  '标签分组': 'タググループ',
  '这场比赛的视频': 'この試合の動画',
  '篮筐已设置的段会按顺序逐段分析，分析完的段可以先去审核。': 'リング設定済みのパートから順に解析されます。完了分から確認できます。',
  '添加视频': '動画を追加',
  '分析设置': '解析設定',
  '队列已暂停': 'キュー一時停止中',
  '还有': '残り',
  '段待分析': 'パート未解析',
  '正在排队分析': '順次解析中',
  '导出排在这段之后': 'このパート後に書き出し',
  '继续排队': 'キューを再開',
  '暂停队列': 'キューを一時停止',
  '暂停后，正在分析的这段会继续完成，之后不再开始新的一段。': '一時停止すると現在のパートは完了し、次のパートは開始しません。',
  '需要设置篮筐': 'リング未設定',
  '请确认自动识别的篮筐': '自動検出のリングを確認',
  '确认篮筐': 'リングを確認',
  '沿用上一段的篮筐': '前パートのリングを使用',
  '自动识别篮筐': 'リングを自動検出',
  '篮筐已设置': 'リング設定済み',
  '个候选': '件の候補',
  '未分析': '未解析',
  '原视频已移动': '元動画が移動されました',
  '移出队列': 'キューから削除',
  '上移': '上へ移動',
  '下移': '下へ移動',
  '设置篮筐': 'リングを設定',
  '调整': '調整',
  '分析全部': 'すべて解析',
  '保存这一段的设置': 'このパートの設定を保存',
  '支持 MP4、MOV、M4V、AVI、MKV。同一场比赛的多段视频可以一起选，会建成一个项目。原始视频不会被修改或上传。': 'MP4・MOV・M4V・AVI・MKV に対応。同じ試合の複数パートをまとめて1プロジェクトにできます。',
  '添加同一场的其他视频': '同じ試合の動画を追加',
  '正在添加视频…': '動画を追加中…',
  '正在识别第 1 段的篮筐…': 'パート1のリングを検出中…',
  '正在调整视频顺序…': '動画の順序を変更中…',
  '没有需要分析的视频段': '解析が必要なパートはありません',
  '全部视频段分析完成': '全パートの解析が完了しました',
  '本轮分析完成，列表里还有没分析的段': 'このラウンド完了（未解析のパートあり）',
  '导出会在当前这段分析完成后开始，之后继续排队': '現在のパート完了後に書き出しを実行し、その後キューを続行します',
  '视频段': 'パート',
  '按视频段筛选': 'パートで絞り込み',
  '运行日志': 'ログ',
  '打开日志目录': 'ログフォルダを開く',
  '无法打开日志目录': 'ログフォルダを開けませんでした',
  '可以复制下面的路径，在文件管理器中手动打开。': '下のパスをコピーしてエクスプローラー／Finder で開いてください。',
  '存为分组': 'グループとして保存',
  '例如：周六球队': '例：土曜チーム',
  '还没有分组。把当前项目的标签存为分组后，其他项目可以一键导入。': 'まだグループがありません。現在のタグを保存すると他のプロジェクトで再利用できます。',
  '把当前标签存为分组': '現在のタグをグループ保存',
  '默认': '既定',
  '分组已变更，请重新选择': 'グループが変更されました。選び直してください。',
  '球员顺序影响名单显示顺序': '並び順は名簿の表示順に反映されます。',
  '确认移除球员？': 'この選手を削除しますか？',
  '管理分组': 'グループ管理',
  '确认删除分组？': 'このグループを削除しますか？',
  '已有同名分组，是否替换？': '同じ名前のグループを置き換えますか？',
  '替换': '置換',
  '分组操作未完成': 'グループ操作が完了しませんでした',
  '分组数据异常，无法修改': 'グループデータが不正のため変更できません。',
  '这个分组还没有标签': 'このグループにはまだタグがありません',
  '球员名单': '選手名簿',
  '正在读取标签分组…': 'タググループを読み込み中…',
  '还没有标签分组，可以在审核页把标签存为分组。': 'グループがありません。確認画面でタグをグループ保存できます。',
  '选择标签分组': 'タググループを選択',
  '不使用': '使用しない',
  '设为默认': '既定にする',
  '取消默认': '既定を解除',
  '项目已有标签。选择分组可追加名单，不会删除或调整现有标签。': '既存タグは保持され、選択グループのタグが追加されます。',
  '只勾选本次用到的标签，不会修改分组。': '今回使うタグのみ選択します（元グループは変わりません）。',
  '分组名不能为空': 'グループ名を入力してください。',
  '分组名已存在，请使用其他名称': 'このグループ名はすでに存在します。',
  '标签名不能为空': 'タグ名を入力してください。',
  '分组内的标签不能重名': 'グループ内でタグ名は重複できません。',
  '编辑标签分组': 'タググループを編集',
  '分组名称': 'グループ名',
  '标签名称': 'タグ名',
  '拖动调整顺序，顺序对应标签快捷键（1–9）。': 'ドラッグで並び替え（1〜9のショートカット順に対応）。',
  '拖动调整顺序': 'ドラッグで並び替え',
  '移除标签': 'タグを削除',
  '还没有标签，请添加。': 'まだタグがありません。追加してください。',
  '标签分组已不存在，请重新选择': 'このグループは存在しません。選び直してください。',
  '球员名单未完整导入': '選手名簿を完全に読み込めませんでした',
  '请重试导入后再开始分析。': '名簿の再読み込み後に解析を開始してください。',
  '标签已导入': 'タグを読み込みました',
  '正在导入标签…': 'タグを読み込み中…',
  '标注': '注釈',
  '标注会显示轨迹与判定点 · 按 Shift+A 可开关': '軌道と判定点を表示 · Shift+A で切替',
  '播放（Space）': '再生（Space）',
  '关闭标注（Shift+A）': '注釈を隠す（Shift+A）',
  '显示标注（Shift+A）': '注釈を表示（Shift+A）',
  '循环当前片段 (Shift+L)': 'ループ再生 (Shift+L)',
  '关闭循环播放 (Shift+L)': 'ループ解除 (Shift+L)',
  '粗扫通过': '高速スキャン通過',
  '未计算': '未計算',
  '通过': '通過',
  '推定穿框': '推定通過',
  '未通过': '不合格',
  '有支持': '根拠あり',
  '信号较弱': '信号が弱い',
  '明显': '明確',
  '有运动': '動きあり',
  '检测到': '検出',
  '未发现': '未検出',
  '可能传球': 'パスの可能性',
  '可能未形成投篮': 'シュートでない可能性',
  '可能擦框/弹出': 'リムアウトの可能性',
  '篮网信号较弱': 'ネット信号が弱い',
  '证据不确定': '根拠不十分',
  '手动片段': '手動クリップ',
  '轨迹不足': '軌道不足',
  '高': '高',
  '中': '中',
  '低': '低',
  '开始前预计耗时：': '解析の推定時間：',
  '\n实际耗时会受视频编码、磁盘和设备负载影响。': '\n実際の時間は動画形式や端末負荷により変わります。',
  '选择原始视频后即可框选篮筐区域。': '元動画を選ぶとリング領域を設定できます。',
  '视频元数据已读取，可以重新生成预览后继续框选。': '動画情報を取得しました。プレビューを再生成して設定できます。',
  '预览准备好后即可拖拽框选篮筐区域。': 'プレビュー準備後にドラッグでリング領域を設定できます。',
  '拖动时间轴两端即可调整。视频会跳到正在拖动的一端；原视频不会被修改。': 'タイムライン両端で調整できます。元動画は変更されません。',
  '分析完成后会在这里预览候选片段，点击播放开始': '解析完了後にここで候補クリップをプレビューできます。',
  '综合轨迹穿框、篮网运动和反弹等信号得出，只用于排序和辅助审核。': '軌道通過・ネット揺れ・リバウンド等を総合した参考値です。',
  '判断篮球轨迹是否从篮筐上方进入，并在篮筐横向范围内向下穿过。': 'ボールがリング上方から入り下方向へ通過したかを判定します。',
  '检测白色篮网区域在球经过后的运动强度；光线、球员遮挡会影响该信号。': 'ボール通過後の白いネット領域の動きを検出します。',
  '检测篮球撞框后向上或向外回弹；出现反弹通常降低进球可能性。': 'リングに当たって跳ね返る動きを検出します。',
  '从原视频当前时间补漏候选': '元動画の現在位置から候補を追加',
  '未找到可用的邮件客户端，请手动联系反馈邮箱。': 'メールアプリが見つかりませんでした。手動でご連絡ください。',
  '篮球高光视频助手': 'Basketball Highlight Editor',
  '本地处理，原始视频不会自动上传': 'ローカル処理・元動画はアップロードされません',
  '正在准备视频…': '動画を準備中…',
  '视频已加载，已优先尝试自动识别篮筐区域': '動画を読み込みました（自動リング検出を実行）',
  '分析已开始，完成后会显示候选片段': '解析を開始しました。完了後に候補が表示されます。',
  '导出完成': '書き出し完了',
  '视频加载失败': '動画の読み込みに失敗しました',
  '代理': 'プロキシ',
  '粗扫': '高速スキャン',
  '候选': '候補',
  '精筛': '精査',
  '封面': 'サムネイル',
  '落库': '結果保存',
  '篮筐逐帧复核': 'フレーム単位リング確認',
  '自动排除': '自動除外',
  '篮筐复核': 'リング確認',
  '未确认': '要確認',
  '按篮筐复核结果筛选': 'リング確認で絞り込み',
  '未审核': '未確認',
  '没有符合筛选的候选': '条件に一致する候補がありません',
  '球员': '選手',
  '已标注': 'タグ済み',
  '未标注': '未タグ',
  '按球员筛选': '選手で絞り込み',
  '设为开始': '開始に設定',
  '设为结束': '終了に設定',
  '拖动两端调整范围，点时间轴跳到该位置。': '両端ドラッグで範囲調整、クリックで位置移動。',
  '按原视频逐帧放大篮筐区域，确认球从篮筐上方进入、被篮网遮挡并从网底落下。只有看清球没进的候选会自动排除；没看清的保留并标为未确认，都可以随时修改。': '元動画のリングを拡大して通過を確認します。明らかに外れた候補のみ自動除外され、不鮮明なものは要確認として残ります。',
  '按原视频逐帧放大篮筐区域，确认球从篮筐上方进入、穿过篮网落下。看清没进的会归到未进，没看清的留在疑似，都可以随时改判。': '元動画のリングを拡大して通過を確認します。明確なミスは「ミス」へ、不明確なものは「要確認」に分類されます。',
  '通过：球穿过篮网落下': '合格：ネットを通過して落下',
  '未通过：没有看到球穿过篮筐': '不合格：リング通過が見えませんでした',
  '未通过：球不是从篮筐上方落下': '不合格：リング上方から落ちていません',
  '未通过：球偏离篮筐口': '不合格：リング口から外れました',
  '未通过：没有看到球从网底落下': '不合格：ネット底からの落下が見えませんでした',
  '未通过：球从篮网侧面出来': '不合格：ネット側面から出ました',
  '未通过：球在篮筐附近弹起': '不合格：リング付近で跳ね上がりました',
  '未通过：球从篮筐前方掠过，没有进网': '不合格：リング手前を通過しネットに入っていません',
  '未通过：球落下时篮网没有动': '不合格：ボール落下時にネットが動きませんでした',
  '未确认：没看清球是否穿过篮筐，请人工确认': '要確認：リング通過が不鮮明のため手動確認してください',
  '未确认：没看清球是否从篮筐上方落下，请人工确认': '要確認：上方からの進入が不鮮明のため手動確認してください',
  '未确认：没看清球是否从网底落下，请人工確認': '要確認：ネット底からの落下が不鮮明のため手動確認してください',
  '未确认：没看清球是否从网底落下，请人工确认': '要確認：ネット底からの落下が不鮮明のため手動確認してください',
  '未确认：球像是偏离篮筐口，但轨迹不像一颗下落的球，请人工确认': '要確認：外れたように見えますが軌道が不自然なため確認してください',
  '未确认：球全程可见，这个视频的篮网不一定挡得住球，请人工确认': '要確認：ネットがボールを隠しきれない可能性があるため確認してください',
  '未确认：请人工确认': '要確認：手動で確認してください',
  '未复核：篮筐在画面中太小，请人工确认': '未確認：リングが小さすぎるため手動確認してください',
  '未复核': '未確認',
  '各项信号只用于排序和辅助审核。': '各指標は並び替えと確認補助のための参考値です。',
  'C 保留 · X 排除 · Z 跳过 · {undo} 撤销': 'C 採用 · X 除外 · Z スキップ · {undo} 戻す',
  '未复核：请人工确认': '未確認：手動で確認してください',
  'Engine 返回未知错误': 'エンジンから不明なエラーが返りました',
  'Engine 已关闭': 'エンジンが停止しています',
  '视频预览加载失败：': '動画プレビューに失敗：',
  '自动切换标记画面失败：': 'フレーム切替に失敗：',
  '任务状态加载失败：': 'タスク状態の読み込みに失敗：',
  '导出记录加载失败：': '書き出し履歴の読み込みに失敗：',
  '关闭项目失败：': 'プロジェクト終了に失敗：',
  '无法向 Engine 发送请求：': 'エンジンへ送信できませんでした：',
  '请求处理超时：': 'リクエストがタイムアウト：',
  '当前操作尚未结束，暂时无法退出：': '処理が進行中のため終了できません：',
  '未找到 Python 运行时。请设置 BHE_PYTHON，或把 Python 放入应用运行时目录。': 'Python ランタイムが見つかりません。BHE_PYTHON を設定するかアプリ内に配置してください。',
  '未找到本地 Engine 运行目录。开发环境请从项目根目录启动，正式版本请先完成运行时打包。': 'ローカルエンジンが見つかりません。開発環境ではルートから起動してください。',
  '原始视频已移动，请重新定位后再开始分析或导出。': '元動画が移動されました。再リンクしてから解析・書き出しを行ってください。',
  '篮筐区域已保存': 'リング領域を保存しました',
  '分析范围已保存': '解析範囲を保存しました',
  '已重新开始分析': '解析を再開しました',
  '分析完成，候选片段已准备好': '解析完了・候補の準備ができました',
  '正在取消分析…': '解析をキャンセル中…',
  '正在启动分析…': '解析を開始中…',
  '正在保存配置…': '設定を保存中…',
  '正在生成视频预览…': 'プレビューを生成中…',
  '篮筐可见度较高，如被遮挡可调整画面时间。': 'リングがよく見えています。遮蔽がある場合はフレームを変更してください。',
  '正在切换标记画面…': 'フレームを切替中…',
  '正在自动识别篮筐区域…': 'リング領域を自動検出中…',
  '实际耗时会受视频编码、磁盘和设备负载影响。': '実際の時間は動画形式や端末負荷により変わります。',
  '无音频': '音声なし',
  '未完成': '未完了',
  '当前已有': '現在',
  '当前区域': '現在の領域',
  '引擎': 'エンジン',
  '正在识别篮筐区域…': 'リング領域を検出中…',
  '标记画面切换失败：': 'フレーム切替に失敗：',
  '视频已重新定位': '動画を再リンクしました',
  '视频内容与原项目不一致，旧候选和 ROI 已清空，请重新设置后分析': '動画内容が一致しないため旧候補と枠を消去しました。再設定して解析してください。',
  '视频已重新定位，项目数据和审核记录已保留': '動画を再リンクし、データと履歴を保持しました。',
  '项目已删除（原始视频未删除）': 'プロジェクトを削除しました（元動画は保持）',
  '请先设置投篮分析区': '先にシュートエリアを設定してください',
  '视频元数据尚未准备好': '動画情報の準備中です',
  '视频分辨率无效': '動画の解像度が無効です',
  '分析任务仍在运行，已恢复状态监听': '解析が実行中のため監視を再開しました',
  '已保留片段': 'クリップを採用しました',
  '已暂缓审核': '確認を保留しました',
  '已标记二次复核': '再確認マークを付けました',
  '已恢复待审核': '未確認に戻しました',
  '已排除候选': '候補を除外しました',
  '备注已保存': 'メモを保存しました',
  '已撤销上一次审核': '直前の確認を元に戻しました',
  '片段范围已更新': 'クリップ範囲を更新しました',
  '已更新片段时长': 'クリップの長さを更新しました',
  '补漏片段已加入候选': '追加クリップを候補に入れました',
  '标签已添加': 'タグを追加しました',
  '标签已删除': 'タグを削除しました',
  '选择输出位置失败：': '保存先の選択に失敗：',
  '选中一个候选就会播放对应的片段，每个候选前后会多留一点画面。': '候補を選ぶと前後少し長めで再生されます。',
  '每一行是系统认为可能进球的一段。逐个看一遍，是进球就保留，不是就排除。': '各行はゴール候補です。順番に確認して採用・除外します。',
  '完整列表：右上角「更多」→「快捷键一览」': '全一覧：右上「その他」→「ショートカット一覧」',
  '给片段打标签': 'クリップにタグを付ける',
  '点这里选标签，可以多选：一段可以同时挂几个标签。没有合适的就新建，也可以从「标签分组」一键导入。导出时可以按标签各出一条视频。': '複数タグを付けられます。新規作成やグループ読み込みも可能で、書き出し時にタグ別動画を作れます。',
  '片段前后不对？调范围': '範囲がずれている場合は調整',
  '点这里打开范围编辑：拖动两端、拖到边缘继续延长，或播放到合适位置按 I 设为开始、O 设为结束。原视频不会被修改。': '両端をドラッグするか、I で開始・O で終了を設定できます。元動画は変更されません。',
  '候选预览 / 原视频': '候補プレビュー / 元動画',
  '切到「原视频」可以看整段录像、补上系统没找到的进球。': '「元動画」タブで全体を見ながら見逃したゴールを追加できます。',
  '播放 / 暂停': '再生 / 一時停止',
  '后退 2 秒': '2秒戻す',
  '加 Shift 后退 0.1 秒': 'Shift+で0.1秒戻す',
  '前进 2 秒': '2秒進む',
  '加 Shift 前进 0.1 秒': 'Shift+で0.1秒進む',
  '保留这个候选': 'この候補を採用',
  '排除这个候选': 'この候補を除外',
  '撤销上一步审核': '直前の操作を戻す',
  '循环播放当前片段': '現在のクリップをループ',
  '显示 / 隐藏识别标注': '検出注釈の表示 / 非表示',
  '给片段选第 N 个球员': 'N番目のタグを付与',
  '快捷键一览': 'ショートカット一覧',
  '审核页': '確認画面',
  '把当前位置设为开始': '現在位置を開始に設定',
  '把当前位置设为结束': '現在位置を終了に設定',
  '前后 1 秒': '1秒前後',
  '按球员标签各出一个视频': 'タグごとに動画を書き出し',
  '给候选打过球员标签后，这里会多出「每个标签各合成一个视频」：每个标签一个 MP4，文件名就是标签名。': 'タグを付けると「タグごとに1本ずつ」書き出しを選べます。',
  '按标签各出一个视频': 'タグごとに動画を書き出し',
  '给片段打过标签后，这里会多出「每个标签各合成一个视频」：每个标签一个 MP4，文件名就是标签名。': 'タグを付けると「タグごとに1本ずつ」書き出しを選べます。',
  '选视频 → 定分析范围 → 设检测区域 → 开始分析。上面的步骤条可以点回已经完成的步骤，设置会自动保存为草稿。': '動画選択 → 範囲設定 → 領域設定 → 解析開始。上のステップから戻れ、自動で下書き保存されます。',
  '先选原始视频': '最初に元動画を選択',
  '支持 MP4、MOV、M4V、AVI、MKV。同一场的多段视频可以一起选，会建成一个项目。原视频不会被修改或上传。': 'MP4・MOV・M4V・AVI・MKV に対応。同じ試合の複数パートを1プロジェクトにまとめられます。',
  '只分析需要的一段': '必要な区間だけ解析',
  '拖动时间轴两端，选出要分析的范围，比如跳过赛前热身；不确定就保持整段。范围越短，分析越快。': '両端をドラッグしてウォームアップ等を除外します。短いほど解析が速くなります。',
  '系统会先自动识别篮筐。不准的话在画面上拖动、缩放；篮筐被挡住时，先换一个画面时间再框。': 'リングは自動検出されます。ずれていればドラッグ・拡縮し、遮蔽時は別フレームを選んでください。',
  '橙色和白色两个区域': 'オレンジと白の2領域',
  '橙色区域覆盖来球轨迹、篮圈和落球范围，用来跟踪球；白色区域只盖篮网摆动范围。点这两个按钮切换要编辑的区域，改动自动保存。': 'オレンジ枠はボール追跡用、白枠はネットの揺れ検出用です。ボタンで編集対象を切り替えます。',
  '每个进球留多长': 'ゴール前後の長さ',
  '设置进球前、后各保留几秒。后面审核时，每个片段还能单独调整。': '前後に残す秒数を設定します。確認画面で個別調整もできます。',
  '标准还是快速': '標準と高速の違い',
  '标准分析更完整、漏检少，推荐；快速分析更快，但可能漏掉少量片段。': '標準は高精度でおすすめ、高速は短時間ですが見逃しの可能性があります。',
  '点右下角的按钮开始（多段视频先保存这一段的设置，再在列表里「分析全部」）。分析在后台进行，结束后到「审核」页逐个确认候选。': '右下のボタンで開始します（複数パートは保存後に「すべて解析」）。完了後に確認画面でチェックします。',
  '正确：橙色框盖住来球轨迹、篮圈和网下落球范围，白色虚线框只盖篮网': '良例：オレンジ枠が軌道・リング・落下を囲み、白枠がネットのみ',
  '太大：别把整块篮板、球员和地面框进去': '広すぎ：ボード全体・選手・床を含めない',
  '太小：只框篮圈，球一靠近或落下就出框': '狭すぎ：リングだけだとボールが枠外に出る',
  '框选示例': '枠設定の例',
  '先框投篮分析区（橙色）': '先にシュートエリア（オレンジ）',
  '再框篮网检测区（白色）': '次にネット領域（白）',
  '橙色框覆盖球靠近篮圈上方、穿过篮圈到落出网下的整段路线。区域要明显大于篮圈，宽约占画面的四分之一以上，太小系统会提示；别框进整块篮板、球员或地面。系统会先自动识别，不准就拖动或缩放；篮筐被挡住先换画面时间。': 'オレンジ枠はリング上方から通過・落下までを囲みます。画面幅の1/4以上を目安にし、ボード全体・選手・床は含めないでください。',
  '点「篮网检测区」切换到白色框，只覆盖篮圈下沿到网底的篮网摆动范围，用来判断球有没有穿网。别框进篮板、球员或地面；改动自动保存。': '「ネット検出領域」で白枠に切り替え、リング下からネットの底までを囲みます。',
  '正确：白色框只覆盖篮网摆动范围': '良例：白枠がネットの揺れ範囲のみ',
  '太大：别把篮板、球员或地面框进去': '広すぎ：ボード・選手・床を含めない',
  '太小：只框网口，漏掉网底的摆动': '狭すぎ：口だけだとネット底の揺れを逃す',
  '投篮分析区（橙色）': 'シュートエリア（オレンジ）',
  '篮网检测区（白色）': 'ネット領域（白）',
  '看示例': '例を見る',
  '橙色区域用来跟踪球：从球进入篮圈上方，到落出篮网下方。白色区域只盖篮网摆动范围，用来判断球有没有穿网。系统会先自动识别，不准再拖动或缩放。': 'オレンジ枠でボール軌道を追い、白枠でネットの揺れから通過を判定します。',
  '进球 / 疑似 / 排除 / 全部': 'ゴール / 要確認 / 除外 / すべて',
  '打开默认审疑似；判进的片段进入进球，判没进进入排除。打标签不改变档位。导出页默认只勾进球，其他档位可以自己勾选。': '既定は「要確認」を開きます。書き出しでは「ゴール」のみ既定で選択されます。',
  '全部 / 保留 / 排除': 'すべて / 採用 / 除外',
  '「全部」是系统找到的所有候选；「保留」是还没被排除的（包括你点了保留的和还没审核的）；「排除」是你打了叉的。\n推荐：看完一遍后点「保留」再过一遍，这里的就是最终会导出的；还可以在「保留」里接着按球员标签、篮筐检测结果筛选，挑出要重点检查的。': '「すべて」は全候補、「採用」は除外していないもの、「除外」は✕にしたものです。',
  '想把所有片段统一加长或缩短，点这个按钮，设置每个进球「前」「后」各留几秒。只作用于当前列表里的候选（会随上面的筛选变化），默认不覆盖你手动调整过的片段。': '現在のリスト内の全クリップの前後の秒数を一括調整します（手動調整済みは既定で保護）。',
  '补漏：系统漏掉的进球': '見逃したゴールを追加',
  '先切到「原视频」，播放到漏掉的进球附近，再点「补漏片段」：会以当前位置作为进球时刻新建一个候选，在弹出的窗口里用 I / O 或拖动定好开始和结束，点「加入候选」即可。': '「元動画」で見逃し箇所へ移動し「クリップ追加」を押して範囲を決め追加します。',
  '快捷键': 'ショートカット',
  '分析队列已结束，有视频段没有分析成功，请在列表里查看': 'キュー完了（一部失敗したパートがあります）',
  '本页新手引导': 'この画面のガイド',
  '重置新手引导': 'ガイドをリセット',
  '已重置，下次进入审核页和导出页会再次显示新手引导': 'リセットしました。次回確認・書き出し画面を開くと再表示されます。',
  '这里看视频': 'ここで動画を再生',
  '这里是找到的候选': '検出された候補一覧',
  '合并成一个视频，或每个片段单独导出；有球员标签时还能按标签各出一个。': '1本に結合、個別書き出し、タグ別書き出しが選べます。',
  '合并成一个视频，或每个片段单独导出；打过标签时还能按标签各出一个。': '1本に結合、個別書き出し、タグ別書き出しが選べます。',
  '点这里导出': 'ここから書き出し',
  '接着选保存位置，已排除的片段不会进入输出。导出在后台进行，期间可以回审核继续看；原视频不会被修改。': '保存先を選びます。除外クリップは含まれず、バックグラウンドで実行されます。',
  '接着选保存位置，未选中的片段不会导出。导出在后台进行，期间可以回审核继续看；原视频不会被修改。': '保存先を選びます。未選択クリップは含まれず、バックグラウンドで実行されます。',
  '视频画面准备较慢，已直接打开选择窗口': 'プレビュー準備に時間がかかったため選択画面を開きました',
  '导出任务未返回 id': '書き出しタスクIDが返されませんでした',
  '检查视频输入': '入力動画を確認',
  '生成预览视频': 'プレビュー動画を生成',
  '快速扫描候选': '候補を高速スキャン',
  '精细分析候选': '候補を詳細解析',
  '整理审核片段': '確認クリップを整理',
  '准备候选封面': 'サムネイルを準備',
  '准备导出': '書き出しを準備',
  '生成片段': 'クリップを生成',
  '合并片段': 'クリップを結合',
  '保存导出记录': '履歴を保存',
  '上一步': '戻る',
  '应用到': '適用先',
  '全部球员': 'すべての選手',
  '关于': 'BHE について',
  '收缩侧栏': 'サイドバーを閉じる',
  '展开侧栏': 'サイドバーを開く',
  '关闭当前项目': 'プロジェクトを閉じる',
  '关闭项目会先取消当前任务，项目数据和原始视频不会被删除。': '現在の処理はキャンセルされますが、プロジェクトデータと元動画は残ります。',
  '项目数据和原始视频会保留，下次可以从项目列表重新打开。': 'データと元動画は保持され、一覧から再度開けます。',
  '确认关闭软件吗？本地项目数据不会被删除。': 'アプリを終了しますか？ローカルデータは削除されません。',
  'Engine 就绪': 'エンジン準備完了',
  'Engine 未启动': 'エンジン未起動',
  '等待 Engine': 'エンジン待機中',
  'Engine 错误': 'エンジンエラー',
  '候选片段加载失败：': '候補の読み込みに失敗：',
  '开始记录审核耗时失败：': '時間記録の開始に失敗：',
  '重新定位视频未返回视频信息': '再リンクで動画情報が返されませんでした',
  '最近项目目录不能为空': '最近のプロジェクトフォルダが空です',
  '当前快照尚未关联视频': '現在のスナップショットに動画がありません',
  '当前会话尚未关联视频': '現在のセッションに動画がありません',
  '当前会话尚未创建项目': '現在のセッションにプロジェクトがありません',
  '选择一段固定机位视频，系统会在最后一步统一应用配置。': '固定カメラの動画を選び、最後に設定を一括適用します。',
  '按步骤确认视频、分析范围和篮筐检测区域，最后再开始分析。': '手順に沿って動画・範囲・リング領域を確認して解析を始めます。',
  '应用配置': '設定を適用',
  '有数值但信号弱': '値はありますが信号が弱めです',
  '请检查视频后重试': '動画を確認して再試行してください',
  '反馈问题': '問題を報告',
  '遇到问题或想提建议，两步就行：': '不具合や要望は以下の2ステップで報告できます：',
  '复制诊断信息': '診断情報をコピー',
  '会带上版本、系统和最近的运行日志，用户名会自动隐藏，不包含视频内容。': 'バージョン・OS・最近のログを含みます（ユーザー名は非表示・動画は含まれません）。',
  '发给我': '送信する',
  '贴到交流群、小红书私信或邮件都可以，顺便说一下你做了什么操作。': 'コミュニティ・DM・メールへ貼り付け、操作手順をお知らせください。',
  '错误详情': 'エラー詳細',
  '已复制，可以粘贴发给我了': 'コピーしました。貼り付けて送信できます。',
  '进交流群（官网扫码）': 'コミュニティ（公式サイト）',
  '发邮件': 'メール送信',
  'GitHub 提交': 'GitHub Issue',
  '反馈这个问题': 'この問題を報告',
  '遇到问题？点这里反馈': '問題があればここから報告',
  '刚才出错了？点这里反馈': 'エラーが発生しましたか？ここから報告',
  '点「反馈」可以一键复制诊断信息（版本、系统和运行日志），发到交流群或邮件给我，排查会快很多。': '「報告」から診断情報をコピーして送信いただくと原因調査がスムーズです。',
  '现在反馈': '今すぐ報告',
  '版本': 'バージョン',
  '开发版': '開発ビルド',
  '分析引擎版本': '解析エンジン版',
  '获取失败': '取得不可',
  '重新检查': '再確認',
  '当前版本': '現在のバージョン',
  '跳过这个版本': 'このバージョンをスキップ',
  '稍后': 'あとで',
  '下载更新': '更新をダウンロード',
  '后台下载': 'バックグラウンドでDL',
  '继续下载': 'ダウンロード再開',
  '打开安装包': 'インストーラーを開く',
  '打开所在文件夹': 'フォルダを開く',
  '下载完成。退出 BHE，把压缩包解压后替换原来的 BHE 文件夹，再重新打开。项目保存在别的位置，不会丢。': 'ダウンロード完了。BHE を終了し、展開したフォルダで既存の BHE フォルダを置き換えてから起動してください。プロジェクトは保持されます。',
  '下载完成。退出 BHE，打开安装包把 BHE 拖进「应用程序」替换旧版本，再重新打开。项目保存在别的位置，不会丢。': 'ダウンロード完了。BHE を終了し、インストーラーから「アプリケーション」へドラッグして置き換えてください。プロジェクトは保持されます。',
  '现在有分析或导出在进行，等它完成再退出替换。': '解析または書き出し中です。完了後に終了して置き換えてください。',
  '点「查看」了解更新内容': '「表示」で更新内容を確認',
  '连不上更新服务器，请检查网络': '更新サーバーに接続できません。ネットワークを確認してください。',
  '更新信息签名校验失败': '更新情報の署名検証に失敗しました。',
  '更新信息格式无效': '更新情報の形式が無効です。',
  '下载中断，请检查网络后继续': 'ダウンロードが中断されました。接続を確認して再開してください。',
  '安装包校验失败，请重新下载': 'パッケージの検証に失敗しました。再ダウンロードしてください。',
  '安装更新': '更新をインストール',
  '安装并重启': 'インストールして再起動',
  '未能自动安装。可重试或打开所在文件夹手动更新。': '自動インストールに失敗しました。再試行または手動更新してください。',
  '正在准备更新，请稍候…': '更新を準備中…',
  '请等待当前操作结束后再安装更新': '現在の処理が完了してから更新をインストールしてください。',
  '退出前保存未完成，请重试': '終了前の保存に失敗しました。再試行してください。',
  '准备更新超时，请打开所在文件夹手动更新': '更新準備がタイムアウトしました。フォルダを開いて手動更新してください。',
  '此平台请手动打开安装包更新': 'このプラットフォームではインストーラーを手動で開いてください。',
  '请在正式发布版 BHE 中安装更新': '正式版の BHE から更新をインストールしてください。',
  '下载完成。安装更新会保存当前项目、退出 BHE 并在更新后重新打开。旧版本会保留在原文件夹旁。': 'ダウンロード完了。インストール時はプロジェクトを保存して再起動します。',
  '视频或项目文件夹可能被移动、改名或删除。请确认它还在原来的位置，必要时到导入页重新定位视频。': '動画またはフォルダが移動・削除された可能性があります。必要に応じて再リンクしてください。',
  '请确认文件没有被其它程序占用，或者换一个有读写权限的文件夹。': '他のアプリが使用中でないか、書き込み権限があるフォルダか確認してください。',
  '磁盘空间不足': '空き容量が不足しています',
  '请清理磁盘空间后再试。': '空き容量を確保して再試行してください。',
  '每个标签各合成一个视频': 'タグごとに動画を書き出し',
  '每人各合成一个视频（按投篮人）': 'シューターごとに動画を書き出し',
  '每位投篮人一个 MP4': 'シューターごとに1つのMP4',
  '按投篮人分别合成视频，文件名使用投篮人姓名。': 'シューターごとに別MP4を書き出し、名前をファイル名にします。',
  '只导出选中的标签，每个标签一个 MP4，文件名就是标签名，放进同一个文件夹。': '選択したタグごとに1つのMP4を同じフォルダへ書き出します。',
  '含非投篮': '非シュートを含む',
  '拼成一个 MP4，适合直接分享': '1本のMP4に結合（共有向き）',
  '每段一个文件，适合二次剪辑': 'クリップごとに保存（編集向き）',
  '每个标签一个 MP4': 'タグごとに1つのMP4',
  '保持原视频画面': '元の映像比率を維持',
  '裁成竖屏，镜头跟着球走': '縦型に切り抜いてボールを追尾',
  '原样导出': 'そのまま書き出し',
  '进球前 1 秒半速 · 每球多约 1.3 秒': '直前1秒を0.5倍速 · 1本あたり約+1.3秒',
  '片段后重播进框瞬间 · 每球多约 1.6 秒': '直後にゴール瞬間をリプレイ · 1本あたり約+1.6秒',
  '竖屏下回放沿用跟球画面，不再单独放大篮筐。': '縦型ではリプレイもボール追跡画角のまま再生します。',
  '画面和进球效果可以任意搭配': '画面比率とエフェクトは自由に組み合わせ可能',
  '进球效果': 'ゴールエフェクト',
  '可选，导出时作用于每个进球片段': '任意。書き出し時に各ゴールへ適用されます。',
  '不加效果': '効果なし',
  '每个片段原样导出。': '各クリップをそのまま書き出します。',
  '临门慢动作': 'スローモーション進入',
  '进球前 1 秒放慢到一半速度，球进框后正常速度。人和球都在原画面里，像电影里的慢镜头。每个进球多约 1.3 秒。': 'ゴール前1秒を半速にし、通過後に通常速度へ戻します（1本あたり約+1.3秒）。',
  '慢放特写回放': 'スロー拡大リプレイ',
  '片段播完后，重播入框前后约 0.8 秒的画面：放慢一倍，取景框住篮筐和球的飞行路线，方便看清球进没进。每个进球多约 1.6 秒。': 'クリップ後にリング付近の0.8秒を半速で拡大リプレイします（1本あたり約+1.6秒）。',
  '按当前审核结果统计': '現在の確認結果で集計',
  '进球（保留）': 'ゴール（採用）',
  '其中未审核': 'うち未確認',
  '你排除的': '手動で除外',
  '复核判定没进': '自動判定ミス',
  '命中率（估算）': '成功率（目安）',
  '保留的进球 ÷ 全部疑似片段。疑似片段里也有不是投篮的，没碰到篮筐的投篮也不在里面，只是粗略估算。': '採用ゴール ÷ 全要確認クリップ（目安であり正確な数値ではありません）。',
  '疑似未审核': '要確認（未集計）',
  '手动标为非投篮的片段（移出统计、不删原片），可在此随时恢复。': '非シュートに設定されたクリップ（統計外・元動画保持）。いつでも復元できます。',
  '标为非投篮的片段（不算投篮、不删原视频），随时可在这里找回。': '非シュートに設定されたクリップ（統計外・元動画保持）。いつでも復元できます。',
  '已标为非投篮': '非シュートに設定しました',
  '已恢复片段': 'クリップを復元しました',
  '判没进 → 未进': 'ミス扱い → ミス',
  '标为未进': 'ミスにする',
  '标 1 分（罚球）': '1点（FT）',
  '标 3 分': '3点',
  '未进片段 (X / ` / Backspace)': 'ミス (X / ` / Backspace)',
  '未进片段 (X / `)': 'ミス (X / `)',
  '系统拿不准的，需要你看一眼：可能被人挡住、离得远看不清，或者证据互相矛盾。点 ✓ 进「进球」，点 ✕ 进「未进」。': '判定が難しいクリップです。✓で「ゴール」、✕で「ミス」に移動します。',
  '系统亲眼看到没进的（弹出来、偏到筐外、从侧边飞出），加上你点过 ✕ 的。默认不导出，可随时改判；未近筐自动过滤收在底部。': '外れた判定と✕のクリップです。既定では書き出されず、リング外は下に折りたたまれます。',
  '系统看到没进的（弹出来、偏到筐外、从侧边飞出），加上你点过 ✕ 的。默认不导出，可随时改判；球没到筐的片段收在底部。': '外れた判定と✕のクリップです。既定では書き出されず、リング未到達は下に折りたたまれます。',
  'C 保留 · X 未进 · Del 非投篮 · Z 跳过 · {undo} 撤销': 'C 採用 · X ミス · Del 非シュート · Z スキップ · {undo} 戻す',
  '进球 / 疑似 / 未进 / 全部': 'ゴール / 要確認 / ミス / すべて',
  '打开默认审疑似；判进的片段进入进球，判没进进入未进，非投篮移出统计不删原片。打标签不改变档位。导出页默认只勾进球，其他档位可以自己勾选。': '既定は「要確認」を開きます。タグ付けで分類は変わりません。',
  '每一行是系统认为可能进球的一段。逐个看一遍，是进球就保留，没进就判未进，不是投篮可标为非投篮。': '各行は検出されたクリップです。ゴールは採用、外れはミス、不要は非シュートに設定できます。',
  '你判没进的': '手動でミス',
  '进球 ÷ 有效出手（进球加没进）。还没审核的疑似片段、标为非投篮的片段和球没到筐口的片段都不计入。': 'ゴール ÷ 有効試投（ゴール＋ミス）。未確認・非シュート・リング外は除外されます。',
  '进球 ÷ 有效出手，未审核、非投篮和球没到筐口的片段不计入': 'ゴール ÷ 有効試投（未確認・非シュート・リング外は除く）',
  '每人进球': '選手別ゴール数',
  '进球时间分布': '時間帯別ゴール数',
  '源视频找不到，请到导入页重新定位视频': '元動画が見つかりません。読み込み画面で再リンクしてください。',
  '视频横竖方向已修正，篮筐和候选需要重新确认并分析': '動画の向きを補正しました。リング領域を再確認して再解析してください。',
  '现在有分析或导出在进行，等它完成再安装，安装时 BHE 会被关闭。': '解析または書き出し中です。完了後にインストールしてください（BHE は再起動します）。',
  '下载完成。安装时 BHE 会被关闭，项目会保留。第一次安装需要允许 BHE「安装未知应用」。': 'ダウンロード完了。インストール時は BHE が終了しますがプロジェクトは保持されます。',
  '偏好设置': '環境設定',
  '帮助': 'ヘルプ',
  '反馈与版本': '報告とバージョン',
  '重播本页引导': 'ガイドを再表示',
  '在导入、审核或导出页可用': '読み込み・確認・書き出し画面で利用可能',
  '查看更新状态': '更新状態を確認',
  '最近的报错': '最近のエラー',
  '日志目录': 'ログフォルダ',
  '复制': 'コピー',
  '本场标签': 'この試合のタグ',
  '标签未完整导入': 'タグを完全に読み込めませんでした',
  '上次配置读取失败': '前回の設定を読み込めませんでした',
  '配置保存失败': '設定を保存できませんでした',
  '发现上次未完成的配置。': '前回の未完了設定が見つかりました。',
  '放弃上次配置': '前回の設定を破棄',
  '选择原视频': '元動画を選択',
  '先选原视频': '先に元動画を選択',
  '支持 MP4、MOV、M4V、AVI、MKV。同一场比赛的多段视频可以一起选，会建成一个项目。原视频不会被修改或上传。': 'MP4・MOV・M4V・AVI・MKV に対応。同じ試合の複数動画を1プロジェクトにまとめられます。',
  '视频较大，分析会久一些': '動画が大きいため解析に時間がかかります',
  '视频偏大，分析时间会比普通视频长一些': 'やや大きめの動画のため解析に少し時間がかかります',
  '默认分析全片。拖动范围手柄跳过热身、暂停或比赛结束部分，修改会自动保存。': '既定で全編を解析します。ハンドルで不要な区間をスキップでき、自動保存されます。',
  '设置篮筐区域': 'リング領域を設定',
  '投篮区（橙色）': 'シュートエリア（オレンジ）',
  '篮网区（白色）': 'ネット領域（白）',
  '篮网区': 'ネット領域',
  '先框投篮区（橙色）': '先にシュートエリア（オレンジ）',
  '再框篮网区（白色）': '次にネット領域（白）',
  '橙框包住篮筐及球飞进、落网的上下范围（比篮圈大一圈，别框进球员和地面）。自动识别不准可直接拖动，篮筐被挡就换一帧。': 'オレンジ枠でリングと進入・落下範囲を囲み、選手や床は避けてください。',
  '点「篮网区（白色）」切换到白色框，只覆盖篮圈下沿到网底的篮网摆动范围，用来判断球有没有穿网。别框进篮板、球员或地面；改动会自动保存。': '白枠に切り替え、リング下からネットの底までを囲みます（自動保存）。',
  '选视频 → 定分析范围 → 设篮筐区域 → 开始分析。上面的步骤条可以点回已经完成的步骤，设置会自动保存。': '動画選択 → 範囲設定 → リング領域 → 解析開始。上のステップからいつでも戻れます。',
  '点右下角的按钮开始（多段视频先保存这一段的设置，再在列表里「分析全部」）。分析在后台进行，结束后到「审核」页逐个确认片段。': '右下のボタンで開始します（複数パートは保存後に「すべて解析」）。',
  '当前编辑白色篮网区：覆盖篮圈下方到网底，尽量不要包含篮板、球员或地面。': '白いネット領域を編集中：リング下からネット底までを囲み、ボードや床を避けてください。',
  '当前编辑橙色投篮区：覆盖来球路线、篮圈和篮网下方的落球范围。': 'オレンジのシュートエリアを編集中：進入軌道・リング・落下範囲を囲んでください。',
  '当前能看清篮筐；如果被挡住，拖进度条换一帧就行。': 'リングがよく見えています。遮蔽がある場合は別フレームへ移動してください。',
  '正在切换框选画面…': 'フレームを切替中…',
  '系统会先自动识别篮筐。橙色框住投篮区，白色框住篮网摆动范围；拖动或缩放后会自动保存。': 'リングを自動検出します。オレンジはシュートエリア、白はネット領域です。',
  '框选画面': 'フレーム',
  '选择原视频后即可框选篮筐区域。': '元動画を選ぶとリング領域を設定できます。',
  '画面暂不可用': 'フレームを利用できません',
  '视频信息已读取，点重新生成画面后即可框选篮筐。': '動画情報を取得済みです。フレームを再生成して設定できます。',
  '重新生成画面': 'フレームを再生成',
  '设好篮筐的段会按顺序分析，先完的可以直接去审核。': '設定済みのパートから順に解析し、完了分から確認できます。',
  '个片段': 'クリップ',
  '环境检查': '環境チェック',
  '预处理': '前処理',
  '快速扫描': '高速スキャン',
  '筛选片段': 'クリップ抽出',
  '精细分析': '詳細解析',
  '篮筐确认': 'リング確認',
  '生成封面': 'サムネイル生成',
  '加速': '高速化',
  '检查环境': '環境を確認',
  '准备分析画面': '解析フレームを準備',
  '筛选进球片段': 'ゴールクリップを抽出',
  '篮筐逐帧确认': 'リングをフレーム確認',
  '整理片段': 'クリップを整理',
  '按每球的进球瞬间，统一设定前后各留几秒。': '各ゴールの前後に残す秒数を一括設定します。',
  '加入列表': '一覧に追加',
  '片段备注': 'クリップメモ',
  '例如：补篮、擦筐、镜头遮挡': '例：チップイン、リング弾き、遮蔽',
  '点一条就播对应片段，前后都会多留几秒。': 'クリックで該当クリップを前後少し長めに再生します。',
  '找到的投篮片段': '検出されたシュートクリップ',
  '每一行是系统认为可能进球的一段。逐个看一遍，进了点 ✓，没进点 ✕，不是投篮标「非投篮」。': '各行はシュート候補です。✓でゴール、✕でミス、不要なら非シュートにします。',
  '默认先审「疑似」：进了点 ✓，没进点 ✕，不是投篮标「非投篮」（不删原视频）。导出默认只导进球。': '既定は「要確認」を開きます。非シュートにしても元動画は消えません。',
  '想把所有片段统一加长或缩短，点这个按钮，设置每个进球「前」「后」各留几秒。只作用于当前列表里的片段（随上方筛选变化），默认不覆盖你手动调整过的片段。': '現在のリスト内のクリップ前後の秒数を一括調整します。',
  '单段预览 / 完整原视频': 'クリップ / 元動画',
  '单段预览': 'クリッププレビュー',
  '先切到「原视频」，播放到漏掉的进球附近，再点「补漏片段」：会以当前位置作为进球时刻新建一段，在弹出的窗口里用 I / O 或拖动定好开始和结束，点「加入列表」即可。': '「元動画」で見逃し箇所へ移動し「クリップ追加」を押して範囲を決め追加します。',
  '上一段': '前のクリップ',
  '下一段': '次のクリップ',
  '疑似：篮网晃动不明显': '要確認：ネットの揺れが不明瞭',
  '疑似：参考画面不够，请确认': '要確認：参照フレーム不足',
  '疑似：没看清篮网，请确认': '要確認：ネットが不鮮明',
  '疑似：快速模式，建议看一眼': '要確認：高速モードのため確認推奨',
  '疑似：画面细节不够，请确认': '要確認：映像の細部が不足',
  '疑似：没看清是否进筐': '要確認：入ったか不鮮明',
  '疑似：像是进了，请确认': '要確認：ゴールの可能性あり',
  '疑似：系统拿不准，请确认': '要確認：判定が難しいため確認推奨',
  '系统把握': '信頼度',
  '综合球路、篮网晃动和反弹等信号得出，仅供参考。': '軌道・ネット揺れ・リバウンド等を総合した参考値です。',
  '球路评分': '軌道スコア',
  '落点预判': '着地予測',
  '是否进筐': 'リング通過',
  '初筛通过': '一次確認通過',
  '疑似进筐': '通過の可能性',
  '已进筐': '通過確認',
  '未进筐': '未通過',
  '判断说明': '判定説明',
  '系统给出当前判断的主要原因。': '現在の判定に至った主な理由です。',
  '以上指标仅供参考，以你的判断为准。': '上記指標は参考です。最終判断はあなたが行います。',
  '根据球路预判是否落向篮筐中心，仅供参考。': '軌道からリング中心へ向かうかの参考予測です。',
  '快速分析不会计算落点预判；切换到标准分析后才会计算。': '高速解析では着地予測を計算しません。標準解析に切り替えてください。',
  '球路点太少，无法预判落点。': '軌道点が不足しているため予測できません。',
  '可能擦筐/弹出': 'リムアウトの可能性',
  '检测篮球撞筐后向上或向外回弹；出现反弹通常降低进球可能性。': 'リングに当たって跳ね返る動きを検出します。',
  '在当前时间补录一段进球': '現在位置にゴールを追加',
  '判进': 'ゴール',
  '拿不准': '要確認',
  '判进：球穿过篮网落下': 'ゴール：ネットを通過して落下',
  '判没进：没有看到球穿过篮筐': 'ミス：リング通過が見えませんでした',
  '判没进：球不是从篮筐上方落下': 'ミス：リング上方から落ちていません',
  '判没进：球偏离篮筐口': 'ミス：リング口から外れました',
  '判没进：没有看到球从网底落下': 'ミス：ネット底からの落下が見えませんでした',
  '判没进：球从篮网侧面出来': 'ミス：ネット側面から出ました',
  '判没进：球在篮筐附近弹起': 'ミス：リング付近で跳ね上がりました',
  '判没进：球从篮筐前方掠过，没有进网': 'ミス：リング手前を通過しネットに入っていません',
  '判没进：球落下时篮网没有动': 'ミス：ボール落下時にネットが動きませんでした',
  '没看清球是否进筐，请手动确认': '入ったか不鮮明です。手動で確認してください',
  '拿不准：没看清球是否从篮筐上方落下，请手动确认': '要確認：上方からの進入が不鮮明です',
  '拿不准：没看清球是否从网底落下，请手动确认': '要確認：ネット底からの落下が不鮮明です',
  '篮网可能没挡住球，请手动确认': 'ネットが隠しきれない可能性があります',
  '拿不准：请手动确认': '要確認：手動で確認してください',
  '正在加载片段和审核记录。': 'クリップと確認履歴を読み込み中。',
  '片段读取失败，点重试即可，不用重新分析。': '読み込みに失敗しました。再試行してください（再解析は不要）。',
  '等待分析出片段': '解析結果を待機中',
  '分析完成后会显示片段。': '解析完了後にクリップが表示されます。',
  '当前筛选下没有片段': '条件に一致するクリップがありません',
  '没找到进球片段': 'ゴールクリップが見つかりませんでした',
  '快速分析没找到进球（可能漏检）': '高速解析でゴールなし（見逃しの可能性あり）',
  '判为进球 (C / Enter)': 'ゴールにする (C / Enter)',
  '归属投篮人（按住 {modifier} 选第 10–18 位）': 'シューター割当（{modifier}で10〜18番目）',
  '打/取消第 N 个标签（Shift+数字单选）': 'N番目のタグを切替（Shift+数字で単一）',
  '系统确认进了的球，加上你点过 ✓ 的。导出默认选这一档。': '確認済みゴールと✓のクリップです。既定の書き出し対象です。',
  '系统拿不准、需要你看一眼的球。点 ✓ 算进球，点 ✕ 算未进。': '要確認のクリップです。✓でゴール、✕でミスに分類します。',
  '系统看到没进的，加上你点过 ✕ 的。默认不导出，随时可改判。': 'ミス判定と✕のクリップです。既定では書き出しません。',
  '没看到球进筐，大多没进；怕漏掉真进球先收在底部，想看可展开。': '通過が見えなかったものです。見逃し防止のため下に折りたたんでいます。',
  '确认重新导出？': '再書き出しを開始しますか？',
  '上次导出可能还在进行或已完成，请先看看输出文件夹。': '前回の書き出しが進行中または完了済みの可能性があります。出力フォルダを確認してください。',
  '确认，重新导出': 'はい、再書き出し',
  '上次导出状态没确认，请先检查是否还在跑': '前回の書き出し状態が未確認です。実行中か確認してください。',
  '导出状态读取异常，请自行确认输出文件': '書き出し状態の読み取りに失敗しました。出力ファイルを確認してください。',
  '导出状态保存失败，本次未开始，请重试。': '状態を保存できないため開始しませんでした。再試行してください。',
  '导出在后台进行，你可以回审核页继续看。': '書き出しはバックグラウンドで進みます。確認画面に戻れます。',
  '本次按开始导出时的勾选来导出，之后的修改会在下次导出生效。': '開始時の選択で書き出されます。以降の変更は次回反映されます。',
  '勾好分类和标签就能导出；想逐段调整可去审核页。': '分類とタグを選んで書き出せます。個別調整は確認画面で。',
  '先选导出哪些球，也可按标签筛选': '書き出す分類やタグを選択してください',
  '旧版项目缺少校验信息，无法确认原视频是否被改动。': '古いプロジェクトのため検証情報がなく変更を確認できません。',
  '无法自动转换 HDR 色彩，导出画面可能偏亮或发灰': 'HDR 色空間を自動変換できないため、映像が白っぽくなる場合があります。',
  '原视频色彩信息不完整，HDR 画面可能偏亮': '元動画の色情報が不完全なため、HDR 映像が明るくなる場合があります。',
  '进球前 1 秒半速慢放，进筐后恢复原速（每球多约 1.3 秒）。': '直前1秒を半速にし、通過後に原速へ戻します（約+1.3秒/本）。',
  '片段后重播进筐瞬间 · 每球多约 1.6 秒': '直後にゴール瞬間をリプレイ · 約+1.6秒/本',
  '片段播完后，半速特写回放进筐瞬间（每球多约 1.6 秒）。': 'クリップ後にゴール瞬間を半速拡大リプレイします（約+1.6秒/本）。',
  '分析服务意外退出了，请重试或重启 BHE': '解析サービスが予期せず終了しました。再試行または BHE を再起動してください。',
  '分析服务还没启动好，请稍等几秒再试': '解析サービスが起動中です。数秒待って再試行してください。',
  '分析服务连接中断，请重试或重启 BHE': '解析サービスへの接続が切れました。再試行または再起動してください。',
  '操作超时，请稍后重试': 'タイムアウトしました。後で再試行してください。',
  '服务返回异常，请重试': 'サービス応答が異常です。再試行してください。',
  '分析服务已关闭': '解析サービスは停止しています。',
  '当前项目还没选视频，请先去导入页选择': '動画が未選択です。読み込み画面で選択してください。',
  '缺少内置分析组件，请重新安装 BHE；仍不行请点「反馈」发给我们。': '内蔵解析コンポーネントが不足しています。BHE を再インストールしてください。',
  '缺少投篮人识别组件，请重新安装完整版 BHE 后再试。': 'シューター識別コンポーネントが不足しています。完全版 BHE を再インストールしてください。',
  '分析组件不完整，请重装最新版 BHE；仍不行请点「反馈」发给我们。': '解析コンポーネントが不完全です。最新版 BHE を再インストールしてください。',
  '分析服务无法启动。请先安装微软 VC++ 运行库并重启电脑；仍不行请点「反馈」把诊断信息发给我们。': '解析サービスを起動できませんでした。Microsoft VC++ 再頒布可能パッケージを導入して再起動してください。',
  '分析服务无法启动。请重装最新版 BHE；仍不行请点「反馈」把诊断信息发给我们。': '解析サービスを起動できませんでした。最新版 BHE を再インストールしてください。',
  '有其他分析或导出正在跑，请等它结束再试': '他の解析・書き出しが実行中です。完了後に再試行してください。',
  '请先框好篮筐再开始分析': '先にリング領域を設定してください。',
  '分析完了但没检测到篮球，请把橙框拉大些或检查画面': 'ボールを検出できませんでした。オレンジ枠を広げて映像を確認してください。',
  '无法读取这个视频，请确认文件没损坏': '動画を読み込めませんでした。ファイルが破損していないか確認してください。',
  '项目文件已损坏，无法打开': 'プロジェクトファイルが破損しているため開けません。',
  '保存路径太长（超过 Windows 限制），请选更靠外层的文件夹或改短文件名': '保存パスが長すぎます（Windows制限）。浅いフォルダか短いファイル名にしてください。',
  '该时间段画面异常，无法合并，请微调起止时间或重导原视频': 'この区間の映像タイミングで結合できません。範囲を微調整してください。',
  '合并后的视频校验失败，请重试或改用单独导出': '結合動画の検証に失敗しました。再試行または個別書き出しをお試しください。',
  '上次导出记录已过期，请重新导出': '前回の書き出し記録が期限切れです。再書き出ししてください。',
  '片段列表已更新，请重新确认导出范围': 'クリップ一覧が更新されました。書き出し範囲を再確認してください。',
  '选中的视频和之前不是同一段，已清空旧片段和篮筐框选，请重新设置后再分析。': '別の動画が選ばれたため旧クリップと枠を消去しました。再設定してください。',
  '无法打开文件夹，请复制路径手动打开': 'フォルダを開けませんでした。パスをコピーして開いてください。',
  '自动更新失败，请打开所在文件夹手动安装': '自動更新に失敗しました。フォルダを開いて手動インストールしてください。',
  '全程本机处理，原视频不会上传': 'すべてローカル処理・元動画はアップロードされません',
  '更新文件校验未通过，请稍后重试': '更新ファイルの検証に失敗しました。後で再試行してください。',
  '安装包下载不完整，请重新下载': 'ダウンロードが不完全です。再ダウンロードしてください。',
  '上一个文件窗口还没关，请先关掉再试。': '前のファイル選択画面が開いたままです。閉じてから再試行してください。',
  '已下载好。退出 BHE 后打开安装包，把 BHE 拖进「应用程序」覆盖安装即可，已有项目不会丢。': 'ダウンロード完了。BHE を終了し、「アプリケーション」へドラッグして上書きしてください。プロジェクトは残ります。',
  '速度与准确度均衡，适合大多数比赛': '速度と精度のバランスが良く、ほとんどの試合に最適',
  '画面细节更清楚，耗时更长更费电': 'より鮮明ですが時間と電力を多く消費します',
  '拖动可调整顺序': 'ドラッグで並び替え',
  '分组内不能有重名标签': 'グループ内でタグ名は重複できません',
  '还没有分组。把当前标签存成一组，以后新项目可一键导入。': 'まだグループがありません。現在のタグをグループ保存して再利用できます。',
  '只勾选本次用到的标签，不会改动原分组。': '今回使うタグだけ選択します（元グループは変わりません）。',
  '这组还没有标签': 'このグループにはまだタグがありません',
  '已有标签会保留，选择分组只会追加。': '既存タグは残したまま追加します。',
  '还没有标签': 'タグはまだありません',
  '已有同名标签': '同じ名前のタグがすでにあります',
  '已按标签和篮筐复核筛选': 'タグとリング確認で絞り込み中',
  '已按标签筛选': 'タグで絞り込み中',
  '选择标签': 'タグを選択',
  '系统判断依据': '判定の根拠',
  '进筐评分': 'リング通過スコア',
  '系统判断': 'システム判定',
  '球路点数': '軌道ポイント数',
  '绿色：进筐位置': '緑：リング通過位置',
  '橙色：球路与位置': 'オレンジ：ボール軌道と位置',
  '系统判断仅供参考，是否算进球由你决定。': 'システム判定は参考です。最終判断はあなたが行います。',
  '片段数': 'クリップ数',
  '上一次导出可能还没完全结束，请先点「检查状态」确认。': '前回の書き出しがまだ終わっていない可能性があります。「状態を確認」してください。',
  '上次分析还没完全停下，请先点「检查状态」确认。': '前回の解析がまだ停止していない可能性があります。「状態を確認」してください。',
  '上次任务还没完全停下，请先点「检查状态」确认。': '前回の処理がまだ停止していない可能性があります。「状態を確認」してください。',
  '上次分析已中断，可以重新开始。': '前回の解析が中断されました。再開できます。',
  '上次分析还没完全停下，请先确认停止后再导出。': '前回の解析停止が未確認です。確認後に書き出してください。',
  '当前设备暂不支持本地分析，请升级或重装应用。': 'この端末ではローカル解析に未対応です。更新または再インストールしてください。',
  '当前设备暂不支持导出，请重装应用后重试。': 'この端末では書き出しに未対応です。再インストールしてください。',
  '当前设备暂不支持保存到相册，请重装应用后重试。': 'この端末では写真保存に未対応です。再インストールしてください。',
  '项目包已损坏或不完整，无法导入。': 'プロジェクトパッケージが破損または不完全です。',
  '每个标签各导一个视频（不选标签则按全部标签分别导出）': 'タグごとに1本ずつ書き出し（未選択なら全タグ）',
  '橙框内是要留下的竖屏画面（输出 1080×1920）。': 'オレンジ枠内を縦型動画（1080×1920）として残します。',
  '竖屏需重新生成画面，耗时费电，建议插电并保持亮屏；1080p 原视频裁切后会略微变糊。': '縦型は再生成のため時間と電力を消費します。充電しながら画面を点けたままにしてください。',
  '将转为普通色彩导出，颜色会比原视频略淡': '標準色空間で書き出すため色味がやや淡くなる場合があります。',
  '判定后自动跳到下一段': '判定後に自動で次のクリップへ',
  '还没有片段': 'まだクリップがありません',
  '分析没有找到片段，也可以手动补一个片段。': 'クリップが見つかりませんでした。手動で追加できます。',
  '文件选择器还没关掉，请稍等几秒或重启 App 再试。': 'ファイル選択画面が開いたままです。数秒待つか再起動してください。',
  '手机不支持这个视频格式，建议先转成普通 MP4 再导入。': 'この端末では未対応の形式です。標準 MP4 に変換してから読み込んでください。',
  '会删除这个项目和里面的导出文件，不会删相册里的原视频。': 'プロジェクトと書き出しファイルを削除します。元動画は削除されません。',
  '离开导入页时未能保存这次改动': '読み込みページを離れる際に変更を保存できませんでした',
  '编辑': '編集',
};
