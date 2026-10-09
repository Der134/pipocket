# ISSUE-091 「prompt 级失败不落引擎日志」正式立项（「实测未达成」登记）

> **状态**：🟡 **已立项 + 取证（2026-10-10，本次会话实测）**；**代码不改**（沿用用户 2026-09-29 拍板：ISSUE-034 验收口径限定为
> 「引擎 start/exit + `[ext-ui]` 事件落盘且导出脱敏」，**错误行落盘另立新项** —— 本文件即该新项）。
> **来源**：ISSUE-073 第一部分（A6）；本文件把它的 `[未验证]` 用**本次会话的真实实验**补上，并给出可复核的取证路径。

---

## 1. 现象（FACT，本次会话实测）

**「prompt / 任务级失败」在引擎日志里没有任何行** —— 引擎日志只记 `引擎启动` / `引擎退出`（+ 少数 `[ext-ui]` 事件）。
本次会话拿到了三类真实失败样本，逐一核对：

| # | 失败类型 | 真实样本 | 引擎日志里有没有 | 证据 |
|---|---|---|---|---|
| 1 | **provider 429（压缩调用）** | `moonshotai-cn` 账户余额不足被暂停；`opencode-go` 月度用量上限 | **没有**（诊断面**关闭**时，完整 400 行引擎日志**零** compact/error 行） | v1.2.9 轮日志截图（`_scratch/a3-diag-2026-10-10/`、`_scratch/a3-stall-2026-10-10/`） |
| 2 | **同一次 429（诊断面开启）** | 同上 | **有** —— 但**只**以 Phase-4 诊断帧形式出现：`[diag ←] compaction_end … errorMessage="… 429 …"` / `[diag ←] response … error="…"` | v1.2.10 轮日志截图（`_scratch/a3-cross-2026-10-10/`） |
| 3 | **工具级失败** | MCP 工具 `not found`（`isError:true`） | **未核对引擎日志**（只在**会话 JSONL** 与 App 工具卡里可见） | `_scratch/a12-mcp-probe-2026-10-10/`（UNKNOWN，未做引擎日志对照） |
| 4 | **App 侧 RPC 失败** | 引擎未运行时的「克隆失败：引擎未运行」 | **本就不该有**（App 自己抛的异常 ⇒ 上屏 toast） | A5 轮证据（`_scratch/a5-verify-2026-10-10/`） |

⇒ **结论（FACT）**：**ISSUE-034 的「错误行落盘」验收项至今仍未达成**（与 ISSUE-073 第一部分一致），
且本项**新的边界**是：**诊断面（B15）只覆盖 `compact` / `abort` 两类帧**（`EngineService._diagFrameTypes`），
**普通对话的 provider 失败（如 429/401/超时）即使开了诊断面也没有任何落盘路径**。

## 2. 影响（INFERENCE）

- **用户侧**：出错后导出「诊断包」拿不到任何提示 —— 只有 App 界面上的错误卡（离开页面即失）。
  本次会话若没有手动开诊断面，Kimi/opencode-go 的 429 **无法从设备侧取证**（我实测过这条路径）。
- **维护侧**：外部报来的「模型报错」类问题**无法复现取证**（provider 的错误码/请求 id/账户状态全丢）。
- **可缓解但不等于解决**：B15 让 compact/abort 可取证；**prompt 级失败仍无取证路径**。

## 3. 候选处置（**均未拍板**；按项目纪律，代码不改为用户结论，本项只登记）

| 方案 | 做什么 | 代价/风险 |
|---|---|---|
| **A. 扩诊断帧类型**（推荐先议） | 把 `_diagFrameTypes` 从 `{compact, abort}` 扩到覆盖**对话级失败**：至少 `response`（`success:false`）与 `message_end`（`stopReason=error` / `errorMessage`） | 小而稳；**日志量会涨**（需按「仅失败帧」门控 + 已有脱敏）；与 B15 同一机制 |
| **B. 引擎日志记 prompt 级失败** | 在 App 侧把失败事件写成引擎日志行 | 与 ISSUE-034 的「引擎日志 = 引擎 stdout/stderr」语义**混流**，需先改口径（用户 2026-09-29 已限定口径为 start/exit + `[ext-ui]`） |
| **C. 保持现状** | 认可「失败只上屏」 | 代价 = 上面 §2 的取证缺口长期存在；至少应把诊断面覆盖面讲清楚 |

## 4. 验收标准（本项立项后的验收）

- [ ] 明确拍板采取 A / B / C 之一，并把结论写回 ISSUE-034 口径段与 `docs/acceptance.md`
- [ ] 若取 A：真机能导出**含对话级失败**的诊断包；帧里含 `success:false` + `error` 文本，且**导出脱敏**（`ak-`/`org-`/`wrk_` 等按 ISSUE-089 规则打码）
- [ ] 若取 A：给出日志量评估（失败帧占比 / 单包体积增长），并确认**不刷屏**（同一失败不重复落）
- [ ] 若取 C：把「prompt 级失败不落盘、诊断面只覆盖 compact/abort」写进用户可见文档（至少 `TROUBLESHOOTING.md`）

## 5. 被什么阻塞

- **阻塞 = 需要用户拍板**（A/B/C 三选一）。**代码侧无技术阻塞**：`_diagFrameTypes` 就在 `engine_service.dart`，
  脱敏走 `EngineLog.diagFrameLine`（已含 ISSUE-089 的五条规则）。
- **UNKNOWN（本文件未做，如实标注）**：① 工具级失败（`tool_execution_end.isError`）是否落引擎日志 —— 未做日志对照；
  ② 流式过程中断（`stopReason` 为 `aborted` / `length`）是否落盘 —— 未取样；③ 诊断帧扩类型后的**日志量增长**未评估。

## 6. 证据

- 本次会话三类真实失败样本与日志对照：`_scratch/a3-diag-2026-10-10/`、`_scratch/a3-cross-2026-10-10/`、`_scratch/a12-mcp-probe-2026-10-10/`、`_scratch/a5-verify-2026-10-10/`
- 代码点：`app/lib/engine_service.dart`（`_diagFrames` / `_diagFrameTypes` / `_diagFrame`）、`app/lib/engine_log.dart`（`diagFrameLine` + `redactLine`）
- 上游口径：ISSUE-034（验收口径已限定）、ISSUE-073 第一部分（本项来源）、ISSUE-061（compact 诊断面）、ISSUE-089（脱敏广度）
