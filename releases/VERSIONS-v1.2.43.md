# PiPocket 交付版本清单 — v1.2.43 (232)

> 生成：2026-10-11。本批 = **后台/异步子代理打通并固化**（D26 的 L3「不做项」被解禁）：
> ① 找到并验证**符号链接绕过 SELinux exec** 的机制；② **App 侧固化**（引擎启动即建 `node` 垫片 + 注入 PATH）；
> ③ 团队页新增**后台运行**区（状态/结果/停止/steer，零模型调用）。
> 证据包：`_scratch/pi-subagents-async-2026-10-11/`（`probe_report*.md`、`async_run.txt`、`final_verify.txt`、`stop_steer2.txt`、`shots/70..93`）。
> 中间构建：**v1.2.42 / 231**（垫片 + 后台运行区首版；其「运行中」判定有 bug，**APK 已删**）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.43 / 232** |
| 产物 | `pipocket-v1.2.43-arm64-release.apk` · **75,162,794 B** |
| sha256 | `164BE51F32B02B64BC1934F2E0799C7C7BB9F0115AF6AB925BDA9E1FBD33D34F` |
| 内嵌资产 | assetVersion 9 / pi 1.0.4（本批未改资产） |
| 装机 | 平板 `02888C1205441540` ✅（`1.2.43 / 232`）；手机仍未接入 |
| 中间构建 | v1.2.42 / 231（`C3D82161…AEB5`，已从 `releases/` 删除） |

## 2. 机制（FACT，引擎进程内探针，零模型调用）

| 实验 | 结果 |
|---|---|
| 直接 exec `process.execPath`（`/data/app/…/lib/arm64/libnode.so`） | ✅ `A-OK` |
| **符号链接 `node` → libnode.so**：全路径 exec / 走 PATH exec / 名字 `nodejs` | ✅ `B1-OK` / `B2-OK` / `B3-OK` |
| `node <script.js>`（真实用法） | ✅ `SCRIPT-OK`（打印 `process.execPath` = libnode.so、argv[1] = 脚本） |
| 拷贝 libnode.so 到 App 私有目录再 exec（对照） | ❌ **`EACCES`**（SELinux 拦 `app_data_file`） |
| 原始失败形态 `spawn('node')`（PATH 里无 node） | ❌ `EACCES` —— 这就是 pi-subagents 异步路径的根因 |
| `resolveNodeExecutable()` | `"node"`（`node-executable.js:16-20`：`execPath` 文件名不是 node/nodejs 就回退字面量） |
| `piPackageRoot` / peer 别名 | `<support>/pi-apk`（App 自带！）/ **resolved=12 · missing=0** |
| `isAsyncAvailable()` | **true**（jiti 已具备） |

> 结论（INFERENCE）：**不需要装 96MB 的 `@earendil-works/pi-coding-agent`**，也不需要任何 node 二进制 ——
> 只要 PATH 里有一个**名为 `node` 的符号链接指向 APK 的原生库**。

## 3. 改动（`app/lib`）

### 3.1 引擎启动固化（`engine_service.dart`）

- 新增 `_ensureNodeShim(supportPath, nativeDir)`：建 `<support>/bin/{node,nodejs}` 符号链接 → `<nativeDir>/libnode.so`；
  **目标不一致时重建**（App 升级会换 APK 的 lib 路径，真机已验证：`~~Jt4mlODG…` → `~~U5sh-c3p…` 自动跟上）。
- 引擎 env 注入 `PATH=<support>/bin:<原 PATH>`；一次性 CLI 通道（`_cliContext`）同样注入。
- 与既有 `_writeBashEnv`（bash 内 `node()` 函数垫片）互补：**函数只覆盖 shell，符号链接覆盖不经 shell 的 spawn**。

### 3.2 团队页「后台运行」区（`chat_page.dart` + 新增纯逻辑 `async_runs.dart`）

- 数据面（FACT，App 与扩展同 uid ⇒ 直接读）：`<cache>/pi-subagents-uid-<uid>/async-subagent-runs/<runId>/`
  的 `subagent-log-<runId>.md`（Mode/CWD/Started/Ended/Duration）、`process-terminal.json`（state/exitCode）、
  `output-0.log`（任务 + 输出）。
- 面板：`后台运行 · <汇总>` 列表（状态图标 + 短 id · mode + 状态/时长/任务），点行看输出；
  **运行中**的行给出 **停止**（`/subagents-stop <run-id>`）与 **steer**（弹窗输入 → `/subagents-steer <run-id> <msg>`）
  —— 两者都是扩展命令，**零模型调用**。
- 纯逻辑 `async_runs.dart`（不 import flutter）+ `async_runs_test.dart`（**25 断言**）。

### 3.3 状态判定修正（v1.2.43 的关键修复）

- **真机 bug**：`process-terminal.json` 在运行**早期**就会写出 `{"state":"unknown"}`；首版把它判成「异常」
  ⇒ 正在跑的后台运行永远显示不出「运行中」行 ⇒ **停止/steer 按钮不可达**（真机两轮未命中）。
- 现判据：① 日志有 `Ended:`/`Duration:` ⇒ 已完成；② `state=="observed"` ⇒ `exitCode!=0` 记异常、否则已完成；
  ③ 其余（缺失/unknown/半写入）⇒ **运行中**。

## 4. 真机验收（FACT，平板；本批计费步骤合计 ≈ $0.10）

| # | 判据 | 结果 |
|---|---|---|
| 1 | 零构建验证（临时 bootstrap 扩注入 PATH） | ✅ 后台 scout + `bg_wait` 成功，标记 `FX6-MARKER-BG-ONE-4141`/`TWO-5252`，`$0.02` |
| 2 | **App 侧固化自证**（`/asynccheck`，零成本） | ✅ `PATH[0]=<support>/bin`；垫片存在且目标已刷新到新 APK lib 路径；`spawn('node')` → `NODE-VIA-PATH-OK` |
| 3 | **无脚手架真后台运行** | ✅ 工具卡 `subagent 执行成功` + `bg_wait 执行成功`，标记 `FX7-MARKER-BG-ONE-7171`/`TWO-8282`，`$0.02 · 4 步` |
| 4 | 团队页「后台运行」区 | ✅ `后台运行 · 2 已完成 · 1 异常` + 行（`14bf56c0 · single / 已完成 · 7.7s / 任务`、`a1b3ef95 …`） |
| 5 | **运行中行 + 停止/steer 可达**（v1.2.43） | ✅ `后台运行 · 1 运行中 · 4 已完成`；`steer 按钮=True → steer 已发送`；`停止按钮=True → 停止已点击`（截图 `92/93`） |
| 6 | 闸门 | ✅ `dart analyze` 0；逻辑测试 **48/48**（含 `async_runs_test` 25 断言） |
| 7 | 产物 | ✅ `164BE51F…D34F` 双读一致 + `testzip()` None；平板 1.2.43/232 |

## 5. 未验证 / 边界（UNKNOWN）

- **停止/steer 的「效果」尚未按 run-id 取证**：按钮可点、命令已发出（本轮实拍），但
  「被停止的 run 是否提前收尾（`process-terminal.json` 出现 signal/非零退出、日志 Ended 提前）」未逐份核对 ——
  下一轮用「按 runId 查产物」的探针补证（判据 = 该 run 的 terminal/log 在点击后 ≤30s 内转终态且终止时间早于自然完成）。
- **后台运行的完成通知**：pi-subagents 在交互会话里会「原生唤醒」父会话收集结果；App 侧当前靠用户/模型
  用 `bg_wait` 回收（本轮即如此），未做 App 主动通知。
- **成本口径**：后台运行与前台一样计费；团队页标了状态但未做 per-run 费用拆分（既有残余）。
- 手机侧 v1.2.43 待补装。
