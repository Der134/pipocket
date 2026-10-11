# PiPocket 交付版本清单 — v1.3.4 (244)

> 生成：2026-10-12。本批 = **A25：工具执行期间显示「运行中」卡**（修 LESSONS L72 的时序缺口）。
> 前置 v1.3.2 / 242（UI 文案口径修正）；引擎资产未动（assetVersion 10 / pi 1.1.0）。
> ⚠️ **v1.3.3 / 243 = 中间构建**：A25 首版（只有「建运行中卡」）曾装机平板做验证，产物已被 v1.3.4 取代，**不作为交付物**。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.3.4 / 244** |
| 产物 | `pipocket-v1.3.4-arm64-release.apk` · **75,217,138 B** |
| sha256 | `1F4F7924EE9F9053639394A5FEF6CC3F76454480F66600A7F1AD97FD7DE87744`（`releases/` 与构建镜像双处一致；`testzip()` None；内嵌 `pi.tgz` = 12,080,320、manifest = `{"assetVersion": 10, "piVersion": "1.1.0"}`） |
| 装机 | 平板 `02888C1205441540` ✅ `1.3.4/244`（2026-10-12 01:4x）；**手机 `3B1647011PA00000` ⏸ 未装**（设备未连接） |
| 闸门 | `dart analyze` **0**；逻辑测试 **52/52**（`pi110_features_test` 29 → **43** 断言） |

## 2. 改动（`chat_reducer.dart`，三处，均带断言）

| # | 改动 | 依据 |
|---|---|---|
| 1 | `tool_execution_start`：若不存在同 id 的工具体，**补一张「运行中」卡**（`kind:'tool'` / `id` / `toolName` / `runningTool:true`），并返回结构性刷新 | 真机实测（v1.3.2，`bash: sleep 60`）：整个执行期语义树里 **0 个 bash 节点**，卡片到 t=58.4s 工具结束才出现 ⇒ 用户看不到「哪个工具在跑 + 跑多久」，且 ① 中止卡路径产不出卡 |
| 2 | 幂等 + 在飞保持：同 id/同名已存在则复用（不叠卡）；`message_end` 权威重建建块时，若该 id 仍在 `_toolStartedAt`（在飞）则保持 `runningTool=true` | 避免与 `toolcall_start`/`message_end` 两条既有建块路径叠卡；避免重建瞬间闪成「执行成功 · 0.0s ✓」 |
| 3 | `message_end` 重建时**搬运**「在飞 / 已中止」的工具体（同 id/同名已存在则不重复） | 真机：停止后卡片整张消失（见 §3），先做一层兜底 |

## 3. 真机验证（平板，v1.3.4/244；证据 `_scratch/v133-2026-10-12/`）

| 判据 | 结果 | 证据 |
|---|---|---|
| **判据一：执行期出现「运行中」卡** | ✅ **PASS** | 两次实测（v1.3.3 与 v1.3.4 各一次）：卡片文本 `bash · 运行中 · 2.0s` → `bash · 运行中 · 9.0s`（截图 `shots/a25_running_card.png`）；**这是本轮的核心目标** |
| **判据二：执行中停止 ⇒ 卡片显示「已中止 + 耗时」** | ❌ **UNKNOWN（未通过）** | 点「停止生成」后 **2 秒内卡片即消失**，此后 54s 采样（`t_stopwatch.txt`，14 次）**再未出现**；终态页面只剩中止收据卡（截图 `shots/a25_final.png`）。会话切页/`message_end` 搬运兜底均未挽回 ⇒ 疑点在**中止路径**（`_stop()` → `markRunningToolsAborted` → 引擎 abort）与 reducer 消息替换的交互 |
| 收尾 | ✅ | IME 还原 `com.iflytek.inputmethod.miui/.FlyIME`；前台仍 PiPocket |

**结论**：用户侧「工具一开跑就有卡」**已交付**；「中止后那卡显示已中止」**仍未取证**，且已定位为**独立缺陷**（中止后卡片消失），下一步见 §4。

## 4. 下一步（登记 `TODO.md` §A25）

开 **`diagCompactFrames`**（设置 → 压缩与重试）后重跑一次中止场景，读引擎日志里的**帧序列**（`message_end` 的 content / `tool_execution_end` / `agent_settled`）⇒ 判定卡片消失发生在哪一帧；
据此决定是收紧 reducer 的搬运条件，还是修中止路径的消息替换。**需要 1 次最小付费调用**（设开后再关回，AGENTS §5.3⑦ 同轮还原）。

## 5. 残余

- 手机未装 v1.3.4（设备未连接）。
- 判据二 UNKNOWN（上节）。
- C2 上游特性请求已备好：`docs/pi-upstream-request-typed-models.md`。
