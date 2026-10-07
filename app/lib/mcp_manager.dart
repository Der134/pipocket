// ISSUE-080（MCP 管理 UI）— 服务层：把 pi 1.0.4 的 `pi mcp` **一次性 CLI 通道**
// 接到 App 的 UI 上。
//
// 为什么走 CLI 而不是 RPC：`pi mcp` 是 pi 的内建扩展命令，走 RPC 需要先发 `prompt "/mcp ..."`
// 再由扩展消费（disposition=handled），链路更长且依赖命令表缓存；而 App 本来就有
// 「一次性 CLI」通道（`EngineService.runCli`，AGENTS §5.1 明示两条通道刻意分离）——
// `mcp list/add/remove/login/logout` 正是一次性命令，用 CLI 是原配。
//
// 变更生效：`mcp.json` 由 pi 在**会话启动时**读取 ⇒ UI 明确提示「重启引擎生效」。
import 'dart:io';

import 'engine_service.dart';
import 'mcp_config.dart';
import 'workspace_manager.dart';

/// CLI 调用结果（原始输出必须保留：pi 的报错本身就是诊断依据）。
typedef McpResult = ({int code, String output});

class McpManager {
  McpManager._();

  static final EngineService _svc = EngineService.instance;

  /// 跑一条 `pi mcp ...` 命令并收集全部输出行。
  static Future<McpResult> _run(List<String> args, {Duration? timeout}) async {
    final buf = StringBuffer();
    final code = await _svc.runCli(
      args,
      timeout: timeout ?? const Duration(seconds: 90),
      onLine: (l) => buf.writeln(l),
    );
    return (code: code, output: buf.toString());
  }

  /// 列出服务器（含运行态 state/tools/error）。
  static Future<({List<McpServer> servers, McpResult result})> list() async {
    final r = await _run(<String>['mcp', 'list', '--json']);
    return (servers: parseMcpList(r.output), result: r);
  }

  /// 新增/替换一个服务器（stdio 或 HTTP）。首版只写全局文件（项目级只读，用户拍板）。
  static Future<McpResult> add({
    required String name,
    String? url,
    String? command,
    List<String> args = const <String>[],
    Map<String, String> env = const <String, String>{},
    String? exposure,
    String? description,
  }) {
    final cliArgs = buildMcpAddArgs(
      name: name,
      url: url,
      command: command,
      args: args,
      env: env,
      exposure: exposure,
      description: description,
    );
    return _run(cliArgs);
  }

  /// 删除服务器。
  static Future<McpResult> remove(String name) =>
      _run(<String>['mcp', 'remove', name]);

  /// OAuth 登录：pi 会自己尝试拉起浏览器；App 负责把输出里的 URL 复制给用户兜底。
  static Future<McpResult> login(String name) => _run(
        <String>['mcp', 'login', name, '--timeout', '90'],
        timeout: const Duration(seconds: 120),
      );

  /// 清除已存 OAuth 凭证。
  static Future<McpResult> logout(String name) => _run(<String>['mcp', 'logout', name]);

  /// 项目级 `.pi/mcp.json` 原文（**只读展示**，用户 2026-10-08 拍板：首版不写项目文件）。
  /// 返回 (路径, 内容)；文件不存在时内容为 null。
  static Future<({String path, String? text})> projectConfig() async {
    var root = '';
    try {
      root = await WorkspaceManager.instance.currentPath() ??
          await WorkspaceManager.instance.defaultPath();
    } catch (_) {}
    if (root.isEmpty) return (path: '.pi/mcp.json', text: null);
    final f = File('$root/.pi/mcp.json');
    if (!f.existsSync()) return (path: f.path, text: null);
    try {
      return (path: f.path, text: f.readAsStringSync());
    } catch (_) {
      return (path: f.path, text: null);
    }
  }
}
