/// PiPocket 设计 token 体系（UI 重构 v3）：22 套主题，运行时可切换。
///
/// - 主题规格（纯数据）在 [theme_specs.dart]（`UI-Design-Gemini/` 22 篇 + 主索引 + 画廊 CSS）；
/// - [PiTokens] 是规格的 Flutter 投影（ThemeExtension），承载全部语义槽位；
/// - 官方 PiPoC(21) / PiPoG(22) 保留浅/深双变体（`spec.brightnessVariants`），
///   其余 20 套按其设计固有亮度固定（见 `theme_specs.dart` 的取值裁决说明）。
library;

import 'package:flutter/material.dart';

import 'theme_specs.dart';

export '../layout_breakpoints.dart' show PiDensity, resolveDensity;
export 'theme_specs.dart';

/// 字体族常量（三族随 APK 内置，不为 22 套主题额外引入字体资产）。
class PiFont {
  static const sans = 'NotoSansSC';
  static const serif = 'NotoSerifSC';
  static const mono = 'JetBrainsMono';
  static const sansFallback = ['Roboto', 'sans-serif'];
  static const serifFallback = ['serif'];
  static const monoFallback = ['monospace'];

  /// 新增拉丁字体资产（OFL）缺中文字形时的 fallback 链（见 pubspec 字体注册）。
  static const sansFallbackLatin = ['NotoSansSC', 'Roboto', 'sans-serif'];
  static const serifFallbackLatin = ['NotoSerifSC', 'serif'];
  static const monoFallbackLatin = ['JetBrainsMono', 'NotoSansSC', 'monospace'];
}

/// 语法高亮色板（代码块用）。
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

  /// 霓虹暗底（09 OLED / 14 Dense / 17 Vaporwave / 18 Aurora）。
  static const neonDark = PiSyntax(
    keyword: Color(0xFFFF71CE),
    string: Color(0xFF05FFA1),
    fn: Color(0xFF00E5FF),
    cls: Color(0xFFFFD166),
    num: Color(0xFFB967FF),
    prop: Color(0xFF7DD3FC),
    comment: Color(0xFF6E7681),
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

/// 设计 token：一套主题在当前亮度下的完整投影。
@immutable
class PiTokens extends ThemeExtension<PiTokens> {
  const PiTokens({
    required this.spec,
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
    required this.shadowStrong,
    required this.btnShadow,
    required this.inputShadow,
    required this.radiusBubble,
    required this.radiusInput,
  });

  final PiThemeSpec spec;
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
  final List<BoxShadow> shadowStrong;
  final List<BoxShadow> btnShadow;
  final List<BoxShadow> inputShadow;
  final double radiusBubble, radiusInput;

  // ── 主题身份 ─────────────────────────────────────────────────────────
  String get themeId => spec.id;
  int get themeNum => spec.num;
  bool get isOfficial => spec.official;

  /// 兼容旧判断：官方暖白（PiPoC）视为 warm。
  bool get isWarm => spec.id == 'pipoc';
  Color get onAccent => btnText;

  // ── 语义槽位（22 主题下取代 warm/cool 二分） ─────────────────────────
  bool get titleSerif => spec.titleFont == PiFontRole.serif;
  bool get titleMono => spec.titleFont == PiFontRole.mono;
  bool get titleUpper => spec.titleUpper;
  double? get titleLetterSpacing => spec.titleLetterSpacing;
  bool get titleEmboss => spec.titleEmboss;
  double get titleScale => spec.titleScale;
  bool get bodyMono => spec.bodyFont == PiFontRole.mono;

  /// 实底强调块（π logo / 模型键 / 状态徽标「运行中」「执行成功」）：
  /// 官方 PiPoG 为白底黑字，其余按强调色。
  /// 依据（2026-10-10 逐套稿实测）：22 套 `*_tablet_wide_4pane.png` 里这三处都是
  /// **该套 `accent` 实底 + 对比字**（19/22 套命中；04/15 为套内专色、22 = 白底黑字），
  /// 而实现此前分别走 `accent`/`okSoft`（引擎徽标）/`okSoft`（工具卡徽标）⇒ 已统一到本对 getter。
  ///
  /// A20 残留清零 + 2026-10-10 复核更正：**04 与 15 的徽标是套内专色**，此前沿用 `accent` ⇒ 残差 Δ89 / Δ22。
  /// 稿实测（`*_tablet_wide_4pane.png` **直读**众数法，π logo / 模型键两处一致，逐字节）：
  /// **04 neubrutalism = `#FFDE59` 亮黄 + 纯黑字**（= 该套规格「原画明黄」；该套本就是黑描边硬投影风格）、
  /// **15 organic = `#606C38` 鼠尾草绿 + 白字**（= 该套规格「草木鼠尾草绿」；模型键区实测 `#FFFFFF`）。
  /// ⚠️ v1.2.25 曾取 `#FFDC33`/`#5D6C30` —— 那是**把稿也做了 P3→sRGB**（稿本为 sRGB）的误读，本轮已更正（证据 §30）。
  Color get brandBg => switch (spec.id) {
        'pipog' => const Color(0xFFFFFFFF),
        'neubrutalism' => const Color(0xFFFFDE59),
        'organic' => const Color(0xFF606C38),
        _ => accent,
      };
  Color get brandFg => switch (spec.id) {
        'pipog' => const Color(0xFF0D0D0D),
        'neubrutalism' => const Color(0xFF000000),
        'organic' => const Color(0xFFFFFFFF),
        _ => Color(spec.accentContrast),
      };

  /// 次级胶囊（思考档位 / 上下文 / 金额 / 条数）底色。
  /// 其余主题 = 强调色淡底（`accentSoft`，21 稿 `#F6E9E2` 命中）；
  /// **官方 PiPoG 暗变体**的稿是单色设计、胶囊为中性 `#383838`
  /// （`pipog_tablet_wide_4pane.png` 逐点采样；亮变体**无稿** ⇒ 保持原语义不动）。
  Color get chipBg =>
      spec.id == 'pipog' && dark ? const Color(0xFF383838) : accentSoft;

  /// 导航选中态（rail / bottom nav）。
  Color get navSelectedBg => bgSoft;
  Color get navSelectedFg => dark ? text : accentStrong;

  /// 分段控件选中态。
  Color get segSelectedBg => dark ? bgBubble : accentSoft;
  Color get segSelectedFg => dark ? text : accentStrong;

  /// 列表选中项（会话列表）。
  Color get listActiveBg => dark ? bgBubble : bgRaised;
  BoxBorder? get listActiveBorder => dark
      ? null
      : Border(
          left: BorderSide(color: accent, width: 3),
          top: BorderSide(color: border),
          right: BorderSide(color: border),
          bottom: BorderSide(color: border),
        );
  List<BoxShadow> get listActiveShadow => dark ? const <BoxShadow>[] : shadow;

  /// A13 按稿补绘（2026-10-10）：18 极光的「发光」是该套主题的**签名特征**（稿里卡面/主键外都有青晕），
  /// 因此它**在深色下也必须保留阴影**，且**选中卡也要发晕**（稿里带强调条的卡同样有晕）。
  /// 其余 21 套不受影响（本开关只对 aurora 为 true）。
  bool get glowCards => spec.id == 'aurora';

  /// 搜索框等扁平输入容器的底色/阴影。
  /// 稿 10 套审计（`*_tablet_wide_4pane.png` 会话栏搜索框）：**8 套 = `card`（Δ0）**、
  /// 09/18 = `paneAlt`（Δ2/Δ3）——**没有一套是 canvas**；原 `dark ? bg : bgRaised` 让深色主题
  /// 把搜索框画成画布色（09 = 纯黑，框消失）⇒ 统一用 `bgRaised`（F-28）。
  Color get fieldBg => bgRaised;
  List<BoxShadow> get fieldShadow => dark ? const <BoxShadow>[] : shadow;

  /// 悬浮面板（命令补全条等）。
  Color get floatBg => dark ? bgPanel : bgRaised;

  /// 强调文本色（浅色主题用 accentStrong，深色主题用 text）。
  Color get emphasisText => dark ? text : accentStrong;

  /// 用户气泡（官方两套沿用 v2 观感；其余按各自主题规格的例外表）。
  /// 官方两套渲染图实测：PiPoC = 强调色实底 `#D87050` + 白字；PiPoG = 近黑实底 `#202020` + 浅字。
  Color get userBubbleBg => switch (spec.id) {
        'pipoc' => accent,
        'pipog' => const Color(0xFF202020),
        'glass' => const Color(0x2E00F2FE),
        'oled' => Colors.transparent,
        'neubrutalism' => Color(spec.alt1 ?? 0xFFC77DFF),
        'organic' => Color(spec.alt2 ?? 0xFFC86D51),
        'memphis' => Color(spec.alt2 ?? 0xFFFFD166),
        'aurora' => const Color(0x337928CA),
        'brutalism' => accent,
        'skeuomorphic' => bgRaised,
        'dense' => bgPanel,
        _ => accent,
      };

  Color get userBubbleFg => switch (spec.id) {
        'pipoc' => Color(spec.accentContrast),
        'pipog' => const Color(0xFFEDEDED),
        'glass' || 'oled' || 'aurora' => text,
        'neubrutalism' || 'memphis' => const Color(0xFF1A1A1A),
        'organic' => Colors.white,
        'brutalism' => Color(spec.accentContrast),
        'skeuomorphic' => text,
        _ => Color(spec.accentContrast),
      };

  BorderSide? get userBubbleBorder => switch (spec.id) {
        // 官方两套：实底气泡无描边（稿中气泡靠填色区分，不描边）。
        'pipoc' || 'pipog' => null,
        'glass' => BorderSide(color: border, width: 1.5),
        'oled' => const BorderSide(color: Color(0xFF00E5FF)),
        'neubrutalism' => const BorderSide(color: Color(0xFF000000), width: 3),
        'memphis' => const BorderSide(color: Color(0xFF000000), width: 2.5),
        'brutalism' => const BorderSide(color: Color(0xFF000000), width: 2.5),
        'dense' => BorderSide(color: border),
        'story' => BorderSide(color: border),
        'vaporwave' => const BorderSide(color: Color(0xFFFF71CE), width: 2),
        'skeuomorphic' => BorderSide(color: spec.borderStrong > 0 ? borderStrong : border, width: 2),
        _ => null,
      };

  List<BoxShadow> get userBubbleShadow => switch (spec.id) {
        'pipoc' => shadow,
        'neubrutalism' || 'memphis' => [const BoxShadow(color: Color(0xFF000000), offset: Offset(4, 4))],
        'oled' => [BoxShadow(color: const Color(0xFF00FF66).withValues(alpha: .35), blurRadius: 8)],
        'aurora' => [BoxShadow(color: const Color(0xFF7928CA).withValues(alpha: .35), blurRadius: 15)],
        'skeuomorphic' => shadowStrong,
        _ => const <BoxShadow>[],
      };

  /// 助手气泡（统一卡片底 + 可选描边）。
  Color get aiBubbleBg => bgRaised;
  Color get aiBubbleFg => text;
  BorderSide? get aiBubbleBorder =>
      spec.id == 'oled' ? const BorderSide(color: Color(0xFF1A2E26)) : BorderSide(color: border);

  // ── 几何 ─────────────────────────────────────────────────────────────
  double get cardRadius => spec.radiusCard;
  double get btnRadius => spec.radiusBtn;
  double get inputRadius => spec.radiusInput;
  double get chipRadius => spec.radiusChip;
  double get codeRadius => spec.radiusCode;
  double get railRadius => spec.radiusCard * 0.66;
  double get cardBorderWidth => spec.borderWidth;
  double get cardBorderWidthStrong => spec.borderWidthStrong;

  BorderRadius get cardBorderRadius => _radius(spec.radiusCard, spec.cardCorners);
  BorderRadius get btnBorderRadius => _radius(spec.radiusBtn, spec.btnCorners);

  static BorderRadius _radius(double uniform, List<double>? corners) {
    if (corners == null || corners.length != 4) return BorderRadius.circular(uniform);
    return BorderRadius.only(
      topLeft: Radius.circular(corners[0]),
      topRight: Radius.circular(corners[1]),
      bottomRight: Radius.circular(corners[2]),
      bottomLeft: Radius.circular(corners[3]),
    );
  }

  // ── 背景与特效 ───────────────────────────────────────────────────────
  double? get backdropBlur => spec.backdropBlur;
  PiMotif get motif => spec.motif;
  PiMotif? get motif2 => spec.motif2;
  List<Color>? get canvasGradient =>
      spec.bgGradient?.map((int v) => Color(v)).toList(growable: false);
  List<Color>? get heroGradient =>
      spec.heroGradient?.map((int v) => Color(v)).toList(growable: false);
  Color? get glowColor => spec.glowColor == null ? null : Color(spec.glowColor!);

  // ── 按钮 ─────────────────────────────────────────────────────────────
  PiButtonStyle get btnStyle => spec.btnStyle;
  List<Color>? get btnGradient => spec.btnGradient?.map((int v) => Color(v)).toList(growable: false);

  // ── 解析 ─────────────────────────────────────────────────────────────

  /// 默认主题（官方 PiPoC 浅色）。
  static PiTokens get fallback => fromSpec(piThemeSpecById('pipoc')!, false);

  static final Map<String, PiTokens> _cache = <String, PiTokens>{};

  /// 按主题 id + 亮度解析（官方两套有双变体；其余固定亮度）。
  static PiTokens resolve(String themeId, bool dark) {
    final String key = '$themeId/${dark ? 'd' : 'l'}';
    return _cache.putIfAbsent(key, () {
      final PiThemeSpec base = piThemeSpecById(themeId) ?? piThemeSpecById('pipoc')!;
      return fromSpec(base, dark);
    });
  }

  static PiTokens of(BuildContext context) =>
      Theme.of(context).extension<PiTokens>() ?? fallback;

  /// 规格 → tokens。官方双变体走 [_Override] 覆盖（值来自 v2 的 warmDark / coolLight）。
  static PiTokens fromSpec(PiThemeSpec spec, bool dark) {
    final _Override? ov = _variantOverride(spec, dark);
    final bool effectiveDark = dark;
    final Color accent = Color(ov?.accent ?? spec.accent);
    final Color accentStrong = Color(ov?.accentStrong ?? spec.accentStrong);
    final Color accentSoft = Color(ov?.accentSoft ?? spec.accentSoft);
    final Color border = Color(ov?.border ?? spec.border);
    final Color borderStrong = Color(ov?.borderStrong ?? spec.borderStrong);
    final Color ok = Color(ov?.ok ?? spec.ok);
    final Color warn = Color(ov?.warn ?? spec.warn);
    final Color errBg = Color(ov?.errBg ?? spec.errorSoft);
    final int errTextInt = ov?.errText ?? spec.error;
    final Color errText = Color(errTextInt);

    // 官方按钮语义：PiPoC 深赤陶底白字 / PiPoG 白底黑字（规格 §二）。
    final Color btn;
    final Color btnText;
    if (spec.id == 'pipoc') {
      btn = Color(ov?.btn ?? spec.accentStrong);
      btnText = const Color(0xFFFFFFFF);
    } else if (spec.id == 'pipog') {
      btn = const Color(0xFFFFFFFF);
      btnText = const Color(0xFF0D0D0D);
    } else {
      btn = Color(ov?.btn ?? spec.accent);
      btnText = Color(spec.accentContrast);
    }

    final PiSyntax syntax = switch (ov?.syntax ?? spec.syntax) {
      PiSyntaxPreset.vsDark => PiSyntax.vsDark,
      PiSyntaxPreset.warmOnDark => PiSyntax.warmOnDark,
      PiSyntaxPreset.vsLight => PiSyntax.vsLight,
      PiSyntaxPreset.neonDark => PiSyntax.neonDark,
    };

    return PiTokens(
      spec: spec,
      dark: effectiveDark,
      bg: Color(ov?.canvas ?? spec.canvas),
      bgSide: Color(ov?.pane ?? spec.pane),
      bgPanel: Color(ov?.paneAlt ?? spec.paneAlt),
      bgRaised: Color(ov?.card ?? spec.card),
      bgBubble: Color(ov?.cardAlt ?? spec.cardAlt),
      bgInput: Color(ov?.input ?? spec.input),
      bgSoft: Color(ov?.soft ?? spec.soft),
      border: border,
      borderStrong: borderStrong,
      text: Color(ov?.text ?? spec.text),
      text2: Color(ov?.text2 ?? spec.text2),
      text3: Color(ov?.text3 ?? spec.text3),
      accent: accent,
      accentStrong: accentStrong,
      accentSoft: accentSoft,
      ok: ok,
      okSoft: ok.withValues(alpha: effectiveDark ? .22 : .13),
      warn: warn,
      warnSoft: warn.withValues(alpha: effectiveDark ? .22 : .13),
      errBg: errBg,
      errBorder: Color(ov?.errBorder ??
          spec.errorBorder ??
          _blendArgb(errTextInt, ov?.border ?? spec.border, .35)),
      errText: errText,
      errBody: Color(ov?.errBody ?? _blendArgb(errTextInt, ov?.text2 ?? spec.text2, .45)),
      btn: btn,
      btnText: btnText,
      codeBg: Color(ov?.codeBg ??
          spec.codeBg ??
          (effectiveDark ? 0xFF0D0D0D : 0xFF262624)),
      codeHead: Color(ov?.codeHead ??
          spec.codeHead ??
          (effectiveDark ? 0xFF1A1A1A : 0xFF30302C)),
      inlineCodeText: Color(ov?.inlineCode ?? spec.inlineCode ?? (ov?.accentStrong ?? spec.accentStrong)),
      syntax: syntax,
      shadow: _shadows(spec.shadow),
      shadowStrong: spec.shadowStrong.isEmpty ? _shadows(spec.shadow) : _shadows(spec.shadowStrong),
      btnShadow: spec.btnShadow == null ? const <BoxShadow>[] : _shadows(spec.btnShadow!),
      inputShadow: spec.inputShadow == null ? const <BoxShadow>[] : _shadows(spec.inputShadow!),
      radiusBubble: spec.radiusBubble,
      radiusInput: spec.radiusInput,
    );
  }

  static List<BoxShadow> _shadows(List<PiShadowSpec> specs) => specs
      .map((PiShadowSpec s) => BoxShadow(
            color: Color(s.color),
            offset: Offset(s.dx, s.dy),
            blurRadius: s.blur,
            spreadRadius: s.spread,
          ))
      .toList(growable: false);

  /// ARGB 通道线性混合（避免依赖已废弃的 Color.value）。
  static int _blendArgb(int a, int b, double t) {
    int ch(int shift) {
      final double v = ((a >> shift) & 0xFF) * (1 - t) + ((b >> shift) & 0xFF) * t;
      return v.round().clamp(0, 255);
    }

    return 0xFF000000 | (ch(16) << 16) | (ch(8) << 8) | ch(0);
  }

  static _Override? _variantOverride(PiThemeSpec spec, bool dark) {
    if (!spec.brightnessVariants) return null;
    if (spec.id == 'pipoc' && dark) return _pipocDark;
    if (spec.id == 'pipog' && !dark) return _pipogLight;
    return null;
  }

  @override
  PiTokens copyWith({
    PiThemeSpec? spec,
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
    List<BoxShadow>? shadowStrong,
    List<BoxShadow>? btnShadow,
    List<BoxShadow>? inputShadow,
    double? radiusBubble,
    double? radiusInput,
  }) =>
      PiTokens(
        spec: spec ?? this.spec,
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
        shadowStrong: shadowStrong ?? this.shadowStrong,
        btnShadow: btnShadow ?? this.btnShadow,
        inputShadow: inputShadow ?? this.inputShadow,
        radiusBubble: radiusBubble ?? this.radiusBubble,
        radiusInput: radiusInput ?? this.radiusInput,
      );

  @override
  PiTokens lerp(covariant PiTokens? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    // 不同主题之间直接切换（不做插值），同一主题双变体才插值。
    final bool sameTheme = spec.id == other.spec.id;
    final PiThemeSpec targetSpec = t < 0.5 ? spec : other.spec;
    return PiTokens(
      spec: targetSpec,
      dark: t < 0.5 ? dark : other.dark,
      bg: sameTheme ? c(bg, other.bg) : (t < 0.5 ? bg : other.bg),
      bgSide: sameTheme ? c(bgSide, other.bgSide) : (t < 0.5 ? bgSide : other.bgSide),
      bgPanel: sameTheme ? c(bgPanel, other.bgPanel) : (t < 0.5 ? bgPanel : other.bgPanel),
      bgRaised: sameTheme ? c(bgRaised, other.bgRaised) : (t < 0.5 ? bgRaised : other.bgRaised),
      bgBubble: sameTheme ? c(bgBubble, other.bgBubble) : (t < 0.5 ? bgBubble : other.bgBubble),
      bgInput: sameTheme ? c(bgInput, other.bgInput) : (t < 0.5 ? bgInput : other.bgInput),
      bgSoft: sameTheme ? c(bgSoft, other.bgSoft) : (t < 0.5 ? bgSoft : other.bgSoft),
      border: sameTheme ? c(border, other.border) : (t < 0.5 ? border : other.border),
      borderStrong: sameTheme ? c(borderStrong, other.borderStrong) : (t < 0.5 ? borderStrong : other.borderStrong),
      text: sameTheme ? c(text, other.text) : (t < 0.5 ? text : other.text),
      text2: sameTheme ? c(text2, other.text2) : (t < 0.5 ? text2 : other.text2),
      text3: sameTheme ? c(text3, other.text3) : (t < 0.5 ? text3 : other.text3),
      accent: sameTheme ? c(accent, other.accent) : (t < 0.5 ? accent : other.accent),
      accentStrong: sameTheme ? c(accentStrong, other.accentStrong) : (t < 0.5 ? accentStrong : other.accentStrong),
      accentSoft: sameTheme ? c(accentSoft, other.accentSoft) : (t < 0.5 ? accentSoft : other.accentSoft),
      ok: sameTheme ? c(ok, other.ok) : (t < 0.5 ? ok : other.ok),
      okSoft: sameTheme ? c(okSoft, other.okSoft) : (t < 0.5 ? okSoft : other.okSoft),
      warn: sameTheme ? c(warn, other.warn) : (t < 0.5 ? warn : other.warn),
      warnSoft: sameTheme ? c(warnSoft, other.warnSoft) : (t < 0.5 ? warnSoft : other.warnSoft),
      errBg: sameTheme ? c(errBg, other.errBg) : (t < 0.5 ? errBg : other.errBg),
      errBorder: sameTheme ? c(errBorder, other.errBorder) : (t < 0.5 ? errBorder : other.errBorder),
      errText: sameTheme ? c(errText, other.errText) : (t < 0.5 ? errText : other.errText),
      errBody: sameTheme ? c(errBody, other.errBody) : (t < 0.5 ? errBody : other.errBody),
      btn: sameTheme ? c(btn, other.btn) : (t < 0.5 ? btn : other.btn),
      btnText: sameTheme ? c(btnText, other.btnText) : (t < 0.5 ? btnText : other.btnText),
      codeBg: sameTheme ? c(codeBg, other.codeBg) : (t < 0.5 ? codeBg : other.codeBg),
      codeHead: sameTheme ? c(codeHead, other.codeHead) : (t < 0.5 ? codeHead : other.codeHead),
      inlineCodeText:
          sameTheme ? c(inlineCodeText, other.inlineCodeText) : (t < 0.5 ? inlineCodeText : other.inlineCodeText),
      syntax: sameTheme ? syntax.lerp(other.syntax, t) : (t < 0.5 ? syntax : other.syntax),
      shadow: sameTheme ? (t < 0.5 ? shadow : other.shadow) : (t < 0.5 ? shadow : other.shadow),
      shadowStrong: t < 0.5 ? shadowStrong : other.shadowStrong,
      btnShadow: t < 0.5 ? btnShadow : other.btnShadow,
      inputShadow: t < 0.5 ? inputShadow : other.inputShadow,
      radiusBubble: sameTheme
          ? radiusBubble + (other.radiusBubble - radiusBubble) * t
          : (t < 0.5 ? radiusBubble : other.radiusBubble),
      radiusInput: sameTheme
          ? radiusInput + (other.radiusInput - radiusInput) * t
          : (t < 0.5 ? radiusInput : other.radiusInput),
    );
  }
}

/// 官方双变体覆盖（v2 的 warmDark / coolLight 值，仅官方两套使用）。
class _Override {
  const _Override({
    this.canvas,
    this.pane,
    this.paneAlt,
    this.card,
    this.cardAlt,
    this.input,
    this.soft,
    this.text,
    this.text2,
    this.text3,
    this.accent,
    this.accentStrong,
    this.accentSoft,
    this.border,
    this.borderStrong,
    this.ok,
    this.warn,
    this.errBg,
    this.errBorder,
    this.errText,
    this.errBody,
    this.btn,
    this.codeBg,
    this.codeHead,
    this.inlineCode,
    this.syntax,
  });
  final int? canvas, pane, paneAlt, card, cardAlt, input, soft;
  final int? text, text2, text3;
  final int? accent, accentStrong, accentSoft, border, borderStrong;
  final int? ok, warn, errBg, errBorder, errText, errBody, btn;
  final int? codeBg, codeHead, inlineCode;
  final PiSyntaxPreset? syntax;
}

/// 21 PiPoC 深色变体（派生，v2 warmDark）。
const _Override _pipocDark = _Override(
  canvas: 0xFF211F1C,
  pane: 0xFF1A1917,
  paneAlt: 0xFF24221F,
  card: 0xFF2A2825,
  cardAlt: 0xFF2A2825,
  input: 0xFF2A2825,
  soft: 0xFF33302B,
  text: 0xFFECEAE4,
  text2: 0xFFA8A49B,
  text3: 0xFF7A766D,
  accent: 0xFFD97757,
  accentStrong: 0xFFE08A6D,
  accentSoft: 0x2ED97757,
  border: 0xFF3A3733,
  borderStrong: 0xFF4A4640,
  ok: 0xFF7FB98A,
  warn: 0xFFD9A45B,
  errBg: 0xFF2E1F1A,
  errBorder: 0xFF5A3A2E,
  errText: 0xFFEDA48A,
  errBody: 0xFFC98B84,
  btn: 0xFFD97757,
  codeBg: 0xFF1A1917,
  codeHead: 0xFF242220,
  inlineCode: 0xFFE8A87C,
);

/// 22 PiPoG 浅色变体（派生，v2 coolLight）。
const _Override _pipogLight = _Override(
  canvas: 0xFFFAFAFA,
  pane: 0xFFF0F0F0,
  paneAlt: 0xFFF4F4F4,
  card: 0xFFFFFFFF,
  cardAlt: 0xFFECECEC,
  input: 0xFFFFFFFF,
  soft: 0xFFE8E8E8,
  text: 0xFF1A1A1A,
  text2: 0xFF6B6B6B,
  text3: 0xFF9A9A9A,
  accent: 0xFF10A37F,
  accentStrong: 0xFF0E7A5F,
  accentSoft: 0xFFE3F2ED,
  border: 0xFFE3E3E3,
  borderStrong: 0xFFD0D0D0,
  ok: 0xFF1F8A5F,
  warn: 0xFFB07D18,
  errBg: 0xFFFBEDEB,
  errBorder: 0xFFE7C4BE,
  errText: 0xFFA33B2E,
  errBody: 0xFF8A554D,
  btn: 0xFF1A1A1A,
  codeBg: 0xFFF6F6F6,
  codeHead: 0xFFEEEEEE,
  inlineCode: 0xFF1A1A1A,
  syntax: PiSyntaxPreset.vsLight,
);
