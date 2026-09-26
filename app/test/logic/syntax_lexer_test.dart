// v2 UI 重构 P3：语法词法器纯逻辑测试（拼接保真 + 基本着色分类）。
//
// 运行：dart run app/test/logic/syntax_lexer_test.dart

import '../../lib/syntax_lexer.dart';

int failures = 0;
void check(bool ok, String label) {
  if (ok) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label');
  }
}

String join(List<SynSpan> spans) => spans.map((s) => s.text).join();

void main() {
  const samples = <(String, String)>[
    ('final x = foo(42); // note', 'dart'),
    ('val name = "pi" + `x`', 'kotlin'),
    ('{"key": "value", "n": 3, "ok": true}', 'json'),
    (r'#!/bin/bash' '\n' r'echo "$HOME" | grep ok', 'bash'),
    ('def f(x):\n    return x # comment', 'python'),
    ('key: value\nlist:\n  - 1.5', 'yaml'),
    ('SELECT * FROM t WHERE a = 1', 'sql'),
  ];
  for (final (line, lang) in samples) {
    check(join(highlightLine(line, lang)) == line, '拼接保真 [$lang] $line');
  }

  // 关键字 / 字符串 / 注释 / 数字
  final dart = highlightLine('final x = foo(42); // note', 'dart');
  check(dart.any((s) => s.kind == SynKind.keyword && s.text == 'final'), 'dart 关键字');
  check(dart.any((s) => s.kind == SynKind.num && s.text == '42'), 'dart 数字');
  check(dart.any((s) => s.kind == SynKind.fn && s.text == 'foo'), 'dart 函数名');
  check(dart.any((s) => s.kind == SynKind.comment), 'dart 行注释');

  final json = highlightLine('{"key": "value"}', 'json');
  check(json.any((s) => s.kind == SynKind.prop && s.text == '"key"'), 'json 键 → prop');
  check(json.any((s) => s.kind == SynKind.string && s.text == '"value"'), 'json 值 → string');

  final bash = highlightLine(r'echo "$HOME"', 'bash');
  check(bash.any((s) => s.kind == SynKind.fn && s.text == 'echo'), 'bash 内建 → fn');
  check(bash.any((s) => s.kind == SynKind.string), 'bash 字符串');

  final py = highlightLine('return x', 'python');
  check(py.any((s) => s.kind == SynKind.keyword && s.text == 'return'), 'python 关键字');

  final cls = highlightLine('val m = MainActivity()', 'kotlin');
  check(cls.any((s) => s.kind == SynKind.cls && s.text == 'MainActivity'), '大写标识符 → cls');

  // 语言别名
  check(normalizeLang('ts title') == 'typescript', 'ts → typescript');
  check(normalizeLang('sh') == 'bash', 'sh → bash');
  check(normalizeLang('text') == '', 'text → 无语言');
  check(normalizeLang('') == '', '空 info');

  if (failures > 0) {
    print('syntax_lexer: $failures 项失败');
    throw StateError('syntax_lexer failed');
  }
  print('syntax_lexer: 全部通过');
}
