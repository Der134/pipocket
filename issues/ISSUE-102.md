# ISSUE-102 — input 弹窗 controller 应与弹窗路由同寿命

> 立项：2026-11-20（R12）。
> 状态：本地修复及 reviewer 独立验收通过；独立 debug 候选已构建并安装。R12 设备行为 UNKNOWN：Flutter 未取得目标 isolate，探针零覆盖；正式 release 未构建。取消、timeout、multiSelect custom、editor 实际改写与 release 行为仍 UNKNOWN。

## 做什么

- `input` 弹窗的 `TextEditingController` 改由 `_InputDialog` State 创建、持有并在自身 `dispose()` 释放，避免提交或取消后的退场动画访问已释放 controller。
- 保持初始文本、提交/取消结果和现有 UI 不变；`editor` 仅沿用同一 `_input` 路径，不扩展其它弹窗范围。

## 验收标准

- [x] 新增 widget 用例在当前基线的 input 退场动画期间稳定复现 `A TextEditingController was used after being disposed.`；RED 退出码 1，证据 `D:\PiAndroidTemp\workspaces\leader-stabilization-20261120-r12-01\r12-red.log`。
- [x] 修复后同一用例无该异常，且路由提交结果为输入文本 `typed-r12`；GREEN 退出码 0，证据同目录 `r12-green-focused.log`。
- [x] 现有 extension UI 逻辑用例、`dart analyze` 与逻辑测试 58/58 通过；证据同目录 `r12-extension-ui.log`、`r12-analyze.log`、`r12-logic.log`。
- [x] reviewer 使用 PowerShell 7 独立重跑完整 runtime 138/138，R10/R9 未回归；证据 `r12-review-runtime-pwsh7.log`。

## 阻塞

- 无。timeout、multiSelect custom、editor 实际改写、release 与真机不在本轮验证范围。
