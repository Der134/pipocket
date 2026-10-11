# PiPocket 交付版本清单 — v1.2.49 (238)

> 生成：2026-10-11。本批 = 用户拍板的两项：**① 模型选择固化（跨重启保留）**；**② 中止卡片保持现状（不改 reducer）**。
> 证据：`_scratch/model-persist-2026-10-11/`（`verify.txt`、`shots/210`、`shots/211`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.49 / 238** |
| 产物 | `pipocket-v1.2.49-arm64-release.apk` · **75,170,262 B** |
| sha256 | `8DAD7FE5A3D994CC2F9B78A325F8BD7F94A41CB63FCDF8AD6F3490F0EA58FFAA`（双读一致；`testzip()` None） |
| 装机 | 平板 `02888C1205441540` ✅（`1.2.49 / 238`）；手机未接入 |
| 闸门 | `dart analyze` 0；逻辑测试 **49/49**（新增 `model_default_test` 10 断言） |

## 2. ① 模型固化（用户拍板「需要固化」）

**根因（FACT，回源 pi dist）**：RPC `set_model` 调 `session.setModel(model)` **没带 `{persist:true}`**
（`pi-apk/dist/modes/rpc/rpc-mode.js:371`），而持久化只在 `options.persist` 为真时发生
（`dist/core/agent-session.js:1944-1952`）⇒ 默认模型从不落盘；pi 真正读取的默认值是
`<agentDir>/settings.json` 的 **`defaultProvider` + `defaultModel`**（`dist/core/settings-manager.js:99,506-523`）。
引擎启动无 `--model` 参数、`new_session` 也不指定模型 ⇒ 重启必然回到旧默认（真机 v1.2.48 复现）。

**实现**：
- 新增纯逻辑 `app/lib/model_default.dart`：`defaultModelPatch(provider, modelId)`（两个顶层键）+ `defaultModelLabel(settings)`。
- `chat_page._pickModel()`：RPC `set_model` 成功后，走 **`SettingsManager.writeSettings(...)`**（AGENTS §5.1：配置写入必须走 SettingsManager）
  合并写回 `settings.json`，并提示「已切换并设为默认模型：…（重启后仍生效）」。
- `_modelFallback` 的标签拼装改用 `defaultModelLabel`（去掉重复代码）。
- 测试 `test/logic/model_default_test.dart`（10 断言：键名与 pi 一致、标签拼装、缺项兜底、浅层合并不覆盖其它键）。

**真机验收（PASS，`verify.txt`）**：
① 起始芯片 `deepseek · deepseek-v4-pro` → ② 选 `deepseek/deepseek-flash` ⇒ 芯片/引擎行同步为 flash →
③ **`am force-stop` + 重启 App/引擎** ⇒ 芯片仍为 **`deepseek · deepseek-flash`**、引擎行 `引擎已就绪：deepseek-flash`（截图 `211`）。

## 3. ② 中止卡片保持现状（用户拍板「保持现状」）

- 结论：**不改 reducer**。中止一轮后仍只显示中止提示（`⚠ 已中止 / 已按你的要求中止…`），
  不保留被丢弃的部分消息 ⇒ 灰「已中止」工具卡徽标继续「不可达（有证据）」。
- 依据：`chat_reducer.dart:553-573`（失败/中止的 `message_end` 先 `msgs.removeLast()` 再只放错误块）+ 7 次真机（截图 `181/182/201`）。
- `markRunningToolsAborted` 与其 4 条单测**保留**（中止瞬间的即时反馈仍然正确）。
- 决策入档 `DECISIONS.md` **D29**（含「若日后要保留部分消息」的改法与代价）。

## 4. 残余（UNKNOWN）

- `opencode-go · deepseek-v4-flash` 持续 429（3 次探活、$0.00）；本次固化用的是 `deepseek · deepseek-flash`。
- 通知仅 App 前台可见（系统通知需 `flutter_local_notifications` 依赖）。
- 扩展 config 只暴露 `toolActivation` / `maxActiveAsyncRunsPerSession` 两键。
- 手机侧 v1.2.49 待补装。

## 5. 手机侧补装（2026-10-11，暂停点）

**FACT**：手机 `3B1647011PA00000`（OPPO PMA110）由 v1.2.36 / 225 **覆盖安装到 v1.2.49 / 238**；
设备 `pm path` 拉回的 `base.apk` sha256 = `8DAD7FE5A3D994CC2F9B78A325F8BD7F94A41CB63FCDF8AD6F3490F0EA58FFAA`，与 `releases/` 一致（75,170,262 B）。
冒烟：App 起、引擎**运行中**（前台 Service · 自检 1.8s ✓）、聊天页/引擎页正常。

**卡点（UNKNOWN，需人工 10 秒）**：手机**引擎资产仍是 `assetVersion 7`**（内嵌 9）。横幅要求「停止引擎后点『重装引擎资产』」，
但窄屏下引擎卡把按钮合并为单个语义节点、且 `ready==false` 分支不渲染「停止引擎」（`ui/engine_page.dart:617-627`）⇒
自动化按坐标点重装按钮多次未触发。**人工步骤**：点一次「⤓ 重装引擎资产」→ 重启 → 横幅消失、`扩展命令` 由 ×2 升到 ×21
⇒ 随后复跑 **B8 / ISSUE-065**（jiti 已在 v8+ 资产里）。

证据 `_scratch/phone-todo-2026-10-11/`（`smoke.txt`、`reattach_assets.txt`、`shots/300..302`、`330`）。

## 6. 手机侧闭环（2026-10-11 16:10，接 §5 暂停点）

**FACT（真机，零 token；原始日志 `_scratch/phone-closeout-2026-10-10/REPORT.txt`）**

| # | 判据 | 结果 |
|---|---|---|
| 1 | 引擎资产 v7 → v9 | ✅ 引擎页「重装引擎资产」+ 强制重启 ⇒ **过期横幅消失**、`assetVersion 9`；卡片切到 `ready==true` 布局（露出 连通性自检/停止引擎/强制重启 三键） |
| 2 | ISSUE-066（helper 逐字断言） | ✅ 含 `npm:@foo/bar` = **False**（helper 原文：可用写法 `npm:<包名>` / `./local/path`；`git:/https:/ssh:` 仍不可用） |
| 3 | ISSUE-065 写入 | ✅ `/uidemo2` ⇒ 引擎卡 **`uidemo2: 这是 warn`** |
| 4 | ISSUE-065 清除语义 | ✅ 再发 ⇒ **`uidemo2: 已请求清除 status/widget，结束`** |
| 5 | **ISSUE-065 停引擎清空落点** | ✅ **停引擎后引擎卡残留 = `[]`** |
| 6 | ISSUE-098 手机侧 | ✅ 扩展**真加载**（`扩展 ×1`、`扩展命令 ×3`、命令表含 `/uidemo2`）⇒ `Cannot find module 'jiti'` 不再复现 |
| 7 | 设备还原 | ✅ 撤登记（行内垃圾桶）+ 删夹具（`/sdcard/Download/pipocket-ext` 不存在）+ 强制重启 ⇒ `扩展 ×0 / 扩展命令 ×2 / 工具 ×10`、引擎运行中、无横幅（截图 `361`） |

**发现（已记 LESSONS L69）**：窄屏引擎卡在 `ready==false` 时把按钮合并进**单个语义节点**，
「重装引擎资产」的**真实热区在 y≈1650–1750**（不在卡片底边 ~1800）⇒ 按卡片 box 底部连点 9 次全无反应；
改用**纵向扫描 + 状态文本判据**（按钮文案 / 横幅）后一次命中。

**结论**：手机端 TODO 9 项**全部清空**（验收 §63 全绿；ISSUE-065/098 已补闭环小节）。
