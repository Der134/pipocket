# ISSUE-037 复制消息 + 无障碍标签——基础聊天体验补缺

## 【做什么】

**① 复制消息**：pi 内置 `/copy` 但 App 没暴露，用户没法把回答拿去别处。
- 长按**助手**消息 → 底部弹层「复制全文」（SelectableText 已有，但整条一键复制更顺手）；
- 工具卡（ToolCallCard）区域不动（输出可展开后选择，不为它加交互）。
- 用户消息长按已有「分叉」（ISSUE-012），保持不变。

**② 无障碍 Semantics**：自绘控件（模型 chip / 思考 chip / 工具卡折叠头 / 状态点）缺语义标签，
TalkBack 下不可用。给关键控件补 `Semantics(label:…)` / `Tooltip`，不追求全覆盖，
优先"点它会发生什么"的控件。

**明确不做「重新生成」**：pi 的 RPC 没有 regenerate 语义；用 fork+重发模拟会在会话里
产生重复的用户消息（假装支持比不支持更糟）。真需要重问 → 长按用户消息分叉后重发。

## 【验收标准 checkbox】

- [x] 复制入口可用：**长按正文会被 SelectableText 的系统选择菜单消费（真机实测，
      App 层手势抢不到）** → 一键复制改走右上角菜单「复制最后回复」（真机：菜单出现、
      toast「已复制全文」）；长按保留给 SelectableText 的原生选择/复制
- [x] 边界：长按纯工具卡消息 → 「这条消息没有可复制的文本」（行为正确）
- [x] 模型/思考 chip 语义化（Semantics button+selected）；发送/停止/回底/插入文件
      按钮补 tooltip（TalkBack 可读）
- [x] 长按用户消息仍是分叉（不回归）
- [x] `dart analyze` 零问题；`run-logic-tests.ps1` 全绿
- [x] 「重新生成」明确不做（pi 无 regenerate 语义，fork+重发会产生重复消息）——
      理由已写入规格

## 【被什么阻塞】

无。

## 事实依据

- `chat_page.dart` `_render`（user/assistant 分支）、`_forkFromMessage`（长按分叉现状）
- pi 内置命令 23 个里有 `/copy`，但那是 TUI 交互，RPC 模式不适用（ISSUE-029 已证）
