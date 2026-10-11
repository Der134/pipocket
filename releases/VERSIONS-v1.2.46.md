# PiPocket 交付版本清单 — v1.2.46 (235)

> 生成：2026-10-11。本批 = **后台/异步子代理的收尾修正 + 停止/steer 效果的物证级验收**。
> 中间构建：v1.2.44/233（页脚文案修正）、v1.2.45/234（运行中置顶）——**两个 APK 已删**。
> 证据：`_scratch/pi-subagents-async-2026-10-11/`（`effect4.txt`、`steer_effect.txt`、`live_steer2.json`、`shots/101..103`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.46 / 235** |
| 产物 | `pipocket-v1.2.46-arm64-release.apk` |
| sha256 | `3A7FF8B47B2C6C293B26F569EFFB50DCDE70F0B74713C0DD2DCD6D611E8A0BF7` |
| 内嵌资产 | assetVersion 9 / pi 1.0.4（未改资产） |
| 装机 | 平板 `02888C1205441540` ✅（`1.2.46 / 235`）；手机未接入 |
| 闸门 | `dart analyze` 0；逻辑测试 **48/48**（`async_runs_test` **33 断言**） |

## 2. 本批改动（`app/lib`）

1. **僵尸 run 状态修正**（`async_runs.dart`）——真机踩到的真缺陷：`process-terminal.json` 的
   `state:"pending"` / `state:"unknown"`（如 `reason:"runner-candidate-missing"`）此前被判成「运行中」，
   于是**从未启动起来的 run 永久显示为「运行中」**，点停止毫无作用（因为没有进程可停）。
   现判据：日志 `Ended/Duration` ⇒ 已完成 → 无 terminal 文件 ⇒ **运行中** → `observed` ⇒ 按 `exitCode`（异常/已完成）
   → `pending` ⇒ **启动中**（超过 5 分钟仍 pending ⇒ **已失效**）→ 其它 ⇒ **状态未知**。
2. **live 行置顶**（`sortAsyncRuns`）：运行中/启动中的行排最前。此前运行中的 run 因还没写日志（无 `Started`）
   被排到**列表末位**——面板可滚动，uiautomator 只暴露可视节点，导致「运行中行」连自动化都看不见（真机踩过）。
3. **停止/steer 只给 live 行**（`r.live`），僵尸行不再提供无意义按钮。
4. 团队页页脚文案更正（原文仍写「异步/后台与 steer 不可用」——与本轮解禁事实矛盾）。

## 3. 停止/steer 效果验收（FACT，平板）

### 3.1 停止（提前结束成立）

| 步骤 | 证据 |
|---|---|
| 目标 run | `a670fb77`，任务 = `run the bash command sleep 300`（自然时长应为 **5m5s**） |
| 面板顶部行 | `a670fb77 / 启动中 · run the bash command sleep 300 …`（新状态判定 + live 置顶生效） |
| 点击 | `停止` 按钮（live 行）@ **12:58:12** |
| 结果 | **+10s 快照**：`log={Started 04:58:11.002Z, Ended 04:58:23.904Z, Duration **12.9s**}`、`state=observed`、events 13→27 ⇒ **点击后约 12s 提前结束** |

### 3.2 steer（送达成立）

| 步骤 | 证据 |
|---|---|
| 目标 run | `09e40f5e`（任务：读 30 文件；实际 Duration 30.0s） |
| 发送 | 面板 `steer` → 弹窗输入 `STEER-TEST-9173` → 发送 @ **13:00:16**（run 仍 live） |
| 送达判据 | 该 run 的**子会话 transcript** 命中 `STEER-TEST-9173` **2 次**；其 `events.jsonl` 命中 **3 次**（`childHits=2`、`hits=3`） |

### 3.3 附带事实

- **后台长任务能力**：`628bb829` / `8025481d` 两个 `sleep 120` 委派各自跑满 **2m5s** 并正常收尾 ⇒ 后台 runner 可持续数分钟。
- **控制通道**：run 目录内 `control/{stop-requests,steer-requests,…}` 即停止/steer 的落点（扩展消费后清空）。

## 4. 残余（UNKNOWN）

- App 未做后台运行**完成主动通知**（目前靠模型 `bg_wait` 回收，或在团队页看状态）。
- 后台运行**全局 spawn/并发上限**仍在私有扩展 config（项目侧改不了）。
- per-run 费用拆分未做；跨会话运行历史未聚合；手机侧 v1.2.46 待补装。
- 僵尸 run 的**清理入口**未做（面板只如实显示「已失效」，不提供删除）。
