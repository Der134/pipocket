// ISSUE-080（MCP 管理 UI）— 服务层：把 pi 1.0.4 的 `pi mcp` **一次性 CLI 通道**
// 接到 App 的 UI 上。
//
// 为什么走 CLI 而不是 RPC：`pi mcp` 是 pi 的内建扩展命令，走 RPC 需要先发 `prompt "/mcp ..."`
// 再由扩展消费（disposition=handled），链路更长且依赖命令表缓存；而 App 本来就有
// 「一次性 CLI」通道（`EngineService.runCli`，AGENTS §5.1 明示两条通道刻意分离）——
// `mcp list/add/remove/login/logout` 正是一次性命令，用 CLI 是原配。
//
// 变更生效：`mcp.json` 由 pi 在**会话启动时**读取 ⇒ UI 明确提示「重启引擎生效」。
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show MethodChannel;

import 'engine_service.dart';
import 'engine_setup.dart';
import 'mcp_config.dart';
import 'workspace_manager.dart';

/// CLI 调用结果（原始输出必须保留：pi 的报错本身就是诊断依据）。
typedef McpResult = ({int code, String output});

class McpManager {
  McpManager._();

  static final EngineService _svc = EngineService.instance;

  /// 跑一条 `pi mcp ...` 命令并收集全部输出行。
  ///
  /// 双层超时：`runCli` 自己的超时会 kill 子进程；这里再包一层 `Future.timeout`
  /// —— 真机踩过「CLI 未返回 ⇒ 页面 `_busy` 永久置灰、按钮点不动」（手机端复现）。
  static Future<McpResult> _run(List<String> args, {Duration? timeout}) async {
    final buf = StringBuffer();
    final limit = timeout ?? const Duration(seconds: 90);
    try {
      final code = await _svc
          .runCli(args, timeout: limit, onLine: (l) => buf.writeln(l))
          .timeout(limit + const Duration(seconds: 5));
      return (code: code, output: buf.toString());
    } on TimeoutException {
      return (
        code: -1,
        output: '${buf.toString()}\n⚠ CLI 超时未返回（${limit.inSeconds}s），已解除占用',
      );
    }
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

  /// 用系统浏览器打开链接（原生 ACTION_VIEW）。返回 false = 拉不起（调用方降级为「已复制链接」）。
  static Future<bool> openInBrowser(String url) async {
    try {
      final ok = await const MethodChannel('pipocket/storage')
          .invokeMethod<bool>('openUrl', <String, Object>{'url': url});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 设计稿（`mcp_drawer`）：保存后「重启引擎生效」——停一次再启一次。
  /// 失败静默（引擎页有完整的启停与自愈反馈，MCP 页只负责触发）。
  static Future<void> restartEngine() async {
    final svc = EngineService.instance;
    try {
      if (svc.isRunning) await svc.stop();
      await svc.start();
    } catch (_) {}
  }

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

  /// **快读**用户级 `pihome/mcp.json` 的服务器数量（纯文件读，不起 CLI、不连网）。
  /// 引擎栏角标用它，避免为一次刷新等 `mcp list` 的连接超时。
  static Future<int> configuredCount() async {
    try {
      final home = await EngineSetup.piHome();
      final f = File('${home.path}/mcp.json');
      if (!f.existsSync()) return 0;
      return mcpConfigNames(f.readAsStringSync()).length;
    } catch (_) {
      return 0;
    }
  }

  /// **慢探测**：`pi mcp list --json` 里 state 正常的服务器数（= 设计稿的「MCP 活跃节点」）。
  /// 失败/超时返回 null（调用方保留上次值或退回配置数，不猜 0）。
  static Future<int?> activeCount() async {
    try {
      final r = await list();
      if (r.servers.isEmpty && r.result.code != 0) return null;
      return r.servers.where((s) => s.isOk).length;
    } catch (_) {
      return null;
    }
  }
}
