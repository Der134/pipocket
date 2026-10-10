// ISSUE-087 回归测试：工具卡的「失败」态必须真的被渲染。
//
// 背景（2026-10-10 真机实测发现）：`ChatReducer` 早就把 `toolResult.isError` 记进 `ChatBlock.isError`，
// 但 **UI 从不读它** —— `ui/chat.dart` 的 `_badge()` 硬编码绿色「执行成功 · 0.0s ✓」，
// 于是「Tool mcp__mcpmock__echo_text not found」这种失败回执也顶着成功徽标（假成功）。
//
// 为什么写成「源码契约断言」而不是行为测试（如实说明局限）：
// `ui/chat.dart` / `chat_page.dart` 传递依赖 package:flutter（Widget/PiTokens）→ 需要 dart:ui，
// 而本机逻辑测试是**纯 dart VM**（tools/run-logic-tests.ps1，没有 flutter_tester，flutter test 起不来）。
// 所以退一步：对源码做结构化断言，挡住「isError 又不被读 / 徽标被改回恒成功 / chat_page 不再传 isError」这类回归。
// **它不覆盖运行时像素**，真机证据见 _scratch/a12-mcp-probe-2026-10-10/（A/B 截图）。
//
// 运行：dart run app/test/logic/tool_error_badge_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show Directory, File, Platform, exit;

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

/// 取 [signature] 之后的方法体（花括号配平；表达式体取到 `;`）。局限：不识别字符串里的花括号。
String bodyAfter(String src, String signature) {
  final i = src.indexOf(signature);
  if (i < 0) return '';
  final start = src.indexOf('{', i);
  final semi = src.indexOf(';', i);
  if (semi >= 0 && (start < 0 || semi < start)) return src.substring(i, semi + 1);
  if (start < 0) return '';
  var depth = 0;
  for (var j = start; j < src.length; j++) {
    final c = src[j];
    if (c == '{') {
      depth++;
    } else if (c == '}') {
      depth--;
      if (depth == 0) return src.substring(start, j + 1);
    }
  }
  return '';
}

String readLib(String name) {
  final starts = <Directory>[File.fromUri(Platform.script).parent, Directory.current];
  for (final start in starts) {
    var dir = start;
    for (var i = 0; i < 6; i++) {
      for (final p in <String>[
        '${dir.path}/lib/$name',
        '${dir.path}/app/lib/$name',
        '${dir.path}/pipocket/app/lib/$name',
      ]) {
        final f = File(p);
        if (f.existsSync()) return f.readAsStringSync();
      }
      final up = dir.parent;
      if (up.path == dir.path) break;
      dir = up;
    }
  }
  failures++;
  print('  FAIL  找不到 lib/$name');
  return '';
}

void main() {
  final chat = readLib('ui/chat.dart');
  final page = readLib('chat_page.dart');
  final reducer = readLib('chat_reducer.dart');
  if (chat.isEmpty || page.isEmpty || reducer.isEmpty) {
    print('\ntool_error_badge_test: 源文件缺失，无法断言');
    exit(1);
  }

  // ① 数据层：isError 确实被记录（既有的历史 + 实时两条路径）
  check(RegExp(r'bool isError = false;').hasMatch(reducer), 'ChatBlock 有 isError 字段');
  check(RegExp(r"isError: \(m\['isError'\] as bool\?\) \?\? false").hasMatch(reducer),
      '历史 toolResult 的 isError 被记录');
  check(RegExp(r"isError: \(e\['isError'\] as bool\?\) \?\? false").hasMatch(reducer),
      '实时 tool_execution_end 的 isError 被记录');

  // ② 组件层：PiToolCallCard 暴露 isError 参数
  check(RegExp(r'this\.isError = false,').hasMatch(chat), 'PiToolCallCard 构造有 isError 参数（默认 false）');
  check(RegExp(r'final bool isError;').hasMatch(chat), 'PiToolCallCard 有 isError 字段');

  // ③ 徽标层：isError 分支存在、且在成功返回**之前**判定，并带失败色
  final badge = bodyAfter(chat, 'Widget _badge(PiTokens t)');
  check(badge.isNotEmpty, '_badge 可定位');
  check(badge.contains('widget.isError'), '_badge 读取 widget.isError（此前从不读）');
  check(badge.contains('执行失败'), '_badge 有「执行失败」文案');
  check(badge.contains('t.errBg'), '_badge 失败态用错误底色（不再是 t.ok/t.okSoft）');
  final errIdx = badge.indexOf('widget.isError');
  // 用**代码字面量**定位成功返回（注释里也可能出现「执行成功」字样，不能拿词面比）。
  final okIdx = badge.indexOf(r"执行成功 · $secs");
  check(errIdx >= 0 && okIdx > errIdx,
      '失败分支在成功分支**之前**（否则失败仍会被判成成功）',
      'isError@$errIdx 成功字面量@$okIdx');
  // 回归形态：成功徽标仍在（不能为了修失败把成功态删掉），且底色 = **实底强调色**。
  // 依据（2026-10-10 稿实测）：22 套 `*_tablet_wide_4pane.png` 的工具卡成功徽标都是「该套 accent
  // 实底 + 对比字」（19 `#0000FF` / 21 `#D97757` / 06 `#1E88E5` / 01 `#1E56D0` 4/4 命中），
  // 原先的 `t.ok/t.okSoft` 是渲染层语义绿压过设计稿 ⇒ 改为 `t.brandBg/t.brandFg`（PiPoG = 白底黑字）。
  check(okIdx >= 0 && badge.contains('t.brandBg') && badge.contains('t.brandFg'),
      '成功徽标保留且走实底强调色（brandBg/brandFg，不再是 t.ok/t.okSoft）');

  // ④ 接线层：页面把 ChatBlock.isError 传进卡片
  check(page.contains('isError: b.isError'), 'chat_page 把 b.isError 传给 PiToolCallCard');

  if (failures > 0) {
    print('\ntool_error_badge_test: $failures 项失败');
    exit(1);
  }
  print('\ntool_error_badge_test: 全部通过');
}
