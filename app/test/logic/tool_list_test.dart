// ISSUE-081 / F1 正式逻辑测试：`defaultTools` 工具开关纯函数（settings_merge.dart）。
//
// 锁三件事：① 内置扩展工具（codemode / tool_search）**默认关**（用户 2026-10-09 拍板 (a)）；
// ② 既有 8 项原生工具不被开关操作丢弃（旧实现是 Set 整体重写，最怕丢项）；
// ③ 用户手写的未知条目（如 `+name` / `-name` 修饰符）原样保留，不静默丢弃。
//
// 运行：dart run app/test/logic/tool_list_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;

import '../../lib/settings_merge.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

/// 设备上真实的 `defaultTools`（设置页 8 项全开时的形状）
const deviceList = [
  'read',
  'bash',
  'powershell',
  'edit',
  'write',
  'grep',
  'find',
  'ls',
];

void main() {
  // ⓪ 清单规模：设置页左导航徽标「内置工具 10」与该常量同步（改清单必须同时改徽标）
  check(kAllToolNames.length == 10,
      '工具清单 10 项（设置页徽标同步为 10）', '实际 ${kAllToolNames.length}');
  check(kNativeToolNames.length == 8 && kExtensionToolNames.length == 2,
      '8 原生 + 2 内置扩展');

  // ① 键缺失 ⇒ 原生默认 5 项开、其余（含扩展工具）关
  final s0 = toolStatesFrom(null);
  check(s0.length == kAllToolNames.length,
      '清单覆盖全部工具（${kAllToolNames.length} 项）', '实际 ${s0.length}');
  check(s0['read'] == true && s0['bash'] == true && s0['powershell'] == true,
      '缺省时默认项开启');
  check(s0['grep'] == false && s0['find'] == false && s0['ls'] == false,
      '缺省时 grep/find/ls 关闭');
  check(s0['codemode'] == false && s0['tool_search'] == false,
      '缺省时扩展工具（codemode/tool_search）默认关闭');

  // ② 设备真实形状：显式 8 项全开 ⇒ 扩展工具仍关
  final s1 = toolStatesFrom(deviceList);
  check(kNativeToolNames.every((t) => s1[t] == true), '显式 8 项时原生工具全开');
  check(s1['codemode'] == false, '显式 8 项时 codemode 仍关');

  // ③ 开启 codemode：追加，且既有 8 项一个不丢
  final on = toggleTool(deviceList, 'codemode', true);
  check(on.contains('codemode'), '开启后列表含 codemode');
  check(kNativeToolNames.every(on.contains), '开启 codemode 不丢任何原生工具');
  check(on.length == deviceList.length + 1, '开启只多一项');
  check(toolStatesFrom(on)['codemode'] == true, '回读 codemode = true');

  // ④ 关闭 codemode：移除，其余不动
  final off = toggleTool(on, 'codemode', false);
  check(!off.contains('codemode'), '关闭后列表不含 codemode');
  check(off.length == deviceList.length, '关闭后长度回到 8');
  check(kNativeToolNames.every(off.contains), '关闭 codemode 不丢原生工具');

  // ⑤ 键缺失时开启扩展工具 ⇒ 默认 5 项 + 新项（不引入 grep/find/ls）
  final fromNull = toggleTool(null, 'codemode', true);
  check(fromNull.contains('codemode') && fromNull.contains('read'),
      '缺省开启扩展 ⇒ 默认项仍在');
  check(!fromNull.contains('grep'), '缺省开启扩展不引入未启用项');

  // ⑥ 未知条目原样保留（不静默丢弃用户手写内容）
  final unknown = toggleTool(['read', '+custom', '-bash'], 'codemode', true);
  check(unknown.contains('+custom') && unknown.contains('-bash'),
      '未知条目（+name/-name）原样保留');
  check(unknown.contains('codemode'), '同一调用完成开启');

  // ⑦ 幂等：重复开启不产生重复项
  final twice = toggleTool(toggleTool(deviceList, 'codemode', true), 'codemode', true);
  check(twice.where((e) => e == 'codemode').length == 1, '重复开启不重复');

  // ⑧ 坏类型（字符串而非数组）不抛错，回落默认集
  final bad = toolStatesFrom('read,bash');
  check(bad['read'] == true && bad['codemode'] == false,
      'defaultTools 类型不对时回落默认集');

  if (failures > 0) {
    print('\ntool_list_test: $failures 项失败');
    exit(1);
  }
  print('\ntool_list_test: 全部通过');
}
