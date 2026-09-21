# ISSUE-041 重启策略纯函数化——给 ISSUE-031 的"真机不可验"补上测试兜底

## 【做什么】

ISSUE-031 的崩溃自愈逻辑（指数退避 / 3 次上限 / 用户停止不调度）写在
`EngineService._scheduleAutoRestart` 里，而真机 kill 模拟被 uid 权限挡住
（release 无 run-as、未 root）——那条验收至今是"待回归"。

把**决策逻辑**抽成纯函数 `lib/restart_policy.dart`（无 flutter 依赖）：

```dart
/// 返回下次重启延迟；null = 不再重启。
Duration? nextRestartDelay({required bool wasRunning, required bool userStopped, required int attemptsSoFar});
```

`EngineService._scheduleAutoRestart` 改为调用它（行为不变），新增
`app/test/logic/restart_policy_test.dart` 断言：
- running + 未用户停止：1s → 2s → 4s；第 4 次 null；
- 用户停止 / 非 running：永远 null；
- 延迟上限有界（4s 封顶，不会指数爆炸）。

**注意边界**：这只是决策逻辑的测试兜底，不等于"自愈在真机上工作"——
后者仍待 debug 构建或 root 设备回归，issue 里的标注不改。

## 【验收标准 checkbox】

- [x] `restart_policy_test.dart` 全绿（10 断言：1s/2s/4s 退避、第 4 次 null、
      用户停止/非 running 永不重启、延迟封顶、超界安全）
- [x] `EngineService._scheduleAutoRestart` 用纯函数判定，行为不变
- [x] `dart analyze` 零问题；全部逻辑测试通过（6 文件）
- [x] ISSUE-031 的"待回归"标注**不**摘除（本 issue 只是决策逻辑兜底）

## 【被什么阻塞】

无。

## 事实依据

- `engine_service.dart` `_scheduleAutoRestart`（1<<attempts 退避 + `_userStopped` 守卫
  + attempts 只在用户显式启停归零）
