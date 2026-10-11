# PiPocket 交付版本清单 — v1.2.38 (227)

> 生成：2026-10-11。本批 = **团队协作（pi-subagents）L1 真机打通**：
> ① `pi.tgz` 再补**运行期依赖闭包漏项**（`chalk` 等 17 包）⇒ `assetVersion 9`；
> ② 真机（平板）**真实 scout 子代理委派成功**（工具卡 `执行成功` + 子会话 `subagent-scout-<runId>-1` + 三个标记串全部命中）；
> ③ 成本可见：`$0.01 / 7.4k tok / 缓存 94.6%`（用户授权的唯一计费步骤）。
> 证据包：`_scratch/pi-subagents-stage1-2026-10-11/`（`v38_scout.txt`、`diag_v38.txt`、`shots/30..32`）、
> `_scratch/pi-subagents-recon-2026-10-11/`（机制与边界）、`_scratch/pi-subagents-stage0-2026-10-11/`（v1.2.37 前置修复）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.38 / 227** |
| 产物 | `pipocket-v1.2.38-arm64-release.apk` · **75,143,826 B** |
| sha256 | `E5570375E734015E0B9F25C0669F1D7D43D329673C405D6CEB536608B3F845B1` |
| 内嵌资产 | `pi.tgz` sha256 `49762580089469C6E80EB1B515E81E3E301B11AF8D3501BF3A288EE08764F91B` · 12,037,845 B（11.48 MB；上版 9.21 MB） |
| 装机 | 平板 `02888C1205441540` ✅（覆盖安装，数据保留；`1.2.38 / 227`）；**手机 `3B1647011PA00000` 仍未接入 ⇒ 待补装** |
| 产物校验 | 双读 sha256 一致 + `zipfile.testzip()` = None + 与 v1.2.37（`23334D3A…0FE231`）**不同**；装机后设备 `pm path` 拉回 `base.apk` 同哈希 |

## 2. 改动

### 2.1 `pi.tgz` 补运行期依赖漏项（ISSUE-099；assetVersion 8 → 9）

- **背景（FACT）**：v1.2.37 修好 `jiti` 后，扩展可加载、`/subagents-doctor` 可执行（`扩展命令 ×21`），但**子代理委派失败**：
  - 默认 `async:true`（后台）⇒ `[pi-subagents] async spawn failed: spawn node EACCES`（Android 无 `node` 可执行，L3 已知边界）；
  - 显式 `async:false`（前台，同进程）⇒ `Cannot find module 'chalk'`（来自 pi **未打包的 dist 代码路径** `dist/cli/args.js`）。
- **根因（FACT）**：资产里的 `node_modules` 是**裁剪闭包**（58 包 / 31.3 MB），漏了 dist 代码仍会 `import` 的若干包。
  本地用「严格 specifier 形状」的静态扫描列出引用集，再与 npm 完整闭包比对 ⇒ 缺 17 个可运行包（≈9.3 MB 未压缩）。
- **修法**：脚本化重打包（`_scratch/pi-subagents-stage1-2026-10-11/tools/repack_pi_asset.mjs`，可复用）：
  补 `chalk`、`diff`、`ignore`、`minimatch`、`semver`、`yaml`、`undici`、`highlight.js`、`grok-mermaid`、`hosted-git-info`、
  `proper-lockfile`、`lru-cache`、`brace-expansion`、`balanced-match`、`graceful-fs`、`signal-exit`、`undici-types`
  （跳过 `@types/*`、可选原生 `bufferutil`/`kerberos`/`utf-8-validate`、AWS CRT 可选件）；未改任何 Dart 逻辑。
- **本地零成本预验证**：`dist/index.js`、`dist/cli/args.js`、`dist/main.js`、`dist/config.js`、`dist/core/agent-session.js`、
  `dist/core/extensions/jiti-loader.js` **逐个 import 全 OK（0 缺失）**；扩展加载复验 `uidemo2.ts` = 1 命令、`pi-subagents` = 19 命令。

### 2.2 版本号

`app/pubspec.yaml`（1.2.38+227）与 `app/lib/app_version.dart`（v1.2.38 / 227）两处同步。

## 3. 真机验证（FACT，平板；唯一计费步骤已授权）

| # | 判据 | 结果 |
|---|---|---|
| 1 | 资产重装（8 → 9） | ✅ 横幅「引擎资产已过期…设备已装 assetVersion 8…」消失 ⇒ marker = 9 |
| 2 | 引擎 + 扩展 | ✅ `引擎运行中`（已自愈 0 次）、`扩展命令 ×21`、`技能 ×2`、`工具 ×10` |
| 3 | 输入字面 | ✅ composer 193 字符原样（`/sdcard` 之外的纯 ASCII 提示词） |
| 4 | **工具卡** | ✅ **`subagent 执行成功 · 0.0s ✓`**（v1.2.37 时为 `执行失败 ✗`） |
| 5 | **子会话物证** | ✅ 会话列表出现 **`subagent-scout-5133c329-39d8-46f0-836e-e8dabf03bd74-1`（今天 08:39 · 11 条 · <$0.01）** |
| 6 | 委派结果 | ✅ 父会话原文「**The scout agent reported the following MARKER strings:**」+ 三标记
`a.js: SCOUT-MARKER-ALPHA-4711` / `b.md: SCOUT-MARKER-BRAVO-5822` / `c.py: SCOUT-MARKER-CHARLIE-6933` |
| 7 | 成本可见 | ✅ `1 轮 · 2 步 · 88 tok/s · 7.4k tok · 缓存命中 94.6% · $0.01` |
| 8 | 扩展侧状态 | ✅ 诊断包 `setWidget widgetKey=subagent-fleet-status`（运行态上报） |
| 9 | 设备还原 | ✅ 探针会话 7 个全部删除、`scout-fixture/` 已删、引擎运行中、IME 恢复（讯飞 FlyIME） |

## 4. 已知边界（UNKNOWN / 不做）

- **L3 后台异步**：`spawn node EACCES`（Android 无 `node` 可执行 + 私有目录 SELinux 拒 exec）⇒ 维持 D26 的「不做」。
  要在 Android 上用异步需上游/补丁支持（node shim 或 `runnerLaunchers` 包装），本轮未做。
- **模型行为依赖**：本轮的 `async:false` 是**提示词显式要求**（工具默认 async-on）。移动端口径若要稳定，需要
  用户/项目指令固定这一要求（阶段 2 工作项）。
- **手机侧未装 v1.2.38**；`setStatus/setWidget` 卡片行在本轮仍未观测（标题行正常）。
