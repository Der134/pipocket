// ISSUE-080（MCP 管理 UI）+ ISSUE-082（F2 工具暴露管理）— 纯 Dart 配置层：
// `pi mcp list --json` 解析、CLI 参数构造、OAuth URL 提取、**mcp.json 的 exposure/toolExposure 读写**。
// **不依赖 Flutter**（本机 `flutter test` 起不来，逻辑测试走纯 dart）。
//
// 证据（pi 1.0.4 实测，2026-10-08；源码回源 2026-10-09，`_scratch/pi-dist-inspect-2026-10-09/`）：
//   `pi mcp list --json` →
//     {"servers":[{name,scope,source,enabled,exposure,transport,state,tools[],error?,override?}],"errors":[]}
//   `pi mcp add <name> [--url <u> | -- <cmd> [args...]] [--env K=V] [--header K=V]
//                [--exposure M] [--description T] [-l]`
//   `pi mcp remove <name> [-l]` / `pi mcp login <name>` / `pi mcp logout <name>`
//   mcp.json → {"mcpServers":{name:{url|command+args, env?, headers?, exposure?, description?,
//                                   toolExposure?{工具名或匹配式: exposure}}}}
//   ⚠️ `pi mcp` **没有** `--tool-exposure`（cli.js:212-225），且 `mcp add` 同名会**整体替换**条目
//   （config.js:152-162）⇒ 改既有服务器的 exposure/toolExposure 只能**直写 mcp.json**（ISSUE-082 §5）。
//   写回语义逐条对齐 pi 的 `updateMcpServerConfig`（config.js:123-147,181-193）：见 `setMcpExposureIn`。
import 'dart:convert';

/// 暴露模式（与 `pi mcp add --exposure` 取值一致；default = codemode）。
const List<String> mcpExposures = <String>['codemode', 'deferred', 'direct', 'hidden'];

/// 旧暴露名 → 当前名（pi `MCP_EXPOSURE_ALIASES`，`core/mcp-servers.js:39`）。
const Map<String, String> mcpExposureAliases = <String, String>{
  'codemode-deferred': 'codemode',
};

/// 规范化暴露值：已知别名换成当前名，其余原样返回（校验交给 [isMcpExposure]）。
String mcpExposureCanonical(String mode) => mcpExposureAliases[mode] ?? mode;

/// 是否为 pi 认可的暴露值（含别名）。写文件前必须过这一关——非法值会让 pi 整条跳过该服务器
/// （`core/mcp-servers.js:149-158` 校验 → `config.js:83-87` 跳过 + 记 errors）。
bool isMcpExposure(String mode) => mcpExposures.contains(mcpExposureCanonical(mode));

/// 暴露模式的中文短标（UI 用；文案对齐设计稿 `mcp_drawer` 的下拉项）。
String mcpExposureLabel(String mode) => switch (mode) {
      'codemode' => 'codemode（脚本内可调）',
      'deferred' => 'deferred（按需加载）',
      'direct' => 'direct（直接作为模型工具可用）',
      'hidden' => 'hidden（不暴露 = 停用）',
      _ => mode,
    };

/// 一个 MCP 服务器的**运行态**（来自 `pi mcp list --json`）。
class McpServer {
  const McpServer({
    required this.name,
    required this.scope,
    required this.source,
    required this.enabled,
    required this.exposure,
    required this.transport,
    required this.state,
    required this.tools,
    this.resources = false,
    this.error,
    this.overridePath,
  });

  final String name;
  final String scope; // global | project
  final String source; // mcp.json 路径
  final bool enabled;
  final String exposure; // codemode | deferred | direct | hidden
  final String transport; // stdio: "cmd args"；http: url
  final String state; // ok | failed | ...
  final List<String> tools;

  /// pi 1.2.0 起 `pi mcp list --json` 用 `resources: true` 表示服务器提供 resources
  /// （不再返回 resources/resourceTemplates 计数）。
  final bool resources;
  final String? error;

  /// 项目级 `.pi/mcp.json` 覆盖该服务器时的覆盖文件路径（pi `list --json` 的 `override` 字段）。
  /// 非 null ⇒ 暴露策略由项目文件决定，App（只写全局）改不动 ⇒ UI 必须禁用编辑。
  final String? overridePath;

  bool get isHttp => transport.startsWith('http://') || transport.startsWith('https://');
  bool get isOk => state == 'ok' || state == 'ready' || state == 'connected';

  factory McpServer.fromJson(Map<String, dynamic> j) => McpServer(
        name: '${j['name'] ?? ''}',
        scope: '${j['scope'] ?? 'global'}',
        source: '${j['source'] ?? ''}',
        enabled: j['enabled'] != false,
        exposure: '${j['exposure'] ?? 'codemode'}',
        transport: '${j['transport'] ?? ''}',
        state: '${j['state'] ?? 'unknown'}',
        tools: (j['tools'] as List?)?.map((e) => '$e').toList() ?? const <String>[],
        resources: j['resources'] == true,
        error: j['error'] == null ? null : '${j['error']}',
        overridePath: j['override'] == null ? null : '${j['override']}',
      );
}

/// `pi mcp list --json` 输出 → 服务器列表。
///
/// 容忍 CLI 前后夹杂的提示行（取首个 `{` 到末个 `}`）；解析失败返回空列表
/// （调用方据 raw 文本展示原因，不静默吞掉）。
List<McpServer> parseMcpList(String output) {
  final start = output.indexOf('{');
  final end = output.lastIndexOf('}');
  if (start < 0 || end <= start) return const <McpServer>[];
  try {
    final j = jsonDecode(output.substring(start, end + 1));
    if (j is! Map<String, dynamic>) return const <McpServer>[];
    final raw = j['servers'];
    if (raw is! List) return const <McpServer>[];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(McpServer.fromJson)
        .toList();
  } catch (_) {
    return const <McpServer>[];
  }
}

/// 构造 `pi mcp add` 参数。`url` 非空 = HTTP 形态；否则走 stdio（必须给 `command`）。
List<String> buildMcpAddArgs({
  required String name,
  String? url,
  String? command,
  List<String> args = const <String>[],
  Map<String, String> env = const <String, String>{},
  Map<String, String> headers = const <String, String>{},
  String? exposure,
  String? description,
  bool local = false,
}) {
  final n = name.trim();
  if (n.isEmpty) throw ArgumentError('服务器名不能为空');
  final out = <String>['mcp', 'add', n];
  if (local) out.add('-l');
  final u = url?.trim() ?? '';
  if (u.isNotEmpty) {
    out
      ..add('--url')
      ..add(u);
  }
  env.forEach((k, v) {
    out
      ..add('--env')
      ..add('$k=$v');
  });
  headers.forEach((k, v) {
    out
      ..add('--header')
      ..add('$k=$v');
  });
  if (exposure != null && mcpExposures.contains(exposure)) {
    out
      ..add('--exposure')
      ..add(exposure);
  }
  final d = description?.trim() ?? '';
  if (d.isNotEmpty) {
    out
      ..add('--description')
      ..add(d);
  }
  if (u.isEmpty) {
    final c = command?.trim() ?? '';
    if (c.isEmpty) throw ArgumentError('stdio 服务器需要命令');
    out
      ..add('--')
      ..add(c)
      ..addAll(args.where((a) => a.isNotEmpty));
  }
  return out;
}

/// 从 `pi mcp login` 输出里提取可复制的授权 URL。
///
/// 首版策略（用户 2026-10-08 拍板）：复制 URL + 由 pi 自身尝试拉起浏览器；
/// 提取失败返回 null（UI 展示原始输出，不猜）。
String? extractLoginUrl(String output) {
  final m = RegExp(r'https?://[^\s"<>()]+').firstMatch(output);
  return m?.group(0);
}

/// 从 `pi mcp login` 输出里提取**设备授权码**（设计稿 `mcp_oauth` 弹窗的大号验证码）。
///
/// pi 的 OAuth 走设备码/回调混合：有验证码时形如 `WDJB-72KP`（两组 4 位大写字母数字）。
/// 找不到返回 null（UI 只显示 URL，不编造验证码）。
String? extractDeviceCode(String output) {
  final dash = RegExp(r'\b([A-Z0-9]{4}-[A-Z0-9]{4})\b').firstMatch(output);
  if (dash != null) return dash.group(1);
  final plain = RegExp(r'[Cc]ode[:\s]+([A-Z0-9]{6,10})\b').firstMatch(output);
  return plain?.group(1);
}

/// 项目级 `.pi/mcp.json` 里的服务器名（只读展示用；解析失败返回空列表）。
List<String> mcpConfigNames(String jsonText) {
  try {
    final j = jsonDecode(jsonText);
    if (j is! Map<String, dynamic>) return const <String>[];
    final servers = j['mcpServers'];
    if (servers is! Map<String, dynamic>) return const <String>[];
    return servers.keys.map((e) => e.toString()).toList()..sort();
  } catch (_) {
    return const <String>[];
  }
}

// ---------- mcp.json 的配置视图与写回（ISSUE-082 F2） ----------
//
// `pi mcp list --json` **读不回**用户配置的 `toolExposure`（它只从「已连接工具的生效暴露」反推，
// `extensions/mcp/cli.js:369-376`）⇒ 要**显示/编辑**配置值，必须直接读 mcp.json 原文。

/// mcp.json 里一个服务器条目的**配置视图**（不含凭证类字段的加工，只取暴露相关的三样）。
class McpFileEntry {
  const McpFileEntry({
    required this.exposure,
    required this.toolExposure,
    required this.isOverride,
  });

  /// 服务器级 exposure（已规范化；缺省 `codemode`）。
  final String exposure;

  /// 工具级覆盖：`工具名或含 * 的匹配式 → exposure`（值已规范化；保持文件中的书写序）。
  final Map<String, String> toolExposure;

  /// 覆盖型条目（无 `command`/`url`/`type`）= 只覆盖同名全局条目的
  /// `enabled`/`exposure`/`toolExposure`（`extensions/mcp/config.js:36-40`）。
  final bool isOverride;

  int get overrideCount => toolExposure.length;
}

/// 解析 mcp.json 原文 → `服务器名 → 配置视图`。解析失败 / 结构不符 ⇒ 空 map（展示层不猜）。
Map<String, McpFileEntry> mcpFileEntries(String jsonText) {
  try {
    final j = jsonDecode(jsonText);
    if (j is! Map<String, dynamic>) return const <String, McpFileEntry>{};
    final servers = j['mcpServers'];
    if (servers is! Map<String, dynamic>) return const <String, McpFileEntry>{};
    final out = <String, McpFileEntry>{};
    servers.forEach((name, raw) {
      if (raw is! Map<String, dynamic>) return;
      final ov = <String, String>{};
      final te = raw['toolExposure'];
      if (te is Map) {
        te.forEach((k, v) {
          if (v is String) ov['$k'] = mcpExposureCanonical(v);
        });
      }
      out[name] = McpFileEntry(
        exposure: mcpExposureCanonical('${raw['exposure'] ?? 'codemode'}'),
        toolExposure: ov,
        isOverride: _isOverrideEntry(raw),
      );
    });
    return out;
  } catch (_) {
    return const <String, McpFileEntry>{};
  }
}

/// 覆盖型条目判据（pi `isOverride`）：没有 `command` / `url` / `type`。
bool _isOverrideEntry(Map<String, dynamic> entry) =>
    entry['command'] == null && entry['url'] == null && entry['type'] == null;

/// 解析 mcp.json 原文（写回前的闸门）。空文本按空对象处理；坏 JSON / 结构不符 ⇒ 抛
/// `FormatException`（**拒绝写坏文件**，不静默覆盖）。
Map<String, dynamic> _decodeMcpJson(String jsonText) {
  final t = jsonText.trim();
  if (t.isEmpty) return <String, dynamic>{};
  final j = jsonDecode(t);
  if (j is! Map<String, dynamic>) {
    throw const FormatException('mcp.json 顶层必须是对象');
  }
  final servers = j['mcpServers'];
  if (servers != null && servers is! Map<String, dynamic>) {
    throw const FormatException('mcp.json 的 mcpServers 必须是对象');
  }
  return j;
}

/// 取出必须存在的服务器条目（不存在 / 非对象 ⇒ `ArgumentError`，不新建）。
Map<String, dynamic> _requireMcpServer(Map<String, dynamic> j, String server) {
  final servers = j['mcpServers'];
  final entry = servers is Map<String, dynamic> ? servers[server] : null;
  if (entry is! Map<String, dynamic>) {
    throw ArgumentError('mcp.json 未定义 MCP 服务器「$server」');
  }
  return entry;
}

/// 编回 JSON 文本：保留原文件的缩进风格 + 末尾换行（与 pi `editMcpServers` 同款，`config.js:190-192`）。
String _encodeMcpJson(Map<String, dynamic> j, String originalText) {
  final indent = RegExp(r'^([ \t]+)\S', multiLine: true).firstMatch(originalText)?.group(1) ?? '  ';
  return '${JsonEncoder.withIndent(indent).convert(j)}\n';
}

/// 写回服务器级 `exposure`（ISSUE-082）。返回**新的 mcp.json 文本**（调用方负责落盘）。
///
/// 与 pi `updateMcpServerConfig` 对齐（`extensions/mcp/config.js:139-144`）：
/// - `exposure == null` ⇒ 删除该键（回到 pi 默认 = `codemode`）；
/// - `"codemode"` 写进**非覆盖型**条目 ⇒ 同样**删除该键**（pi 的写回行为，保持文件最小）；
/// - 其余合法值 ⇒ 显式写入；
/// - 非法值 / 服务器不存在 / 坏 JSON ⇒ 抛错（**不落盘**）。
String setMcpExposureIn(String jsonText, String server, String? exposure) {
  final j = _decodeMcpJson(jsonText);
  final entry = _requireMcpServer(j, server);
  final value = exposure?.trim();
  final canonical = value == null || value.isEmpty ? null : mcpExposureCanonical(value);
  if (canonical != null && !mcpExposures.contains(canonical)) {
    throw ArgumentError('未知 exposure「$exposure」（可选：${mcpExposures.join(' / ')}）');
  }
  if (canonical == null || (canonical == 'codemode' && !_isOverrideEntry(entry))) {
    entry.remove('exposure');
  } else {
    entry['exposure'] = canonical;
  }
  return _encodeMcpJson(j, jsonText);
}

/// 写回单条工具级覆盖 `toolExposure[pattern]`（ISSUE-082）。返回**新的 mcp.json 文本**。
///
/// - `pattern`（工具名或含 `*` 的匹配式）为空 ⇒ `ArgumentError`；
/// - `exposure == null` ⇒ 删除该条覆盖；
/// - 删除后 map 为空 ⇒ 一并删除 `toolExposure` 键；
/// - 非法值 / 服务器不存在 / `toolExposure` 结构坏 / 坏 JSON ⇒ 抛错（**不落盘**）。
String setMcpToolExposureIn(
    String jsonText, String server, String pattern, String? exposure) {
  final j = _decodeMcpJson(jsonText);
  final entry = _requireMcpServer(j, server);
  final key = pattern.trim();
  if (key.isEmpty) throw ArgumentError('工具名 / 匹配式不能为空');
  final value = exposure?.trim();
  final canonical = value == null || value.isEmpty ? null : mcpExposureCanonical(value);
  if (canonical != null && !mcpExposures.contains(canonical)) {
    throw ArgumentError('未知 exposure「$exposure」（可选：${mcpExposures.join(' / ')}）');
  }
  final cur = entry['toolExposure'];
  final map = <String, dynamic>{};
  if (cur is Map) {
    cur.forEach((k, v) => map['$k'] = v);
  } else if (cur != null) {
    throw ArgumentError('mcp.json 的 toolExposure 必须是对象（当前：${cur.runtimeType}）');
  }
  if (canonical == null) {
    map.remove(key);
  } else {
    map[key] = canonical;
  }
  if (map.isEmpty) {
    entry.remove('toolExposure');
  } else {
    entry['toolExposure'] = map;
  }
  return _encodeMcpJson(j, jsonText);
}
