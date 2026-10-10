// A8 残余契约（2026-10-10）：导入**进度反馈**（原生 → Dart 回推）+ 「最近」路径复用。
//
// 背景：SAF 导入在原生后台线程拷贝（上限 5000 文件），此前 Dart 侧只有一个 await，大目录**无任何反馈**。
// 本批：原生每 25 个文件经同一 `pipocket/picker` 通道回推 `importProgress`，UI 显示「已拷贝 N 个文件」。
//
// 运行：dart run app/test/logic/a8_import_progress_test.dart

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

String? readRel(String rel) {
  final starts = <Directory>[File.fromUri(Platform.script).parent, Directory.current];
  for (final start in starts) {
    var dir = start;
    for (var i = 0; i < 6; i++) {
      for (final p in <String>['${dir.path}/$rel', '${dir.path}/app/$rel', '${dir.path}/pipocket/app/$rel']) {
        final f = File(p);
        if (f.existsSync()) return f.readAsStringSync();
      }
      final up = dir.parent;
      if (up.path == dir.path) break;
      dir = up;
    }
  }
  return null;
}

void main() {
  final ws = readRel('lib/workspace_manager.dart');
  final picker = readRel('lib/dir_picker.dart');
  final kt = readRel('android/app/src/main/kotlin/com/pipocket/pipocket/MainActivity.kt');
  if (ws == null || picker == null || kt == null) {
    failures++;
    print('  FAIL  源文件缺失');
    print('\na8_import_progress_test: 失败');
    exit(1);
  }

  print('== Dart：进度回调接线 ==');
  check(ws.contains('static void Function(int copied)? onImportProgress'), 'WorkspaceManager 暴露进度回调');
  check(ws.contains("call.method == 'importProgress'"), '同一 picker 通道装处理器（双向）');
  check(ws.contains("args['copied']"), '读取 copied 计数');
  check(ws.contains('_ensureProgressHook()'), '导入前确保已装处理器（幂等）');
  check(picker.contains('WorkspaceManager.onImportProgress = (n) => copied = n'), 'UI 设置回调');
  check(picker.contains('已拷贝 \$copied 个文件'), '进度文案');
  check(picker.contains('barrierDismissible: false'), '进度弹窗不可点掉（拷贝不可中途取消）');
  check(picker.contains('ticker?.cancel()'), '结束后取消定时刷新');
  check(picker.contains('WorkspaceManager.onImportProgress = null'), '结束后解除回调（不留悬挂引用）');
  check(picker.contains("import 'dart:async';"), '引入 dart:async（Timer）');

  print('== Kotlin：进度回推 ==');
  check(kt.contains('pickerChannelRef'), '保存通道引用（供回推）');
  check(kt.contains('IMPORT_PROGRESS_EVERY = 25'), '节流常量 = 25');
  check(kt.contains('invokeMethod("importProgress"'), '回推方法名一致');
  check(kt.contains('runOnUiThread'), '在 UI 线程回推（Flutter 通道要求）');

  print('== 「最近」路径：复用既有写入链 ==');
  check(ws.contains('_kRecent') && ws.contains('setCurrentPath'), 'setCurrentPath 会把路径写进最近列表');
  check(ws.contains('_recentMax'), '最近列表有上限（不无限增长）');

  if (failures > 0) {
    print('\na8_import_progress_test: $failures 项失败');
    exit(1);
  }
  print('\na8_import_progress_test: 全部通过');
}
