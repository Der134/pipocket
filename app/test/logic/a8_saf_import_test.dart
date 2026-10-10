// A8 方案 B 契约（2026-10-10）：**SAF 选目录 → 原生递归拷贝进 App 专属工作区**（免「所有文件访问」）。
//
// 为什么是这个方案：引擎是 App 的子进程、做裸文件系统 I/O，SAF 的内容 URI 对 open()/spawn 无效
// （`lib/dir_picker.dart:3-11`）⇒ 「SAF 单目录授权」只能落成「把内容拷成真实路径」。
//
// 运行：dart run app/test/logic/a8_saf_import_test.dart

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
      for (final p in <String>[
        '${dir.path}/$rel',
        '${dir.path}/app/$rel',
        '${dir.path}/pipocket/app/$rel',
      ]) {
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
    print('  FAIL  源文件缺失（ws=${ws != null} picker=${picker != null} kt=${kt != null}）');
    print('\na8_saf_import_test: 失败');
    exit(1);
  }

  print('== Dart：通道与语义 ==');
  check(ws.contains("MethodChannel('pipocket/picker')"), '导入走既有 picker 通道（不新建通道）');
  check(ws.contains("invokeMethod<String>('pickDirectoryAndImport')"), '方法名 pickDirectoryAndImport');
  check(ws.contains('if (p == null || p.isEmpty) return null;'), '取消/失败 ⇒ null（不当错误抛）');
  check(ws.contains('不与源目录同步'), '文档里写明「不同步」语义');
  check(picker.contains('免授权：导入系统目录'), 'picker 里有免授权入口');
  check(picker.contains('一次性拷贝'), '入口说明含「一次性拷贝」');
  check(picker.contains('整目录替换'), '入口说明含「同名整目录替换」');
  check(picker.contains('Navigator.pop(context, path)'), '导入成功走与「选中目录」同一出口');
  check(picker.contains('上限 5000 个文件'), 'UI 明示上限');

  print('== Kotlin：SAF 树 + 递归拷贝 ==');
  check(kt.contains('Intent.ACTION_OPEN_DOCUMENT_TREE'), '用 ACTION_OPEN_DOCUMENT_TREE');
  check(kt.contains('takePersistableUriPermission'), '持久化读授权');
  check(kt.contains('DocumentsContract.getTreeDocumentId'), '用 DocumentsContract 遍历树');
  check(kt.contains('buildChildDocumentsUriUsingTree'), '子节点 URI 构造正确');
  check(kt.contains('MIME_TYPE_DIR'), '区分目录/文件');
  check(kt.contains('private fun copyTree('), '递归拷贝函数存在');
  check(kt.contains('IMPORT_MAX_FILES'), '有文件数上限');
  check(kt.contains('"imported"'), '落到 App 专属目录 imported/ 子目录');
  check(kt.contains('getExternalFilesDir(null)'), '目标是 App 专属外部目录（免权限）');
  check(kt.contains('pendingDirImportResult'), '待回执字段存在');
  check(kt.contains('REQ_PICK_TREE = 4102'), '请求码独立');
  check(kt.contains('Thread {'), '拷贝在后台线程（不卡 UI）');
  check(!kt.contains('import androidx.documentfile'), '未引入 androidx.documentfile（保持零新依赖）');
  check(!kt.contains('DocumentFile.fromTreeUri'), '未实际使用 DocumentFile API（注释里提到不算）');

  print('== 与既有能力不冲突 ==');
  check(kt.contains('"pickFile" ->'), 'pickFile 仍存在（附件功能不回归）');
  check(kt.contains('IMPORT_MAX_FILES = 5000'), '上限值 = 5000（与 UI 文案一致）');

  if (failures > 0) {
    print('\na8_saf_import_test: $failures 项失败');
    exit(1);
  }
  print('\na8_saf_import_test: 全部通过');
}
