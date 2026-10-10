// A13 按稿补绘（2026-10-10 第二批）：bento / neubrutalism / skeuomorphic 三套的遥测条配色。
//
// **2026-10-10 复核更正（第三次自我更正，证据 §30）**：稿文件（UI-Design-Gemini/renders/*.png，无 ICC）
// 是 **sRGB 直读**——控制实验：bento 稿 hero **原像素 = `#1E56D0`**（= 规格 §二 值）、
// neubrutalism 遥测三格原像素 = `#FFDE59`/`#5CE1E6`/`#FF66C4`、skeuomorphic 面板基体 = `#3A2312`；
// 真机（P3）截图转 sRGB 后与上述逐字节相同 ⇒ **只有真机截图需要 P3→sRGB，稿一律直读**。
// v1.2.31 曾「两侧同转」（把稿也做 P3→sRGB）⇒ 取到过度饱和值，本轮全部回退/按稿重取。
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

  print('== bento（01）accent：稿直读值 ==');
  check(specs.contains('accent: 0xFF1E56D0'), 'accent = #1E56D0（稿 hero 原像素，逐字节）');
  check(!specs.contains('accent: 0xFF0054D8'), 'v1.2.31 的过度饱和值 #0054D8 已回退');
  check(specs.contains('只有真机截图需要 P3→sRGB'), '注释写明管线依据（稿直读）');

  print('== neubrutalism（04）遥测三格：稿直读值 ==');
  check(sig.contains('const Color(0xFFFFDE59)'), '格1 黄 = #FFDE59');
  check(sig.contains('const Color(0xFF5CE1E6)'), '格2 青 = #5CE1E6');
  check(sig.contains('const Color(0xFFFF66C4)'), '格3 洋红 = #FF66C4');
  check(!sig.contains('0xFFFCDC30') && !sig.contains('0xFF00E4E8') && !sig.contains('0xFFFC54C8'),
      'v1.2.31 的过度饱和值（#FCDC30/#00E4E8/#FC54C8）已回退');

  print('== skeuomorphic（20）遥测条：稿皮革棕渐变 ==');
  check(sig.contains('Color(0xFF5A3821)') && sig.contains('Color(0xFF3A2312)') && sig.contains('Color(0xFF341F10)'),
      '渐变 = #5A3821 → #3A2312 → #341F10（稿逐行采样）');
  check(sig.contains('Color(0xFFF7F3E8)'), 'VU 表盘米色 #F7F3E8（稿/规格「VU Meter Face」）');
  check(sig.contains('Color(t.spec.error)'), 'VU 指针 = 赤红 #D01414（稿/规格「VU Needle」）');
  check(!sig.contains('Color(0xFF63381C)') && !sig.contains('t.warn.withValues(alpha: .30)'),
      '旧值（#63381C→#522C14 / warn@30%）已移除');
  check(sig.contains('证据 §30'), '注释写明更正依据');

  print('== bento（01）日志/思考块：按稿 hero 蓝（用户 2026-10-10 拍板）==' );
  check(specs.contains('codeBg: 0xFF1E56D0'), 'codeBg = #1E56D0（稿日志块与 hero 同色）');
  check(specs.contains('codeHead: 0xFF1C4FC0'), 'codeHead = #1C4FC0（稿底部收边 y=698）');
  check(!specs.contains('codeBg: 0xFF1E2220'), '旧规格值 #1E2220 已按拍板替换');

  print('== 其余主题不受影响 ==');
  check(!sig.contains('0xFFFCDC30') && !sig.contains('0xFF00E4E8') && !sig.contains('0xFFFC54C8'),
      '过度饱和误测值（v1.2.31）无残留');
  check(!sig.contains('0xFF63381C') && !sig.contains('0xFF522C14'), '旧 VU 面板值无残留');

  if (failures > 0) {
    print('\ntheme_repaint_test: $failures 项失败');
    exit(1);
  }
  print('\ntheme_repaint_test: 全部通过');
}
