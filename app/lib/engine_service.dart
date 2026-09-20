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

import 'engine_setup.dart';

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
  String? _nodeBin, _cliPath, _home, _libs, _cwd;
  int _seq = 0;
  final _pending = <String, Completer<dynamic>>{};
  final _events = StreamController<Map<String, dynamic>>.broadcast();
  final stdoutBuf = StringBuffer(); // 非 JSON 行保底（报错可见）

  final ValueNotifier<EngineStatus> status =
      ValueNotifier(EngineStatus.stopped);
  final ValueNotifier<String?> lastError = ValueNotifier(null);

  bool get isRunning => status.value == EngineStatus.running;
  Stream<Map<String, dynamic>> get events => _events.stream;

  /// ISSUE-022：资产是否已安装（引擎页据此决定「启动引擎」是否可点）。
  /// 结果缓存在 assetsReady，供 build 同步读取，避免每帧都碰磁盘。
  final ValueNotifier<bool?> assetsReady = ValueNotifier(null);

  /// 刷新资产状态并写入 assetsReady（null = 尚未探测）。
  Future<bool> refreshAssetsReady() async {
    try {
      final s = await EngineSetup.assetsStatus();
      assetsReady.value = s.installed;
      return s.installed;
    } catch (_) {
      assetsReady.value = false;
      return false;
    }
  }

  /// 前台 Service 控制通道：防止 HyperOS 3.0 后台杀进程。
  /// 为什么用 MethodChannel 而不是 dart:io：前台 Service 是 Android 系统级概念，
  /// 必须通过原生 API 创建，Dart 侧只能通过 MethodChannel 触发。
  static const _fgChannel = MethodChannel('pipocket/engine_fg');

  /// 启动 pi（幂等：已运行则直接返回）。
  /// 成功后自动拉起前台 Service，在通知栏显示"Pi 引擎运行中"，
  /// 告知系统不要杀这个进程。
  Future<void> start() async {
    if (isRunning || status.value == EngineStatus.starting) return;
    status.value = EngineStatus.starting;
    lastError.value = null;
    try {
      final support = await EngineSetup.supportDir();
      _home = '${support.path}/pihome';
      _libs = '${support.path}/node_libs';
      _cwd = support.path;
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
      // ISSUE-013：App 侧引擎启动参数（设置页「启动参数」类，重启引擎生效）
      final extra = await _readEngineArgs(support.path);
      final extraArgs = <String>[
        ...?extra['args'] as List?,
        for (final e in ((extra['namedArgs'] as Map?) ?? const {}).entries)
          ...[e.key.toString(), e.value.toString()],
      ];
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
          ...extraEnv,
        },
      );
      status.value = EngineStatus.running;

      // 拉起前台 Service（HyperOS 保活）
      try {
        await _fgChannel.invokeMethod<bool>('startForeground');
      } catch (e) {
        // 前台 Service 启动失败不阻塞引擎（降级为无保活模式）
        debugPrint('⚠ 前台 Service 启动失败（降级）: $e');
      }

      _proc!.stdout
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .listen(_onLine, onDone: () {}, cancelOnError: false);
      _proc!.stderr
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .listen((l) => stdoutBuf.writeln('[stderr] $l'));
      _proc!.exitCode.then((code) {
        if (status.value == EngineStatus.running) {
          status.value = EngineStatus.crashed;
          lastError.value = 'pi 进程退出（code=$code）';
        }
        for (final c in _pending.values) {
          if (!c.isCompleted) {
            c.completeError(const RpcException('引擎已退出'));
          }
        }
        _pending.clear();
      });
    } catch (e) {
      status.value = EngineStatus.crashed;
      lastError.value = e.toString();
      rethrow;
    }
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
      return;
    }
    if (obj['type'] == 'response' && obj['id'] != null) {
      final c = _pending.remove(obj['id'] as String);
      if (c != null && !c.isCompleted) c.complete(obj);
    } else {
      _events.add(obj);
    }
  }

  /// 发送 RPC 命令并等待其 response（prompt/steer 等命令响应快，事件走 events 流）。
  Future<Map<String, dynamic>> rpc(Map<String, dynamic> cmd,
      {Duration timeout = const Duration(seconds: 30)}) async {
    if (!isRunning) throw const RpcException('引擎未运行');
    final id = 'r${++_seq}';
    final c = Completer<dynamic>();
    _pending[id] = c;
    _proc!.stdin.writeln(jsonEncode({...cmd, 'id': id}));
    final r = await c.future.timeout(timeout, onTimeout: () {
      _pending.remove(id);
      throw RpcException('命令超时: ${cmd['type']}');
    });
    return r as Map<String, dynamic>;
  }

  /// 停止引擎：先发 abort 命令让 pi 优雅退出，然后 kill 进程，最后关闭前台 Service。
  Future<void> stop() async {
    if (_proc == null) return;
    status.value = EngineStatus.stopped; // 先置位，exit 回调不再标记崩溃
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
}
