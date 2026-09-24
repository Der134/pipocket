// 渲染层三期（纯逻辑侧）：mindmap 布局单测（纯 dart，零 flutter 依赖）。
//
// 关注点：列宽 / 行排布 / 父节点居中 / 内容尺寸 / fit-content 缩放比 —— 这些决定
// phase-62 修 3「宽树自动缩放到适配」成立与否。文本测量走回调注入，假测量器
// 每字符 8dp、行高 16dp，所以断言可以写成精确等式，也不需要 flutter_test。
//
// 运行：dart run app/test/logic/mindmap_layout_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;
import 'dart:math' as math;

import '../../lib/mindmap_layout.dart';
import '../../lib/mindmap_render.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

/// 按标签找框（找不到返回 null，让调用方的 `!` 直接把失败暴露成异常）。
MindmapBox? find(MindmapBox node, String label) {
  if (node.label == label) return node;
  for (final k in node.children) {
    final r = find(k, label);
    if (r != null) return r;
  }
  return null;
}

/// 固定文本测量器：宽 = 8dp/字符，高 = 16dp（与真实字体无关，只验布局规则）。
(double, double) text(String label, int depth) => (label.length * 8.0, 16.0);

void main() {
  // ── 单节点：框尺寸 = 文本 + 内边距；内容尺寸含四周留白 ──────────────
  final solo = layoutMindmap(MindNode('root'), text);
  check(solo.root.children.isEmpty, '单节点无子');
  check(solo.root.w == 4 * 8 + kMindmapPadX * 2 &&
      solo.root.h == 16 + kMindmapPadY * 2, '框 = 文本 + 内边距',
      '${solo.root.w}×${solo.root.h}');
  check(solo.root.left == kMindmapLeft && solo.root.top == kMindmapTop,
      '首节点锚在 (kMindmapLeft, kMindmapTop)', '${solo.root.left},${solo.root.top}');
  check(solo.width == solo.root.right + kMindmapLeft,
      '内容宽 = 最右缘 + 与左侧对称的留白', 'w=${solo.width}');
  check(solo.height == solo.root.bottom + kMindmapTop,
      '内容高 = 最下缘 + 与上方对称的留白', 'h=${solo.height}');

  // ── 三兄弟：按解析顺序下排、间距固定、父垂直居中、同深度同列 ────────
  final t = parseMindmap('mindmap\n  root\n    a\n    b\n    c')!;
  final lay = layoutMindmap(t, text);
  final a = find(lay.root, 'a')!, b = find(lay.root, 'b')!, c = find(lay.root, 'c')!;
  check(b.cy > a.cy && c.cy > b.cy, '兄弟按解析顺序自上而下');
  check(b.top - a.bottom == kMindmapGapY && c.top - b.bottom == kMindmapGapY,
      '兄弟行间距 = kMindmapGapY', '${b.top - a.bottom}');
  check(lay.root.cy == (a.cy + c.cy) / 2, '父节点垂直居中于首尾子节点');
  check(a.left == b.left && b.left == c.left, '同深度落在同一列（左缘对齐）');
  check(a.left - lay.root.right == kMindmapColGap,
      '子列左缘 = 父列右缘 + 列间距', '${a.left - lay.root.right}');

  // ── 列宽取整列最宽者：窄兄弟不能把列挤窄（否则子列会压到兄弟身上）──
  final wide = parseMindmap('mindmap\n  r\n    ab\n      x\n    n\n      y')!;
  final wl = layoutMindmap(wide, text);
  final ab = find(wl.root, 'ab')!, n = find(wl.root, 'n')!;
  final x = find(wl.root, 'x')!, y = find(wl.root, 'y')!;
  check(ab.left == n.left, 'depth1 两个节点左缘对齐（同列，不按各自宽居中）');
  check(x.left - ab.right == kMindmapColGap,
      '第二列起点由第一列**最宽**者决定', '${x.left - ab.right}');
  check(x.left - n.right > kMindmapColGap, '窄兄弟不会把列挤窄');
  check(x.left == y.left, 'depth2 同列（父子对齐不受各自标签宽窄影响）');

  // ── depth 要传给测量器：分层样式（粗体/颜色）决定文本尺寸 ──────────
  final seenDepths = <int>[];
  layoutMindmap(t, (label, depth) {
    seenDepths.add(depth);
    return (8.0, 16.0);
  });
  check(seenDepths.length == 4 &&
      seenDepths.contains(0) && seenDepths.contains(1),
      'measure 每个节点一次，且收到真实 depth', '$seenDepths');

  // ── 长标签：布局尊重测量器的换行上限，不会撑出巨型列 ────────────────
  final longLabel = '很长的中文标签' * 6; // 8dp/字符 → 自然宽远超 260
  final capped = layoutMindmap(MindNode(longLabel), (label, depth) {
    final natural = label.length * 8.0;
    return (math.min(natural, kMindmapLabelMaxWidth), 16.0); // 模拟 TextPainter maxWidth
  });
  check(capped.root.w <= kMindmapLabelMaxWidth + kMindmapPadX * 2,
      '列宽受测量器换行上限约束', 'w=${capped.root.w}');

  // ── fitScale：宽或高任一轴超限就整体缩小，够窄够矮保持 1:1 ──────────
  MindmapLayout mk(double width, [double height = 100]) =>
      MindmapLayout(lay.root, width, height);
  check(mk(300).fitScale(360, 360) == 1.0, '两轴都不超 → 不缩放');
  check(mk(360, 360).fitScale(360, 360) == 1.0, '两轴恰好等尺寸 → 不缩放（边界）');
  check(mk(720).fitScale(360, 360) == 0.5, '仅超宽 → 由宽决定');
  check(mk(300, 800).fitScale(360, 400) == 0.5, '仅超高 → 由高决定（phase-63 修底部裁切）');
  check(mk(720, 600).fitScale(360, 400) == 0.5, '两轴都超 → 取更小者（宽更紧）');
  check(mk(720, 900).fitScale(360, 300) == 1 / 3, '两轴都超且高度更紧 → 由高决定');
  check(mk(720, 900).fitScale(360, 0) == 0.5 &&
      mk(720, 900).fitScale(360, -1) == 0.5, '高度轴 0/负 → 该轴不设限');
  check(mk(720).fitScale(0, 360) == 1.0 && mk(720).fitScale(-50, 360) == 1.0,
      '视口宽 0/负 → 拒绝缩放（不画成隐形）');
  void fits(String tag, double w, double h, double vpW, double maxH) {
    final l = mk(w, h);
    final s = l.fitScale(vpW, maxH);
    check(l.width * s <= vpW + 1e-9 && l.height * s <= maxH + 1e-9,
        '$tag 缩放后两轴都在框内', 's=$s');
  }

  fits('超宽树', 4000, 100, 360, 360);
  fits('超高树', 300, 4000, 360, 360);
  fits('两轴都超', 4000, 4000, 360, 360);
  fits('小树', 120, 60, 360, 360);

  // ── 四层深树：所有内容都在内容框内 → 缩放后不会画出画框 ─────────────
  final deep = parseMindmap('mindmap\n  root\n    渲染优化\n      memo\n        浅比较\n      虚拟列表\n    状态管理')!;
  final dl = layoutMindmap(deep, (label, depth) => (label.length * 30.0, 16.0));
  void walk(MindmapBox l) {
    check(l.left >= 0 && l.top >= 0 && l.right <= dl.width && l.bottom <= dl.height,
        '「${l.label}」在内容框内',
        'L${l.left} T${l.top} R${l.right} B${l.bottom} / W${dl.width} H${dl.height}');
    for (final k in l.children) {
      walk(k);
    }
  }

  walk(dl.root);
  check(dl.width > lay.width, '更深更宽的树自然宽更大（需要缩放的来源）');
  check(find(dl.root, 'root')!.depth == 0 &&
      find(dl.root, '浅比较')!.depth == 3, '深度沿树递增');
  check(dl.fitScale(lay.width, 1e9) < 1.0, '把深树塞进气泡宽度时确实需要缩放');
  check(dl.fitScale(lay.width, 360) <= dl.fitScale(lay.width, 1e9),
      '加上 360 高度预算后缩放只增不减 → 底部不会再被裁');
  check(dl.height * dl.fitScale(lay.width, 360) <= 360 + 1e-9,
      '深树在 360 框高内完整放得下', 'h=${dl.height}');

  if (failures > 0) {
    print('\nmindmap_layout_test: $failures 个失败');
    exit(1);
  }
  print('\nmindmap_layout_test: 全部通过');
}
