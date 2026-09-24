/// 渲染层三期（Flutter 侧）：mindmap 横向树绘制。
/// 布局：叶子按行排布，父节点垂直居中于子节点区间；每列宽 = 该深度最宽标签。
/// 连线：三次贝塞尔（父右缘 → 子左缘）。可缩放平移（InteractiveViewer）。
/// 解析失败/不支持 → 调用方回退代码块；全程零 token。
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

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
    return Container(
      width: double.infinity,
      height: maxHeight,
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InteractiveViewer(
        maxScale: 4,
        boundaryMargin: const EdgeInsets.all(80),
        child: CustomPaint(
          painter: _MindMapPainter(root: root, base: base, scheme: cs),
          child: SizedBox(
            height: maxHeight,
            width: MediaQuery.sizeOf(context).width,
          ),
        ),
      ),
    );
  }
}

class _Laid {
  _Laid(this.label, this.depth, this.tp);
  final String label;
  final int depth;
  final TextPainter tp;
  final List<_Laid> kids = [];
  Size box = Size.zero;
  Offset center = Offset.zero;
}

class _MindMapPainter extends CustomPainter {
  _MindMapPainter({required this.root, required this.base, required this.scheme});
  final MindNode root;
  final TextStyle base;
  final ColorScheme scheme;

  static const _padX = 10.0, _padY = 5.0, _gapY = 10.0, _colGap = 56.0, _top = 14.0, _left = 12.0;

  TextStyle _style(int depth) => switch (depth) {
        0 => base.copyWith(fontWeight: FontWeight.w600, color: scheme.onPrimary),
        1 => base.copyWith(fontWeight: FontWeight.w500, color: scheme.onPrimaryContainer),
        _ => base.copyWith(color: scheme.onSurface),
      };

  Color _fill(int depth) => switch (depth) {
        0 => scheme.primary,
        1 => scheme.primaryContainer,
        _ => scheme.surfaceContainerHighest,
      };

  @override
  void paint(Canvas canvas, Size size) {
    _Laid build(MindNode n, int depth) {
      final laid = _Laid(n.label, depth, TextPainter(
        text: TextSpan(text: n.label, style: _style(depth)),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 260));
      laid.box = Size(laid.tp.width + _padX * 2, laid.tp.height + _padY * 2);
      for (final c in n.children) {
        laid.kids.add(build(c, depth + 1));
      }
      return laid;
    }

    final t = build(root, 0);

    final colW = <int, double>{};
    void widths(_Laid l, int d) {
      colW[d] = math.max(colW[d] ?? 0, l.box.width);
      for (final k in l.kids) {
        widths(k, d + 1);
      }
    }

    widths(t, 0);

    double colX(int depth) {
      var x = _left;
      for (var i = 0; i < depth; i++) {
        x += (colW[i] ?? 0) + _colGap;
      }
      return x;
    }

    var cursorY = _top;
    void place(_Laid l, int d) {
      final x = colX(d) + l.box.width / 2;
      if (l.kids.isEmpty) {
        l.center = Offset(x, cursorY + l.box.height / 2);
        cursorY += l.box.height + _gapY;
      } else {
        for (final k in l.kids) {
          place(k, d + 1);
        }
        l.center =
            Offset(x, (l.kids.first.center.dy + l.kids.last.center.dy) / 2);
      }
    }

    place(t, 0);

    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = scheme.outlineVariant;
    void edges(_Laid l) {
      for (final k in l.kids) {
        final p0 = Offset(l.center.dx + l.box.width / 2, l.center.dy);
        final p1 = Offset(k.center.dx - k.box.width / 2, k.center.dy);
        canvas.drawPath(
          Path()
            ..moveTo(p0.dx, p0.dy)
            ..cubicTo(p0.dx + _colGap * .5, p0.dy, p1.dx - _colGap * .5, p1.dy, p1.dx, p1.dy),
          edge,
        );
        edges(k);
      }
    }

    edges(t);

    void nodes(_Laid l) {
      final rect = l.center - Offset(l.box.width / 2, l.box.height / 2) & l.box;
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(9));
      canvas.drawRRect(rrect, Paint()..color = _fill(l.depth));
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = scheme.outlineVariant,
      );
      l.tp.paint(canvas, rect.topLeft + Offset(_padX, (l.box.height - l.tp.height) / 2));
      for (final k in l.kids) {
        nodes(k);
      }
    }

    nodes(t);
  }

  @override
  bool shouldRepaint(_MindMapPainter old) =>
      old.root != root || old.base != base || old.scheme != scheme;
}
