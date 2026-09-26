// v2 UI 重构 P1：布局断点判定纯逻辑测试（四档 + 边界）。
//
// 运行：dart run app/test/logic/layout_breakpoints_test.dart

import '../../lib/layout_breakpoints.dart';

int failures = 0;
void check(bool ok, String label) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label');
  }
}

void main() {
  void eq(PiDensity actual, PiDensity expected, String label) =>
      check(actual == expected, '$label（$actual）');

  // 设计稿矩阵
  eq(resolveDensity(360, 792), PiDensity.phone, 'OPPO 竖屏 360×792');
  eq(resolveDensity(792, 360), PiDensity.phoneLandscape, 'OPPO 横屏 792×360');
  eq(resolveDensity(854, 1280), PiDensity.tablet, 'Pad 竖屏 854×1280');
  eq(resolveDensity(1280, 854), PiDensity.wide, 'Pad 横屏 1280×854');

  // 边界
  eq(resolveDensity(699, 900), PiDensity.phone, '699 宽仍为手机档');
  eq(resolveDensity(700, 900), PiDensity.tablet, '700 宽进入平板档');
  eq(resolveDensity(1100, 500), PiDensity.phoneLandscape, '1100×500 仍是手机横屏');
  eq(resolveDensity(1100, 501), PiDensity.tablet, '1100×501 回落平板档');
  eq(resolveDensity(1101, 500), PiDensity.wide, '1101 宽进入四栏档');
  eq(resolveDensity(900, 400), PiDensity.phoneLandscape, '900×400 手机横屏');
  eq(resolveDensity(900, 800), PiDensity.tablet, '900×800 平板');

  if (failures > 0) {
    print('layout_breakpoints: $failures 项失败');
    throw StateError('layout_breakpoints failed');
  }
  print('layout_breakpoints: 全部通过');
}
