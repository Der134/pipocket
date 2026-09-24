// 渲染层二期：LaTeX→Unicode 渲染器单测（对照桌面 pi-tui renderLatex 行为）。
//
// 运行：dart run app/test/logic/latex_render_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;

import '../../lib/latex_render.dart';

int failures = 0;
void checkEq(String? got, String? want, String label) {
  if (got == want) {
    print('  PASS  $label');
  } else {
    failures++;
    print('  FAIL  $label  got=<$got> want=<$want>');
  }
}

void main() {
  checkEq(renderLatex(r'E=mc^2'), 'E=mc²', '上标数字');
  checkEq(renderLatex(r'\alpha + \beta = \gamma'), 'α+ β= γ', '希腊字母（命令后吃一个空格=桌面同款行为，latex.js:696）');
  checkEq(renderLatex(r'a_1 + a_n'), 'a₁ + aₙ', '下标');
  checkEq(renderLatex(r'\frac{1}{2}'), '1⁄2', '行内分式');
  checkEq(renderLatex(r'\frac{a+b}{c}'), '(a+b)⁄c', '复合分式加括号');
  checkEq(renderLatex(r'\sqrt{x}'), '√(x)', '平方根');
  checkEq(renderLatex(r'\sum_{i=1}^{n} x_i'), '∑ᵢ₌₁ⁿ xᵢ', 'sum 上下限全映射成功');
  checkEq(renderLatex(r'\sum'), '∑', ' 符号');
  checkEq(renderLatex(r'\infty'), '∞', '');
  checkEq(renderLatex(r'x \ne y'), 'x ≠y', '≠');
  checkEq(renderLatex(r'\hat{a}'), 'a\u0302', 'hat 组合符');
  checkEq(renderLatex(r'\mathbb{R}'), 'ℝ', '实数集');
  checkEq(renderLatex(r'\text{mol}'), 'mol', 'text 原样');
  checkEq(renderLatex(r'\left( x \right)'), '( x )', 'left/right 吞掉');
  checkEq(renderLatex(r'\unknownmacro'), null, '未知命令回退');
  checkEq(renderLatex(r'{\pi'), null, '未闭合组回退');
  checkEq(renderLatex(''), null, '空式回退');
  checkEq(renderLatex(r'\theta \le \frac{\pi}{2}'), 'θ≤π⁄2', '组合常用式');
  checkEq(renderLatex(r'x^{10}'), 'x¹⁰', '多位上标');
  checkEq(renderLatex(r'\nabla f'), '∇f', 'nabla');

  if (failures > 0) {
    print('\nlatex_render_test: $failures 个失败');
    exit(1);
  }
  print('\nlatex_render_test: 全部通过');
}
