// ISSUE-041 正式逻辑测试：崩溃自愈重启策略（RestartPolicy 真实现）。
//
// 背景：ISSUE-031 的自愈行为在 release 真机上不可验（adb shell 无权 kill 应用 uid），
// 这里对决策逻辑做穷举断言兜底。**不等于**"真机自愈已验证"，那条标注不摘。
//
// 运行：dart run app/test/logic/restart_policy_test.dart（或 tools/run-logic-tests.ps1）

import 'dart:io' show exit;

import '../../lib/restart_policy.dart';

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
  // 指数退避：1s → 2s → 4s（attemptsSoFar 0/1/2）
  check(RestartPolicy.nextRestartDelay(wasRunning: true, userStopped: false, attemptsSoFar: 0) ==
      const Duration(seconds: 1), '第 1 次重启延迟 1s');
  check(RestartPolicy.nextRestartDelay(wasRunning: true, userStopped: false, attemptsSoFar: 1) ==
      const Duration(seconds: 2), '第 2 次重启延迟 2s');
  check(RestartPolicy.nextRestartDelay(wasRunning: true, userStopped: false, attemptsSoFar: 2) ==
      const Duration(seconds: 4), '第 3 次重启延迟 4s');
  check(RestartPolicy.nextRestartDelay(wasRunning: true, userStopped: false, attemptsSoFar: 3) ==
      null, '第 4 次不再重启（3 次上限）');
  check(RestartPolicy.nextRestartDelay(wasRunning: true, userStopped: false, attemptsSoFar: 99) ==
      null, '超界次数安全返回 null（不抛异常）');

  // 用户意愿优先
  check(RestartPolicy.nextRestartDelay(wasRunning: true, userStopped: true, attemptsSoFar: 0) ==
      null, '用户已停止 → 永不重启');

  // 非 running（启动中途失败等）不自动重试
  check(RestartPolicy.nextRestartDelay(wasRunning: false, userStopped: false, attemptsSoFar: 0) ==
      null, '非 running 不自动重试');

  // 延迟有界（不指数爆炸）
  var bounded = true;
  for (var a = 0; a < RestartPolicy.maxAttempts; a++) {
    final d = RestartPolicy.nextRestartDelay(
        wasRunning: true, userStopped: false, attemptsSoFar: a);
    if (d == null || d.inSeconds > 4) bounded = false;
  }
  check(bounded, '延迟封顶 4s（无指数爆炸）');

  // 上限常量与行为一致
  check(RestartPolicy.maxAttempts == 3, 'maxAttempts = 3（与 ISSUE-031 规格一致）');

  if (failures > 0) {
    print('\nrestart_policy_test: $failures 项失败');
    exit(1);
  }
  print('\nrestart_policy_test: 全部通过');
}
