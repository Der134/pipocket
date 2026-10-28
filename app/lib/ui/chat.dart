/// 聊天域组件（P3）：顶栏 / 统计条 / 命令条 / 输入区 / 思考 / 工具卡 / 错误卡 / 代码块。
library;

import 'dart:async';
import 'dart:convert' show base64Decode;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../chat_reducer.dart' show PiImagePart;
import '../error_attribution.dart';
import '../syntax_lexer.dart';
import '../theme.dart';
import 'primitives.dart';

/// 图片条（ISSUE-085 F5）：把 pi 的 `{type:"image",data,mimeType}` 块渲染成图。
///
/// 出现位置：① 工具结果的图片（`read` 读图片文件、MCP 图片资源、codemode `image()`）；
/// ② 消息内容里的图片块（用户附图被 pi 规范化进 content）；③ codemode 里 `models.generateImages()` 的结果。
///
/// **失败必须可见**（不静默）：超限（> [PiImagePart.maxRenderBytes]）不解码只说明；坏 base64/解码失败给错误行。
class PiImageStrip extends StatelessWidget {
  const PiImageStrip({super.key, required this.images, this.dense = false});

  final List<PiImagePart> images;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final img in images) ...[
          _one(context, t, img),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _one(BuildContext context, PiTokens t, PiImagePart img) {
    final kb = (img.approxBytes / 1024).toStringAsFixed(1);
    final mime = img.mime.isEmpty ? 'image' : img.mime;
    Widget body;
    if (img.tooLarge) {
      body = Text('图片过大（约 $kb KB > ${PiImagePart.maxRenderBytes ~/ (1024 * 1024)} MB），已跳过渲染以免占用内存。',
          style: piText(t, size: 11.5, color: t.errText, height: 1.4));
    } else {
      try {
        final bytes = base64Decode(img.data);
        body = ClipRRect(
          borderRadius: BorderRadius.circular(t.cardRadius),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: dense ? 200 : 280),
            child: Image.memory(
              bytes,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => _broken(t, mime, kb),
            ),
          ),
        );
      } catch (e) {
        body = _broken(t, mime, kb, detail: 'base64 解码失败：$e');
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: img.tooLarge ? null : () => _openFull(context, img, mime, kb),
          child: body,
        ),
        const SizedBox(height: 4),
        Text(
          '图片 · $mime · 约 $kb KB'
          '${img.note.isEmpty ? '' : ' · ${img.note}'}'
          '${img.tooLarge ? '' : '（点图放大）'}',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: piText(t, size: 10.5, mono: true, color: t.text3, height: 1.4),
        ),
      ],
    );
  }

  Widget _broken(PiTokens t, String mime, String kb, {String detail = ''}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: t.errBg,
          borderRadius: BorderRadius.circular(t.cardRadius),
          border: Border.all(color: t.border),
        ),
        child: Text('图片无法显示（$mime · 约 $kb KB）${detail.isEmpty ? '' : '\n$detail'}',
            style: piText(t, size: 11.5, color: t.errText, height: 1.4)),
      );

  void _openFull(BuildContext context, PiImagePart img, String mime, String kb) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final t = PiTokens.of(ctx);
        Widget content;
        try {
          content = InteractiveViewer(
            maxScale: 6,
            child: Image.memory(base64Decode(img.data),
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) =>
                    Text('图片无法显示（$mime · 约 $kb KB）', style: piText(t, size: 12, color: t.errText))),
          );
        } catch (_) {
          content = Text('图片无法显示（$mime · 约 $kb KB）',
              style: piText(t, size: 12, color: t.errText));
        }
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: content),
              const SizedBox(height: 8),
              Text('图片 · $mime · 约 $kb KB${img.note.isEmpty ? '' : ' · ${img.note}'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 11, mono: true, color: t.text3)),
            ]),
          ),
        );
      },
    );
  }
}


/// 语法 token → 主题色。
Color synColor(PiSyntax s, SynKind kind, Color fallback) {
  switch (kind) {
    case SynKind.keyword:
      return s.keyword;
    case SynKind.string:
      return s.string;
    case SynKind.fn:
      return s.fn;
    case SynKind.cls:
      return s.cls;
    case SynKind.num:
      return s.num;
    case SynKind.prop:
      return s.prop;
    case SynKind.comment:
      return s.comment;
    case SynKind.plain:
    case SynKind.punctuation:
      return fallback;
  }
}

/// 聊天区排版尺度（按断点四档）。
class PiMetrics {
  const PiMetrics({
    required this.bodySize,
    required this.bodyHeight,
    required this.codeSize,
    required this.codeHeight,
    required this.msgGap,
    required this.msgPadH,
    required this.msgPadV,
    required this.bubbleMax,
    required this.chipHeight,
    required this.chipFont,
    required this.topPadV,
    required this.inputMinH,
    required this.inputFont,
    required this.msgMaxWidth,
    required this.compact,
  });

  final double bodySize, bodyHeight, codeSize, codeHeight;
  final double msgGap, msgPadH, msgPadV, bubbleMax;
  final double chipHeight, chipFont, topPadV, inputMinH, inputFont, msgMaxWidth;
  final bool compact;

  static PiMetrics of(BuildContext context, {bool wideColumn = false}) {
    final size = MediaQuery.sizeOf(context);
    return from(resolveDensity(size.width, size.height), wideColumn: wideColumn);
  }

  static PiMetrics from(PiDensity d, {bool wideColumn = false}) {
    switch (d) {
      case PiDensity.phone:
        return const PiMetrics(
          bodySize: 14, bodyHeight: 1.65, codeSize: 11.5, codeHeight: 1.7,
          msgGap: 13, msgPadH: 14, msgPadV: 12, bubbleMax: .88,
          chipHeight: 23, chipFont: 10.5, topPadV: 8, inputMinH: 48,
          inputFont: 14, msgMaxWidth: 700, compact: false,
        );
      case PiDensity.phoneLandscape:
        return const PiMetrics(
          bodySize: 13.5, bodyHeight: 1.6, codeSize: 10.5, codeHeight: 1.65,
          msgGap: 10, msgPadH: 16, msgPadV: 10, bubbleMax: .70,
          chipHeight: 21, chipFont: 10, topPadV: 6, inputMinH: 42,
          inputFont: 13.5, msgMaxWidth: 640, compact: true,
        );
      case PiDensity.tablet:
        return const PiMetrics(
          bodySize: 14.5, bodyHeight: 1.7, codeSize: 12, codeHeight: 1.75,
          msgGap: 16, msgPadH: 24, msgPadV: 18, bubbleMax: .78,
          // 逐套比对（2026-10-08 第三轮，05 起）：稿 `*_tablet_wide_4pane.png` 的模型键
          // 实测高 **21dp**（原 25dp 偏大 19%）；键内字号保持 11.5（稿 ink ≈11dp，1.0 基线下吻合）。
          // 页头位置：稿首行 ink 起于 18dp、两行 ink 间距 16dp；真机实测 26.6 / 22.8
          // ⇒ topPadV 10→5 收敛。
          chipHeight: 21, chipFont: 11.5, topPadV: 5, inputMinH: 52,
          inputFont: 14.5, msgMaxWidth: 700, compact: false,
        );
      case PiDensity.wide:
        return const PiMetrics(
          bodySize: 14.5, bodyHeight: 1.7, codeSize: 12, codeHeight: 1.75,
          msgGap: 16, msgPadH: 24, msgPadV: 18, bubbleMax: .78,
          chipHeight: 21, chipFont: 11.5, topPadV: 5, inputMinH: 52,
          inputFont: 14.5, msgMaxWidth: 700, compact: false,
        );
    }
  }
}

/// 流式光标：7×14 方块闪烁。
class PiTypingCursor extends StatefulWidget {
  const PiTypingCursor({super.key});
  @override
  State<PiTypingCursor> createState() => _PiTypingCursorState();
}

class _PiTypingCursorState extends State<PiTypingCursor> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Container(
        width: 7,
        height: 14,
        margin: const EdgeInsets.only(left: 3, bottom: 2),
        color: (_c.value * 2).floor() % 2 == 0 ? t.accent : Colors.transparent,
      ),
    );
  }
}

/// 代码块：头部（语言 · N 行 | 复制）+ 内嵌深色/浅色代码区。
class PiCodeBlock extends StatelessWidget {
  const PiCodeBlock({super.key, required this.code, this.info = '', this.dense = false});

  final String code;
  final String info;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    // codeBg 可能是**彩色实底**（如 06 强调蓝 / 04·16 黄）：文字按 codeBg 亮度自适应，
    // 否则深底 + 深字不可读（与引擎日志 `_logSpan` 同一条规则）。
    final onDark = t.codeBg.computeLuminance() < 0.5;
    final codeInk = onDark ? Colors.white : t.text;
    final lang = normalizeLang(info);
    final lines = code.split('\n');
    final showLines = lines.length > 400 ? lines.sublist(0, 400) : lines;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: t.codeBg,
        borderRadius: BorderRadius.circular(t.codeRadius),
        border: Border.all(color: t.dark ? t.border : Colors.black.withValues(alpha: .08)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: t.codeHead,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
            child: Row(children: [
              Expanded(
                child: Text(
                  '${lang.isEmpty ? '代码' : _langLabel(lang)} · ${lines.length} 行',
                  style: piText(t, size: 10.5, mono: true, color: t.text3),
                ),
              ),
              PiTextAction(
                label: '复制',
                fontSize: 10.5,
                color: t.text3,
                onTap: () => _copy(context, code),
              ),
            ]),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.fromLTRB(14, dense ? 8 : 12, 14, dense ? 8 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final line in showLines)
                  Text.rich(
                    TextSpan(
                      children: [
                        for (final span in highlightLine(line, lang))
                          TextSpan(
                            text: span.text,
                            style: TextStyle(color: synColor(t.syntax, span.kind, codeInk)),
                          ),
                      ],
                    ),
                    style: piText(
                      t,
                      size: dense ? 10.5 : 12,
                      mono: true,
                      height: dense ? 1.65 : 1.75,
                      color: codeInk,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _langLabel(String lang) {
    const map = {
      'dart': 'Dart', 'kotlin': 'Kotlin', 'java': 'Java', 'javascript': 'JS',
      'typescript': 'TS', 'json': 'JSON', 'bash': 'Bash', 'python': 'Python',
      'yaml': 'YAML', 'xml': 'XML', 'html': 'HTML', 'sql': 'SQL', 'swift': 'Swift',
      'go': 'Go', 'rust': 'Rust', 'c': 'C', 'cpp': 'C++', 'css': 'CSS',
    };
    return map[lang] ?? lang;
  }

  static Future<void> _copy(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('已复制'), duration: Duration(seconds: 2)),
      );
    }
  }
}

/// 思考折叠：✦ + 文案 + chevron；展开显示分块正文。
class PiThinkingTile extends StatefulWidget {
  const PiThinkingTile({super.key, required this.text, this.seconds, this.dense = false});

  final String text;
  final String? seconds;
  final bool dense;

  @override
  State<PiThinkingTile> createState() => _PiThinkingTileState();
}

class _PiThinkingTileState extends State<PiThinkingTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    // 官方两套渲染图（`pipoc_tablet_wide_4pane.png` / `pipog_*`）：**思考过程是近黑代码块**
    // （主色 `#202020` 级别 = `codeBg`），标题用强调色，展开正文用浅灰等宽。
    final official = t.spec.id == 'pipoc' || t.spec.id == 'pipog';
    final blockBg = official ? t.codeBg : (t.dark ? null : t.bgSide);
    final labelColor = official ? t.accent : t.text2;
    final bodyColor = official ? const Color(0xFFC9C9C2) : t.text2;
    final label = '思考过程${widget.seconds == null ? '' : ' · ${widget.seconds}'}（${_expanded ? '已展开' : '已折叠'}）';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: t.dark ? 0 : 12, vertical: t.dark ? 3 : 7),
              decoration: blockBg == null
                  ? null
                  : BoxDecoration(color: blockBg, borderRadius: BorderRadius.circular(10)),
              child: Row(
                children: [
                  Text('✦', style: TextStyle(fontSize: 14, color: official ? labelColor : (t.dark ? t.text2 : t.accent))),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      style: piText(t, size: 13, color: official ? labelColor : t.text2),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? .5 : 0,
                    duration: const Duration(milliseconds: 250),
                    child: Icon(Icons.keyboard_arrow_down, size: 16, color: t.text3),
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: EdgeInsets.only(top: 8, left: t.dark ? 4 : 12, right: 8),
              child: Text(
                widget.text,
                style: piText(t, size: 12.5, height: 1.6, color: bodyColor),
              ),
            ),
        ],
      ),
    );
  }
}

/// 工具调用卡：头部 mono 名称 + 状态徽章；展开体 + 脚注。
class PiToolCallCard extends StatefulWidget {
  const PiToolCallCard({
    super.key,
    required this.toolName,
    required this.args,
    required this.output,
    this.images = const <PiImagePart>[],
    this.seconds,
    this.running = false,
    this.aborted = false,
    this.isError = false,
    this.dense = false,
    this.onStop,
  });

  final String toolName, args, output;

  /// 工具结果里的图片（ISSUE-085 F5；`read` 图片文件 / MCP 图片资源 / codemode `image()`）。
  final List<PiImagePart> images;
  final String? seconds;
  final bool running;
  final bool aborted;

  /// 工具回执是失败（`toolResult.isError` / `tool_execution_end.isError`）⇒ 徽标显示「执行失败 ✗」（ISSUE-087）。
  final bool isError;
  final bool dense;
  final VoidCallback? onStop;

  @override
  State<PiToolCallCard> createState() => _PiToolCallCardState();
}

class _PiToolCallCardState extends State<PiToolCallCard> {
  bool? _expandedOverride;
  DateTime? _startedAt;
  Timer? _timer;
  String _elapsed = '0.0s';

  bool get _expanded => _expandedOverride ?? widget.running;

  /// 设计稿（`00-MASTER-INDEX` §2.1 消息流）：MCP 工具卡形如 `⚡ [MCP] <server> · <tool>`。
  /// pi 的原始工具名是 `mcp__<server>__<tool>`，直接原样渲染不可读 ⇒ 这里拆开呈现。
  ({bool mcp, String server, String tool}) get _parsed {
    final n = widget.toolName;
    if (n.startsWith('mcp__')) {
      final rest = n.substring(5);
      final i = rest.indexOf('__');
      if (i > 0) {
        return (mcp: true, server: rest.substring(0, i), tool: rest.substring(i + 2));
      }
    }
    return (mcp: false, server: '', tool: n);
  }

  /// 折叠态结果摘要（设计稿：卡片正文给一行执行结果，完整输出仍可展开）。
  String? get _resultPreview {
    final lines = widget.output
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return null;
    final first = lines.first;
    return first.length > 120 ? '${first.substring(0, 120)}…' : first;
  }

  @override
  void initState() {
    super.initState();
    if (widget.running) _startTimer();
  }

  @override
  void didUpdateWidget(covariant PiToolCallCard old) {
    super.didUpdateWidget(old);
    if (widget.running && !old.running) _startTimer();
    if (!widget.running && old.running) {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _startTimer() {
    _startedAt = DateTime.now();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final d = DateTime.now().difference(_startedAt!);
      setState(() => _elapsed = '${d.inMilliseconds / 1000.0}'.length > 4
          ? '${(d.inMilliseconds / 1000).toStringAsFixed(1)}s'
          : '${d.inMilliseconds / 1000.0}s');
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    // 官方两套（21/22）：头部只放工具名，入参独立成**近黑条**（稿中工具卡解剖）。
    final official = t.spec.id == 'pipoc' || t.spec.id == 'pipog';
    final outLines = widget.output.isEmpty ? const <String>[] : widget.output.split('\n');
    final badge = _badge(t);
    final p = _parsed;
    // A26：工具卡此前不在无障碍语义树里（TalkBack 读不到「哪个工具在跑/是否已中止」）。
    final stateLabel = widget.aborted
        ? '已中止'
        : widget.running
            ? '运行中'
            : widget.isError
                ? '执行失败'
                : '执行成功';
    final toolLabel = p.mcp ? '${p.server} ${p.tool}' : widget.toolName;
    final semanticLabel = '工具 $toolLabel，$stateLabel'
        '${widget.seconds == null ? '' : '，耗时 ${widget.seconds}'}';
    final card = Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: t.bgRaised,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border),
        boxShadow: t.shadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: widget.onStop == null || !widget.running
                ? () => setState(() => _expandedOverride = !_expanded)
                : null,
            onLongPress: widget.running ? widget.onStop : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(children: [
                Icon(p.mcp ? Icons.bolt : Icons.terminal,
                    size: 15, color: p.mcp ? t.accent : t.text2),
                const SizedBox(width: 9),
                if (p.mcp) ...[
                  PiBadge(label: 'MCP', fg: t.accent, bg: t.accentSoft, mono: false),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    // 官方两套：头部只放工具名（入参改由下方黑色 `入参:` 条承载，避免重复）。
                    official
                        ? widget.toolName
                        : (p.mcp ? '${p.server} · ${p.tool}' : '${widget.toolName}  ·  ${widget.args}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: piText(t, size: widget.dense ? 11.5 : 12.5, mono: true, color: t.text),
                  ),
                ),
                const SizedBox(width: 8),
                badge,
              ]),
            ),
          ),
          // 设计稿（`*_tablet_wide_4pane.png`）：工具卡正文先给「入参:」一行（等宽），
          // 再给执行结果。**入参行底色 = `codeBg`**（稿 8 套审计：06 `#1E88E5` / 07 `#2563EB` /
          // 08 `#D7E3FC` / 09 `#000000` / 21 `#262624` **逐字节 = 各套 codeBg**，05/12 Δ5–7）——
          // 原来只有官方两套上色，非官方主题留空 ⇒ 与稿的实底条不符（用户 2026-10-09 决策：先按稿实现）。
          // 手机竖屏（`*_phone_portrait_chat.png`）只有名称 + 状态徽标。
          if ((p.mcp || official) && widget.args.isNotEmpty && widget.args != '{}') ...[
            Container(height: 1, color: t.border),
            Container(
              width: double.infinity,
              color: t.codeBg,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              child: Text('入参: ${widget.args}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t,
                      size: 11,
                      mono: true,
                      // 彩色实底（06 强调蓝 / 16 黄）⇒ 按 codeBg 亮度自适应（F-20 同规则）。
                      color: t.codeBg.computeLuminance() < 0.5
                          ? const Color(0xFFD9D9D2)
                          : t.text2,
                      height: 1.45)),
            ),
          ],
          // 折叠态结果摘要（设计稿 §2.1：工具卡正文带一行执行结果）。
          if (!_expanded && _resultPreview != null) ...[
            Container(height: 1, color: t.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              child: Text(_resultPreview!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 11.5, color: t.text2)),
            ),
          ],
          if (_expanded && outLines.isNotEmpty) ...[
            Container(height: 1, color: t.border),
            Container(
              color: t.codeBg,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final line in outLines.take(200)) _toolLine(t, line),
                  if (outLines.length > 200)
                    Text('…（仅预览前 200 行）',
                        style: piText(t, size: 10.5, mono: true, color: t.text3)),
                ],
              ),
            ),
          ],
          // ISSUE-085（F5）：工具结果里的图片 —— **折叠态也显示**（否则「只有图片没有文本」的结果
          // 在卡片上看起来像空输出，等于静默丢失）。
          if (widget.images.isNotEmpty) ...[
            Container(height: 1, color: t.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              child: PiImageStrip(images: widget.images, dense: widget.dense),
            ),
          ],
          if (outLines.isNotEmpty) ...[
            Container(height: 1, color: t.border),
            InkWell(
              onTap: () => setState(() => _expandedOverride = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                child: Row(children: [
                  Text(
                    _expanded ? '收起输出' : '展开完整输出（${outLines.length} 行）',
                    style: piText(t, size: 11.5, color: t.text3),
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: _expanded ? .5 : 0,
                    duration: const Duration(milliseconds: 250),
                    child: Icon(Icons.keyboard_arrow_down, size: 13, color: t.text3),
                  ),
                ]),
              ),
            ),
          ],
        ],
      ),
    );
    return Semantics(
      container: true,
      label: semanticLabel,
      child: card,
    );
  }

  Widget _toolLine(PiTokens t, String line) {
    // 展开态输出块用 codeBg 实底（可能是 06 的强调蓝）⇒ 文字按亮度自适应。
    final onDark = t.codeBg.computeLuminance() < 0.5;
    final base = onDark ? Colors.white : t.text2;
    final dim = onDark ? Colors.white70 : t.text3;
    final style = piText(t, size: widget.dense ? 10.5 : 11.5, mono: true, height: 1.75, color: base);
    final re = RegExp(r'^\$|\b(ok|OK)\b|\b(error|Error|ERROR|failed|Failed)\b');
    final spans = <TextSpan>[];
    var cursor = 0;
    for (final m in re.allMatches(line)) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: line.substring(cursor, m.start), style: style));
      }
      final txt = m.group(0)!;
      final isOk = txt.toLowerCase() == 'ok';
      spans.add(TextSpan(
        text: txt,
        style: style.copyWith(
          color: txt == r'$' ? dim : (isOk ? t.ok : t.errText),
          fontWeight: FontWeight.w600,
        ),
      ));
      cursor = m.end;
    }
    if (cursor < line.length) {
      spans.add(TextSpan(text: line.substring(cursor), style: style));
    }
    return Text.rich(TextSpan(children: spans), style: style);
  }

  Widget _badge(PiTokens t) {
    if (widget.aborted) {
      return PiBadge(label: '已中止', fg: t.text3, mono: false);
    }
    if (widget.running) {
      return PiBadge(
        label: '运行中 · ${widget.seconds ?? _elapsed}',
        fg: t.warn,
        bg: t.warnSoft,
        mono: false,
      );
    }
    // ISSUE-087：`isError` 必须显式渲染 —— 此前**从不读** `ChatBlock.isError`，
    // 于是「Tool … not found」这类失败回执也顶着绿色「执行成功」（真机实测，2026-10-10）。
    if (widget.isError) {
      final secs = widget.seconds ?? _elapsed;
      return PiBadge(
          label: widget.dense ? '$secs ✗' : '执行失败 · $secs ✗',
          fg: t.errText,
          bg: t.errBg,
          mono: false);
    }
    // 设计稿 §2.1：成功徽标为「耗时 ✓」（手机竖屏 `1.7s ✓`；平板四栏 `执行成功 · 1.7s ✓`）。
    // 2026-10-10 稿实测：徽标底色 = **该套强调实底 + 对比字**（19 `#0000FF` / 21 `#D97757` /
    // 06 `#1E88E5` / 01 `#1E56D0` 4/4 命中 `accent`）⇒ 用 `brandBg/brandFg`（PiPoG = 白底黑字）。
    final secs = widget.seconds ?? _elapsed;
    return PiBadge(
        label: widget.dense ? '$secs ✓' : '执行成功 · $secs ✓',
        fg: t.brandFg,
        bg: t.brandBg);
  }
}

/// 错误卡：归因标题 + 解释 + 动作链接。
class PiErrorCard extends StatelessWidget {
  const PiErrorCard({
    super.key,
    required this.text,
    this.maxRetries,
    this.onRoute,
    this.dense = false,
  });

  final String text;
  final int? maxRetries;
  final void Function(ErrorRoute route)? onRoute;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final info = piErrorInfo(text, maxRetries: maxRetries);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: t.errBg,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.errBorder),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.warning_amber_rounded, size: 15, color: t.errText),
        const SizedBox(width: 9),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(info.title, style: piText(t, size: 12.5, weight: FontWeight.w600, color: t.errText)),
            if (info.detail != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(info.detail!, style: piText(t, size: 11.5, height: 1.5, color: t.errBody)),
              ),
            if (info.route != ErrorRoute.none && info.actionLabel != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: PiTextAction(
                  label: info.actionLabel!,
                  color: t.errText,
                  underline: true,
                  onTap: () => onRoute?.call(info.route),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// 用量统计条已移除（设计主索引 §2：指标并入聊天页两行标头第 2 行）。
class PiCommandItem {
  const PiCommandItem({
    required this.name,
    required this.desc,
    this.local = false,
    this.insert,
  });
  final String name, desc;
  final bool local;

  /// 选中后写入输入框的文本（缺省为 `name `）。
  final String? insert;
}

/// / 命令补全条（常驻形态；聚焦 / 时由页面控制显隐）。
class PiCommandStrip extends StatelessWidget {
  const PiCommandStrip({
    super.key,
    required this.commands,
    this.selectedIndex = -1,
    this.onPick,
    this.onHover,
    this.dense = false,
  });

  final List<PiCommandItem> commands;
  final int selectedIndex;
  final void Function(int index)? onPick;
  final void Function(int index)? onHover;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    if (commands.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: EdgeInsets.symmetric(horizontal: dense ? 14 : 20, vertical: 8),
      padding: EdgeInsets.symmetric(horizontal: 11, vertical: dense ? 5 : 7),
      decoration: BoxDecoration(
        color: t.floatBg,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border),
        boxShadow: t.shadow,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(children: [
          Text('/ 命令', style: piText(t, size: 11, mono: true, color: t.text3)),
          const SizedBox(width: 10),
          for (var i = 0; i < commands.length; i++) ...[
            _chip(context, t, commands[i], i),
            const SizedBox(width: 7),
          ],
        ]),
      ),
    );
  }

  Widget _chip(BuildContext context, PiTokens t, PiCommandItem c, int index) {
    final selected = index == selectedIndex;
    return MouseRegion(
      onEnter: (_) => onHover?.call(index),
      child: GestureDetector(
        onTap: () => onPick?.call(index),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: dense ? 2 : 3),
          decoration: BoxDecoration(
            color: selected ? t.bgSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: selected ? t.borderStrong : t.border),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(
              c.name,
              style: piText(
                t,
                size: dense ? 10 : 11,
                mono: true,
                weight: FontWeight.w600,
                color: t.emphasisText,
              ),
            ),
            const SizedBox(width: 5),
            Text(c.desc, style: piText(t, size: dense ? 10 : 11, mono: true, color: t.text3)),
            if (c.local) ...[
              const SizedBox(width: 5),
              Text('零费用', style: piText(t, size: dense ? 9 : 9.5, mono: true, color: t.ok)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// 输入区：附件 + 输入 + 发送/停止同位替换。
class PiComposer extends StatelessWidget {
  const PiComposer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSend,
    required this.onStop,
    required this.streaming,
    required this.onAttach,
    this.stopSemanticLabel = '停止生成',
    this.hint = '输入消息，或继续输入命令名…',
    this.dense = false,
    this.enabled = true,
    this.hintLine,
    this.statsBar,
    this.canSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;
  final VoidCallback onStop;
  final bool streaming;

  /// 停止键的语义标签（A7 无障碍）：压缩中是「停止压缩」，流式生成中是「停止生成」。
  final String stopSemanticLabel;
  final VoidCallback onAttach;
  final String hint;
  final bool dense, enabled;
  final String? hintLine;

  /// 底栏状态条（会话统计；ISSUE-090）。与 [hintLine] **同一行**：左＝状态条，右＝提示。
  /// 由页面构建（含点击开统计面板），本组件只负责排版。
  final Widget? statsBar;

  /// 外部传入的发送可用态（页面在输入变化时 setState）；缺省按当前文本推断。
  final bool? canSend;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final sendable = canSend ?? controller.text.trim().isNotEmpty;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        // 手机（dense）稿 `pipoc_phone_portrait_chat.png` 的 composer pill 外高 = **37 dp**
        // （逐行扫描：填充 `#FFFFFF` / 边 `#E5E1D6`，y 716..753）；内容高由 32 dp 圆形按钮决定
        // ⇒ padding 2.5、minHeight 32 ⇒ 32+5 = **37 dp**（真机原为 42+10 = 52 dp，Δ15）。
        constraints: BoxConstraints(minHeight: dense ? 32 : 48),
        padding: EdgeInsets.all(dense ? 2.5 : 8),
        decoration: BoxDecoration(
          // 稿 12 套审计（`*_tablet_wide_4pane.png` 输入行底）：该 pill 底色 **canvas Δ0 于 7 套**
          // （07/09/12/16/19/21/22）、`input` Δ0–3 于 3 套（05/06/14）、`card` 1 套（08）
          // ⇒ 按用户 2026-10-09 决策**按多数派**改用画布色（原 `bgInput`）；
          // 套级覆盖（05 稿白 `#FFFFFF` / 17 稿紫 `#41144B`）用 `spec.pillBg`，null ⇒ 画布色。
          color: t.spec.pillBg == null ? t.bg : Color(t.spec.pillBg!),
          borderRadius: BorderRadius.circular(t.radiusInput),
          border: Border.all(color: t.border),
          boxShadow: t.shadow,
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          _circleButton(
            t,
            icon: Icons.add,
            onTap: enabled ? onAttach : null,
            size: dense ? 32 : 36,
            semanticLabel: '添加附件',
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              enabled: enabled,
              maxLines: 1,
              // ISSUE-063：流式中发送钮同位替换为「停止」，steer/followUp 的入口
              // 只能用键盘发送键/回车触发（v1 行为，v2 重构时丢过一次）。
              textInputAction: TextInputAction.send,
              onSubmitted: (_) {
                if (sendable && enabled) onSend();
              },
              style: piText(t, size: dense ? 13.5 : 14.5, color: t.text),
              cursorColor: t.accent,
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: dense ? 6 : 10),
                hintText: hint,
                hintStyle: piText(t, size: dense ? 13 : 14, color: t.text3),
              ),
            ),
          ),
          const SizedBox(width: 6),
          streaming
              ? _circleButton(t,
                  icon: Icons.stop_rounded,
                  onTap: onStop,
                  size: dense ? 32 : 36,
                  danger: true,
                  semanticLabel: stopSemanticLabel)
              : _circleButton(
                  t,
                  icon: Icons.arrow_upward,
                  onTap: sendable && enabled ? onSend : null,
                  size: dense ? 32 : 36,
                  primary: true,
                  semanticLabel: '发送',
                ),
        ]),
      ),
      // ISSUE-090：底栏状态条（会话统计）与提示行**同一行** —— 左＝可点统计条，右＝提示（窄屏省略提示）。
      if (statsBar != null)
        Padding(
          padding: EdgeInsets.only(top: dense ? 5 : 7),
          child: Row(children: [
            statsBar!,
            if (!dense && hintLine != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hintLine!,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: piText(t, size: 10.5, color: t.text3),
                ),
              ),
            ],
          ]),
        )
      else if (hintLine != null && !dense)
        Padding(
          padding: const EdgeInsets.only(top: 7),
          child: Text(
            hintLine!,
            textAlign: TextAlign.center,
            style: piText(t, size: 10.5, color: t.text3),
          ),
        ),
    ]);
  }

  Widget _circleButton(
    PiTokens t, {
    required IconData icon,
    VoidCallback? onTap,
    required double size,
    bool primary = false,
    bool danger = false,
    String? semanticLabel,
  }) {
    // 中性圆钮（输入区「＋」附件键）底色 = **画布色**：稿 9 套审计（05–08/12/16/17/21/22）该圆为
    // 中性面 —— canvas Δ0 于 07/12/16/21/22、card Δ0 于 05/08，**从不是 accent-soft**；
    // 原用 `bgSoft` ⇒ 08 渲染成粉色圆（#FDE2E4），与稿的 #EDF1F7 不符（F-25）。
    final bg = primary ? t.btn : (danger ? t.errText.withValues(alpha: .12) : t.bg);
    final fg = primary ? t.btnText : (danger ? t.errText : t.text2);
    // A7 全补（2026-10-10）：圆钮只有图标、语义树里是**无标签可点节点** ⇒ 补 `Semantics(label:)`
    // 让 TalkBack 能读出用途（真机审计：聊天页「＋」附件键曾是全 App 唯一完全无标签的可点控件）。
    final btn = Material(
      color: onTap == null ? bg.withValues(alpha: .5) : bg,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * .47, color: fg),
        ),
      ),
    );
    if (semanticLabel == null) return btn;
    return Semantics(label: semanticLabel, button: true, enabled: onTap != null, child: btn);
  }
}

/// 聊天顶栏：两行结构（第 1 行标题 + 操作；第 2 行模型/思考 + 会话指标）。
class PiChatTopBar extends StatelessWidget {
  const PiChatTopBar({
    super.key,
    required this.title,
    this.cwd,
    required this.modelLabel,
    this.modelOnline = true,
    required this.thinkingLabel,
    this.onModelTap,
    this.onThinkingTap,
    this.onCopyLast,
    this.onMenu,
    this.menuAnchorKey,
    this.busy = false,
    this.countText,
    this.costText,
    this.contextText,
    this.teamCount,
    this.onTeam,
    this.chipsMetrics = false,
    this.metricsOneLine = false,
    this.shortMetricLabels = false,
    this.modelMaxWidth,
    this.onContextTap,
    this.onCostTap,
    this.contextChipKey,
    this.costChipKey,
  });

  final String title;
  final String? cwd;
  final String modelLabel;
  final bool modelOnline;
  final String thinkingLabel;
  final VoidCallback? onModelTap;
  final VoidCallback? onThinkingTap;
  final VoidCallback? onCopyLast;
  final VoidCallback? onMenu;

  /// ISSUE-064：「更多」按钮的锚点 key——菜单要贴着按钮弹，不能按整窗定位。
  final Key? menuAnchorKey;
  final bool busy;

  /// 第 2 行右侧指标（上下文比例 / 花费 / 会话条数；来源与旧统计条同源）。
  /// 顺序与字形严格对齐设计稿（`00-MASTER-INDEX` §2.1 第 2 行：`0% · $0 · 0 条`）。
  final String? countText;
  final String? costText;
  final String? contextText;

  /// 设计稿 §2.1 第 1 行：`👥 智能体团队 (N)` 交互按键（N = 协作角色数，数据真实）。
  final int? teamCount;
  final VoidCallback? onTeam;

  /// 平板四栏把第 2 行指标渲染为**带标签胶囊**（`上下文 0% · $0.00 · 0 条`）；
  /// 手机竖屏保持纯文本（设计稿两种视口写法不同）。
  final bool chipsMetrics;

  /// 用户要求（2026-10-08）：**模型键 / 思考档位 / 上下文 / 金额 / 条数必须在同一行**——
  /// 为 true 时三个指标一律渲染为紧凑胶囊（短标签），且绝不换行（超宽逐个省略）。
  final bool metricsOneLine;

  /// 模型键最大宽度（用户要求「限制 AI 模型更换按钮长度」，避免把同行其余四项挤下去）。
  final double? modelMaxWidth;

  /// 窄屏短标签（手机 360dp）：上下文键只写 `0%`（不写「上下文」前缀）；其余已是短形式。
  final bool shortMetricLabels;

  /// 点上下文/金额胶囊 → 弹出完整统计气泡（真实数据，见 chat_page `_showStatsBubble`）。
  final VoidCallback? onContextTap;
  final VoidCallback? onCostTap;
  final Key? contextChipKey;
  final Key? costChipKey;

  @override
  Widget build(BuildContext context) {
    final t = PiTokens.of(context);
    final metrics = PiMetrics.of(context);    // ISSUE-063：模型 chip 弹性收缩——长模型名先省略，绝不推挤思考 chip 与右侧按钮。
    final chips = Row(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: PiChip(
          label: modelLabel,
          height: metrics.chipHeight,
          fontSize: metrics.chipFont,
          maxWidth: modelMaxWidth ?? 240,
          onTap: onModelTap,
          // 设计稿 `pipoc_tablet_wide_4pane.png` 第 2 行：模型键 = **强调色实底 + 白字**
          // （用户实测指正：模型键底色应为当前主题的深色）。
          // 2026-10-10 稿实测：22 PiPoG 暗变体的模型键是**白底黑字**（`#FFFFFF`，占该框 62%）
          // 而实现用了强调绿 ⇒ 改用 `brandBg/brandFg`（PiPoG 白底黑字，其余主题取值不变）。
          bg: t.brandBg,
          fg: t.brandFg,
          leading: PiStatusDot(
            color: modelOnline ? t.brandFg : t.text3,
            size: 6,
            pulse: busy && modelOnline,
          ),
          trailing: shortMetricLabels
              ? null
              : Icon(Icons.expand_more, size: 13, color: t.brandFg),
        ),
      ),
      const SizedBox(width: 7),
      PiChip(
        label: thinkingLabel,
        height: metrics.chipHeight,
        fontSize: metrics.chipFont,
        onTap: onThinkingTap,
        // 思考档位键 = 主题暖色实底 + 深色字（稿中 `思考关` 即 accentSoft 底 + 深字）；
        // 22 PiPoG 暗变体的稿为中性 `#383838`（单色设计）⇒ 走 `chipBg`。
        bg: t.chipBg,
        fg: t.emphasisText,
        // 窄屏省掉下拉箭头（每个约 18dp），保证五项同行且标签都看得见。
        trailing: shortMetricLabels
            ? null
            : Icon(Icons.expand_more, size: 13, color: t.emphasisText),
      ),
    ]);

    Widget titleBlock = Row(children: [
      Flexible(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: piTitle(t,
              // ⚠️ 口径（2026-10-08 复核）：本机系统 `font_scale = 1.25` 会把所有文字放大 25%，
              // 与设计稿（按 1.0 出图）不可比；**比对基线统一为 font_scale 1.0**。
              // 稿页头会话名 ink 16.0dp ⇒ 字号 ≈ 16.0/0.89 ≈ 18dp，原 16.5dp 正确（曾误改 14.5 已回退）。
              size: metrics.compact ? 13.5 : 16.5,
              weight: FontWeight.w700,
              color: t.text,
              applyScale: false),
        ),
      ),
      // 设计稿第 1 行左侧：会话名 + 工作区路径（手机窄屏同样保留，仅缩字号/限宽）。
      if (cwd != null && cwd!.isNotEmpty) ...[
        const SizedBox(width: 8),
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: metrics.compact ? 120 : 230),
            child: Text(
              cwd!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: piText(t, size: metrics.compact ? 9 : 10.5, mono: true, color: t.text3),
            ),
          ),
        ),
      ],
    ]);

    // 设计稿第 1 行右侧（从最右到左）：⋮ 更多 ← 📄 复制 ← 👥 智能体团队 (N)。
    // 团队键 = 浅底描边胶囊 + 强调色方块计数徽标（设计稿 `pipoc_tablet_wide_4pane.png`）。
    final actions = Row(mainAxisSize: MainAxisSize.min, children: [
      if (onTeam != null) ...[
        _teamPill(t, metrics),
        const SizedBox(width: 6),
      ],
      PiIconButton(
        icon: Icons.file_copy_outlined,
        tooltip: '复制最后回复',
        onTap: onCopyLast,
        size: metrics.compact ? 28 : 32,
        iconSize: 16,
        // 稿中复制图标是**强调色**（不是灰色）。
        color: t.accent,
      ),
      PiIconButton(
        key: menuAnchorKey,
        icon: Icons.more_vert,
        tooltip: '更多',
        onTap: onMenu,
        size: metrics.compact ? 28 : 32,
        iconSize: 16,
      ),
    ]);

    // 设计稿顺序：上下文比例 → 花费 → 条数（`0% · $0 · 0 条`）。
    final String metricText = <String>[
      ?contextText,
      ?costText,
      ?countText,
    ].join(' · ');

    // 平板四栏（设计稿 `*_tablet_wide_4pane.png`）：三个指标是**带标签的胶囊**；
    // 手机竖屏（`*_phone_portrait_chat.png`）则是 `0% · $0 · 0 条` 纯文本。
    final metricChips = <Widget>[
      if (contextText != null)
        PiChip(
            key: contextChipKey,
            label: shortMetricLabels ? contextText! : '上下文 $contextText',
            height: metricsOneLine ? 22 : metrics.chipHeight,
            fontSize: metricsOneLine ? 10.5 : metrics.chipFont,
            mono: metricsOneLine,
            onTap: onContextTap,
            bg: t.chipBg,
            fg: t.emphasisText),
      if (costText != null)
        PiChip(
            key: costChipKey,
            label: costText!,
            height: metricsOneLine ? 22 : metrics.chipHeight,
            fontSize: metricsOneLine ? 10.5 : metrics.chipFont,
            mono: true,
            onTap: onCostTap,
            bg: t.chipBg,
            fg: t.emphasisText),
      if (countText != null)
        PiChip(
            label: countText!,
            height: metricsOneLine ? 22 : metrics.chipHeight,
            fontSize: metricsOneLine ? 10.5 : metrics.chipFont,
            bg: t.chipBg,
            fg: t.emphasisText),
    ];

    return Container(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: t.border))),
      // 页头左右内边距：稿实测**左 ≈16dp / 右 ≈10dp**（模型键左端 361dp、指标右端 965dp，
      // 聊天栏 345..975dp）；用 msgPadH(24) 会让三项指标离右框 22dp（稿 10dp）——用户
      // 2026-10-08 指正「上下文/金额/条数应紧贴右框」⇒ 页头单独收到 14dp。
      padding: EdgeInsets.fromLTRB(metrics.msgPadH - 10, metrics.topPadV,
          metrics.msgPadH - 10, metrics.topPadV),
      // 竖屏/平板（原型 A/B 版）：第 1 行标题 + 操作，第 2 行 chips + 指标。
      // 横屏 compact（规格 §5）：标题 + chips + 按钮同行，chips 仍受限可收缩。
      child: metrics.compact
          ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(
                child: Row(children: [
                  Expanded(child: titleBlock),
                  const SizedBox(width: 12),
                  Flexible(child: chips),
                ]),
              ),
              actions,
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: titleBlock),
                const SizedBox(width: 8),
                actions,
              ]),
              // 两行间距：稿 ink 间距 16dp，真机原 7dp 间距实测 22.8dp ⇒ 收到 3dp。
              const SizedBox(height: 3),
              Row(children: [
                // 一行化时两组**等分**（原先 2:3 会让模型键只剩 66dp 被截断，而中间白空 58dp）。
                // 逐套比对（05 起）：稿的模型键是**完整** `● deepseek · deepseek-v4-pro ▾`（≈200dp），
                // 3:3 等分只给 chips 组 ≈287dp，扣掉思考键 85dp 后模型键只剩 ≈202dp ⇒ 仍省略。
                // 改为 chips 4 : 指标 3（平板 4 栏实测：chips ≈328dp，模型键 220dp 可容全文）。
                // 两组都用 **Expanded（tight）**：只要有一组是 Flexible(loose) 且内容窄于分到的份额，
                // 余量就会留在行**最右端**（mainAxisAlignment.start），后一组永远贴不到右框。
                // 真机实测：Flexible(loose) 时胶囊组右缘距聊天框右框 57dp，改 tight 后 = 14dp（= 页头右内边距）。
                Expanded(flex: metricsOneLine ? 4 : 3, child: chips),
                if (chipsMetrics && metricChips.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    flex: metricsOneLine ? 3 : 2,
                    // 用户要求（2026-10-09）：三项指标**贴紧聊天框最右侧**、按序排列。
                    // 原来直接给 Row(mainAxisSize.min)/Text/Wrap：flex 分到的余量大于内容宽度时，
                    // 内容停在**分配盒左侧** ⇒ 真机实测胶囊组右缘距聊天框右框 **119dp**（稿仅 ≈10–25dp）。
                    // ⇒ 统一用 Align(centerRight) 铺满分配盒并右对齐（不依赖内层组件自身的尺寸行为）。
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: shortMetricLabels
                        ? Text(
                            [contextText, costText, countText].whereType<String>().join(' · '),
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: piText(t, size: 11, mono: true, color: t.text2),
                          )
                        : metricsOneLine
                        // 用户要求：一行放下全部五项；超宽时**逐个省略**而不是换行。
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // 不用逐键 Flexible：等分会把每个键压到 1/3 宽（`$0.00` 会变成 `$0.…`）。
                              // 整组已 `Flexible(flex:3)`，实测总宽足够，保持各自固有宽度即可。
                              for (final c in metricChips) ...[
                                c,
                                const SizedBox(width: 5),
                              ],
                            ],
                          )
                        : Wrap(
                            alignment: WrapAlignment.end,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            runSpacing: 4,
                            children: metricChips,
                          ),
                    ),
                  ),
                ] else if (metricText.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: Text(
                      metricText,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: piText(t, size: 10.5, mono: true, color: t.text3),
                    ),
                  ),
                ],
              ]),
            ]),
    );
  }

  /// 设计稿 `pipoc_tablet_wide_4pane.png` 第 1 行右侧：`👥 智能体团队 [3]` —— 浅底描边胶囊，
  /// 计数是**强调色实底圆角方块**（不是纯文本）。
  Widget _teamPill(PiTokens t, PiMetrics metrics) {
    final compact = metrics.compact;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTeam,
      child: Container(
        height: compact ? 26 : 30,
        padding: EdgeInsets.fromLTRB(compact ? 7 : 9, 0, compact ? 3 : 4, 0),
        decoration: BoxDecoration(
          color: t.bgPanel,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: t.border),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.groups_outlined, size: compact ? 12 : 14, color: t.text2),
          SizedBox(width: compact ? 4 : 5),
          Text(shortMetricLabels ? '团队' : '智能体团队',
              style: piText(t,
                  size: compact ? 11 : 12.5, weight: FontWeight.w600, color: t.text)),
          SizedBox(width: compact ? 4 : 5),
          Container(
            width: compact ? 16 : 18,
            height: compact ? 16 : 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: t.accent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text('${teamCount ?? 0}',
                style: piText(t,
                    size: compact ? 10 : 11, weight: FontWeight.w800, color: t.btnText)),
          ),
        ]),
      ),
    );
  }
}
