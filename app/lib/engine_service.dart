/// 引擎服务（ISSUE-019，Phase 11 重构）：在 App 内常驻一个 pi --mode rpc 子进程。
///
/// 职责（重构后仅保留核心三项）：
/// 1. 进程生命周期（启动/停止/崩溃检测 + 前台 Service 联动）
/// 2. JSONL 帧拆装（按 \n 切、剥 \r）
/// 3. 命令 id ↔ 响应关联、事件流广播
///
/// 会话管理拆到 SessionManager，设置/凭证拆到 SettingsManager。
/// 协议事实依据 docs/rpc-probe.md / ISSUE-006。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'context_stats.dart';
import 'engine_log.dart';
import 'engine_setup.dart';
import 'extension_ui.dart';
import 'engine_runtime_deps.dart';
import 'restart_policy.dart';
import 'workspace_manager.dart';

enum EngineStatus { stopped, starting, running, stopping, crashed }

class _RunGate {
  bool active = false, unknown = false, compacting = false;
  bool queued = false, abortUnconfirmed = false;
  int eventSeq = 0, activity = 0;
  final Set<Object> intents = {};
  final Set<Object> queuedIntents = {}, confirmedIntents = {};
  final Set<Object> ackedQueuedIntents = {};
  String? recoveryReason;
  final Map<int, SettledRecord> settled = {};
  _AbortWatch? abortWatch;
}

typedef EngineEventStamp = ({int seq, int generationId, int stopIntent});

class SettledRecord {
  SettledRecord(this.seq, this.generationId, this.stopIntent, this.activity,
      Set<Object> candidates, Set<Object> consumers, Set<Object> confirmed, this.queued)
      : candidates = Set.unmodifiable(candidates), waitingConsumers = {...consumers},
        confirmed = Set.unmodifiable(confirmed);
  final int seq, generationId, stopIntent, activity;
  final Set<Object> candidates, waitingConsumers;
  final Set<Object> confirmed;
  final bool queued;
  Timer? ackTimer;
}

class _AbortWatch {
  _AbortWatch(this.generation, this.activity, this.awaitingStart);
  final EngineGeneration generation;
  int activity;
  bool awaitingStart;
  Timer? total, afterResponse;
  void cancel() { total?.cancel(); afterResponse?.cancel(); }
}

class RpcException implements Exception {
  const RpcException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The frame was rejected before stdin accepted any bytes. Other errors do not
/// prove that the engine did not execute the request.
class RpcNotWrittenException extends RpcException {
  const RpcNotWrittenException(super.message);
}

class EngineService {
  EngineService({this.launcher = const EngineProcessLauncher(),
    this.startupIo = const EngineStartupIo(), this.platform = const EnginePlatform(),
    this.marker = const EngineActiveMarker(), this.scheduler = const EngineScheduler()});
  static final EngineService instance = EngineService();
  final EngineProcessLauncher launcher;
  final EngineStartupIo startupIo;
  final EnginePlatform platform;
  final EngineActiveMarker marker;
  final EngineScheduler scheduler;

  EngineGeneration? _current;
  Process? get _proc => _current?.process;
  Future<void> _lane = Future<void>.value();
  Future<void> _effects = Future<void>.value();
  Future<void> _markerEffects = Future<void>.value();
  Future<void>? _stopping;
  final _preparations = <Future<void>>{};
  final _spawns = <Future<void>>{};
  final _orphans = <EngineGeneration>{};
  _StartAttempt? _attempt;
  Future<Directory>? _resumeSupport;
  int _stopIntent = 0, _generationSequence = 0;
  Timer? _restartTimer;
  final availabilityVersion = ValueNotifier<int>(0);
  final runBarrierVersion = ValueNotifier<int>(0);
  final Expando<_RunGate> _runGates = Expando<_RunGate>();
  final Set<Object> _consumers = {};
  bool _explicitNoConsumers = true;
  String? _recoveryFailure;
  _RunGate _gate(EngineGeneration g) => _runGates[g] ??= _RunGate();
  bool get hasRunBarrier {
    if (_recoveryFailure != null) return true;
    final g = _current;
    if (g == null) return false;
    final state = _gate(g);
    return state.active || state.intents.isNotEmpty || state.unknown || state.compacting ||
        state.settled.isNotEmpty || state.queued || state.abortWatch != null || state.abortUnconfirmed;
  }
  bool get isDraining => _current != null && _gate(_current!).settled.isNotEmpty;
  bool get abortUnconfirmed => _current != null && _gate(_current!).abortUnconfirmed;
  bool get runUnknown => _recoveryFailure != null ||
      (_current != null && (_gate(_current!).unknown || abortUnconfirmed));
  String? get recoveryReason => _recoveryFailure ??
      (_current == null ? null : _gate(_current!).recoveryReason);
  void recordRecoveryFailure(String message) {
    _recoveryFailure = redactForUi(message);
    runBarrierVersion.value++;
  }
  void failRunConsumer(EngineEventStamp stamp, Object error) {
    final g = _current;
    if (g == null || stamp.generationId != g.generationId || stamp.stopIntent != _stopIntent) return;
    final gate = _gate(g);
    for (final record in gate.settled.values) { record.ackTimer?.cancel(); }
    gate.settled.clear();
    EngineLog.append(g.spec.supportPath, '[consumer failure] ${redactForUi(error)}');
    _markRunUnknown(g, '事件处理失败：${redactForUi(error)}');
  }
  void _markRunUnknown(EngineGeneration g, String reason) {
    final gate = _gate(g);
    gate.unknown = true; gate.recoveryReason = reason;
    _runChanged(g);
  }
  void _checkAckedQueue(EngineGeneration g) {
    final gate = _gate(g);
    gate.ackedQueuedIntents.removeWhere((id) => !gate.intents.contains(id));
    if (!gate.queued && gate.ackedQueuedIntents.isNotEmpty) {
      _markRunUnknown(g, '队列已空，但消息完成状态无法确认，请停止引擎');
    }
  }
  bool get activeRun => _current != null && _gate(_current!).active;
  bool get compactInFlight => _current != null && _gate(_current!).compacting;
  void _runChanged(EngineGeneration g) { if (_owns(g)) runBarrierVersion.value++; }
  ({int? generationId, int stopIntent, Object intent}) beginRunIntent({bool queued = false}) {
    final g = _current;
    if (g == null || !isRunning || !_publishes(g)) throw const RpcException('引擎未运行');
    final id = Object(); _gate(g).intents.add(id);
    if (queued) _gate(g).queuedIntents.add(id);
    _runChanged(g);
    return (generationId: g.generationId, stopIntent: _stopIntent, intent: id);
  }
  void finishRunIntent(({int? generationId, int stopIntent, Object intent}) token, {bool unknown = false}) {
    final g = _current;
    if (g == null || g.generationId != token.generationId || token.stopIntent != _stopIntent) return;
    final state = _gate(g);
    state.intents.remove(token.intent);
    state.queuedIntents.remove(token.intent); state.confirmedIntents.remove(token.intent);
    state.ackedQueuedIntents.remove(token.intent);
    if (unknown) state.unknown = true;
    _runChanged(g);
  }
  void confirmRunIntent(({int? generationId, int stopIntent, Object intent}) token,
      Object? disposition) {
    final g = _current;
    if (g == null || g.generationId != token.generationId || token.stopIntent != _stopIntent) return;
    if (disposition == 'queued') _gate(g).confirmedIntents.add(token.intent);
  }

  Object attachConsumer() {
    final consumer = Object(); _consumers.add(consumer); _explicitNoConsumers = false;
    return consumer;
  }
  void detachConsumer(Object consumer) {
    if (!_consumers.remove(consumer)) return;
    _explicitNoConsumers = _consumers.isEmpty;
    final g = _current;
    if (g == null) return;
    for (final record in _gate(g).settled.values.toList()) {
      record.waitingConsumers.remove(consumer);
      if (record.waitingConsumers.isEmpty) _completeSettled(g, record);
    }
    _runChanged(g);
  }
  void ackSettled(int seq, int generationId, int stopIntent, {required Object consumer}) {
    final g = _current;
    if (g == null || g.generationId != generationId || stopIntent != _stopIntent) return;
    final record = _gate(g).settled[seq];
    if (record == null || !record.waitingConsumers.remove(consumer)) return;
    if (record.waitingConsumers.isEmpty) _completeSettled(g, record);
    _runChanged(g);
  }
  void _completeSettled(EngineGeneration g, SettledRecord record) {
    final gate = _gate(g);
    if (!identical(gate.settled.remove(record.seq), record)) return;
    record.ackTimer?.cancel();
    for (final id in record.candidates) {
      if (gate.queuedIntents.contains(id) &&
          (gate.queued || record.queued || !record.confirmed.contains(id))) {
        gate.ackedQueuedIntents.add(id);
        continue;
      }
      gate.intents.remove(id); gate.queuedIntents.remove(id); gate.confirmedIntents.remove(id);
      gate.ackedQueuedIntents.remove(id);
    }
    final watch = gate.abortWatch;
    if (watch != null && watch.activity == record.activity) {
      watch.cancel(); gate.abortWatch = null; gate.abortUnconfirmed = false;
    }
    _checkAckedQueue(g);
  }
  Object beginAbortWatchdog() {
    final g = _current!;
    final gate = _gate(g);
    gate.abortWatch?.cancel();
    final watch = _AbortWatch(g, gate.activity,
        !gate.active && gate.settled.isEmpty && gate.intents.isNotEmpty);
    gate.abortWatch = watch;
    watch.total = scheduler.timer(const Duration(seconds: 10), () => _abortTimedOut(watch));
    return watch;
  }
  void finishAbortRequest(Object token, {required bool success, bool unknown = false}) {
    final watch = token as _AbortWatch;
    final g = watch.generation;
    final gate = _gate(g);
    if (!_publishes(g) || !identical(gate.abortWatch, watch)) return;
    if (success) {
      watch.afterResponse = scheduler.timer(const Duration(seconds: 3), () => _abortTimedOut(watch));
    } else {
      watch.cancel(); gate.abortWatch = null;
      if (unknown) gate.unknown = true;
      _runChanged(g);
    }
  }
  void _abortTimedOut(_AbortWatch watch) {
    final g = watch.generation;
    if (!_publishes(g) || !identical(_gate(g).abortWatch, watch)) return;
    watch.cancel(); _gate(g).abortUnconfirmed = true; _gate(g).unknown = true; _runChanged(g);
  }
  void _clearRunState(EngineGeneration g) {
    final gate = _gate(g);
    gate.abortWatch?.cancel(); gate.abortWatch = null;
    gate.active = false; gate.unknown = false; gate.compacting = false;
    gate.queued = false; gate.abortUnconfirmed = false;
    for (final record in gate.settled.values) { record.ackTimer?.cancel(); }
    gate.ackedQueuedIntents.clear(); gate.recoveryReason = null;
    gate.intents.clear(); gate.queuedIntents.clear(); gate.confirmedIntents.clear(); gate.settled.clear();
    _runChanged(g);
  }
  ({int? generationId, int stopIntent}) beginCompact() {
    final g = _current;
    if (g == null || !isRunning || hasRunBarrier) throw const RpcException('请先停止生成');
    _gate(g).compacting = true; _runChanged(g); return sessionToken;
  }
  void finishCompact(({int? generationId, int stopIntent}) token, {bool unknown = false}) {
    final g = _current;
    if (g == null || g.generationId != token.generationId || token.stopIntent != _stopIntent) return;
    if (unknown) {
      _gate(g).unknown = true;
    } else {
      _gate(g).compacting = false;
    }
    _runChanged(g);
  }
  final cleanupError = ValueNotifier<String?>(null);
  final foregroundError = ValueNotifier<String?>(null);
  final markerError = ValueNotifier<String?>(null);
  bool get isBusy => status.value == EngineStatus.starting ||
      status.value == EngineStatus.stopping || _stopping != null;
  bool get canStart => !isBusy && !isRunning && _preparations.isEmpty &&
      _spawns.isEmpty && _orphans.isEmpty;
  LaunchSpec? get currentLaunchSpec => _current?.spec;
  int _sessionCancellationEpoch = 0;
  int get sessionCancellationEpoch => _sessionCancellationEpoch;
  ({int? generationId, int stopIntent}) get sessionToken =>
      (generationId: _current?.generationId, stopIntent: _stopIntent);

  // S may await L; L never calls back into the session lane.
  Future<void> waitForLifecycle(int stopIntent) => _enqueue(() async {
    if (stopIntent != _stopIntent || status.value == EngineStatus.stopping) {
      throw const RpcException('会话操作已被停止或重启取消');
    }
  });

  Future<void>? _workspaceSave;
  Future<void> saveWorkspace(String path, Future<void> Function() persist) {
    if (_workspaceSave != null) {
      return Future.error(const RpcException('工作区保存尚未完成'));
    }
    final work = Future<void>.sync(persist).then((_) { cwdOverride = path; });
    _workspaceSave = work;
    work.then<void>((_) { if (identical(_workspaceSave, work)) _workspaceSave = null; },
        onError: (Object _, StackTrace _) {
          if (identical(_workspaceSave, work)) _workspaceSave = null;
        });
    return _bounded(work, const Duration(seconds: 1));
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final result = _lane.then((_) => action());
    _lane = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  bool _owns(EngineGeneration g) => identical(_current, g);
  bool _publishes(EngineGeneration g) => _owns(g) && g.spec.stopIntent == _stopIntent;

  Future<T> _bounded<T>(Future<T> work, Duration duration) {
    final result = Completer<T>();
    final timer = scheduler.timer(duration.isNegative ? Duration.zero : duration, () {
      if (!result.isCompleted) result.completeError(const RpcException('清理未完成：等待超时'));
    });
    work.then((value) {
      if (!result.isCompleted) result.complete(value);
      timer.cancel();
    }, onError: (Object error, StackTrace stack) {
      if (!result.isCompleted) result.completeError(error, stack);
      timer.cancel();
    });
    return result.future;
  }

  Duration _remaining(DateTime deadline) => deadline.difference(scheduler.now());

  Future<T> _prepare<T>(_StartAttempt attempt, Future<T> work) async {
    attempt.check(_stopIntent);
    late final Future<void> tracked;
    tracked = work.then<void>((_) {}, onError: (Object _, StackTrace _) {})
        .whenComplete(() { _preparations.remove(tracked); availabilityVersion.value++; });
    _preparations.add(tracked);
    final value = await Future.any<T>([work,
      attempt.cancelled.future.then<T>((_) => throw const RpcException('启动已取消'))]);
    attempt.check(_stopIntent);
    return value;
  }

  Future<void> _effect(Future<void> Function() action, {bool markerOnly = false}) {
    final result = (markerOnly ? _markerEffects : _effects).then((_) => action());
    final settled = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    if (markerOnly) { _markerEffects = settled; } else { _effects = settled; }
    return result;
  }

  String? _nodeBin, _cliPath, _home, _libs, _cwd, _supportPath;
  // ISSUE-031：崩溃自愈状态。
  // _userStopped：用户主动停止 → 退出回调不再自动重启；
  // _restartAttempts：本轮崩溃系列已重启次数（上限 3）。
  // 注意 _restartAttempts 只在用户显式 start()/stop() 时归零——
  // 如果在自动重启成功时归零，"启动成功→立刻又崩"会无限循环烧电。
  bool _userStopped = false;
  bool appForeground = true;
  bool pendingForegroundResume = false;
  String? _foregroundResumeCwd;

  void _deferForegroundResume(String? cwd) {
    _restartTimer?.cancel();
    pendingForegroundResume = true;
    _foregroundResumeCwd = cwd;
    status.value = EngineStatus.crashed;
    lastError.value = '后台中断，回到应用后恢复';
  }

  Future<void> setAppForeground(bool foreground) async {
    appForeground = foreground;
    if (!foreground) {
      if (!_userStopped && status.value == EngineStatus.crashed) {
        _deferForegroundResume(_foregroundResumeCwd ?? _cwd);
      }
      return;
    }
    if (pendingForegroundResume && !_userStopped) await autoResumeIfNeeded();
  }
  int _restartAttempts = 0;

  /// 工作目录覆盖（ISSUE-029）：由 WorkspaceManager 在启动前写入。
  ///
  /// 为什么用「外部写入的字段」而不是让 EngineService 去 import WorkspaceManager：
  /// WorkspaceManager 需要调用本类的 rpc/stop/start，反向 import 会形成循环依赖。
  /// 让本类只暴露一个可写字段，依赖方向保持单向。
  String? cwdOverride;
  int _seq = 0;
  final _events = StreamController<Map<String, dynamic>>.broadcast();
  final stdoutBuf = StringBuffer(); // 非 JSON 行保底（报错可见）

  final ValueNotifier<EngineStatus> status =
      ValueNotifier(EngineStatus.stopped);
  final ValueNotifier<String?> lastError = ValueNotifier(null);

  /// ISSUE-031：本轮崩溃系列已自动重启的次数（引擎页展示「已自动重启 N 次」）。
  final ValueNotifier<int> autoRestartCount = ValueNotifier(0);

  /// ISSUE-056（D14/E17）：`get_commands` 缓存。piCommands 为原始 data.commands 列表；
  /// commandsVersion 在每次刷新后 +1，供 UI（引擎页可见性卡 / `/` 补全）监听。
  List<Map<String, dynamic>> piCommands = const [];
  final ValueNotifier<int> commandsVersion = ValueNotifier(0);

  /// 拉取并缓存 pi 侧命令表（extension/prompt/skill 三类来源）。失败静默：
  /// 引擎未跑/超时不该把 UI 打挂，保持旧缓存即可。
  Future<void> refreshCommands() async {
    final g = _current;
    if (g == null || !_publishes(g) || !g.acceptingRpc) return;
    try {
      final r = await _rpc(g, {'type': 'get_commands'}, const Duration(seconds: 10));
      if (!_publishes(g) || !g.acceptingRpc) return;
      piCommands = ((r['data'] as Map?)?['commands'] as List?)
          ?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? const [];
      commandsVersion.value++;
    } catch (_) {}
  }

  bool get isRunning => status.value == EngineStatus.running && (_current?.acceptingRpc ?? false);
  Stream<Map<String, dynamic>> get events => _events.stream;

  /// ISSUE-022：资产是否已安装（引擎页据此决定「启动引擎」是否可点）。
  /// 结果缓存在 assetsReady，供 build 同步读取，避免每帧都碰磁盘。
  final ValueNotifier<bool?> assetsReady = ValueNotifier(null);

  /// ISSUE-032：资产版本与 APK 内 manifest 不一致 → 需重装（引擎页据此换文案
  /// 并让「安装引擎资产」走 force 重装）。
  final ValueNotifier<bool> assetsNeedsUpdate = ValueNotifier(false);

  /// ISSUE-073（D-C）：marker 里记录的资产版本（**设备已装**的实际值）。
  /// 提示条要同时给出「设备已装」与「内嵌期望」两个数，才不会把期望值说成设备值。
  final ValueNotifier<int?> assetsMarkerVersion = ValueNotifier(null);

  /// 刷新资产状态并写入 assetsReady（null = 尚未探测）。
  Future<bool> refreshAssetsReady() async {
    try {
      final s = await EngineSetup.assetsStatus();
      assetsReady.value = s.installed;
      assetsNeedsUpdate.value = s.needsUpdate;
      assetsMarkerVersion.value = s.markerVersion;
      return s.installed;
    } catch (_) {
      assetsReady.value = false;
      assetsNeedsUpdate.value = false;
      assetsMarkerVersion.value = null;
      return false;
    }
  }

  /// ISSUE-073（D-C）：**运行态**重算资产版本状态（回前台对账用）。
  ///
  /// 与 [refreshAssetsReady] 的唯一区别：**不改 assetsReady**。原因是引擎页
  /// `actions()` 只看 `ready == false` 就把整行按钮换成「重装引擎资产」——
  /// 引擎正在跑时若把 ready 置 false，「停止引擎 / 强制重启」会一起消失，
  /// 用户被锁在一个跑着的引擎里（提示条那句"停止引擎后重装"也就无从执行）。
  /// 所以运行态只刷新「过期提示条」相关状态：引擎照跑、按钮照旧，
  /// 「引擎运行中 + 资产过期」是可共存状态。
  /// 失败静默：对账路径不允许因为磁盘/资产探测异常抛给调用方。
  Future<void> refreshAssetsStaleness() async {
    try {
      final s = await EngineSetup.assetsStatus();
      assetsNeedsUpdate.value = s.needsUpdate;
      assetsMarkerVersion.value = s.markerVersion;
    } catch (_) {}
  }

  /// 前台 Service 控制通道：防止 HyperOS 3.0 后台杀进程。
  /// 为什么用 MethodChannel 而不是 dart:io：前台 Service 是 Android 系统级概念，
  /// 必须通过原生 API 创建，Dart 侧只能通过 MethodChannel 触发。
  static const _fgChannel = MethodChannel('pipocket/engine_fg');

  /// ISSUE-050：进程被杀后的恢复标记文件（写在 support 目录）。
  /// 引擎成功启动时写入、用户显式停止时删除；App 启动时若标记存在且引擎未运行
  /// → 自动拉起。为什么用文件而不是内存标志：ColorOS 会连进程一起杀
  /// （2026-09-23 O3 实测切后台 26 秒），Dart 侧任何内存状态都不复存在。
  static const _activeMarker = 'engine_active';

  /// ISSUE-050：App 启动时调用——上次引擎在运行中被系统杀进程 → 自动恢复。
  /// 返回是否真的发起了恢复；资产未装/无标记/已在运行都返回 false。
  Future<bool> autoResumeIfNeeded() async {
    final intent = _stopIntent;
    Future<Directory>? lookup;
    var supportKnown = false;
    try {
      lookup = startupIo.supportDir();
      _resumeSupport = lookup;
      final support = await lookup;
      supportKnown = true;
      if (intent != _stopIntent || _userStopped) return false;
      final marker = File('${support.path}/$_activeMarker');
      if (!marker.existsSync()) return false;
      if (!canStart) return false;
      if (!appForeground) {
        _deferForegroundResume(_foregroundResumeCwd ?? _cwd);
        return false;
      }
      await start(userInitiated: false);
      return true;
    } catch (error) {
      if (intent == _stopIntent) {
        pendingForegroundResume = false;
        if (!supportKnown) markerError.value = '恢复标记路径未知：support 查询失败';
        lastError.value = '自动恢复失败，请手动启动：$error';
      }
      return false;
    } finally {
      if (identical(_resumeSupport, lookup)) _resumeSupport = null;
    }
  }

  /// ISSUE-050：电池优化豁免状态（引擎页「后台保活」卡）。
  Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      return await _fgChannel.invokeMethod<bool>('isIgnoringBatteryOptimizations') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 打开系统「电池优化」列表页，由用户手动把本 App 设为不限制
  /// （上架合规：不再使用需要受限权限的直达豁免对话框）。
  Future<bool> requestIgnoreBatteryOptimizations() async {
    try {
      return await _fgChannel.invokeMethod<bool>('requestIgnoreBatteryOptimizations') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// ISSUE-049 / D5：写 bash 工具的 `BASH_ENV` 引导脚本，把内嵌 node 暴露出去。
  ///
  /// 背景（ISSUE-049 真机实测）：bash 工具环境里 `node: command not found`，
  /// 依赖 node 的 skill 工具链在设备上只能走 LLM fallback。
  /// pi 的 bash 工具是 `spawn(shell, ['-c', cmd], { env: {...process.env, PATH} })`
  /// （`pi-apk/dist/utils/shell.js` 的 `getShellEnv` + `tools/bash.js` 的 spawn），
  /// 而 `bash -c` 是**非交互** shell → 会 source `$BASH_ENV`：
  /// 所以引擎 env 里注入 BASH_ENV 就够，不改 pi 一行代码。
  ///
  /// 为什么定义**函数**而不是放一个名为 `node` 的 PATH 垫片脚本：
  /// App 私有目录里的文件会被 SELinux 拒 exec（ISSUE-048 的 NO-GO 教训），
  /// 而 shell 函数不需要 exec 任何私有文件，只用 nativeLibraryDir 里那个
  /// 本来就可执行的 `libnode.so`。
  ///
  /// 已知边界（如实）：只对 bash（含 BASH_ENV 的嵌套 bash）生效；
  /// skill 若用 `sh -c node …` 或 Python subprocess 直接 execve("node") 仍找不到。
  String _writeBashEnv(String supportPath) {
    final f = File('$supportPath/bash_env.sh');
    f.writeAsStringSync(r'''
# PiPocket 自动生成（每次启动引擎覆写，手改无效）：把内嵌 node 暴露给 bash 工具。
# 对应 ISSUE-049 / D5；$PIPOCKET_NODE_BIN 由引擎 env 注入（nativeLibraryDir/libnode.so）。
if [ -n "${PIPOCKET_NODE_BIN:-}" ] && [ -x "$PIPOCKET_NODE_BIN" ]; then
  node() { "$PIPOCKET_NODE_BIN" "$@"; }
  export -f node 2>/dev/null || true
fi
''', flush: true);
    return f.path;
  }

  /// 「后台/异步子代理」修复（2026-10-11，探针实测结论）：把内嵌 node 以**符号链接**形式
  /// 暴露成 PATH 里的 `node`。
  ///
  /// 为什么必须做（FACT，引擎进程内探针）：pi-subagents 的 async 路径是
  /// `spawn('node', [jitiCli, runner, …])`（`src/shared/node-executable.js:16-20`：
  /// 只有 `process.execPath` 的**文件名**是 node/nodejs 时才用它，否则回退字面量 `"node"` 走 PATH）。
  /// 设备上 `process.execPath = nativeLibraryDir/libnode.so` ⇒ 回退成 `"node"` ⇒ **EACCES**（PATH 里没有 node）。
  ///
  /// 为什么是符号链接而不是拷贝（FACT，同一探针）：App 私有目录（`app_data_file`）被 SELinux 拒 exec
  /// —— 拷贝 libnode.so 到私有目录再 exec = `EACCES`；而**符号链接的目标仍是 APK 的 native lib 目录**
  /// （本就可执行），exec 走目标 inode 的标签 ⇒ 实测 `node -e` / `node <script.js>` 均成功。
  ///
  /// 与 [`_writeBashEnv`] 的关系：那个是 bash 内生效的**函数**垫片（只覆盖 shell）；
  /// 本符号链接覆盖**不经 shell 的 spawn**（子代理 runner 正是这种）。
  String _ensureNodeShim(String supportPath, String nativeDir) {
    final binDir = Directory('$supportPath/bin')..createSync(recursive: true);
    final target = '$nativeDir/libnode.so';
    for (final name in const ['node', 'nodejs']) {
      final linkPath = '${binDir.path}/$name';
      try {
        final link = Link(linkPath);
        if (link.existsSync()) {
          // 目标会随 App 升级换目录（APK 路径含哈希）⇒ 目标不一致就重建。
          String? cur;
          try {
            cur = link.targetSync();
          } catch (_) {}
          if (cur == target) continue;
          link.deleteSync();
        } else if (FileSystemEntity.typeSync(linkPath) !=
            FileSystemEntityType.notFound) {
          File(linkPath).deleteSync(); // 历史遗留的普通文件（早期拷贝方案）占位
        }
        link.createSync(target);
      } catch (_) {
        // 失败不阻断启动：异步委派会退化为「不可用」，其余能力不受影响。
      }
    }
    return binDir.path;
  }

  /// 启动 pi（幂等：已运行则直接返回）。
  /// 成功后自动拉起前台 Service，在通知栏显示"Pi 引擎运行中"，
  /// 告知系统不要杀这个进程。
  ///
  /// [userInitiated]：用户点按钮 → true（重置崩溃重启计数）；
  /// 崩溃自愈调用 → false（保留计数，防止 crash loop 无限烧电）。
  Future<void> start({bool userInitiated = true}) {
    final intent = _stopIntent;
    final cwd = !userInitiated && pendingForegroundResume
        ? _foregroundResumeCwd : cwdOverride;
    final saving = _workspaceSave;
    return _enqueue(() async {
      if (saving != null) await _bounded(saving, const Duration(seconds: 1));
      await _startInternal(intent, saving == null ? cwd : cwdOverride, userInitiated);
    });
  }

  Future<void> _startInternal(int intent, String? cwd, bool userInitiated) async {
    final saving = _workspaceSave;
    if (saving != null) {
      await _bounded(saving, const Duration(seconds: 1));
    }
    if (intent != _stopIntent) throw const RpcException('启动已取消');
    if (isRunning) return;
    if (!userInitiated && !appForeground) {
      _deferForegroundResume(cwd);
      return;
    }
    if (status.value == EngineStatus.stopping || _preparations.isNotEmpty ||
        _spawns.isNotEmpty || _orphans.isNotEmpty) {
      throw const RpcException('清理未完成，请等待或显式强制复位');
    }
    final attempt = _StartAttempt(intent);
    _attempt = attempt;
    if (userInitiated) {
      _userStopped = false;
      _restartAttempts = 0;
      autoRestartCount.value = 0;
      _restartTimer?.cancel();
    }
    status.value = EngineStatus.starting;
    lastError.value = null;
    cleanupError.value = null;
    try {
      attempt.check(_stopIntent);
      final support = await _prepare(attempt, startupIo.supportDir());
      attempt.supportPath = support.path;
      final home = '${support.path}/pihome';
      final libs = '${support.path}/node_libs';
      final spawnCwd = cwd ?? support.path;
      if (!Directory(spawnCwd).existsSync()) {
        throw RpcException('工作目录不存在：$spawnCwd（请到「引擎」页重新选择）');
      }
      final nativeDir = await _prepare(attempt, _nativeLibDir());
      final nodeBin = File('$nativeDir/libnode.so');
      final cliPath = (await _prepare(attempt, startupIo.piCli())).path;
      if (!nodeBin.existsSync() || !File(cliPath).existsSync()) {
        throw const RpcException('引擎资产尚未安装：请先点下方「安装引擎资产」，完成后本按钮即可启动');
      }
      Directory(home).createSync(recursive: true);
      await _prepare(attempt, startupIo.ensureLibs());
      await _prepare(attempt, _ensureShellPath(nativeDir, home));
      final nodeShimDir = _ensureNodeShim(support.path, nativeDir);
      try { await _prepare(attempt, startupIo.extractNpm()); }
      catch (_) { attempt.check(_stopIntent); }
      await _prepare(attempt, _injectNpmCommand(nativeDir, home));
      final bashEnv = _writeBashEnv(support.path);
      final extra = await _prepare(attempt, _readEngineArgs(support.path));
      final extraArgs = <String>[
        ...?((extra['args'] as List?)?.map((e) => e.toString())),
        for (final e in ((extra['namedArgs'] as Map?) ?? const {}).entries)
          ...[e.key.toString(), e.value.toString()],
        for (final e in ((extra['extensions'] as List?) ?? const [])
            .map((e) => e.toString()))
          if (e.trim().isNotEmpty) ...['--extension', e.trim()],
      ];
      if (!extraArgs.contains('--no-approve') && !extraArgs.contains('--approve')) {
        extraArgs.insert(0, '--approve');
      }
      final spec = LaunchSpec(spawnCwd: spawnCwd, supportPath: support.path,
        home: home, libs: libs, nodeBin: nodeBin.path, cliPath: cliPath,
        engineArgs: [...extraArgs, '--mode', 'rpc'], stopIntent: intent,
        generationId: ++_generationSequence, env: {
          ...Platform.environment, 'LD_LIBRARY_PATH': libs, 'OPENSSL_CONF': '/dev/null',
          'HOME': support.path, 'PI_CODING_AGENT_DIR': home, 'BASH_ENV': bashEnv,
          'PIPOCKET_NODE_BIN': nodeBin.path,
          'PATH': '$nodeShimDir:${Platform.environment['PATH'] ?? ''}',
          for (final e in ((extra['env'] as Map?) ?? const {}).entries)
            e.key.toString(): e.value.toString(),
        });
      attempt.check(_stopIntent);
      if (!userInitiated && !appForeground) {
        _deferForegroundResume(cwd);
        return;
      }
      final spawn = launcher.start(spec.nodeBin, [spec.cliPath, ...spec.engineArgs],
          workingDirectory: spec.spawnCwd, environment: spec.env).then((process) {
        final g = EngineGeneration(spec, process, diagFrames: extra['diagCompactFrames'] == true);
        _bind(g);
        if (intent != _stopIntent || attempt.cancelled.isCompleted) {
          _orphans.add(g);
          g.process.kill(ProcessSignal.sigkill);
          // Keep ownership until confirmed cleanup, even if the caller stopped waiting.
          unawaited(_cleanup(g, scheduler.now().add(const Duration(seconds: 3)), force: true)
              .then<void>((_) { _orphans.remove(g); availabilityVersion.value++; }, onError: (Object _) {}));
          throw const RpcException('启动已取消');
        }
        return g;
      });
      late final Future<void> tracked;
      tracked = spawn.then<void>((_) {}, onError: (Object _, StackTrace _) {})
          .whenComplete(() { _spawns.remove(tracked); availabilityVersion.value++; });
      _spawns.add(tracked);
      final g = await Future.any<EngineGeneration>([spawn,
        attempt.cancelled.future.then<EngineGeneration>((_) => throw const RpcException('启动已取消'))]);
      attempt.check(_stopIntent);
      if (g.exitSeen) {
        _orphans.add(g);
        await _cleanup(g, scheduler.now().add(const Duration(seconds: 3)));
        _orphans.remove(g);
        throw RpcException('引擎在发布前已退出（code=${g.exitCode}）');
      }
      if (!userInitiated && !appForeground) {
        _orphans.add(g);
        await _cleanup(g, scheduler.now().add(const Duration(seconds: 3)));
        _orphans.remove(g);
        if (intent == _stopIntent) _deferForegroundResume(spec.spawnCwd);
        return;
      }
      final previous = _current;
      if (previous != null) _failPending(previous, const RpcException('引擎代际已切换'));
      _current = g;
      _home = spec.home; _libs = spec.libs; _cwd = spec.spawnCwd;
      _supportPath = spec.supportPath; _nodeBin = spec.nodeBin; _cliPath = spec.cliPath;
      EngineLog.startSection(_supportPath!, cwd: _cwd);
      stdoutBuf.writeln('[generation ${g.generationId}]');
      piCommands = const []; commandsVersion.value++;
      foregroundError.value = null; markerError.value = null;
      attempt.check(_stopIntent);
      g.acceptingRpc = true;
      status.value = EngineStatus.running;
      await _observeStartEffect(attempt, g, () async {
        if (!userInitiated && !appForeground) throw const RpcException('应用已退后台');
        await platform.startForeground();
      }, foregroundError, '保活不可用');
      if (!_publishes(g)) return;
      if (!userInitiated && foregroundError.value != null) {
        final reason = foregroundError.value!;
        pendingForegroundResume = false;
        _userStopped = true;
        _restartTimer?.cancel();
        await _stopInternal(intent, spec.supportPath, scheduler.now().add(const Duration(seconds: 3)));
        if (intent == _stopIntent) {
          status.value = EngineStatus.crashed;
          lastError.value = '自动恢复失败，请手动启动：$reason';
        }
        throw RpcException(reason);
      }
      pendingForegroundResume = false;
      if (g.exitSeen) { await _finishExit(g); return; }
      await _observeStartEffect(attempt, g, () => marker.set(spec.supportPath, true), markerError, '标记保存失败', markerOnly: true);
      if (!_publishes(g)) return;
      if (g.exitSeen) { await _finishExit(g); return; }
      unawaited(platform.notificationPermission().catchError((Object _) {}));
      unawaited(refreshCommands());
    } catch (e) {
      if (intent == _stopIntent && !attempt.cancelled.isCompleted && status.value == EngineStatus.starting) {
        status.value = EngineStatus.crashed;
        lastError.value = e.toString();
      }
      rethrow;
    } finally {
      if (identical(_attempt, attempt)) _attempt = null;
    }
  }

  Future<void> _observeStartEffect(_StartAttempt attempt, EngineGeneration g,
      Future<void> Function() action, ValueNotifier<String?> warning, String label, {bool markerOnly = false}) async {
    if (!_publishes(g) || g.exitSeen) return;
    final work = _effect(() async {
      if (_publishes(g) && !g.exitSeen) await action();
    }, markerOnly: markerOnly);
    try {
      await Future.any<void>([_bounded(work, const Duration(seconds: 1)),
        attempt.cancelled.future.then<void>((_) => throw const RpcException('启动已取消'))]);
    } catch (e) {
      if (_publishes(g)) warning.value = '$label：$e';
    }
  }

  void _bind(EngineGeneration g) {
    // Observe asynchronous write failures immediately; close still reports them
    // to generation cleanup, where the confirmed exit determines their meaning.
    unawaited(g.process.stdin.done.then<void>((_) {}, onError: (Object _, StackTrace _) {
      if (_owns(g) && !g.exitSeen) {
        _gate(g).unknown = true; _runChanged(g);
      }
    }));
    g.stdoutSubscription = g.process.stdout
        .transform(const Utf8Decoder(allowMalformed: true)).transform(const LineSplitter())
        .listen((line) => _onLine(g, line), onDone: () {
          if (!g.stdoutDone.isCompleted) g.stdoutDone.complete();
        }, onError: (Object e) {
          if (_publishes(g)) lastError.value = 'stdout: $e';
        });
    g.stderrSubscription = g.process.stderr
        .transform(const Utf8Decoder(allowMalformed: true)).transform(const LineSplitter())
        .listen((line) {
          if (!_publishes(g)) return;
          stdoutBuf.writeln('[stderr] $line');
          EngineLog.append(g.spec.supportPath, '[stderr] $line');
        }, onDone: () {
          if (!g.stderrDone.isCompleted) g.stderrDone.complete();
        }, onError: (Object e) {
          if (_publishes(g)) lastError.value = 'stderr: $e';
        });
    g.process.exitCode.then((code) {
      g.exitSeen = true; g.exitCode = code; g.acceptingRpc = false;
      _clearRunState(g);
      if (!g.exited.isCompleted) g.exited.complete();
      if (!_publishes(g)) return;
      status.value = EngineStatus.stopping;
      scheduleMicrotask(() {
        unawaited(_enqueue(() => _finishExit(g)).catchError((Object _) {}));
      });
    }, onError: (Object e) {
      if (_publishes(g)) { cleanupError.value = '无法确认退出：$e'; status.value = EngineStatus.stopping; }
    });
  }

  Future<void> _finishExit(EngineGeneration g) async {
    if (!_publishes(g)) return;
    try {
      await _cleanup(g, scheduler.now().add(const Duration(seconds: 3)));
      await _bounded(_effect(() => platform.stopForeground()), const Duration(seconds: 1));
      if (!_publishes(g)) return;
      EngineLog.endSection(g.spec.supportPath, '异常退出 code=${g.exitCode}');
      lastError.value = 'pi 进程退出（code=${g.exitCode}）';
      _current = null;
      status.value = EngineStatus.crashed;
      if (!_userStopped) _scheduleAutoRestart(g);
    } catch (e) {
      if (_publishes(g)) {
        _failPending(g, const RpcException('引擎清理未完成'));
        cleanupError.value = '$e'; status.value = EngineStatus.stopping;
      }
    }
  }

  /// ISSUE-031：崩溃自愈——指数退避重启。
  /// 计数不因重启成功而归零（否则"启动成功→立刻又崩"会无限循环），
  /// 只在用户显式 start/stop 时归零。
  /// 决策逻辑抽在 RestartPolicy（ISSUE-041，可被纯 dart 测试断言）。
  bool _restartEligible(EngineGeneration g) => g.spec.stopIntent == _stopIntent &&
      g.generationId == _generationSequence && (_current == null || _owns(g));

  void _scheduleAutoRestart(EngineGeneration g) {
    if (!_restartEligible(g) || _userStopped) return;
    if (!appForeground) { _deferForegroundResume(g.spec.spawnCwd); return; }
    extUi.cancelAll();
    _restartAttempts++;
    autoRestartCount.value = _restartAttempts;
    final delay = RestartPolicy.nextRestartDelay(
        wasRunning: true, userStopped: _userStopped, attemptsSoFar: _restartAttempts);
    if (delay == null) {
      lastError.value = 'pi 连续崩溃，已自动重试 3 次仍未恢复。请手动启动。';
      unawaited(_effect(() async {
        if (_restartEligible(g)) await marker.set(g.spec.supportPath, false);
      }, markerOnly: true).catchError((Object e) { if (_restartEligible(g)) markerError.value = '$e'; }));
      return;
    }
    _restartTimer?.cancel();
    _restartTimer = scheduler.timer(delay, () {
      scheduleMicrotask(() {
        if (!_restartEligible(g) || _userStopped) return;
        if (!appForeground) { _deferForegroundResume(g.spec.spawnCwd); return; }
        unawaited(_enqueue(() async {
          if (!_restartEligible(g) || _userStopped) return;
          await _startInternal(g.spec.stopIntent, g.spec.spawnCwd, false);
        }).catchError((Object _) {
          if (_restartEligible(g) && !_userStopped) _scheduleAutoRestart(g);
        }));
      });
    });
  }

  /// ISSUE-031：回前台对账。App 从后台回到前台时调用：
  /// ① 引擎在跑 → 发 get_state 验证响应性（进程死了的话 exitCode 回调
  ///    会负责置 crashed + 关通知，这里只管不把异常抛出去）；
  /// ② 无条件 touch 一次 status——ValueNotifier 赋同值也会通知监听者，
  ///    引擎页/聊天页据此刷新到当前真实状态（否则后台一小时回来看到的
  ///    还是离开时的快照）。
  ///
  /// ISSUE-073（D-C）：这里必须**重算**资产状态。此前 assetsNeedsUpdate 只在
  /// App 初始化时算过一次，回前台只做 get_state + touch status ⇒ 引擎跑着的时候
  /// 资产变旧永远不会被发现（真机上下文：marker 被降级后 dump 引擎页，
  /// 全页检索「资产已过期」hits=0）。重算只刷新提示条状态，不停引擎、不改
  /// 引擎状态（见 refreshAssetsStaleness）。
  Future<void> reconcile() async {
    await refreshAssetsStaleness();
    if (isRunning) {
      try {
        await rpc({'type': 'get_state'});
      } catch (_) {}
    }
    status.value = status.value;
  }

  Future<String> _nativeLibDir() async {
    return platform.nativeLibraryDir();
  }

  /// 读 App 侧引擎启动参数（SettingsManager 写入的 engine_args.json）。
  /// 读失败返回空，不阻塞启动。
  Future<Map<String, dynamic>> _readEngineArgs(String supportPath) async {
    try {
      final f = File('$supportPath/engine_args.json');
      if (!f.existsSync()) return {};
      return jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  // ── ISSUE-061 Phase-4：compact 诊断帧（默认关，别污染正常日志）────────────
  //
  // 原定义（phase-74 曾撤销、现经用户批准实现）：临时落 compact 请求/响应帧与
  // 时间戳，用来区分「请求已发出但没响应」与「请求根本没发出去」。
  // 开关：engine_args.json 的 `diagCompactFrames: true`（App 侧既有机制，
  // SettingsManager._writeEngineArgs 是写入方），**默认关**——不写这一条就
  // 完全退化成改动前的行为。

  /// 诊断开关（start() 时从 engine_args.json 读，重启引擎生效）。

  /// 落哪些**出**帧：compact 是主角；abort 一起落是因为 phase-84 的
  /// 「3 次 compact 在 3–5s 内被客户端中止」同样只剩日志空白、无法区分
  /// 中止来源，而这两类帧都只有一行，不构成噪音。
  static const _diagFrameTypes = {'compact', 'abort'};

  /// B16（2026-10-10，方案 A，用户「把平板继续做完」）：把诊断面扩到**对话级失败**。
  ///
  /// 原状：只有 compact/abort 两类请求会进 `diagSentAt` ⇒ 对话级失败（`prompt` 失败、
  /// `message_end(stopReason=error)`）在诊断包里**没有任何帧**，事后无法区分
  /// 「请求没发出 / 发出没答 / 答了是失败」。
  ///
  /// 取值刻意**只记失败帧**，避免把每次正常对话都写进日志（量级评估见交付记录）：
  /// - `prompt` 只**记时刻**（不落「→」行），失败响应到达时才有 `[diag ←] response`；
  /// - 任何 `success:false` 的响应都落一行（含 error 原文，走既有脱敏）；
  /// - `message_end` 且 `stopReason == 'error'` 落一行。
  static const _diagTrackPrompt = true;
  static const _diagFailureFrames = true;

  /// 诊断开启时：请求 id → 发出时刻（响应帧据此算 elapsedMs，即"时间差"）。
  /// 只在诊断开启时写入；引擎退出时随 _pending 一起清空。

  /// B16：请求 id → 命令类型（判断成功响应要不要落行：compact/abort 落，prompt 只在失败时落）。

  /// 诊断帧落盘（走既有引擎日志 + 既有脱敏）。永不抛异常。
  void _diagFrame(String dir, String type, {required EngineGeneration generation, String? frame, int? elapsedMs}) {
    if (!_publishes(generation)) return;
    final sp = generation.spec.supportPath;
    EngineLog.append(
        sp,
        EngineLog.diagFrameLine(
            dir: dir,
            at: DateTime.now(),
            type: type,
            frame: frame,
            elapsedMs: elapsedMs));
  }

  /// ISSUE-021：把内置 bash（jniLibs 的 libbash.so）写进 settings.json 的 shellPath。
  /// 安装路径含随构建变化的哈希段（~~hash==），因此**每次启动都刷新**为当前路径；
  /// 若用户显式配置了非 libbash 的自定义 shell 则尊重之。
  Future<void> _ensureShellPath(String nativeDir, String home) async {
    final f = File('$home/settings.json');
    Map<String, dynamic> conf = {};
    if (f.existsSync()) {
      try {
        conf =
            jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      } catch (_) {}
    }
    final cur = conf['shellPath'] as String?;
    if (cur != null && cur.isNotEmpty && !cur.endsWith('libbash.so')) return;
    conf['shellPath'] = '$nativeDir/libbash.so';
    await f.writeAsString(jsonEncode(conf), flush: true);
  }

  /// O8（ISSUE-064 C1 的出路）：把内置 npm 写进 settings.json 的 `npmCommand`。
  ///
  /// 为什么必须显式注入：pi 的 `getNpmCommand()` 默认返回裸 `npm`，而引擎沙盒的
  /// PATH 里没有任何 App 目录 → `spawn npm ENOENT`（真机实测）。沙盒里唯一可
  /// exec 的是 nativeLibraryDir 的 libnode.so，所以写成 argv 数组
  /// `[libnode.so, <support>/npm/bin/npm-cli.js]`。
  ///
  /// 刷新策略与 [_ensureShellPath] 一致：用户显式配过别的 npmCommand 就尊重之；
  /// npm 资产没装（入口不存在）时**不注入**——不能把 pi 引到一个不存在的路径上，
  /// 那只会把 ENOENT 从 "npm" 换成另一个更难读的 ENOENT。
  Future<void> _injectNpmCommand(String nativeDir, String home) async {
    final cli = (await startupIo.npmCli()).path;
    final f = File('$home/settings.json');
    Map<String, dynamic> conf = {};
    if (f.existsSync()) {
      try {
        conf = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      } catch (_) {}
    }
    // ISSUE-096（2026-10-10 B14 真机取证发现）：npm 入口不在（漏打 npm.tgz / npm 目录被清）时，
    // 原实现**直接 return**，于是 `settings.json` 里会留下一条指向**不存在文件**的陈旧 `npmCommand`
    // ⇒ pi 的 `npm:` 会 spawn 一个不存在的路径，而不是文档承诺的 `spawn npm ENOENT`（B14 §降级不变量）。
    // 修法：只清「**本 App 自己写过的**那一项」（末项以 npm-cli.js 结尾），用户自定义的命令不动。
    if (!File(cli).existsSync()) {
      final cur0 = conf['npmCommand'];
      final ours0 = cur0 is List && cur0.isNotEmpty && '${cur0.last}'.endsWith('npm-cli.js');
      if (ours0) {
        conf.remove('npmCommand');
        await f.writeAsString(jsonEncode(conf), flush: true);
      }
      return;
    }
    final cur = conf['npmCommand'];
    if (cur is List && cur.isNotEmpty && !'${cur.last}'.endsWith('npm-cli.js')) {
      return;
    }
    conf['npmCommand'] = ['$nativeDir/libnode.so', cli];
    await f.writeAsString(jsonEncode(conf), flush: true);
  }

  /// 严格按 \n 切帧、剥行尾 \r（rpc.md framing 要求）
  void _onLine(EngineGeneration g, String raw) {
    if (!_owns(g)) return;
    final diagFrames = g.diagFrames && _publishes(g);
    final diagSentAt = g.diagSentAt;
    final diagSentType = g.diagSentType;
    var line = raw;
    if (line.endsWith('\r')) line = line.substring(0, line.length - 1);
    if (line.isEmpty) return;
    late final Map<String, dynamic> obj;
    try {
      obj = jsonDecode(line) as Map<String, dynamic>;
    } catch (_) {
      if (!_publishes(g)) return;
      stdoutBuf.writeln(line);
      // ISSUE-034：非 JSON 行落盘 —— 引擎的报错/警告都在这里。
      // JSON 帧不落盘：体积大且内容已在会话文件里，落了只是噪音。
      final sp = _supportPath;
      if (sp != null) EngineLog.append(sp, line);
      return;
    }
    if (_publishes(g) && g.acceptingRpc) {
      final gate = _gate(g);
      gate.eventSeq++;
      if (obj['type'] == 'agent_start') {
        gate.active = true; gate.activity++;
        final watch = gate.abortWatch;
        if (watch != null && watch.awaitingStart) {
          watch.activity = gate.activity; watch.awaitingStart = false;
        }
        _runChanged(g);
      }
      if (obj['type'] == 'queue_update') {
        if (obj['steering'] is! List || obj['followUp'] is! List) {
          _markRunUnknown(g, '队列事件格式无法确认，请停止引擎');
        }
        gate.queued = (obj['steering'] is List && (obj['steering'] as List).isNotEmpty) ||
            (obj['followUp'] is List && (obj['followUp'] as List).isNotEmpty);
        _checkAckedQueue(g);
        _runChanged(g);
      }
      if (obj['type'] == 'agent_settled') {
        gate.active = false;
        final record = SettledRecord(gate.eventSeq, g.generationId, _stopIntent,
            gate.activity, gate.intents, _consumers, gate.confirmedIntents, gate.queued);
        gate.settled[record.seq] = record;
        record.ackTimer = scheduler.timer(const Duration(seconds: 2), () {
          if (!_publishes(g) || !identical(gate.settled[record.seq], record)) return;
          gate.settled.remove(record.seq);
          _markRunUnknown(g, '事件消费确认超时，请停止引擎');
        });
        if (_explicitNoConsumers) _completeSettled(g, record);
        _runChanged(g);
      }
    }
    if (obj['type'] == 'response' && obj['id'] != null) {
      final rid = obj['id'] as String;
      final pending = g.pending.remove(rid);
      pending?.timer?.cancel();
      if (pending != null && !pending.completer.isCompleted) pending.completer.complete(obj);
      // ISSUE-061 Phase-4：诊断开启时，compact/abort 的**响应帧**与时间差落盘。
      // 「有出帧行、没有对应的入帧行」= 请求发出去了但对端没答（provider stall /
      // 客户端中止都落在这一格，再用 elapsedMs 与 abort 行区分）。
      final sentAt = diagSentAt.remove(rid);
      final sentType = diagSentType.remove(rid) ?? '';
      if (diagFrames) {
        final failed = _diagFailureFrames && obj['success'] == false;
        // compact/abort：成功/失败都落（沿用既有口径）；prompt：**只落失败**（降噪）。
        final trackedOut = _diagFrameTypes.contains(sentType);
        if (failed || (sentAt != null && trackedOut)) {
          _diagFrame('←', 'response', generation: g,
              frame: line,
              elapsedMs: sentAt == null
                  ? null
                  : DateTime.now().difference(sentAt).inMilliseconds);
        }
      }
    } else if (!_publishes(g) || !g.acceptingRpc) {
      return;
    } else if (diagFrames &&
        _diagFailureFrames &&
        ((obj['type'] == 'message_end' && messageEndFailed(obj)) ||
            obj['type'] == 'error')) {
      // B16：对话级失败的第二类证据 —— 两种真实形态都落：
      // ① `message_end` 且 **`message.stopReason=error` / `message.errorMessage` 非空**
      //    （判据由纯函数 `messageEndFailed` 固化，与 chat_reducer 的 UI 口径逐字一致；
      //     首轮误读顶层 `stopReason` ⇒ 一条没落，见证据包 §15）；
      // ② pi 直接发的 `error` 事件帧。
      _diagFrame('←', '${obj['type']}', generation: g, frame: line);
    } else if (obj['type'] == 'extension_ui_request') {
      // ISSUE-056：扩展 UI 子协议不进 _events 广播 —— 对话框是引擎侧阻塞等待的，
      // 页面级订阅漏处理就会死锁；统一由 ExtensionUiBridge + 全局宿主应答。
      // 未知 method（handle 返回 null）只落盘不崩，兼容未来 pi 加新帧。
      final r = extUi.handle(obj);
      final sp = _supportPath;
      if (sp != null) {
        EngineLog.append(sp, r == null ? '[ext-ui unknown] $line' : '[ext-ui ${r.method}] $line');
      }
    } else {
      // ISSUE-061 Phase-4：pi 侧的 compaction 事件帧（如 compaction_start）也落，
      // 它是「pi 已经开始压缩」的独立事实，与"请求已发出"不是同一格。
      if (diagFrames && '${obj['type']}'.contains('compact')) {
        _diagFrame('←', '${obj['type']}', generation: g, frame: line);
      }
      _events.add({...obj, '_pipocket': (seq: _gate(g).eventSeq,
          generationId: g.generationId, stopIntent: g.spec.stopIntent)});
    }
  }

  /// ISSUE-056：扩展 UI 桥。service 层不碰 BuildContext，只解析与排队。
  final ExtensionUiBridge extUi = ExtensionUiBridge();
  Stream<ExtUiRequest> get extensionUi => extUi.stream;

  /// 回一帧 extension_ui_response。走独立 stdin 写入，**不能**套 rpc()：
  /// 我们回的是被请求的应答帧，pi 侧不会按我们的 id 回响应，套上只会等超时。
  Future<void> replyExtensionUi(String id, Map<String, dynamic> payload) async {
    final g = _current;
    if (g == null || !_publishes(g) || !g.acceptingRpc) return;
    final frame = extUi.reply(id, payload);
    if (frame == null) return; // 已被取消/重复应答：幂等丢弃
    final sp = _supportPath;
    final proc = _proc;
    if (sp != null) EngineLog.append(sp, '[ext-ui reply] ${jsonEncode(frame)}');
    if (proc == null) {
      return; // 进程已死：pending 已在 reply() 里清掉，无悬挂
    }
    try {
      proc.stdin.writeln(jsonEncode(frame));
    } catch (_) {} // exit 竞态下 stdin 可能刚关：吞掉，扩展侧由新进程接管
  }

  /// 发送 RPC 命令并等待其 response（prompt/steer 等命令响应快，事件走 events 流）。
  Future<Map<String, dynamic>> rpc(Map<String, dynamic> cmd,
      {Duration? timeout = const Duration(seconds: 30),
      ({int? generationId, int stopIntent})? expected}) async {
    if (expected != null && expected != sessionToken) {
      throw const RpcNotWrittenException('会话操作已被停止或重启取消');
    }
    final g = _current;
    if (g == null || !isRunning || !_publishes(g)) throw const RpcNotWrittenException('引擎未运行');
    return _rpc(g, cmd, timeout);
  }

  Future<Map<String, dynamic>> _rpc(EngineGeneration g, Map<String, dynamic> cmd, Duration? timeout) {
    if (!_publishes(g) || !g.acceptingRpc || g.exitSeen) {
      return Future.error(const RpcNotWrittenException('引擎未运行'));
    }
    final id = 'r${++_seq}';
    late final String frame;
    try { frame = jsonEncode({...cmd, 'id': id}); }
    catch (e, stack) { return Future.error(RpcNotWrittenException('$e'), stack); }
    final pending = EnginePending();
    g.pending[id] = pending;
    final diagFrames = g.diagFrames;
    final diagSentAt = g.diagSentAt;
    final diagSentType = g.diagSentType;
    if (diagFrames && _diagFrameTypes.contains('${cmd['type']}')) {
      diagSentAt[id] = DateTime.now();
      diagSentType[id] = '${cmd['type']}';
      _diagFrame('→', '${cmd['type']}', generation: g, frame: frame);
    } else if (diagFrames && _diagTrackPrompt && cmd['type'] == 'prompt') {
      diagSentAt[id] = DateTime.now();
      diagSentType[id] = 'prompt';
    }
    if (timeout != null) {
      pending.timer = scheduler.timer(timeout, () {
      if (identical(g.pending.remove(id), pending)) {
        g.diagSentAt.remove(id); g.diagSentType.remove(id);
        pending.completer.completeError(RpcException('命令超时: ${cmd['type']}'));
      }
      });
    }
    // One add avoids a partial frame if writeln's separate newline write fails.
    try { g.process.stdin.add(utf8.encode('$frame\n')); }
    catch (e, stack) {
      g.pending.remove(id); pending.timer?.cancel();
      g.diagSentAt.remove(id); g.diagSentType.remove(id);
      pending.completer.completeError(
          e is StateError ? RpcNotWrittenException('$e') : e, stack);
    }
    return pending.completer.future;
  }

  void _failPending(EngineGeneration g, RpcException error) {
    for (final pending in g.pending.values) {
      pending.timer?.cancel();
      if (!pending.completer.isCompleted) pending.completer.completeError(error);
    }
    g.pending.clear(); g.diagSentAt.clear(); g.diagSentType.clear();
  }

  /// `get_session_stats` 的上下文百分比（0~100）。
  ///
  /// pi 1.3.0 重新返回 `contextUsage`：键存在即权威（压缩后可能 `{tokens:null, percent:null}`
  /// ⇒ 返回 null，**不**回落累计 `tokens.total`）；仅旧引擎（无该键）才用
  /// `tokens.total / get_state.model.contextWindow` 折算。两者都取不到 ⇒ null。
  Future<double?> percentFromStats(Map<String, dynamic> stats,
      {({int? generationId, int stopIntent})? expected}) async {
    try {
      final cs = parseContextStats(stats);
      if (cs.present) return cs.percent;
      if (cs.tokens == null) return null;
      final st = await rpc({'type': 'get_state'}, expected: expected);
      final data = st['data'] as Map<String, dynamic>?;
      final model = data?['model'] as Map<String, dynamic>?;
      final cw = (model?['contextWindow'] as num?)?.toInt() ?? 0;
      return contextPercentFromStats(stats, legacyContextWindow: cw);
    } catch (_) {
      return null;
    }
  }

  /// 发出命令但**不同步等响应**：扩展命令（如带对话框的 /uidemo）的 response
  /// 要等所有对话框被用户答完才回来，同步 await 必然"超时"误报（OPPO 真机实测）。
  /// 响应到达后经 [onDone] 异步交付（含失败帧），调用方自行决定如何提示。
  void rpcNoWait(Map<String, dynamic> cmd, {void Function(Map<String, dynamic>)? onDone}) {
    final g = _current;
    // Interactive extension commands may legitimately await a user dialog longer
    // than 30s. Their response, write failure or generation cleanup completes once.
    final response = g == null ? Future<Map<String, dynamic>>.error(const RpcException('引擎未运行'))
        : _rpc(g, cmd, null);
    unawaited(response.then<void>((value) { onDone?.call(value); },
      onError: (Object error) {
        onDone?.call({'type': 'response', 'command': cmd['type'],
          'success': false, 'error': error.toString()});
      }));
  }

  Future<void> stop() {
    pendingForegroundResume = false;
    _foregroundResumeCwd = null;
    _sessionCancellationEpoch++;
    if (_stopping != null) return _stopping!;
    final support = _attempt?.supportPath ?? _current?.spec.supportPath ?? _supportPath;
    final supportLookup = _resumeSupport;
    final intent = ++_stopIntent;
    _attempt?.cancel();
    _restartTimer?.cancel();
    _userStopped = true;
    _restartAttempts = 0; autoRestartCount.value = 0;
    _current?.acceptingRpc = false;
    if (_current != null) _clearRunState(_current!);
    status.value = EngineStatus.stopping;
    final result = _enqueue(() {
      final deadline = scheduler.now().add(const Duration(seconds: 3));
      return _stopInternal(intent, support, deadline, supportLookup: supportLookup);
    });
    _stopping = result;
    result.then<void>((_) { if (identical(_stopping, result)) { _stopping = null; availabilityVersion.value++; } },
      onError: (Object _, StackTrace _) { if (identical(_stopping, result)) { _stopping = null; availabilityVersion.value++; } });
    return result;
  }

  Future<void> restart({({int? generationId, int stopIntent})? expected,
      String? spawnCwd}) async {
    if (expected != null && expected != sessionToken) {
      throw const RpcException('会话操作已被停止或重启取消');
    }
    if (expected == null) _sessionCancellationEpoch++;
    // Reserve a single lane operation; another stop still revokes this intent.
    if (status.value == EngineStatus.stopping) {
      throw const RpcException('清理未完成，请等待或显式强制复位');
    }
    final support = _attempt?.supportPath ?? _current?.spec.supportPath ?? _supportPath;
    final supportLookup = _resumeSupport;
    final intent = ++_stopIntent;
    final cwd = spawnCwd ?? cwdOverride;
    final saving = _workspaceSave;
    _attempt?.cancel(); _restartTimer?.cancel();
    _userStopped = true; _current?.acceptingRpc = false;
    if (_current != null) _clearRunState(_current!);
    status.value = EngineStatus.stopping;
    return _enqueue(() async {
      final deadline = scheduler.now().add(const Duration(seconds: 3));
      await _stopInternal(intent, support, deadline, supportLookup: supportLookup);
      if (saving != null) await _bounded(saving, const Duration(seconds: 1));
      await _startInternal(intent,
          spawnCwd == null && saving != null ? cwdOverride : cwd, true);
    });
  }

  /// Explicit recovery retries owned cleanup; never forget a live or unknown process.
  Future<void> forceReset() {
    _sessionCancellationEpoch++;
    if (_stopping != null) return _stopping!;
    if (status.value != EngineStatus.stopping || cleanupError.value == null) {
      return Future.error(const RpcException('仅清理超时后可强制复位'));
    }
    final intent = ++_stopIntent;
    if (_current != null) _clearRunState(_current!);
    _attempt?.cancel(); _restartTimer?.cancel(); _userStopped = true;
    final support = _current?.spec.supportPath ?? _supportPath;
    final supportLookup = _resumeSupport;
    cleanupError.value = null;
    final result = _enqueue(() async {
      final deadline = scheduler.now().add(const Duration(seconds: 3));
      for (final g in [?_current, ..._orphans]) {
        if (g.cleanupRunning) {
          await _bounded(g.cleanupFuture!.then<void>((_) {},
              onError: (Object _, StackTrace _) {}), _remaining(deadline));
        }
        if (!g.cleanupRunning && g.cleanupFailed) g.cleanupFuture = null;
      }
      await _stopInternal(intent, support, deadline, force: true, supportLookup: supportLookup);
    });
    _stopping = result;
    result.then<void>((_) {
      if (identical(_stopping, result)) { _stopping = null; availabilityVersion.value++; }
    }, onError: (Object _, StackTrace _) {
      if (identical(_stopping, result)) { _stopping = null; availabilityVersion.value++; }
    });
    return result;
  }

  Future<void> _stopInternal(int intent, String? support, DateTime deadline,
      {bool force = false, Future<Directory>? supportLookup}) async {
    try {
      if (intent != _stopIntent) throw const RpcException('停止操作已过期');
      if (_spawns.isNotEmpty) await _bounded(Future.wait(_spawns.toList()), _remaining(deadline));
      for (final orphan in _orphans.toList()) {
        await _bounded(_cleanup(orphan, deadline, force: true), _remaining(deadline));
        _orphans.remove(orphan);
      }
      final g = _current;
      if (g != null) {
        g.acceptingRpc = false;
        if (!g.exitSeen) {
          try {
            for (final frame in extUi.cancelAll()) { g.process.stdin.writeln(jsonEncode(frame)); }
          } catch (_) {}
        }
        await _bounded(_cleanup(g, deadline, force: force), _remaining(deadline));
      }
      // Await prior side effects before compensating them; a timed-out channel call
      // can still finish later and must never run after a newer generation's start.
      // A pre-existing auto-resume lookup may be the only owner of the old marker
      // path. Observe it within the same deadline; never start a new lookup here.
      if (support == null && supportLookup != null) {
        try {
          support = (await _bounded(supportLookup, _remaining(deadline))).path;
        } on RpcException { rethrow; }
        catch (_) { markerError.value = '恢复标记路径未知：support 查询失败'; }
      }
      if (support != null) {
        final markerPath = support;
        await _bounded(_effect(() => marker.set(markerPath, false), markerOnly: true), const Duration(seconds: 1));
        markerError.value = null;
      }
      try {
        await _bounded(_effect(() => platform.stopForeground()), const Duration(seconds: 3));
      } catch (e) {
        throw RpcException('UNKNOWN：保活停止尚未确认，原 FGS 调用可能仍在执行；请等待后复位或重启 App。$e');
      }
      if (_preparations.isNotEmpty) {
        try {
          await _bounded(Future.wait(_preparations.toList()), _remaining(deadline));
        } on RpcException {
          // Recheck below so a timeout keeps the preparation-specific failure.
        }
        if (_preparations.isNotEmpty) {
          throw const RpcException('准备未完成：底层准备操作仍在执行；可显式复位重查，仍挂起时需重启 App');
        }
      }
      if (intent != _stopIntent) throw const RpcException('停止操作已过期');
      if (g != null && _owns(g)) {
        EngineLog.endSection(g.spec.supportPath, '已停止 code=${g.exitCode}');
        _current = null;
      }
      cleanupError.value = null;
      lastError.value = null;
      foregroundError.value = null;
      _recoveryFailure = null;
      runBarrierVersion.value++;
      status.value = EngineStatus.stopped;
    } catch (e) {
      if (intent == _stopIntent) {
        final g = _current;
        if (g != null) _failPending(g, const RpcException('引擎清理未完成'));
        cleanupError.value = '清理超时或失败：$e';
        lastError.value = cleanupError.value;
        status.value = EngineStatus.stopping;
      }
      throw RpcException('清理未完成：$e');
    }
  }

  Duration _minBudget(DateTime deadline) {
    final left = _remaining(deadline);
    return left < const Duration(seconds: 1) ? left : const Duration(seconds: 1);
  }

  Future<void> _cleanup(EngineGeneration g, DateTime deadline, {bool force = false}) {
    if (g.cleanupFuture != null) return g.cleanupFuture!;
    g.cleanupRunning = true;
    g.cleanupFailed = false;
    return g.cleanupFuture = _cleanupProcess(g, deadline, force: force).then<void>((_) {
      g.cleanupRunning = false;
    }, onError: (Object error, StackTrace stack) {
      g.cleanupRunning = false; g.cleanupFailed = true;
      Error.throwWithStackTrace(error, stack);
    });
  }

  Future<void> _cleanupProcess(EngineGeneration g, DateTime deadline, {required bool force}) async {
    _clearRunState(g);
    g.acceptingRpc = false;
    if (!g.exitSeen) {
      if (!force) {
        try { g.process.stdin.writeln(jsonEncode({'type': 'abort'})); } catch (_) {}
        await _bounded(Future.any<void>([g.exited.future,
          scheduler.delay(const Duration(milliseconds: 300))]), _remaining(deadline));
      }
      if (!g.exitSeen) g.process.kill(force ? ProcessSignal.sigkill : ProcessSignal.sigterm);
      if (!force && !g.exitSeen) {
        try { await _bounded(g.exited.future, const Duration(milliseconds: 700)); }
        on RpcException { if (!g.exitSeen) g.process.kill(ProcessSignal.sigkill); }
      }
      await _bounded(g.exited.future, _remaining(deadline));
    }
    try {
      await _bounded(Future.wait([g.stdoutDone.future, g.stderrDone.future]), _minBudget(deadline));
    } on RpcException {
      // A descendant may hold a pipe open. Cancel only this generation's streams.
      await _bounded(g.cancelStreamsFuture ??= Future.wait<void>([
        if (g.stdoutSubscription != null) g.stdoutSubscription!.cancel(),
        if (g.stderrSubscription != null) g.stderrSubscription!.cancel(),
      ]).then<void>((_) {}), _remaining(deadline));
    }
    _failPending(g, const RpcException('引擎已退出'));
    await _bounded(g.stdinCloseFuture ??= _closeInput(g), _remaining(deadline));
  }

  Future<void> _closeInput(EngineGeneration g) async {
    try {
      await g.process.stdin.close();
    } on SocketException catch (e) {
      final code = e.osError?.errorCode;
      final brokenPipe = Platform.isWindows ? code == 109 || code == 232 : code == 32;
      if (!g.exitSeen || !brokenPipe) rethrow;
    }
  }

  // ─────────────────────────────────────────────────────────────────────
  // ISSUE-023：一次性 CLI 执行通道
  //
  // 与上面的 RPC 通道**刻意分开**：RPC 是常驻的 `--mode rpc` 长进程，走 JSONL；
  // 而 `pi install/list/...` 这类命令是「跑完就退」的一次性进程，输出是给人看的
  // 纯文本，没有 JSON 帧。混用会互相污染帧解析，所以另开一条路径。
  //
  // 复用点：node 二进制（nativeLibraryDir/libnode.so）与沙盒环境变量
  // （LD_LIBRARY_PATH / OPENSSL_CONF / PI_CODING_AGENT_DIR）与 RPC 通道同源，
  // 保证 CLI 与引擎看到完全相同的 home 与配置。
  // ─────────────────────────────────────────────────────────────────────

  /// 最近一次 CLI 执行的输出（stdout+stderr 合并，已按行切分，stderr 行带
  /// `[stderr]` 前缀）。每次 [runCli] 开头清空。
  final List<String> _cliLog = [];
  List<String> get cliLog => List.unmodifiable(_cliLog);

  /// 是否有 CLI 任务在执行（UI 用它置灰按钮 + 转圈）。
  final ValueNotifier<bool> cliRunning = ValueNotifier(false);

  /// 解析出 CLI 执行所需的路径与环境（不启动进程，供 UI 预检）。
  /// 抛 [RpcException] 表示资产未安装。
  ///
  /// ISSUE-023 真机教训：这个函数里每一步都可能因为**空字符串路径**而失败，
  /// 而失败信息（`Directory.createSync` 的 `Read-only file system, errno = 30`）
  /// 跟真实病因毫无关系 —— 空串拼成 `/xxx`，Dart 去碰只读根目录。
  /// 所以这里全程记 trace，**任何异常都把现场路径一起抛出来**，一次定位。
  Future<({String node, String cli, Map<String, String> env, String cwd})>
      _cliContext() async {
    final trace = <String>[];
    try {
      final support = await EngineSetup.supportDir();
      final supportPath = support.path;
      trace.add('support="$supportPath"');
      if (supportPath.isEmpty) {
        throw const RpcException('supportDir 返回空路径');
      }

      // 优先复用引擎已解析好的 node 路径（start() 成功时缓存），
      // 拿不到才去问原生通道；通道偶发未就绪就退避重试一次。
      String nativeDir = _nodeBin == null ? '' : File(_nodeBin!).parent.path;
      trace.add('cacheDir="$nativeDir"');
      if (nativeDir.isEmpty) {
        nativeDir = await _nativeLibDir();
        trace.add('channel1="$nativeDir"');
      }
      if (nativeDir.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        nativeDir = await _nativeLibDir();
        trace.add('channel2="$nativeDir"');
      }
      if (nativeDir.isEmpty) {
        throw const RpcException('拿不到 nativeLibraryDir（原生通道未就绪），请重试一次');
      }

      final nodeBin = File('$nativeDir/libnode.so');
      if (!nodeBin.existsSync()) {
        throw RpcException('找不到 node 二进制：$nativeDir/libnode.so');
      }
      final cli = _supportPath == supportPath && _cliPath != null ? File(_cliPath!) : await EngineSetup.piCli();
      trace.add('cli="$cli"');
      if (!cli.existsSync()) {
        throw const RpcException('引擎资产尚未安装：请先到「引擎」页安装引擎资产');
      }

      final home = _supportPath == supportPath ? (_home ?? '$supportPath/pihome') : '$supportPath/pihome';
      trace.add('home="$home"');
      Directory(home).createSync(recursive: true);
      // 一次性 CLI 通道也带上同一个 node 垫片（pi install 等可能 spawn node）。
      final shimDir = _ensureNodeShim(supportPath, nativeDir);
      trace.add('nodeShim="$shimDir"');

      return (
        node: nodeBin.path,
        cli: cli.path,
        env: {
          ...Platform.environment,
          'LD_LIBRARY_PATH': _supportPath == supportPath ? (_libs ?? '$supportPath/node_libs') : '$supportPath/node_libs',
          'OPENSSL_CONF': '/dev/null',
          'HOME': supportPath,
          'PI_CODING_AGENT_DIR': home,
          'PATH': '$shimDir:${Platform.environment['PATH'] ?? ''}',
        },
        // ISSUE-029：CLI 通道也用用户的工作区，否则 `pi install ./x` 之类
        // 会在私有目录里找相对路径，跟引擎看到的目录不是一回事。
        cwd: cwdOverride ?? supportPath,
      );
    } catch (e) {
      // 把 trace 一起抛出去：这是排查这类"路径拼接"问题的唯一有效线索。
      // 原始信息放在末尾，不吞掉。
      throw RpcException('[cliContext] ${trace.join(' · ')} → $e');
    }
  }

  /// 沙盒内一次性执行 pi CLI，输出逐行流入 [cliLog]。
  ///
  /// [args] 直接拼在 cli.js 后面（如 `['install', 'pi-xxx']`）。
  /// [onLine] 每来一行回调一次（UI 可用它做流式刷新）。
  /// 超时或非零退出码**都不抛异常** —— 把 exitCode 交给调用方判断，
  /// 因为 pi 的报错信息本身就是诊断依据，必须原样展示给用户。
  Future<int> runCli(
    List<String> args, {
    Duration timeout = const Duration(minutes: 3),
    void Function(String line)? onLine,
    String? workdir,
  }) async {
    if (cliRunning.value) throw const RpcException('已有 CLI 任务在执行，请等待完成');
    final ctx = await _cliContext();

    _cliLog.clear();
    cliRunning.value = true;
    final started = DateTime.now();
    _appendCli('> pi ${args.join(' ')}', onLine);

    Process? p;
    var timedOut = false;
    try {
      p = await Process.start(
        ctx.node,
        [ctx.cli, ...args],
        workingDirectory: workdir ?? ctx.cwd,
        environment: ctx.env,
      );
      // 两个流都按行读取；stderr 加前缀以便与 stdout 区分
      final futures = <Future<void>>[
        p.stdout
            .transform(const Utf8Decoder(allowMalformed: true))
            .transform(const LineSplitter())
            .forEach((l) => _appendCli(l, onLine)),
        p.stderr
            .transform(const Utf8Decoder(allowMalformed: true))
            .transform(const LineSplitter())
            .forEach((l) => _appendCli('[stderr] $l', onLine)),
      ];
      final code = await p.exitCode.timeout(timeout, onTimeout: () {
        timedOut = true;
        p!.kill();
        return -1;
      });
      // 等读出流收尾（进程已退，很快）
      await Future.wait(futures).timeout(
        const Duration(seconds: 5),
        onTimeout: () => <void>[],
      );
      final secs = DateTime.now().difference(started).inSeconds;
      _appendCli(
        timedOut ? '⚠ 超时已终止（${timeout.inSeconds}s）' : '（退出码 $code，耗时 ${secs}s）',
        onLine,
      );
      return code;
    } catch (e) {
      _appendCli('[失败] $e', onLine);
      return -1;
    } finally {
      cliRunning.value = false;
    }
  }

  void _appendCli(String line, void Function(String)? onLine) {
    _cliLog.add(line);
    onLine?.call(line);
  }

  /// 便利封装：取 pi 版本号（ISSUE-023 验收项「关于」页显示真实版本）。
  ///
  /// 返回 `(version, error)` 两个键：成功时 version 为版本串、error 为 null；
  /// 失败时 version 为 null、error 给出**可读原因**。
  ///
  /// 为什么不像以前那样失败就返回 null：真机上这条通道踩过一次坑 ——
  /// 原生通道未就绪导致 `nativeLibraryDir` 为空串，UI 只显示「探测中…」，
  /// 完全看不出病因。宁可把原因透出来，也不要一个静默的 null。
  Future<Map<String, String?>> piVersion() async {
    try {
      final ctx = await _cliContext();
      final r = await Process.run(
        ctx.node,
        [ctx.cli, '--version'],
        workingDirectory: ctx.cwd,
        environment: ctx.env,
      ).timeout(const Duration(seconds: 20));
      final out = '${r.stdout}'.trim();
      if (r.exitCode != 0 || out.isEmpty) {
        final err = '${r.stderr}'.trim();
        return {'version': null, 'error': '退出码 ${r.exitCode}${err.isEmpty ? '' : ' · $err'}'};
      }
      return {'version': out.split('\n').first.trim(), 'error': null};
    } on RpcException catch (e) {
      return {'version': null, 'error': e.message};
    } catch (e) {
      return {'version': null, 'error': '$e'};
    }
  }

  /// ISSUE-034：导出诊断包（日志 + 配置快照，key 已脱敏）。
  /// 输出到 App 专属外部目录（文件管理器可见、无需权限），返回文件绝对路径。
  Future<String> exportDiagnostics() async {
    final support = await EngineSetup.supportDir();
    final outRoot = await WorkspaceManager.instance.appExternalDir();
    final st = await EngineSetup.assetsStatus();
    return EngineLog.exportDiagnostics(
      supportPath: support.path,
      outDirPath: '$outRoot/diagnostics',
      info: {
        '内嵌引擎': '${st.piVersion ?? '未知'}（资产版本 ${st.markerVersion ?? '未知'}）',
        '当前工作区': cwdOverride ?? '（未设置，用 App 私有目录）',
        '引擎状态': status.value.name,
        '系统': Platform.operatingSystemVersion,
      },
    );
  }
}

class _StartAttempt {
  _StartAttempt(this.intent);
  final int intent;
  final cancelled = Completer<void>();
  String? supportPath;
  void cancel() { if (!cancelled.isCompleted) cancelled.complete(); }
  void check(int currentIntent) {
    if (cancelled.isCompleted || intent != currentIntent) throw const RpcException('启动已取消');
  }
}
