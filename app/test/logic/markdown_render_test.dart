// 渲染层一期：markdown 子集解析器单测（纯 dart，块 + 行内两级）。
//
// 运行：dart run app/test/logic/markdown_render_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;

import '../../lib/markdown_render.dart';

int failures = 0;
void check(bool ok, String label, [String extra = '']) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label $extra');
  }
}

void main() {
  // ── 块级 ─────────────────────────────────────────────────────────
  final doc = parseMarkdown('# 标题\n## 二级\n正文一行\n\n- 项目甲\n- 项目乙\n2. 有序\n\n> 引用\n> 两行\n\n```dart\nvoid main() {}\n```\n尾段');
  check(doc[0] == const MdBlock(MdKind.heading, '标题', level: 1), 'H1', doc[0].toString());
  check(doc[1] == const MdBlock(MdKind.heading, '二级', level: 2), 'H2');
  check(doc[2] == const MdBlock(MdKind.para, '正文一行'), '段落');
  check(doc[3] == const MdBlock(MdKind.list, '项目甲') && doc[4] == const MdBlock(MdKind.list, '项目乙'), '无序列表逐条');
  check(doc[5] == const MdBlock(MdKind.list, '2. 有序'), '有序列表保留编号');
  check(doc[6] == const MdBlock(MdKind.quote, '引用\n两行'), '引用合并');
  check(doc[7] == const MdBlock(MdKind.code, 'void main() {}', info: 'dart'), '围栏代码 + 语言');
  check(doc[8] == const MdBlock(MdKind.para, '尾段') && doc.length == 9, '收尾段落');

  // 代码围栏内的行不被误判为块
  final inCode = parseMarkdown('```\n# 不是标题\n- 不是列表\n```');
  check(inCode.length == 1 && inCode.single.kind == MdKind.code &&
      inCode.single.text.contains('# 不是标题'), '围栏内原样保留');

  // 流式安全：未闭合围栏按已收集内容出块
  final open = parseMarkdown('说明\n```js\nconsole.log(1)');
  check(open.length == 2 && open[1].kind == MdKind.code && open[1].info == 'js', '未闭合围栏不吞文本');

  // 软换行合并成同一段
  final soft = parseMarkdown('第一行\n第二行');
  check(soft.length == 1 && soft.single.text == '第一行\n第二行', '段内软换行');

  // ── 行内 ─────────────────────────────────────────────────────────
  final inline = parseInline('**粗** 和 *斜* 和 `码` 和 [链接](https://a.b) 和 ~~删~~ 以及 ***粗斜***');
  check(inline[0] == const InlineSeg(InlineKind.bold, '粗'), 'bold');
  check(inline[2] == const InlineSeg(InlineKind.italic, '斜'), 'italic');
  check(inline[4] == const InlineSeg(InlineKind.code, '码'), 'inline code');
  check(inline[6] == const InlineSeg(InlineKind.link, '链接', 'https://a.b'), 'link 带 url');
  check(inline[8] == const InlineSeg(InlineKind.strike, '删'), 'strikethrough');
  check(inline.last == const InlineSeg(InlineKind.boldItalic, '粗斜'), 'boldItalic');

  // 保守性：不配对的定界符按原文输出
  final bad = parseInline('2 * 3 = 6 和 a_b_c 和 未闭合**粗');
  check(bad.every((s) => s.kind == InlineKind.text), '不配对→原文', bad.toString());
  check(parseInline('普通文本').single.text == '普通文本' && !hasInlineMarkup('普通文本'),
      '纯文本快速路径');

  // ── 二期：数学式识别 ─────────────────────────────────────────────
  final tex = parseInline(r'其中 $E=mc^2$ 著名');
  check(tex.length == 3 && tex[1] == const InlineSeg(InlineKind.math, r'E=mc^2'), '行内 math 段');
  check(parseInline(r'价格 US$100 和 $200 元').every((x) => x.kind == InlineKind.text),
      '货币文本不误配');
  final dm = parseMarkdown('前面\n\n' r'$$\int x dx$$' '\n\n后面');
  check(dm.any((b) => b.kind == MdKind.math && b.text == r'\int x dx'), 'display math 成块');
  check(displayMathOf(r'$\pi$') == null && displayMathOf(r'$$\pi$$') == r'\pi', 'displayMathOf 判定');

  if (failures > 0) {
    print('\nmarkdown_render_test: $failures 个失败');
    exit(1);
  }
  print('\nmarkdown_render_test: 全部通过');
}
