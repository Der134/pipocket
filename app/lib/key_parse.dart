/// API Key 剪贴板解析（ISSUE-020/020+phase-20 修正）——纯函数，无 flutter 依赖。
///
/// 为什么独立成文件（ISSUE-033）：纯逻辑必须能被 `app/test/logic/` 的纯 dart
/// 脚本直接 import（本机 flutter_tester 起不来）。原来它住在 provider_card.dart
/// 里，而 UI 文件 import flutter，纯 dart 脚本一 import 就连坐 dart:ui 直接失败
/// —— 之前的 verify-parse.dart 只能把实现抄一份，抄写体必然漂移。
library;

/// 解析用户粘贴的 key，**保守优先**：宁可原样返回让下游报错，
/// 也不能"智能"改写用户的有效输入（phase-20 的教训：无条件 split('=') 会把
/// 含 `=` 的合法 key 腰斩，症状正是"某供应商不能用"）。
///
/// 规则：
/// - 仅当整体形如 `[export ]大写名=值` 才剥壳（名字要求 `[A-Z][A-Z0-9_]*`，
///   避免把用户真正含 `=` 的 key 误判成赋值语句）；
/// - 剥壳后右侧**完整保留**（内部等号不动）；
/// - 只剥**成对**的首尾引号，单边引号不动；
/// - 多行 / 空值 / 残缺赋值（`NAME=`）返回 null；
/// - 其余情况原样返回，**绝不碰等号**。
String? parsePastedKey(String rawInput) {
  final raw = rawInput.trim();
  if (raw.isEmpty || raw.contains('\n')) return null;

  var key = raw;
  final assign = RegExp(r'^(?:export\s+)?[A-Z][A-Z0-9_]*\s*=\s*(.*)$');
  final m = assign.firstMatch(raw);
  if (m != null) {
    final value = m.group(1)!.trim();
    if (value.isEmpty) return null;
    key = value;
  }

  if (key.length >= 2) {
    final first = key[0];
    final last = key[key.length - 1];
    if ((first == '"' && last == '"') || (first == "'" && last == "'")) {
      key = key.substring(1, key.length - 1).trim();
    }
  }
  return key.isEmpty ? null : key;
}
