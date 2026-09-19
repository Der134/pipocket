# ISSUE-006 — RPC 补测：工具调用、会话操作、图片、extension_ui

> 状态：**PASS（12 项里 12 项确认，其中 1 项部分确认）** ｜ 2026-09-20
> 方法：`test-rpc2.mjs`（_scratch/，原始报文 74 行落盘 `rpc-log2.jsonl`），pi 以
> `--mode rpc --session-dir <目录> -e <测试扩展>` 启动，真实模型两轮问答＋一轮图片问答。

## 【做什么】

批次1 标 ⚠️ 的 6 类未实测项全部补测，产出桥接/客户端开发所需的字段事实。

## 【验收标准】

- [x] 工具调用事件链字段实测（tool_execution_start/update/end）
- [x] bash 直连命令与输出结构
- [x] get_entries / get_fork_messages / fork / new_session / switch_session / export_html 全走通
- [x] 会话文件落盘格式与目录结构确认
- [x] prompt.images 图片往返（自绘 16x16 红 PNG → 模型答"红色"）
- [x] extension_ui_request/response 往返（select→notify）
- [x] 带会话模式 get_state.sessionFile 真实值

## 【被什么阻塞】

无（批次1 已完成）。

## 实测结论（字段以本条为准）

| # | 项 | 实测结果 |
|---|-----|---------|
| 1 | `tool_execution_start` | `{type,toolCallId:"call_00_ET_…",toolName:"bash",args:{command:…}}` |
| 2 | `tool_execution_update` | 多 `partialResult:{content:[…]}`，**覆盖式**更新（与文档一致） |
| 3 | `tool_execution_end` | `isError:false`，`result.content:[{type:"text",text:"hello-pipocket-42\n"}]` |
| 4 | bash 直连 | 响应 `data:{output,exitCode:0,cancelled,truncated}`；**短命令未出现 `bash_execution_update` 事件**（⚠️ 仅长任务/大输出时流式，App 不应依赖它渲染直连 bash） |
| 5 | `get_entries` | 7 条；**首条是 `model_change` 类型**（文档类型清单未列），`{type,id,parentId,timestamp,provider,modelId}`；`leafId` 返回 |
| 6 | `get_fork_messages` | `data.messages:[{entryId,text}]` |
| 7 | `fork` | success；**fork 落盘为新会话文件**（sessionFile 变化），返回 `{text,cancelled:false}` |
| 8 | `new_session` | 新 sessionFile，messageCount=0 |
| 9 | `switch_session` | success；恢复原会话 messageCount=5 → **"继续会话"用 switch_session 可行** |
| 10 | `export_html` | 指定 outputPath 生成成功 |
| 11 | `prompt.images` | vision 模型回答"红色" → base64 往返可用 |
| 12 | `extension_ui` | select 请求 `{id,method,title,options:["选项A","选项B"]}` → 回 `{type:"extension_ui_response",id,value:"选项A"}` → 随后收到 notify（fire-and-forget）→ 全链路通 |
| 13 | sessionFile | `<session-dir>/<ISO时间戳>_<uuid>.jsonl`，**显式 --session-dir 时直接放根目录**（默认 sessionDir 才按项目路径分子目录——桥接扫描需兼容两种） |
| 14 | 会话文件格式 | 头行 `{"type":"session","version":3,"id","timestamp","cwd"}`；后续为链式 entry（`model_change`、`thinking_level_change`、message…，均带 `id/parentId`）；version=3 |

## 会话列表方案（桥接落定）

扫描 sessionDir（含默认目录的项目子目录）所有 `*.jsonl` → 读头行取 `id/cwd/timestamp`
→ 取该文件最后一条 message entry 的时间与角色 → 生成 SessionSummary。
"继续" = 桥接对运行中的 pi 发 `switch_session`；pi 未运行则以 `--resume <file>` 拉起（备选）。

## 附带产出

- `_scratch/test-extension.ts`：测试扩展（`/uitest`），bridge 联调时复用
- `-e <path>` 可加载单文件扩展，无需项目信任 → 桥接启动 pi 时用户级扩展自动加载，无额外配置
