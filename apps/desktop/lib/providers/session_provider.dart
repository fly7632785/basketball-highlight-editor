// lib/providers/session_provider.dart
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_log.dart';
import '../core/engine_client.dart';
import '../core/engine_session.dart';
import '../core/project_session.dart';

/// 单进程内共享的 EngineClient。Provider dispose 时关闭子进程。
final Provider<EngineClient> engineClientProvider = Provider<EngineClient>((
  ref,
) {
  final client = EngineClient(
    logFile: File(
      '${engineLogDirectory(Platform.environment)}${Platform.pathSeparator}engine.log',
    ),
  );
  ref.onDispose(client.dispose);
  return client;
});

/// 纯函数:解析 Engine 运行根目录。
///
/// 从 app.dart:_findRuntimeRoot 抽出,接受 env 注入(不直接读
/// Platform.environment),便于测试候选解析分支。
String? findRuntimeRoot({
  required Map<String, String> env,
  required String resolvedExecutable,
  required String currentDir,
}) {
  final configured = env['BHE_REPO_ROOT'];
  final configuredRuntime = env['BHE_RUNTIME_ROOT'];
  final executable = File(resolvedExecutable);
  final appContents = executable.parent.parent;
  final candidates = <String>[
    if (configuredRuntime != null && configuredRuntime.isNotEmpty)
      configuredRuntime,
    if (configured != null && configured.isNotEmpty) configured,
    _joinPath(appContents.path, 'Resources/runtime'),
    // Windows 发布包:exe 同级的 runtime 目录(build_windows_release.ps1)。
    '${executable.parent.path}/runtime',
  ];

  var executableDirectory = executable.parent;
  for (var depth = 0; depth <= 10; depth++) {
    candidates.add(executableDirectory.path);
    final parent = executableDirectory.parent;
    if (parent.path == executableDirectory.path) break;
    executableDirectory = parent;
  }

  var directory = Directory(currentDir);
  for (var depth = 0; depth <= 6; depth++) {
    candidates.add(directory.path);
    final parent = directory.parent;
    if (parent.path == directory.path) break;
    directory = parent;
  }

  for (final path in candidates) {
    if (Directory(_joinPath(path, 'engine/python')).existsSync()) return path;
  }
  return null;
}

String _joinPath(String base, String child) {
  if (base.endsWith('/') || base.endsWith('\\')) return '$base$child';
  return '$base/$child';
}

/// 纯函数:解析 Python 可执行文件路径。
///
/// 从 app.dart:_findPython 抽出,接受 env 注入,便于测试候选与 fallback 分支。
String findPython(String runtimeRoot, {required Map<String, String> env}) {
  final configured = env['BHE_PYTHON'];
  final windows = Platform.isWindows;
  final candidates = <String>[
    if (configured != null && configured.isNotEmpty) configured,
    if (windows) ...<String>[
      '$runtimeRoot/python/python.exe',
      '$runtimeRoot/.venv/Scripts/python.exe',
    ] else ...<String>[
      '$runtimeRoot/python/bin/python3',
      '$runtimeRoot/.venv/bin/python',
      '$runtimeRoot/.venv/bin/python3',
    ],
  ];
  for (final path in candidates) {
    if (File(path).existsSync() || !path.contains(Platform.pathSeparator)) {
      return path;
    }
  }
  if (env['BHE_ALLOW_SYSTEM_PYTHON'] == '1') {
    return windows ? 'python' : 'python3';
  }
  appLog(
    'warn',
    'engine',
    '未找到 Python 运行时。请设置 BHE_PYTHON，或把 Python 放入应用运行时目录。',
  );
  throw const SessionStateException(
    '缺少内置分析组件，请重新安装 BHE；仍不行请点「反馈」发给我们。',
  );
}

/// Engine 启动状态。
///
/// 迁移自 app.dart:_ensureEngine。`build()` 初值 loading,`ensure()`
/// 用 `AsyncValue.guard` 包裹原启动逻辑(findRuntimeRoot→findPython→
/// client.start→engine.hello),失败时 state 转为 AsyncError。
class EngineBootstrapNotifier extends Notifier<AsyncValue<bool>> {
  Future<void>? _ensureInFlight;
  bool _shuttingDownForUpdate = false;
  int _restartAttempts = 0;
  DateTime? _lastEngineExitAt;

  @override
  AsyncValue<bool> build() => const AsyncValue<bool>.loading();

  /// 等价 app.dart:_ensureEngine。已就绪时直接返回,否则重新跑启动流程。
  Future<void> ensure({
    String? runtimeRootOverride,
    String? pythonExecutableOverride,
  }) {
    if (_shuttingDownForUpdate) return Future<void>.value();
    final client = ref.read(engineClientProvider);
    if (state.valueOrNull == true && client.isRunning) {
      return Future<void>.value();
    }
    final current = _ensureInFlight;
    if (current != null) return current;
    final future = _ensure(
      runtimeRootOverride: runtimeRootOverride,
      pythonExecutableOverride: pythonExecutableOverride,
    );
    _ensureInFlight = future;
    return future.whenComplete(() {
      if (identical(_ensureInFlight, future)) _ensureInFlight = null;
    });
  }

  Future<void> shutdownForUpdate() async {
    _shuttingDownForUpdate = true;
    // A startup/restart already in flight must finish before disposing it.
    await _ensureInFlight;
    await ref.read(engineClientProvider).dispose();
  }

  Future<void> resumeAfterUpdateFailure({
    String? runtimeRootOverride,
    String? pythonExecutableOverride,
  }) {
    _shuttingDownForUpdate = false;
    return ensure(
      runtimeRootOverride: runtimeRootOverride,
      pythonExecutableOverride: pythonExecutableOverride,
    );
  }

  Future<void> _ensure({
    String? runtimeRootOverride,
    String? pythonExecutableOverride,
  }) async {
    final client = ref.read(engineClientProvider);
    client.onUnexpectedExit = _handleUnexpectedExit;
    state = const AsyncValue<bool>.loading();
    state = await AsyncValue.guard(() async {
      final env = Platform.environment;
      final runtimeRoot = runtimeRootOverride ??
          findRuntimeRoot(
            env: env,
            resolvedExecutable: Platform.resolvedExecutable,
            currentDir: Directory.current.path,
          );
      if (runtimeRoot == null) {
        appLog(
          'warn',
          'engine',
          '未找到本地 Engine 运行目录。开发环境请从项目根目录启动，正式版本请先完成运行时打包。',
        );
        throw const SessionStateException(
          '缺少内置分析组件，请重新安装 BHE；仍不行请点「反馈」发给我们。',
        );
      }
      final pythonPath = pythonExecutableOverride ??
          findPython(runtimeRoot, env: env);
      final runtimeBin = Directory('$runtimeRoot/bin').existsSync()
          ? '$runtimeRoot/bin'
          : null;
      await client.start(
        workingDirectory: runtimeRoot,
        enginePythonPath: '$runtimeRoot/engine/python',
        pythonExecutable: pythonPath,
        extraPath: runtimeBin,
      );
      await EngineSession(client).hello();
      appLog('info', 'engine', 'Engine 就绪 python=$pythonPath');
      _restartAttempts = 0;
      return true;
    });
    if (state.hasError) client.log('startup failed: ${state.error}');
  }

  /// 引擎意外退出时自动重启,带次数上限避免崩溃循环。
  ///
  /// 死因证据(exitCode + stderr)已由 EngineClient 写入 engine.log。
  ///
  /// 上限按时间窗口计:距上次意外退出超过 10 分钟视为新一轮,计数
  /// 重置,避免长会话中偶发崩溃累计到上限后不再自愈。
  void _handleUnexpectedExit(int exitCode, String stderrTail) {
    if (_shuttingDownForUpdate) return;
    final now = DateTime.now();
    final lastExit = _lastEngineExitAt;
    if (lastExit != null &&
        now.difference(lastExit) > const Duration(minutes: 10)) {
      _restartAttempts = 0;
    }
    _lastEngineExitAt = now;
    _restartAttempts++;
    appLog(
      _restartAttempts > 5 ? 'error' : 'warn',
      'engine',
      'Engine 意外退出 exitCode=$exitCode 第 $_restartAttempts 次'
          '${_restartAttempts > 5 ? '，不再自动重启' : '，1 秒后重启'}；stderr 尾部: $stderrTail',
    );
    if (_restartAttempts > 5) return;
    Future<void>.delayed(const Duration(seconds: 1), ensure);
  }

  void markUnavailable(Object error, [StackTrace? stackTrace]) {
    state = AsyncValue<bool>.error(error, stackTrace ?? StackTrace.current);
  }
}

final NotifierProvider<EngineBootstrapNotifier, AsyncValue<bool>>
engineBootstrapProvider =
    NotifierProvider<EngineBootstrapNotifier, AsyncValue<bool>>(
      EngineBootstrapNotifier.new,
    );
