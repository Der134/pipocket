/// 主题层 v3（UI 重构）：PiTokens 四套 token（B 浅/深、A 深/浅）。
///
/// - `ThemeConfig`：亮度三档 + 风格（warm/cool），SharedPreferences 持久化；
///   风格默认值来自构建 flavor（PiPoC=warm / PiPoG=cool）。
/// - `Palette` / `PaletteScope`：旧页面兼容适配层（映射到 PiTokens），
///   新组件一律直接使用 `PiTokens.of(context)`；旧页面逐页迁移后删除。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:shared_preferences/shared_preferences.dart';

import 'ui/tokens.dart';

export 'ui/tokens.dart' show PiTokens, PiStyle, PiSyntax, PiDensity, resolveDensity, PiFont;

/// 亮度模式：浅色/深色/跟随系统
enum BrightnessMode { light, dark, system }

/// flavor → 默认风格。
PiStyle defaultPiStyle() {
  final flavor = appFlavor ?? '';
  if (flavor.contains('pipog')) return PiStyle.cool;
  return PiStyle.warm;
}

/// 全局主题状态：亮度 + 风格，SharedPreferences 持久化。
class ThemeConfig {
  const ThemeConfig(this.mode, this.style);
  final BrightnessMode mode;
  final PiStyle style;

  static ThemeConfig get def => ThemeConfig(BrightnessMode.system, defaultPiStyle());

  static Future<ThemeConfig> load() async {
    final sp = await SharedPreferences.getInstance();
    final mode = BrightnessMode.values[sp.getInt('theme.mode') ?? 2];
    final styleKey = sp.getString('theme.style');
    final style = styleKey == 'cool'
        ? PiStyle.cool
        : styleKey == 'warm'
            ? PiStyle.warm
            : defaultPiStyle();
    return ThemeConfig(mode, style);
  }

  Future<void> save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setInt('theme.mode', mode.index);
    await sp.setString('theme.style', style.name);
  }

  bool isDark(Brightness system) =>
      mode == BrightnessMode.dark || (mode == BrightnessMode.system && system == Brightness.dark);

  PiTokens tokens(Brightness system) => PiTokens.resolve(style, isDark(system));
}

/// 唯一主题状态源（main/pages 共用，避免循环 import）
final themeNotifier = ValueNotifier<ThemeConfig>(ThemeConfig.def);

/// 由 token 生成 ThemeData（Material 组件跟随 token，而非 fromSeed）。
ThemeData buildThemeData(PiTokens t) {
  final brightness = t.dark ? Brightness.dark : Brightness.light;
  final base = t.dark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);
  final scheme = ColorScheme.fromSeed(
    seedColor: t.style == PiStyle.warm ? const Color(0xFFD97757) : const Color(0xFF10A37F),
    brightness: brightness,
  ).copyWith(
    primary: t.accent,
    onPrimary: _onColor(t.accent),
    primaryContainer: t.accentSoft,
    onPrimaryContainer: t.style == PiStyle.warm ? t.accentStrong : t.text,
    secondary: t.accentStrong,
    onSecondary: _onColor(t.accentStrong),
    surface: t.bg,
    onSurface: t.text,
    surfaceContainerLow: t.bgPanel,
    surfaceContainerHighest: t.bgSoft,
    onSurfaceVariant: t.text2,
    outline: t.border,
    outlineVariant: t.borderStrong,
    error: t.errText,
    onError: _onColor(t.errText),
    errorContainer: t.errBg,
    onErrorContainer: t.errText,
    inverseSurface: t.dark ? t.bgSoft : const Color(0xFF2A2825),
    onInverseSurface: t.dark ? t.text : const Color(0xFFF5F3EE),
  );
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: t.bg,
    canvasColor: t.bg,
    shadowColor: t.dark ? Colors.transparent : Colors.black.withValues(alpha: .12),
    dividerColor: t.border,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: piText(t, size: 15, weight: FontWeight.w600, color: t.text),
      iconTheme: IconThemeData(color: t.text2, size: 20),
    ),
    cardTheme: CardThemeData(
      color: t.bgRaised,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PiTokens.radiusCard),
        side: BorderSide(color: t.border),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: t.bgRaised,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: t.border),
      ),
      titleTextStyle: piText(t, size: 16, weight: FontWeight.w600, color: t.text),
      contentTextStyle: piText(t, size: 13.5, height: 1.6, color: t.text2),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: t.bgRaised,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: t.dark ? t.bgSoft : const Color(0xFF2A2825),
      contentTextStyle: piText(t, size: 13, color: t.dark ? t.text : const Color(0xFFF5F3EE)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PiTokens.radiusBtn)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: t.bgRaised,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PiTokens.radiusCard),
        side: BorderSide(color: t.border),
      ),
      textStyle: piText(t, size: 13, color: t.text),
    ),
    dividerTheme: DividerThemeData(color: t.border, thickness: 1, space: 1),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? t.accent : t.bgSoft,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? t.accent : t.borderStrong,
      ),
      thumbColor: WidgetStatePropertyAll(t.dark ? t.bgRaised : Colors.white),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: t.accent,
      inactiveTrackColor: t.bgSoft,
      thumbColor: t.accent,
      overlayColor: t.accentSoft,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: t.accent,
      linearTrackColor: t.bgSoft,
      linearMinHeight: 4,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: t.accent,
      selectionColor: t.accentSoft,
      selectionHandleColor: t.accent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: t.bgInput,
      hintStyle: piText(t, size: 13.5, color: t.text3),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(PiTokens.radiusBtn),
        borderSide: BorderSide(color: t.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(PiTokens.radiusBtn),
        borderSide: BorderSide(color: t.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(PiTokens.radiusBtn),
        borderSide: BorderSide(color: t.accent, width: 1.5),
      ),
    ),
    iconTheme: IconThemeData(color: t.text2, size: 20),
    listTileTheme: ListTileThemeData(
      titleTextStyle: piText(t, size: 13.5, color: t.text),
      subtitleTextStyle: piText(t, size: 11.5, color: t.text2),
      iconColor: t.text2,
    ),
    textTheme: base.textTheme.apply(
      fontFamily: PiFont.sans,
      fontFamilyFallback: PiFont.sansFallback,
      bodyColor: t.text,
      displayColor: t.text,
    ),
    extensions: [t],
  );
}

Color _onColor(Color c) =>
    (c.computeLuminance() > 0.5) ? const Color(0xFF0D0D0D) : const Color(0xFFFFFFFF);

/// 全局排版助手：所有组件统一走这里，字号/字族/行高集中管理。
TextStyle piText(
  PiTokens t, {
  required double size,
  FontWeight weight = FontWeight.w400,
  Color? color,
  double? height,
  double? letterSpacing,
  bool mono = false,
  bool serif = false,
}) {
  final family = mono ? PiFont.mono : (serif ? PiFont.serif : PiFont.sans);
  final fallback = mono
      ? PiFont.monoFallback
      : (serif ? PiFont.serifFallback : PiFont.sansFallback);
  return TextStyle(
    fontFamily: family,
    fontFamilyFallback: fallback,
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: letterSpacing,
    color: color ?? t.text,
  );
}

// ── 旧页面兼容适配层（迁移完成后删除） ────────────────────────────────

/// 旧 Palette 字段 → PiTokens 映射。
class Palette {
  const Palette(this.t);
  final PiTokens t;
  Color get scaffold => t.bg;
  Color get surface => t.bgRaised;
  Color get surfaceAlt => t.bgSide;
  Color get onSurface => t.text;
  Color get onSurfaceDim => t.text2;
  Color get accent => t.accent;
  Color get accentSoft => t.accentSoft;
  Color get ok => t.ok;
  Color get warn => t.warn;
  Color get danger => t.errText;
  bool get dark => t.dark;
  double get radius => PiTokens.radiusCard;
}

class PaletteScope extends InheritedWidget {
  const PaletteScope({super.key, required this.palette, required super.child});
  final Palette palette;
  static Palette of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<PaletteScope>()!.palette;
  @override
  bool updateShouldNotify(PaletteScope old) => old.palette.t != palette.t;
}
