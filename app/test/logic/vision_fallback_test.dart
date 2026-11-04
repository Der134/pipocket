// ISSUE-093 回归测试：图片附件在「当前模型不支持图像输入」时必须提示并可一键切换。
//
// 为什么是「源码契约」测试：`chat_page.dart` 传递依赖 package:flutter（Widget/piSheet）→ 需要 dart:ui，
// 本机逻辑测试是纯 dart VM（tools/run-logic-tests.ps1，flutter test 起不来）。
// 纯判据（能力/候选/文案）已在 attach_test.dart 逐值断言；本文件只挡「接线被拆掉」这类回归。
//
// 运行：dart run app/test/logic/vision_fallback_test.dart（或 tools/run-logic-tests.ps1）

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
  final page = readLib('chat_page.dart');
  final attach = readLib('attach.dart');
  if (page.isEmpty || attach.isEmpty) {
    print('\nvision_fallback_test: 源文件缺失，无法断言');
    exit(1);
  }

  print('== 闸口被调用（图片才问，且在校验之后）==');
  final pick = bodyAfter(page, 'Future<void> _pickAndAttach()');
  check(pick.isNotEmpty, '_pickAndAttach 可定位');
  final iValidate = pick.indexOf('validateAttachment');
  final iGuard = pick.indexOf('_guardImageCapability');
  final iAdd = pick.indexOf('_pending.add(');
  check(iGuard > iValidate, '先过体积/类型闸口，再问图像能力');
  check(iAdd > iGuard, '先问能力，再加进待发送列表');
  check(pick.contains("if (base64 != null)"), '只对**图片**附件提问（文本文件不打扰）');
  check(pick.contains("act == 'cancel'"), '取消时不添加附件');
  check(pick.contains("act == 'switched'"), '切换成功给出回执');

  print('== 闸口内部：判据 + 一键切换 + 三选项 ==');
  final guard = bodyAfter(page, 'Future<String> _guardImageCapability(String fileName)');
  check(guard.isNotEmpty, '_guardImageCapability 可定位');
  check(guard.contains('modelSupportsImages(cur)'), '用纯函数判据');
  check(guard.contains('visionModels(_models'), '候选来自目录（同 provider 优先）');
  final sm = readLib('session_manager.dart');
  check(guard.contains('_sess.setModel(') && sm.contains("_operationRpc({'type': 'set_model'"),
      '一键切换经会话队列走 set_model RPC');
  check(guard.contains("pop('switch')") && guard.contains("pop('keep')") && guard.contains("pop('cancel')"),
      '三选项：切换 / 仍然添加 / 取消');
  check(guard.contains('当前模型不支持图像输入'), '标题明确');
  check(guard.contains('模型看不到图'), '正文说明后果（真机实测依据）');
  check(guard.contains("return 'ok';"), '模型本就支持 / 目录未知时**不打扰**');

  print('== 回显文案与事实一致 ==');
  check(page.contains('imagesSupported: _currentModelSupportsImages()'),
      '发送时把能力传给 composePrompt');
  final cap = bodyAfter(page, 'bool _currentModelSupportsImages()');
  check(cap.contains('_models.isEmpty') && cap.contains('return true'),
      '目录未知 ⇒ 返回 true（保持既有行为，不误报）');
  check(attach.contains('bool modelSupportsImages(Map<String, dynamic>? model)'), '纯函数在 attach.dart');
  check(!attach.contains("textParts.add('（附件：图片 \${f.name}，已作为视觉输入）')"),
      'composePrompt 不再无条件声称「已作为视觉输入」');
  check(attach.contains('当前模型不支持图像输入，模型可能读不到这张图'), '不支持分支文案存在');

  if (failures > 0) {
    print('\nvision_fallback_test: $failures 项失败');
    exit(1);
  }
  print('\nvision_fallback_test: 全部通过');
}
