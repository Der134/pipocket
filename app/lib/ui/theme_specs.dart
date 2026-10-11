/// 22 套主题规格（纯 Dart，可被 test/logic 直接断言；不引入 Flutter 依赖）。
///
/// 数据来源：`UI-Design-Gemini/` 的 22 篇主题规格（以 §二 详细设计参数为主）+
/// `00-MASTER-INDEX-DESIGN-SYSTEM.md`（核心基底与色彩规范）+
/// `interactive-gallery.html` 的 `.theme-*` CSS（文档未给的结构值：圆角/阴影/模糊）。
///
/// 取值裁决（冲突时高优先级胜出）：
///   1. 主题文档 §二（详细设计参数）；
///   2. 主题文档 §一（视觉哲学/关键句里给出的具体值）；
///   3. 00 主索引映射表；
///   4. 画廊 CSS。
/// 有实质冲突的条目在 [PiThemeSpec.sourceNote] 标注。
///
/// 颜色一律用 ARGB int（0xAARRGGBB）表示——这是本文件保持纯 Dart 的关键。
library;

enum PiFontRole { sans, serif, mono }

/// 背景类型：纯色 / 线性渐变（bgGradient）/ 网格渐变（mesh）。
enum PiBgKind { solid, gradient, mesh }

enum PiButtonStyle { solid, glossy, outline, bevel, extruded }

/// 背景与卡片上的签名纹理（由 UI 层的 painter 实现）。
enum PiMotif {
  none,
  hairlineGrid,
  grid,
  scanlines,
  dots,
  stripes,
  confetti,
  hazard,
  leather,
  gauge,
  aurora,
  perspectiveGrid,
  // ── 2026-10-12 用户需求：除 21/22（官方双变体）外，每套主题都要有「与主题对应的装饰图案」──
  bentoGrid, // 01 便当盒网格：不规则分块
  softBlobs, // 03 毛玻璃拟态：大圆角光斑
  hardDiag, // 04 新野兽派：粗硬斜块
  flatShapes, // 06 现代纯平：几何色块
  layeredBands, // 07 多维分层：斜向层带
  softWaves, // 08 新拟态进化：柔和波纹
  heroRays, // 10 主角中心：一角发散射线
  storyArcs, // 12 叙事驱动：大弧线
  leaves, // 15 有机亲自然：叶脉曲线
}

enum PiSyntaxPreset { vsDark, warmOnDark, vsLight, neonDark }

/// 阴影（纯数据；inset=true 表示内阴影）。
class PiShadowSpec {
  const PiShadowSpec({
    required this.dx,
    required this.dy,
    required this.blur,
    required this.color,
    this.spread = 0,
    this.inset = false,
  });

  final double dx;
  final double dy;
  final double blur;
  final double spread;
  final int color;
  final bool inset;
}

/// 一套主题的完整令牌。
class PiThemeSpec {
  const PiThemeSpec({
    required this.id,
    required this.num,
    required this.nameZh,
    required this.nameEn,
    required this.dark,
    required this.canvas,
    required this.pane,
    required this.paneAlt,
    required this.card,
    required this.cardAlt,
    required this.input,
    required this.soft,
    required this.text,
    required this.text2,
    required this.text3,
    required this.accent,
    required this.accentStrong,
    required this.accentSoft,
    required this.accentContrast,
    required this.ok,
    required this.warn,
    required this.error,
    required this.errorSoft,
    required this.border,
    required this.borderStrong,
    this.official = false,
    this.brightnessVariants = false,
    this.codeBg,
    this.codeHead,
    this.inlineCode,
    this.errorBorder,
    this.borderWidth = 1,
    this.borderWidthStrong = 1,
    this.radiusCard = 12,
    this.radiusBtn = 10,
    this.radiusInput = 12,
    this.radiusBubble = 16,
    this.radiusChip = 999,
    this.radiusCode = 10,
    this.cardCorners,
    this.btnCorners,
    this.shadow = const <PiShadowSpec>[],
    this.shadowStrong = const <PiShadowSpec>[],
    this.btnShadow,
    this.inputShadow,
    this.titleFont = PiFontRole.sans,
    this.bodyFont = PiFontRole.sans,
    this.titleUpper = false,
    this.titleLetterSpacing,
    this.titleScale = 1,
    this.titleEmboss = false,
    this.bgKind = PiBgKind.solid,
    this.bgGradient,
    this.backdropBlur,
    this.motif = PiMotif.none,
    this.motif2,
    this.btnStyle = PiButtonStyle.solid,
    this.btnGradient,
    this.heroGradient,
    this.glowColor,
    this.syntax = PiSyntaxPreset.vsDark,
    this.workdirBg,
    this.pillBg,
    this.alt1,
    this.alt2,
    this.alt3,
    this.fontLabel = '',
    this.sourceNote = '',
  });

  final String id;
  final int num;
  final String nameZh;
  final String nameEn;

  /// 官方原生方案（21 PiPoC / 22 PiPoG）为 true。
  final bool official;

  /// 设计固有亮度（其余 20 套固定，不随系统亮度切换）。
  final bool dark;

  /// 是否提供浅/深两个变体（仅官方两套；其余为固定亮度）。
  final bool brightnessVariants;

  // ── 色板 ─────────────────────────────────────────────────────────────
  final int canvas;
  final int pane;
  final int paneAlt;
  final int card;
  final int cardAlt;
  final int input;
  final int soft;
  final int text;
  final int text2;
  final int text3;
  final int accent;
  final int accentStrong;
  final int accentSoft;
  final int accentContrast;
  final int ok;
  final int warn;
  final int error;
  final int errorSoft;
  final int border;
  final int borderStrong;
  final int? codeBg;
  final int? codeHead;
  final int? inlineCode;
  final int? errorBorder;
  final int? alt1;
  final int? alt2;
  final int? alt3;

  /// 套级：工作区路径框底色（null ⇒ 用 `paneAlt`，即 F-24 默认；15 稿为 `#D8E0D0`）。
  final int? workdirBg;

  /// 套级：输入 pill 底色（null ⇒ 用画布色，即 v1.1.67 按多数派默认；05 稿白 / 17 稿紫）。
  final int? pillBg;

  // ── 几何 ─────────────────────────────────────────────────────────────
  final double borderWidth;
  final double borderWidthStrong;
  final double radiusCard;
  final double radiusBtn;
  final double radiusInput;
  final double radiusBubble;
  final double radiusChip;
  final double radiusCode;

  /// 非对称圆角覆盖（tl, tr, br, bl）；如 15 Organic 的鹅卵石曲率。
  final List<double>? cardCorners;
  final List<double>? btnCorners;

  // ── 阴影 / 特效 ──────────────────────────────────────────────────────
  final List<PiShadowSpec> shadow;
  final List<PiShadowSpec> shadowStrong;
  final List<PiShadowSpec>? btnShadow;

  /// 输入框/凹槽阴影（可含 inset）；8 Soft UI 使用。
  final List<PiShadowSpec>? inputShadow;

  // ── 字体 ─────────────────────────────────────────────────────────────
  final PiFontRole titleFont;
  final PiFontRole bodyFont;
  final bool titleUpper;
  final double? titleLetterSpacing;

  /// 标题/巨幅数字的缩放（5 Exaggerated 使用）。
  final double titleScale;

  /// 标题浮雕（20 Skeuomorphism 的金属冲压字）。
  final bool titleEmboss;

  // ── 背景与纹理 ───────────────────────────────────────────────────────
  final PiBgKind bgKind;
  final List<int>? bgGradient;
  final double? backdropBlur;
  final PiMotif motif;
  final PiMotif? motif2;

  // ── 按钮 ─────────────────────────────────────────────────────────────
  final PiButtonStyle btnStyle;
  final List<int>? btnGradient;

  /// Hero 卡片的渐变（10 Hero-Centric 的深蓝英雄区等）。
  final List<int>? heroGradient;

  /// 霓虹/发光主题的环境光色（9/17/18 等）。
  final int? glowColor;

  final PiSyntaxPreset syntax;

  final String fontLabel;
  final String sourceNote;

  bool get hasGradientCanvas => bgKind != PiBgKind.solid && (bgGradient?.isNotEmpty ?? false);
}

/// 22 套主题（按 num 升序）。
const List<PiThemeSpec> piThemeSpecs = <PiThemeSpec>[
  // =====================================================================
  // 01 · Bento Box Grid
  // =====================================================================
  PiThemeSpec(
    id: 'bento',
    num: 1,
    motif: PiMotif.bentoGrid,
    nameZh: '便当盒网格',
    nameEn: 'Bento Box Grid',
    dark: false,
    canvas: 0xFFFAF8F5,
    pane: 0xFFF2EDE4,
    paneAlt: 0xFFE8E1D5,
    card: 0xFFFFFFFF,
    cardAlt: 0xFF1E56D0,
    input: 0xFFFFFFFF,
    soft: 0xFFFDF2DC,
    text: 0xFF1A202C,
    text2: 0xFF718096,
    text3: 0xFFA0AEC0,
    // A13 按稿补绘（2026-10-10 复核更正）：accent = **`#1E56D0`** —— 稿文件（1280×854 PNG，无 ICC）的 hero 像素
    // **原样就是 `#1E56D0`**（= 本规格 §二「Card 核心统领块」值），真机（P3）截图转 sRGB 后同值（Δ0.0）
    // ⇒ **只有真机截图需要 P3→sRGB，稿一律直读**。v1.2.31 曾按「两侧同转」把稿值误读为 `#0054D8`（过度饱和，
    // 对稿 Δ≈34），已回退；控制实验见证据 §30。
    accent: 0xFF1E56D0,
    // accentStrong/Soft 未单独取稿（本轮只改有实测判据的值），保持原值。
    accentStrong: 0xFF1B4CB8,
    accentSoft: 0xFFE3EAFB,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF2EC4B6,
    warn: 0xFFFF9F1C,
    error: 0xFFE5484D,
    errorSoft: 0xFFFDE8E8,
    border: 0x14000000,
    borderStrong: 0x24000000,
    borderWidth: 1.5,
    radiusCard: 20,
    radiusBtn: 12,
    radiusInput: 12,
    radiusBubble: 16,
    radiusCode: 12,
    shadow: <PiShadowSpec>[
      PiShadowSpec(dx: 0, dy: 8, blur: 24, spread: -4, color: 0x143C321E),
      PiShadowSpec(dx: 0, dy: 2, blur: 6, spread: -1, color: 0x0A3C321E),
    ],
    // A13 残余处置（2026-10-10 用户拍板「按稿改成 hero 蓝」）：稿（`bento_tablet_wide_engine.png`，sRGB 直读）
    // 的日志/思考块与 hero **同色** `#1E56D0`（y≈74–81.5% 逐点采样；规格 §二 虽把 Code & Terminal 定为
    // `#1E2220`，但用户拍板以稿为准）；底部收边 `#1C4FC0`（同图 y=698）⇒ codeBg/codeHead 按稿回写。
    // 文字走既有亮度自适应（`codeBg.computeLuminance() < 0.5 ⇒ 浅字`，见 chat.dart/markdown 渲染点）。
    codeBg: 0xFF1E56D0,
    codeHead: 0xFF1C4FC0,
    inlineCode: 0xFF8A4A2E,
    syntax: PiSyntaxPreset.warmOnDark,
    alt1: 0xFFFF7A59,
    alt2: 0xFF2EC4B6,
    alt3: 0xFFFFD166,
    fontLabel: 'Plus Jakarta Sans / Noto Sans SC',
    sourceNote: '01 规格 §二；主索引同值',
  ),

  // =====================================================================
  // 02 · Minimalism & Swiss
  // =====================================================================
  PiThemeSpec(
    id: 'swiss',
    num: 2,
    nameZh: '瑞士极简',
    nameEn: 'Minimalism & Swiss',
    dark: false,
    canvas: 0xFFFFFFFF,
    pane: 0xFFFAFAFA,
    paneAlt: 0xFFF0F0F0,
    card: 0xFFFFFFFF,
    cardAlt: 0xFF000000,
    input: 0xFFFFFFFF,
    soft: 0xFFF5F5F5,
    text: 0xFF000000,
    text2: 0xFF555555,
    text3: 0xFF8A8A8A,
    accent: 0xFFE60000,
    accentStrong: 0xFFC41E18,
    accentSoft: 0xFFF6E2E1,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF10B981,
    warn: 0xFFB45309,
    error: 0xFFDC2626,
    errorSoft: 0xFFFEE2E2,
    border: 0xFF000000,
    borderStrong: 0xFF000000,
    borderWidth: 0.75,
    borderWidthStrong: 1.5,
    radiusCard: 0,
    radiusBtn: 0,
    radiusInput: 0,
    radiusBubble: 0,
    radiusChip: 0,
    radiusCode: 0,
    titleUpper: true,
    titleLetterSpacing: -0.5,
    motif: PiMotif.hairlineGrid,
    codeBg: 0xFF000000,
    codeHead: 0xFF1A1A1A,
    inlineCode: 0xFFE6261F,
    syntax: PiSyntaxPreset.vsDark,
    fontLabel: 'Helvetica Neue / Neue Haas Grotesk',
    sourceNote: '02 规格 §二（0.75px 发丝线、0px 直角、零投影）',
  ),

  // =====================================================================
  // 03 · Glassmorphism
  // =====================================================================
  PiThemeSpec(
    id: 'glass',
    num: 3,
    motif: PiMotif.softBlobs,
    nameZh: '毛玻璃拟态',
    nameEn: 'Glassmorphism',
    dark: false,
    canvas: 0xFFDCE3FA,
    pane: 0x6BFFFFFF,
    paneAlt: 0x9EFFFFFF,
    card: 0x85FFFFFF,
    cardAlt: 0xD9FFFFFF,
    input: 0xB3FFFFFF,
    soft: 0xE6FFFFFF,
    text: 0xFF0F172A,
    text2: 0xFF475569,
    text3: 0xFF64748B,
    accent: 0xFF2563EB,
    accentStrong: 0xFF1D4ED8,
    accentSoft: 0xBFFFFFFF,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF10B981,
    warn: 0xFFF59E0B,
    error: 0xFFFF4365,
    errorSoft: 0x33FF4365,
    border: 0xD9FFFFFF,
    borderStrong: 0xB3FFFFFF,
    borderWidth: 1.5,
    radiusCard: 22,
    radiusBtn: 999,
    radiusInput: 16,
    radiusBubble: 20,
    radiusCode: 16,
    shadow: <PiShadowSpec>[
      PiShadowSpec(dx: 0, dy: 12, blur: 32, color: 0x266366F1),
      PiShadowSpec(dx: 0, dy: 1, blur: 0, color: 0xF2FFFFFF, inset: true),
    ],
    shadowStrong: <PiShadowSpec>[
      PiShadowSpec(dx: 0, dy: 16, blur: 40, color: 0x59000000),
      PiShadowSpec(dx: 0, dy: 1, blur: 1, color: 0x33FFFFFF, inset: true),
    ],
    bgKind: PiBgKind.gradient,
    bgGradient: <int>[0xFFC7D2FE, 0xFFE0E7FF, 0xFFFBCFE8, 0xFFF5D0FE],
    backdropBlur: 24,
    glowColor: 0xFF00F5D4,
    codeBg: 0xBF0F172A,
    codeHead: 0xCC1E293B,
    inlineCode: 0xFF7DD3FC,
    syntax: PiSyntaxPreset.vsDark,
    fontLabel: 'SF Pro Display / Plus Jakarta Sans',
    sourceNote: '03 规格 §二（backdrop blur 24/36/48；卡片取 24）',
  ),

  // =====================================================================
  // 04 · Neubrutalism
  // =====================================================================
  PiThemeSpec(
    id: 'neubrutalism',
    num: 4,
    motif: PiMotif.hardDiag,
    nameZh: '新野兽派',
    nameEn: 'Neubrutalism',
    dark: false,
    canvas: 0xFFF9F6EE,
    pane: 0xFFFFF9D2,
    paneAlt: 0xFFFFF0A8,
    card: 0xFFFFFFFF,
    cardAlt: 0xFFFFE500,
    input: 0xFFFFFFFF,
    soft: 0xFFFFF380,
    text: 0xFF000000,
    text2: 0xFF222222,
    text3: 0xFF555555,
    accent: 0xFFFFE500,
    accentStrong: 0xFF2563EB,
    accentSoft: 0xFFFFF380,
    accentContrast: 0xFF000000,
    ok: 0xFF70E000,
    warn: 0xFFFF9F1C,
    error: 0xFFFF5757,
    errorSoft: 0xFFFFD9D9,

    // 引擎日志 / 代码块底色（**逐套按稿采样**：`renders/neubrutalism_tablet_wide_engine.png`
    // y≈590–610 的实底横条）——此前的浅色兜底 #262624 是深色，与稿不符。
    codeBg: 0xFFFFDE59,
    syntax: PiSyntaxPreset.vsLight,
    codeHead: 0xFFF5CE3F,
    border: 0xFF000000,
    borderStrong: 0xFF000000,
    borderWidth: 3,
    borderWidthStrong: 3,
    radiusCard: 8,
    radiusBtn: 6,
    radiusInput: 6,
    radiusBubble: 10,
    radiusCode: 6,
    shadow: <PiShadowSpec>[PiShadowSpec(dx: 4, dy: 4, blur: 0, color: 0xFF000000)],
    shadowStrong: <PiShadowSpec>[PiShadowSpec(dx: 6, dy: 6, blur: 0, color: 0xFF000000)],
    btnShadow: <PiShadowSpec>[PiShadowSpec(dx: 5, dy: 5, blur: 0, color: 0xFF000000)],
    alt1: 0xFFC77DFF,
    alt2: 0xFF00F0FF,
    alt3: 0xFF70E000,
    fontLabel: 'Clash Display / Space Grotesk',
    sourceNote: '04 规格 §二（3px 描边 + 4px 硬投影；主按钮 5px）',
  ),

  // =====================================================================
  // 05 · Exaggerated Minimalism
  // =====================================================================
  PiThemeSpec(
    id: 'exaggerated',
    num: 5,
    motif: PiMotif.dots,
    nameZh: '夸张极简',
    nameEn: 'Exaggerated Minimalism',
    dark: false,
    canvas: 0xFFF5F4F0,
    pane: 0xFFFAFAFA,
    paneAlt: 0xFFF4F4F4,
    card: 0xFFFFFFFF,
    cardAlt: 0xFFF8F8F8,
    input: 0xFFFFFFFF,
    soft: 0xFFF8F8F8,
    text: 0xFF111111,
    text2: 0xFF777777,
    text3: 0xFF999999,
    accent: 0xFFFF007F,
    accentStrong: 0xFFD9006C,
    accentSoft: 0x14FF007F,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF10B981,
    warn: 0xFFB45309,
    error: 0xFFDC2626,
    errorSoft: 0xFFFEE2E2,
    border: 0x14000000,
    borderStrong: 0x1F000000,
    borderWidth: 0.5,
    borderWidthStrong: 1,
    radiusCard: 0,
    radiusBtn: 0,
    radiusInput: 0,
    radiusBubble: 0,
    radiusChip: 0,
    radiusCode: 0,
    titleScale: 2.2,
    titleLetterSpacing: -2.5,
    titleUpper: true,
    codeBg: 0xFFF1F1F1,
    pillBg: 0xFFFFFFFF,
    codeHead: 0xFFE8E8E8,
    inlineCode: 0xFF3B5BFD,
    syntax: PiSyntaxPreset.vsLight,
    fontLabel: 'Editorial New / Syne',
    sourceNote: '05 规格 §二；主色取主索引+画廊一致值 #FF007F（文档 §一 #E11D48 仅单点描述）',
  ),

  // =====================================================================
  // 06 · Flat Design 2.0
  // =====================================================================
  PiThemeSpec(
    id: 'flat',
    num: 6,
    motif: PiMotif.flatShapes,
    nameZh: '现代纯平',
    nameEn: 'Flat Design 2.0',
    dark: false,
    canvas: 0xFFF8FAFC,
    pane: 0xFFFFFFFF,
    paneAlt: 0xFFF1F5F9,
    card: 0xFFFFFFFF,
    cardAlt: 0xFF1E88E5,
    input: 0xFFF1F5F9,
    soft: 0xFFE3F2FD,
    text: 0xFF1F2937,
    text2: 0xFF6B7280,
    text3: 0xFF9CA3AF,
    accent: 0xFF1E88E5,
    accentStrong: 0xFF1D4ED8,
    accentSoft: 0xFFE3F2FD,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF43A047,
    warn: 0xFFF59E0B,
    error: 0xFFE53935,
    errorSoft: 0xFFFDE7E7,
    border: 0xFFE5E7EB,
    borderStrong: 0xFFCBD5E1,
    radiusCard: 10,
    radiusBtn: 8,
    radiusInput: 8,
    radiusBubble: 12,
    radiusCode: 8,
    codeBg: 0xFF1E88E5,
    codeHead: 0xFF1D4ED8,
    inlineCode: 0xFF2563EB,
    syntax: PiSyntaxPreset.vsDark,
    fontLabel: 'Inter / SF Pro Text',
    sourceNote: '06 规格 §二（零投影、纯 2D 色块）',
  ),

  // =====================================================================
  // 07 · Dimensional Layering
  // =====================================================================
  PiThemeSpec(
    id: 'dimensional',
    num: 7,
    motif: PiMotif.layeredBands,
    nameZh: '多维分层',
    nameEn: 'Dimensional Layering',
    dark: false,
    canvas: 0xFFF1F4F9,
    pane: 0xFFFFFFFF,
    paneAlt: 0xFFE8EEF7,
    card: 0xFFFFFFFF,
    cardAlt: 0xFF2563EB,
    input: 0xFFFFFFFF,
    soft: 0xFFEEF2F9,
    text: 0xFF0F172A,
    text2: 0xFF64748B,
    text3: 0xFF94A3B8,
    accent: 0xFF2563EB,
    accentStrong: 0xFF1D4ED8,
    accentSoft: 0xFFE3EBFB,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF10B981,
    warn: 0xFFF59E0B,
    error: 0xFFEF4444,
    errorSoft: 0xFFFDE8E8,

    // 引擎日志 / 代码块底色（**逐套按稿采样**：`renders/dimensional_tablet_wide_engine.png`
    // y≈590–610 的实底横条）——此前的浅色兜底 #262624 是深色，与稿不符。
    codeBg: 0xFF2563EB,
    codeHead: 0xFF1D4ED8,
    border: 0x0F000000,
    borderStrong: 0x1F0F172A,
    radiusCard: 16,
    radiusBtn: 10,
    radiusInput: 12,
    radiusBubble: 16,
    radiusCode: 10,
    shadow: <PiShadowSpec>[
      PiShadowSpec(dx: 0, dy: 4, blur: 18, color: 0x0F0F172A),
      PiShadowSpec(dx: 0, dy: 16, blur: 40, spread: -4, color: 0x1F0F172A),
    ],
    shadowStrong: <PiShadowSpec>[
      PiShadowSpec(dx: 0, dy: 16, blur: 36, spread: -6, color: 0x3800F0FF),
      PiShadowSpec(dx: 0, dy: 0, blur: 20, color: 0x2600F0FF),
    ],
    btnStyle: PiButtonStyle.extruded,
    btnShadow: <PiShadowSpec>[PiShadowSpec(dx: 0, dy: 4, blur: 0, color: 0xFF0D47A1)],
    glowColor: 0xFF00F0FF,
    fontLabel: 'Plus Jakarta Sans / Orbitron',
    sourceNote: '07 规格 §一/主索引/画廊一致为浅色工作台；§二 的深色 token 段未采纳（文档内自相矛盾）',
  ),

  // =====================================================================
  // 08 · Soft UI Evolution
  // =====================================================================
  PiThemeSpec(
    id: 'softui',
    num: 8,
    motif: PiMotif.softWaves,
    nameZh: '新拟态进化',
    nameEn: 'Soft UI Evolution',
    dark: false,
    canvas: 0xFFEDF1F7,
    pane: 0xFFE4E9F2,
    paneAlt: 0xFFDBE1EC,
    card: 0xFFEDF1F7,
    cardAlt: 0xFFD7E3FC,
    input: 0xFFE6EAF2,
    soft: 0xFFFDE2E4,
    text: 0xFF1E293B,
    text2: 0xFF475569,
    text3: 0xFF64748B,
    accent: 0xFF3B82F6,
    accentStrong: 0xFF7C3AED,
    accentSoft: 0xFFE9E3FD,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF10B981,
    warn: 0xFFD97706,
    error: 0xFFEF4444,
    errorSoft: 0xFFFDE8E8,

    // 引擎日志 / 代码块底色（**逐套按稿采样**：`renders/softui_tablet_wide_engine.png`
    // y≈590–610 的实底横条）——此前的浅色兜底 #262624 是深色，与稿不符。
    codeBg: 0xFFD7E3FC,
    syntax: PiSyntaxPreset.vsLight,
    codeHead: 0xFFC3D3F7,
    border: 0xA6FFFFFF,
    borderStrong: 0xCCFFFFFF,
    radiusCard: 18,
    radiusBtn: 14,
    radiusInput: 14,
    radiusBubble: 16,
    shadow: <PiShadowSpec>[
      PiShadowSpec(dx: -6, dy: -6, blur: 14, color: 0xFFFFFFFF),
      PiShadowSpec(dx: 6, dy: 6, blur: 14, color: 0x59A6B2C3),
    ],
    shadowStrong: <PiShadowSpec>[
      PiShadowSpec(dx: -8, dy: -8, blur: 16, color: 0xF2FFFFFF),
      PiShadowSpec(dx: 8, dy: 8, blur: 18, color: 0x73A6B2C3),
    ],
    inputShadow: <PiShadowSpec>[
      PiShadowSpec(dx: -4, dy: -4, blur: 8, color: 0xFFFFFFFF, inset: true),
      PiShadowSpec(dx: 4, dy: 4, blur: 8, color: 0x66A6B2C3, inset: true),
    ],
    fontLabel: 'Plus Jakarta Sans / SF Pro Text',
    sourceNote: '08 规格 §二（双向软阴影 + 凹槽输入；核心操作色取文档 §二 #8B5CF6）',
  ),

  // =====================================================================
  // 09 · Dark Mode OLED
  // =====================================================================
  PiThemeSpec(
    id: 'oled',
    num: 9,
    nameZh: '纯黑 OLED',
    nameEn: 'Dark Mode OLED',
    dark: true,
    canvas: 0xFF000000,
    pane: 0xFF05080A,
    paneAlt: 0xFF0F0F12,
    // 稿（`oled_tablet_wide_engine.png` / `oled_tablet_wide_4pane.png`）卡片实底 = **#101014**
    // （引擎运行中卡 / KPI 卡 / 已加载卡 / 工作区路径框 / 遥测条 / 会话卡 逐点一致）；
    // 原值 #05080A 只在纯黑画布上留一层几乎看不见的灰 ⇒ 卡片面板消失（F-26）。
    card: 0xFF101014,
    cardAlt: 0xFF000000,
    input: 0xFF0A0F12,
    soft: 0xFF0A100C,
    text: 0xFFFFFFFF,
    text2: 0xFF94A3B8,
    text3: 0xFF64748B,
    accent: 0xFF22C55E,
    accentStrong: 0xFF00CC52,
    accentSoft: 0x2600FF66,
    accentContrast: 0xFF000000,
    ok: 0xFF00FF66,
    warn: 0xFFFFB800,
    error: 0xFFFF2A6D,
    errorSoft: 0x33FF2A6D,
    border: 0xFF1A2E26,
    borderStrong: 0xFF00FF66,
    radiusCard: 8,
    radiusBtn: 6,
    radiusInput: 8,
    radiusBubble: 10,
    radiusCode: 6,
    shadowStrong: <PiShadowSpec>[PiShadowSpec(dx: 0, dy: 0, blur: 8, color: 0x6600FF66)],
    glowColor: 0xFF00FF66,
    motif: PiMotif.scanlines,
    codeBg: 0xFF000000,
    codeHead: 0xFF0A100C,
    inlineCode: 0xFF00E5FF,
    syntax: PiSyntaxPreset.neonDark,
    fontLabel: 'Space Grotesk / Fira Code',
    sourceNote: '09 规格 §二（真黑 #000000 + 荧光线框）',
  ),

  // =====================================================================
  // 10 · Hero-Centric Design
  // =====================================================================
  PiThemeSpec(
    id: 'hero',
    num: 10,
    motif: PiMotif.heroRays,
    nameZh: '主角中心',
    nameEn: 'Hero-Centric Design',
    dark: false,
    canvas: 0xFFF8FAFC,
    pane: 0xFFFFFFFF,
    paneAlt: 0xFFF1F5F9,
    card: 0xFFFFFFFF,
    cardAlt: 0xFF1E3A8A,
    input: 0xFFFFFFFF,
    soft: 0xFFEFF6FF,
    text: 0xFF0F172A,
    text2: 0xFF64748B,
    text3: 0xFF94A3B8,
    accent: 0xFFFF5722,
    accentStrong: 0xFFE64A19,
    accentSoft: 0xFFFFEDE6,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF10B981,
    warn: 0xFFF59E0B,
    error: 0xFFEF4444,
    errorSoft: 0xFFFDE8E8,

    // 引擎日志 / 代码块底色（**逐套按稿采样**：`renders/hero_tablet_wide_engine.png`
    // y≈590–610 的实底横条）——此前的浅色兜底 #262624 是深色，与稿不符。
    codeBg: 0xFF1D3884,
    codeHead: 0xFF14224A,
    border: 0xFFE2E8F0,
    borderStrong: 0xFFCBD5E1,
    radiusCard: 18,
    radiusBtn: 10,
    radiusInput: 14,
    radiusBubble: 16,
    shadow: <PiShadowSpec>[PiShadowSpec(dx: 0, dy: 10, blur: 25, spread: -5, color: 0x2E2563EB)],
    titleUpper: true,
    titleLetterSpacing: 1.2,
    heroGradient: <int>[0xFF0F172A, 0xFF1E3A8A, 0xFF2563EB],
    glowColor: 0xFF00F2FE,
    fontLabel: 'Orbitron / Plus Jakarta Sans',
    sourceNote: '10 规格 §二（英雄区全页强制渐变 + 珊瑚橙 CTA）',
  ),

  // =====================================================================
  // 11 · Feature-Rich Showcase
  // =====================================================================
  PiThemeSpec(
    id: 'feature',
    num: 11,
    motif: PiMotif.hairlineGrid,
    nameZh: '功能矩阵',
    nameEn: 'Feature-Rich Showcase',
    dark: false,
    canvas: 0xFFFAF8F5,
    pane: 0xFFFFFFFF,
    paneAlt: 0xFFF8FAFC,
    card: 0xFFFFFFFF,
    cardAlt: 0xFFFEF3C7,
    input: 0xFFFFFFFF,
    soft: 0xFFFFFBEB,
    text: 0xFF1F2937,
    text2: 0xFF6B7280,
    text3: 0xFF9CA3AF,
    accent: 0xFFF59E0B,
    accentStrong: 0xFFEA580C,
    accentSoft: 0xFFFEF3C7,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF10B981,
    warn: 0xFFF59E0B,
    error: 0xFFDC2626,
    errorSoft: 0xFFFDE8E8,

    // 引擎日志 / 代码块底色（**逐套按稿采样**：`renders/feature_tablet_wide_engine.png`
    // y≈590–610 的实底横条）——此前的浅色兜底 #262624 是深色，与稿不符。
    codeBg: 0xFFFEF3C7,
    syntax: PiSyntaxPreset.vsLight,
    codeHead: 0xFFFCE9A8,
    border: 0x12000000,
    borderStrong: 0x1F000000,
    borderWidth: 1.5,
    radiusCard: 16,
    radiusBtn: 999,
    radiusInput: 12,
    radiusBubble: 16,
    radiusCode: 10,
    shadow: <PiShadowSpec>[PiShadowSpec(dx: 0, dy: 4, blur: 14, color: 0x1AF59E0B)],
    shadowStrong: <PiShadowSpec>[PiShadowSpec(dx: 0, dy: 6, blur: 18, color: 0x33F59E0B)],
    btnStyle: PiButtonStyle.glossy,
    btnGradient: <int>[0xFFFBBF24, 0xFFD97706],
    btnShadow: <PiShadowSpec>[
      PiShadowSpec(dx: 0, dy: 4, blur: 14, color: 0x59D97706),
      PiShadowSpec(dx: 0, dy: 1, blur: 0, color: 0x99FFFFFF, inset: true),
    ],
    alt1: 0xFF2563EB,
    alt2: 0xFF7C3AED,
    alt3: 0xFF10B981,
    fontLabel: 'Inter / SF Pro Display',
    sourceNote: '11 主索引要求暖色系+光泽药丸键（取琥珀 #F59E0B）；文档 §二 的蓝紫为功能点缀色',
  ),

  // =====================================================================
  // 12 · Storytelling-Driven
  // =====================================================================
  PiThemeSpec(
    id: 'story',
    num: 12,
    motif: PiMotif.storyArcs,
    nameZh: '叙事驱动',
    nameEn: 'Storytelling-Driven',
    dark: false,
    canvas: 0xFFFAF7F2,
    pane: 0xFFFFFFFF,
    paneAlt: 0xFFF2ECE1,
    card: 0xFFFFFFFF,
    cardAlt: 0xFFF7F2E9,
    input: 0xFFFFFFFF,
    soft: 0xFFFDF5ED,
    text: 0xFF2A2521,
    text2: 0xFF7C7267,
    text3: 0xFFA89E92,
    accent: 0xFFC05621,
    accentStrong: 0xFF9C451A,
    accentSoft: 0xFFFDF5ED,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF10B981,
    warn: 0xFFD97706,
    error: 0xFFB91C1C,
    errorSoft: 0xFFFDE8E8,
    border: 0xFFE8E2D8,
    borderStrong: 0xFFDCD5C9,
    radiusCard: 14,
    radiusBtn: 8,
    radiusInput: 12,
    radiusBubble: 14,
    radiusCode: 8,
    shadow: <PiShadowSpec>[PiShadowSpec(dx: 0, dy: 4, blur: 16, color: 0x0D2A2521)],
    titleFont: PiFontRole.serif,
    bodyFont: PiFontRole.serif,
    codeBg: 0xFFF5F0E6,
    codeHead: 0xFFEAE2D4,
    inlineCode: 0xFF8A4A2E,
    syntax: PiSyntaxPreset.vsLight,
    alt1: 0xFFF59E0B,
    alt2: 0xFF10B981,
    fontLabel: 'Newsreader / Georgia / Noto Serif SC',
    sourceNote: '12 规格 §二（羊皮纸衬线 + 金色光轴）',
  ),

  // =====================================================================
  // 13 · Executive Dashboard
  // =====================================================================
  PiThemeSpec(
    id: 'executive',
    num: 13,
    motif: PiMotif.grid,
    nameZh: '高管驾驶舱',
    nameEn: 'Executive Dashboard',
    dark: false,
    canvas: 0xFFF8F9FA,
    pane: 0xFFFFFFFF,
    paneAlt: 0xFFEEF2F6,
    card: 0xFFFFFFFF,
    cardAlt: 0xFFF1F5F9,
    input: 0xFFFFFFFF,
    soft: 0xFFECFDF5,
    text: 0xFF0F172A,
    text2: 0xFF64748B,
    text3: 0xFF94A3B8,
    accent: 0xFF059669,
    accentStrong: 0xFF047857,
    accentSoft: 0xFFECFDF5,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF059669,
    warn: 0xFFD97706,
    error: 0xFFDC2626,
    errorSoft: 0xFFFEE2E2,

    // 引擎日志 / 代码块底色（**逐套按稿采样**：`renders/executive_tablet_wide_engine.png`
    // y≈590–610 的实底横条）——此前的浅色兜底 #262624 是深色，与稿不符。
    codeBg: 0xFFF1F5F9,
    syntax: PiSyntaxPreset.vsLight,
    codeHead: 0xFFE2E8F0,
    border: 0xFFE2E8F0,
    borderStrong: 0xFFCBD5E1,
    radiusCard: 12,
    radiusBtn: 8,
    radiusInput: 10,
    radiusBubble: 12,
    radiusCode: 8,
    shadow: <PiShadowSpec>[PiShadowSpec(dx: 0, dy: 2, blur: 8, color: 0x0A000000)],
    alt1: 0xFFD4AF37,
    alt2: 0xFFD97706,
    alt3: 0xFFDC2626,
    fontLabel: 'Cinzel Decorative / Manrope',
    sourceNote: '13 规格 §一/§二/主索引为明亮商务底；§四 的“深海暗蓝”渲染描述未采纳（与 §二 冲突）',
  ),

  // =====================================================================
  // 14 · Data-Dense Dashboard
  // =====================================================================
  PiThemeSpec(
    id: 'dense',
    num: 14,
    nameZh: '数据高密',
    nameEn: 'Data-Dense Dashboard',
    dark: true,
    canvas: 0xFF0D1117,
    pane: 0xFF161B22,
    paneAlt: 0xFF090D12,
    card: 0xFF161B22,
    cardAlt: 0xFF0D1117,
    input: 0xFF0D1117,
    soft: 0xFF1B2230,
    text: 0xFFE6EDF3,
    text2: 0xFF8B949E,
    text3: 0xFF6E7681,
    accent: 0xFF00D2FF,
    accentStrong: 0xFF00A8CC,
    accentSoft: 0x1F00D2FF,
    accentContrast: 0xFF0D1117,
    ok: 0xFF39D353,
    warn: 0xFFF59E0B,
    error: 0xFFFF0055,
    errorSoft: 0x33FF0055,
    border: 0xFF30363D,
    borderStrong: 0xFF21262D,
    radiusCard: 4,
    radiusBtn: 3,
    radiusInput: 4,
    radiusBubble: 4,
    radiusCode: 3,
    titleFont: PiFontRole.mono,
    bodyFont: PiFontRole.mono,
    motif: PiMotif.grid,
    codeBg: 0xFF0D1117,
    codeHead: 0xFF161B22,
    inlineCode: 0xFF7EE787,
    syntax: PiSyntaxPreset.neonDark,
    alt1: 0xFF39D353,
    alt2: 0xFFF59E0B,
    alt3: 0xFFFF0055,
    fontLabel: 'SF Pro Text / Inter + JetBrains Mono',
    sourceNote: '14 规格 §二（等宽高密 + 0 圆角感）',
  ),

  // =====================================================================
  // 15 · Organic Biophilic
  // =====================================================================
  PiThemeSpec(
    id: 'organic',
    num: 15,
    motif: PiMotif.leaves,
    nameZh: '有机亲自然',
    nameEn: 'Organic Biophilic',
    dark: false,
    canvas: 0xFFF4F7F2,
    pane: 0xFFF0F5EF,
    paneAlt: 0xFFE4ECE0,
    card: 0xD9FFFFFF,
    cardAlt: 0xFF283618,
    input: 0xE6FFFFFF,
    soft: 0xFFE9EDC9,
    text: 0xFF283618,
    text2: 0xFF606C38,
    text3: 0xFF8A9A6B,
    accent: 0xFF4A572C,
    accentStrong: 0xFF283618,
    accentSoft: 0xFFE9EDC9,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF10B981,
    warn: 0xFFDDA15E,
    error: 0xFFB45309,
    errorSoft: 0xFFF3E3D2,
    border: 0xFFE5E0D5,
    borderStrong: 0xFFD6D0C2,
    radiusCard: 24,
    radiusBtn: 14,
    radiusInput: 12,
    radiusBubble: 20,
    radiusCode: 12,
    cardCorners: <double>[28, 14, 26, 18],
    btnCorners: <double>[20, 10, 18, 12],
    shadow: <PiShadowSpec>[PiShadowSpec(dx: 0, dy: 8, blur: 24, color: 0x0F283618)],
    btnStyle: PiButtonStyle.glossy,
    btnGradient: <int>[0xFF606C38, 0xFF283618],
    btnShadow: <PiShadowSpec>[PiShadowSpec(dx: 0, dy: 4, blur: 16, color: 0x40283618)],
    alt1: 0xFFDDA15E,
    alt2: 0xFFC86D51,
    alt3: 0xFF212B22,
    codeBg: 0xFF212B22,
    workdirBg: 0xFFD8E0D0,
    codeHead: 0xFF2C3828,
    inlineCode: 0xFFDDA15E,
    fontLabel: 'Recraft Sans / Outfit',
    sourceNote: '15 规格 §二（鹅卵石非对称圆角 28/14/26/18）',
  ),

  // =====================================================================
  // 16 · Memphis Design
  // =====================================================================
  PiThemeSpec(
    id: 'memphis',
    num: 16,
    nameZh: '孟菲斯波普',
    nameEn: 'Memphis Design',
    dark: false,
    canvas: 0xFFFAF8F5,
    pane: 0xFFFFF0F5,
    paneAlt: 0xFFFFE4E1,
    card: 0xFFFFFFFF,
    cardAlt: 0xFFFFD166,
    input: 0xFFFFFFFF,
    soft: 0xFFFFE0F0,
    text: 0xFF1A1A1A,
    text2: 0xFF555555,
    text3: 0xFF777777,
    accent: 0xFFFF69B4,
    accentStrong: 0xFFE0559C,
    accentSoft: 0xFFFFE0F0,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF06D6A0,
    warn: 0xFFFFD166,
    error: 0xFFEF476F,
    errorSoft: 0xFFFFD9E2,
    border: 0xFF000000,
    borderStrong: 0xFF000000,
    borderWidth: 2.5,
    borderWidthStrong: 2.5,
    radiusCard: 8,
    radiusBtn: 6,
    radiusInput: 6,
    radiusBubble: 10,
    radiusCode: 6,
    shadow: <PiShadowSpec>[PiShadowSpec(dx: 4, dy: 4, blur: 0, color: 0xFF000000)],
    shadowStrong: <PiShadowSpec>[PiShadowSpec(dx: 5, dy: 5, blur: 0, color: 0xFF000000)],
    btnShadow: <PiShadowSpec>[PiShadowSpec(dx: 4, dy: 4, blur: 0, color: 0xFF000000)],
    motif: PiMotif.confetti,
    motif2: PiMotif.stripes,
    alt1: 0xFF4361EE,
    alt2: 0xFFFFD166,
    alt3: 0xFF06D6A0,
    codeBg: 0xFFFFD166,
    codeHead: 0xFFF5C24A,
    inlineCode: 0xFFFFD166,
    syntax: PiSyntaxPreset.vsLight,
    fontLabel: 'Righteous / Futura Bold',
    sourceNote: '16 规格 §二（2.5px 黑边 + 4px 硬投影 + 波点/斑马纹）',
  ),

  // =====================================================================
  // 17 · Vaporwave
  // =====================================================================
  PiThemeSpec(
    id: 'vaporwave',
    num: 17,
    nameZh: '蒸汽波',
    nameEn: 'Vaporwave',
    dark: true,
    canvas: 0xFF28124D,
    pane: 0xFF25123E,
    paneAlt: 0xFFC0C0C0,
    card: 0xFF201035,
    cardAlt: 0xFF000080,
    input: 0xFFC0C0C0,
    soft: 0xFF3A1E56,
    text: 0xFFFFFFFF,
    text2: 0xFFB3A2C7,
    text3: 0xFF8E7BA8,
    accent: 0xFFFF71CE,
    accentStrong: 0xFF01CDFE,
    accentSoft: 0x26FF71CE,
    accentContrast: 0xFF000000,
    ok: 0xFF05FFA1,
    warn: 0xFFFFB800,
    error: 0xFFFF3860,
    errorSoft: 0x33FF3860,
    border: 0xFF01CDFE,
    borderStrong: 0xFFFF71CE,
    borderWidth: 2,
    borderWidthStrong: 2,
    radiusCard: 4,
    radiusBtn: 2,
    radiusInput: 2,
    radiusBubble: 4,
    radiusCode: 2,
    shadowStrong: <PiShadowSpec>[PiShadowSpec(dx: 0, dy: 0, blur: 16, color: 0x5901CDFE)],
    titleUpper: true,
    titleLetterSpacing: 1,
    bgKind: PiBgKind.gradient,
    bgGradient: <int>[0xFF180B28, 0xFF28124D, 0xFF4A154B],
    motif: PiMotif.perspectiveGrid,
    motif2: PiMotif.scanlines,
    btnStyle: PiButtonStyle.bevel,
    glowColor: 0xFF01CDFE,
    codeBg: 0xFF1B0B2E,
    pillBg: 0xFF41144B,
    codeHead: 0xFF000080,
    inlineCode: 0xFF05FFA1,
    syntax: PiSyntaxPreset.neonDark,
    alt1: 0xFF05FFA1,
    alt2: 0xFFB967FF,
    alt3: 0xFFC0C0C0,
    fontLabel: 'MS Sans Serif / VT323',
    sourceNote: '17 规格 §二（Win95 浮雕 + 落日霓虹 + 透视网格/扫描线）',
  ),

  // =====================================================================
  // 18 · Aurora UI
  // =====================================================================
  PiThemeSpec(
    id: 'aurora',
    num: 18,
    nameZh: '极光弥散',
    nameEn: 'Aurora UI',
    dark: true,
    canvas: 0xFF060913,
    pane: 0x8C0F172A,
    paneAlt: 0x990D1426,
    card: 0x8C0F172A,
    cardAlt: 0xD90A0E1A,
    input: 0x8C0F172A,
    soft: 0x1F00F5A0,
    text: 0xFFFFFFFF,
    text2: 0xFFB6C2D9,
    text3: 0xFF8494AD,
    accent: 0xFF00F5A0,
    accentStrong: 0xFF00C77F,
    accentSoft: 0x2600F5A0,
    accentContrast: 0xFF060913,
    ok: 0xFF00F5A0,
    warn: 0xFFF5A623,
    error: 0xFFFF4365,
    errorSoft: 0x33FF4365,
    border: 0x4000F5A0,
    borderStrong: 0x807928CA,
    borderWidth: 1,
    radiusCard: 20,
    radiusBtn: 999,
    radiusInput: 16,
    radiusBubble: 18,
    radiusCode: 12,
    shadow: <PiShadowSpec>[
      // A13 按稿补绘（2026-10-10，18 极光）：稿 `aurora_tablet_wide_4pane.png`（**sRGB 直读**）的卡缘外有
      // **约 12px（=12dp，稿 1280×854 与平板逻辑尺寸 1:1）的青晕**：贴边 `#0A3C3F`、向外渐隐到画布 `#0D101C`；
      // 旧值（`#00D9F5` α25% + blur35 spread−5）太散、且会话卡与主键根本没走 token ⇒ 真机量不到任何晕（证据 §20）。
      // 判据口径：**绝对色 Δ 不可达** —— 本机 aurora 的 mesh 背景（贴卡处 `#172838`）
      // 比稿画布（`#0D101C`）本身就 Δ≈38 ⇒ 只能比**发光增量向量**（贴边像素 − 局部背景）：
      // 稿增量（直读）≈ (−3,+44,+35）。本值 `#00695F` α55% 在设备背景下增量 ≈ (−12,+36,+24)（向量 Δ≈16，近似值；
      // 实测数据仍取自 v1.2.28 的 P3→sRGB 设备侧口径，设备侧口径本身正确）。
      PiShadowSpec(dx: 0, dy: 0, blur: 16, spread: 2, color: 0x8C00695F),
      PiShadowSpec(dx: 0, dy: 0, blur: 22, color: 0x2E7928CA),
    ],
    // 主键（稿「连通性自检」）= 强调色实底 + **同色强晕**（稿贴边原像素 `#00F5A0`，= 本套 accent，向外约 14px）。
    btnShadow: <PiShadowSpec>[
      PiShadowSpec(dx: 0, dy: 0, blur: 14, spread: 1, color: 0xB300F5A0),
    ],
    bgKind: PiBgKind.mesh,
    bgGradient: <int>[0xFF060913, 0xFF0A1A24, 0xFF141033, 0xFF1A0B2E],
    backdropBlur: 20,
    motif: PiMotif.aurora,
    glowColor: 0xFF00F5A0,
    codeBg: 0xCC070B18,
    codeHead: 0xCC121A2E,
    inlineCode: 0xFF00D9F5,
    syntax: PiSyntaxPreset.neonDark,
    alt1: 0xFF00D9F5,
    alt2: 0xFF7928CA,
    alt3: 0xFFFF0080,
    fontLabel: 'Plus Jakarta Sans / Satoshi',
    sourceNote: '18 规格 §二（极光绿/冰青/紫罗兰 + 20px 模糊悬浮卡）',
  ),

  // =====================================================================
  // 19 · Brutalism
  // =====================================================================
  PiThemeSpec(
    id: 'brutalism',
    num: 19,
    nameZh: '粗野主义',
    nameEn: 'Brutalism',
    dark: false,
    canvas: 0xFFF4F4EE,
    pane: 0xFFEBEBE3,
    paneAlt: 0xFFE0E0D6,
    card: 0xFFFFFFFF,
    cardAlt: 0xFF0000FF,
    input: 0xFFFFFFFF,
    soft: 0xFFE8E8FF,
    text: 0xFF000000,
    text2: 0xFF333333,
    text3: 0xFF666666,
    accent: 0xFF0000FF,
    accentStrong: 0xFF0000CC,
    accentSoft: 0xFFE8E8FF,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF008000,
    warn: 0xFFB8860B,
    error: 0xFFFF0000,
    errorSoft: 0xFFFDE0E0,
    border: 0xFF000000,
    borderStrong: 0xFF000000,
    borderWidth: 2.5,
    borderWidthStrong: 2.5,
    radiusCard: 0,
    radiusBtn: 0,
    radiusInput: 0,
    radiusBubble: 0,
    radiusChip: 0,
    radiusCode: 0,
    titleFont: PiFontRole.mono,
    titleUpper: true,
    motif: PiMotif.hazard,
    codeBg: 0xFF000000,
    codeHead: 0xFF1A1A1A,
    inlineCode: 0xFFFFFF00,
    syntax: PiSyntaxPreset.vsDark,
    alt1: 0xFFFF0000,
    alt2: 0xFFFFFF00,
    alt3: 0xFF0000FF,
    fontLabel: 'IBM Plex Mono / Courier New',
    sourceNote: '19 规格 §二（清水混凝土 + 0px 直角 + 黑黄斑马警示）',
  ),

  // =====================================================================
  // 20 · Skeuomorphism
  // =====================================================================
  PiThemeSpec(
    id: 'skeuomorphic',
    num: 20,
    nameZh: '拟物硬件',
    nameEn: 'Skeuomorphism',
    dark: true,
    canvas: 0xFF3A2312,
    pane: 0xFF2E1B0E,
    paneAlt: 0xFF4D311B,
    card: 0xFF4A2E19,
    cardAlt: 0xFF1F1208,
    input: 0xFF2A1608,
    soft: 0xFF3D2211,
    text: 0xFFF5DEB3,
    text2: 0xFFC4A482,
    text3: 0xFF9C7B57,
    accent: 0xFFD4AF37,
    accentStrong: 0xFFB8942B,
    accentSoft: 0x26D4AF37,
    accentContrast: 0xFF2E1B0E,
    ok: 0xFF2FB684,
    warn: 0xFFFF8800,
    error: 0xFFD01414,
    errorSoft: 0x33D01414,
    border: 0xFF5C3A21,
    borderStrong: 0xFF784E2D,
    borderWidth: 2,
    radiusCard: 10,
    radiusBtn: 6,
    radiusInput: 8,
    radiusBubble: 10,
    radiusCode: 6,
    shadow: <PiShadowSpec>[
      PiShadowSpec(dx: 2, dy: 2, blur: 4, color: 0x2EFFFFFF, inset: true),
      PiShadowSpec(dx: -2, dy: -2, blur: 4, color: 0x99000000, inset: true),
      PiShadowSpec(dx: 0, dy: 8, blur: 20, color: 0xB3000000),
    ],
    shadowStrong: <PiShadowSpec>[
      PiShadowSpec(dx: 1, dy: 1, blur: 2, color: 0xE6FFFFFF, inset: true),
      PiShadowSpec(dx: -1, dy: -1, blur: 2, color: 0x80000000, inset: true),
      PiShadowSpec(dx: 0, dy: 4, blur: 8, color: 0x59000000),
    ],
    titleEmboss: true,
    motif: PiMotif.leather,
    motif2: PiMotif.gauge,
    codeBg: 0xFF1F1208,
    codeHead: 0xFF2A1608,
    inlineCode: 0xFFFFB700,
    syntax: PiSyntaxPreset.warmOnDark,
    alt1: 0xFFFF8800,
    alt2: 0xFFD01414,
    alt3: 0xFFF7F3E8,
    fontLabel: 'Helvetica Neue Medium / DIN 1451',
    sourceNote: '20 规格 §二（缝线皮革 + 拉丝金属 + VU 表头）',
  ),

  // =====================================================================
  // 21 · PiPoC（官方暖白；保留浅/深双变体）
  // =====================================================================
  PiThemeSpec(
    id: 'pipoc',
    num: 21,
    nameZh: 'PiPoC 暖白典雅',
    nameEn: 'PiPoC · Claude Editorial',
    official: true,
    brightnessVariants: true,
    dark: false,
    canvas: 0xFFFAF9F5,
    pane: 0xFFF0EEE6,
    paneAlt: 0xFFF3F1E9,
    card: 0xFFFFFFFF,
    cardAlt: 0xFFF0EEE6,
    input: 0xFFFFFFFF,
    soft: 0xFFEAE5D8,
    text: 0xFF1F1E1D,
    text2: 0xFF6B6862,
    text3: 0xFF98948B,
    accent: 0xFFD97757,
    accentStrong: 0xFFBC5639,
    accentSoft: 0xFFF6E9E2,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF4E7A54,
    warn: 0xFFA9742F,
    error: 0xFFA64B32,
    errorSoft: 0xFFFAEDE7,
    border: 0xFFE5E1D6,
    borderStrong: 0xFFD6D1C2,
    radiusCard: 12,
    radiusBtn: 8,
    radiusInput: 24,
    radiusBubble: 16,
    radiusCode: 10,
    shadow: <PiShadowSpec>[
      PiShadowSpec(dx: 0, dy: 1, blur: 3, color: 0x0D1F1E1D),
      PiShadowSpec(dx: 0, dy: 6, blur: 16, color: 0x0A1F1E1D),
    ],
    titleFont: PiFontRole.serif,
    codeBg: 0xFF262624,
    codeHead: 0xFF30302C,
    inlineCode: 0xFF8A4A2E,
    syntax: PiSyntaxPreset.warmOnDark,
    fontLabel: 'Noto Sans SC / Noto Serif SC / JetBrains Mono',
    sourceNote: '21 规格 §二（与仓库原生 warmLight 一致；按钮圆角按文档 8dp）',
  ),

  // =====================================================================
  // 22 · PiPoG（官方深灰；保留深/浅双变体）
  // =====================================================================
  PiThemeSpec(
    id: 'pipog',
    num: 22,
    nameZh: 'PiPoG 深灰极简',
    nameEn: 'PiPoG · OpenAI Monochrome',
    official: true,
    brightnessVariants: true,
    dark: true,
    canvas: 0xFF212121,
    pane: 0xFF171717,
    paneAlt: 0xFF1B1B1B,
    card: 0xFF1E1E1E,
    cardAlt: 0xFF2F2F2F,
    input: 0xFF303030,
    soft: 0xFF2A2A2A,
    text: 0xFFECECEC,
    text2: 0xFF9B9B9B,
    text3: 0xFF6E6E6E,
    accent: 0xFF2FB684,
    accentStrong: 0xFF2FB684,
    accentSoft: 0x1F10A37F,
    accentContrast: 0xFFFFFFFF,
    ok: 0xFF2FB684,
    warn: 0xFFE8B34B,
    error: 0xFFF0A9A0,
    errorSoft: 0xFF241717,
    border: 0xFF2E2E2E,
    borderStrong: 0xFF3A3A3A,
    radiusCard: 12,
    radiusBtn: 8,
    radiusInput: 26,
    radiusBubble: 18,
    radiusCode: 10,
    shadow: <PiShadowSpec>[PiShadowSpec(dx: 0, dy: 4, blur: 16, color: 0x66000000)],
    titleLetterSpacing: 0.2,
    codeBg: 0xFF0D0D0D,
    codeHead: 0xFF1A1A1A,
    inlineCode: 0xFFECECEC,
    syntax: PiSyntaxPreset.vsDark,
    fontLabel: 'Noto Sans SC / Roboto / JetBrains Mono',
    sourceNote: '22 规格 §二（与仓库原生 coolDark 一致；主按钮白底黑字由 btn/btnText 承担）',
  ),
];

/// 按 id 取规格；未知 id 返回 null。
PiThemeSpec? piThemeSpecById(String? id) {
  if (id == null || id.isEmpty) return null;
  for (final PiThemeSpec s in piThemeSpecs) {
    if (s.id == id) return s;
  }
  return null;
}

/// 默认主题 id：合并为单 App（2026-10-09 用户拍板）后固定为 21 PiPoC（暖白）。
/// 原「按 flavor 选 21/22」的逻辑随双 flavor 删除（`piDefaultThemeIdForFlavor` 已移除）。
const String piDefaultThemeId = 'pipoc';

/// 旧 `theme.style`（warm/cool）→ 新主题 id；无法识别返回 null。
String? piThemeIdFromLegacyStyle(String? style) => switch (style) {
      'warm' => 'pipoc',
      'cool' => 'pipog',
      _ => null,
    };

/// 主题 → 字体族覆盖（资产见 `app/pubspec.yaml` 与 `assets/fonts/OFL-*.txt`，来源 google/fonts / OFL）。
///
/// - `title` / `body` / `mono` 为 null 时回退到规格的字体角色默认族
///   （sans→NotoSansSC、serif→NotoSerifSC、mono→JetBrainsMono）；
/// - 新增的拉丁字体不含中文字形，UI 层 fallback 链会落到 Noto，见 theme.dart。
const Map<String, ({String? title, String? body, String? mono})> piThemeFonts =
    <String, ({String? title, String? body, String? mono})>{
  'bento': (title: 'PlusJakartaSans', body: 'PlusJakartaSans', mono: null),
  'swiss': (title: 'Inter', body: 'Inter', mono: null),
  'glass': (title: 'PlusJakartaSans', body: 'PlusJakartaSans', mono: null),
  'neubrutalism': (title: 'SpaceGrotesk', body: 'SpaceGrotesk', mono: null),
  'exaggerated': (title: 'Syne', body: 'Inter', mono: null),
  'flat': (title: 'Inter', body: 'Inter', mono: null),
  'dimensional': (title: 'PlusJakartaSans', body: 'PlusJakartaSans', mono: null),
  'softui': (title: 'PlusJakartaSans', body: 'PlusJakartaSans', mono: null),
  'oled': (title: 'SpaceGrotesk', body: 'SpaceGrotesk', mono: null),
  'hero': (title: 'Orbitron', body: 'PlusJakartaSans', mono: null),
  'feature': (title: 'Inter', body: 'Inter', mono: null),
  'story': (title: 'Newsreader', body: 'Newsreader', mono: null),
  'executive': (title: 'Cinzel', body: 'Manrope', mono: null),
  'dense': (title: 'JetBrainsMono', body: 'JetBrainsMono', mono: 'JetBrainsMono'),
  'organic': (title: 'Outfit', body: 'Outfit', mono: null),
  'memphis': (title: 'Righteous', body: 'SpaceGrotesk', mono: null),
  'vaporwave': (title: 'VT323', body: 'Inter', mono: 'VT323'),
  'aurora': (title: 'PlusJakartaSans', body: 'PlusJakartaSans', mono: null),
  'brutalism': (title: 'IBMPlexMono', body: 'IBMPlexMono', mono: 'IBMPlexMono'),
  'skeuomorphic': (title: 'Inter', body: 'Inter', mono: 'IBMPlexMono'),
  'pipoc': (title: null, body: null, mono: null),
  'pipog': (title: null, body: null, mono: null),
};
