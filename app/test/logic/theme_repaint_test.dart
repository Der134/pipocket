// A13 按稿补绘（2026-10-10 第二批）：bento / neubrutalism / skeuomorphic 三套的遥测条配色。
//
// 起因（FACT，证据 §25/§26）：三套的常量是按**稿的未转换直读值**取的，而正确管线是 **P3→sRGB**
// （控制实验：pipoc π logo 真机 `#E8704E` ⇒ P3→sRGB 读数 Δ0、直读 Δ18.8）⇒ 真机比稿系统性偏浅/偏橙。
//
// 运行：dart run app/test/logic/theme_repaint_test.dart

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
  final specs = readLib('ui/theme_specs.dart');
  final sig = readLib('ui/theme_signature.dart');
  if (specs.isEmpty || sig.isEmpty) {
    print('\ntheme_repaint_test: 源文件缺失');
    exit(1);
  }

  print('== bento（01）accent：稿 P3→sRGB 值 ==');
  check(specs.contains('accent: 0xFF0054D8'), 'accent = #0054D8（正确管线值）');
  check(!specs.contains('accent: 0xFF1E56D0'), '旧值 #1E56D0（≈直读 #1C54D0）已移除');
  check(specs.contains('P3→sRGB'), '注释写明管线依据');

  print('== neubrutalism（04）遥测三格：稿 P3→sRGB 值 ==');
  check(sig.contains('const Color(0xFFFCDC30)'), '格1 黄 = #FCDC30');
  check(sig.contains('const Color(0xFF00E4E8)'), '格2 青 = #00E4E8');
  check(sig.contains('const Color(0xFFFC54C8)'), '格3 洋红 = #FC54C8');
  check(!sig.contains('0xFFFFDE59') && !sig.contains('0xFF5CE1E6') && !sig.contains('0xFFFF66C4'),
      '旧直读值（#FFDE59/#5CE1E6/#FF66C4）已移除');

  print('== skeuomorphic（20）遥测条：稿棕族实色 ==');
  check(sig.contains('Color(0xFF63381C)') && sig.contains('Color(0xFF522C14)'), '渐变 = #63381C → #522C14');
  check(!sig.contains('t.warn.withValues(alpha: .30)'), '旧 warn@30% 混合渐变已移除（真机 #7C4A1A 偏亮）');
  check(sig.contains('偏亮偏橙'), '注释写明原偏差');

  print('== 其余主题不受影响 ==');
  check(!sig.contains('0xFF0054D8'), '遥测条未硬编码 bento 的 accent（走 token）');

  if (failures > 0) {
    print('\ntheme_repaint_test: $failures 项失败');
    exit(1);
  }
  print('\ntheme_repaint_test: 全部通过');
}
