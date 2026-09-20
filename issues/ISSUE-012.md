# ISSUE-012 会话操作全量（列表页 + 聊天页）

## 做什么

P2 会话列表与 P3 聊天页的会话操作补全（PRD §5 #8~#15、#17）。
后端 SessionManager 已有：列表/切换/新建/重命名/删除/导出/forkPoints+forkFrom。
本阶段补：

1. **克隆**（#11）：SessionManager.cloneSession() → RPC `clone`（无参，当前位置复制分支到新会话）；
   入口：会话列表菜单 + 聊天页菜单。
2. **长按分叉**（#10）：聊天页长按用户消息 → get_fork_messages 按文本匹配 entryId →
   确认 → fork → 切到新分叉会话并刷新。
3. **聊天页菜单**（右上角 ⋯）：重命名当前会话（set_session_name）/ 克隆 / 导出 HTML / 立即压缩。
4. **立即压缩**（#17）：RPC `compact`，对话框可填 customInstructions（可空）；
   结果 toast 显示 tokensBefore → estimatedTokensAfter。
5. **流式中发送**（PRD §2 发送模式询问）：流式中输入框可用，发送时底部弹层询问
   「steer（当前工具调用结束后介入）/ followUp（等本轮完成后排队发送）」，
   用 prompt + streamingBehavior 提交（扩展命令同样可用）；消息本地标注「已排队」。

## 验收标准

- [x] dart analyze 零问题
- [x] 真机：聊天页菜单 4 项渲染、克隆 RPC 成功（toast「已克隆为新会话」，空会话不落盘属 pi 正常行为）
- [ ] 引擎在线：多轮对话 → 长按任一用户消息分叉 → get_state.sessionFile 变化且历史正确
  （需真实 API key 的多轮会话，待用户录入 key 后回归）
- [ ] 克隆后列表多一个同内容会话（同上，需有内容的会话）
- [ ] compact 返回 summary/tokensBefore（同上）
- [ ] 流式中发送 steer：当前回合工具调用结束后插入生效（同上）
- [x] 真机构建安装回归（phase-16 同签名覆盖安装，聊天页/会话页正常）

## 被什么阻塞

无。依赖的 RPC 格式已于 2026-09-20 按 pi.dev/docs/latest/rpc 核实
（fork 需 entryId 来自 get_fork_messages；clone 无参；compact 可带 customInstructions；
流式中 prompt 必须带 streamingBehavior 否则报错）。
