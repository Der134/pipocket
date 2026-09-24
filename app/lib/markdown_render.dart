/// 渲染层第一期（PRD §0 / 记忆 rendering-layer-gap）：markdown 子集解析。
///
/// 设计约束：
/// - **零 token**：只重排引擎已产出的同一份文本，不追加任何模型调用。
/// - 纯 Dart、无 Flutter 依赖 —— 解析结果可脱离 App 单测（test/logic/）。
/// - 流式安全：打字机每帧重解析即可（O(n)，n 为块文本长度）。
/// - 子集与桌面 TUI 对齐：标题/粗斜体/行内码/围栏代码/列表/引用/链接/删除线。
///   LaTeX 与 mermaid 在后续期（unicode 渲染 / CustomPainter），这里保持原文透传，
///   与桌面 `renderLatex` 不支持时回退原文的行为一致。
library;

import 'dart:convert' show LineSplitter;

enum MdKind { heading, para, code, quote, list, math }

class MdBlock {
  const MdBlock(this.kind, this.text, {this.level = 0, this.info = ''});
  final MdKind kind;
  final String text; // code: 围栏内容；para/list: 原始文本（list 已去掉项目符号）
  final int level; // heading 1-4
  final String info; // code 围栏语言

  @override
  bool operator ==(Object other) =>
      other is MdBlock && other.kind == kind && other.text == text && other.level == level && other.info == info;
  @override
  int get hashCode => Object.hash(kind, text, level, info);
  @override
  String toString() => '${kind.name}($level,$info):$text';
}

/// 按 \n 切帧逐行归类。围栏代码内的行不参与块解析（与 CommonMark 一致）。
List<MdBlock> parseMarkdown(String src) {
  final out = <MdBlock>[];
  final lines = const LineSplitter().convert(src);
  var para = <String>[];
  List<String>? code;
  String codeInfo = '';
  var quote = <String>[];

  void flushPara() {
    if (para.isEmpty) return;
    final joined = para.join('\n');
    final dm = displayMathOf(joined);
    out.add(dm == null ? MdBlock(MdKind.para, joined) : MdBlock(MdKind.math, dm));
    para = [];
  }

  void flushQuote() {
    if (quote.isEmpty) return;
    out.add(MdBlock(MdKind.quote, quote.join('\n')));
    quote = [];
  }

  for (final raw in lines) {
    final line = raw.trimRight();
    if (code != null) {
      if (line.startsWith('```')) {
        out.add(MdBlock(MdKind.code, code.join('\n'), info: codeInfo));
        code = null;
      } else {
        code.add(raw); // 代码内容保留原始缩进
      }
      continue;
    }
    if (line.startsWith('```')) {
      flushPara();
      flushQuote();
      code = [];
      codeInfo = line.substring(3).trim();
      continue;
    }
    final h = _headingLevel(line);
    if (h != null) {
      flushPara();
      flushQuote();
      out.add(MdBlock(MdKind.heading, line.substring(h).trim(), level: h));
      continue;
    }
    if (line.startsWith('> ') || line == '>') {
      flushPara();
      quote.add(line.length > 1 ? line.substring(2) : '');
      continue;
    }
    final item = _listItem(line);
    if (item != null) {
      flushPara();
      flushQuote();
      out.add(MdBlock(MdKind.list, item));
      continue;
    }
    flushQuote();
    if (line.trim().isEmpty) {
      flushPara();
    } else {
      para.add(line.trim()); // 段内软换行合并；行首缩进折叠
    }
  }
  if (code != null) {
    // 未闭合围栏（流式中常见）：按已收集内容出块，下一帧再补全。
    out.add(MdBlock(MdKind.code, code.join('\n'), info: codeInfo));
  }
  flushPara();
  flushQuote();
  return out;
}

int? _headingLevel(String line) {
  for (var n = 4; n >= 1; n--) {
    final p = '#' * n;
    if (line.startsWith(p) && (line.length == n || line[n] == ' ')) return n;
  }
  return null;
}

String? _listItem(String line) {
  if (line.startsWith('- ') || line.startsWith('* ')) return line.substring(2);
  final m = RegExp(r'^(\d+)\.\s+(.*)$').firstMatch(line);
  if (m != null) return '${m.group(1)}. ${m.group(2)}';
  return null;
}

// ── 行内解析 ────────────────────────────────────────────────────────

enum InlineKind { text, bold, italic, boldItalic, code, link, strike, math }

class InlineSeg {
  const InlineSeg(this.kind, this.text, [this.url = '']);
  final InlineKind kind;
  final String text;
  final String url;

  @override
  bool operator ==(Object other) =>
      other is InlineSeg && other.kind == kind && other.text == text && other.url == url;
  @override
  int get hashCode => Object.hash(kind, text, url);
  @override
  String toString() => '${kind.name}($url)$text';
}

/// 单遍扫描。刻意保守：定界符不配对就按原文输出（宁可不渲染，不能渲染错）。
List<InlineSeg> parseInline(String s) {
  final out = <InlineSeg>[];
  final buf = StringBuffer();
  void flush() {
    if (buf.isNotEmpty) {
      out.add(InlineSeg(InlineKind.text, buf.toString()));
      buf.clear();
    }
  }

  var i = 0;
  while (i < s.length) {
    final c = s[i];
    // 数学式：$...$（渲染层二期）。护栏：内容非空、不以空格开头/结尾 ——
    // 避免 "US$100 和 $200" 这类货币文本被误配成 math。
    if (c == r'$') {
      final end = s.indexOf(r'$', i + 1);
      if (end > i + 1) {
        final inner = s.substring(i + 1, end);
        if (inner.isNotEmpty && !inner.startsWith(' ') && !inner.endsWith(' ') && !inner.contains(r'$')) {
          flush();
          out.add(InlineSeg(InlineKind.math, inner));
          i = end + 1;
          continue;
        }
      }
    }
    if (c == '`') {
      final end = s.indexOf('`', i + 1);
      if (end > i + 1) {
        flush();
        out.add(InlineSeg(InlineKind.code, s.substring(i + 1, end)));
        i = end + 1;
        continue;
      }
    }
    if (c == '*' && s.startsWith('**', i)) {
      // ***x*** → boldItalic；**x** → bold
      final triple = s.startsWith('***', i);
      final close = triple ? '***' : '**';
      final end = s.indexOf(close, i + close.length);
      if (end > i + close.length) {
        flush();
        out.add(InlineSeg(
            triple ? InlineKind.boldItalic : InlineKind.bold,
            s.substring(i + close.length, end)));
        i = end + close.length;
        continue;
      }
    }
    if (c == '*' && i + 1 < s.length && s[i + 1] != '*' && s[i + 1] != ' ') {
      final end = s.indexOf('*', i + 1);
      if (end > i + 1 && s[end - 1] != ' ') {
        flush();
        out.add(InlineSeg(InlineKind.italic, s.substring(i + 1, end)));
        i = end + 1;
        continue;
      }
    }
    if (c == '~' && s.startsWith('~~', i)) {
      final end = s.indexOf('~~', i + 2);
      if (end > i + 2) {
        flush();
        out.add(InlineSeg(InlineKind.strike, s.substring(i + 2, end)));
        i = end + 2;
        continue;
      }
    }
    if (c == '[') {
      final close = s.indexOf(']', i + 1);
      if (close > 0 && close + 1 < s.length && s[close + 1] == '(') {
        final urlEnd = s.indexOf(')', close + 2);
        if (urlEnd > close) {
          flush();
          out.add(InlineSeg(
              InlineKind.link, s.substring(i + 1, close), s.substring(close + 2, urlEnd)));
          i = urlEnd + 1;
          continue;
        }
      }
    }
    buf.write(c);
    i++;
  }
  flush();
  return out;
}

/// 行内码/链接/公式等是否值得走富文本路径；纯文本快速判定（含 `` `*_~[$ `` 才解析）。
bool hasInlineMarkup(String s) => RegExp(r'[`*_~[$]').hasMatch(s);

/// 整段是否为 `$$...$$` 显示公式（渲染层二期：单独成块、居中）。
String? displayMathOf(String para) {
  final m = RegExp(r'^\$\$(.+)\$\$$', dotAll: true).firstMatch(para.trim());
  final inner = m?.group(1)?.trim();
  return (inner == null || inner.isEmpty) ? null : inner;
}
