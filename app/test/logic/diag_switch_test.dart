// B15 回归测试：`diagCompactFrames` 诊断开关的**跨层契约**。
//
// 背景（ISSUE-061 / A3，2026-10-10 实测卡点）：compact 的逐帧时间差（「请求已发出」→「收到响应帧」）
// 只在 `EngineService._diagFrames` 打开时落引擎日志，而该开关读的是 `engine_args.json` 的
// **自定义键** `diagCompactFrames` —— 此前 App 里**没有任何 UI 路径**能写这个键
//（`SettingsManager` 只能写 `args` CLI 标志 / `namedArgs` / `extensions`）⇒ 普通用户开不了诊断面。
//
// 本测试锁三件事（任一处被改掉就 FAIL）：
//   ① 引擎侧仍以 `extra['diagCompactFrames'] == true` 为准（键名/严格比较不能被悄悄改）；
//   ② `SettingsManager` 有 setter，且写的是**顶层键**（不是塞进 `args`）、关闭时**删键**；
//   ③ 设置页真的有开关：初值取 `_args['diagCompactFrames']`，回调调 `setDiagCompactFrames`。
//
// 局限（如实）：与 rpc_result_guard_test / tool_error_badge_test 同族 —— 断的是**源码结构**，
// 不覆盖运行时行为（`settings_page.dart` 依赖 flutter，本机纯 dart VM 无法 import）。
// 运行：dart run app/test/logic/diag_switch_test.dart（或 tools/run-logic-tests.ps1）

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
  final svc = readLib('engine_service.dart');
  final mgr = readLib('settings_manager.dart');
  final page = readLib('settings_page.dart');
  if (svc.isEmpty || mgr.isEmpty || page.isEmpty) {
    print('\ndiag_switch_test: 源文件缺失，无法断言');
    exit(1);
  }

  // ① 引擎侧：键名 + 严格比较
  check(svc.contains("extra['diagCompactFrames'] == true"),
      '引擎侧读顶层键 diagCompactFrames 且要求 == true（严格比较）');
  check(svc.contains('_diagFrames'), '引擎侧仍存 _diagFrames 开关字段');

  // ② SettingsManager：写顶层键、关闭删键、不塞进 args
  final setter = bodyAfter(mgr, 'Future<void> setDiagCompactFrames(');
  check(setter.isNotEmpty, 'SettingsManager 提供 setDiagCompactFrames');
  check(setter.contains("j['diagCompactFrames'] = true"),
      '开启时写**顶层键** j[\'diagCompactFrames\']（不是塞进 args）');
  check(setter.contains("j.remove('diagCompactFrames')"), '关闭时删键（文件保持干净）');
  check(!setter.contains("j['args']"), '不碰 args（该键是自定义键，不是 CLI 标志）');
  check(setter.contains('_writeEngineArgs'), '经 _writeEngineArgs 落盘（与其它启动参数同一入口）');
  check(bodyAfter(mgr, 'Future<bool> diagCompactFrames(').isNotEmpty,
      'SettingsManager 提供 diagCompactFrames 读回');

  // ③ 设置页：开关存在、初值来自 _args、回调写设置
  check(page.contains("_args['diagCompactFrames'] == true"),
      '设置页开关初值取自 engine_args（_args），与落盘同源');
  check(page.contains('setDiagCompactFrames'), '设置页回调调用 setDiagCompactFrames');
  check(page.contains('compact 诊断帧'), '设置页有可见标题「compact 诊断帧」');
  check(page.contains('重启引擎生效'), '提示用户需重启引擎生效（与其它启动参数一致）');

  // ④ 顺带锁住「过时文案」已被更正（ISSUE-010 附件那条早已不成立，B12 真机已证可用）
  check(!page.contains('批次3后排期'), '过时文案「批次3后排期」已移除');
  check(page.contains('已可附图/文件'), '替换为如实文案（附件已可用）');

  if (failures > 0) {
    print('\ndiag_switch_test: $failures 项失败');
    exit(1);
  }
  print('\ndiag_switch_test: 全部通过');
}
