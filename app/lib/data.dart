/// 批次2 静态页假数据：字段名与 PRD §3.4 数据结构一致，
/// 批次3 接入桥接时按同名字段替换为真实 RPC/REST 数据。
enum BlockKind { text, thinking, tool }

class FakeBlock {
  const FakeBlock._(this.kind, this.text, this.toolName, this.args, this.output, this.seconds);

  const FakeBlock.text(String t) : this._(BlockKind.text, t, null, null, null, null);
  const FakeBlock.thinking(String t, String secs) : this._(BlockKind.thinking, t, null, null, null, secs);
  const FakeBlock.tool(String name, String a, String out, String secs)
      : this._(BlockKind.tool, null, name, a, out, secs);

  final BlockKind kind;
  final String? text, toolName, args, output, seconds;
}

class FakeMessage {
  const FakeMessage(this.role, this.blocks);
  final String role; // user | assistant
  final List<FakeBlock> blocks;
}

const fakeMessages = <FakeMessage>[
  FakeMessage('user', [
    FakeBlock.text('帮我看看 bridge/server.js 里 WS 断线为什么没有重连'),
  ]),
  FakeMessage('assistant', [
    FakeBlock.thinking('用户报告 WS 断线后没有重连。先看 server.js 中 ws.on("close") 的处理，'
        '发现 close 回调直接 return，没有安排重连定时器……', '4.2s'),
    FakeBlock.tool('bash', 'node --test tests/reconnect.test.js',
        '▶ tests/reconnect\n  ✔ server reconnects within 3s (1023ms)\n'
        '  ✔ buffers messages during reconnect\n✔ 3 passed', '1.8s'),
    FakeBlock.text('问题在 server.js:87：close 回调里直接 return 了，没有安排重连定时器。'
        '已修复并补了一条 3 秒重连的测试，3 个测试全部通过。\n'
        '改动摘要 +6 −1（文件改动在电脑端，此处仅展示摘要）'),
  ]),
];

class FakeSession {
  const FakeSession(this.name, this.when, this.count, this.cost, this.model);
  final String name, when, cost, model;
  final int count;
}

const fakeSessions = <FakeSession>[
  FakeSession('重构登录模块', '2 小时前', 32, r'$0.41', 'deepseek-v4-pro'),
  FakeSession('修复 flaky 测试', '昨天', 12, r'$0.09', 'deepseek-v4-flash'),
  FakeSession('RPC 桥接调研', '前天', 8, r'$0.03', 'deepseek-v4-pro'),
];

const fakeTools = <(String, bool)>[
  ('read', true), ('bash', true), ('powershell', true), ('edit', true),
  ('write', true), ('grep', false), ('find', false), ('ls', false),
];
