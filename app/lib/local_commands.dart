/// 聊天框的本地命令（ISSUE-029 阶段 2）。
///
/// ## 一条硬约定：以 `/` 开头的输入**永远不会发给模型**
///
/// 命中本地命令 → 本地执行；未命中 → 回一条本地提示（列出可用命令），
/// **而不是把 `/cd /foo` 当普通消息发出去** —— 那样既没有效果，又白白产生一次
/// 模型调用。用户打 `/` 开头本来就是在跟 App 说话，不是跟模型说话。
///
/// 真想把 `/xxx` 当普通文本发给模型：**在最前面加一个空格**（写在 help 里，
/// 因为这是唯一不会让用户"看到的和发出去的不一致"的转义方式）。
///
/// ## 为什么这些命令不转发给 pi
///
/// pi 在 RPC 模式下**不解析文本形式的斜杠命令**（RPC 有自己的 `compact` /
/// `set_model` 等命令，`chat_page` 已按 UI 入口调用）。所以本地命令表是 App
/// 自己的东西，不是 pi 命令的代理。零模型调用是设计目标，不是副作用。
library;

/// 一条本地命令。
class LocalCommand {
  const LocalCommand(this.name, this.args, this.help);
  final String name; // 不含前导 /
  final String args; // 参数提示，空串 = 无参数
  final String help;
}

const kLocalCommands = <LocalCommand>[
  LocalCommand('cd', '<目录>',
      '进入工作区：切到指定目录（会话按目录分组保存）。不带参数则打开目录选择器。'),
  LocalCommand('pwd', '', '显示当前工作区目录。'),
  LocalCommand('ws', '', '列出最近用过的工作区。'),
  LocalCommand('import', '<会话文件.jsonl>',
      '导入一份 pi 会话文件（JSONL）并切过去；跨工作区的会话会连工作区一起切。'),
  LocalCommand('tree', '', '显示会话树概览（分支端点/分叉点/当前分支）；切分支用长按消息 →「分叉」。'),
  LocalCommand('help', '', '显示这份本地命令列表。'),
];

/// 解析结果。
class ParsedCommand {
  const ParsedCommand({required this.name, required this.arg, required this.known});
  final String name; // 小写，不含 /
  final String arg; // 原样保留（路径里可能有空格），仅去掉首尾空白
  final bool known; // 是否在 [kLocalCommands] 里
}

/// 解析本地命令；不是命令（不以 `/` 开头）时返回 null。
///
/// 注意参数**只 trim 首尾**，中间的空格保留 —— 路径里可能有空格
/// （Android 上 `/storage/emulated/0/我的 项目` 很常见）。
ParsedCommand? parseLocalCommand(String text) {
  if (!text.startsWith('/')) return null;
  final body = text.substring(1);
  if (body.trim().isEmpty) {
    return const ParsedCommand(name: '', arg: '', known: false);
  }
  final i = body.indexOf(RegExp(r'\s'));
  final name = (i < 0 ? body : body.substring(0, i)).toLowerCase().trim();
  final arg = i < 0 ? '' : body.substring(i + 1).trim();
  return ParsedCommand(
    name: name,
    arg: arg,
    known: kLocalCommands.any((c) => c.name == name),
  );
}

/// 输入框提示用：以 [prefix] 开头的命令（prefix 不含 /）。
List<LocalCommand> commandsMatching(String prefix) {
  final q = prefix.toLowerCase();
  return kLocalCommands.where((c) => c.name.startsWith(q)).toList();
}

/// 把用户输入解析成绝对路径（纯函数，便于离线验证）。
///
/// 支持：
/// - 绝对路径：`/sdcard/Documents`
/// - 相对路径：相对**当前工作区**（`sub`、`./sub`）
/// - `..` 上跳、`.` 当前、重复斜杠折叠
///
/// 不解析 `~` —— Android 上 App 没有"家目录"这个对用户有意义的概念，
/// 猜错了比不猜更糟。`~` 会原样拼在 base 后面，最终校验时自然报"目录不存在"。
String resolveToAbsolute(String raw, String base) {
  var p = raw.trim();
  if (p.isEmpty) return base;
  if (!p.startsWith('/')) p = '$base/$p';
  final parts = <String>[];
  for (final seg in p.split('/')) {
    if (seg.isEmpty || seg == '.') continue;
    if (seg == '..') {
      if (parts.isNotEmpty) parts.removeLast();
      continue;
    }
    parts.add(seg);
  }
  return '/${parts.join('/')}';
}

/// `/help` 的正文。
String helpText() {
  final b = StringBuffer('本地命令（不消耗模型额度）：\n');
  for (final c in kLocalCommands) {
    b.writeln('  /${c.name}${c.args.isEmpty ? '' : ' ${c.args}'}  —  ${c.help}');
  }
  b.writeln('\n把 `/` 开头的文字当普通消息发给模型：在最前面加一个空格。');
  return b.toString();
}
