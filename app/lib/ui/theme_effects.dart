/// 主题视觉层：画布渐变 + 签名纹理背景。
///
/// 只消费 [PiTokens] 的纯数据槽位（motif / canvasGradient / glowColor / 色板），
/// 不在业务页面里散落 22 套风格的 if-else。**组件级签名**见 `ui/theme_signature.dart`。
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme.dart';

/// 包住 App body：按主题画渐变画布与签名纹理（无渐变无纹理时零开销直通）。
class PiThemeBackground extends StatelessWidget {
  const PiThemeBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final gradient = t.canvasGradient;
    final hasMotif = t.motif != PiMotif.none || t.motif2 != null;
    if (gradient == null && !hasMotif) return child;
    return Stack(children: [
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: gradient == null ? t.bg : null,
            gradient: gradient == null
                ? null
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: gradient,
                  ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
      if (hasMotif)
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _PiMotifPainter(
                motif: t.motif,
                motif2: t.motif2,
                accent: t.accent,
                glow: t.glowColor ?? t.accent,
                text: t.text,
                dark: t.dark,
              ),
            ),
          ),
        ),
      child,
    ]);
  }
}

class _PiMotifPainter extends CustomPainter {
  _PiMotifPainter({
    required this.motif,
    required this.motif2,
    required this.accent,
    required this.glow,
    required this.text,
    required this.dark,
  });

  final PiMotif motif;
  final PiMotif? motif2;
  final Color accent;
  final Color glow;
  final Color text;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    _paint(canvas, size, motif);
    final m2 = motif2;
    if (m2 != null) _paint(canvas, size, m2);
  }

  void _paint(Canvas canvas, Size size, PiMotif m) {
    switch (m) {
      case PiMotif.none:
        break;
      case PiMotif.hairlineGrid:
        _grid(canvas, size, 8, text.withValues(alpha: dark ? .05 : .045), 0.5);
      case PiMotif.grid:
        _grid(canvas, size, 24, text.withValues(alpha: dark ? .07 : .05), 1);
      case PiMotif.scanlines:
        final paint = Paint()
          ..color = (dark ? glow : text).withValues(alpha: dark ? .05 : .04)
          ..strokeWidth = 1;
        for (double y = 0; y < size.height; y += 4) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      case PiMotif.dots:
        final paint = Paint()..color = accent.withValues(alpha: dark ? .12 : .10);
        for (double y = 12; y < size.height; y += 18) {
          for (double x = 12; x < size.width; x += 18) {
            canvas.drawCircle(Offset(x, y), 1.6, paint);
          }
        }
      case PiMotif.stripes:
        final paint = Paint()
          ..color = text.withValues(alpha: dark ? .05 : .04)
          ..strokeWidth = 5;
        for (double x = -size.height; x < size.width; x += 22) {
          canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), paint);
        }
      case PiMotif.confetti:
        final colors = <Color>[
          accent.withValues(alpha: .16),
          glow.withValues(alpha: .14),
          text.withValues(alpha: .08),
        ];
        const points = <(double, double)>[
          (0.08, 0.06), (0.32, 0.12), (0.61, 0.05), (0.86, 0.14),
          (0.18, 0.42), (0.74, 0.38), (0.46, 0.66), (0.9, 0.58),
          (0.12, 0.84), (0.56, 0.9), (0.82, 0.78),
        ];
        for (int i = 0; i < points.length; i++) {
          final paint = Paint()..color = colors[i % colors.length];
          final c = Offset(points[i].$1 * size.width, points[i].$2 * size.height);
          switch (i % 3) {
            case 0:
              canvas.drawCircle(c, 3.2, paint);
            case 1:
              canvas.drawRect(Rect.fromCenter(center: c, width: 7, height: 7), paint);
            default:
              final path = Path()
                ..moveTo(c.dx, c.dy - 4)
                ..lineTo(c.dx + 4, c.dy + 3)
                ..lineTo(c.dx - 4, c.dy + 3)
                ..close();
              canvas.drawPath(path, paint);
          }
        }
      case PiMotif.hazard:
        final paint = Paint()..strokeWidth = 10;
        for (double x = -size.height; x < size.width + 60; x += 20) {
          paint.color = x.isNegative ? const Color(0x33FFCC00) : const Color(0x2A000000);
          canvas.drawLine(Offset(x, 0), Offset(x + 56, 56), paint);
        }
      case PiMotif.leather:
        // 皮革：边缘暗角 + 顶部缝线（不引入图片资产）。
        final vignette = Paint()
          ..shader = ui.Gradient.radial(
            Offset(size.width / 2, size.height / 2),
            size.longestSide * .75,
            [Colors.transparent, Colors.black.withValues(alpha: .28)],
          );
        canvas.drawRect(Offset.zero & size, vignette);
        final stitch = Paint()
          ..color = const Color(0x66FFE9C8)
          ..strokeWidth = 1.4;
        const dash = 7.0, gap = 6.0;
        for (double x = 18; x < size.width - 18; x += dash + gap) {
          canvas.drawLine(Offset(x, 10), Offset(x + dash, 10), stitch);
          canvas.drawLine(Offset(x, size.height - 10), Offset(x + dash, size.height - 10), stitch);
        }
      case PiMotif.aurora:
        void blob(double fx, double fy, double fr, Color color) {
          final paint = Paint()
            ..shader = ui.Gradient.radial(
              Offset(fx * size.width, fy * size.height),
              fr * size.shortestSide,
              [color, color.withValues(alpha: 0)],
            );
          canvas.drawRect(Offset.zero & size, paint);
        }

        blob(0.2, 0.15, 0.55, glow.withValues(alpha: .16));
        blob(0.85, 0.3, 0.5, const Color(0x337928CA));
        blob(0.5, 0.9, 0.6, const Color(0x2200D9F5));
      case PiMotif.perspectiveGrid:
        final horizon = size.height * .62;
        final paint = Paint()
          ..color = glow.withValues(alpha: .22)
          ..strokeWidth = 1;
        for (double x = -size.width; x <= size.width * 2; x += size.width / 9) {
          canvas.drawLine(Offset(size.width / 2, horizon), Offset(x, size.height), paint);
        }
        double y = horizon;
        double step = 4;
        while (y < size.height) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
          step *= 1.5;
          y += step;
        }
      case PiMotif.gauge:
        // 拟物表头：右下角两枚半圆弧刻度（极简示意，不阻塞内容）。
        final paint = Paint()
          ..color = glow.withValues(alpha: .16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        final center = Offset(size.width - 58, size.height - 46);
        canvas.drawArc(Rect.fromCircle(center: center, radius: 34), 3.14, 1.5, false, paint);
        canvas.drawArc(Rect.fromCircle(center: center, radius: 24), 3.14, 1.5, false, paint);
    }
  }

  void _grid(Canvas canvas, Size size, double step, Color color, double width) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PiMotifPainter old) =>
      old.motif != motif ||
      old.motif2 != motif2 ||
      old.accent != accent ||
      old.glow != glow ||
      old.text != text ||
      old.dark != dark;
}

/// 半透明磨砂面板：主题带 `backdropBlur`（03 Glass / 18 Aurora）时套 BackdropFilter，
/// 其余主题零额外开销直通。
class PiPaneSurface extends StatelessWidget {
  const PiPaneSurface({
    super.key,
    required this.color,
    required this.child,
    this.border,
    this.padding,
  });

  final Color color;
  final Widget child;
  final BoxBorder? border;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final double? blur = PiTokens.of(context).backdropBlur;
    final Widget box = Container(
      decoration: BoxDecoration(color: color, border: border),
      padding: padding,
      child: child,
    );
    if (blur == null) return box;
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: box,
      ),
    );
  }
}
