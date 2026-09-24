/// 渲染层三期：mermaid `mindmap` 语法解析（缩进树）。
///
/// 语法（mermaid 官方子集）：
///   mindmap
///     root((主题))
///       子节点
///       子节点2
///         孙节点
/// 支持 `((x))`/`(x)`/`[x]` 装饰括号（剥掉取文本）与裸文本；
/// 缩进用空格/Tab 均可，按栈管理层级。解析失败返回 null → 调用方回退代码块。
/// 零 token：模型只产文本，树是客户端画的。
library;

class MindNode {
  MindNode(this.label);
  final String label;
  final List<MindNode> children = [];

  int get size => 1 + children.fold(0, (a, c) => a + c.size);

  @override
  String toString() => children.isEmpty ? label : '$label[${children.join(", ")}]';
}

/// 解析 mindmap 文本；不合法（缺关键字/缩进跳级/空）返回 null。
MindNode? parseMindmap(String src) {
  final lines = src.split('\n');
  var started = false;
  // 栈元素：(缩进宽度, 节点)
  final stack = <(int, MindNode)>[];
  MindNode? root;

  for (final raw in lines) {
    final line = raw.trimRight();
    if (line.trim().isEmpty) continue;
    final indent = line.length - line.trimLeft().length;
    final text = line.trim();

    if (!started) {
      if (text == 'mindmap') {
        started = true;
        continue;
      }
      return null; // 首行必须是 mindmap
    }

    var label = _stripShape(text);
    if (root == null) {
      // mermaid 根节点语法：`root((文本))` / `root[文本]` / 裸 `root`。
      final m = RegExp(r'^root\b[ \t]*(.*)$').firstMatch(text);
      if (m != null) {
        final rest = m.group(1)!.trim();
        label = rest.isEmpty ? 'root' : _stripShape(rest);
      }
      if (label == null || label.isEmpty) return null;
      root = MindNode(label);
      stack.add((indent, root));
      continue;
    }
    if (label == null || label.isEmpty) return null;

    // 同级/回缩：弹掉所有缩进 ≥ 当前的栈层（保留根），父 = 栈顶。
    // 注意必须先弹再判 —— 否则兄弟节点会被误挂到上一个兄弟下面。
    while (stack.length > 1 && indent <= stack.last.$1) {
      stack.removeLast();
    }
    if (stack.isEmpty) return null;
    final parent = stack.last.$2;
    final node = MindNode(label);
    parent.children.add(node);
    stack.add((indent, node));
  }

  if (root == null) return null;
  if (root.size > 200) return null; // 异常输入兜底：绘制层不需要巨型树
  return root;
}


/// 剥 mermaid 节点装饰括号：`((x))` `(x)` `[x]` `{{x}}` → x；裸文本原样。
String? _stripShape(String t) {
  for (final pair in [['((', '))'], ['{{', '}}'], ['(', ')'], ['[', ']']]) {
    if (t.startsWith(pair[0]) && t.endsWith(pair[1]) && t.length > pair[0].length * 2) {
      return t.substring(pair[0].length, t.length - pair[1].length).trim();
    }
  }
  return t;
}
