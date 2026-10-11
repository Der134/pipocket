# PiPocket 交付版本清单 — v1.2.47 (236)

> 生成：2026-10-11。本批 = **平板端 pi-subagents TODO 残余收尾**（7 项，见 §3 状态表）。
> 证据：`_scratch/pi-subagents-todo-2026-10-11/`（`verify.txt`、`verify2.txt`、`flash_probe.txt`、`diag_cfg.txt`、`shots/110..124`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.47 / 236** |
| 产物 | `pipocket-v1.2.47-arm64-release.apk` · **75,169,594 B** |
| sha256 | `E30F11D91D93028B4A10105A0B47226FD5C5DCC130B54DAAFB1A7355D6C69DA4` |
| 内嵌资产 | assetVersion 9 / pi 1.0.4（未改资产） |
| 装机 | 平板 `02888C1205441540` ✅（`1.2.47 / 236`）；手机未接入 |
| 闸门 | `dart analyze` 0；逻辑测试 **48/48**（`async_runs_test` **51 断言**、`chat_reducer_test` +4 中止覆盖） |

## 2. 本批改动（`app/lib`）

1. **per-run 费用拆分**（`async_runs.dart` + `chat_page.dart`）：读该 run 的**子会话 JSONL**（`subagent-log` 的 `Session:` 字段），
   用既有 `session_stats.scanSessionStream` 取 `usage.cost.total` ⇒ 行内显示 `$0.03` / `<$0.01`，分区标题给**合计**。
2. **僵尸 run 清理入口**：`AsyncRun.cleanable`（已失效/状态未知且非 live）⇒ 行内「清理」按钮 → 二次确认 → 删除该 run 目录
   （只动 App 私有 cache 里的 `pi-subagents-*` 目录）。
3. **子代理设置（App 写扩展 config）**：团队页新增「子代理设置」区——
   `toolActivation`（工具常驻开关：`eager`/移除）与 `maxActiveAsyncRunsPerSession`（1/2/4/不限）；
   走白名单合并写 `<support>/pihome/extensions/subagent/config.json`，保留其它键；提示「重启引擎生效」。
4. **跨会话历史委派**：读 `async-subagent-results/foreground-history.json`（宽松解析两种条目形状）⇒ 「历史委派 · 跨会话」区
   （agent / 状态 / 时长 / 时间 / 任务）。
5. **后台完成主动通知**：聊天页 12s 定时器扫 run 目录（纯文件读，零 token），发现 live→终态即 SnackBar
   （`后台运行 xxxx 已完成 · $0.0x · 详情见「智能体团队」面板`）。
6. **「已中止」文案覆盖**（`chat_reducer.dart`）：用户按停止 ⇒ 本轮内 pi 上报的 `isError` 工具终态改写为**已中止**
   （真机 v1.2.41 曾显示「执行失败 ✗」，与设计稿 §3.6.3 冲突）；轮次边界（`agent_start`/`agent_settled`）清 flag；
   正常终态清掉残留的 aborted 标记。
7. **陈旧标注**：`team_runs.dart` 的 `async（Android 不可用）` → **`async（后台运行）`**。

## 3. 平板端 TODO 残余状态（本轮）

| # | 项 | 状态 |
|---|---|---|
| ① | 陈旧标注 async 不可用 | ✅ 代码 + 单测（截图待下次委派时可见） |
| ② | 僵尸 run 清理入口 | ✅ 真机：清理按钮=1 → 确认弹层「清理这次运行？」→ 点击 |
| ③ | per-run 费用拆分 | ✅ 真机：`后台运行 · 15 已完成 · 1 状态未知 · 合计 $0.37`；行内 `$0.03` / `<$0.01` |
| ④ | 后台完成主动通知 | ⚠️ **实现完成，真机待验**（需一次后台运行；当前 flash 模型 429 限流） |
| ⑤ | 「已中止」覆盖 | ✅ 逻辑层 4 断言（`chat_reducer_test`）；**真机待验**（同上，需一次可中止的运行） |
| ⑥ | 跨会话历史委派 | ✅ 真机：`历史委派 · 跨会话（最近 9 次）` |
| ⑦ | 子代理并发/上限设置 | ✅ 真机：开关 `false → true`（重开面板复核）；引擎重启后**诊断包无 config 解析报错** |

## 4. 阻塞与残余（UNKNOWN）

- **`opencode-go · deepseek-v4-flash` 持续 429 限流（FACT）**：3 次探活（跨度 ~2 分钟，极小提示词 `Reply OK only.`）
  全部限流、`$0.00` ⇒ ④⑤ 两项真机验收被阻塞（需一次可用模型调用）。
- 后台运行**全局并发/spawn 上限**（扩展 config 里还有 `maxSubagentSpawnsPer*` 等键）未在 UI 暴露；当前只暴露
  `maxActiveAsyncRunsPerSession` 与 `toolActivation`（够用但非全集）。
- 通知仅在 App 前台可见（SnackBar）；**系统通知**需引入 `flutter_local_notifications` 依赖（未做）。
- 手机侧 v1.2.47 待补装。
