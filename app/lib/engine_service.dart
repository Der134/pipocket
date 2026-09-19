/// 引擎服务（ISSUE-019）：在 App 内常驻一个 pi --mode rpc 子进程。
/// 职责：进程生命周期（启动/停止/崩溃检测）、JSONL 帧拆装（按 \n 切、剥 \r）、
/// 命令 id ↔ 响应关联、事件流广播。协议事实依据 docs/rpc-probe.md / ISSUE-006。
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

  final ValueNotifier<EngineStatus> status = ValueNotifier(EngineStatus.stopped);
  final ValueNotifier<String?> lastError = ValueNotifier(null);
  /// 会话切换/新建信号（会话列表 → 聊天页刷新历史）
  final ValueNotifier<int> sessionChanged = ValueNotifier(0);

  bool get isRunning => status.value == EngineStatus.running;
  Stream<Map<String, dynamic>> get events => _events.stream;

  /// 启动 pi（幂等：已运行则直接返回）。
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
        throw const RpcException('引擎未安装：请先在引擎页完成资产安装');
      }
      _nodeBin = nodeBin.path;
      Directory(_home!).createSync(recursive: true);
      await EngineSetup.ensureLibs(); // bash 链新增库也在此补齐（幂等）
      await _ensureShellPath(nativeDir);
      _proc = await Process.start(
        _nodeBin!,
        [_cliPath!, '--mode', 'rpc'],
        workingDirectory: _cwd,
        environment: {
          ...Platform.environment,
          'LD_LIBRARY_PATH': _libs!,
          'OPENSSL_CONF': '/dev/null',
          'HOME': support.path,
          'PI_CODING_AGENT_DIR': _home!,
        },
      );
      status.value = EngineStatus.running;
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
          if (!c.isCompleted) c.completeError(const RpcException('引擎已退出'));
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

  /// ISSUE-021：把内置 bash（jniLibs 的 libbash.so）写进 settings.json 的 shellPath。
  /// 安装路径含随构建变化的哈希段（~~hash==），因此**每次启动都刷新**为当前路径；
  /// 若用户显式配置了非 libbash 的自定义 shell 则尊重之。
  Future<void> _ensureShellPath(String nativeDir) async {
    final f = File('$_home/settings.json');
    Map<String, dynamic> conf = {};
    if (f.existsSync()) {
      try {
        conf = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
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
  Future<Map<String, dynamic>> rpc(Map<String, dynamic> cmd, {Duration timeout = const Duration(seconds: 30)}) async {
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

  Future<void> stop() async {
    if (_proc == null) return;
    status.value = EngineStatus.stopped; // 先置位，exit 回调不再标记崩溃
    try {
      _proc!.stdin.writeln(jsonEncode({'type': 'abort'}));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      _proc!.kill();
    } catch (_) {}
    _proc = null;
  }

  /// 当前凭证状态（不回显 key）：读 auth.json 的顶层键名。
  Future<List<String>> authProviders() async {
    try {
      final home = await EngineSetup.piHome();
      final f = File('${home.path}/auth.json');
      if (!f.existsSync()) return const [];
      final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      return j.keys.toList();
    } catch (_) {
      return const [];
    }
  }

  /// 保存 API key（ISSUE-020）：写入 pihome/auth.json（仅 deepseek，MVP）。
  Future<void> saveApiKey(String key) async {
    final home = await EngineSetup.piHome();
    await home.create(recursive: true);
    final f = File('${home.path}/auth.json');
    Map<String, dynamic> existing = {};
    if (f.existsSync()) {
      try {
        existing = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      } catch (_) {}
    }
    existing['deepseek'] = {'type': 'api_key', 'key': key};
    await f.writeAsString(jsonEncode(existing), flush: true);
  }

  /// 列出会话文件（递归扫 pihome/sessions，兼容默认目录的项目子目录结构）。
  /// 头行格式（ISSUE-006 实测）：{"type":"session","id","timestamp","cwd"}；
  /// 标题取首个用户消息文本（只扫前 60 行，避免大文件开销）。
  Future<List<Map<String, dynamic>>> listSessions() async {
    final home = await EngineSetup.piHome();
    final root = Directory('${home.path}/sessions');
    if (!root.existsSync()) return const [];
    final out = <Map<String, dynamic>>[];
    final files = root
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .where((f) => f.path.endsWith('.jsonl'))
        .toList()
      ..sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
    for (final f in files) {
      try {
        final st = f.statSync();
        String? id, cwd, title;
        var lineNo = 0;
        await for (final line in f.openRead().transform(const Utf8Decoder(allowMalformed: true)).transform(const LineSplitter())) {
          if (++lineNo > 60) break;
          Map<String, dynamic> j;
          try {
            j = jsonDecode(line) as Map<String, dynamic>;
          } catch (_) {
            continue;
          }
          if (j['type'] == 'session') {
            id = j['id'] as String?;
            cwd = j['cwd'] as String?;
          }
          if (title == null && j['type'] == 'message') {
            // 会话文件里消息体嵌套在 message 键下（ISSUE-006 实测格式）
            final m = j['message'];
            if (m is Map && m['role'] == 'user') {
              final c = m['content'];
              if (c is String) {
                title = c;
              } else if (c is List) {
                for (final b in c) {
                  if (b is Map && b['type'] == 'text') {
                    title = b['text'] as String?;
                    break;
                  }
                }
              }
            }
          }
          if (id != null && title != null) break;
        }
        out.add({
          'file': f.path,
          'id': id ?? f.uri.pathSegments.last,
          'title': (title ?? '（无文本消息）').replaceAll(RegExp(r'\s+'), ' ').trim(),
          'cwd': cwd ?? '',
          'mtime': st.modified,
        });
      } catch (_) {}
    }
    return out;
  }

  /// 切换到指定会话文件（引擎需在运行；switch_session 实测见 ISSUE-006 #9）
  Future<void> switchSession(String path) async {
    await rpc({'type': 'switch_session', 'sessionPath': path}, timeout: const Duration(seconds: 20));
    sessionChanged.value++;
  }

  /// 新建会话
  Future<void> newSession() async {
    await rpc({'type': 'new_session'}, timeout: const Duration(seconds: 20));
    sessionChanged.value++;
  }
}
