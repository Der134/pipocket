/// 主题层 v2（A2 已锁定 C 风格 Material You，A/B 两套已移除）。
/// 亮度三档（浅色/深色/跟随系统）× 种子色（默认紫/森林绿/青/深天蓝），
/// 全部经 ColorScheme.fromSeed 生成——种子=默认紫时即 A2 批准的原始观感。
library;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 亮度模式：浅色/深色/跟随系统
enum BrightnessMode { light, dark, system }

/// 可选种子色（用户拍板的 6 选 1 中的 3 个颜色项）
class ThemeSeed {
  static const purple = Color(0xFF6750A4); // C 风格默认
  static const forestGreen = Color(0xFF228B22);
  static const cyan = Color(0xFF00FFFF);
  static const deepSkyBlue = Color(0xFF00BFFF);

  static const named = <String, Color>{
    '默认紫': purple,
    '森林绿 #228B22': forestGreen,
    '青色 #00FFFF': cyan,
    '深天蓝 #00BFFF': deepSkyBlue,
  };
}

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
    required this.dark,
  });

  final Color scaffold, surface, surfaceAlt, onSurface, onSurfaceDim;
  final Color accent, accentSoft, ok, warn, danger;
  final bool dark;

  /// C 风格固定大圆角（A2 §2）
  double get radius => 22;

  ThemeData theme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: dark ? Brightness.dark : Brightness.light,
    );
    final base = dark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: onSurfaceDim.withValues(alpha: 0.25)),
        ),
      ),
    );
  }
}

Palette buildPalette(BrightnessMode mode, Color seed, Brightness systemBrightness) {
  final dark = mode == BrightnessMode.dark ||
      (mode == BrightnessMode.system && systemBrightness == Brightness.dark);
  final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: dark ? Brightness.dark : Brightness.light);
  return Palette(
    scaffold: scheme.surface,
    surface: scheme.surfaceContainerLow,
    surfaceAlt: scheme.surfaceContainerHighest,
    onSurface: scheme.onSurface,
    onSurfaceDim: scheme.onSurfaceVariant,
    accent: scheme.primary,
    accentSoft: scheme.primaryContainer,
    ok: dark ? const Color(0xFFA5D6A7) : const Color(0xFF386A20),
    warn: dark ? const Color(0xFFEFB8C8) : const Color(0xFF7D5260),
    danger: dark ? const Color(0xFFF2B8B5) : const Color(0xFFB3261E),
    dark: dark,
  );
}

/// 全局主题状态：亮度模式 + 种子色，SharedPreferences 持久化。
class ThemeConfig {
  const ThemeConfig(this.mode, this.seed);
  final BrightnessMode mode;
  final Color seed;

  static const def = ThemeConfig(BrightnessMode.system, ThemeSeed.purple);

  static Future<ThemeConfig> load() async {
    final sp = await SharedPreferences.getInstance();
    final mode = BrightnessMode.values[sp.getInt('theme.mode') ?? 2];
    final seedKey = sp.getString('theme.seed') ?? '默认紫';
    return ThemeConfig(mode, ThemeSeed.named[seedKey] ?? ThemeSeed.purple);
  }

  Future<void> save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setInt('theme.mode', mode.index);
    final keys = ThemeSeed.named.entries.where((e) => e.value == seed).map((e) => e.key).toList();
    await sp.setString('theme.seed', keys.isEmpty ? '默认紫' : keys.first);
  }
}

/// 唯一主题状态源（main/pages 共用，避免循环 import）
final themeNotifier = ValueNotifier<ThemeConfig>(ThemeConfig.def);
