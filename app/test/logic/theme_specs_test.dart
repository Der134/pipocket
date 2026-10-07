// 22 套主题规格的正式逻辑测试（纯 Dart，无需 Flutter）。
//
// 覆盖：数量与唯一性、色值合法、正文对比度、按钮对比度、默认映射、旧键迁移、
// 官方双变体标记、几何参数合法性。
//
// 运行：dart run app/test/logic/theme_specs_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;
import 'dart:math' as math;

import '../../lib/ui/theme_specs.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

/// WCAG 相对亮度（0~1）。
double _lum(int argb) {
  double ch(int shift) {
    final double v = ((argb >> shift) & 0xFF) / 255.0;
    return v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * ch(16) + 0.7152 * ch(8) + 0.0722 * ch(0);
}

double _contrast(int a, int b) {
  final double la = _lum(a);
  final double lb = _lum(b);
  final double hi = la > lb ? la : lb;
  final double lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  // ── 数量与唯一性 ─────────────────────────────────────────────────────
  check(piThemeSpecs.length == 22, '共 22 套主题', '实际 ${piThemeSpecs.length}');

  final ids = <String>{};
  final nums = <int>{};
  bool allIdsUnique = true;
  bool allNumsUnique = true;
  for (final PiThemeSpec s in piThemeSpecs) {
    if (!ids.add(s.id)) allIdsUnique = false;
    if (!nums.add(s.num)) allNumsUnique = false;
  }
  check(allIdsUnique, 'id 全局唯一');
  check(allNumsUnique, 'num 全局唯一');
  check(nums.length == 22 && nums.reduce((a, b) => a < b ? a : b) == 1, 'num 覆盖 1..22');

  // ── 必填字段与色值合法性 ─────────────────────────────────────────────
  bool namesOk = true;
  bool colorsOk = true;
  bool geometryOk = true;
  for (final PiThemeSpec s in piThemeSpecs) {
    if (s.nameZh.isEmpty || s.nameEn.isEmpty || s.id.isEmpty) namesOk = false;
    final ints = <int>[
      s.canvas,
      s.pane,
      s.paneAlt,
      s.card,
      s.cardAlt,
      s.input,
      s.soft,
      s.text,
      s.text2,
      s.text3,
      s.accent,
      s.accentStrong,
      s.accentSoft,
      s.accentContrast,
      s.ok,
      s.warn,
      s.error,
      s.errorSoft,
      s.border,
      s.borderStrong,
    ];
    for (final int v in ints) {
      if (v < 0 || v > 0xFFFFFFFF) colorsOk = false;
    }
    if (s.radiusCard < 0 ||
        s.radiusBtn < 0 ||
        s.radiusInput < 0 ||
        s.radiusBubble < 0 ||
        s.borderWidth <= 0) {
      geometryOk = false;
    }
  }
  check(namesOk, '每套主题有中英文名与 id');
  check(colorsOk, '色值均在 ARGB 范围内');
  check(geometryOk, '圆角非负、描边宽度为正');

  // ── 对比度（正文/画布 ≥ 4.5；按钮 ≥ 2.0） ───────────────────────────
  final List<String> weakText = <String>[];
  final List<String> weakBtn = <String>[];
  for (final PiThemeSpec s in piThemeSpecs) {
    if (_contrast(s.text, s.canvas) < 4.5) weakText.add(s.id);
    int btn;
    int fg;
    if (s.id == 'pipoc') {
      btn = s.accentStrong;
      fg = 0xFFFFFFFF;
    } else if (s.id == 'pipog') {
      btn = 0xFFFFFFFF;
      fg = 0xFF0D0D0D;
    } else {
      btn = s.accent;
      fg = s.accentContrast;
    }
    if (_contrast(btn, fg) < 2.0) weakBtn.add(s.id);
  }
  check(weakText.isEmpty, '正文/画布对比度 ≥ 4.5', weakText.join(','));
  check(weakBtn.isEmpty, '按钮对比度 ≥ 2.0', weakBtn.join(','));

  // ── 亮度与画布一致 ───────────────────────────────────────────────────
  final List<String> darkMismatch = <String>[];
  for (final PiThemeSpec s in piThemeSpecs) {
    if (s.dark && _lum(s.canvas) >= 0.5) darkMismatch.add(s.id);
    if (!s.dark && _lum(s.canvas) < 0.5 && !s.brightnessVariants) darkMismatch.add(s.id);
  }
  check(darkMismatch.isEmpty, 'dark 标记与画布亮度一致', darkMismatch.join(','));

  // ── 官方双变体标记 ───────────────────────────────────────────────────
  final variants =
      piThemeSpecs.where((PiThemeSpec s) => s.brightnessVariants).map((s) => s.id).toSet();
  check(variants.length == 2 && variants.contains('pipoc') && variants.contains('pipog'),
      '仅官方两套支持双亮度', variants.join(','));
  check(piThemeSpecs.where((s) => s.official).length == 2, '官方主题恰 2 套');

  // ── 查询与默认映射 ───────────────────────────────────────────────────
  check(piThemeSpecById('bento')?.num == 1, 'bento → 01');
  check(piThemeSpecById('pipog')?.num == 22, 'pipog → 22');
  check(piThemeSpecById('不存在') == null, '未知 id 返回 null');
  check(piThemeSpecById(null) == null, 'null id 返回 null');
  check(piDefaultThemeIdForFlavor('pipoc') == 'pipoc', 'flavor pipoc → 21');
  check(piDefaultThemeIdForFlavor('pipog') == 'pipog', 'flavor pipog → 22');
  check(piDefaultThemeIdForFlavor(null) == 'pipoc', '未知 flavor 兜底 PiPoC');
  check(piThemeIdFromLegacyStyle('warm') == 'pipoc', '旧 warm → PiPoC');
  check(piThemeIdFromLegacyStyle('cool') == 'pipog', '旧 cool → PiPoG');
  check(piThemeIdFromLegacyStyle('other') == null, '未知旧 style 返回 null');

  // ── 官方关键令牌（v2 观感回归锚点） ──────────────────────────────────
  final pipoc = piThemeSpecById('pipoc')!;
  final pipog = piThemeSpecById('pipog')!;
  check(pipoc.canvas == 0xFFFAF9F5 && pipoc.accent == 0xFFD97757, 'PiPoC 画布/赤陶橙不变');
  check(pipog.canvas == 0xFF212121 && pipog.card == 0xFF1E1E1E, 'PiPoG 画布/卡片不变');
  check(pipoc.titleFont == PiFontRole.serif, 'PiPoC 标题衬线');
  check(pipog.radiusInput == 26, 'PiPoG 输入框圆角 26');

  print('');
  if (failures > 0) {
    print('theme_specs_test：$failures 项失败');
    exit(1);
  }
  print('theme_specs_test：全部通过');
}
