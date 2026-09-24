/// 渲染层三期（Flutter 侧）：mindmap 横向树绘制。
/// 布局在 mindmap_layout.dart（纯 Dart 可单测）；这里只做测量注入 + 缩放 + 绘制。
/// phase-62 修 3 + phase-63：树宽或树高超出气泡可视区时按 fit-content 整体缩小到刚好放得下，
/// 框高同时贴合内容（旧行为：固定 360 高 + 视口宽，宽树要手动平移、长树底部被裁、小树下面一大片空白）。
/// 解析失败/不支持 → 调用方回退代码块；全程零 token。
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'mindmap_layout.dart';
import 'mindmap_render.dart';

class MindMapView extends StatelessWidget {
  const MindMapView({
    super.key,
    required this.root,
    required this.base,
    this.maxHeight = 360,
  });
  final MindNode root;
  final TextStyle base;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, c) {
      // 宽度由外层气泡给定；理论上不会无界，真遇到就退回屏幕宽，别崩。
      final vpW = c.maxWidth.isFinite
          ? c.maxWidth
          : MediaQuery.sizeOf(context).width;
      final layout = layoutMindmap(root,
          (label, depth) {
        final tp = _text(label, base, cs, depth)
          ..layout(maxWidth: kMindmapLabelMaxWidth);
        return (tp.width, tp.height);
      });
      final fit = layout.fitScale(vpW, maxHeight);
      final contentH = layout.height * fit;
      // 两轴一起适配后 contentH 必然 ≤ maxHeight：框高就是内容高，不再出现底部裁切。
      return Container(
        width: double.infinity,
        height: contentH,
        margin: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: cs.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InteractiveViewer(
          maxScale: 4,
          // phase-63：适配态不许把树拖出画框（旧值 80 让手指轻微横移就把根节点推出左边界，
          // 实测约 30px 的裁切且不会弹回）。boundaryMargin 归零后 1:1 时不能平移，
          // 放大到 >1 仍可正常拖动查看。
          boundaryMargin: EdgeInsets.zero,
          // 适配后仍要能放大看小字；child 至少占满视口宽，缩放发生在 canvas 里。
          child: SizedBox(
            width: math.max(vpW, layout.width * fit),
            height: contentH,
            child: CustomPaint(
              painter: _MindMapPainter(layout: layout, scale: fit,
                  base: base, scheme: cs),
            ),
          ),
        ),
      );
    });
  }
}

/// 深度 → 标签样式 / 节点底色。测量与绘制共用，保证框尺寸和实际画出来的字一致。
TextStyle _styleFor(TextStyle base, ColorScheme scheme, int depth) =>
    switch (depth) {
      0 => base.copyWith(fontWeight: FontWeight.w600, color: scheme.onPrimary),
      1 => base.copyWith(
          fontWeight: FontWeight.w500, color: scheme.onPrimaryContainer),
      _ => base.copyWith(color: scheme.onSurface),
    };

Color _fillFor(ColorScheme scheme, int depth) => switch (depth) {
      0 => scheme.primary,
      1 => scheme.primaryContainer,
      _ => scheme.surfaceContainerHighest,
    };

TextPainter _text(String label, TextStyle base, ColorScheme scheme, int depth) =>
    TextPainter(
      text: TextSpan(text: label, style: _styleFor(base, scheme, depth)),
      textDirection: TextDirection.ltr,
    );

class _MindMapPainter extends CustomPainter {
  _MindMapPainter(
      {required this.layout,
      required this.scale,
      required this.base,
      required this.scheme});

  final MindmapLayout layout;
  final double scale;
  final TextStyle base;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    // 在自然坐标里画，整体乘 fit-content 缩放比。
    canvas.save();
    canvas.scale(scale);
    _edges(canvas, layout.root);
    _nodes(canvas, layout.root);
    canvas.restore();
  }

  void _edges(Canvas canvas, MindmapBox l) {
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = scheme.outlineVariant;
    for (final k in l.children) {
      final p0 = Offset(l.right, l.cy);
      final p1 = Offset(k.left, k.cy);
      canvas.drawPath(
        Path()
          ..moveTo(p0.dx, p0.dy)
          ..cubicTo(p0.dx + kMindmapColGap * .5, p0.dy,
              p1.dx - kMindmapColGap * .5, p1.dy, p1.dx, p1.dy),
        edge,
      );
      _edges(canvas, k);
    }
  }

  void _nodes(Canvas canvas, MindmapBox l) {
    final rect = Rect.fromLTWH(l.left, l.top, l.w, l.h);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(9));
    canvas.drawRRect(rrect, Paint()..color = _fillFor(scheme, l.depth));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = scheme.outlineVariant,
    );
    final tp = _text(l.label, base, scheme, l.depth)
      ..layout(maxWidth: kMindmapLabelMaxWidth);
    tp.paint(
        canvas, rect.topLeft + Offset(kMindmapPadX, (l.h - tp.height) / 2));
    for (final k in l.children) {
      _nodes(canvas, k);
    }
  }

  @override
  bool shouldRepaint(_MindMapPainter old) =>
      old.layout != layout ||
      old.scale != scale ||
      old.base != base ||
      old.scheme != scheme;
}
