import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_log.dart';
import 'project_session.dart';

const workDirectoryPrefsKey = 'bhe.work_directory';
const _workDirectoryHistoryKey = 'bhe.work_directory_history';
const _workDirectoryOriginsKey = 'bhe.work_directory_origins';
const recentProjectRootsPrefsKey = 'basketball_recent_project_roots';
const recentProjectOriginsPrefsKey = 'basketball_recent_project_origins';
const workDirectoryUnavailable = '工作目录无法访问或写入，请在偏好设置中重新选择文件夹。';
const workDirectoryInsideProject = '工作目录位于已有项目内，请重新选择项目之外的文件夹。';
const workDirectorySaveFailed = '无法保存工作目录设置，请重新选择文件夹。';

String _child(String parent, String leaf) =>
    parent.endsWith(Platform.pathSeparator)
    ? '$parent$leaf'
    : '$parent${Platform.pathSeparator}$leaf';

final workDirectoriesProvider = Provider(
  (ref) => WorkDirectories(
    environment: Platform.environment,
    executable: Platform.resolvedExecutable,
    isWindows: Platform.isWindows,
  ),
);

Future<bool> rememberProjectRoot(SharedPreferences prefs, String root) =>
    prefs.setStringList(
      recentProjectOriginsPrefsKey,
      {
        Directory(root).absolute.path,
        ...?prefs.getStringList(recentProjectOriginsPrefsKey),
      }.toList(),
    );

class WorkDirectory {
  const WorkDirectory({
    required this.projects,
    required this.temp,
    this.root,
    this.manual = false,
    this.portable = false,
    this.overridden = false,
  });

  final String projects;
  final String temp;
  final String? root;
  final bool manual;
  final bool portable;
  final bool overridden;

  bool get automatic => !manual && !overridden;
}

class WorkDirectories {
  WorkDirectories({
    required this.environment,
    required this.executable,
    required this.isWindows,
  });

  final Map<String, String> environment;
  final String executable;
  final bool isWindows;
  bool _systemFallback = false;

  String? get _override {
    final path = environment['BHE_PROJECTS_ROOT'];
    return path == null || path.trim().isEmpty
        ? null
        : Directory(path).absolute.path;
  }

  bool get hasOverride => _override != null;

  String get legacyProjects {
    final home =
        environment[isWindows ? 'USERPROFILE' : 'HOME'] ??
        Directory.current.path;
    final videos = isWindows ? 'Videos' : 'Movies';
    return _child(_child(home, videos), 'BasketballProjects');
  }

  String get fallbackProjects =>
      fallbackProjectsRoot(environment, isWindows: isWindows);

  WorkDirectory get _system => WorkDirectory(
    projects: _systemFallback ? fallbackProjects : legacyProjects,
    temp: _child(Directory(fallbackProjects).parent.path, 'Temp'),
  );

  void useSystemFallback() => _systemFallback = true;

  Future<void> checkProjectDestination(String path) async {
    if (!hasOverride) await _checkLocation([path]);
  }

  Future<String?> _portableRoot() async {
    if (!isWindows) return null;
    final running = File(executable);
    final folder = running.parent;
    if (running.uri.pathSegments.last.toLowerCase() != 'bhe.exe' ||
        !await File('${folder.path}/bhe-release.json').exists() ||
        !await File('${folder.path}/flutter_windows.dll').exists() ||
        !await File('${folder.path}/runtime/python/python.exe').exists()) {
      return null;
    }
    final actual = Directory(await folder.resolveSymbolicLinks());
    final leaf = actual.uri.pathSegments.where((part) => part.isNotEmpty).last;
    return actual.parent.path == actual.path
        ? null
        : _child(actual.parent.path, '$leaf 数据');
  }

  Future<String?> _portableRootIfPresent() async {
    try {
      return await _portableRoot();
    } on FileSystemException catch (error) {
      appLog('warn', 'storage', '无法识别 Windows 程序目录: $error');
      return null;
    }
  }

  WorkDirectory _under(String path, {bool manual = false}) => WorkDirectory(
    root: path,
    projects: _child(path, 'Projects'),
    temp: _child(path, 'Temp'),
    manual: manual,
    portable: !manual,
  );

  Future<SharedPreferences> _preferences() => SharedPreferences.getInstance()
      .timeout(const Duration(milliseconds: 250));

  Future<String?> get selected async =>
      (await _preferences()).getString(workDirectoryPrefsKey);

  Future<WorkDirectory> resolve() async =>
      _resolve(hasOverride ? null : await selected);

  Future<WorkDirectory> _resolve(String? chosen) async {
    final override = _override;
    if (override != null) {
      return WorkDirectory(
        projects: override,
        temp: _child(override, 'Temp'),
        overridden: true,
      );
    }
    if (chosen != null) {
      final location = _under(chosen, manual: true);
      await _validate(location);
      return location;
    }
    final portable = await _portableRootIfPresent();
    if (portable != null) {
      final location = _under(portable);
      try {
        await _validate(location);
        return location;
      } on SessionStateException {
        // An automatic choice may be unavailable on a read-only volume.
      }
    }
    return _system;
  }

  Future<String?> exportTemp({bool usesTemp = true}) async {
    final chosen = hasOverride ? null : await selected;
    if (!usesTemp && !hasOverride && chosen == null) return null;
    final location = await _resolve(chosen);
    if (location.root == null) {
      try {
        if (!location.overridden) await _checkLocation([location.temp]);
        await _probe(location.temp);
      } on FileSystemException catch (error) {
        appLog('warn', 'storage', '无法写入临时目录 ${location.temp}: $error');
        throw const SessionStateException(workDirectoryUnavailable);
      }
    }
    return location.temp;
  }

  Future<({Set<String> trusted, Set<String> legacy})> discoveryRoots() async {
    final override = _override;
    if (override != null) return (trusted: {override}, legacy: <String>{});
    String? chosen;
    List<String>? origins;
    List<String>? legacy;
    try {
      final prefs = await _preferences();
      chosen = prefs.getString(workDirectoryPrefsKey);
      origins = prefs.getStringList(_workDirectoryOriginsKey);
      legacy = prefs.getStringList(_workDirectoryHistoryKey);
    } on Object catch (error) {
      appLog('warn', 'storage', '读取工作目录设置失败: $error');
    }
    final portable = await _portableRootIfPresent();
    return (
      trusted: {
        if (chosen != null) _under(chosen, manual: true).projects,
        ...?origins,
        if (portable != null) _under(portable).projects,
        legacyProjects,
        fallbackProjects,
      },
      // Previous versions resolved links before recording these roots.
      legacy: {...?legacy},
    );
  }

  Future<void> choose(String path) async {
    final directory = Directory(path).absolute;
    // Persist the picked path, so a disconnected mount can be selected again.
    final location = _under(directory.path, manual: true);
    await _validate(location);
    await _save(location);
  }

  Future<void> restoreAutomatic() async {
    await _save(null);
    _systemFallback = false;
  }

  Future<void> _save(WorkDirectory? location) async {
    final prefs = await _preferences();
    try {
      if (location != null) {
        final history = {
          location.projects,
          ...?prefs.getStringList(_workDirectoryOriginsKey),
        };
        if (!await prefs.setStringList(
          _workDirectoryOriginsKey,
          history.toList(),
        )) {
          throw const SessionStateException(workDirectorySaveFailed);
        }
      }
      final saved = location == null
          ? await prefs.remove(workDirectoryPrefsKey)
          : await prefs.setString(workDirectoryPrefsKey, location.root!);
      if (!saved) throw const SessionStateException(workDirectorySaveFailed);
    } catch (error) {
      // SharedPreferences changes its in-memory value before committing to disk.
      await prefs.reload();
      rethrow;
    }
  }

  Future<void> _validate(WorkDirectory location) async {
    final base = Directory(location.root!);
    try {
      if (location.manual && !await base.exists()) {
        throw FileSystemException('Selected folder is missing', base.path);
      }
      if (location.manual) {
        await _checkProjectAncestors([
          base.path,
          location.projects,
          location.temp,
        ]);
      }
      await _checkLocation([
        location.projects,
        location.temp,
      ], root: location.root);
      if (!location.manual) await base.create(recursive: true);
      await _probe(location.projects, recursive: false);
      await _probe(location.temp, recursive: false);
    } on FileSystemException catch (error) {
      appLog('warn', 'storage', '无法写入工作目录 ${base.path}: $error');
      throw const SessionStateException(workDirectoryUnavailable);
    }
  }

  Future<void> _checkProjectAncestors(List<String> folders) async {
    final checked = <String>{};
    Future<void> walk(Directory directory) async {
      while (checked.add(directory.path)) {
        if (await File(_child(directory.path, 'project.db')).exists()) {
          throw const SessionStateException(workDirectoryInsideProject);
        }
        final parent = directory.parent;
        if (parent.path == directory.path) break;
        directory = parent;
      }
    }

    for (final path in folders) {
      var directory = Directory(path).absolute;
      await walk(directory);
      // Projects or Temp may already be a symlink or Windows junction.
      while (!await directory.exists() &&
          directory.parent.path != directory.path) {
        directory = directory.parent;
      }
      await walk(Directory(await directory.resolveSymbolicLinks()));
    }
  }

  Future<void> _checkLocation(List<String> folders, {String? root}) async {
    if (!isWindows) return;
    final install = await _canonical(File(executable).parent);
    final updates = await _canonical(
      Directory('${Directory(fallbackProjects).parent.path}/updates'),
    );
    for (final path in [?root, ...folders]) {
      final target = await _canonical(Directory(path));
      final updaterStage = target
          .split('/')
          .any(
            (part) => RegExp(
              r'^(\.bhe-(update|failed)-|.+\.previous-)[0-9a-f]{32}$',
            ).hasMatch(part),
          );
      final coversInstall = path != root && install.startsWith('$target/');
      if (target == install ||
          target.startsWith('$install/') ||
          coversInstall ||
          target == updates ||
          target.startsWith('$updates/') ||
          updaterStage) {
        throw FileSystemException(
          'Folder belongs to the application or updater',
          path,
        );
      }
    }
  }

  // Resolve an existing ancestor too: a not-yet-created Projects/Temp can
  // otherwise bypass the check through a junction pointing into the app.
  Future<String> _canonical(Directory directory) async {
    final missing = <String>[];
    var ancestor = directory.absolute;
    while (!await ancestor.exists() && ancestor.parent.path != ancestor.path) {
      missing.add(
        ancestor.uri.pathSegments.where((part) => part.isNotEmpty).last,
      );
      ancestor = ancestor.parent;
    }
    final resolved = await ancestor.resolveSymbolicLinks();
    return [resolved, ...missing.reversed]
        .join('/')
        .replaceAll('\\', '/')
        .replaceAll(RegExp(r'/+'), '/')
        .replaceFirst(RegExp(r'/$'), '')
        .toLowerCase();
  }

  Future<void> _probe(String path, {bool recursive = true}) async {
    final directory = await Directory(path).create(recursive: recursive);
    final probe = await directory.createTemp('.bhe-write-');
    try {
      await File('${probe.path}/probe').writeAsString('BHE', flush: true);
    } finally {
      await probe.delete(recursive: true);
    }
  }
}
