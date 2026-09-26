/// PiPocket 设计 token 体系（UI 重构 v2）。
///
/// 两套风格 × 两档亮度，共 4 个 token 实例：
/// - [PiTokens.warmLight] / [PiTokens.warmDark]：方案 B（Claude Code 暖色），PiPoC 默认
/// - [PiTokens.coolDark] / [PiTokens.coolLight]：方案 A（ChatGPT/Codex 深色），PiPoG 默认
///
/// 数值来源：pipocket-ui-redesign《双风格规格书》§3.1/§4.1 与 HTML 原型；
/// B 深色与 A 浅色为派生变体（设计稿未提供，按同一 token 结构补齐）。
library;

import 'package:flutter/material.dart';

export '../layout_breakpoints.dart' show PiDensity, resolveDensity;

/// 应用风格（由构建 flavor 决定默认值，可在设置里切换）。
enum PiStyle { warm, cool }

/// 字体族常量。
class PiFont {
  static const sans = 'NotoSansSC';
  static const serif = 'NotoSerifSC';
  static const mono = 'JetBrainsMono';
  static const sansFallback = ['Roboto', 'sans-serif'];
  static const serifFallback = ['serif'];
  static const monoFallback = ['monospace'];
}

/// 语法高亮色板（代码块用，亮色主题内嵌深色 / 深色主题内嵌更深）。
class PiSyntax {
  const PiSyntax({
    required this.keyword,
    required this.string,
    required this.fn,
    required this.cls,
    required this.num,
    required this.prop,
    required this.comment,
  });
  final Color keyword, string, fn, cls, num, prop, comment;

  static const vsDark = PiSyntax(
    keyword: Color(0xFF569CD6),
    string: Color(0xFFCE9178),
    fn: Color(0xFFDCDCAA),
    cls: Color(0xFF4EC9B0),
    num: Color(0xFFB5CEA8),
    prop: Color(0xFF9CDCFE),
    comment: Color(0xFF6A9955),
  );
  static const warmOnDark = PiSyntax(
    keyword: Color(0xFFE8A87C),
    string: Color(0xFFB5C98E),
    fn: Color(0xFFEFD9A7),
    cls: Color(0xFF9FD0BE),
    num: Color(0xFFE3C082),
    prop: Color(0xFFC6CDE4),
    comment: Color(0xFF8A8578),
  );
  static const vsLight = PiSyntax(
    keyword: Color(0xFF0000FF),
    string: Color(0xFFA31515),
    fn: Color(0xFF795E26),
    cls: Color(0xFF267F99),
    num: Color(0xFF098658),
    prop: Color(0xFF001080),
    comment: Color(0xFF008000),
  );

  PiSyntax lerp(PiSyntax other, double t) => PiSyntax(
        keyword: Color.lerp(keyword, other.keyword, t)!,
        string: Color.lerp(string, other.string, t)!,
        fn: Color.lerp(fn, other.fn, t)!,
        cls: Color.lerp(cls, other.cls, t)!,
        num: Color.lerp(num, other.num, t)!,
        prop: Color.lerp(prop, other.prop, t)!,
        comment: Color.lerp(comment, other.comment, t)!,
      );
}

/// 设计 token。字段语义见规格书 §3.1 / §4.1。
@immutable
class PiTokens extends ThemeExtension<PiTokens> {
  const PiTokens({
    required this.style,
    required this.dark,
    required this.bg,
    required this.bgSide,
    required this.bgPanel,
    required this.bgRaised,
    required this.bgBubble,
    required this.bgInput,
    required this.bgSoft,
    required this.border,
    required this.borderStrong,
    required this.text,
    required this.text2,
    required this.text3,
    required this.accent,
    required this.accentStrong,
    required this.accentSoft,
    required this.ok,
    required this.okSoft,
    required this.warn,
    required this.warnSoft,
    required this.errBg,
    required this.errBorder,
    required this.errText,
    required this.errBody,
    required this.btn,
    required this.btnText,
    required this.codeBg,
    required this.codeHead,
    required this.inlineCodeText,
    required this.syntax,
    required this.shadow,
    required this.radiusBubble,
    required this.radiusInput,
  });

  final PiStyle style;
  final bool dark;

  final Color bg, bgSide, bgPanel, bgRaised, bgBubble, bgInput, bgSoft;
  final Color border, borderStrong;
  final Color text, text2, text3;
  final Color accent, accentStrong, accentSoft;
  final Color ok, okSoft, warn, warnSoft;
  final Color errBg, errBorder, errText, errBody;
  final Color btn, btnText;
  final Color codeBg, codeHead;
  final Color inlineCodeText;
  final PiSyntax syntax;
  final List<BoxShadow> shadow;
  final double radiusBubble, radiusInput;

  // 固定几何（两风格共用）。
  static const radiusCard = 12.0;
  static const radiusCode = 10.0;
  static const radiusBtn = 10.0;
  static const radiusRail = 12.0;
  static const radiusChip = 999.0;

  bool get isWarm => style == PiStyle.warm;
  Color get onAccent => btnText;

  // ── 方案 B · 暖色亮 ─────────────────────────────────────────────────
  static const warmLight = PiTokens(
    style: PiStyle.warm,
    dark: false,
    bg: Color(0xFFFAF9F5),
    bgSide: Color(0xFFF0EEE6),
    bgPanel: Color(0xFFF3F1E9),
    bgRaised: Color(0xFFFFFFFF),
    bgBubble: Color(0xFFFFFFFF),
    bgInput: Color(0xFFFFFFFF),
    bgSoft: Color(0xFFEAE5D8),
    border: Color(0xFFE5E1D6),
    borderStrong: Color(0xFFD6D1C2),
    text: Color(0xFF1F1E1D),
    text2: Color(0xFF6B6862),
    text3: Color(0xFF98948B),
    accent: Color(0xFFD97757),
    accentStrong: Color(0xFFBC5639),
    accentSoft: Color(0xFFF6E9E2),
    ok: Color(0xFF4E7A54),
    okSoft: Color(0xFFE9EFE4),
    warn: Color(0xFFA9742F),
    warnSoft: Color(0xFFF5EDDD),
    errBg: Color(0xFFFAEDE7),
    errBorder: Color(0xFFEAC9BB),
    errText: Color(0xFFA64B32),
    errBody: Color(0xFFBC7A62),
    btn: Color(0xFFBC5639),
    btnText: Color(0xFFFFFFFF),
    codeBg: Color(0xFF262624),
    codeHead: Color(0xFF30302C),
    inlineCodeText: Color(0xFF8A4A2E),
    syntax: PiSyntax.warmOnDark,
    shadow: [
      BoxShadow(color: Color(0x0D1F1E1D), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(color: Color(0x0F1F1E1D), blurRadius: 10, offset: Offset(0, 2)),
    ],
    radiusBubble: 16,
    radiusInput: 24,
  );

  // ── 方案 B · 暖色深（派生） ─────────────────────────────────────────
  static const warmDark = PiTokens(
    style: PiStyle.warm,
    dark: true,
    bg: Color(0xFF211F1C),
    bgSide: Color(0xFF1A1917),
    bgPanel: Color(0xFF24221F),
    bgRaised: Color(0xFF2A2825),
    bgBubble: Color(0xFF2A2825),
    bgInput: Color(0xFF2A2825),
    bgSoft: Color(0xFF33302B),
    border: Color(0xFF3A3733),
    borderStrong: Color(0xFF4A4640),
    text: Color(0xFFECEAE4),
    text2: Color(0xFFA8A49B),
    text3: Color(0xFF7A766D),
    accent: Color(0xFFD97757),
    accentStrong: Color(0xFFE08A6D),
    accentSoft: Color(0x2ED97757),
    ok: Color(0xFF7FB98A),
    okSoft: Color(0x404E7A54),
    warn: Color(0xFFD9A45B),
    warnSoft: Color(0x40A9742F),
    errBg: Color(0xFF2E1F1A),
    errBorder: Color(0xFF5A3A2E),
    errText: Color(0xFFEDA48A),
    errBody: Color(0xFFC98B84),
    btn: Color(0xFFD97757),
    btnText: Color(0xFFFFFFFF),
    codeBg: Color(0xFF1A1917),
    codeHead: Color(0xFF242220),
    inlineCodeText: Color(0xFFE8A87C),
    syntax: PiSyntax.warmOnDark,
    shadow: [],
    radiusBubble: 16,
    radiusInput: 24,
  );

  // ── 方案 A · 冷灰深 ─────────────────────────────────────────────────
  static const coolDark = PiTokens(
    style: PiStyle.cool,
    dark: true,
    bg: Color(0xFF212121),
    bgSide: Color(0xFF171717),
    bgPanel: Color(0xFF1B1B1B),
    bgRaised: Color(0xFF1E1E1E),
    bgBubble: Color(0xFF2F2F2F),
    bgInput: Color(0xFF303030),
    bgSoft: Color(0xFF2A2A2A),
    border: Color(0xFF2E2E2E),
    borderStrong: Color(0xFF3A3A3A),
    text: Color(0xFFECECEC),
    text2: Color(0xFF9B9B9B),
    text3: Color(0xFF6E6E6E),
    accent: Color(0xFF2FB684),
    accentStrong: Color(0xFF2FB684),
    accentSoft: Color(0x1F10A37F),
    ok: Color(0xFF2FB684),
    okSoft: Color(0x1F10A37F),
    warn: Color(0xFFE8B34B),
    warnSoft: Color(0x24E8B34B),
    errBg: Color(0xFF241717),
    errBorder: Color(0xFF52302E),
    errText: Color(0xFFF0A9A0),
    errBody: Color(0xFFC98B84),
    btn: Color(0xFFFFFFFF),
    btnText: Color(0xFF0D0D0D),
    codeBg: Color(0xFF0D0D0D),
    codeHead: Color(0xFF1A1A1A),
    inlineCodeText: Color(0xFFECECEC),
    syntax: PiSyntax.vsDark,
    shadow: [],
    radiusBubble: 18,
    radiusInput: 26,
  );

  // ── 方案 A · 冷灰浅（派生） ─────────────────────────────────────────
  static const coolLight = PiTokens(
    style: PiStyle.cool,
    dark: false,
    bg: Color(0xFFFAFAFA),
    bgSide: Color(0xFFF0F0F0),
    bgPanel: Color(0xFFF4F4F4),
    bgRaised: Color(0xFFFFFFFF),
    bgBubble: Color(0xFFECECEC),
    bgInput: Color(0xFFFFFFFF),
    bgSoft: Color(0xFFE8E8E8),
    border: Color(0xFFE3E3E3),
    borderStrong: Color(0xFFD0D0D0),
    text: Color(0xFF1A1A1A),
    text2: Color(0xFF6B6B6B),
    text3: Color(0xFF9A9A9A),
    accent: Color(0xFF10A37F),
    accentStrong: Color(0xFF0E7A5F),
    accentSoft: Color(0xFFE3F2ED),
    ok: Color(0xFF1F8A5F),
    okSoft: Color(0xFFE4F0EA),
    warn: Color(0xFFB07D18),
    warnSoft: Color(0xFFF7EFDC),
    errBg: Color(0xFFFBEDEB),
    errBorder: Color(0xFFE7C4BE),
    errText: Color(0xFFA33B2E),
    errBody: Color(0xFF8A554D),
    btn: Color(0xFF1A1A1A),
    btnText: Color(0xFFFFFFFF),
    codeBg: Color(0xFFF6F6F6),
    codeHead: Color(0xFFEEEEEE),
    inlineCodeText: Color(0xFF1A1A1A),
    syntax: PiSyntax.vsLight,
    shadow: [
      BoxShadow(color: Color(0x0F000000), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(color: Color(0x0A000000), blurRadius: 10, offset: Offset(0, 2)),
    ],
    radiusBubble: 18,
    radiusInput: 26,
  );

  /// 按风格 + 亮度取 token。
  static PiTokens resolve(PiStyle style, bool dark) {
    if (style == PiStyle.warm) return dark ? warmDark : warmLight;
    return dark ? coolDark : coolLight;
  }

  static PiTokens of(BuildContext context) =>
      Theme.of(context).extension<PiTokens>() ?? warmLight;

  @override
  PiTokens copyWith({
    PiStyle? style,
    bool? dark,
    Color? bg,
    Color? bgSide,
    Color? bgPanel,
    Color? bgRaised,
    Color? bgBubble,
    Color? bgInput,
    Color? bgSoft,
    Color? border,
    Color? borderStrong,
    Color? text,
    Color? text2,
    Color? text3,
    Color? accent,
    Color? accentStrong,
    Color? accentSoft,
    Color? ok,
    Color? okSoft,
    Color? warn,
    Color? warnSoft,
    Color? errBg,
    Color? errBorder,
    Color? errText,
    Color? errBody,
    Color? btn,
    Color? btnText,
    Color? codeBg,
    Color? codeHead,
    Color? inlineCodeText,
    PiSyntax? syntax,
    List<BoxShadow>? shadow,
    double? radiusBubble,
    double? radiusInput,
  }) =>
      PiTokens(
        style: style ?? this.style,
        dark: dark ?? this.dark,
        bg: bg ?? this.bg,
        bgSide: bgSide ?? this.bgSide,
        bgPanel: bgPanel ?? this.bgPanel,
        bgRaised: bgRaised ?? this.bgRaised,
        bgBubble: bgBubble ?? this.bgBubble,
        bgInput: bgInput ?? this.bgInput,
        bgSoft: bgSoft ?? this.bgSoft,
        border: border ?? this.border,
        borderStrong: borderStrong ?? this.borderStrong,
        text: text ?? this.text,
        text2: text2 ?? this.text2,
        text3: text3 ?? this.text3,
        accent: accent ?? this.accent,
        accentStrong: accentStrong ?? this.accentStrong,
        accentSoft: accentSoft ?? this.accentSoft,
        ok: ok ?? this.ok,
        okSoft: okSoft ?? this.okSoft,
        warn: warn ?? this.warn,
        warnSoft: warnSoft ?? this.warnSoft,
        errBg: errBg ?? this.errBg,
        errBorder: errBorder ?? this.errBorder,
        errText: errText ?? this.errText,
        errBody: errBody ?? this.errBody,
        btn: btn ?? this.btn,
        btnText: btnText ?? this.btnText,
        codeBg: codeBg ?? this.codeBg,
        codeHead: codeHead ?? this.codeHead,
        inlineCodeText: inlineCodeText ?? this.inlineCodeText,
        syntax: syntax ?? this.syntax,
        shadow: shadow ?? this.shadow,
        radiusBubble: radiusBubble ?? this.radiusBubble,
        radiusInput: radiusInput ?? this.radiusInput,
      );

  @override
  PiTokens lerp(covariant PiTokens? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return PiTokens(
      style: t < 0.5 ? style : other.style,
      dark: t < 0.5 ? dark : other.dark,
      bg: c(bg, other.bg),
      bgSide: c(bgSide, other.bgSide),
      bgPanel: c(bgPanel, other.bgPanel),
      bgRaised: c(bgRaised, other.bgRaised),
      bgBubble: c(bgBubble, other.bgBubble),
      bgInput: c(bgInput, other.bgInput),
      bgSoft: c(bgSoft, other.bgSoft),
      border: c(border, other.border),
      borderStrong: c(borderStrong, other.borderStrong),
      text: c(text, other.text),
      text2: c(text2, other.text2),
      text3: c(text3, other.text3),
      accent: c(accent, other.accent),
      accentStrong: c(accentStrong, other.accentStrong),
      accentSoft: c(accentSoft, other.accentSoft),
      ok: c(ok, other.ok),
      okSoft: c(okSoft, other.okSoft),
      warn: c(warn, other.warn),
      warnSoft: c(warnSoft, other.warnSoft),
      errBg: c(errBg, other.errBg),
      errBorder: c(errBorder, other.errBorder),
      errText: c(errText, other.errText),
      errBody: c(errBody, other.errBody),
      btn: c(btn, other.btn),
      btnText: c(btnText, other.btnText),
      codeBg: c(codeBg, other.codeBg),
      codeHead: c(codeHead, other.codeHead),
      inlineCodeText: c(inlineCodeText, other.inlineCodeText),
      syntax: syntax.lerp(other.syntax, t),
      shadow: t < 0.5 ? shadow : other.shadow,
      radiusBubble: radiusBubble + (other.radiusBubble - radiusBubble) * t,
      radiusInput: radiusInput + (other.radiusInput - radiusInput) * t,
    );
  }
}


