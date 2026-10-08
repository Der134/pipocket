// ISSUE-080（MCP 管理 UI）— 纯 Dart 配置层：`pi mcp list --json` 解析、CLI 参数构造、
// OAuth URL 提取。**不依赖 Flutter**（本机 `flutter test` 起不来，逻辑测试走纯 dart）。
//
// 证据（pi 1.0.4 实测，2026-10-08）：
//   `pi mcp list --json` →
//     {"servers":[{name,scope,source,enabled,exposure,transport,state,tools[],error?}],"errors":[]}
//   `pi mcp add <name> [--url <u> | -- <cmd> [args...]] [--env K=V] [--header K=V]
//                [--exposure M] [--description T] [-l]`
//   `pi mcp remove <name> [-l]` / `pi mcp login <name>` / `pi mcp logout <name>`
//   mcp.json → {"mcpServers":{name:{url|command+args, env?, headers?, exposure?, description?}}}
import 'dart:convert';

/// 暴露模式（与 `pi mcp add --exposure` 取值一致；default = codemode）。
const List<String> mcpExposures = <String>['codemode', 'deferred', 'direct', 'hidden'];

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
    this.error,
  });

  final String name;
  final String scope; // global | project
  final String source; // mcp.json 路径
  final bool enabled;
  final String exposure; // codemode | deferred | direct | hidden
  final String transport; // stdio: "cmd args"；http: url
  final String state; // ok | failed | ...
  final List<String> tools;
  final String? error;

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
        error: j['error'] == null ? null : '${j['error']}',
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
