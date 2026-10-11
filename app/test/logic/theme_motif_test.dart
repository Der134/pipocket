// 主题装饰图案覆盖测试（纯 Dart，无需 Flutter）。
//
// 用户需求（2026-10-12）：「所有主题除了 21 和 22，背景加上与主题对应的装饰图片，
// 图案不要挡住界面大部分有交互按钮的地方」⇒ 本测试锁住可判定的部分：
//   ① 1..20 每套主题都有 motif（不能漏）；
//   ② 21/22（官方双变体）保持无 motif；
//   ③ 新增的 9 种图案都真的被用上（无死枚举）；
//   ④ 每套主题的主图案不与「同一套」重复堆叠（motif != motif2）。
// 交互区让位由 `ui/theme_effects.dart` 的 `paint()` 安全遮罩（dstIn 渐隐）负责，属渲染层，真机截图复核。
//
// 运行：dart run app/test/logic/theme_motif_test.dart（或 tools/run-logic-tests.ps1）

import '../../lib/ui/theme_specs.dart';

int _pass = 0;
int _fail = 0;

void _check(bool ok, String label, [String extra = '']) {
  if (ok) {
    _pass++;
  } else {
    _fail++;
    print('  FAIL $label${extra.isEmpty ? '' : '  [$extra]'}');
  }
}

void main() {
  // 本轮为用户新需求补的 9 种图案（改动若漏接主题会被这条抓住）
  const added = <PiMotif>[
    PiMotif.bentoGrid,
    PiMotif.softBlobs,
    PiMotif.hardDiag,
    PiMotif.flatShapes,
    PiMotif.layeredBands,
    PiMotif.softWaves,
    PiMotif.heroRays,
    PiMotif.storyArcs,
    PiMotif.leaves,
  ];

  final byNum = <int, PiThemeSpec>{for (final s in piThemeSpecs) s.num: s};
  _check(byNum.length == piThemeSpecs.length, '主题 num 唯一');
  _check(piThemeSpecs.length == 22, '主题总数 = 22', '${piThemeSpecs.length}');

  for (var n = 1; n <= 20; n++) {
    final s = byNum[n];
    _check(s != null, '主题 $n 存在');
    if (s == null) continue;
    _check(s.motif != PiMotif.none, '主题 $n（${s.nameZh}）有装饰图案', '${s.motif}');
    _check(s.motif2 == null || s.motif2 != s.motif, '主题 $n 主/副图案不重复', '${s.motif}/${s.motif2}');
  }

  for (final n in const [21, 22]) {
    final s = byNum[n];
    _check(s != null, '官方主题 $n 存在');
    if (s == null) continue;
    _check(s.motif == PiMotif.none && s.motif2 == null,
        '官方主题 $n（${s.nameZh}）保持无装饰图案', '${s.motif}/${s.motif2}');
  }

  final used = <PiMotif>{};
  for (final s in piThemeSpecs) {
    used.add(s.motif);
    final m2 = s.motif2;
    if (m2 != null) used.add(m2);
  }
  for (final m in added) {
    _check(used.contains(m), '新增图案 ${m.name} 已被至少一套主题使用');
  }

  print('theme_motif_test: $_pass 通过 / $_fail 失败');
  if (_fail > 0) throw StateError('theme_motif_test 有 $_fail 条断言失败');
}
