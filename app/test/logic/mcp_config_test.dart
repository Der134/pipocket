// ISSUE-080：MCP 配置层纯逻辑测试（`pi mcp` CLI 参数构造 / list --json 解析 / OAuth URL 提取）。
// 运行：powershell -File tools\run-logic-tests.ps1（本机 flutter test 起不来，走纯 dart）。
//
// 样本取自 pi 1.0.4 真机同源实测（2026-10-08，本地 CLI 输出逐字复制）。
import 'dart:io' show exit;

import '../../lib/mcp_config.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

/// `pi mcp list --json` 的真实输出（含 state/tools/error 三种字段形态）。
const String sampleList = '''
Added global MCP server "demo-http" in mcp.json.
{
  "servers": [
    {
      "name": "demo-http",
      "scope": "global",
      "source": "/data/user/0/com.pipocket.pipoc/files/pihome/mcp.json",
      "enabled": true,
      "exposure": "codemode",
      "transport": "https://example.com/mcp",
      "state": "failed",
      "tools": [],
      "error": "MCP HTTP request failed with status 405"
    },
    {
      "name": "demo-stdio",
      "scope": "project",
      "source": "/storage/emulated/0/pi agent/default/.pi/mcp.json",
      "enabled": false,
      "exposure": "hidden",
      "transport": "node server.js --port 1",
      "state": "ok",
      "tools": ["search", "fetch"]
    }
  ],
  "errors": []
}
''';

void main() {
  print('== mcp list --json 解析 ==');
  final servers = parseMcpList(sampleList);
  check(servers.length == 2, '解析出 2 个服务器', '实际 ${servers.length}');
  if (servers.length == 2) {
    final a = servers[0];
    final b = servers[1];
    check(a.name == 'demo-http', 'HTTP 名解析', a.name);
    check(a.isHttp, 'url 形态识别为 http');
    check(!a.isOk, 'failed 不算 ok');
    check(a.error != null && a.error!.contains('405'), 'error 原文保留');
    check(b.name == 'demo-stdio', 'stdio 名解析', b.name);
    check(!b.isHttp, 'stdio 不判为 http');
    check(b.isOk, 'ok 形态识别');
    check(b.tools.length == 2 && b.tools.first == 'search', 'tools 列表解析');
    check(b.scope == 'project', 'scope 解析');
    check(!b.enabled, 'enabled=false 解析');
    check(b.exposure == 'hidden', 'exposure 解析');
  }

  print('== 容错 ==');
  check(parseMcpList('No MCP servers configured.').isEmpty, '无 JSON → 空列表');
  check(parseMcpList('{"servers": [1,2]}').isEmpty, '非对象条目被丢弃');
  check(parseMcpList('{"servers": "x"}').isEmpty, 'servers 非数组 → 空列表');
  check(parseMcpList('{ bad json').isEmpty, '坏 JSON → 空列表（不抛）');

  print('== buildMcpAddArgs：stdio ==');
  final stdio = buildMcpAddArgs(
    name: 'demo',
    command: 'npx',
    args: ['-y', '@modelcontextprotocol/server-everything'],
    env: {'FOO': 'bar'},
    exposure: 'deferred',
    description: 'demo',
  );
  check(
      stdio.join(' ') ==
          'mcp add demo --env FOO=bar --exposure deferred --description demo -- npx -y '
              '@modelcontextprotocol/server-everything',
      'stdio 参数顺序与分隔符',
      stdio.join(' '));

  print('== buildMcpAddArgs：http ==');
  final http = buildMcpAddArgs(
    name: 'remote',
    url: 'https://example.com/mcp',
    exposure: 'direct',
  );
  check(http.join(' ') == 'mcp add remote --url https://example.com/mcp --exposure direct',
      'http 形态不含 -- 分隔', http.join(' '));

  print('== buildMcpAddArgs：非法输入 ==');
  var threw = false;
  try {
    buildMcpAddArgs(name: '  ');
  } catch (_) {
    threw = true;
  }
  check(threw, '空名称抛 ArgumentError');
  threw = false;
  try {
    buildMcpAddArgs(name: 'x');
  } catch (_) {
    threw = true;
  }
  check(threw, 'stdio 缺命令抛 ArgumentError');
  final badExposure = buildMcpAddArgs(name: 'x', command: 'echo', exposure: 'bogus');
  check(!badExposure.contains('bogus'), '未知 exposure 不写入参数');

  print('== OAuth URL 提取 ==');
  check(
      extractLoginUrl('Open this URL to sign in:\n  https://auth.example.com/authorize?x=1&y=2\n'
              'Waiting for callback...') ==
          'https://auth.example.com/authorize?x=1&y=2',
      '提取首个 http(s) URL');
  check(extractLoginUrl('No URL here') == null, '无 URL → null');

  print('== 项目级 mcp.json 名称索引 ==');
  final names = mcpConfigNames('{"mcpServers":{"b":{},"a":{"url":"https://x"}}}');
  check(names.join(',') == 'a,b', '名称排序', names.join(','));
  check(mcpConfigNames('{"mcpServers":[]}').isEmpty, 'mcpServers 非对象 → 空');
  check(mcpConfigNames('not json').isEmpty, '坏 JSON → 空');

  print('== 暴露模式文案 ==');
  check(mcpExposures.join(',') == 'codemode,deferred,direct,hidden', '模式集合与 CLI 一致');
  check(mcpExposureLabel('hidden').contains('停用'), 'hidden 文案标明停用');
  check(mcpExposureLabel('weird') == 'weird', '未知模式原样返回');

  print('');
  if (failures > 0) {
    print('mcp_config_test: $failures 项失败');
    exit(1);
  }
  print('mcp_config_test: 全部通过');
}
