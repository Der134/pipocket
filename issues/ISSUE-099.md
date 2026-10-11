# ISSUE-099 — 裁剪版 pi 资产缺**运行期依赖闭包漏项**（`chalk` 等）⇒ 扩展的子代理/CLI 路径加载失败

> 立项：2026-10-11（阶段 1 真机跑 `subagent` 前台委派时发现；v1.2.37 修 jiti 后暴露的第二层缺包）。
> 状态：✅ **已修 PASS（v1.2.38 / 227，assetVersion 9）**。修法 = 按 dist 引用集补 17 个可运行包（跳过类型/可选原生）。
> 证据：`_scratch/pi-subagents-stage1-2026-10-11/`（`v38_scout.txt`、`diag_v38.txt`、`tools/repack_pi_asset.mjs`）。

## 1【现象（FACT）】

- v1.2.37（assetVersion 8，jiti 已修）上：
  - 扩展**能加载**（`扩展命令 ×21`）、`/subagents-doctor` **能执行**（零 token，`setStatus subagent-slash` 有起止）；
  - 但**子代理委派失败**：
    - 默认 `async:true` ⇒ 诊断包 `08:15:44 [stderr] [pi-subagents] async spawn failed: spawn node EACCES`（Android 无 `node`）；
    - 显式 `async:false`（前台，同进程）⇒ 工具卡 `subagent 执行失败 ✗`，模型原文
      `The subagent run failed — it returned an error: Cannot find module 'chalk' (a missing dependency in the pi CLI's args.js…)`。

## 2【根因（FACT）】

- 资产的 `pi-apk/` 只带 **裁剪过的 `node_modules`**（58 包 / 31.3 MB），而 `dist/**` 里仍有**未被打包（unbundled）**的代码路径
  会在运行时 `import` 裸模块（例：`dist/cli/args.js` → `chalk`；`dist/utils/syntax-highlight.js` → `highlight.js` 等）。
- 与 ISSUE-098（jiti 完全缺失）同类：**「package.json 声明了但资产没带」⇒ 运行期命中才炸**。

## 3【定量（FACT）】

- 完整依赖闭包（按 pi 1.0.4 的 `package.json` 做 `npm install --omit=dev`）= **120 包 / 96 MB** ⇒ 全量不可取。
- 静态扫描（严格 specifier 形状，排除压缩代码噪声）⇒ dist 引用但资产缺失 **17 个可运行包 / ≈9.3 MB 未压缩**：
  `chalk` `diff` `ignore` `minimatch` `semver` `yaml` `undici`(+`undici-types`) `highlight.js` `grok-mermaid`
  `hosted-git-info` `lru-cache` `proper-lockfile` `brace-expansion` `balanced-match` `graceful-fs` `signal-exit`。
- 跳过：`@types/*`（仅类型）、`bufferutil`/`kerberos`/`utf-8-validate`（可选原生加速）、`@aws-sdk/signature-v4*`（可选 CRT）。

## 4【修复（FACT，v1.2.38）】

- 脚本 `repack_pi_asset.mjs`：解包 → 静态求引用集 → 与 npm 完整闭包求传递闭包 → 只补缺失项 → **逐个 import 关键入口验证** → 重打 tgz。
- 结果：`pi.tgz` 9.21 MB → **11.48 MB**（12,037,845 B，sha256 `49762580…764F91B`）；`assetVersion 8 → 9`；pi 仍 1.0.4。
- 本地验证：6 个入口 import **全 OK**；扩展加载复验 `uidemo2`=1 命令、`pi-subagents`=19 命令（stderr 空）。

## 5【真机验收（FACT，平板）】

- 重装资产（横幅消失，marker=9）→ 引擎 `运行中`、`扩展命令 ×21`；
- 真实 scout 委派：工具卡 **`subagent 执行成功`**、**子会话 `subagent-scout-5133c329-…-1`（11 条 · <$0.01）**、
  父会话原文「The scout agent reported the following MARKER strings:」+ 三标记全部命中（`$0.01 / 7.4k tok / 缓存 94.6%`）。

## 6【残余与边界】

- **L3 后台异步**仍未打通：`spawn node EACCES`（无 `node` 可执行 + 私有目录 SELinux 拒 exec）⇒ 属 D26 明确不做项；
  若将来要做，需上游 `runnerLaunchers`/node shim 支持。
- 资产**依赖对账脚本**仍未纳入常规流程（本次为一次性脚本）⇒ 建议下次引擎换代时固化（TODO F7 残余）。
- `dist` 里还有多少「引用但未打包」的**可选**依赖（AWS CRT / ws 原生件）未逐一验证 ⇒ UNKNOWN（不影响当前功能路径）。
