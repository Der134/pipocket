# ISSUE-100 — 启动准备在停止预算内完成时，stop 应自动收敛 stopped

> 立项：2026-11-20（R10）。
> 状态：本地修复及 reviewer 独立验收通过；独立 debug 候选已构建并安装。R10 设备行为 UNKNOWN：Flutter 未取得目标 isolate，探针零覆盖；正式 release 未构建。

## 做什么

- `stop()` 遇到尚未结算的启动 preparation 时，在剩余停止预算内有界等待；预算内完成则正常停止，超预算仍保留「准备未完成」失败。

## 验收标准

- [x] gated preparation 在 stop 后约 300ms 释放：stop 成功、status 为 stopped、cleanupError 为 null；取消的 start 返回 RpcException；无进程且 canStart 为 true。
- [x] 既有超预算准备用例仍保持 stopping 与「准备未完成」失败语义。
- [x] `dart analyze` 零问题。
- [x] reviewer 独立重跑：完整 runtime 135/135、逻辑 58/58（1382 断言）；证据 `D:\PiAndroidTemp\workspaces\leader-stabilization-20261120-r10-01\r10-review-runtime.log`、`r10-review-logic.log`。

## 阻塞

- 无。
