// ISSUE-094 回归测试：冷启动后必须有人写 `currentSessionFile`（否则引擎栏导出报 Bad state、会话页无高亮）。
//
// 为什么是「源码契约」测试：修复点是页面生命周期（聊天页 get_state 回执、引擎页 refresh）→ 依赖 flutter，
// 纯 dart VM 跑不到。行为判据靠真机 A/B（`_scratch/paid-batch-a-2026-10-10/README.md` §10）：
//   冷启动直点导出 = `Bad state: 当前没有会话文件` → 修复后 = `已导出 …html`。
//
// 运行：dart run app/test/logic/session_file_sync_test.dart（或 tools/run-logic-tests.ps1）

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
  final sm = readLib('session_manager.dart');
  final chat = readLib('chat_page.dart');
  final engine = readLib('ui/engine_page.dart');
  if (sm.isEmpty || chat.isEmpty || engine.isEmpty) {
    print('\nsession_file_sync_test: 源文件缺失');
    exit(1);
  }

  print('== session_manager：两条同步入口 ==');
  check(sm.contains('Future<void> syncSessionFile()'), '公开 syncSessionFile()（拉 get_state）');
  check(sm.contains('bool applyState(Map<String, dynamic>? data, SessionReadTicket ticket)'),
      '公开 applyState(data)（用已有回执，省 RPC）');
  final apply = bodyAfter(sm, 'bool applyState(Map<String, dynamic>? data, SessionReadTicket ticket)');
  check(apply.contains("data?['sessionFile']"), 'applyState 读 sessionFile 字段');
  check(apply.contains('f.isNotEmpty') || apply.contains('f != null &&'),
      'applyState 只在非空时写入（不覆盖既有值）');
  check(sm.contains('Future<void> _syncSessionFile()'), '内部 _syncSessionFile 仍在（switch/new 用）');

  print('== 聊天页：get_state 回执顺手补齐（零额外 RPC）==');
  final refresh = bodyAfter(chat, 'Future<void> _refreshState()');
  check(refresh.contains('applyState(data, ticket)'), '_refreshState 调 applyState(data, ticket)');
  final iState = refresh.indexOf("'get_state'");
  check(iState >= 0 && refresh.indexOf('applyState(data, ticket)') > iState,
      'applyState 在 get_state 之后调用（回执已到手）');
  check(apply.contains('if (!accepts(ticket)) return false'), '提交前校验统一 revision 和进程代际');
  check(refresh.contains('serial == _refreshSerial') && refresh.contains('_sess.accepts(ticket)'),
      '聊天刷新同时校验本页序号和管理器 revision');
  check(refresh.contains('if (!valid()) return;'), '历史提交前丢弃过期刷新');

  print('== 引擎页：refresh 补齐（用户不进聊天页也能导出）==');
  final er = bodyAfter(engine, 'Future<void> refresh()');
  check(er.contains('_sess.syncSessionFile()'), 'EnginePageModel.refresh 调 syncSessionFile()');
  check(engine.contains('当前没有会话文件') && engine.contains('exportHtml'),
      '导出入口仍以 currentSessionFile 为准（未改判据）');

  if (failures > 0) {
    print('\nsession_file_sync_test: $failures 项失败');
    exit(1);
  }
  print('\nsession_file_sync_test: 全部通过');
}
