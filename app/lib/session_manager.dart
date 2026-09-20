/// 会话管理器（从 EngineService 拆分）：负责会话列表扫描、切换、新建、
/// 重命名、删除、分叉、导出等操作。所有 RPC 调用委托给 EngineService.rpc()。
///
/// 为什么拆出来：
/// EngineService 原来承担进程生命周期+RPC 通信+会话管理+设置读写+凭证管理
/// 五个职责，382 行单例已经是 God Object。随着批次3 设置页全量落地，
/// 继续往里塞会失控。拆分后每个类职责单一、易于测试和维护。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'engine_service.dart';
import 'engine_setup.dart';

class SessionManager {
  SessionManager._();
  static final SessionManager instance = SessionManager._();

  final _svc = EngineService.instance;

  /// 会话切换/新建信号（会话列表 → 聊天页刷新历史）
  final ValueNotifier<int> sessionChanged = ValueNotifier(0);

  /// 当前会话文件路径（switch/new/fork 后经 get_state 更新）
  String? currentSessionFile;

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
        // 逐行扫描会话文件头部，提取会话 ID 和首个用户消息作为标题
        await for (final line in f
            .openRead()
            .transform(const Utf8Decoder(allowMalformed: true))
            .transform(const LineSplitter())) {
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
          'title': (title ?? '（无文本消息）')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim(),
          'cwd': cwd ?? '',
          'mtime': st.modified,
        });
      } catch (_) {}
    }
    return out;
  }

  /// 切换到指定会话文件（引擎需在运行；switch_session 实测见 ISSUE-006 #9）
  Future<void> switchSession(String path) async {
    await _svc.rpc({'type': 'switch_session', 'sessionPath': path},
        timeout: const Duration(seconds: 20));
    await _syncSessionFile();
    sessionChanged.value++;
  }

  /// 新建会话
  Future<void> newSession() async {
    await _svc.rpc({'type': 'new_session'},
        timeout: const Duration(seconds: 20));
    await _syncSessionFile();
    sessionChanged.value++;
  }

  /// 从 get_state 同步当前会话文件路径（内部方法）
  Future<void> _syncSessionFile() async {
    try {
      final st = await _svc.rpc({'type': 'get_state'},
          timeout: const Duration(seconds: 8));
      currentSessionFile = st['data']?['sessionFile'] as String?;
    } catch (_) {}
  }

  /// 重命名会话：切换过去 + set_session_name，随后切回原会话。
  Future<void> renameSession(String path, String name,
      {String? backTo}) async {
    await switchSession(path);
    await _svc.rpc({'type': 'set_session_name', 'name': name},
        timeout: const Duration(seconds: 10));
    if (backTo != null) await switchSession(backTo);
  }

  /// 删除会话文件（仅允许 pihome/sessions 内，防误删）。
  Future<void> deleteSession(String path) async {
    final home = await EngineSetup.piHome();
    final root =
        Directory('${home.path}/sessions').resolveSymbolicLinksSync();
    final f = File(path);
    if (!f.existsSync() || !f.resolveSymbolicLinksSync().startsWith(root)) {
      throw const RpcException('仅允许删除会话目录内的文件');
    }
    await f.delete();
  }

  /// 导出当前会话为 HTML → pihome/exports/`id`.html，返回绝对路径。
  Future<String> exportHtml(String sessionId) async {
    final home = await EngineSetup.piHome();
    final dir = Directory('${home.path}/exports');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final out = '${dir.path}/$sessionId.html';
    await _svc.rpc({'type': 'export_html', 'outputPath': out},
        timeout: const Duration(seconds: 30));
    return out;
  }

  /// 可分叉的用户消息列表（entryId+text）。
  Future<List<Map<String, dynamic>>> forkPoints() async {
    final r = await _svc.rpc({'type': 'get_fork_messages'},
        timeout: const Duration(seconds: 15));
    return ((r['data']?['messages'] as List?) ?? const [])
        .whereType<Map>()
        .map((m) => m.cast<String, dynamic>())
        .toList();
  }

  /// 从指定用户消息分叉（实测：fork 落盘为新会话文件并切换，见 ISSUE-006 #7）。
  Future<void> forkFrom(String entryId) async {
    await _svc.rpc({'type': 'fork', 'entryId': entryId},
        timeout: const Duration(seconds: 20));
    await _syncSessionFile();
    sessionChanged.value++;
  }

  /// 克隆当前分支到新会话（RPC clone 无参；ISSUE-012）。
  Future<void> cloneSession() async {
    await _svc.rpc({'type': 'clone'}, timeout: const Duration(seconds: 20));
    await _syncSessionFile();
    sessionChanged.value++;
  }

  /// 重命名当前会话（聊天页入口；set_session_name 作用于引擎当前会话）。
  Future<void> renameCurrent(String name) async {
    await _svc.rpc({'type': 'set_session_name', 'name': name},
        timeout: const Duration(seconds: 10));
    sessionChanged.value++;
  }
}
