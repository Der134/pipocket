// ISSUE-033 正式逻辑测试：打字机节奏性质（收编自 _scratch/verify-reveal.dart，
// 被 import 的是 lib/chat_reducer.dart 的 revealStep 真实现）。
//
// 断言的是**节奏性质**，不是具体数字：
//   1. 积压 <=6 时逐字揭示（慢速模型看起来是正常打字速度）
//   2. 任何积压都能在有限帧内追平（不会"模型答完了界面还在挤字"）
//   3. 每帧至少推进 1 个字符且不越界
//   4. 追平耗时随积压增长是**对数级**，不是线性（所以是"快速打印"）
//
// 运行：dart run app/test/logic/reveal_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;

import '../../lib/chat_reducer.dart' show revealStep;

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
  check(revealStep(0) == 0 && revealStep(1) == 1 && revealStep(6) == 6,
      '积压 <=6 时当帧放完（逐字）');

  // 性质 3：任何积压下每帧推进 >=1 且 <= backlog（backlog=0 时无活可干）
  var ok3 = true;
  for (var backlog = 1; backlog <= 200000; backlog += 137) {
    final s = revealStep(backlog);
    if (s < 1 || s > backlog) ok3 = false;
  }
  ok3 = ok3 && revealStep(0) == 0;
  check(ok3, '每帧推进 1..backlog（backlog=0 除外），不卡住不越界');

  // 性质 2：有限帧追平（迭代代入直到 0，帧数有界）
  int framesToDrain(int backlog) {
    var n = 0;
    var b = backlog;
    while (b > 0 && n < 100000) {
      b -= revealStep(b);
      n++;
    }
    return b > 0 ? -1 : n;
  }

  final f500 = framesToDrain(500);
  check(f500 >= 1 && f500 <= 200, '500 字符积压有限帧追平（约 24 帧）', 'frames=$f500');
  final f100k = framesToDrain(100000);
  check(f100k > 0, '10 万字符也能追平（不卡死）', 'frames=$f100k');
  check(f100k < f500 * 3, '追平耗时是对数级（100k/500 的帧数比 < 3）',
      'f500=$f500 f100k=$f100k');

  if (failures > 0) {
    print('\nreveal_test: $failures 项失败');
    exit(1);
  }
  print('\nreveal_test: 全部通过');
}
