import '../src/generated/bhe_localizations.dart';
import 'package:flutter/widgets.dart';

/// Translates legacy status/error text that is persisted by the engine or
/// emitted by native plugins before the UI localization layer can see it.
/// New user-facing copy should use an ARB getter instead.
extension BheLocalizedText on BheLocalizations {
  String text(String source) {
    if (!localeName.startsWith('en')) return source;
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
      'Could not convert HDR color automatically; exported video may look bright or washed out.',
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
};
