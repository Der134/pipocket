# RPC 实测记录（第 0 步证据）

> 实测时间：2026-09-20 ｜ pi 0.85.1 ｜ Node v24.21.0 ｜ Windows 11 ｜ 默认模型 deepseek-v4-pro
> 方法：Node 脚本拉起 `pi --mode rpc --no-session`，stdin 发命令、stdout 收 JSONL，逐行落盘。
> 原始完整日志：`_scratch/rpc-log.jsonl`（65 行输出 + 9 条输入，全部真实未删改）
>
> ⚠️ **历史留档（2026-10-10 立）**：本文全部报文是 **pi 0.85.1** 的时点事实；当前引擎 = **pi 1.0.4**
> （`app/assets/engine/engine_manifest.json:1`，assetVersion 7）⇒ **引用前必须标时点**，不得当「当前形状」。
> 另：§三 的 7 项「尚未实测」**已多数被后续工作覆盖**（工具事件链 → phase-33/ISSUE-025；`switch_session`/`fork`/`clone`/`export_html`
> → ISSUE-083/F3 与 v1.2.2+；会话文件格式 → ISSUE-083 `session_files.dart`；`bash` → ISSUE-021/047；图片 `prompt.images`
> → v1.2.9 B12；`get_state.sessionFile` → v1.2.18 ISSUE-094）——**本节保留为历史清单，不再逐条回填**（E5 结案口径）。

## 一、实测报文（逐字）

### 1. get_state（响应，节选——完整 909 字节）
```json
{"id":"t1","type":"response","command":"get_state","success":true,"data":{"model":{"id":"deepseek-v4-pro","name":"DeepSeek V4 Pro","api":"openai-completions","baseUrl":"https://api.deepseek.com","provider":"deepseek","reasoning":true,"input":["text"],"cost":{"input":1.32,"output":3.96,"cacheRead":0.044,"cacheWrite":0},"contextWindow":1000000,"maxTokens":384000,"compat":{"supportsStore":false,"supportsDeveloperRole":false,"maxTokensField":"max_tokens","requiresReasoningContentOnAssistantMessages":true,"thinkingFormat":"deepseek","supportsMidConvoSystemMessages":true},"thinkingLevelMap":{"minimal":null,"low":null,"medium":null,"high":"high","max":"max"}},"thinkingLevel":"high","isStreaming":false,"isCompacting":false,"steeringMode":"one-at-a-time","followUpMode":"one-at-a-time","sessionId":"01a0ba70-7803-76d4-9f8f-551a7cba9b1b","autoCompactionEnabled":true,"messageCount":0,"pendingMessageCount":0}}
```

### 2. get_available_models（响应，节选——本机共 2+ 个模型，含 Vision 变体）
```json
{"id":"t2","type":"response","command":"get_available_models","success":true,"data":{"models":[{"id":"deepseek-v4-flash","name":"DeepSeek V4 Flash","api":"openai-completions","provider":"deepseek","reasoning":true,"input":["text"],"contextWindow":1000000,"maxTokens":384000,"thinkingLevelMap":{"minimal":null,"low":"low","medium":null,"high":"high","max":"max"}},{"id":"deepseek-v4-flash-vision-exp","name":"DeepSeek V4 Flash Vision Exp","input":["text","image"]}]}}
```

### 3. get_commands（响应，逐字）
```json
{"id":"t3","type":"response","command":"get_commands","success":true,"data":{"commands":[{"name":"llama","description":"Manage llama.cpp router models","source":"extension","sourceInfo":{"path":"<inline:llama.cpp>","source":"inline","scope":"temporary","origin":"top-level"}}]}}
```

### 4. 非法命令（响应，逐字）
```json
{"id":"t4","type":"response","command":"no_such_command","success":false,"error":"Unknown command: no_such_command"}
```

### 5. set_thinking_level（响应，逐字）+ prompt 往返（真实问答，节选）
```json
{"id":"t5","type":"response","command":"set_thinking_level","level":"low","success":true}
{"id":"t6","type":"response","command":"prompt","success":true}
{"type":"agent_start"}
{"type":"turn_start"}
{"type":"message_start","message":{"role":"user","content":[{"type":"text","text":"请只回答一行：1+1等于几？不要解释。"}],"timestamp":1789834334876}}
{"type":"message_update","usage":{"input":0,"output":0,"totalTokens":0},"assistantMessageEvent":{"type":"thinking_start","contentIndex":0}}
{"type":"message_update","assistantMessageEvent":{"type":"thinking_delta","contentIndex":0,"delta":"The"}}
{"type":"message_update","assistantMessageEvent":{"type":"text_start","contentIndex":1}}
{"type":"message_update","assistantMessageEvent":{"type":"text_delta","contentIndex":1,"delta":"1"}}
{"type":"message_update","assistantMessageEvent":{"type":"text_end","contentIndex":1,"content":"1+1等于2。"}}
{"type":"message_end","message":{"role":"assistant","content":[{"type":"thinking","thinking":"The user asks: …","thinkingSignature":"reasoning_content"},{"type":"text","text":"1+1等于2。"}],"provider":"deepseek","model":"deepseek-v4-pro","usage":{"input":1626,"output":45,"cacheRead":0,"cacheWrite":0,"reasoning":38,"totalTokens":1671,"cost":{"input":0.00214632,"output":0.0001782,"total":0.00232452}},"stopReason":"stop","responseId":"beee2df6-9a26-4140-979e-f90d2590a76a"}}
{"type":"turn_end","message":{…},"toolResults":[]}
{"type":"agent_end","messages":[…]}
{"type":"agent_settled"}
```

### 6. get_session_stats（响应，逐字）
```json
{"id":"t8","type":"response","command":"get_session_stats","success":true,"data":{"sessionId":"01a0ba70-7803-76d4-9f8f-551a7cba9b1b","userMessages":1,"assistantMessages":1,"toolCalls":0,"toolResults":0,"totalMessages":2,"tokens":{"input":1626,"output":45,"cacheRead":0,"cacheWrite":0,"total":1671},"cost":0.00232452,"contextUsage":{"tokens":1671,"contextWindow":1000000,"percent":0.1671}}}
```

本轮问答实际花费 **$0.0023**（DeepSeek）。

## 二、实测与 docs/rpc.md 的差异（以实测为准）

| # | 项 | 文档 | 实测 |
|---|---|------|------|
| 1 | `get_commands` 命令对象字段 | 顶层 `location` / `path` | **`sourceInfo:{path,source,scope,origin}`** |
| 2 | usage 字段 | 无 reasoning | DeepSeek 多出 **`reasoning`: 38**（思考 token 数） |
| 3 | `contextUsage.percent` | 示例 `30`（似百分数） | **百分数单位的小数**（0.1671 = 0.1671% = 1671/1M×100），**非 0~1 比例**；前端直接以 `%` 显示、进度条再 clamp 到 0~1（ISSUE-018 复测修正） |
| 4 | `--no-session` 下 `get_state.data` | 示例含 `sessionFile`/`sessionName` | **无 sessionFile 字段**，sessionId 仍在 |
| 5 | AssistantMessage 字段 | 无 | 多出 `responseId`、`rawStopReason`、`thinkingSignature` |
| 6 | thinking 档位 | 7 档通用 | 受 **`thinkingLevelMap`** 限制：deepseek-v4-pro 只映射 high/max，设 low 返回 success 但 `get_state.thinkingLevel` 仍为 high（静默忽略） |
| 7 | 默认 steeringMode | 文档示例 `"all"` | 实测默认 **`one-at-a-time`** |

## 三、尚未实测（批次 3 开工前必须补测，全部标 ⚠️）

> ⚠️ **历史清单（2026-09-20 时点）；覆盖情况见文末头部的「历史留档」说明。**

- 工具调用事件链：`tool_execution_start / update / end` 的真实字段（文档有，未跑过真实工具调用）
- `extension_ui_request`（select/confirm/input）子协议往返
- `switch_session` / `fork` / `clone` / `get_entries`(since 游标) / `export_html`
- 会话文件落盘格式（`--session-dir` + 默认目录下 JSONL 结构，桥接扫描列表依赖它）
- `bash` 直连命令与 `bash_execution_update`
- 图片 `prompt.images` base64 往返
- 带会话模式下 `get_state.sessionFile` 的真实值
