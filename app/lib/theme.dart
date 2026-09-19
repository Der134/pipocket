/// PiPocket 主题层（A2 未锁定前的三套风格 token）。
library;
/// 结构层（页面/组件）与配色解耦：换风格只改 [AppStyle]，
/// 三套 token 一一对应 design/mockups 下的三套 HTML demo。
import 'package:flutter/material.dart';

/// 可选风格；批次2 用户选定后其余两套移除，当前临时默认 B 终端风。
enum AppStyle { terminal, paper, materialYou }

class Palette {
  const Palette({
    required this.scaffold,
    required this.surface,
    required this.surfaceAlt,
    required this.onSurface,
    required this.onSurfaceDim,
    required this.accent,
    required this.accentSoft,
    required this.ok,
    required this.warn,
    required this.danger,
    required this.radius,
    required this.mono,
    required this.dark,
  });

  final Color scaffold, surface, surfaceAlt, onSurface, onSurfaceDim;
  final Color accent, accentSoft, ok, warn, danger;
  final double radius;
  final bool mono; // B 风格全局等宽，A/C 仅代码块等宽
  final bool dark;

  ThemeData theme() {
    final base = dark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: accent,
      surface: surface,
    );
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: onSurfaceDim.withValues(alpha: 0.25)),
        ),
      ),
      // 等宽风格时全局字体走 monospace 回退，模拟终端观感
      textTheme: base.textTheme.apply(
        fontFamilyFallback: mono ? ['Consolas', 'Cascadia Mono', 'monospace'] : ['Segoe UI', 'MiSans'],
      ),
      dividerColor: onSurfaceDim.withValues(alpha: 0.3),
    );
  }
}

const terminal = Palette(
  scaffold: Color(0xFF0D1117),
  surface: Color(0xFF161B22),
  surfaceAlt: Color(0xFF1C2330),
  onSurface: Color(0xFFD7DDE6),
  onSurfaceDim: Color(0xFF8B949E),
  accent: Color(0xFF3FB950),
  accentSoft: Color(0xFF1F3A28),
  ok: Color(0xFF3FB950),
  warn: Color(0xFFE3B341),
  danger: Color(0xFFF85149),
  radius: 6,
  mono: true,
  dark: true,
);

const paper = Palette(
  scaffold: Color(0xFFFAF7F2),
  surface: Color(0xFFFFFDF9),
  surfaceAlt: Color(0xFFF1ECE3),
  onSurface: Color(0xFF2C2A26),
  onSurfaceDim: Color(0xFF6F6A60),
  accent: Color(0xFFC2571B),
  accentSoft: Color(0xFFF4E3D5),
  ok: Color(0xFF3D7A4E),
  warn: Color(0xFFB08A2E),
  danger: Color(0xFFB3402E),
  radius: 14,
  mono: false,
  dark: false,
);

const materialYou = Palette(
  scaffold: Color(0xFFFEF7FF),
  surface: Color(0xFFF3EDF7),
  surfaceAlt: Color(0xFFE8DEF8),
  onSurface: Color(0xFF1D1B20),
  onSurfaceDim: Color(0xFF49454F),
  accent: Color(0xFF6750A4),
  accentSoft: Color(0xFFEADDFF),
  ok: Color(0xFF386A20),
  warn: Color(0xFF7D5260),
  danger: Color(0xFFB3261E),
  radius: 22,
  mono: false,
  dark: false,
);

Palette paletteOf(AppStyle s) =>
    switch (s) { AppStyle.terminal => terminal, AppStyle.paper => paper, AppStyle.materialYou => materialYou };
