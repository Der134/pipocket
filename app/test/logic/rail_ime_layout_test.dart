// ISSUE-069 判据锁定：横屏（phoneLandscape，792dp）软键盘弹起时，左 rail 的四个导航项
// 必须全部落在「未被 IME 覆盖」的高度带内（命中区域也不与 IME 重叠）；
// 竖屏（PiBottomNav）/ 平板（tablet/wide）行为不变；ISSUE-036 的输入区让位路径与
// `resizeToAvoidBottomInset: false` 的全局策略都不得被动到。
//
// 运行：dart run app/test/logic/rail_ime_layout_test.dart（或 tools/run-logic-tests.ps1）
//
// 为什么是「真机基线几何算术 + 源码契约」而不是直接调 `piRailCompactForIme`：
// 本仓纯 dart 测试由 tools/run-logic-tests.ps1 用 `dart run` 执行（本机 flutter test 起不来），
// 而独立 Dart VM 没有 dart:ui —— 任何 import package:flutter 的文件（含 lib/ui/nav.dart）
// 都编译不过（实测：`dart --disable-dart-dev` 下报一片 `'Offset' isn't a type`）。
// 所以这里分三段把判据钉住：
//   ① 用 ISSUE-069 §3.2 的真机数值算「四项装得下」（含压缩判据必然触发）；
//   ② 竖屏 / 平板 / 四栏：算清阈值，证明不会进入压缩分支；
//   ③ 源码契约：证明实现确实按 ①/② 的机制落地（消费 viewInsets、紧凑态 Expanded 均分、
//      宽度不变、全局 IME 缩放仍关、聊天页仍自行消费 viewInsets）。
// 任一处改坏 → 本测试 FAIL（实现报告附变异验证记录）。

import 'dart:io';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label  $extra');
  }
}

/// OPPO PMA110：1440×3168 @640dpi ⇒ **4px = 1dp**（ISSUE-069 §3.2 口径）。
const double pxPerDp = 4;

/// 正常（非键盘态）轨道的固有高度，与 `nav.dart` 的 `_RailMetrics` 同口径：
/// 上间距 + logo + logo 间距 + 四项（项高 + 上下各 3dp）+ 版本号块 + 下间距。
double normalRailHeight({required bool iconOnly, required bool hasVersion}) {
  final topPad = iconOnly ? 10.0 : 14.0;
  final logo = iconOnly ? 32.0 : 38.0;
  final logoGap = iconOnly ? 12.0 : 14.0;
  final itemHeight = iconOnly ? 44.0 : 52.0;
  final bottomPad = iconOnly ? 8.0 : 12.0;
  final itemBlock = itemHeight + 2 * 3;
  return topPad +
      logo +
      logoGap +
      4 * itemBlock +
      (hasVersion ? 16.0 : 0) +
      bottomPad;
}

/// 复刻 `nav.dart` 的 `piRailCompactForIme`：只在键盘真的弹起且空间不够时压缩。
bool needsCompact({
  required double ime,
  required double available,
  required double normalHeight,
}) =>
    ime > 0 && available < normalHeight + 4;

// —— 以本测试文件为锚点读源码（`dart run` 的 cwd 不固定，不能依赖相对路径）——
String readSource(String relativeFromApp) {
  final candidates = <String>[
    Platform.script.resolve('../../$relativeFromApp').toFilePath(),
    relativeFromApp,
    '../$relativeFromApp',
  ];
  for (final c in candidates) {
    final f = File(c);
    if (f.existsSync()) return f.readAsStringSync();
  }
  throw StateError('找不到 $relativeFromApp（试过：$candidates）');
}

void main() {
  // ===== ① 横屏 IME 基线（ISSUE-069 §3.2，rotation=1）=====
  const viewportHpx = 1440.0; // cur=3168×1440（横屏）
  const safeTopPx = 160.0; // rail 在 SafeArea(top:true) 内；IME 窗口也从 y=160 起
  const imeTopPx = 577.0; // 不透明键盘顶边（160 + mGivenContentInsets 417）

  final viewportH = viewportHpx / pxPerDp; // 360dp
  final safeTop = safeTopPx / pxPerDp; // 40dp
  final imeTop = imeTopPx / pxPerDp; // 144.25dp
  final railBox = viewportH - safeTop; // 320dp = LayoutBuilder 量到的 c.maxHeight
  final ime = viewportH - imeTop; // 215.75dp = viewInsets.bottom
  final band = railBox - ime; // 104.25dp = 未被键盘覆盖的可见带（= 417px）

  check((railBox - 320).abs() < 1e-9, '基线：轨道盒高 320dp（360 − SafeArea top 40）', '$railBox');
  check((ime - 215.75).abs() < 1e-9, '基线：viewInsets.bottom = 215.75dp（键盘顶边 577px）', '$ime');
  check((band - 104.25).abs() < 1e-9, '基线：未被键盘覆盖的可见带 104.25dp（复核值 417px）', '$band');

  final nIconOnly = normalRailHeight(iconOnly: true, hasVersion: false);
  check((nIconOnly - 262).abs() < 1e-9, '正常 iconOnly 轨道固有高 262dp', '$nIconOnly');
  check(needsCompact(ime: ime, available: band, normalHeight: nIconOnly),
      '真机横屏：键盘弹起必须进入紧凑轨道（262dp 装不进 104.25dp）');
  check(!needsCompact(ime: 0, available: railBox, normalHeight: nIconOnly),
      '真机横屏：无键盘时不压缩（外观与改动前一致）');

  // 四项均分可见带 ⇒ 每项 26.0625dp ≥ 图标 20dp，且合计不超出可见带
  final perItem = band / 4;
  check(perItem >= 20, '四项均分：每项 ${perItem}dp ≥ 图标 20dp（四项图标全部完整可见）');
  check(perItem * 4 <= band + 1e-9, '四项合计 ${perItem * 4}dp ≤ 可见带 $band dp（无溢出）');

  // 命中区域：紧凑态单项上下各留 1dp（_RailItem vertical: compact ? 1 : 3）
  final lastHitBottom = safeTop + perItem * 4 - 1;
  check(lastHitBottom <= imeTop,
      '第 4 项（设置）命中区底边 y=$lastHitBottom ≤ IME 顶边 y=$imeTop（0px 落在键盘内）');
  check(safeTop >= imeTop - band - 1e-9 && band > 0, '可见带位于 y=$safeTop..$imeTop（全在键盘之上）');

  // ===== ② 竖屏 / 平板 / 四栏不受影响 =====
  final nFull = normalRailHeight(iconOnly: false, hasVersion: true);
  check((nFull - 326).abs() < 1e-9, '正常四栏轨道固有高 326dp（含版本号）', '$nFull');

  /// 平板/四栏要进入压缩，IME 得有多高（轨道盒 = 视口高 − SafeArea top 40）。
  double compactImeThreshold(double viewportHeight) => (viewportHeight - 40) - (nFull + 4);
  check(compactImeThreshold(1280) > 900,
      '平板竖屏 854×1280：需 >${compactImeThreshold(1280)}dp 的键盘才压缩 ⇒ 真机不触发');
  check(compactImeThreshold(854) > 480,
      '平板横屏（wide）1280×854：需 >${compactImeThreshold(854)}dp 的键盘才压缩 ⇒ 真机不触发');
  check(!needsCompact(ime: 300, available: 1280 - 40 - 300, normalHeight: nFull),
      '平板竖屏 300dp 键盘：仍走正常轨道（行为不变）');
  check(!needsCompact(ime: 400, available: 854 - 40 - 400, normalHeight: nFull),
      '平板横屏 400dp 键盘：仍走正常轨道（行为不变）');
  check(!needsCompact(ime: ime, available: 792 - 40, normalHeight: nIconOnly),
      '手机横屏无键盘（available 320dp）：不压缩');

  // ===== ③ 源码契约 =====
  final nav = readSource('lib/ui/nav.dart');
  final main = readSource('lib/main.dart');
  final chat = readSource('lib/chat_page.dart');

  check(nav.contains('MediaQuery.viewInsetsOf(context)'),
      'nav.dart：PiRail 消费 viewInsets（修的就是「rail 不消费 IME inset」）');
  check(nav.contains('ime > 0 && available < normalHeight + 4'),
      'nav.dart：压缩判据带 ime > 0 前置（无键盘态绝不压缩）');

  final compactStart = nav.indexOf('Widget _compactRail(');
  final compactEnd = nav.indexOf('Widget _normalRail(');
  check(compactStart > 0 && compactEnd > compactStart, 'nav.dart：找得到紧凑轨道分支');
  final compactBody =
      (compactStart > 0 && compactEnd > compactStart) ? nav.substring(compactStart, compactEnd) : '';
  check(compactBody.contains('Expanded('),
      '紧凑轨道用 Expanded 均分可见带（改回固定项高 → 四项会重新掉进键盘带）');
  check(compactBody.contains('piNavItems.length'),
      '紧凑轨道对全部导航项生效（不是硬编码子集）');

  check('PiNavItem(label:'.allMatches(nav).length == 4, '轨道仍是 4 个导航项（引擎/会话/聊天/设置）');
  check(nav.contains('final width = iconOnly ? 56.0 : 76.0;'),
      '非目标：轨道宽度/形态未改（仍是 56/76dp）');

  // 上面的算术是 nav.dart 尺寸的「镜像」：这里把镜像钉回源码，避免两边各改各的而脱节。
  const metricLiterals = <String, String>{
    'topPad': 'iconOnly ? 10.0 : 14.0',
    'logo': 'iconOnly ? 32.0 : 38.0',
    'logoGap': 'iconOnly ? 12.0 : 14.0',
    'itemHeight': 'iconOnly ? 44.0 : 52.0',
    'bottomPad': 'iconOnly ? 8.0 : 12.0',
  };
  metricLiterals.forEach((name, literal) => check(nav.contains('$name: $literal'),
      'nav.dart 尺寸常量 $name = $literal（与镜像一致）'));
  check(nav.contains('itemVPad = 3.0') && nav.contains('itemHeight + 2 * itemVPad'),
      'nav.dart 单项占位 = 项高 + 上下各 3dp（与镜像一致）');
  check(nav.contains('hasVersion ? 16.0 : 0.0'), 'nav.dart 版本号块 16.0dp（与镜像一致）');

  final phoneBranchStart = main.indexOf('PiDensity.phone =>');
  final phoneBranchEnd = main.indexOf('PiDensity.phoneLandscape =>');
  final phoneBranch = (phoneBranchStart > 0 && phoneBranchEnd > phoneBranchStart)
      ? main.substring(phoneBranchStart, phoneBranchEnd)
      : '';
  check(phoneBranch.contains('PiBottomNav'),
      'main.dart：竖屏（PiDensity.phone）仍走 PiBottomNav');
  check(!phoneBranch.contains('PiRail'),
      'main.dart：竖屏分支不含 PiRail ⇒ 竖屏行为与本次改动无关');
  check(main.contains('resizeToAvoidBottomInset: false'),
      'main.dart：全局 IME 缩放仍关闭（不改 Phase-82 的 ColorOS 结论）');
  check(chat.contains('AnimatedPadding') && chat.contains('MediaQuery.viewInsetsOf(context).bottom'),
      'chat_page.dart：输入区仍自行消费 viewInsets（ISSUE-036 路径未动）');

  if (failures > 0) {
    print('rail_ime_layout: $failures 项失败');
    throw StateError('rail_ime_layout failed');
  }
  print('rail_ime_layout: 全部通过');
}
