// 4B 正式逻辑测试：内置工具开关改「纯增量」写入（settings_merge.dart）。
//
// 锁五件事：① plain（老配置）→ 纯增量迁移；② 纯增量 toggle 往返；③ `null` 起步；
// ④ 任何输出都不含 plain 与 `+/-` 混用（pi `getToolListError` 会判非法，
//    `dist/core/settings-manager.js:45-55`）；⑤ `toolStatesFrom` 读回闭环
//    （增量解析 = 刚写入的开关态，`resolveDefaultTools`，同文件 :90-93）。
//
// 运行：dart run app/test/logic/tool_delta_test.dart（或 tools/run-logic-tests.ps1）

import '../../lib/settings_merge.dart';

int _pass = 0, _fail = 0;

void _check(bool ok, String what, [String extra = '']) {
  if (ok) {
    _pass++;
    print('  PASS  $what');
  } else {
    _fail++;
    print('  FAIL  $what ${extra.isEmpty ? '' : '→ $extra'}');
  }
}

/// ④ 的判据：输出里绝不能同时出现 plain 名与 `+/-` 项（pi 侧 `getToolListError` 判非法）。
bool _noMix(List<String> out) =>
    !(out.any(isToolModifier) && out.any((e) => !isToolModifier(e)));

void main() {
  // ① plain（老配置）→ 纯 `+/-` 增量迁移
  //
  // 迁移口径（本测试锁定）：**保留当前生效集**——不在 pi 默认工具里的已启用项
  // （powershell / grep / find / ls）必须显式写成 `+name`，否则关掉一个基线条目后
  // 它们会随基线一起消失（纯增量分支以 DEFAULT_TOOL_NAMES 起算，settings-manager.js:90-93）。
  {
    // 设备真实形状：显式 8 项全开（tool_list_test.dart 的 deviceList 同源）
    final o = toggleTool(device(), 'bash', false);
    _check(o.every(isToolModifier), '① plain 进 ⇒ 纯增量出', '$o');
    _check(o.join(',') == '-bash,+powershell,+grep,+find,+ls',
        '① 八个原生全开 ⇒ 关 bash：-bash + 四个非基线条目转 +name（一个 plain 名都不写）', '$o');
    final eff = resolveDefaultTools(o);
    _check(eff.length == 7 && !eff.contains('bash') && eff.contains('powershell'),
        '① 迁移读回生效集 = 原 8 项去掉 bash（不夹带丢项）', '$eff');
    final o2 = toggleTool(device(), 'codemode', true);
    _check(o2.join(',') == '+powershell,+grep,+find,+ls,+codemode',
        '① 八个原生全开 ⇒ 开 codemode：四个非基线条目 + 新项（不重写全量清单）', '$o2');
    _check(resolveDefaultTools(o2).length == 9, '① 读回生效集 = 原 8 项 + codemode',
        '${resolveDefaultTools(o2)}');
    _check(_noMix(o2), '① 不混写', '$o2');

    // 只有 2 项开的老配置：plain 即完整启用集 ⇒ 关 bash 还要补 -edit / -write
    final o3 = toggleTool(['read', 'bash'], 'bash', false);
    _check(o3.join(',') == '-bash,-edit,-write',
        '① 半开老配置：关 bash ⇒ -bash + 基线差异 -edit,-write', '$o3');
    _check(!o3.contains('-read'), '① plain 内但未动过的项不产生多余增量', '$o3');

    // 迁移后读回：生效集必须与「按 plain 语义算出的」完全一致（zero-sum 迁移）
    final r3 = resolveDefaultTools(o3);
    _check(r3.length == 1 && r3.contains('read'),
        '① 迁移读回生效集只剩 read（老配置语义不变）', '$r3');

    // 老配置开一个原生工具：只剩基线里没开的 write 要显式关
    final o4 = toggleTool(['read', 'bash'], 'edit', true);
    _check(o4.join(',') == '-write',
        '① 老配置开 edit ⇒ 只需补 -write（相对基线的差异，不写全量清单）', '$o4');
    final r4 = resolveDefaultTools(o4);
    _check(r4.contains('edit') && r4.length == 3 && !r4.contains('powershell'),
        '① 读回生效集 = {read,bash,edit}（不含 powershell/write）', '$r4');
  }

  // ② 纯增量 toggle 往返 + 其它修饰项保留
  {
    final on = toggleTool(['-write'], 'codemode', true);
    _check(on.every(isToolModifier) && on.contains('-write') && on.contains('+codemode'),
        '② 纯增量进 ⇒ 纯增量出，-write 与 +codemode 同存', '$on');
    final back = toggleTool(on, 'codemode', false);
    _check(!back.contains('+codemode') && !back.contains('-codemode'),
        '② 关 codemode（基线本就没有）⇒ 无需 -codemode，条目净消失', '$back');
    _check(back.contains('-write'), '② 关 codemode 不动 -write', '$back');
    _check(_noMix(back), '② 不混写', '$back');

    // 基线条目往返：关 ⇒ -name，再开 ⇒ 条目消失（回到空增量 = 基线）
    final off = toggleTool(const [], 'bash', false);
    _check(off.join(',') == '-bash', '② 空增量关 bash ⇒ -bash', '$off');
    final re = toggleTool(off, 'bash', true);
    _check(re.isEmpty, '② 再开 bash ⇒ 差异消失（空增量 = 基线）', '$re');

    // 幂等：重复同一操作结果逐字相同，且不产生重复条目（回归：旧写法会追加重复 +name）
    final a1 = toggleTool(device(), 'codemode', true);
    final a2 = toggleTool(a1, 'codemode', true);
    _check(a1.join(',') == a2.join(','), '② 重复开启幂等（逐字相同）', '$a1 / $a2');
    _check(a2.length == a2.toSet().length, '② 结果无重复条目', '$a2');

    // 顺序可预测：先基线顺序的 `-name`，再清单顺序的 `+name`
    final ord = toggleTool(device(), 'codemode', true);
    final ord2 = toggleTool(ord, 'bash', false);
    _check(ord2.join(',') == '-bash,+powershell,+grep,+find,+ls,+codemode',
        '② 顺序稳定（-bash 在前，+name 按清单顺序）', '$ord2');

    // 清单外的未知修饰项原样保留（不静默丢弃用户手写内容）
    final kept = toggleTool(['+custom', '-bash'], 'codemode', true);
    _check(kept.contains('+custom') && kept.contains('+codemode'),
        '② 清单外 +custom 原样保留', '$kept');
    _check(kept.join(',') == '-bash,+codemode,+custom',
        '② 重算的增量在前、清单外保留项在后（顺序稳定）', '$kept');
  }

  // ③ `null` 起步（settings.json 里没有 defaultTools 键）
  //
  // `null` 的当前生效集 = kDefaultEnabledToolNames（含 powershell）⇒ 迁移后必须写
  // `+powershell` 保住它，否则「关一个工具」会把 powershell 一起静默关掉。
  {
    final up = toggleTool(null, 'codemode', true);
    _check(up.join(',') == '+powershell,+codemode',
        '③ null 开 codemode ⇒ +powershell（保住 App 默认）+codemode', '$up');
    _check(up.every(isToolModifier) && _noMix(up), '③ 纯增量且不混写', '$up');
    final st = toolStatesFrom(up);
    _check(st['codemode'] == true, '③ 读回 codemode = 开');
    _check(st['powershell'] == true, '③ 读回 powershell 仍开（App 默认不动）');
    _check(st['read'] == true && st['bash'] == true && st['edit'] == true && st['write'] == true,
        '③ 读回 read/bash/edit/write 仍开（pi 默认集）');
    _check(st['grep'] == false && st['find'] == false && st['ls'] == false &&
            st['tool_search'] == false,
        '③ 读回 grep/find/ls/tool_search 仍关（不夹带开启）');

    final down = toggleTool(null, 'bash', false);
    _check(down.join(',') == '-bash,+powershell',
        '③ null 关 bash ⇒ -bash + 保住 powershell', '$down');
    final st2 = toolStatesFrom(down);
    _check(st2['bash'] == false && st2['powershell'] == true,
        '③ 读回 bash = 关、powershell = 开');

    final noop = toggleTool(null, 'read', true);
    _check(noop.join(',') == '+powershell',
        '③ null 开 read（默认已开）⇒ 只留保住 powershell 的 +name', '$noop');
    final st3 = toolStatesFrom(noop);
    _check(st3['powershell'] == true && st3['read'] == true && st3['codemode'] == false,
        '③ 读回 powershell/read 开、codemode 关', '$st3');
  }

  // ④ 任何输出都不含 plain 与 `+/-` 混用（pi getToolListError 会判非法）
  {
    final cases = <(List<String>?, String, bool)>[
      (null, 'read', true),
      (null, 'powershell', false),
      (const [], 'codemode', true),
      (const ['read', 'bash', 'powershell', 'edit', 'write', 'grep', 'find', 'ls'], 'ls', false),
      (const ['read', 'bash'], 'edit', true),
      (const ['read', 'bash'], 'bash', false),
      (const ['-write', '+codemode'], 'write', true),
      (const ['-write'], 'codemode', false),
      (const ['+custom', '-bash'], 'find', false),
      (const ['read', '+custom', '-bash'], 'tool_search', true),
      (const ['+tool_search'], 'grep', true),
      (const ['-edit', '-write'], 'write', true),
    ];
    var bad = 0;
    for (final (cur, tool, on) in cases) {
      final out = toggleTool(cur, tool, on);
      if (!_noMix(out)) {
        bad++;
        print('  FAIL  ④ 混写：$cur + $tool=$on → $out');
      }
    }
    _check(bad == 0, '④ ${cases.length} 组输入（null/空/plain/增量/混合）输出均不混写');
    _check(cases.map((c) => c.$2).toSet().length == 10,
        '④ 输入覆盖清单全部 10 个工具名', '${cases.map((c) => c.$2).toSet().length}');
  }

  // ⑤ 读回闭环：`toolStatesFrom` 解析增量 == toggle 后的开关态
  {
    final before = toolStatesFrom(null);
    final after = toolStatesFrom(toggleTool(null, 'codemode', true));
    _check(after['codemode'] == true && before['codemode'] == false,
        '⑤ null → 开 codemode：读回 true（唯一变化项）');
    final changed = kAllToolNames.where((t) => before[t] != after[t]).toList();
    _check(changed.join(',') == 'codemode',
        '⑤ 变化项只有 codemode（powershell 由 +powershell 保住，无副作用）', '$changed');

    // 全关 → 全开 的往返：关掉清单全部十项，再逐项开回来
    var cur = <String>[];
    for (final t in kAllToolNames) {
      cur = toggleTool(cur, t, false);
    }
    final allOff = toolStatesFrom(cur);
    _check(kAllToolNames.every((t) => allOff[t] == false),
        '⑤ 逐项关十项 ⇒ 读回全关', '$cur');
    _check(cur.every(isToolModifier), '⑤ 全关过程始终纯增量', '$cur');
    for (final t in kAllToolNames) {
      cur = toggleTool(cur, t, true);
    }
    final allOn = toolStatesFrom(cur);
    _check(kAllToolNames.every((t) => allOn[t] == true),
        '⑤ 逐项开回十项 ⇒ 读回全开', '$cur');
    _check(cur.every(isToolModifier), '⑤ 全程纯增量', '$cur');

    // 增量读回与「同一生效集的 plain 列表」读回一致
    const delta = ['-write', '+codemode', '-powershell'];
    final viaDelta = toolStatesFrom(delta);
    final viaPlain = toolStatesFrom(['read', 'bash', 'edit', 'codemode']);
    _check(kAllToolNames.every((t) => viaDelta[t] == viaPlain[t]),
        '⑤ 增量解析 == 同生效集 plain 解析（十项逐项一致）');

    // 老配置迁移前后：读回态一致（除本次开关那项）
    const legacy = ['read', 'bash', 'powershell', 'edit', 'write', 'grep', 'find', 'ls'];
    final s0 = toolStatesFrom(legacy);
    final s1 = toolStatesFrom(toggleTool(legacy, 'codemode', true));
    final diff = kAllToolNames.where((t) => s0[t] != s1[t]).toList();
    _check(diff.join(',') == 'codemode', '⑤ 迁移 + 开 codemode：只有 codemode 变', '$diff');
  }

  print('\ntool_delta_test: $_pass 通过 / $_fail 失败');
  if (_fail > 0) throw StateError('tool_delta_test 有 $_fail 条断言失败');
}

/// 设备真实形状（8 项原生全开）的便捷取值。
List<String> device() => const [
      'read', 'bash', 'powershell', 'edit', 'write', 'grep', 'find', 'ls'
    ];
