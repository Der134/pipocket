# ISSUE-061 compact 在较大会话上长时间无响应：provider 侧摘要请求 stall（根因定位 + 复现矩阵）

> 起因：2026-09-25 phase-66 真机复测。~20k/30k tokens 会话发 compact 后 >10 分钟无响应、
> 有时零计费、上下文不变；App 超时先于 pi 实际结果到达（用户看到"开不了工"）。
> 本 issue 用本机 mock 复现 + pi 源码 + 真机对照把结论钉死。

## 【结论】

> **2026-09-26 phase-74 真机复测更新（重要）**：平板同一个 opencode-go 网关下，
> `deepseek-v4.1-flash` / `qwen3.8-flash` / `kimi-k2.6` **三种模型的 compact 全部秒级成功**
> （~8s / ~15s / ~15s，压缩前 ~21.2k / ~20.4k / ~21.6k tokens，`httpIdleTimeoutMs=30000`）。
> 9/25 的「>10 分钟无响应、零计费」**未复现** → 判定为 **provider 网关当时性异常**，
> 非 pi/App 缺陷；本 issue 的根因分析（证据 A/B）仍成立，但不再需要 Phase 4 诊断版。
> 压缩收益同时首次实证：同会话 21.6k tokens compact 后，上下文占比 **8% → 1%**（≈ −87%），
> 会话可继续对话。跨供应商对照（deepseek 官方）仍因设备无 key 未做。
>
> **2026-09-29 phase-86（最新，追加）**：用户**批准并已实现 Phase-4 诊断面**（compact 请求/响应帧 + pi 侧
> `compaction*` 生命周期帧；**默认关**），同一平板真机验证 **PASS** —— 一次真实 compact 落盘 4 行，
> 「请求已发出」与「收到响应帧」**可区分**且带端到端时间差（`elapsedMs=10`）。
> **⚠️ 但本 issue 的 stall 定性一字未变**：**未做** >20k tokens 大会话上的 stall 复现（有界原则，本轮未执行）
> ⇒ **stall / 跨供应商对照仍维持「不可判定」**，**不得**写成「已解决」。详见文末「phase-86」节。

1. **pi 0.87.1 的 compact 流程本身无挂点**：本地 mock provider（正常 SSE）下，5 轮 ~25k tokens
   会话的 compact **697ms 完成**（含一次 turn-prefix 摘要，共 2 次模型调用）。
2. **stall 出在摘要请求本身**：provider 接受连接后既不吐数据也不结束；pi 的每次尝试要等
   `httpIdleTimeoutMs`（默认 **300s**）才判定超时，`retry.maxRetries=3`（baseDelay 2s 指数退避）
   → **最坏 4 次尝试 × 5 分钟 + 退避 ≈ 20 分钟**才返回
   `success=false "Summarization failed: terminated"`。期间 pi 0% CPU（在等网络），不计费。
3. **真机 opencode-go（Zen Go 网关）两个模型都复现**：`deepseek-v4.1-flash`、`qwen3.8-flash`
   都是 >10 分钟无响应。→ **不是模型特异，指向 provider/网关侧的摘要请求行为**。
4. 因此 App 侧 10 分钟超时**必然先于** pi 的最终错误；用户看到超时提示时 pi 仍在后台重试。
5. **附带发现 App bug（已修）**：compact 分支此前只读 `r['data']`、不检查 `success`，
   把 pi 的失败响应显示成 `压缩完成：~1626 → ~1626 tokens`（真机小会话那条"零收益回执"
   其实是 `Nothing to compact` 的假成功）。

## 【证据 A：本地复现】（`_scratch/probe-compact.mjs`，pi 0.87.1 全量包 + node 24 + mock provider）

| 场景 | mock 行为 | 结果 |
|---|---|---|
| normal | 正常 SSE 回复 | ✅ 697ms 成功；`tokensBefore=6000`；summary 40039 字符；**两次摘要调用** |
| stall | 发完响应头后不吐数据、不结束 | ❌ 48199ms 后 `Summarization failed: terminated`；**4 次尝试**（每等 idle 8s）+ 退避；零计费 |
| limit | 429 `GoUsageLimitError`（Zen 额度类） | ❌ **5ms** 快速失败、**不重试**（pi 对 GoUsageLimitError 明确不可重试） |
| err500 | 500 | ❌ 14033ms（4 次 × 退避）后失败 |
| small | 仅 ~1.1k tokens 会话 | ❌ **1ms** `Nothing to compact (session too small)`、零模型调用 |

stall 场景按真机默认 idle=300s 换算：4×300s + 退避(2+4+8s) ≈ **20 分 14 秒** —— 与真机
">10 分钟无响应、超时后仍无结果"完全吻合。

## 【证据 B：代码级机制】（pi dist 阅读）

- `core/compaction/compaction.js`：`completeSummarization → retryAssistantCall`；
  摘要 `maxTokens = min(0.8*reserveTokens, model.maxTokens)`（reserveTokens=16384 → **13107**）；
  `isSplitTurn` 时另有 turn-prefix 摘要（maxTokens 8192）。
- `core/http-dispatcher.js`：`bodyTimeout = headersTimeout = httpIdleTimeoutMs`（默认 300_000）；
  设置键在 `settings.json` 顶层（App 未暴露，但 pi 支持）。
- `modes/rpc/rpc-mode.js`：compact **失败也回 response**（`success=false` + error），不是静默丢。
- 压缩成功后 `get_session_stats` **不返 `contextUsage`**，直到下一次 assistant 回合 ——
  与真机 `上下文 —` 占位现象一致（ISSUE-060 #3 的修复正好覆盖）。

## 【证据 C：真机对照】（小米平板 v1.0.5）

- `opencode-go/deepseek-v4.1-flash`：~20k tokens 会话多次 compact >10 分钟无响应、零计费、
  上下文 2.01% 不变；期间 `ss -tni` 有 ESTAB 到 43.129.x:443、收发队列空。
- `opencode-go/qwen3.8-flash`：同会话同现象（>10 分钟无响应）。
- `deepseek/deepseek-flash`（官方）：测试中途设备被**并发操作**打断（会话模型被外部切成
  `mimo-v2.6-flash`/思考 high），本腿结论**作废**，留待设备空闲复测。
- 3 条/1.6k tokens 小会话：秒回 `Nothing to compact`（证明假回执的成因）。

## 【证据 D：v1.0.6 真机验证】（小米平板，2026-09-25 11:12-12:05）

- 装机 v1.0.6/106（同签名覆盖安装，凭证/会话保留）。
- 设置页「网络」组「HTTP 空闲超时」渲染正确；选「30 秒」后导出诊断包（引擎页
  「导出诊断包」），`piHome/settings.json` 实测 `"httpIdleTimeoutMs": 30000` ✅。
- compact success 判定修复真机验证 ✅：对 27 条/`2.83%` 会话触发 compact，
  ~1s 返回第二条 SnackBar「会话太小，无需压缩（未调用模型）」（=pi `Nothing to
  compact (session too small)`，`prepareCompaction()==null`）；全程无 provider 连接、
  零计费——旧版会把它显示成假回执「压缩完成：~X → ~X」。
- 该会话对 pi 而言低于压缩阈值（消息量 < `keepRecent` 默认 20k），故「30 秒超时让
  stall 更快失败」的**真机 E2E 需先造一个足够大的会话**（或临时调小
  `compaction.keepRecentTokens`），本次未做；机制已由证据 A（本地探针
  `httpIdleTimeoutMs=8000` → stall 48199ms ≈ 4 次 × 8s + 退避）+ 证据 B（RPC 模式
  启动即 `configureHttpDispatcher(getHttpIdleTimeoutMs())`，undici 设
  `headersTimeout`/`bodyTimeout`）共同证明。

## 【证据 E：phase-83 手机侧真机对照（2026-09-28，OPPO PMA110 v1.1.5/117）】

> 由 `phone-runner` 执行、`phone-verify` 独立审计（B1 文件审计）+ 设备零 token 复跑（B2，0 模型调用）。
> 证据 `_scratch/ph3/**`、`_scratch/ph3v/**`；报告 `_scratch/ph3_report.md` §①D3/B9、`_scratch/ph3_verify.md` §3/§4。

- **D3（本 issue 主通道 `opencode-go`）**：先**克隆**用户最大会话（275 条）再压缩，确认时刻 22:11:57；
  轮询至 22:24:43 **全部无回执**（`上下文 —`），**总耗时 12m46s**；费用 `$0.11 → $0.14`（≈$0.03）。
  克隆已删、**用户原会话逐字未变**（`帮我找贝多芬… 09-26 · 275 条 · $0.11`）。
- **B9（跨供应商对照：`deepseek` 官方通道）**：另起克隆 → chip `deepseek · deepseek-v4-pro` → 确认 22:50:34；
  16 次轮询（22:51:07 … 22:57:24）**全部无回执**，**总耗时 6m50s**；费用 `$0.11 → $0.28`（≈$0.17，官方通道真金白银）。
- **结论（更新本 issue 的定性）**：**两个供应商都 stall，且都先扣费后无回执** ⇒ 原「stall 出在 provider/网关侧的
  摘要请求行为」这一**单因定性不成立**；须把「**App/引擎侧 compact 链路**」重新纳入排查范围。
- ⚠️ **边界（务必保留）**：本轮只证「**6–13 分钟内无回执**」，**未证**压缩最终是否完成或失败
  （release 无 `run-as`；ISSUE-060 有「假成功 / 无回执」前科）⇒ 一律用「**无回执**」，**不写「失败」**。
- 对照提示：平板 phase-84 的同类跨供应商对照因 App **主动短路**（回执 `会话太小，无需压缩（未调用模型）`）
  **不可判定**；手机侧这条是**有效对照**，两者并列阅读（见 `docs/acceptance.md` §6 O12）。

## 【做什么 / 后续】

1. ~~App compact 分支检查 `success`~~ **已修（phase-67）**：`success=false` 显示真实错误，
   `Nothing to compact` 给友好文案「会话太小，无需压缩（未调用模型）」。
2. ~~**Phase 4（待平板空闲，已获用户同意）**：诊断版 APK 临时落 `compaction_start` /
   compact response 帧与时间戳，区分"请求已到 provider 但无响应" vs "请求发不出去"；
   并在设备空闲时补测 deepseek 官方通道做跨供应商对照。~~
   **2026-09-26 phase-74**：stall 未复现（三模型全通）→ 诊断版**不再需要**；
   跨供应商对照仍待用户补 deepseek 官方 key 后补测。
   > **2026-09-29 phase-86 更正**：该「不再需要」是 phase-74 的当时结论；phase-77/83/84 反复后，
   > **用户已批准并已实现**诊断面（默认关）并真机验证 PASS ⇒ **本项以上面这条 phase-86 记录为准**（原文不删）。
3. 若确认 provider 侧：给使用建议（大会话避免 compact、或换供应商）；compact 不列为卖点。
4. ~~可选：把 `httpIdleTimeoutMs` 暴露到设置页~~ **已做（phase-68）**：设置页「网络」组
   新增「HTTP 空闲超时（httpIdleTimeoutMs）」选择（5 分钟默认 / 30 秒 / 1 分钟 / 2 分钟 /
   禁用），写入 settings.json 顶层键，**重启引擎生效**（引擎启动时 `main.js` 执行
   `configureHttpDispatcher(getHttpIdleTimeoutMs())`）。调小可让 stall 的 compact
   在 30s 级别失败，而不是空等 5 分钟 × 重试。
5. **手机侧 compact 已实测（2026-09-28 phase-83 D3/B9）**：`opencode-go/deepseek-v4.1-flash` 压缩克隆会话 →
   **12m46s 无回执**（`$0.11→$0.14`）；跨供应商对照 `deepseek 官方 · deepseek-v4-pro` → **6m50s 无回执**
   （`$0.11→$0.28`）。⇒ **两个供应商都 stall 且都先扣费**，原「provider/网关侧」单因定性不成立，
   需重开 **App/引擎侧 compact 链路**排查。⚠️ 只证「6–13 分钟内无回执」，未证最终完成/失败（详见 【证据 E】）。

## 【被什么阻塞】

- ~~Phase 4 诊断版（落 compact 请求/响应帧）与 30s 超时真机 E2E 均需平板空闲窗口 +
  一个可压缩的较大会话；当前工作区会话都太小（compact 直接 no-op）。~~
  **2026-09-26 phase-74 已解除**：ISSUE-062 复验通过 → `keepRecentTokens=8000` 生效 →
  21k 会话可压缩；三模型 compact 真机全通，30s 超时窗口内 8–15s 完成。
- ~~「临时调小 `keepRecentTokens` 造大会话」路线被 ISSUE-062 阻断~~ → **已解锁（phase-73）**。
- ~~跨供应商对照（deepseek 官方）：设备凭证只有 `opencode-go`，**仍需用户补官方 key**。~~
  → **已做（2026-09-28 phase-83 B9，手机侧，有效对照）**：deepseek 官方通道同样**6m50s 无回执**
  ⇒ 两个供应商都无回执（见 【证据 E】）；⚠️ 只证「无回执」，未证最终是否完成/失败。
- ~~2026-09-25 用户收回设备，跨 opencode-go 模型对照未执行~~ → **已补测第三个模型
  （kimi-k2.6，phase-74）**。
- ~~平板已于 2026-09-26 傍晚被用户取走 → 设备端收尾（恢复默认设置/清理测试会话）留待下次连机~~
  → **2026-09-27 phase-75 已收尾**：三项测试值全部还原默认、phase-74 测试会话已删、
  引擎重启生效（详见 `docs/progress.md` phase-75）。

## 影响面

`app/lib/chat_page.dart` compact 分支（success 判定）；`app/lib/settings_page.dart`
「网络」组（httpIdleTimeoutMs 选择 + `_idleTimeoutLabel`）；诊断脚本
`_scratch/probe-compact.mjs` 与 `_scratch/compact-probe/`（本地调试产物，不入库）。

---

## phase-86（2026-09-29）：Phase-4 诊断面**已实现 + 真机验证 PASS**；**stall 仍「不可判定」**

> 用户拍板：**批准 Phase-4 诊断面**（原 phase-74「不再需要」的口径由本轮覆盖，见上文更正注）。
> **本节只登记诊断面本身；不改变 O12 / 本 issue 对 stall 的定性。**

### 实现（**默认关**，不写开关就完全退化成改动前行为）

| 位置 | 内容 |
|---|---|
| `app/lib/engine_log.dart:121-149`（函数 `:127-138`） | 纯函数 `diagFrameLine()`：方向（→ 出 / ← 入）+ ISO 时间戳 + type + 原始帧 + 时间差；**frame 先过 `redactLine()` 再落盘**（与常规日志「原文落盘、导出时脱敏」刻意不同） |
| `app/lib/engine_service.dart:439-471` | 诊断帧开关与落盘函数 `_diagFrame()`（永不抛异常）；`:448` `_diagFrames = false`（默认关） |
| `app/lib/engine_service.dart:268-269` | 启动时从 `engine_args.json` 读 `diagCompactFrames`（**读不到/写错 ⇒ 关**） |
| `app/lib/engine_service.dart:596-601` | **出帧**：`type ∈ {compact, abort}` 时落 `→` 行并记 `_diagSentAt[id]` |
| `app/lib/engine_service.dart:535-547` | **入帧**：`response` 帧落 `←` 行 + `elapsedMs`（相对发出时刻） |
| `app/lib/engine_service.dart:557-562` | **pi 侧 `compaction*` 事件帧**（如 `compaction_start`）也落 `←` 行 —— 与「请求已发出」不是同一格事实 |
| `app/lib/engine_service.dart:349` | 进程退出清 `_diagSentAt`（避免跨进程残留） |

`_diagFrameTypes = {'compact','abort'}`（`:453`；`abort` 一并落是因为 phase-84 的「3 次 compact 在 3–5s 内被客户端中止」
同样只剩日志空白、无法区分中止来源）。

### 真机验证方式（**区别于交付版**，务必照抄不误读）

- 诊断版 APK 在**私有副本** `F:\workspace\tb86-diag` 中把 `engine_service.dart` 的开关读取处**强制**
  `_diagFrames = true;`（副本内行号 `:269`；**该改动不进仓库**），**同 versionCode 122** 覆盖安装到平板；
  验证完成后**已装回正式版**（交付版默认关）。
- 为什么要改源码而不是改配置：`_diagFrames` 每次启动都由 `engine_args.json` 覆盖（`engine_service.dart:268`）
  ⇒ **只改字段默认值（本仓库该默认值在 `:448`）不够**。release 无 `run-as`，走不了 `run-as cp files/engine_args.json`；
  debug/verify 包可用后者（那是唯一免重打包路径）。

### 真机实测（一次真实 compact：1% 会话，pi 回 `Nothing to compact`）落盘逐字

```
14:42:46 [diag →] t=2026-09-29T14:42:46.666200 type=compact frame={"type":"compact","id":"r9"}
14:42:46 [diag ←] t=2026-09-29T14:42:46.669437 type=compaction_start frame={"type":"compaction_start","reason":"manual"}
14:42:46 [diag ←] t=2026-09-29T14:42:46.676686 type=compaction_end frame={"type":"compaction_end","reason":"manual","aborted":false,"willRetry":false,"errorMessage":"Compaction failed: Nothing to compact (session too small)"}
14:42:46 [diag ←] t=2026-09-29T14:42:46.676830 type=response elapsedMs=10 frame={"id":"r9","type":"response","command":"compact","success":false,"error":"Nothing to compact (session too small)"}
```

- ⇒ 「**请求已发出**」与「**收到响应帧**」**可区分**，且带端到端时间差（`elapsedMs=10`）；
- ⇒ 并**额外拿到 pi 的 `compaction_start` / `compaction_end` 生命周期帧**（原 Phase-4 定义只要求请求/响应帧）。

### 未做 / 定性不变（**务必保留**）

- **未做**：**>20k tokens 大会话上的 stall 复现**（需 ~10 轮 filler + 相应 credits；本轮按**有界原则**未执行）
  ⇒ **stall / 跨供应商对照仍维持「不可判定」**，**不得**写成「已解决」或「诊断面证明了 stall 在 provider」。
- **注意**：`engine_log` 轮转出的 `.log.1` **不在 `tail()` / 诊断导出范围内** ⇒ 调查须**事发后尽快导出**，否则关键行会被轮转掉。
- `[未验证]`：诊断面本身**只有这一次 1% 小会话（`Nothing to compact`）的真机样本**；
  stall 场景（有出帧、无入帧）的真机形态**尚未构造过**。
- 代码级事实（本次 grep 复核）：`diagCompactFrames` 全仓仅出现在
  `engine_service.dart:268`、`:443`（注释）与契约测试 `app/test/logic/compact_diag_frame_test.dart:132`
  ⇒ **设置页没有任何 UI 写入入口**，打开它只能改源码重打包或 `run-as` 改 `engine_args.json`（见上）。


---

## A3 收尾（2026-10-10，v1.2.10 / 199）：**拿到逐帧时间差；本轮未复现 stall**

### 1. 前置：诊断开关终于有 UI 了（B15）

Phase-4 诊断帧的开关是 `engine_args.json` 的**自定义键** `diagCompactFrames`
（`EngineService._diagFrames = extra['diagCompactFrames'] == true`，`engine_service.dart:268`），
而 `SettingsManager` 只能写 `args`/`namedArgs`/`extensions` ⇒ **App 里没有任何路径能开它**（release 版私有目录 adb 也不可写）
⇒ A3 一直「够不着」。本轮把它做成「设置 → 压缩与重试 → compact 诊断帧」（**重启引擎生效**）。

### 2. 第一次真正用上诊断面（FACT）

- 会话：合成 JSONL（51 条 ≈ **30.6k tokens**）经 F3 的 `/import` 导入（零成本建上下文）；
- 动作：聊天页「更多 → 立即压缩上下文 → 压缩」（**1 次真实调用**）；
- 引擎日志（脱敏后）里的诊断帧：

```
02:49:46 [diag →] type=compact            frame={"type":"compact","id":"r22"}
02:49:46 [diag ←] type=compaction_start   reason=manual      ← 请求→首帧 **12.68 ms**
02:49:53 [diag ←] type=compaction_end     reason=manual（含真实摘要） ← 请求→完成 **7,206 ms ≈ 7.2 s**
```

⇒ **A3 验收（「请求已发出 → 收到响应帧」的端到端时间差）达成**：**12.7 ms / 7.2 s**；
**未复现 stall**（成功完成并产出摘要）。

### 3. 与历史现象的对照（FACT + INFERENCE）

- **FACT**：v1.2.9（无诊断面）那轮，compact 触发后 App 侧**完全无痕** —— 完整引擎日志（400 行）里**一行 compact 都没有**，
  logcat 也无 ⇒ 这**直接解释**了 phase-84 的「3 次 abort 在 logcat/诊断包均无痕」。
- **INFERENCE**：上一轮「≥11 分钟无回执」**不能**作为 stall 证据（当时无诊断帧，无法证明请求是否已发出/是否回包）；
  本轮有帧作证：同一量级会话 **7.2 秒**完成 ⇒ 上一轮更可能是**回执 toast 未被抓到**（或压缩未真正触发）。

### 4. 仍未做 / 未判定（如实）

① 诊断帧**未落 RPC response 帧** ⇒ `elapsedMs=` 本次未出现（只能按时间戳相减）；
② 只测了**单次成功压缩**：**跨供应商对照**与**客户端中止（abort）**样本仍未做 —— 要做可用同一夹具 + 诊断面（每次约 $0.002）；
③ 大会话**首次**导入后聊天页停在「正在导入」>5 分钟不刷新（重试即成功）根因未定位。

### 5. 证据

`_scratch/a3-diag-2026-10-10/`（诊断帧截图 + 开关开启/还原各步 dump）、`_scratch/a3-stall-2026-10-10/`（夹具 + 上一轮计时）。


---

## A3 收尾（二）（2026-10-10，v1.2.11 / 200）：跨供应商对照 + **客户端中止样本**

同一份 ~30.6k tokens 合成会话（`/import` 导入，零成本），不同供应商触发手动压缩，取 Phase-4 诊断帧的时间差：

| 供应商 / 模型 | 结果 | `elapsedMs` |
|---|---|---|
| `deepseek` · deepseek-v4-pro | 成功（真实摘要） | **7,206 ms** |
| `moonshotai-cn` · kimi-k3 | 失败 429（账户余额不足/已暂停） | **807 ms** |
| `opencode-go` · qwen3.8-max | 失败 429（Go 月度用量上限） | **1,039 ms** |
| `deepseek` · deepseek-v4-pro（**中止样本**） | `aborted:true` / `willRetry:false` / `error:"Compaction cancelled"` | **7,078 ms** |

**关键（FACT）**：客户端中止**第一次有痕** —— 日志留下完整链路
`[diag →] compact` → `compaction_start` → `compaction_end(aborted:true)` → `response(success:false, error=Compaction cancelled)`，
随后 `引擎退出：已停止 code=143`（我在触发后 2 秒手动停引擎）。历史现象「3 次 abort 在 logcat/诊断包均无痕」**至此可解释**：
**诊断面没开**时 App 侧不落任何 compact/abort 行（v1.2.9 实测：400 行引擎日志零 compact 行）。

**更正上一轮自己的两条结论**：
① 诊断帧**确实**落 RPC response 帧且**带 `elapsedMs`**（上轮说「未落」是没滚到那一行）；
② qwen3.8-max 那次**确实发出了请求**（id=r30，1,039 ms 失败），上轮读的是滞后日志视图。

**仍开放**：App 侧压缩期间**没有停止按钮**（历史那种「用户点停止」路径本版不可达）；`aborted` 样本仅「停引擎」一种触发方式。
