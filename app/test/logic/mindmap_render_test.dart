// 渲染层三期：mindmap 缩进树解析单测（纯 dart）。
//
// 运行：dart run app/test/logic/mindmap_render_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;

import '../../lib/mindmap_render.dart';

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
  final t = parseMindmap('''
mindmap
  root((React 性能))
    渲染优化
      memo
      虚拟列表
    状态管理
      Zustand
    构建
      Vite
''');
  check(t != null && t.label == 'React 性能', '根节点剥 ((..))');
  check(t!.children.length == 3, '三个一级子节点');
  check(t.children[0].children.length == 2 &&
      t.children[0].children[1].label == '虚拟列表', '二级缩进入栈');
  check(t.size == 8, 'size 统计');

  final tabbed = parseMindmap('mindmap\n\troot\n\t\ta\n\t\tb');
  check(tabbed != null && tabbed.children.length == 2 &&
      tabbed.children.map((c) => c.label).join() == 'ab', 'Tab 缩进同级');

  final shapes = parseMindmap('mindmap\n  root[方]\n    (圆)\n    {{六边}}\n    裸');
  check(shapes != null && shapes.label == '方' &&
      shapes.children[0].label == '圆' && shapes.children[1].label == '六边' &&
      shapes.children[2].label == '裸', '装饰括号全剥除');

  check(parseMindmap('root\n  a') == null, '缺 mindmap 头→null');
  check(parseMindmap('mindmap') == null, '只有头无节点→null');
  check(parseMindmap('mindmap\n  root\n      deep-jump') == null ||
      parseMindmap('mindmap\n  root\n      deep-jump')!.size == 2, '跳级缩进宽容或拒绝均可，不得崩溃');
  check(parseMindmap('') == null, '空文本→null');

  final back = parseMindmap('mindmap\n  root\n    a\n  b');
  check(back != null && back.children.length == 2 && back.children[1].label == 'b',
      '回退缩进挂到根');

  if (failures > 0) {
    print('\nmindmap_render_test: $failures 个失败');
    exit(1);
  }
  print('\nmindmap_render_test: 全部通过');
}
