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

- [ ] 长按助手消息 → 复制全文可用，剪贴板内容 = 该消息全部文本块拼接
- [ ] 模型/思考 chip、发送/停止按钮、自检卡按钮有语义标签（TalkBack 可读）
- [ ] 长按用户消息仍是分叉（不回归）
- [ ] `dart analyze` 零问题；`run-logic-tests.ps1` 全绿

## 【被什么阻塞】

无。

## 事实依据

- `chat_page.dart` `_render`（user/assistant 分支）、`_forkFromMessage`（长按分叉现状）
- pi 内置命令 23 个里有 `/copy`，但那是 TUI 交互，RPC 模式不适用（ISSUE-029 已证）
