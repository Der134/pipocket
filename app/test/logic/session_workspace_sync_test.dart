// ISSUE-092（用户 2026-10-10 拍板）：**切换会话应同步工作区** + 引擎栏「工作区」卡随之刷新。
//
// 为什么写成「纯函数 + 源码契约」两层（与 tool_error_badge_test / rpc_result_guard_test 同口径）：
// `session_manager.dart` / `ui/engine_page.dart` 传递依赖 `package:flutter`（`ValueNotifier` / Widget）
// → 需要 dart:ui，而本机逻辑测试是**纯 dart VM**（tools/run-logic-tests.ps1，flutter test 起不来）。
// 所以：① 判据本身（何时该同步）抽成 `session_files.dart` 的纯函数 `workspaceToSync` 逐值断言；
//       ② 接线（谁调用它、写哪两个字段、卡片是否订阅 sessionChanged）用源码契约挡住回归。
// **它不覆盖运行时像素/真机**；真机 A/B 见 `_scratch/tablet-closeout-2026-10-10/`（ISSUE-092 复验）。
//
// 运行：dart run app/test/logic/session_workspace_sync_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show Directory, File, Platform, exit;

import '../../lib/session_files.dart' show workspaceToSync;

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
  print('== workspaceToSync：何时该同步工作区（纯函数）==');
  const a = '/storage/emulated/0/pi agent/default';
  const b = '/storage/emulated/0/Download';
  check(workspaceToSync(b, a) == b, '不同 ⇒ 返回目标 cwd');
  check(workspaceToSync(a, a) == null, '逐字相同 ⇒ null（不动）');
  check(workspaceToSync(null, a) == null, 'cwd 缺失 ⇒ null（不动）');
  check(workspaceToSync('', a) == null, '空串 ⇒ null（不动）');
  check(workspaceToSync('   ', a) == null, '全空白 ⇒ null（不动）');
  check(workspaceToSync(' $b ', a) == b, '首尾空白被 trim 后仍判不同');
  check(workspaceToSync(' $a ', a) == null, '同值 + 空白 ⇒ null');
  check(workspaceToSync(b, null) == b, '当前工作区未知 ⇒ 仍返回目标（宁同步不漂移）');
  // 含空格路径（本机真实形态）不得被截断
  check(workspaceToSync('/sdcard/pi agent/default x', a) == '/sdcard/pi agent/default x',
      '含空格的路径原样返回');

  final sm = readLib('session_manager.dart');
  final ep = readLib('ui/engine_page.dart');
  final sf = readLib('session_files.dart');
  if (sm.isEmpty || ep.isEmpty || sf.isEmpty) {
    print('\nsession_workspace_sync_test: 源文件缺失，无法断言');
    exit(1);
  }

  print('== 接线 ①：switchSession 内部按目标会话同步工作区 ==');
  final sw = bodyAfter(sm, 'Future<void> _switchSession(String path)');
  check(sw.isNotEmpty, 'switchSession 可定位');
  check(sw.contains('_syncWorkspaceForSession(path)'), 'switchSession 调用了 _syncWorkspaceForSession');
  final idxOk = sw.indexOf('_ensureRpcOk');
  final idxSync = sw.indexOf('_syncWorkspaceForSession');
  final wrapper = bodyAfter(sm, 'Future<void> switchSession(String path)');
  check(idxOk >= 0 && idxSync > idxOk, '同步在校验成功位**之后**（失败不写工作区）');
  check(wrapper.contains('_mutate(() => _switchSession(path))') &&
      sm.contains('return await action();') &&
      RegExp(r'finally\s*\{[^}]*sessionChanged.value\+\+').hasMatch(sm),
      '队列等待完整同步后在 finally 发 sessionChanged（刷新时读到新值）');

  final sync = bodyAfter(sm, 'Future<bool> _syncWorkspaceForSession(String sessionPath)');
  check(sync.isNotEmpty, '_syncWorkspaceForSession 可定位');
  check(sync.contains('workspaceToSync('), '用纯函数 workspaceToSync 判据');
  check(sync.contains('parseSessionHeader('), '读目标会话头行 cwd（与 pi 同源）');
  final save = bodyAfter(sm, 'Future<void> _saveWorkspace(String path)');
  check(sync.contains('_saveWorkspace(target)') && save.contains('_ws.setCurrentPath(path)'),
      '写 WorkspaceManager.currentPath');
  final es = readLib('engine_service.dart');
  check(save.contains('_svc.saveWorkspace(path,') && es.contains('cwdOverride = path;'),
      '保存完成后写 EngineService.cwdOverride');
  check(sync.contains('_enteredPath = target'), '写 SessionManager._enteredPath');

  print('== 接线 ②：会话列表入口无需各自改（单点覆盖）==');
  final sp = readLib('ui/sessions_page.dart');
  check(sp.isNotEmpty, 'sessions_page 可读');
  check(RegExp(r'await _sess\.switchSession\(file\)').hasMatch(sp), '_continue 仍走 switchSession');
  check(!sp.contains('setCurrentPath'), 'sessions_page 不自行写工作区（避免双写分叉）');

  print('== 接线 ③：/import 回执判据用**切换前**的值 ==');
  check(sm.contains('curBefore'), 'importSessionFile 记录切换前工作区');
  final imp = bodyAfter(sm, 'Future<ImportResult> _importSessionFile(String srcPath)');
  check(imp.indexOf('curBefore = await _ws.currentPath()') <
          imp.indexOf('await _switchSession(target)'),
      'curBefore 在 switchSession 之前读取');
  check(imp.contains('（已同步）'), '回执仍带「（已同步）」标记');

  print('== 接线 ④：引擎栏「工作区」卡订阅 sessionChanged 并重取 ==');
  check(ep.contains('_sess.sessionChanged.addListener(_onSessionChanged)'), 'attach 订阅');
  check(ep.contains('_sess.sessionChanged.removeListener(_onSessionChanged)'), 'detach 退订');
  final rw = bodyAfter(ep, 'Future<void> refreshWorkspace()');
  check(rw.isNotEmpty, 'refreshWorkspace 可定位');
  check(rw.contains('_ws.currentPath()'), '重取 WorkspaceManager 当前值（不是缓存）');
  check(rw.contains('notifyListeners()'), '重取后通知刷新');
  final rf = bodyAfter(ep, 'Future<void> refresh()');
  check(rf.contains('await refreshWorkspace()'), '整页 refresh 复用同一取数路径');
  check(!rf.contains('workspacePath = await _ws.currentPath()'),
      'refresh 不再重复内联取工作区（单一来源）');

  if (failures > 0) {
    print('\nsession_workspace_sync_test: $failures 项失败');
    exit(1);
  }
  print('\nsession_workspace_sync_test: 全部通过');
}
