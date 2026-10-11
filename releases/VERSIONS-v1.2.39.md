# PiPocket 交付版本清单 — v1.2.39 (228)

> ⚠️ **已被 [VERSIONS-v1.2.41.md](VERSIONS-v1.2.41.md) 取代（2026-10-11 当轮）**：本版团队页的**停止按钮形态**（仅「运行中」行显示）
> 经真机两轮验证**不可达** —— pi 的事件顺序是先 `message_end`（重建块、`runningTool` 归 false）再 `tool_execution_end`
> （`app/lib/chat_reducer.dart:347-349`）⇒ 子代理执行期间卡片已非「运行中」。v1.2.41 改为面板级「停止本轮生成」（判据 = 页面 `_streaming`）。
> 本文件保留为**中间构建**记录；委派运行 / 结果 / 成本三面与 v1.2.41 相同。

> 生成：2026-10-11。本批 = **D26 阶段 3：App 团队页（L2）**——
> 把聊天页头部的「智能体团队」面板从**静态角色视图**升级为**真团队页**：委派运行 / 结果 / 成本 三面，全部取 App 侧真实帧。
> 证据包：`_scratch/pi-subagents-stage3-2026-10-11/`（`verify.txt`、`shots/50..52`）、阶段 1/2 证据见同族目录。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.39 / 228** |
| 产物 | `pipocket-v1.2.39-arm64-release.apk` · **75,148,678 B** |
| sha256 | `7914E850220FB38BE1679CD64C7FE96BA2BBC5FC0D77BEF8A74EA448DBA5FD2F` |
| 内嵌资产 | assetVersion **9** / pi 1.0.4（本批未改资产） |
| 装机 | 平板 `02888C1205441540` ✅（`1.2.39 / 228`）；**手机 `3B1647011PA00000` 仍未接入** |
| 三处同哈希 | 构建镜像 = `releases/` 副本（双读一致 + `zipfile.testzip()` = None）= 设备 `pm path` 拉回 `base.apk`，均 `7914E850…FD2F`；与 v1.2.38（`E5570375…`）不同 |

## 2. 改动（`app/lib`）

### 2.1 新增纯逻辑 `team_runs.dart`（不 import flutter；D10 口径）

- `TeamRun`：`agent / task / status / seconds / output / isAsync`；
- `teamRuns(List<ChatMessage>)`：从消息里按序提取 `subagent` 工具卡（`ChatBlock(kind:'tool', toolName:'subagent')`），
  解析 `args` JSON 取 `agent`/`task`/`async`，状态由 `runningTool/isError/aborted` 投影为 **运行中/失败/已中止/成功**；
  `args` 被截断时**不抛异常**（按无入参兜底）；
- `teamRunSummary`（四态计数）、`teamRunTitle`（无 agent 名 ⇒「子代理」）、任务摘要 80 字截断。
- **数据面依据（FACT）**：pi 1.0.4 的 RPC **不回吐扩展命令的文本输出**、run 目录在 App 私有路径 ⇒
  工具卡是 App 侧唯一稳定、逐帧可靠的委派数据源（阶段 1/2 实测，见 RESEARCH R18 / LESSONS L63–L64）。

### 2.2 团队页升级（`chat_page.dart::_showTeamSheet`）

- 面板标题 `智能体团队（3 角色）` + 第二行 **`委派运行 · 成功 1`**（`teamRunSummary`）；
- **委派运行列表**：每行 = 状态图标 + `scout` +（任务摘要 · 时长 · `async` 标注）+ 右侧状态色字；
  点一行 ⇒ **结果弹窗**（`SelectableText` 显示该次委派的完整返回文本）；
- 角色视图（3 条真实状态）**保留不动**（增量、不改既有语义）；
- 页脚：`本会话花费 $0.01 · 上下文 0%` + 移动端边界说明（只支持前台委派；异步/后台与 steer 不可用 = D26 的 L3 不做项）；
- 面板改为**可滚动 + 最高 78% 屏高**（多条运行不溢出）；空态给「怎么说才会派子代理」的提示。

### 2.3 逻辑测试 `app/test/logic/team_runs_test.dart`（新增，23 条断言）

覆盖：空态、成功/运行中/失败/已中止四态、`async:true` 标注、坏 `args` 兜底、非 `subagent` 工具忽略、
消息内顺序、任务截断、四态归纳计数。

## 3. 闸门与真机验收（FACT）

| # | 判据 | 结果 |
|---|---|---|
| 1 | `dart analyze` | ✅ `No issues found!` |
| 2 | 逻辑测试 | ✅ **47/47**（46 + 新增 `team_runs_test`） |
| 3 | 构建（镜像目录、单包） | ✅ `√ Built …app-release.apk (71.7MB)` |
| 4 | 产物三处同哈希 | ✅ `7914E850…FD2F`（镜像 = releases = 平板拉回） |
| 5 | 真实委派（唯一计费步骤） | ✅ `/fx3` 夹具：工具卡 **`subagent 执行成功`**，入参 `{"agent":"scout","task":"Recon ./fx3 read-only…","async":false}`，结果 `FX3-MARKER-ALPHA-7788` / `FX3-MARKER-BETA-9900`，成本 **`$0.01 · 2 步 · 8.9k tok · 缓存 95.2%`** |
| 6 | **团队页 · 委派运行** | ✅ 面板显示 **`委派运行 · 成功 1`** + 行 `scout / Recon ./fx3 read-only… / 成功`（截图 `51_team_sheet.png`） |
| 7 | **团队页 · 结果** | ✅ 点行弹窗 `scout 的结果`：完整子代理输出（含 `Run fan-out: 1/64 used, 63 remaining` 与两条标记） |
| 8 | **团队页 · 成本** | ✅ 页脚 `本会话花费 $0.01 · 上下文 0%`（真实 `get_session_stats`） |
| 9 | 角色视图未回归 | ✅ 三条角色仍在（模型 / 内置工具 ×10 / 上次自检 1.7s） |
| 10 | 设备还原 | ✅ 探针会话（含子会话）全部删除、`fx3/` 删除、工作区 = 用户文件 + 阶段 2 交付文件、IME 恢复 |

## 4. 边界与残余（UNKNOWN）

- **steer 未实现**：前台委派是同步的（本轮结束即结束），steer 只对**异步运行**有意义，而 Android 上异步不可用（L3 不做项）⇒ 面板明确写出该边界而非做假按钮。
- **运行历史只覆盖当前会话**：面板读的是本会话消息流；跨会话/历史运行的聚合未做（可作为后续候选）。
- **子会话成本未单列**：成本取父会话 `get_session_stats`（子会话消耗已计入），未做 per-run 费用拆分。
- **手机侧**：v1.2.39 待补装（设备未接入）；团队页与资产无关，补装即可用。
