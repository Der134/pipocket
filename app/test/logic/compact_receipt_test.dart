// ISSUE-060 正式逻辑测试：compact 回执文案（compact_receipt 真实现）。
//
// 背景：pi 0.87.1 的 compact 响应不返 tokensBefore/estimatedTokensAfter，
// App 改为压缩前后各取一次 get_session_stats 的 contextUsage.tokens 算差值。
// 真机回执是瞬时 SnackBar（约 4s），截图容易错过 —— 三个降级分支靠本测试锁死。
//
// 运行：dart run app/test/logic/compact_receipt_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;

import '../../lib/compact_receipt.dart';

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
  // ── 正常路径：前后都有，显示真实差值 ──────────────────────────────
  check(compactReceipt(before: 3800, after: 900) == '压缩完成：~3800 → ~900 tokens',
      '前后都有 → 显示差值（ISSUE-060 验收原文格式）');
  check(compactReceipt(before: 0, after: 0) == '压缩完成：~0 → ~0 tokens',
      '零值按有值处理（空会话压缩的合法结果）');
  check(compactReceipt(before: 1671, after: 1671) == '压缩完成：~1671 → ~1671 tokens',
      '差值 0 也如实显示（压缩没省就是没省，不美化）');

  // ── 降级路径：压缩后统计暂不可用 ─────────────────────────────────
  check(compactReceipt(before: 3800) == '压缩完成（压缩前 ~3800 tokens，压缩后统计暂不可用）',
      '只有前值 → 说明压缩前规模 + 如实标注');
  check(compactReceipt(before: 0) == '压缩完成（压缩前 ~0 tokens，压缩后统计暂不可用）',
      '只有前值且为 0 → 不误判成"都没有"');

  // ── 兜底：拿不到任何数字 ────────────────────────────────────────
  check(compactReceipt() == '压缩完成', '都拿不到 → 退回兜底文案');
  check(compactReceipt(after: 900) == '压缩完成', '只有后值（异常序）也走兜底');

  if (failures > 0) {
    print('\ncompact_receipt_test: $failures 个失败');
    exit(1);
  }
  print('\ncompact_receipt_test: 全部通过');
}
