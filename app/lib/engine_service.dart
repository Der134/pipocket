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
import 'notification_permission.dart';
import 'restart_policy.dart';
import 'workspace_manager.dart';

enum EngineStatus { stopped, starting, running, crashed }

class RpcException implements Exception {
  const RpcException(this.message);
  final String message;
  @override
  String toString() => message;
}

class EngineService {
  EngineService._();
  static final EngineService instance = EngineService._();

  Process? _proc;
  String? _nodeBin, _cliPath, _home, _libs, _cwd, _supportPath;
  // ISSUE-031：崩溃自愈状态。
  // _userStopped：用户主动停止 → 退出回调不再自动重启；
  // _restartAttempts：本轮崩溃系列已重启次数（上限 3）。
  // 注意 _restartAttempts 只在用户显式 start()/stop() 时归零——
  // 如果在自动重启成功时归零，"启动成功→立刻又崩"会无限循环烧电。
  bool _userStopped = false;
  int _restartAttempts = 0;

  /// 工作目录覆盖（ISSUE-029）：由 WorkspaceManager 在启动前写入。
  ///
  /// 为什么用「外部写入的字段」而不是让 EngineService 去 import WorkspaceManager：
  /// WorkspaceManager 需要调用本类的 rpc/stop/start，反向 import 会形成循环依赖。
  /// 让本类只暴露一个可写字段，依赖方向保持单向。
  String? cwdOverride;
  int _seq = 0;
  final _pending = <String, Completer<dynamic>>{};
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
    try {
      final r = await rpc({'type': 'get_commands'}, timeout: const Duration(seconds: 10));
      piCommands = ((r['data'] as Map?)?['commands'] as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          const [];
      commandsVersion.value++;
    } catch (_) {}
  }

  bool get isRunning => status.value == EngineStatus.running;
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

  /// 写/删恢复标记。失败静默——标记只是恢复优化，不能反过来阻塞引擎启停。
  Future<void> _setActiveMarker(bool active) async {
    try {
      final sp = _supportPath ?? (await EngineSetup.supportDir()).path;
      final f = File('$sp/$_activeMarker');
      if (active) {
        await f.writeAsString('${DateTime.now().toIso8601String()}\n', flush: true);
      } else if (f.existsSync()) {
        await f.delete();
      }
    } catch (_) {}
  }

  /// ISSUE-050：App 启动时调用——上次引擎在运行中被系统杀进程 → 自动恢复。
  /// 返回是否真的发起了恢复；资产未装/无标记/已在运行都返回 false。
  Future<bool> autoResumeIfNeeded() async {
    try {
      final support = await EngineSetup.supportDir();
      final marker = File('${support.path}/$_activeMarker');
      if (!marker.existsSync()) return false;
      if (isRunning || status.value == EngineStatus.starting) return false;
      await start(userInitiated: false);
      return true;
    } catch (_) {
      // 自动恢复失败不弹错：引擎页会显示 lastError，用户可手动启动。
      return false;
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
  Future<void> start({bool userInitiated = true}) async {
    if (isRunning || status.value == EngineStatus.starting) return;
    if (userInitiated) {
      _userStopped = false;
      _restartAttempts = 0;
      autoRestartCount.value = 0;
    }
    status.value = EngineStatus.starting;
    lastError.value = null;
    try {
      final support = await EngineSetup.supportDir();
      _home = '${support.path}/pihome';
      _libs = '${support.path}/node_libs';
      // ISSUE-029：工作目录优先用用户选的工作区；没设过就退回私有目录。
      // pi 在哪个目录启动，哪个目录就是「项目」—— 会话按 cwd 分组存储、
      // 工具的相对路径基准也是它。
      _cwd = cwdOverride ?? support.path;
      _supportPath = support.path;
      // ISSUE-034：引擎日志落盘（私有目录 logs/，按天滚动）。
      // 排查"某供应商不能用"不再必须连 adb。
      EngineLog.startSection(support.path, cwd: _cwd);
      // 工作目录必须存在：不存在就直接给可读错误。
      // 不这么做的话 `Process.start(workingDirectory: 不存在)` 抛出来的
      // FileSystemException 文案跟"目录不存在"毫无关系（ISSUE-023 踩过一次）。
      if (!Directory(_cwd!).existsSync()) {
        throw RpcException('工作目录不存在：$_cwd（请到「引擎」页重新选择）');
      }
      final nativeDir = await _nativeLibDir();
      final nodeBin = File('$nativeDir/libnode.so');
      _cliPath = (await EngineSetup.piCli()).path;
      if (!nodeBin.existsSync() || !File(_cliPath!).existsSync()) {
        // ISSUE-022：这句文案要能被用户直接执行，不能只说"请先安装"。
        throw const RpcException('引擎资产尚未安装：请先点下方「安装引擎资产」，完成后本按钮即可启动');
      }
      _nodeBin = nodeBin.path;
      Directory(_home!).createSync(recursive: true);
      await EngineSetup.ensureLibs(); // bash 链新增库也在此补齐（幂等）
      await _ensureShellPath(nativeDir);
      // 后台/异步子代理：PATH 里要有名为 node 的可执行体（符号链接 → nativeLibraryDir/libnode.so）。
      final nodeShimDir = _ensureNodeShim(support.path, nativeDir);
      // ISSUE-097（2026-10-10 B14 取证发现）：`npm` 目录**丢失不会自愈** ——
      // `extractNpm()` 只在「安装引擎资产」时被调，而 `extractPi()` 只由用户点按钮触发
      // ⇒ 已 marker 命中的机子上，被清掉/丢掉的 `<support>/npm` 永远不回来：
      // 引擎照常启动、`npm:` 装包能力静默消失、UI 也无提示。
      // 这里在启动前补一次**幂等**调用：入口存在时它只做一次 existsSync（廉价），缺失才解压。
      try {
        await EngineSetup.extractNpm();
      } catch (_) {}
      await _injectNpmCommand(nativeDir); // O8：与 shellPath 同一时机（引擎启动前）
      final bashEnv = _writeBashEnv(support.path);
      // ISSUE-013：App 侧引擎启动参数（设置页「启动参数」类，重启引擎生效）
      final extra = await _readEngineArgs(support.path);
      // ISSUE-061 Phase-4：诊断帧开关（默认关）。读不到/写错 → 关，行为与改动前一致。
      _diagFrames = extra['diagCompactFrames'] == true;
      _diagSentAt.clear();
      _diagSentType.clear();
      final extraArgs = <String>[
        ...?((extra['args'] as List?)?.map((e) => e.toString())),
        for (final e in ((extra['namedArgs'] as Map?) ?? const {}).entries)
          ...[e.key.toString(), e.value.toString()],
        // ISSUE-056（D12）：设置页登记的显式扩展文件（与 namedArgs 同理原样拼接）。
        for (final e in ((extra['extensions'] as List?) ?? const [])
            .map((e) => e.toString()))
          if (e.trim().isNotEmpty) ...['--extension', e.trim()],
      ];
      // ISSUE-056 根因修复：引擎页「信任该项目」此前是纯 UI 摆设（phase-57 实测：
      // 无 --approve 时项目级 .pi/extensions 根本不加载，本地对照实验证实）。
      // 语义：args 显式带 --no-approve = 用户关掉；没表态 = 默认信任（与 UI 承诺一致）。
      if (!extraArgs.contains('--no-approve') && !extraArgs.contains('--approve')) {
        extraArgs.insert(0, '--approve');
      }
      final extraEnv = {
        for (final e in ((extra['env'] as Map?) ?? const {}).entries)
          e.key.toString(): e.value.toString(),
      };
      _proc = await Process.start(
        _nodeBin!,
        [_cliPath!, ...extraArgs, '--mode', 'rpc'],
        workingDirectory: _cwd,
        environment: {
          ...Platform.environment,
          'LD_LIBRARY_PATH': _libs!,
          'OPENSSL_CONF': '/dev/null',
          'HOME': support.path,
          'PI_CODING_AGENT_DIR': _home!,
          // ISSUE-049 / D5：bash 工具里 `node: command not found` → 依赖 node 的
          // skill 工具链只能走 LLM fallback。见 _writeBashEnv 的说明。
          'BASH_ENV': bashEnv,
          'PIPOCKET_NODE_BIN': _nodeBin!,
          // 后台/异步子代理（pi-subagents async）：spawn('node') 走 PATH ⇒ 必须把垫片目录放最前。
          'PATH': '$nodeShimDir:${Platform.environment['PATH'] ?? ''}',
          ...extraEnv,
        },
      );
      status.value = EngineStatus.running;
      // ISSUE-056（D14）：加载可见性 —— 启动成功即拉一次 pi 命令表，
      // 静默失败不再是黑盒（扩展没加载在引擎页直接可见）。
      unawaited(refreshCommands());
      // ISSUE-050：引擎已真实运行 → 写恢复标记（进程被杀后重开 App 自动恢复）
      await _setActiveMarker(true);

      // 拉起前台 Service（HyperOS 保活）
      try {
        await _fgChannel.invokeMethod<bool>('startForeground');
      } catch (e) {
        // 前台 Service 启动失败不阻塞引擎（降级为无保活模式）
        debugPrint('⚠ 前台 Service 启动失败（降级）: $e');
      }
      // Play FGS 合规：Android 13+ 请求通知权限，让常驻通知真实可见。
      unawaited(ensureNotificationPermission());

      _proc!.stdout
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .listen(_onLine, onDone: () {}, cancelOnError: false);
      _proc!.stderr
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .listen((l) {
        stdoutBuf.writeln('[stderr] $l');
        final sp = _supportPath;
        if (sp != null) EngineLog.append(sp, '[stderr] $l');
      });
      _proc!.exitCode.then((code) {
        final wasRunning = status.value == EngineStatus.running;
        if (wasRunning) {
          status.value = EngineStatus.crashed;
          lastError.value = 'pi 进程退出（code=$code）';
        }
        final sp = _supportPath;
        if (sp != null) {
          EngineLog.endSection(sp, wasRunning ? '异常退出 code=$code' : '已停止 code=$code');
        }
        for (final c in _pending.values) {
          if (!c.isCompleted) {
            c.completeError(const RpcException('引擎已退出'));
          }
        }
        _pending.clear();
        _diagSentAt.clear();
      _diagSentType.clear();
        // ISSUE-030：引擎已不在，通知必须同步消失——前台 Service 与引擎之间
        // 没有天然耦合（Service 侧从不校验引擎死活），Dart 是唯一知情人。
        // 不做的话就是"引擎死了、通知栏还在说运行中"的幻觉状态（ISSUE-027）。
        _fgChannel.invokeMethod<bool>('stopForeground').catchError((_) => false);
        // ISSUE-031：非用户主动停止 → 指数退避自动重启（1s/2s/4s，上限 3 次）。
        // 流式中崩溃不保护现场（进程已死无从保护），重启后聊天页经既有
        // status 监听自行全量刷新。
        if (wasRunning && !_userStopped) {
          _scheduleAutoRestart();
        }
      });
    } catch (e) {
      status.value = EngineStatus.crashed;
      lastError.value = e.toString();
      rethrow;
    }
  }

  /// ISSUE-031：崩溃自愈——指数退避重启。
  /// 计数不因重启成功而归零（否则"启动成功→立刻又崩"会无限循环），
  /// 只在用户显式 start/stop 时归零。
  /// 决策逻辑抽在 RestartPolicy（ISSUE-041，可被纯 dart 测试断言）。
  void _scheduleAutoRestart() {
    // ISSUE-056：进程已死，未答请求写不出去了——清表防止宿主给死进程弹对话框。
    extUi.cancelAll();
    _restartAttempts++;
    autoRestartCount.value = _restartAttempts;
    final delay = RestartPolicy.nextRestartDelay(
        wasRunning: true, userStopped: _userStopped, attemptsSoFar: _restartAttempts);
    if (delay == null) {
      lastError.value =
          'pi 连续崩溃，已自动重试 3 次仍未恢复。请到「引擎」页查看错误详情，或手动再启动一次。';
      // ISSUE-050：自愈放弃 → 清恢复标记，避免下次打开 App 又自动拉起一个必崩的引擎。
      _setActiveMarker(false);
      return;
    }
    Future<void>.delayed(delay, () {
      // 等待期间用户可能已手动停止——尊重用户意愿，不再拉起。
      if (_userStopped) return;
      start(userInitiated: false).catchError((Object e) {
        // 重启失败也计入次数，下一轮退避更久；start 内部已置 crashed + lastError。
        final d = RestartPolicy.nextRestartDelay(
            wasRunning: true, userStopped: _userStopped, attemptsSoFar: _restartAttempts);
        if (d != null) {
          _scheduleAutoRestart();
        }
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
    const channel = MethodChannel('pipocket/native');
    return await channel.invokeMethod<String>('nativeLibraryDir') ?? '';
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
  bool _diagFrames = false;

  /// 落哪些**出**帧：compact 是主角；abort 一起落是因为 phase-84 的
  /// 「3 次 compact 在 3–5s 内被客户端中止」同样只剩日志空白、无法区分
  /// 中止来源，而这两类帧都只有一行，不构成噪音。
  static const _diagFrameTypes = {'compact', 'abort'};

  /// B16（2026-10-10，方案 A，用户「把平板继续做完」）：把诊断面扩到**对话级失败**。
  ///
  /// 原状：只有 compact/abort 两类请求会进 `_diagSentAt` ⇒ 对话级失败（`prompt` 失败、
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
  final _diagSentAt = <String, DateTime>{};

  /// B16：请求 id → 命令类型（判断成功响应要不要落行：compact/abort 落，prompt 只在失败时落）。
  final _diagSentType = <String, String>{};

  /// 诊断帧落盘（走既有引擎日志 + 既有脱敏）。永不抛异常。
  void _diagFrame(String dir, String type, {String? frame, int? elapsedMs}) {
    final sp = _supportPath;
    if (sp == null) return;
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
  Future<void> _ensureShellPath(String nativeDir) async {
    final f = File('$_home/settings.json');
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
  Future<void> _injectNpmCommand(String nativeDir) async {
    final cli = (await EngineSetup.npmCli()).path;
    final f = File('$_home/settings.json');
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
  void _onLine(String raw) {
    var line = raw;
    if (line.endsWith('\r')) line = line.substring(0, line.length - 1);
    if (line.isEmpty) return;
    late final Map<String, dynamic> obj;
    try {
      obj = jsonDecode(line) as Map<String, dynamic>;
    } catch (_) {
      stdoutBuf.writeln(line);
      // ISSUE-034：非 JSON 行落盘 —— 引擎的报错/警告都在这里。
      // JSON 帧不落盘：体积大且内容已在会话文件里，落了只是噪音。
      final sp = _supportPath;
      if (sp != null) EngineLog.append(sp, line);
      return;
    }
    if (obj['type'] == 'response' && obj['id'] != null) {
      final rid = obj['id'] as String;
      final c = _pending.remove(rid);
      if (c != null && !c.isCompleted) c.complete(obj);
      // ISSUE-061 Phase-4：诊断开启时，compact/abort 的**响应帧**与时间差落盘。
      // 「有出帧行、没有对应的入帧行」= 请求发出去了但对端没答（provider stall /
      // 客户端中止都落在这一格，再用 elapsedMs 与 abort 行区分）。
      final sentAt = _diagSentAt.remove(rid);
      final sentType = _diagSentType.remove(rid) ?? '';
      if (_diagFrames) {
        final failed = _diagFailureFrames && obj['success'] == false;
        // compact/abort：成功/失败都落（沿用既有口径）；prompt：**只落失败**（降噪）。
        final trackedOut = _diagFrameTypes.contains(sentType);
        if (failed || (sentAt != null && trackedOut)) {
          _diagFrame('←', 'response',
              frame: line,
              elapsedMs: sentAt == null
                  ? null
                  : DateTime.now().difference(sentAt).inMilliseconds);
        }
      }
    } else if (_diagFrames &&
        _diagFailureFrames &&
        ((obj['type'] == 'message_end' && messageEndFailed(obj)) ||
            obj['type'] == 'error')) {
      // B16：对话级失败的第二类证据 —— 两种真实形态都落：
      // ① `message_end` 且 **`message.stopReason=error` / `message.errorMessage` 非空**
      //    （判据由纯函数 `messageEndFailed` 固化，与 chat_reducer 的 UI 口径逐字一致；
      //     首轮误读顶层 `stopReason` ⇒ 一条没落，见证据包 §15）；
      // ② pi 直接发的 `error` 事件帧。
      _diagFrame('←', '${obj['type']}', frame: line);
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
      if (_diagFrames && '${obj['type']}'.contains('compact')) {
        _diagFrame('←', '${obj['type']}', frame: line);
      }
      _events.add(obj);
    }
  }

  /// ISSUE-056：扩展 UI 桥。service 层不碰 BuildContext，只解析与排队。
  final ExtensionUiBridge extUi = ExtensionUiBridge();
  Stream<ExtUiRequest> get extensionUi => extUi.stream;

  /// 回一帧 extension_ui_response。走独立 stdin 写入，**不能**套 rpc()：
  /// 我们回的是被请求的应答帧，pi 侧不会按我们的 id 回响应，套上只会等超时。
  Future<void> replyExtensionUi(String id, Map<String, dynamic> payload) async {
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
      {Duration timeout = const Duration(seconds: 30)}) async {
    if (!isRunning) throw const RpcException('引擎未运行');
    final id = 'r${++_seq}';
    final c = Completer<dynamic>();
    _pending[id] = c;
    final frame = jsonEncode({...cmd, 'id': id});
    // ISSUE-061 Phase-4：诊断开启时落「已发出」这一刻（此后 pi 是否答、答什么，
    // 由 _onLine 的响应帧行给出；两行的 ISO 时间戳之差 = 端到端时间差）。
    if (_diagFrames && _diagFrameTypes.contains('${cmd['type']}')) {
      _diagSentAt[id] = DateTime.now();
      _diagSentType[id] = '${cmd['type']}';
      _diagFrame('→', '${cmd['type']}', frame: frame);
    } else if (_diagFrames && _diagTrackPrompt && cmd['type'] == 'prompt') {
      // B16：只记时刻（不落「→」行）⇒ 失败时能给出 elapsedMs，正常对话不留噪音。
      _diagSentAt[id] = DateTime.now();
      _diagSentType[id] = 'prompt';
    }
    _proc!.stdin.writeln(frame);
    final r = await c.future.timeout(timeout, onTimeout: () {
      _pending.remove(id);
      throw RpcException('命令超时: ${cmd['type']}');
    });
    return r as Map<String, dynamic>;
  }

  /// `get_session_stats` 的上下文百分比（0~100）。
  ///
  /// pi 1.3.0 重新返回 `contextUsage`：键存在即权威（压缩后可能 `{tokens:null, percent:null}`
  /// ⇒ 返回 null，**不**回落累计 `tokens.total`）；仅旧引擎（无该键）才用
  /// `tokens.total / get_state.model.contextWindow` 折算。两者都取不到 ⇒ null。
  Future<double?> percentFromStats(Map<String, dynamic> stats) async {
    try {
      final cs = parseContextStats(stats);
      if (cs.present) return cs.percent;
      if (cs.tokens == null) return null;
      final st = await rpc({'type': 'get_state'});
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
    if (!isRunning) throw const RpcException('引擎未运行');
    final id = 'r${++_seq}';
    final c = Completer<dynamic>();
    _pending[id] = c;
    _proc!.stdin.writeln(jsonEncode({...cmd, 'id': id}));
    if (onDone != null) {
      c.future.then((r) => onDone(r as Map<String, dynamic>)).catchError((Object _) {});
    }
  }

  /// 停止引擎：先发 abort 命令让 pi 优雅退出，然后 kill 进程，最后关闭前台 Service。
  Future<void> stop() async {
    _userStopped = true; // ISSUE-031：用户主动停止 → 不触发崩溃自愈
    _restartAttempts = 0;
    autoRestartCount.value = 0;
    // ISSUE-050：用户显式停止 → 清恢复标记。必须在 _proc 判空之前做：
    // 进程被系统杀掉后 _proc 为 null，但用户点「停止」的意愿仍要尊重，
    // 否则下次打开 App 会违背用户意愿自动拉起引擎。
    await _setActiveMarker(false);
    if (_proc == null) return;
    status.value = EngineStatus.stopped; // 先置位，exit 回调不再标记崩溃
    // ISSUE-056：用户停止前把所有未答对话框回 cancelled —— 否则扩展侧 await 永久挂起，
    // 且新会话里同 id 语义已失效。趁 stdin 还活着写出去。
    try {
      for (final f in extUi.cancelAll()) {
        _proc?.stdin.writeln(jsonEncode(f));
      }
    } catch (_) {}
    try {
      _proc!.stdin.writeln(jsonEncode({'type': 'abort'}));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      _proc!.kill();
    } catch (_) {}
    _proc = null;

    // 关闭前台 Service（通知消失，恢复正常后台策略）
    try {
      await _fgChannel.invokeMethod<bool>('stopForeground');
    } catch (_) {}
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
      final cli = await EngineSetup.piCli();
      trace.add('cli="$cli"');
      if (!cli.existsSync()) {
        throw const RpcException('引擎资产尚未安装：请先到「引擎」页安装引擎资产');
      }

      final home = '$supportPath/pihome';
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
          'LD_LIBRARY_PATH': '$supportPath/node_libs',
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
