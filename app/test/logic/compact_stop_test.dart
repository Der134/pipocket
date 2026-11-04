// A3 残余回归测试：手动「立即压缩上下文」进行中必须有可用的停止键。
//
// 背景（TODO A3 残余，2026-10-10 用户拍板「现在就做」）：
// 压缩走 `compact` RPC，App 侧超时 10 分钟；此前**压缩期间没有任何停止入口**
// （输入区的停止键只在 `_streaming` 时出现），用户在中止前只能干等。
// pi 1.0.4 侧已确认可取消：RPC `abort` → `session.abort()` → `abortCompaction()`
// （`dist/modes/rpc/rpc-mode.js:327`；`dist/core/agent-session.js:1905-1916,2294`），
// 中止后 compact 抛 `Compaction cancelled`（同文件 :2199/:2229）。
//
// 为什么写成「源码契约断言 + 纯函数断言」而不是行为测试（如实说明局限）：
// `chat_page.dart` / `ui/chat.dart` 依赖 package:flutter（需要 dart:ui），
// 而本机逻辑测试是**纯 dart VM**（flutter test 起不来，见 LESSONS L8 / T4）。
// 纯函数部分（`compactFailureText`）是真断言；源码部分是结构断言，挡回归。
// **它不覆盖运行时像素/点击**，真机证据见本版交付记录与 _scratch/ 证据。
//
// 运行：dart run app/test/logic/compact_stop_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show Directory, File, Platform, exit;

import '../../lib/compact_receipt.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

/// 从常见起点向上找 `lib/<name>`（与 tool_error_badge_test 同口径）。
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
  // 1) 纯函数：中止/取消类错误必须映射成可读文案，而不是裸回显。
  print('== compactFailureText（纯函数） ==');
  check(compactFailureText('Compaction cancelled') == '已取消压缩（上下文未改动）',
      'Compaction cancelled ⇒ 已取消压缩');
  check(compactFailureText('Request was aborted') == '已取消压缩（上下文未改动）',
      'aborted ⇒ 已取消压缩');
  check(compactFailureText('Nothing to compact') == '会话太小，无需压缩（未调用模型）',
      'Nothing to compact ⇒ 小会话短路文案');
  check(compactFailureText('429 rate limit') == '压缩失败: 429 rate limit',
      '其它错误仍如实回显（前辍压缩失败）');

  // 2) 源码契约：状态位、停止键可见性、finally 复位。
  final page = readLib('chat_page.dart');
  print('== chat_page.dart 接线契约 ==');
  check(page.contains('bool _compacting = false;'), '新增 _compacting 状态位');
  check(page.contains('setState(() => _compacting = true);'), '压缩开始置 _compacting=true');
  check(page.contains('setState(() => _compacting = false);'), '压缩结束复位（finally）');
  check(page.contains('streaming: !_sess.isBusy && (_streaming || _compacting || _svc.hasRunBarrier)'),
      '压缩期间 composer 视为运行中 ⇒ 停止键可见');
  check(page.contains("stopSemanticLabel: _compacting ? '停止压缩' : '停止生成'"),
      '停止键语义标签随场景切换（A7 无障碍）');
  check(page.contains('压缩中…可点右侧停止取消'), '压缩中的输入提示给出停止路径');
  check(page.contains('_toast(compactFailureText(err));') &&
          page.contains("_toast(compactFailureText(redactForUi(e)));"),
      '失败/异常两路都走 compactFailureText');
  final sessions = readLib('session_manager.dart');
  check(page.contains('_sess.abortRun()') && sessions.contains("_svc.rpc({'type': 'abort'}, expected: ticket.engine)"),
      '_stop() 经会话守卫发送带归属的 abort RPC');

  final ui = readLib('ui/chat.dart');
  print('== ui/chat.dart 契约 ==');
  check(ui.contains("this.stopSemanticLabel = '停止生成'"), 'PiComposer 新增 stopSemanticLabel（默认不变）');
  check(ui.contains('semanticLabel: stopSemanticLabel'), '停止键使用传入标签（不再硬编码）');

  if (failures > 0) {
    print('\ncompact_stop_test: $failures 项失败');
    exit(1);
  }
  print('\ncompact_stop_test: 全部通过');
}
