/// 崩溃自愈的决策逻辑（ISSUE-041，从 EngineService._scheduleAutoRestart 抽出）。
///
/// 无 flutter 依赖，可被纯 dart 测试覆盖 —— 背景：真机 kill 模拟被 uid 权限挡住
/// （release 无 run-as、未 root），ISSUE-031 的自愈行为只能靠这里兜底断言。
///
/// 只管"要不要重启、隔多久"；进程操作留在 EngineService。
library;

class RestartPolicy {
  RestartPolicy._();

  /// 连续崩溃自动重启的上限。超过后保持 crashed，等用户手动处理。
  static const maxAttempts = 3;

  /// 是否应该自动重启；是则返回退避延迟（1s → 2s → 4s），否则 null。
  ///
  /// - [wasRunning]：崩溃前引擎是否处于 running（starting 中途死也算数？——
  ///   不算：启动失败已经置 crashed + lastError，用户在引擎页看得到，不自动重试）；
  /// - [userStopped]：用户主动停止 → 尊重意愿，永不重启；
  /// - [attemptsSoFar]：本轮已重启次数（只在用户显式启停时归零，防 crash-loop）。
  static Duration? nextRestartDelay({
    required bool wasRunning,
    required bool userStopped,
    required int attemptsSoFar,
  }) {
    if (!wasRunning || userStopped) return null;
    if (attemptsSoFar >= maxAttempts) return null;
    return Duration(seconds: 1 << attemptsSoFar);
  }
}
