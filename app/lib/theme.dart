/// 主题层 v3（UI 重构）：22 套主题，运行时可切换。
///
/// - [ThemeConfig]：亮度三档 + 主题 id（`theme.id`），SharedPreferences 持久化；
///   兼容旧键 `theme.style`（warm/cool）一次性迁移到 21 PiPoC / 22 PiPoG。
/// - 官方 PiPoC/PiPoG 保留浅/深双变体；其余 20 套按设计固有亮度固定。
/// - [Palette] / [PaletteScope]：旧页面兼容适配层（映射到 PiTokens）。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:shared_preferences/shared_preferences.dart';

import 'ui/tokens.dart';

export 'ui/tokens.dart' show PiTokens, PiSyntax, PiDensity, resolveDensity, PiFont;
export 'ui/theme_specs.dart'
    show PiThemeSpec, piThemeSpecs, piThemeSpecById, piThemeFonts, PiFontRole, PiMotif;

/// 亮度模式：浅色/深色/跟随系统（仅对官方双变体主题生效）。
enum BrightnessMode { light, dark, system }

/// flavor → 默认主题 id（PiPoC = 21，PiPoG = 22）。
String defaultThemeId() => piDefaultThemeIdForFlavor(appFlavor);

/// 全局主题状态：亮度 + 主题 id。
class ThemeConfig {
  const ThemeConfig(this.mode, this.themeId);
  final BrightnessMode mode;
  final String themeId;

  static ThemeConfig get def => ThemeConfig(BrightnessMode.system, defaultThemeId());

  PiThemeSpec get spec => piThemeSpecById(themeId) ?? piThemeSpecById(defaultThemeId())!;

  static Future<ThemeConfig> load() async {
    final sp = await SharedPreferences.getInstance();
    final mode = BrightnessMode.values[sp.getInt('theme.mode') ?? 2];
    final rawId = sp.getString('theme.id');
    final migrated = piThemeIdFromLegacyStyle(sp.getString('theme.style'));
    final id = rawId ?? migrated ?? defaultThemeId();
    return ThemeConfig(mode, piThemeSpecById(id) == null ? defaultThemeId() : id);
  }

  Future<void> save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setInt('theme.mode', mode.index);
    await sp.setString('theme.id', themeId);
  }

  bool isDark(Brightness system) {
    final s = spec;
    if (!s.brightnessVariants) return s.dark;
    return mode == BrightnessMode.dark ||
        (mode == BrightnessMode.system && system == Brightness.dark);
  }

  PiTokens tokens(Brightness system) => PiTokens.resolve(themeId, isDark(system));
}

/// 唯一主题状态源（main/pages 共用，避免循环 import）。
final themeNotifier = ValueNotifier<ThemeConfig>(ThemeConfig.def);

/// 字体角色 → 内置字体族。
String piFontFamily(PiFontRole role) => switch (role) {
      PiFontRole.sans => PiFont.sans,
      PiFontRole.serif => PiFont.serif,
      PiFontRole.mono => PiFont.mono,
    };

List<String> piFontFallback(PiFontRole role) => switch (role) {
      PiFontRole.sans => PiFont.sansFallback,
      PiFontRole.serif => PiFont.serifFallback,
      PiFontRole.mono => PiFont.monoFallback,
    };

/// 主题级字体解析：`piThemeFonts` 覆盖优先，未覆盖回退到规格角色默认族。
String piTitleFamilyOf(PiTokens t) {
  final o = piThemeFonts[t.themeId]?.title;
  return o ?? piFontFamily(t.spec.titleFont);
}

String piBodyFamilyOf(PiTokens t) {
  final o = piThemeFonts[t.themeId]?.body;
  return o ?? piFontFamily(t.spec.bodyFont);
}

String piMonoFamilyOf(PiTokens t) => piThemeFonts[t.themeId]?.mono ?? PiFont.mono;

/// 字体 fallback 链：新增拉丁字体缺中文字形时落 Noto / 系统。
List<String> piFallbackOf(String family) {
  if (family == PiFont.serif || family == 'Newsreader' || family == 'Cinzel') {
    return PiFont.serifFallbackLatin;
  }
  if (family == PiFont.mono ||
      family == 'JetBrainsMono' ||
      family == 'IBMPlexMono' ||
      family == 'VT323') {
    return PiFont.monoFallbackLatin;
  }
  return PiFont.sansFallbackLatin;
}

/// 由 token 生成 ThemeData（Material 组件跟随 token，而非 fromSeed）。
ThemeData buildThemeData(PiTokens t) {
  final brightness = t.dark ? Brightness.dark : Brightness.light;
  final base = t.dark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);
  final scheme = ColorScheme.fromSeed(
    seedColor: t.accent,
    brightness: brightness,
  ).copyWith(
    primary: t.accent,
    onPrimary: _onColor(t.accent),
    primaryContainer: t.accentSoft,
    onPrimaryContainer: t.dark ? t.text : t.accentStrong,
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
  final String bodyFamily = piBodyFamilyOf(t);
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
      titleTextStyle: piTitle(t, size: 15, weight: FontWeight.w600, color: t.text),
      iconTheme: IconThemeData(color: t.text2, size: 20),
    ),
    cardTheme: CardThemeData(
      color: t.bgRaised,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: t.cardBorderRadius,
        side: BorderSide(color: t.border, width: t.cardBorderWidth),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: t.bgRaised,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(t.cardRadius + 4),
        side: BorderSide(color: t.border, width: t.cardBorderWidth),
      ),
      titleTextStyle: piTitle(t, size: 16, weight: FontWeight.w600, color: t.text),
      contentTextStyle: piText(t, size: 13.5, height: 1.6, color: t.text2),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: t.bgRaised,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(t.cardRadius + 4)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: t.dark ? t.bgSoft : const Color(0xFF2A2825),
      contentTextStyle: piText(t, size: 13, color: t.dark ? t.text : const Color(0xFFF5F3EE)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.btnRadius)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: t.bgRaised,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: t.cardBorderRadius,
        side: BorderSide(color: t.border, width: t.cardBorderWidth),
      ),
      textStyle: piText(t, size: 13, color: t.text),
    ),
    dividerTheme: DividerThemeData(color: t.border, thickness: t.cardBorderWidth, space: 1),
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
        borderRadius: BorderRadius.circular(t.inputRadius),
        borderSide: BorderSide(color: t.border, width: t.cardBorderWidth),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(t.inputRadius),
        borderSide: BorderSide(color: t.border, width: t.cardBorderWidth),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(t.inputRadius),
        borderSide: BorderSide(color: t.accent, width: t.cardBorderWidth + 0.5),
      ),
    ),
    iconTheme: IconThemeData(color: t.text2, size: 20),
    listTileTheme: ListTileThemeData(
      titleTextStyle: piText(t, size: 13.5, color: t.text),
      subtitleTextStyle: piText(t, size: 11.5, color: t.text2),
      iconColor: t.text2,
    ),
    textTheme: base.textTheme.apply(
      fontFamily: bodyFamily,
      fontFamilyFallback: piFallbackOf(bodyFamily),
      bodyColor: t.text,
      displayColor: t.text,
    ),
    extensions: [t],
  );
}

Color _onColor(Color c) =>
    (c.computeLuminance() > 0.5) ? const Color(0xFF0D0D0D) : const Color(0xFFFFFFFF);

/// 全局排版助手：正文默认走主题 bodyFont；`serif` 为旧参数（显式衬线）。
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
  final String family = mono
      ? piMonoFamilyOf(t)
      : (serif ? PiFont.serif : piBodyFamilyOf(t));
  return TextStyle(
    fontFamily: family,
    fontFamilyFallback: piFallbackOf(family),
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: letterSpacing,
    color: color ?? t.text,
  );
}

/// 标题助手：走主题 titleFont（含大写/字距/浮雕/巨幅缩放）。
TextStyle piTitle(
  PiTokens t, {
  required double size,
  FontWeight weight = FontWeight.w700,
  Color? color,
  double? height,
  bool applyScale = true,
}) {
  final spec = t.spec;
  final String family = piTitleFamilyOf(t);
  return TextStyle(
    fontFamily: family,
    fontFamilyFallback: piFallbackOf(family),
    fontSize: applyScale ? size * spec.titleScale : size,
    fontWeight: weight,
    height: height,
    letterSpacing: spec.titleLetterSpacing,
    color: color ?? t.text,
    shadows: spec.titleEmboss
        ? [Shadow(color: Colors.white.withValues(alpha: .8), offset: const Offset(0, 1))]
        : null,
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
  double get radius => t.cardRadius;
}

class PaletteScope extends InheritedWidget {
  const PaletteScope({super.key, required this.palette, required super.child});
  final Palette palette;
  static Palette of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<PaletteScope>()!.palette;
  @override
  bool updateShouldNotify(PaletteScope old) => old.palette.t != palette.t;
}
