/// 渲染层第一期（Flutter 侧）：把 parseMarkdown 的结果画成气泡内容。
/// 每个块独立 SelectableText.rich —— 复制/框选能力与纯文本时代持平（ISSUE-057 语义不变）。
library;

import 'package:flutter/material.dart';
import 'package:flutter_mermaid/flutter_mermaid.dart';

import 'latex_render.dart';
import 'markdown_render.dart';
import 'mindmap_render.dart';
import 'mindmap_view.dart';

/// 助手正文的 markdown 视图。base 为正文基准样式（沿用聊天页字号/行高/颜色）。
class MarkdownView extends StatelessWidget {
  const MarkdownView({super.key, required this.source, required this.base});
  final String source;
  final TextStyle base;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final blocks = parseMarkdown(source);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final b in blocks)
          switch (b.kind) {
            MdKind.heading => Padding(
                padding: EdgeInsets.only(top: b.level <= 2 ? 10 : 6, bottom: 2),
                child: SelectableText.rich(
                  TextSpan(text: b.text, style: TextStyle(
                      fontSize: switch (b.level) {
                        1 => base.fontSize! * 1.35,
                        2 => base.fontSize! * 1.2,
                        3 => base.fontSize! * 1.1,
                        _ => base.fontSize,
                      },
                      fontWeight: FontWeight.w700,
                      height: 1.5)),
                  style: base,
                ),
              ),
            MdKind.code => _code(cs, b, base),
            MdKind.math => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: SelectableText(
                    renderLatex(b.text) ?? '\$\$${b.text}\$\$',
                    textAlign: TextAlign.center,
                    style: base.copyWith(fontStyle: FontStyle.italic)),
              ),
            MdKind.quote => Container(
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.only(left: 10),
                decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: cs.outlineVariant, width: 3))),
                child: SelectableText.rich(
                    _inline(b.text, base.copyWith(color: base.color?.withValues(alpha: .75))),
                    style: base.copyWith(color: base.color?.withValues(alpha: .75))),
              ),
            MdKind.list => Padding(
                padding: const EdgeInsets.only(left: 4, top: 1, bottom: 1),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.text.contains(RegExp(r'^\d+\. ')) ? '' : '•  ', style: base),
                    Expanded(
                        child: SelectableText.rich(
                            _inline(b.text.replaceFirst(RegExp(r'^\d+\. '), ''), base),
                            style: base)),
                  ],
                ),
              ),
            MdKind.para => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: SelectableText.rich(_inline(b.text, base), style: base),
              ),
          },
      ],
    );
  }

  /// 围栏代码块的出图路由（渲染层二/三期，全客户端零 token）：
  /// mermaid → flutter_mermaid 矢量图；mindmap → 自绘横向树；其余/解析失败 → 代码块。
  static Widget _code(ColorScheme cs, MdBlock b, TextStyle base) {
    final info = b.info.toLowerCase().trim();
    // mindmap 先判：flutter_mermaid 不支持该图型，且模型常把它写进 ```mermaid 围栏。
    if (info == 'mindmap' ||
        (info == 'mermaid' && b.text.trimLeft().startsWith('mindmap'))) {
      final tree = parseMindmap(b.text);
      if (tree != null) return MindMapView(root: tree, base: base);
    }
    if (info == 'mermaid') {
      return MermaidDiagram(
        code: b.text,
        errorBuilder: (context, error) => _codeBlock(cs, b.text, base),
      );
    }
    return _codeBlock(cs, b.text, base);
  }

  /// 围栏代码块（含 mermaid 解析失败的回退形态）。
  static Widget _codeBlock(ColorScheme cs, String text, TextStyle base) => Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SelectableText(
            text,
            style: base.copyWith(
                fontFamily: 'monospace',
                fontSize: (base.fontSize ?? 14) - 1,
                height: 1.5),
          ),
        ),
      );

  static TextSpan _inline(String s, TextStyle base) {
    if (!hasInlineMarkup(s)) return TextSpan(text: s, style: base);
    return TextSpan(
      style: base,
      children: [
        for (final seg in parseInline(s))
          switch (seg.kind) {
            InlineKind.bold =>
              TextSpan(text: seg.text, style: const TextStyle(fontWeight: FontWeight.w700)),
            InlineKind.italic =>
              TextSpan(text: seg.text, style: const TextStyle(fontStyle: FontStyle.italic)),
            InlineKind.boldItalic => TextSpan(text: seg.text,
                style: const TextStyle(fontWeight: FontWeight.w700, fontStyle: FontStyle.italic)),
            InlineKind.code => TextSpan(
                text: seg.text,
                style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: base.fontSize! - 1,
                    backgroundColor: Colors.black26)),
            InlineKind.link => TextSpan(
                text: seg.text,
                style: TextStyle(
                    color: const Color(0xFF58A6FF), decoration: TextDecoration.underline)),
            InlineKind.strike => TextSpan(
                text: seg.text, style: const TextStyle(decoration: TextDecoration.lineThrough)),
            InlineKind.math => TextSpan(
                text: renderLatex(seg.text) ?? '\$${seg.text}\$',
                style: const TextStyle(fontStyle: FontStyle.italic)),
            InlineKind.text => TextSpan(text: seg.text),
          },
      ],
    );
  }
}
