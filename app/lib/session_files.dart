/// 会话文件纯函数（ISSUE-083 F3：`/import` 与 `/tree`）——**无 flutter 依赖**，
/// 纯 dart 测试直接 import（本机 `flutter test` 起不来，见 `tools/run-logic-tests.ps1`）。
///
/// 两块：
/// 1. **导入校验与落位**：pi 会话文件 = JSONL，首行 `{"type":"session",version,id,timestamp,cwd}`
///    （格式实测见 `session_manager.dart:51-52` 与 `issues/ISSUE-006.md`）；
///    落位目录必须与 pi 的 `getDefaultSessionDirPath` 一致，否则「切过去之后新会话写在哪」
///    会跟「会话列表扫哪」对不上（复用 `workspace_paths.dart` 的 `sessionSlug`）。
/// 2. **会话树汇总**：RPC `get_tree` 返回 `[{entry, children[]}, …]` 的根数组 + `leafId`
///    （pi `core/session-manager.js:1115-1151`）；本文件只做**计数与当前路径**，不做可视化。
///
/// ⚠️ 已知不可达（ISSUE-083 §4）：TUI `/tree` 的「就地切换分支」= `AgentSession.navigateTree()`，
/// 只经 `commandContextActions` 开放给**扩展**（`dist/modes/rpc/rpc-mode.js:240-248`），**不在 RPC 命令表里**；
/// App 侧能做的只有只读概览 + 经 `fork` 另存为新会话文件（`rpc-mode.js` `case "fork"`）。
library;

import 'dart:convert';

import 'safe_paths.dart' show requireFileName;

import 'workspace_paths.dart' show sessionSlug;

/// pi 会话文件的头行（JSONL 第一行）。
class SessionHeader {
  const SessionHeader({
    required this.id,
    required this.cwd,
    this.version,
    this.timestamp,
  });

  final String id;
  final String cwd;
  final int? version;
  final String? timestamp;
}

/// 解析会话文件首行；**不是** pi 会话（坏 JSON / `type != "session"` / 缺 `cwd`）返回 null。
SessionHeader? parseSessionHeader(String firstLine) {
  try {
    final j = jsonDecode(firstLine.trim());
    if (j is! Map<String, dynamic>) return null;
    if (j['type'] != 'session') return null;
    final cwd = j['cwd'];
    if (cwd is! String || cwd.trim().isEmpty) return null;
    return SessionHeader(
      id: '${j['id'] ?? ''}',
      cwd: cwd,
      version: j['version'] is int ? j['version'] as int : null,
      timestamp: j['timestamp'] == null ? null : '${j['timestamp']}',
    );
  } catch (_) {
    return null;
  }
}

/// 切换会话后**是否需要同步工作区**（ISSUE-092 / 2026-10-10 用户拍板「切换会话应同步工作区」）。
///
/// 背景：pi 的 `switch_session` 会用**目标会话文件头行的 `cwd`** 重建 runtime ⇒ 若 App 侧
/// 不跟着改 `WorkspaceManager.currentPath()` / `EngineService.cwdOverride`，页头与引擎栏
/// 显示的工作区就和引擎实际 cwd 漂移（[AGENTS.md](AGENTS.md) §5.1 不许漂移）。
///
/// 返回需要切到的目标路径；**null = 不要动**（目标 cwd 缺失/为空，或与当前工作区逐字相同）。
String? workspaceToSync(String? headerCwd, String? currentPath) {
  final target = headerCwd?.trim() ?? '';
  if (target.isEmpty) return null;
  if (target == (currentPath?.trim() ?? '')) return null;
  return target;
}

/// 导入落位路径：`<sessionsRoot>/<slug(cwd)>/<原文件名>`；重名时追加 `-2`、`-3`…
///
/// [exists] 由调用方注入（纯函数不碰 IO）；[sourceName] 为空时回落 `imported.jsonl`。
String importTargetPath({
  required String sessionsRoot,
  required String cwd,
  required String sourceName,
  required bool Function(String path) exists,
}) {
  final slug = sessionSlug(cwd);
  final base = sourceName.trim().isEmpty ? 'imported.jsonl' : sourceName.trim();
  requireFileName(base);
  final lower = base.toLowerCase();
  final stem = lower.endsWith('.jsonl') ? base.substring(0, base.length - 6) : base;
  final ext = lower.endsWith('.jsonl') ? base.substring(base.length - 6) : '.jsonl';
  var name = '$stem$ext';
  var n = 2;
  while (exists('$sessionsRoot/$slug/$name')) {
    name = '$stem-$n$ext';
    n++;
  }
  return '$sessionsRoot/$slug/$name';
}

/// 会话树汇总（只读数字，供 `/tree` 展示）。
class SessionTreeSummary {
  const SessionTreeSummary({
    required this.entryCount,
    required this.rootCount,
    required this.branchTips,
    required this.forkPoints,
    required this.currentPathLength,
    required this.currentLeafId,
    required this.offPathEntries,
  });

  /// 在册条目数（不含会话头行；分支上的条目都算）。
  final int entryCount;

  /// 根节点数（正常会话 = 1；断链条目也会成为根 ⇒ >1 说明文件有异常）。
  final int rootCount;

  ///「分支端点」= 没有子节点的节点数（一条分支的末端）。
  final int branchTips;

  ///「分叉点」= 子节点数 ≥ 2 的节点数（从这里长出了多条后续路径）。
  final int forkPoints;

  /// 当前分支（根 → 当前叶）的条目数。
  final int currentPathLength;

  /// pi 报告的当前叶 id（空串 = 未报告）。
  final String currentLeafId;

  /// **不在**当前分支上的条目数（= 其它分支的内容）。
  final int offPathEntries;

  bool get hasBranches => branchTips > 1 || forkPoints > 0;
}

/// 由 `get_tree` 的 `data`（`{tree: [...], leafId: "…"}`）汇总；结构不符返回 null。
SessionTreeSummary? summarizeSessionTree(Object? data) {
  if (data is! Map) return null;
  final tree = data['tree'];
  if (tree is! List) return null;
  final leafId = '${data['leafId'] ?? ''}';

  var entryCount = 0;
  var rootCount = 0;
  var branchTips = 0;
  var forkPoints = 0;
  final parentOf = <String, String?>{};

  // 迭代遍历（大会话防递归爆栈；与 pi getTree 的迭代风格一致）。
  final stack = <Map<dynamic, dynamic>>[];
  for (final node in tree) {
    if (node is Map) {
      rootCount++;
      stack.add(node);
    }
  }
  while (stack.isNotEmpty) {
    final node = stack.removeLast();
    entryCount++;
    final entry = node['entry'];
    final id = (entry is Map) ? '${entry['id'] ?? ''}' : '';
    if (entry is Map) {
      parentOf[id] = entry['parentId'] == null ? null : '${entry['parentId']}';
    }
    final kids = node['children'];
    final childCount = (kids is List) ? kids.length : 0;
    if (childCount == 0) branchTips++;
    if (childCount >= 2) forkPoints++;
    if (kids is List) {
      for (final k in kids) {
        if (k is Map) stack.add(k);
      }
    }
  }

  // 当前分支长度：从 leafId 沿 parentId 上溯（父不在表里则停）。
  var pathLength = 0;
  var cursor = leafId;
  final seen = <String>{};
  while (cursor.isNotEmpty && parentOf.containsKey(cursor) && seen.add(cursor)) {
    pathLength++;
    cursor = parentOf[cursor] ?? '';
  }

  return SessionTreeSummary(
    entryCount: entryCount,
    rootCount: rootCount,
    branchTips: branchTips,
    forkPoints: forkPoints,
    currentPathLength: pathLength,
    currentLeafId: leafId,
    offPathEntries: entryCount - pathLength,
  );
}

/// 会话名（ISSUE-095）：pi 的 `set_session_name` 会往会话文件里**追加**一条
/// `{"type":"session_info","id","parentId","timestamp","name"}`；pi 自己的 `getSessionName()`
/// 是**从后往前找最后一条**（`core/session-manager.js`），这里同口径。
///
/// 返回最后一条非空 `name`（已 trim）；没有 ⇒ null。
String? sessionNameFromLines(Iterable<String> lines) {
  String? found;
  for (final line in lines) {
    if (!line.contains('"session_info"')) continue;
    try {
      final j = jsonDecode(line);
      if (j is Map && j['type'] == 'session_info') {
        final n = (j['name'] as String?)?.trim();
        if (n != null && n.isNotEmpty) found = n; // 不看 early-return：**后写的覆盖先写的**
      }
    } catch (_) {
      // 坏行跳过：会话文件尾部可能有半行（并发写）
    }
  }
  return found;
}

/// 从文件**尾部文本块**里取会话名（ISSUE-095）——列表页只读 tail 时用。
///
/// 首行可能是被截断的半行 ⇒ 只有在**不是**以 `{` 开头时才丢弃。
String? sessionNameFromTail(String tail) {
  if (tail.isEmpty) return null;
  var lines = tail.split('\n');
  if (lines.isNotEmpty && lines.first.trim().isNotEmpty && !lines.first.trimLeft().startsWith('{')) {
    lines = lines.sublist(1);
  }
  return sessionNameFromLines(lines);
}

/// 会话列表按工作区过滤（A9，2026-10-10）。
///
/// [onlyCurrent] = false ⇒ **原样返回**（默认行为不变）；
/// true ⇒ 只保留 `cwd` 与 [currentCwd] 逐字相同的会话；[currentCwd] 为空/未知时**不过滤**（保守，宁可多显示）。
List<Map<String, dynamic>> filterSessionsByWorkspace(
    List<Map<String, dynamic>> sessions, String? currentCwd, bool onlyCurrent) {
  if (!onlyCurrent) return sessions;
  final cur = (currentCwd ?? '').trim();
  if (cur.isEmpty) return sessions;
  return sessions
      .where((s) => '${s['cwd'] ?? ''}'.trim() == cur)
      .toList();
}

/// 会话列表**按工作区聚簇**（A9 余项，2026-10-10）。
///
/// 背景：列表按 `mtime` 降序返回，而渲染侧「相邻 cwd 不同才换组头」⇒ 会出现
/// `default / Download / default` 三段组头（同一工作区被拆开）。
///
/// 规则：**簇顺序 = 各簇内最新会话的先后**（输入是 mtime 降序 ⇒ 首次出现的顺序即簇顺序），
/// **簇内保持输入顺序**（仍最新在前）。输入不足 2 条时原样返回。
List<Map<String, dynamic>> orderSessionsByWorkspace(
    List<Map<String, dynamic>> sessions) {
  if (sessions.length < 2) return sessions;
  final order = <String>[];
  final buckets = <String, List<Map<String, dynamic>>>{};
  for (final s in sessions) {
    final cwd = '${s['cwd'] ?? ''}'.trim();
    var b = buckets[cwd];
    if (b == null) {
      order.add(cwd);
      b = <Map<String, dynamic>>[];
      buckets[cwd] = b;
    }
    b.add(s);
  }
  return [for (final k in order) ...buckets[k]!];
}

/// `/tree` 的展示文案（纯函数，便于断言）。
String sessionTreeText(SessionTreeSummary s) {
  final b = StringBuffer('会话树概览（只读，零模型调用）：\n');
  b.writeln('  • 在册条目：${s.entryCount} 条（含所有分支）');
  b.writeln('  • 分支端点：${s.branchTips} 个；分叉点：${s.forkPoints} 个');
  b.writeln('  • 当前分支（根→当前叶）：${s.currentPathLength} 条');
  if (s.rootCount > 1) {
    b.writeln('  ⚠ 根节点 ${s.rootCount} 个（>1 说明文件里有断链条目）');
  }
  b.writeln(s.offPathEntries == 0
      ? '  • 当前位置：当前分支之外没有其它条目'
      : '  • 当前位置：当前分支之外还有 ${s.offPathEntries} 条其它分支的条目');
  b.writeln('');
  b.writeln(s.hasBranches
      ? '切分支：长按聊天里的用户消息 → 「分叉」（RPC fork 会**另存为新会话文件**并切过去）。'
      : '还没有分支。长按任意用户消息 → 「分叉」可以开一条新分支。');
  b.writeln('说明：TUI 的 `/tree` 就地切分支走 pi 内部 API（`navigateTree`），'
      '该 API 只对扩展开放、不在 RPC 命令表里 ⇒ App 侧只能「只读概览 + fork 新建分支」（ISSUE-083 §4）。');
  return b.toString();
}
