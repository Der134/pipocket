# PiPocket 交付版本清单 — v1.2.48 (237)

> 生成：2026-10-11。本批 = 承接 **v1.2.47 平板端 TODO 收尾**，补齐两项真机验收（**异步标注可见性** / **后台完成通知**）
> 与一处标注位置修正；并把 `⑤「已中止」文案` 的真机情形如实记档（逻辑层已过、真机窗口未命中）。
> 证据：`_scratch/pi-subagents-todo-2026-10-11/`（`final_verify.txt`、`final2.txt`、`final3..5.txt`、`shots/130..152`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.48 / 237** |
| 产物 | `pipocket-v1.2.48-arm64-release.apk` · **75,169,674 B** |
| sha256 | `A9D5D07A2D900D17095FFA92C6C2F36FE5D8CFBD8E9DFB1E260A50978822B7DD`（双读一致；`testzip()` None） |
| 装机 | 平板 `02888C1205441540` ✅（`1.2.48 / 237`）；手机未接入 |
| 闸门 | `dart analyze` 0；逻辑测试 **48/48**（`async_runs_test` 51 断言、`team_runs_test` 23 断言、`chat_reducer_test` +4） |

## 2. 本批改动

1. **async 标注前置**（`team_runs.dart`）：副标题由 `任务 · 时长 · async（后台运行）` 改为 **`async（后台运行） · 任务 · 时长`**。
   原因（FACT）：任务文本较长时 ListTile 截断，标注放末尾在真机上**看不到**（v1.2.47 实测面板行只显示任务文本）。

## 3. 真机验收（平板，模型 `deepseek · deepseek-flash`）

| # | 判据 | 结果 |
|---|---|---|
| ① | async 标注真机可见 | ✅ 委派行 = `scout / async（后台运行） · Run the bash command sleep 60 and then reply DONE. / 成功`（截图 `140`） |
| ⑥ | 后台完成主动通知 | ✅ 停止后台运行后 **+3s** 弹出 `后台运行 b62663ae 已完成 · <$0.01 · 详情见「智能体团队」面板`（`final_verify.txt`） |
| ⑤ | 「已中止」文案（工具卡标签） | ⚠️ **逻辑层 ✅ / 真机 ⏳**：`chat_reducer_test` 4 断言通过（停止 ⇒ 后续 `isError` 终态改写为已中止；轮次边界清 flag；正常终态清残留）。真机 4 次尝试：**中止路径本身已跑通**（屏幕出现中止提示 `已中止 · 已按你的要求中止…`），但每次点「停止本轮生成」时**该轮还没有活的工具卡**（模型尚未发出工具调用）⇒ 卡片标签未捕获。判据与下一步见 §4 |
| — | 模型可用性 | ✅ `deepseek · deepseek-flash` 探活通过（`Reply OK only.` → `OK`，第 0 轮）；`opencode-go · deepseek-v4-flash` 仍 **429** |

## 4. 残余（UNKNOWN）与下一步

1. **⑤ 真机复核**（唯一未闭环项）：判据 = 在一轮**已有运行中工具卡**时按「停止本轮生成」，该卡片应显示**已中止**而非失败。
   本轮暴露的两个观测障碍（都已有结论）：① 面板「停止」= `/subagents-stop` 扩展命令，**不中止父轮**（要按面板级「停止本轮生成」）；
   ② 模型从收到提示到发出工具调用有数秒延迟，且工具卡头部在 uiautomator 语义树里**不是**以工具名开头的文本节点
   （真机 dump 只见 `展开完整输出（N 行）`），自动化需要改用「卡片容器/展开条」定位或直接对 `subagent` 长跑委派按停止。
2. **模型选择不跨重启保留（FACT）**：UI 切换（`opencode-go · deepseek-v4-flash` / `deepseek · deepseek-flash`）在
   `am force-stop` 重启后回到 `deepseek · deepseek-v4-pro`；若要让平板长期只用 flash，需要走设置里的默认模型（待确认入口）。
3. `opencode-go · deepseek-v4-flash` 持续 429（3 次探活、$0.00）⇒ 该 provider 暂不可用于验收。
4. 手机侧 v1.2.48 待补装。
