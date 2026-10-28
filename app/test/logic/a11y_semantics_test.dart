// A7 全补契约（2026-10-10）：无标签可点节点的语义补齐（聊天圆钮 / 会话过滤开关 / 设置开关）。
//
// 背景（真机审计 §17）：4 页 73 个可点节点里 7 个无 text/content-desc ——
//   ② 聊天「＋」附件键（`View`，连 hint 都没有，是全 App 唯一完全无标签的可点控件）
//   ③ 会话「只看当前工作区」开关、设置页 3 个开关（`Switch` 无标签，TalkBack 只会读「开关」）
//   ① composer / 搜索框：是 `EditText` **带 hint** ⇒ TalkBack 会读 hint，**不重复加标签**（避免双重朗读）。
//
// 运行：dart run app/test/logic/a11y_semantics_test.dart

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
  final sess = readLib('ui/sessions_page.dart');
  final prim = readLib('ui/primitives.dart');
  final settings = readLib('settings_page.dart');
  if (chat.isEmpty || sess.isEmpty || prim.isEmpty || settings.isEmpty) {
    print('\na11y_semantics_test: 源文件缺失');
    exit(1);
  }

  print('== PiSwitch：可选语义标签 ==');
  check(prim.contains('this.semanticLabel'), 'PiSwitch 新增 semanticLabel 参数');
  check(prim.contains("label: semanticLabel"), '标签接进 Semantics');
  check(prim.contains('toggled: on'), '保留 toggled 状态（不回归）');

  print('== 设置页：两处调用点传入标签 ==');
  check(settings.contains('PiSwitch(value: value, onChanged: onSet, semanticLabel: title)'),
      '_switch(title,...) 传设置名');
  check(settings.contains('semanticLabel: e.key'), '工具开关传工具名');

  print('== 会话过滤开关 ==');
  check(sess.contains("label: '只看当前工作区'"), '开关带语义标签');
  check(!sess.contains('MergeSemantics('), '未留下半成品 MergeSemantics 包裹');

  print('== 聊天圆钮（全 App 唯一完全无标签的可点控件）==');
  check(chat.contains("semanticLabel: '添加附件'"), '「＋」附件键有标签');
  check(chat.contains("semanticLabel: '发送'"), '发送键有标签');
  check(chat.contains('semanticLabel: stopSemanticLabel'), '停止键有标签（A3：随压缩/生成切换，默认「停止生成」）');
  check(chat.contains("Semantics(label: semanticLabel, button: true"), '圆钮用 button 角色 + 标签');
  check(chat.contains('if (semanticLabel == null) return btn;'), '未传标签时行为不变（不额外包一层）');

  print('== 工具卡进入语义树（A26）==');
  check(chat.contains('final semanticLabel ='), '工具卡生成语义标签');
  check(chat.contains("'工具 \$toolLabel，\$stateLabel'"), '标签含工具名与状态');
  check(chat.contains("? '已中止'") &&
      chat.contains("? '运行中'") &&
      chat.contains("? '执行失败'"), '状态覆盖已中止/运行中/执行失败');
  check(chat.contains('return Semantics(') && chat.contains('child: card'), '工具卡包进 Semantics');

  print('== 口径：带 hint 的输入框不重复加标签 ==');
  check(!chat.contains("label: '输入消息"), 'composer 靠 hint 朗读，未重复加 label');
  check(!sess.contains("label: '搜索会话"), '搜索框靠 hint 朗读，未重复加 label');

  if (failures > 0) {
    print('\na11y_semantics_test: $failures 项失败');
    exit(1);
  }
  print('\na11y_semantics_test: 全部通过');
}
