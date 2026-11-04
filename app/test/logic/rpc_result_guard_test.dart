// ISSUE-075 回归测试：会话「切换/新建」链路的 RPC 回执成功位校验，
// 以及「同会话点击不再静默 no-op」。
//
// 背景（ISSUE-075）：引擎运行中单击会话行完全无反应、连一条 snackbar 都没有。
// 两个静默点：① `_continue()` 的同会话守卫直接 `return`；② `switchSession()`
// 不校验 `r['success']`（`EngineService.rpc()` 对任何 response 帧都正常返回）。
//
// 为什么这里写成「源码契约断言」而不是行为测试（如实说明局限）：
// `session_manager.dart` / `ui/sessions_page.dart` 传递依赖 package:flutter
// （ValueNotifier/InkWell）→ 需要 dart:ui，而本机逻辑测试是**纯 dart VM**
// （tools/run-logic-tests.ps1，没有 flutter_tester，flutter test 起不来）。
// import 它们直接编译失败（实测报 `'Offset' isn't a type`）。所以退一步：
// 对源码做结构化断言，挡住「守卫被删掉 / 被判成恒真 / 提示被拿掉」这类回归。
// **它不覆盖运行时行为**，真机行为仍需 ISSUE-075 复现步骤在设备上复验。
//
// 运行：dart run app/test/logic/rpc_result_guard_test.dart（或 tools/run-logic-tests.ps1）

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

/// 取 [signature] 对应的函数/方法体：既支持 `{...}` 块（按花括号配平），
/// 也支持 `=> expr;` 表达式体（此时第一条语句以 `;` 结束、且早于任何 `{`）。
/// 注意：不识别字符串字面量里的花括号；本文件断言的目标代码里没有裸花括号，
/// 已知局限见文件头。
String bodyAfter(String src, String signature) {
  final i = src.indexOf(signature);
  if (i < 0) return '';
  final start = src.indexOf('{', i);
  final semi = src.indexOf(';', i);
  // 表达式体（`=> ...;`）：`;` 先到，或根本没有 `{`。
  if (semi >= 0 && (start < 0 || semi < start)) {
    return src.substring(i, semi + 1);
  }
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

/// 读 app/lib 下的源文件。
///
/// 路径不依赖调用方 CWD：从「脚本位置」和「当前目录」两处起，各自向上最多 6 层，
/// 逐层尝试 `<dir>/lib`、`<dir>/app/lib`、`<dir>/pipocket/app/lib` 三种后缀
/// （覆盖 `dart run` 把 Platform.script 指向 .dart_tool 缓存 / 从仓库根或 app 目录调用）。
String readLib(String name) {
  final starts = <Directory>[
    File.fromUri(Platform.script).parent,
    Directory.current,
  ];
  final candidates = <String>[];
  for (final start in starts) {
    var dir = start;
    for (var i = 0; i < 6; i++) {
      candidates.add('${dir.path}/lib/$name');
      candidates.add('${dir.path}/app/lib/$name');
      candidates.add('${dir.path}/pipocket/app/lib/$name');
      final up = dir.parent;
      if (up.path == dir.path) break;
      dir = up;
    }
  }
  for (final p in candidates) {
    final f = File(p);
    if (f.existsSync()) return f.readAsStringSync();
  }
  failures++;
  print('  FAIL  找不到 lib/$name，尝试过：');
  for (final p in candidates) {
    print('          $p');
  }
  return '';
}

void main() {
  final sm = readLib('session_manager.dart');
  final sp = readLib('ui/sessions_page.dart');
  if (sm.isEmpty || sp.isEmpty) {
    print('\nrpc_result_guard_test: 源文件缺失，无法断言');
    exit(1);
  }

  // ── ① 成功位判定（ISSUE-075 建议修法 2/3 的核心） ─────────────────────
  final okFn = bodyAfter(sm, '_rpcSucceeded');
  check(okFn.isNotEmpty, 'session_manager.dart 定义了 _rpcSucceeded');
  // 变异点：把 `r['success'] == true` 改成恒真（`=> true`）应让本项 FAIL。
  check(RegExp(r"\[\s*'success'\s*\]\s*==\s*true").hasMatch(okFn),
      "_rpcSucceeded 判定口径 = success == true（与 chat_page.dart 一致）",
      '实际体：${okFn.replaceAll('\n', ' ')}');

  final guardFn = bodyAfter(sm, '_ensureRpcOk');
  check(guardFn.contains('_rpcSucceeded(r)'), '_ensureRpcOk 走 _rpcSucceeded 判定');
  check(guardFn.contains('throw'), '_ensureRpcOk 判定失败时抛异常（可被页面 catch）');

  // ── ② switchSession / newSession 必须过成功位校验 ────────────────────
  final sw = bodyAfter(sm, 'Future<void> _switchSession(');
  check(sw.contains('_ensureRpcOk(r,'), 'switchSession 校验 RPC 回执成功位');
  check(sw.indexOf('_ensureRpcOk(r,') < sw.indexOf('_syncSessionFile()'),
      'switchSession 在同步会话文件**之前**校验（失败不留半截状态）');

  final nw = bodyAfter(sm, 'Future<void> _newSession(');
  check(nw.contains('_ensureRpcOk(r,'), 'newSession 同口径校验 RPC 回执成功位');
  for (final name in ['switchSession', 'newSession', 'forkFrom', 'cloneSession', 'renameCurrent']) {
    final entry = bodyAfter(sm, 'Future<void> $name(');
    check(entry.contains('_mutate(') && entry.contains('_$name('),
        '$name 通过 S 队列调用内部实现，保留成功位校验');
  }

  // ── ③ _continue 的提前返回不能静默 ─────────────────────────────────
  final cont = bodyAfter(sp, 'Future<void> _continue(');
  check(cont.isNotEmpty, 'sessions_page.dart 的 _continue 可定位');
  final guardIdx = cont.indexOf('if (file == _sess.currentSessionFile)');
  check(guardIdx >= 0, '_continue 保留同会话守卫');
  if (guardIdx >= 0) {
    final after = cont.substring(guardIdx);
    final ret = after.indexOf('return;');
    final toast = after.indexOf('_toast(');
    // 回归形态：`if (...) return;`（提示在 return 之后 = 拿不到）→ FAIL。
    check(toast >= 0 && (ret < 0 || toast < ret),
        '同会话提前返回前先提示（不再是静默 no-op）');
  }
  check(cont.contains("_toast('切换失败：\$e')"),
      '_continue 失败路径仍有 toast（切换失败提示保留）');

  // ── ④ A5（ISSUE-075 同族）：导出/分叉/克隆/重命名的服务层也要过成功位 ──
  //
  // 为什么必须在这里断言：这些方法原来是 `await _svc.rpc(...)` 直接返回 ⇒
  // pi 回 `success:false` 时**页面照样弹「已导出 / 已分叉」**（假成功），
  // 或 `forkPoints` 返回空表让 UI 说「没有可分叉的用户消息」（把失败说成"没有"）。
  final ex = bodyAfter(sm, 'Future<String> exportHtml(');
  check(ex.contains('final r = await _svc.rpc('), 'exportHtml 接住回执（不再丢弃 success）');
  check(ex.contains("_ensureRpcOk(r, 'export_html')"), 'exportHtml 校验 export_html 成功位');
  check(ex.indexOf("_ensureRpcOk(r, 'export_html')") < ex.indexOf('return out;'),
      'exportHtml 在返回路径**之前**校验（失败不返回"已导出"的路径）');

  final fp = bodyAfter(sm, 'Future<List<Map<String, dynamic>>> forkPoints(');
  check(fp.contains("_ensureRpcOk(r, 'get_fork_messages')"),
      'forkPoints 校验成功位（否则失败被显示成「没有可分叉的用户消息」）');

  final ff = bodyAfter(sm, 'Future<void> _forkFrom(');
  check(ff.contains("_ensureRpcOk(r, 'fork')"), 'forkFrom 校验 fork 成功位');
  check(ff.indexOf("_ensureRpcOk(r, 'fork')") < ff.indexOf('_syncSessionFile()'),
      'forkFrom 在校验通过后才同步会话文件');

  final cl = bodyAfter(sm, 'Future<void> _cloneSession(');
  check(cl.contains("_ensureRpcOk(r, 'clone')"), 'cloneSession 校验 clone 成功位');
  check(cl.indexOf("_ensureRpcOk(r, 'clone')") < cl.indexOf('_syncSessionFile()'),
      'cloneSession 在校验通过后才同步会话文件');

  final rn = bodyAfter(sm, 'Future<void> _renameCurrent(');
  check(rn.contains("_ensureRpcOk(r, 'set_session_name')"),
      'renameCurrent 校验 set_session_name 成功位（空名 pi 回 success:false）');

  // ── ⑤ 失败必须**可见**：上面抛出的异常在各调用点都有 toast/snackbar ──
  check(sp.contains("_toast('克隆失败："), 'sessions_page 克隆失败有 toast');
  check(sp.contains("_toast('分叉失败："), 'sessions_page 分叉失败有 toast');
  check(sp.contains("_toast('导出失败："), 'sessions_page 导出失败有 toast');
  check(sp.contains("_toast('没有可分叉的用户消息')"), 'sessions_page 空分叉点有提示');
  final cp = readLib('chat_page.dart');
  check(cp.isNotEmpty, 'chat_page.dart 可定位');
  check(cp.contains("_toast('读取分叉点失败: "), 'chat_page 读分叉点失败有 toast');
  check(cp.contains("_toast('分叉失败: "), 'chat_page 分叉失败有 toast');
  check(cp.contains("_toast('失败: "), 'chat_page 重命名/克隆/导出失败有 toast');
  final ep = readLib('ui/engine_page.dart');
  check(ep.isNotEmpty, 'engine_page.dart 可定位');
  check(ep.contains('导出失败：'), 'engine_page 导出失败有 snackbar');

  if (failures > 0) {
    print('\nrpc_result_guard_test: $failures 项失败');
    exit(1);
  }
  print('\nrpc_result_guard_test: 全部通过');
}
