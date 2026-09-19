# ISSUE-019 — 引擎服务化 + 聊天页真实接线

> 状态：**PASS（E2E 真机验证）** ｜ 2026-09-20 ｜ 前置：ISSUE-018 PASS

## 【做什么】

App 内常驻 pi RPC 子进程（启动/停止/崩溃检测），聊天页由事件流真实驱动：
流式渲染思考/正文、发送/停止、模型与思考档位显示、上下文与费用统计条。

## 【验收标准】

- [x] 引擎页「启动引擎」→ 状态"引擎运行中"（ValueNotifier 驱动）
- [x] 聊天页模型条显示真实 `get_state`：**deepseek-v4-flash · off**（默认配置随资产下发 settings.json）
- [x] 发送问题 → 流式渲染 → 回复上屏（真机自动输入验证，回复"2"渲染于消息列表）
- [x] `get_session_stats` 实时统计条（费用/条数/上下文）
- [x] 停止按钮（abort）、pi 崩溃 → 状态"引擎异常"+ lastError 展示
- [x] JSONL 严格 \n 切帧 + \r 剥离（rpc.md framing 要求）

## 【被什么阻塞】

ISSUE-018（已完成）。

## 实现要点

| 件 | 说明 |
|----|------|
| `lib/engine_service.dart` | 单例 EngineService：Process.start(libnode.so, [cli.js, --mode rpc])；id↔response 关联（Completer 表）；事件 broadcast 流；exit 回调标记 crashed 并清空 pending |
| `lib/chat_page.dart` | _Blk/_Msg 渲染模型；message_update 增量组装（contentIndex 定位块），message_end 为权威终稿整体替换；agent_settled → 刷新统计 |
| 资产 `settings.json` | `defaultModel: deepseek-v4-flash` + `defaultThinkingLevel: off`（用户拍板），write-if-missing 不覆盖用户修改 |
| Manifest | 补 INTERNET 权限（debug 默认有，release 必需） |

## 已知限制（后续 issue）

- 会话列表/继续/分叉（ISSUE-012 接 get_entries 游标与 switch_session——本次仅内部加载历史）
- bash 工具链（ISSUE-021 busybox）；steer/followUp 发送模式询问、扩展对话框 UI 渲染（批次3 后续）
- 主题切换卡顿（用户反馈②）：已改为先关底部弹层、280ms 后再应用主题；debug 包 JIT 本身偏卡，release 构建将显著改善（批次4 交付 release）
