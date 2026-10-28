// 会话多选状态逻辑测试（v1.4.4 会话批量操作）。
//
// 运行：dart run app/test/logic/session_selection_test.dart（或 tools/run-logic-tests.ps1）

import '../../lib/session_selection.dart';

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
  print('== 初始态 ==');
  {
    final s = SessionSelection();
    check(!s.active && s.count == 0 && !s.isSelected('a'), '默认未进入多选、无选中');
  }

  print('== begin / toggle ==');
  {
    final s = SessionSelection();
    s.begin('a');
    check(s.active && s.count == 1 && s.isSelected('a'), 'begin 进入多选并选中该项');
    s.toggle('b');
    check(s.count == 2 && s.isSelected('b'), 'toggle 追加选中');
    s.toggle('a');
    check(s.count == 1 && !s.isSelected('a'), 'toggle 取消已选');
    check(s.active, 'toggle 到空仍保持多选态（由用户点取消退出）');
  }

  print('== 全选 / 取消全选 ==');
  {
    final s = SessionSelection()..begin('a');
    s.selectAll(['a', 'b', 'c']);
    check(s.count == 3 && s.isSelected('c'), '部分选中 ⇒ 全选补齐');
    s.selectAll(['a', 'b', 'c']);
    check(s.count == 0, '已全选 ⇒ 再点全选变为全不选');
    s.selectAll(['a', 'b']);
    check(s.count == 2 && !s.isSelected('c'), '全选只覆盖当前可见集合');
    s.selectAll(const []);
    check(s.count == 0, '可见集合为空 ⇒ 全选后仍为空（不崩）');
  }

  print('== prune：过滤/搜索后裁掉不可见的选中项 ==');
  {
    final s = SessionSelection()..begin('a');
    s.toggle('b');
    s.toggle('c');
    s.prune(['b', 'c']);
    check(s.count == 2 && !s.isSelected('a'), '不可见项被移除，可见项保留');
    s.prune(const []);
    check(s.count == 0 && s.active, '全部不可见 ⇒ 清空选中但仍在多选态');
  }

  print('== clear ==');
  {
    final s = SessionSelection()..begin('a');
    s.toggle('b');
    s.clear();
    check(!s.active && s.count == 0, 'clear 退出多选并清空选中');
  }

  if (failures > 0) {
    print('\nsession_selection_test: $failures 项失败');
    throw StateError('$failures failures');
  }
  print('\nsession_selection_test: 全部通过');
}
