/// 渲染层三期（纯逻辑侧）：mindmap 横向树布局 —— 把解析出的树算成节点框 + 内容尺寸。
///
/// 为什么与 mindmap_view.dart 分开：布局是纯计算，按 ISSUE-033 纪律（不依赖 Flutter 的
/// 逻辑一律拆出去）才能用 `dart run` 直接单测。文本测量走回调注入 —— Flutter 侧给
/// TextPainter，测试侧给假测量器，本文件因此零 flutter 依赖。
///
/// 布局规则与 phase-61 真机验收的观感保持一致：
/// - 每列宽 = 该深度最宽节点框，列间固定 [kMindmapColGap]；
/// - 叶子按行自上而下堆叠，父节点垂直居中于首尾子节点之间；
/// - 输出 width/height 是**自然尺寸**（未缩放），视图据此算 fit-content 缩放比。
library;

import 'dart:math' as math;

import 'mindmap_render.dart';

const kMindmapPadX = 10.0; // 框内左右内边距
const kMindmapPadY = 5.0; // 框内上下内边距
const kMindmapGapY = 10.0; // 兄弟行间距
const kMindmapColGap = 56.0; // 列间距（连线也按它取贝塞尔控制点）
const kMindmapTop = 14.0; // 内容上下留白
const kMindmapLeft = 12.0; // 内容左右留白
const kMindmapLabelMaxWidth = 260.0; // 单个标签的可换行宽度上限

/// 一个节点框：cx/cy 为中心点，w/h 为框尺寸（已含内边距）。
class MindmapBox {
  const MindmapBox({
    required this.label,
    required this.depth,
    required this.cx,
    required this.cy,
    required this.w,
    required this.h,
    required this.children,
  });

  final String label;
  final int depth;
  final double cx;
  final double cy;
  final double w;
  final double h;
  final List<MindmapBox> children;

  double get left => cx - w / 2;
  double get right => cx + w / 2;
  double get top => cy - h / 2;
  double get bottom => cy + h / 2;
}

/// 布局结果：树 + 内容自然尺寸。
class MindmapLayout {
  const MindmapLayout(this.root, this.width, this.height);

  final MindmapBox root;
  final double width;
  final double height;

  /// phase-62 修 3 起只做宽适配，phase-63 补齐第二轴：宽或高任一方向超出可视区就整体缩小，
  /// 让整棵树在框内一次看全（旧行为：纵向超 maxHeight 时底部节点被裁一半，得手动平移）。
  /// 只缩不放；某轴传 0/负数表示该轴不设限。
  double fitScale(double maxWidth, double maxHeight) {
    var s = 1.0;
    if (maxWidth > 0 && width > maxWidth) s = maxWidth / width;
    if (maxHeight > 0 && height > maxHeight) s = math.min(s, maxHeight / height);
    return s;
  }
}

/// measure(label, depth) → 该标签的**文本**尺寸（不含内边距）。
MindmapLayout layoutMindmap(
    MindNode root, (double w, double h) Function(String label, int depth) measure) {
  _Node build(MindNode n, int depth) {
    final (tw, th) = measure(n.label, depth);
    final node = _Node(n.label, depth, tw + kMindmapPadX * 2, th + kMindmapPadY * 2);
    for (final c in n.children) {
      node.kids.add(build(c, depth + 1));
    }
    return node;
  }

  final t = build(root, 0);

  final colW = <int, double>{};
  void widths(_Node l, int d) {
    colW[d] = math.max(colW[d] ?? 0, l.w);
    for (final k in l.kids) {
      widths(k, d + 1);
    }
  }

  widths(t, 0);

  double colX(int depth) {
    var x = kMindmapLeft;
    for (var i = 0; i < depth; i++) {
      x += (colW[i] ?? 0) + kMindmapColGap;
    }
    return x;
  }

  var cursorY = kMindmapTop;
  void place(_Node l, int d) {
    l.cx = colX(d) + l.w / 2;
    if (l.kids.isEmpty) {
      l.cy = cursorY + l.h / 2;
      cursorY += l.h + kMindmapGapY;
    } else {
      for (final k in l.kids) {
        place(k, d + 1);
      }
      l.cy = (l.kids.first.cy + l.kids.last.cy) / 2;
    }
  }

  place(t, 0);

  // 内容尺寸取所有节点框的右缘/下缘，再加与左上对称的留白 —— 视图拿它判两轴要不要缩放。
  var maxRight = 0.0, maxBottom = 0.0;
  void bounds(_Node l) {
    maxRight = math.max(maxRight, l.cx + l.w / 2);
    maxBottom = math.max(maxBottom, l.cy + l.h / 2);
    for (final k in l.kids) {
      bounds(k);
    }
  }

  bounds(t);

  return MindmapLayout(
      _freeze(t), maxRight + kMindmapLeft, maxBottom + kMindmapTop);
}

MindmapBox _freeze(_Node n) => MindmapBox(
      label: n.label,
      depth: n.depth,
      cx: n.cx,
      cy: n.cy,
      w: n.w,
      h: n.h,
      children: [for (final k in n.kids) _freeze(k)],
    );

/// 布局过程中的可变中间态，不外泄（对外只给 [_freeze] 出来的 MindmapBox）。
class _Node {
  _Node(this.label, this.depth, this.w, this.h);

  final String label;
  final int depth;
  final double w;
  final double h;
  final List<_Node> kids = [];
  double cx = 0;
  double cy = 0;
}
