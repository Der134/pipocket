// ISSUE-080：MCP 配置层纯逻辑测试（`pi mcp` CLI 参数构造 / list --json 解析 / OAuth URL 提取）。
// ISSUE-082（F2）：mcp.json 的 exposure / toolExposure 读写纯函数（保留字段、pi 写回语义、失败闭合）。
// 运行：powershell -File tools\run-logic-tests.ps1（本机 flutter test 起不来，走纯 dart）。
//
// 样本取自 pi 1.0.4 真机同源实测（2026-10-08，本地 CLI 输出逐字复制）；
// mcp.json 写回语义回源 `dist/extensions/mcp/config.js:123-147,181-193`（2026-10-09 本机解包复核）。
import 'dart:convert';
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
      "tools": ["search", "fetch"],
      "resources": true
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
    check(!a.resources, '无 resources 字段 ⇒ false');
    check(b.resources, 'resources:true 解析（pi 1.2.0 形态）');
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

  // ---------- ISSUE-082（F2）：mcp.json 读写 ----------

  /// 4 空格缩进 + 各类字段齐全的样本（用于验证「写 exposure 不动别的字段」）。
  const String sampleFile = '''
{
    "autoEnableCodemode": true,
    "mcpServers": {
        "demo-http": {
            "url": "https://example.com/mcp",
            "headers": {"Authorization": "Bearer X"},
            "description": "demo",
            "timeout": 30,
            "exposure": "direct",
            "toolExposure": {"*": "hidden", "special_tool": "direct"}
        },
        "demo-stdio": {
            "command": "node",
            "args": ["server.js", "--port=1"],
            "env": {"FOO": "bar"}
        },
        "proj-only": {"exposure": "hidden"}
    }
}
''';

  Map<String, dynamic> serversOf(String text) =>
      (jsonDecode(text) as Map<String, dynamic>)['mcpServers'] as Map<String, dynamic>;
  Map<String, dynamic> serverOf(String text, String name) =>
      serversOf(text)[name] as Map<String, dynamic>;
  bool throws(Object? Function() fn) {
    try {
      fn();
      return false;
    } catch (_) {
      return true;
    }
  }

  print('== mcp.json 配置视图（ISSUE-082）==');
  final view = mcpFileEntries(sampleFile);
  check(view.length == 3, '解析出 3 个条目', '实际 ${view.length}');
  check(view['demo-http']?.exposure == 'direct', '读取服务器级 exposure');
  check(view['demo-http']?.isOverride == false, 'url 条目 = 定义型');
  check(view['demo-http']?.overrideCount == 2, 'toolExposure 计数');
  check(view['demo-stdio']?.exposure == 'codemode', '缺省 exposure = codemode');
  check(view['proj-only']?.isOverride == true, '无 command/url/type = 覆盖型');
  check(mcpFileEntries('{ bad json').isEmpty, '坏 JSON ⇒ 空 map（展示层不猜）');
  check(mcpFileEntries('{"mcpServers":[]}').isEmpty, 'mcpServers 非对象 ⇒ 空 map');
  check(isMcpExposure('codemode-deferred') && !isMcpExposure('model-only'),
      '别名合法、model-only 非法（MCP 只有 4 级）');

  print('== setMcpExposureIn：保留字段（ISSUE-082）==');
  final t1 = setMcpExposureIn(sampleFile, 'demo-stdio', 'deferred');
  final s1 = serverOf(t1, 'demo-stdio');
  check(s1['exposure'] == 'deferred', '写入 exposure');
  check(s1['command'] == 'node' && (s1['args'] as List).length == 2,
      'command/args 保留（走 CLI add 会丢）');
  check((s1['env'] as Map)['FOO'] == 'bar', 'env 保留');
  check((jsonDecode(t1) as Map)['autoEnableCodemode'] == true, '顶层键保留');
  final h1 = serverOf(t1, 'demo-http');
  check((h1['headers'] as Map)['Authorization'] == 'Bearer X' && h1['timeout'] == 30,
      '其他服务器逐字保留');
  check(t1.endsWith('\n') && RegExp(r'\n {4}"mcpServers"').hasMatch(t1),
      '保留原缩进 + 末尾换行（对齐 pi editMcpServers）');

  print('== setMcpExposureIn：pi 写回语义（ISSUE-082）==');
  check(!serverOf(setMcpExposureIn(sampleFile, 'demo-http', 'codemode'), 'demo-http')
          .containsKey('exposure'),
      'codemode 写非覆盖项 ⇒ 删键（回默认，pi config.js:139-144）');
  check(serverOf(setMcpExposureIn(sampleFile, 'proj-only', 'codemode'), 'proj-only')['exposure'] ==
          'codemode',
      'codemode 写覆盖项 ⇒ 保留键');
  check(!serverOf(setMcpExposureIn(sampleFile, 'proj-only', null), 'proj-only')
          .containsKey('exposure'),
      'null ⇒ 删键');
  check(serverOf(setMcpExposureIn(sampleFile, 'proj-only', 'codemode-deferred'), 'proj-only')[
          'exposure'] ==
      'codemode',
      '别名 codemode-deferred 落盘为 codemode');
  check(!serverOf(setMcpExposureIn(sampleFile, 'demo-stdio', 'codemode-deferred'), 'demo-stdio')
          .containsKey('exposure'),
      '别名经规范化后同属「写默认 ⇒ 删键」');

  print('== setMcpExposureIn：失败闭合（ISSUE-082）==');
  check(throws(() => setMcpExposureIn(sampleFile, 'nope', 'direct')), '未知服务器 ⇒ 抛错');
  check(throws(() => setMcpExposureIn(sampleFile, 'demo-http', 'model-only')),
      'model-only ⇒ 抛错（第五级在 MCP 不可达）');
  check(throws(() => setMcpExposureIn('{ bad json', 'demo-http', 'direct')), '坏 JSON ⇒ 抛错');
  check(throws(() => setMcpExposureIn('{"mcpServers":[]}', 'demo-http', 'direct')),
      'mcpServers 非对象 ⇒ 抛错');
  check(throws(() => setMcpExposureIn('{}', 'demo-http', 'direct')), '空文件里无该服务器 ⇒ 抛错');

  print('== setMcpToolExposureIn（ISSUE-082）==');
  final t5 = setMcpToolExposureIn(sampleFile, 'demo-stdio', 'search', 'direct');
  final e5 = serverOf(t5, 'demo-stdio')['toolExposure'] as Map;
  check(e5['search'] == 'direct' && e5.length == 1, '新增工具级覆盖');
  check(serverOf(t5, 'demo-stdio')['command'] == 'node', '未动同条目其他字段');
  check(!serverOf(setMcpToolExposureIn(t5, 'demo-stdio', 'search', null), 'demo-stdio')
          .containsKey('toolExposure'),
      '删最后一条 ⇒ 删 toolExposure 键');
  final t7 = setMcpToolExposureIn(sampleFile, 'demo-stdio', 'mcp_*', 'hidden');
  check((serverOf(t7, 'demo-stdio')['toolExposure'] as Map)['mcp_*'] == 'hidden',
      '允许写含 * 的匹配式');
  final t8 = setMcpToolExposureIn(sampleFile, 'demo-http', '*', 'direct');
  final e8 = serverOf(t8, 'demo-http')['toolExposure'] as Map;
  check(e8['*'] == 'direct' && e8['special_tool'] == 'direct', '覆盖同键、保留其他覆盖');
  final t9 = setMcpToolExposureIn(sampleFile, 'demo-http', 'x_tool', 'codemode-deferred');
  check((serverOf(t9, 'demo-http')['toolExposure'] as Map)['x_tool'] == 'codemode',
      '覆盖值同样走别名归一');
  final t10 = setMcpToolExposureIn(t9, 'demo-http', 'x_tool', null);
  check(!(serverOf(t10, 'demo-http')['toolExposure'] as Map).containsKey('x_tool'),
      '删除单条覆盖后其余保留');
  check(throws(() => setMcpToolExposureIn(sampleFile, 'demo-stdio', '  ', 'direct')),
      '空工具名 ⇒ 抛错');
  check(throws(() => setMcpToolExposureIn(sampleFile, 'demo-stdio', 't', 'bogus')),
      '非法 exposure ⇒ 抛错');
  check(
      throws(() => setMcpToolExposureIn(
          '{"mcpServers":{"s":{"command":"x","toolExposure":[]}}}', 's', 't', 'direct')),
      'toolExposure 结构坏 ⇒ 抛错（不覆盖）');
  check(throws(() => setMcpToolExposureIn(sampleFile, 'nope', 't', 'direct')), '未知服务器 ⇒ 抛错');
  check(serverOf(setMcpToolExposureIn(sampleFile, 'proj-only', 't', 'direct'), 'proj-only')
          .containsKey('toolExposure'),
      '覆盖型条目同样可写工具级覆盖');
  check(throws(() => setMcpToolExposureIn('{ bad json', 'demo-http', 't', 'direct')), '坏 JSON ⇒ 抛错');

  print('');
  if (failures > 0) {
    print('mcp_config_test: $failures 项失败');
    exit(1);
  }
  print('mcp_config_test: 全部通过');
}
