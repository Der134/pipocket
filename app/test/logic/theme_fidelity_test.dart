// A13 按稿补绘契约（2026-10-10）：① 18 极光的卡面/主键发光；② 04/15 徽标套内专色。
//
// 运行：dart run app/test/logic/theme_fidelity_test.dart（或 tools/run-logic-tests.ps1）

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
  final tokens = readLib('ui/tokens.dart');
  final specs = readLib('ui/theme_specs.dart');
  final sessions = readLib('ui/sessions_page.dart');
  if (tokens.isEmpty || specs.isEmpty || sessions.isEmpty) {
    print('\ntheme_fidelity_test: 源文件缺失');
    exit(1);
  }

  print('== ① 18 极光发光：spec 值（按稿实测）==');
  check(specs.contains('color: 0x8C00695F'),
      '卡面青晕 = #00695F α55%（按增量向量 Δ≈8 对稿；绝对色 Δ 不可达，见注释与证据 §20）');
  check(specs.contains('blur: 16, spread: 2'), '卡面晕 blur 16 + spread 2（稿 ≈12dp 渐隐）');
  check(specs.contains('color: 0xB300F5A0'), '主键晕 = #00F5A0 α70%（稿贴边原像素 = 该套 accent）');
  check(specs.contains('btnShadow: <PiShadowSpec>['), 'aurora 补上 btnShadow（此前缺失 ⇒ 主键无晕）');
  check(!specs.contains('color: 0x4000D9F5'), '旧卡面值 (#00D9F5 blur35 spread-5) 已替换');

  print('== ① 极光发光：渲染路径 ==');
  check(tokens.contains("bool get glowCards => spec.id == 'aurora';"), '新增 glowCards 开关（仅 aurora）');
  check(sessions.contains('(active || selected) && !t.glowCards'), '选中卡（含多选勾选卡）在 aurora 下不再置空阴影');
  check(sessions.contains('boxShadow: t.shadow'), '会话卡走 token 阴影（自建 decoration）');
  check(!sessions.contains('boxShadow: active || t.shadow.isEmpty'), '旧的 active 置空逻辑已移除');

  print('== ② 04/15 徽标套内专色（2026-10-10 复核：稿直读值）==');
  check(tokens.contains("'neubrutalism' => const Color(0xFFFFDE59)"), '04 徽标底 = #FFDE59（稿 π logo/模型键原像素）');
  check(tokens.contains("'neubrutalism' => const Color(0xFF000000)"), '04 徽标字 = 纯黑（稿）');
  check(tokens.contains("'organic' => const Color(0xFF606C38)"), '15 徽标底 = #606C38（稿 π logo/模型键原像素）');
  check(tokens.contains("'organic' => const Color(0xFFFFFFFF)"), '15 徽标字 = 白（稿模型键区 #FFFFFF）');
  check(tokens.contains("'pipog' => const Color(0xFFFFFFFF)"), '22 白底黑字不回归');
  check(tokens.contains('_ => accent,'), '其余 19 套仍 = 该套 accent');

  if (failures > 0) {
    print('\ntheme_fidelity_test: $failures 项失败');
    exit(1);
  }
  print('\ntheme_fidelity_test: 全部通过');
}
