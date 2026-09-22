// ISSUE-033 正式逻辑测试：parsePastedKey 保守性（收编自 _scratch/verify-parse.dart）。
// 与 _scratch 版的区别：这里 import 的是 lib/key_parse.dart 的**真实现**，
// 不是抄写体 —— 源码改动测试立刻跟着变，不再漂移。
//
// 运行：dart run app/test/logic/key_parse_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;

import '../../lib/key_parse.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

void main() {
  // 基础形态
  check(parsePastedKey('sk-abc123') == 'sk-abc123', '纯 key 原样返回');
  check(parsePastedKey('  sk-abc123  ') == 'sk-abc123', '两侧空白剥掉');
  check(parsePastedKey('"sk-abc"') == 'sk-abc', '成对双引号剥掉');
  check(parsePastedKey("'sk-abc'") == 'sk-abc', '成对单引号剥掉');
  check(parsePastedKey('export K=sk-abc123') == 'sk-abc123', 'export 赋值剥壳');
  check(parsePastedKey('KIMI_API_KEY=sk-abc') == 'sk-abc', '大写名赋值剥壳');

  // phase-20 回归：含 '=' 的 key 绝不能被腰斩
  check(parsePastedKey('sk-abc123=def456') == 'sk-abc123=def456',
      '含单个等号的 key 原样保留（截断 bug 回归）');
  check(parsePastedKey('sk-a=b=c') == 'sk-a=b=c', '多个等号全保留');
  check(parsePastedKey('abc+/123xyz=') == 'abc+/123xyz=', '结尾等号不剥、不判空');

  // 赋值语句右侧含等号：完整保留
  check(parsePastedKey('K=sk-a=b') == 'sk-a=b', '赋值右侧内部等号保留');

  // 保守性：不像赋值的不剥
  check(parsePastedKey('foo=bar') == 'foo=bar', '小写名不误判为赋值（不剥）');
  check(parsePastedKey('a=') == 'a=', '小写名=不剥壳');
  check(parsePastedKey('export kimi=abc') == 'export kimi=abc', '小写名带 export 也不剥');

  // 无效输入
  check(parsePastedKey('') == null, '空串返回 null');
  check(parsePastedKey('   ') == null, '纯空白返回 null');
  check(parsePastedKey('sk-a\nsk-b') == null, '多行返回 null');
  check(parsePastedKey('KIMI_API_KEY=') == null, '残缺赋值（右侧为空）返回 null');
  check(parsePastedKey('"sk-abc') == '"sk-abc', '单边引号不动');

  // 大小写边界
  check(parsePastedKey('Export K=abc') == 'Export K=abc', 'Export 首字母大写不算赋值语句');

  // 收编自 clipboard_key_test（ISSUE-022 旧版 flutter_test 风格，本机跑不起来，
  // 该文件已删）：以下三条是旧文件独有，新文件原先没有，补齐后新文件为其超集。
  check(parsePastedKey('KIMI_API_KEY = sk-abc123') == 'sk-abc123', '等号两侧空格照剥');
  check(parsePastedKey('Kimi=abc') == 'Kimi=abc', '首字母大写名不算赋值');
  check(parsePastedKey('export K="sk-abc123"') == 'sk-abc123', 'export + 引号组合剥干净');

  if (failures > 0) {
    print('\nkey_parse_test: $failures 项失败');
    exit(1);
  }
  print('\nkey_parse_test: 全部通过');
}
