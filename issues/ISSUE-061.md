# ISSUE-061 compact 在较大会话上长时间无响应：provider 侧摘要请求 stall（根因定位 + 复现矩阵）

> 起因：2026-09-25 phase-66 真机复测。~20k/30k tokens 会话发 compact 后 >10 分钟无响应、
> 有时零计费、上下文不变；App 超时先于 pi 实际结果到达（用户看到"开不了工"）。
> 本 issue 用本机 mock 复现 + pi 源码 + 真机对照把结论钉死。

## 【结论】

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

## 【做什么 / 后续】

1. ~~App compact 分支检查 `success`~~ **已修（phase-67）**：`success=false` 显示真实错误，
   `Nothing to compact` 给友好文案「会话太小，无需压缩（未调用模型）」。
2. **Phase 4（待平板空闲，已获用户同意）**：诊断版 APK 临时落 `compaction_start` /
   compact response 帧与时间戳，区分"请求已到 provider 但无响应" vs "请求发不出去"；
   并在设备空闲时补测 deepseek 官方通道做跨供应商对照。
3. 若确认 provider 侧：给使用建议（大会话避免 compact、或换供应商）；compact 不列为卖点。
4. ~~可选：把 `httpIdleTimeoutMs` 暴露到设置页~~ **已做（phase-68）**：设置页「网络」组
   新增「HTTP 空闲超时（httpIdleTimeoutMs）」选择（5 分钟默认 / 30 秒 / 1 分钟 / 2 分钟 /
   禁用），写入 settings.json 顶层键，**重启引擎生效**（引擎启动时 `main.js` 执行
   `configureHttpDispatcher(getHttpIdleTimeoutMs())`）。调小可让 stall 的 compact
   在 30s 级别失败，而不是空等 5 分钟 × 重试。

## 【被什么阻塞】

Phase 4 需要平板空闲窗口（当前设备上有并发操作，已停止自动化以免冲突）。

## 影响面

`app/lib/chat_page.dart` compact 分支（success 判定）；`app/lib/settings_page.dart`
「网络」组（httpIdleTimeoutMs 选择 + `_idleTimeoutLabel`）；诊断脚本
`_scratch/probe-compact.mjs` 与 `_scratch/compact-probe/`（本地调试产物，不入库）。
