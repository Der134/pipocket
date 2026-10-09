# ISSUE-090 聊天页底栏「会话统计」状态条 + 点开统计面板（用户 2026-10-10 需求）

> **状态**：✅ **已交付 + 真机验证（2026-10-10，v1.2.12 / 201）**。
> **需求原文**（用户，附三张截图）：「聊天界面加入图中功能，点开统计数据如图，放在聊天输入框底部，
> 和『Enter发送 Shift+Enter换行……』那一行」。

## 1. 需求拆解（对齐后）

| # | 要求 | 实现 |
|---|---|---|
| 1 | 输入框底部、**与提示行同一行**显示状态条 | `PiComposer.statsBar`（左＝状态条，右＝原提示；窄屏只留状态条） |
| 2 | 状态条内容和截图一致 | 主串 `N 轮 · M 步 · K tok/s`；副串 `X tok · 缓存命中 Y%` |
| 3 | 点开显示统计面板 | 弹窗：上半「会话统计」（轮次·步数 / 工具调用 / 模型用时 / 工具调用用时 / TTFT / TPS），下半「Token 用量」（总量 / 缓存命中 / 未缓存输入 / 缓存读取 / 缓存写入 / 输出 / 费用） |

## 2. 数据口径（回源，FACT）

**全部客户端现算，零 token、零额外 RPC。** 口径回源随包资产 `dist/modes/interactive/components/footer.js`：
- 用量累加：assistant 消息 `message.usage`、toolResult `usage`、`usage`/`compaction`/`branch_summary` 条目的 `usage` 并入同一组 totals；
- **缓存命中率 = `cacheRead / (input + cacheRead + cacheWrite)`**（TUI 底栏取**最新一条**；本面板用**会话总计**，
  与需求截图自带算术一致：`401,350,400 / (1,296,748+401,350,400) = 99.7%`，且 `1,296,748 + 401,350,400 + 688,483 = 403,335,631`）；
- 时延类（模型用时 / TTFT / TPS）：pi **不在会话文件里记录时长** ⇒ 只能由 App **实时观测**：
  `message_start → 首个 text_delta` = TTFT；`message_start → message_end` = 本次模型用时；
  `tool_execution_start → tool_execution_end` = 工具用时（**该 start 事件此前被 App 忽略**，本次新增处理）。
  ⇒ 历史/导入会话没有时长样本，一律显示 `—`（**不猜、不编**）。

## 3. 落地（FACT）

| 文件 | 改动 |
|---|---|
| `app/lib/usage_metrics.dart`（新，纯 Dart） | `UsageTotals`/`addUsage`、`LiveStats`（含 `stripPrimary`/`stripSecondary`/`tps`）、`LiveStatsAccumulator`（时间由调用方传入 ⇒ 可测）、格式化 `fmtTokensCompact`/`fmtTokensFull`/`fmtDuration`/`fmtTtft`/`fmtTps` |
| `app/lib/chat_reducer.dart` | 新增 `usage` 累加器 + `liveStats`（轮/步/工具数**从渲染消息数出**，单一事实源避免双计）；`absorbMessage` 收 `usage`；实时计时钩子（`message_start`/首个 `text_delta`/`message_end`）；**新增 `tool_execution_start` 分支**与 `tool_execution_end` 配对计时；`reset()` 一并清统计 |
| `app/lib/ui/chat.dart` | `PiComposer` 增 `statsBar`：与 `hintLine` **同一行**（左状态条 / 右提示；`dense` 时只留状态条） |
| `app/lib/chat_page.dart` | `_statsBar()`（可点芯片，图标 `insights_outlined`）+ `_openStatsPanel()`（面板，含「时长类指标只统计实时观测」的说明） |
| `app/test/logic/usage_metrics_test.dart`（新） | **36 条**断言：截图两处算术恒等式、累加/缺字段容错、TTFT 取平均、TPS=输出÷模型用时、工具用时独立、缺样本一律 `—`、各格式化边界（`403M`/`403,335,631`/`80 分 21 秒`/`2.5 秒`/`292 tok/s`）、`reset()` |

**注意**：与既有 `session_stats.dart`（**扫描会话文件**得条数/费用）**职责不同**，故另建模块而非改动它（避免同名与职责混合）。

## 4. 真机验证（FACT）

| 场景 | 结果 | 证据 |
|---|---|---|
| 历史会话（`hi`，128 条，真实用量） | 状态条 `4 轮 · 52 步 · —` + `1.6M tok · 缓存命中 95.2%`；面板：总量 `1,621,621 tok`、未缓存输入 `75,253`、缓存读取 `1,489,536`、输出 `56,832`、费用 `$0.0499`（**算术自洽**：75,253+1,489,536+56,832=1,621,621） | `_scratch/stats-ui-2026-10-10/a_strip_history.png` / `b_panel_history.png` |
| 实时会话（新建 + **1 次真实调用** `reply with exactly STATSOK`） | 状态条 `1 轮 · 1 步 · 4 tok/s` + `1.8k tok · 缓存命中 93.3%`；面板：模型用时 `1 秒`、**TTFT `802 毫秒`**、TPS `4 tok/s`、总量 `1,786 tok`、输出 `3 tok`、费用 `$0.0002`（**算术自洽**） | `c_strip_live.png` / `d_panel_live.png` |
| 空会话（负例） | 状态条 `0 轮 · 0 步 · —` / `0 tok · 缓存命中 —`；面板全 `0`/`—` | 脚本 `verify-live.ps1` 输出 |
| 版式 | 横屏三栏（会话｜聊天｜引擎）下状态条与提示**同一行**：状态条 `[933,2036][1513,2086]`、提示 `[1533,2041][2398,2081]` | dump 实测 bounds |

## 5. 闸门与花费

`dart analyze` 0；逻辑测试 **32 → 33 文件**（新增 `usage_metrics_test`，36 断言）；单包构建；
产物 `pipocket-v1.2.12-arm64-release.apk` 72,292,054 B sha256 `87F9375B…8A78`（双次哈希 + `zipfile.testzip()`）；
平板覆盖安装 `Success`（1.2.12/201）。**真实调用 1 次 ≈ $0.0002**。

## 6. 未验证 / 残余（如实）

- **UNKNOWN**：「步」的口径取了「助手消息数」（= 模型推进次数）；若用户期望的是 pi TUI 那种更细的步定义，需再对齐（当前口径在文档与面板里都写明）。
- **UNKNOWN**：`tool_execution_start` 的全量配对率未统计（若某些工具不发 start，则该次工具用时不计入 ⇒ 偏小）；本次实时样本工具调用 0 次，未覆盖。
- 历史/导入会话的时延类指标**永远为 `—`**（pi 不落时长）——这是数据源限制，非缺陷。
- 手机窄屏只显示主串（副串进入面板）——依据是版面宽度，未单独取手机截图（平板横/竖已验证）。


---

## 7. 收口（2026-10-10，v1.2.13 / 202，用户「continue」后）

1. **手机窄屏也显示副串**（此前 dense 时整段隐藏）：改为显示**短副串** `1.6M tok · 95.2%`
   —— 省掉的是**标签**不是数值（缓存命中率是这条状态条最有信息量的数字之一）。
   实现：`LiveStats.stripSecondaryShort`（纯逻辑，新增 1 条断言）+ `chat_page._statsBar` 按 `compact` 选用。
2. **「步」的口径写进 UI**：面板行标签由「轮次 · 步数」改为「**轮次 · 步数（模型推进）**」
   —— 口径 = 助手消息数（每次模型推进算一步），避免与 pi TUI 的定义产生歧义。
   仍未与 pi TUI 逐字对齐（**UNKNOWN**：其面板标签不在随包资产里，无法回源比对）。

**闸门（v1.2.13）**：`dart analyze` 0；逻辑测试 **33/33**（`usage_metrics_test` +1 断言）；单包构建；
产物 `pipocket-v1.2.13-arm64-release.apk` 72,292,154 B sha256 `9F8F67F9…137D`（双次哈希 + `zipfile.testzip()`）；平板覆盖安装 `Success`。
