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
import 'session_files.dart';
import 'workspace_manager.dart';

/// ISSUE-075：RPC 回执的「成功位」判定。
///
/// `EngineService.rpc()`（engine_service.dart:438-440/476-488）对**任何**
/// `type == 'response'` 帧都直接 complete，**不因 `success:false` 抛异常**，
/// 所以调用方必须自己判。口径与既有对照 chat_page.dart:701 一致：
/// `r['success'] != true` 即失败（缺字段/非 Map 同样算失败）。
bool _rpcSucceeded(Object? r) => r is Map && r['success'] == true;

/// 回执非成功即抛 [RpcException]（文案由调用方 `catch` 后 toast 出来）。
///
/// 为什么需要它：会话切换/新建这条链路原来「不抛异常 ⇒ 页面当作成功」，
/// pi 回 `success:false` 时表现为**点了没反应且无任何提示**（ISSUE-075 实测）。
void _ensureRpcOk(Map<String, dynamic> r, String type) {
  if (!_rpcSucceeded(r)) {
    throw RpcException('$type 被引擎拒绝：${r['error'] ?? '未知原因'}');
  }
}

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
        String? id, cwd, title, name;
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
          if (j['type'] == 'session_info') {
            // ISSUE-095：名字可能就在头部（新建会话后立刻重命名的情形）
            final n = (j['name'] as String?)?.trim();
            if (n != null && n.isNotEmpty) name = n;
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
        // ISSUE-095：头部 60 行没有 `session_info` 时读**尾部**（pi 把重命名条目追加在末尾）。
        // 只读最后 16KB，避免把数 MB 会话整份读进来（ISSUE-040 同一取舍）。
        if (name == null) {
          RandomAccessFile? raf;
          try {
            raf = f.openSync();
            final len = raf.lengthSync();
            const tailBytes = 16 * 1024;
            final start = len > tailBytes ? len - tailBytes : 0;
            raf.setPositionSync(start);
            name = sessionNameFromTail(
                utf8.decode(raf.readSync(len - start), allowMalformed: true));
          } catch (_) {
            // 读尾失败不影响既有标题口径
          } finally {
            try {
              raf?.closeSync();
            } catch (_) {}
          }
        }
        out.add({
          'file': f.path,
          'id': id ?? f.uri.pathSegments.last,
          // ISSUE-095：重命名（`set_session_name`）在 pi 侧生效，但标题只取首条用户消息 ⇒
          // 用户「重命名后完全看不出变化」。名字优先：先看头部扫到的 `session_info`，
          // 没有再读文件**尾部**（pi 把名字追加在末尾；`getSessionName()` 也是取最后一条）。
          'title': (name ?? title ?? '（无文本消息）')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim(),
          'name': name,
          'cwd': cwd ?? '',
          'mtime': st.modified,
        });
      } catch (_) {}
    }
    return out;
  }

  /// ISSUE-040：搜索会话 —— 在 [listSessions] 结果上按 title / cwd 过滤
  /// （大小写不敏感）。**零新增 IO**：标题（首条用户消息）与 cwd 在扫描时已提取。
  /// 正文深扫（关键词在 61 行之后）明确不做——数 MB 级逐行 IO 在 UI 场景
  /// 收益/风险比不划算，见 issues/ISSUE-040.md。
  Future<List<Map<String, dynamic>>> searchSessions(String query) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return listSessions();
    final all = await listSessions();
    return all
        .where((s) =>
            (s['title'] as String).toLowerCase().contains(q) ||
            (s['cwd'] as String).toLowerCase().contains(q))
        .toList();
  }

  /// cwd 的短名（末两段），搜索结果里辨认跨工作区会话用。
  static String shortCwd(String cwd) {
    final parts = cwd.split('/').where((e) => e.isNotEmpty).toList();
    if (parts.length <= 2) return cwd.isEmpty ? '（未知工作区）' : cwd;
    return '…/${parts.sublist(parts.length - 2).join('/')}';
  }

  /// 切换到指定会话文件（引擎需在运行；switch_session 实测见 ISSUE-006 #9）。
  ///
  /// ISSUE-075：必须校验回执成功位，否则 pi 回 `success:false` 时本方法
  /// 正常返回 → 页面看起来没变、也没提示（静默 no-op）。
  ///
  /// ISSUE-092（2026-10-10 用户拍板「切换会话应同步工作区」）：pi 的 `switch_session`
  /// 采用**目标文件头行的 `cwd`** 重建 runtime ⇒ 切换后**一并同步**工作区链路
  /// （`WorkspaceManager.currentPath()` + `EngineService.cwdOverride` + `_enteredPath`），
  /// 否则页头/引擎栏显示的工作区与引擎实际 cwd 漂移（AGENTS §5.1）。
  /// 会话列表点选、克隆/分叉前的切换、`renameSession` 都走本方法 ⇒ 单点覆盖。
  Future<void> switchSession(String path) async {
    final r = await _svc.rpc({'type': 'switch_session', 'sessionPath': path},
        timeout: const Duration(seconds: 20));
    _ensureRpcOk(r, 'switch_session');
    await _syncSessionFile();
    await _syncWorkspaceForSession(path);
    sessionChanged.value++;
  }

  /// 切换会话后按**目标会话头行 cwd** 同步工作区（ISSUE-092）。
  ///
  /// 判据是纯函数 [workspaceToSync]（目标缺失/为空/与当前一致 ⇒ 不动）；
  /// 与 `/import`（`importSessionFile`）、`enterWorkspace` 同一口径：三处都写
  /// `setCurrentPath` + `cwdOverride`，保证「GUI 按钮 / `/cd` / 切会话」共用同一条链路。
  /// 失败不抛（切换本身已成功，工作区同步是尽力而为）。
  Future<bool> _syncWorkspaceForSession(String sessionPath) async {
    try {
      final f = File(sessionPath);
      if (!f.existsSync()) return false;
      final first = await f
          .openRead()
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .first;
      final target =
          workspaceToSync(parseSessionHeader(first)?.cwd, await _ws.currentPath());
      if (target == null) return false;
      await _ws.setCurrentPath(target);
      _svc.cwdOverride = target;
      _enteredPath = target;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 新建会话（ISSUE-075：与 [switchSession] 同口径校验成功位）
  Future<void> newSession() async {
    final r = await _svc.rpc({'type': 'new_session'},
        timeout: const Duration(seconds: 20));
    _ensureRpcOk(r, 'new_session');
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

  /// 主动同步一次当前会话文件路径（ISSUE-094）。
  ///
  /// 冷启动后**没有任何人写 `currentSessionFile`**（只有 switch/new/fork 会写）⇒
  /// 引擎栏「导出 HTML」抛 `Bad state: 当前没有会话文件`、会话列表也失去「当前会话」高亮。
  /// 供不自己读 `get_state` 的页面（引擎页）在刷新时补齐。
  Future<void> syncSessionFile() => _syncSessionFile();

  /// 用**已有**的 `get_state` 回执同步当前会话文件路径（ISSUE-094，省一次 RPC）。
  ///
  /// 只在不为空时写入：`sessionFile` 缺失时不覆盖既有值（真正的「无会话」清空由
  /// [switchSession] / [newSession] 里的 `_syncSessionFile()` 负责，语义不变）。
  void applyState(Map<String, dynamic>? data) {
    final f = data?['sessionFile'] as String?;
    if (f != null && f.isNotEmpty) currentSessionFile = f;
  }

  /// 重命名会话：切换过去 + set_session_name，随后切回原会话。
  Future<void> renameSession(String path, String name,
      {String? backTo}) async {
    await switchSession(path);
    final r = await _svc.rpc({'type': 'set_session_name', 'name': name},
        timeout: const Duration(seconds: 10));
    // v1.4.4：批量重命名要按成功/失败计数，不能把引擎拒绝当成改名成功（与 ISSUE-075 同口径）。
    try {
      _ensureRpcOk(r, 'set_session_name');
    } finally {
      if (backTo != null) await switchSession(backTo);
    }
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
    final r = await _svc.rpc({'type': 'export_html', 'outputPath': out},
        timeout: const Duration(seconds: 30));
    // ISSUE-075 同族（A5）：`EngineService.rpc()` 对任何 response 帧都正常返回 ⇒ 必须自己看 success，
    // 否则「导出失败但界面说已导出」= 静默假成功（比无反应更坏）。
    _ensureRpcOk(r, 'export_html');
    return out;
  }

  /// 可分叉的用户消息列表（entryId+text）。
  Future<List<Map<String, dynamic>>> forkPoints() async {
    final r = await _svc.rpc({'type': 'get_fork_messages'},
        timeout: const Duration(seconds: 15));
    // ISSUE-075 同族（A5）：失败时原来返回空表 ⇒ UI 显示「没有可分叉的用户消息」（把失败说成"没有"）。
    _ensureRpcOk(r, 'get_fork_messages');
    return ((r['data']?['messages'] as List?) ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map((m) => m.cast<String, dynamic>())
        .toList();
  }

  /// 从指定用户消息分叉（实测：fork 落盘为新会话文件并切换，见 ISSUE-006 #7）。
  Future<void> forkFrom(String entryId) async {
    final r = await _svc.rpc({'type': 'fork', 'entryId': entryId},
        timeout: const Duration(seconds: 20));
    _ensureRpcOk(r, 'fork');
    await _syncSessionFile();
    sessionChanged.value++;
  }

  /// 克隆当前分支到新会话（RPC clone 无参；ISSUE-012）。
  Future<void> cloneSession() async {
    final r = await _svc.rpc({'type': 'clone'}, timeout: const Duration(seconds: 20));
    _ensureRpcOk(r, 'clone');
    await _syncSessionFile();
    sessionChanged.value++;
  }

  // ── ISSUE-083（F3）：/import 与 /tree ─────────────────────────────

  /// 导入一份 `.jsonl` 会话文件并**切过去**（等价 pi TUI 的 `/import`；零模型调用）。
  ///
  /// 链路（RPC 无 import 命令 ⇒ 拼出来，依据 ISSUE-083 §1.2）：
  /// ① 校验首行是 pi 会话头（`{"type":"session",…,"cwd"}`）；
  /// ② 不在 pihome/sessions 里就**复制**到 `<pihome>/sessions/<slug(cwd)>/`（落位规则必须与 pi 一致）；
  /// ③ `switch_session` —— pi 会采用目标文件头行的 `cwd` 重建 runtime（既有「机制 1」）；
  /// ④ 目标 cwd ≠ 当前工作区时同步 `WorkspaceManager` 与 `cwdOverride`（[AGENTS.md](AGENTS.md) §5.1 不许漂移）。
  Future<ImportResult> importSessionFile(String srcPath) async {
    final f = File(srcPath);
    if (!f.existsSync()) {
      return ImportResult(ok: false, message: '文件不存在：$srcPath');
    }
    String first;
    try {
      first = await f
          .openRead()
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .first;
    } catch (e) {
      return ImportResult(ok: false, message: '读不了这个文件：$e');
    }
    final header = parseSessionHeader(first);
    if (header == null) {
      return ImportResult(
          ok: false,
          message: '不是 pi 会话文件（首行必须是 {"type":"session",…,"cwd":…}）：$srcPath');
    }
    if (!_svc.isRunning) {
      return ImportResult(ok: false, message: '引擎未运行，先启动引擎再导入（导入需要 switch_session）。');
    }

    final home = await EngineSetup.piHome();
    final root = '${home.path}/sessions';
    String target;
    var copied = false;
    final abs = f.absolute.path;
    if (abs.startsWith('$root/')) {
      target = abs; // 已经在会话目录里，原地使用
    } else {
      target = importTargetPath(
        sessionsRoot: root,
        cwd: header.cwd,
        sourceName: f.uri.pathSegments.isEmpty ? '' : f.uri.pathSegments.last,
        exists: (p) => File(p).existsSync(),
      );
      try {
        await Directory(File(target).parent.path).create(recursive: true);
        await f.copy(target);
        copied = true;
      } catch (e) {
        return ImportResult(ok: false, message: '复制到会话目录失败：$e');
      }
    }

    // 切换前先记下当前工作区：`switchSession` 内部会按目标会话头行 cwd 同步（ISSUE-092），
    // 回执里的「（已同步）」判据必须拿**切换前**的值比，否则永远显示未同步。
    String? curBefore;
    try {
      curBefore = await _ws.currentPath();
    } catch (_) {}
    try {
      await switchSession(target);
    } catch (e) {
      return ImportResult(
          ok: false, message: '已落位但切换失败：$e${copied ? '\n文件：$target' : ''}');
    }
    // 工作区链路同步（§5.1）：已由 `switchSession` 完成（ISSUE-092）；
    // 这里只据此生成回执文案，并做一次幂等兜底（若同步未生效则补写）。
    var wsChanged = header.cwd != (curBefore ?? header.cwd);
    try {
      if (await _ws.currentPath() != header.cwd) {
        await _ws.setCurrentPath(header.cwd);
        _svc.cwdOverride = header.cwd;
        _enteredPath = header.cwd;
        wsChanged = true;
      }
    } catch (_) {}
    return ImportResult(
      ok: true,
      message: '已导入并切换：${header.id.isEmpty ? target : header.id}\n'
          '工作区：${header.cwd}${wsChanged ? '（已同步）' : ''}'
          '${copied ? '\n已复制到会话目录：$target' : '\n文件已在会话目录内，原地使用。'}',
      path: target,
    );
  }

  /// `/tree`：会话树只读概览（`get_tree` → 纯函数汇总，ISSUE-083）。
  Future<String> treeOverview() async {
    final r = await _svc.rpc({'type': 'get_tree'},
        timeout: const Duration(seconds: 15));
    _ensureRpcOk(r, 'get_tree');
    final s = summarizeSessionTree(r['data']);
    if (s == null) {
      throw const RpcException('会话树不可读（get_tree 返回结构不符）');
    }
    return sessionTreeText(s);
  }

  /// 重命名当前会话（聊天页入口；set_session_name 作用于引擎当前会话）。
  Future<void> renameCurrent(String name) async {
    final r = await _svc.rpc({'type': 'set_session_name', 'name': name},
        timeout: const Duration(seconds: 10));
    // ISSUE-075 同族（A5）：pi 对空名回 success:false（"Session name cannot be empty"），
    // 不校验就会显示「已重命名」而名字没变。
    _ensureRpcOk(r, 'set_session_name');
    sessionChanged.value++;
  }

  // ── ISSUE-029：工作区（cwd）切换 ────────────────────────────────────

  /// 进入工作区（= 把引擎的工作目录换成 [path]）。**全程零模型调用。**
  ///
  /// 两条机制（细节与实测见 `issues/ISSUE-029.md`）：
  ///
  /// - **机制 1（首选，不重启）**：pi 的 `switch_session` 会采用目标 session 文件里
  ///   记录的 `cwd` 来重建 runtime。所以只要在该 cwd 对应的 sessions 目录里
  ///   有一个 session 文件，切过去就等于换掉了工作目录。
  ///   已有会话就直接复用（顺带把上次的对话接回来），没有就种一个空会话。
  /// - **机制 2（兜底，重启引擎）**：机制 1 不可用时（切不过去），改写
  ///   [EngineService.cwdOverride] 后重启引擎 —— 等价于 `cd /path && pi`。
  ///
  /// 为什么不放在 WorkspaceManager：切换需要 RPC 与进程控制；
  /// WorkspaceManager 只做持久化与路径计算，避免与 EngineService 循环依赖。
  Future<WorkspaceEnterResult> enterWorkspace(String path) async {
    final bad = await _ws.validate(path);
    if (bad != null) return WorkspaceEnterResult(ok: false, message: bad);

    await _ws.setCurrentPath(path);
    await _ws.clearLegacyPath();
    _svc.cwdOverride = path;

    if (!_svc.isRunning) {
      return const WorkspaceEnterResult(
          ok: true, message: '已设为工作区（引擎下次启动生效）');
    }

    try {
      final latest = await _ws.latestSessionFile(path);
      final target = latest ?? await _ws.seedSession(path);
      await switchSession(target); // 内部已同步 sessionFile 并发 sessionChanged
      _enteredPath = path;
      return WorkspaceEnterResult(
        ok: true,
        message: latest == null
            ? '已进入工作区（新会话，未重启引擎）'
            : '已进入工作区，并接回该目录最近的会话（未重启引擎）',
        reusedSession: latest != null,
      );
    } catch (e) {
      // 机制 1 失败：回退重启引擎。仍然零模型调用。
      try {
        await _svc.stop();
        await _svc.start();
        sessionChanged.value++;
        _enteredPath = path;
        return WorkspaceEnterResult(
            ok: true, message: '已进入工作区（重启引擎生效）', restarted: true);
      } catch (e2) {
        return WorkspaceEnterResult(
            ok: false, message: '切换失败：$e\n重启引擎也失败：$e2');
      }
    }
  }

  final _ws = WorkspaceManager.instance;

  /// 上一次通过 [enterWorkspace] 成功进入的目录（UI 提示用）。
  String? _enteredPath;
  String? get enteredPath => _enteredPath;
}

/// [SessionManager.importSessionFile] 的结果（失败也走返回值：路径打错/文件不是会话是常规结果）。
class ImportResult {
  const ImportResult({required this.ok, required this.message, this.path});
  final bool ok;
  final String message;

  /// 落位后的会话文件绝对路径（失败时为 null）。
  final String? path;
}

/// [SessionManager.enterWorkspace] 的结果。故意不用异常表达"校验失败"——
/// 这类失败是常规操作结果（路径打错、没权限），要能直接展示给用户。
class WorkspaceEnterResult {
  const WorkspaceEnterResult({
    required this.ok,
    required this.message,
    this.restarted = false,
    this.reusedSession = false,
  });
  final bool ok;
  final String message;

  /// 走的是机制 2（重启了引擎）。
  final bool restarted;

  /// 复用了该目录里已有的会话（而不是新种一个空的）。
  final bool reusedSession;
}
