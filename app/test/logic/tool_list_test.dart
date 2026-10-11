// ISSUE-081 / F1 + 4B 正式逻辑测试：`defaultTools` 工具开关纯函数（settings_merge.dart）。
//
// 锁四件事：① 内置扩展工具（codemode / tool_search）**默认关**（用户 2026-10-09 拍板 (a)）；
// ② 既有 8 项原生工具不被开关操作丢弃（旧实现是 Set 整体重写，最怕丢项）；
// ③ 用户手写的未知条目（如 `+name` / `-name` 修饰符）原样保留，不静默丢弃；
// ④ 4B（2026-10-11 用户拍板）：`toggleTool` 写回**纯 `+/-` 增量**（基线 = pi 默认工具）
//    ⇒ 断言读回时一律经 `resolveDefaultTools` 算**生效集**，不再假设写回是全量 plain 清单。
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

/// 4B 起 `toggleTool` 只写增量 ⇒ 断言「有没有这个工具」一律看**生效集**。
bool on_(List<String> list, String tool) => resolveDefaultTools(list).contains(tool);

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

  // ③ 开启 codemode：4B 增量写回（+powershell + 四个清单外原生项转 +name + +codemode），
  //    生效集 = 既有 8 项 + codemode，一个不丢
  final on = toggleTool(deviceList, 'codemode', true);
  check(on.every(isToolModifier), '开启 codemode 写回纯增量', '$on');
  check(on.contains('+codemode'), '开启后增量含 +codemode', '$on');
  check(kNativeToolNames.every((t) => on_(on, t)), '开启 codemode 不丢任何原生工具', '$on');
  check(resolveDefaultTools(on).length == deviceList.length + 1,
      '开启后生效集只多一项', '${resolveDefaultTools(on)}');
  check(toolStatesFrom(on)['codemode'] == true, '回读 codemode = true');

  // ④ 关闭 codemode：之前为「保住 powershell/grep/find/ls」写的 +name 仍在（增量模式下的等价表达），
  //    生效集回到原 8 项且不含 codemode
  final off = toggleTool(on, 'codemode', false);
  check(!on_(off, 'codemode'), '关闭后生效集不含 codemode', '$off');
  check(kNativeToolNames.every((t) => on_(off, t)) &&
          resolveDefaultTools(off).length == deviceList.length,
      '关闭后生效集 = 原 8 项原生工具（不多不少）', '$off');

  // ⑤ 键缺失时开启扩展工具 ⇒ App 默认 5 项（含 powershell）+ 新项，不引入 grep/find/ls
  final fromNull = toggleTool(null, 'codemode', true);
  check(on_(fromNull, 'codemode') && on_(fromNull, 'read'),
      '缺省开启扩展 ⇒ 默认项仍在', '$fromNull');
  check(on_(fromNull, 'powershell'), '缺省开启扩展保住 App 默认 powershell', '$fromNull');
  check(!on_(fromNull, 'grep'), '缺省开启扩展不引入未启用项', '$fromNull');

  // ⑥ 不可表达的用户内容不静默保留：纯增量列表里的清单外条目（`+custom`）原样保留
  final unknown = toggleTool(['-write', '+custom'], 'codemode', true);
  check(unknown.contains('+custom'), '清单外条目 +custom 原样保留', '$unknown');
  check(on_(unknown, 'custom'), '+custom 在生效集里', '$unknown');
  check(on_(unknown, 'codemode'), '同一调用完成开启', '$unknown');

  // ⑦ 非法混用列表（plain + `+/-`，pi 判非法）：整表按 plain 语义重算，输出不再含 plain
  final mixed = toggleTool(['read', '+custom', '-bash'], 'codemode', true);
  check(!mixed.any((e) => !isToolModifier(e)), '★不混用：输出不再含 plain read', '$mixed');
  check(mixed.contains('+codemode'), '混用列表也能完成本次开启', '$mixed');

  // ⑧ 幂等：重复开启不产生重复项
  final twice = toggleTool(toggleTool(deviceList, 'codemode', true), 'codemode', true);
  check(twice.where((e) => e == '+codemode').length == 1, '重复开启不重复', '$twice');

  // ⑨ 坏类型（字符串而非数组）不抛错，回落默认集
  final bad = toolStatesFrom('read,bash');
  check(bad['read'] == true && bad['codemode'] == false,
      'defaultTools 类型不对时回落默认集');

  if (failures > 0) {
    print('\ntool_list_test: $failures 项失败');
    exit(1);
  }
  print('\ntool_list_test: 全部通过');
}
