# PiPocket 交付版本清单 — v1.3.6 (246)

> 生成：2026-10-12。本批 = **A25 收口：中止后工具卡显示「已中止」**（两条真机判据全 PASS）。
> 前置 v1.3.4 / 244（A25 首版：执行期显示「运行中」卡）；引擎资产未动（assetVersion 10 / pi 1.1.0）。
> ⚠️ **v1.3.3 / 243 与 v1.3.5 / 245 = 中间构建**（各装平板验证过，产物被后续版本取代，**不作为交付物**）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.3.6 / 246** |
| 产物 | `pipocket-v1.3.6-arm64-release.apk` · **75,217,470 B** |
| sha256 | `1087EF93F93BF625F24A87092D7C484AE0BA6C4CF8C88A0E502B45218749A4E0`（`releases/` 与构建镜像双处一致；`testzip()` None） |
| 装机 | 平板 `02888C1205441540` ✅ `1.3.6/246`；手机 ⏸ 未装（设备未连接） |
| 闸门 | `dart analyze` **0**；逻辑测试 **52/52**（`pi110_features_test` 29 → **50** 断言） |

## 2. 根因（两条，都由真机打回后回源定位）

引擎侧帧序（FACT，`F:\Pi\node_modules\@earendil-works\` 源码）：

1. abort ⇒ `pi-agent-core/dist/agent-loop.js:429-438` 对每个工具发 **`tool_execution_end`**（`result: "Operation aborted"`，带 `durationMs`）
   ⇒ App 的临时卡此刻已被填成「已中止 + 耗时」；
2. 随后 `dist/agent.js:364-377` 的 `handleRunFailure` 发 **`message_end`**（`stopReason:'aborted'`，**content 不含 toolCall**）
   ⇒ App 的 `message_end` 会 `removeLast()` 掉工具卡所在消息，靠「搬运」兜底。

**根因①（v1.3.4 → v1.3.6 修）**：搬运条件带了 `output.isEmpty` —— 但此时卡片**已经有输出**（`Operation aborted`）⇒ 搬运为空 ⇒ 卡片被删。
**根因②（v1.3.5 → v1.3.6 修）**：搬运取块来源只看了 `_curAssistant` —— 而工具卡常活在**已吸收的普通消息**里
（`toolcall_start` 之后先来过一次 `message_end`，`_curAssistant` 已置空）⇒ 搬运仍为空。改为从**即将被 removeLast 的那条消息**取块。

两条各配一条**帧序回归断言**（`pi110_features_test` ④ 帧序 / ④ 帧序2），断言「重建后卡片仍在且为已中止 + 耗时」。

## 3. 真机验证（平板，v1.3.6/246；证据 `_scratch/v133-2026-10-12/`）

| 判据 | 结果 | 证据 |
|---|---|---|
| 一：执行期出现「运行中」卡 | ✅ **PASS** | 语义树 `bash · 运行中 · 2.0s → 7.0s`；截图 `shots/a25_running_card.png`（卡内可见 `bash` + `运行中 · 3.0s` + 入参） |
| 二：执行中停止 ⇒ 卡片显示「已中止」 | ✅ **PASS** | 停止后 t=2.9s 捕获 `bash · 已中止`（`t_a25_verify.txt`）；截图 `shots/a25_aborted_card.png`：**工具卡保留**，徽标「已中止」+ 入参 `{"command":"sleep 20","timeout":30}` + 输出 `Command aborted` + 「展开完整输出（1 行）」 |
| 收尾 | ✅ | IME 还原 `com.iflytek.inputmethod.miui/.FlyIME`；前台仍 PiPocket |

## 4. 残余

- 手机未装 v1.3.6（设备未连接）。
- v1.3.3 / v1.3.5 为中间构建（非交付物）。
- C2 上游特性请求：`docs/pi-upstream-request-typed-models.md`。
