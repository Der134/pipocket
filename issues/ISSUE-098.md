# ISSUE-098 — pi 1.0.4 资产缺 `jiti` ⇒ 任何扩展加载失败并让引擎崩溃循环（assetVersion 7 回归）

> 立项：2026-10-11（手机侧 B8 复测时发现；TODO B8 ISSUE-065 残余因此无法在现资产上复测）。
> 状态：🟡 **未修（新立项）**；手机侧通过移除扩展登记已恢复引擎（FACT，见 §5）。
> 证据：`_scratch/phone-closeout-2026-10-10/`（`diag/b8_crash_diag.txt`、`diag/diagnostics-2026-10-11T04-51-11-644095.txt`、
> `b8b/b8b_engine_notrunning.png`、`shots/live_now.png`、`jiti-probe/`）；对比依据 `ISSUE-056.md:171`（0.87.1 时代 jiti 在资产里保留）。

## 1【现象（FACT）】

在 v1.2.36 / 225（assetVersion 7，pi 1.0.4）上，只要登记任意扩展文件，**引擎无法启动**：

- 引擎页：`引擎异常（已自愈 3 次）` + `错误：pi 连续崩溃，已自动重试 3 次仍未恢复。`；
- 引擎 stderr（诊断包原文，逐字）：
  ```
  Error: Failed to load extension "/sdcard/Download/pipocket-ext/uidemo2.ts": Failed to load extension: Cannot find module 'jiti'
  Require stack:
  - /data/data/com.pipocket.pipoc/files/pi-apk/dist/bundle/chunks/jiti-static-loader-E6ANQD5T.js
  Hint: Start without extensions using "pi -ne".
  ```
- **`.js` 扩展同样失败**（不是 `.ts` 特例）：同一实验里 `uidemo2js.js` 也报
  `Cannot find module 'jiti'`，Require stack 同为 `jiti-static-loader-*`；
- 移除两处扩展登记（`--extension` 卡 + `settings.extensions` 编辑器）后，手动启动 ⇒ **引擎运行中（已自愈 0 次）** ⇒ 因果成立。

## 2【根因（FACT，逐条回源）】

1. pi 1.0.4 的扩展加载路径统一走 jiti：`pi.tgz` 内 `pi-apk/dist/core/extensions/jiti-loader.js` 原文只有一句
   `export { createJiti } from "jiti";`；bundle 里另有 `dist/bundle/chunks/jiti-static-loader-*.js`。
2. pi 的 `pi-apk/package.json` 声明 `"dependencies": { "jiti": "2.7.0", … }`。
3. **但交付资产没有打包 jiti 包**：`tar -tzf pipocket/app/assets/engine/pi.tgz | grep jiti` 仅命中 4 个
   **pi 自己的 loader 文件**，没有 `node_modules/jiti/**`；`npm.tgz` 亦 0 命中。
4. 对比：`ISSUE-056.md:171` 明确「`jiti`、`typebox` 在裁剪资产里保留 ✓」（0.87.1 / assetVersion 5-6 时代）；
   ⇒ **ISSUE-079（0.87.1 → 1.0.4，assetVersion 7）重打包时丢了 jiti**。
5. 失败是**致命**的：pi 对扩展加载错误不降级，直接退出；App 自愈退避 1s/2s/4s ×3 后判异常（设计如此，本 issue 只针对资产缺包）。

## 3【影响面（INFERENCE，标注依据）】

- 任何用户按 `设置 → 扩展（重启引擎生效）→ 添加扩展文件（--extension）` 或 `extensions（本地扩展路径）` 登记扩展（.ts/.js 均算），
  **重启引擎后 App 直接不可用**（只能回到设置里删掉登记）；
- 0.87.1 时代已验证的扩展链路（ISSUE-056/065：`/uidemo2` 零 token 夹具）在 assetVersion 7 上**全部不可复现**；
- 与「信任开关」无关（本机信任已开启；错误发生在 jiti 解析层）。

## 4【建议修法（NODE_PATH 一条已真机前置实验验证，2026-10-11）】

- **B'（当前最省，已验证）**：引擎启动时注入 **`NODE_PATH=<含 `jiti/` 的目录>`**（例如 `<support>/npm/node_modules`；安装任一依赖 jiti 的包后即存在，或随资产补一份）。
  本机用**同一个 pi 1.0.4 bundle** 做 A/B：
  原样 ⇒ 逐字复现 `Cannot find module 'jiti'`（require stack = `jiti-static-loader-E6ANQD5T.js`，与手机端同哈希）；
  加 `NODE_PATH` ⇒ **扩展加载成功**（`get_commands success=true`，stderr 空）。App 侧 `engine_service.dart:294-313` 已有 `extraEnv` 注入通道。
- A（上游布局修法）：重打包 `pi.tgz` 时把 `node_modules/jiti`（2.7.0）带进 `pi-apk/`；同时回扫 `package.json` 里其余
  `dependencies` 是否也有「声明但未打包」的项（用一个「依赖清单 ↔ tgz 成员」对账脚本固化，防再漏）。
- C：让 pi 对扩展加载失败**降级为非致命**（记错误、继续启动）——属上游行为，需评估；不做也不影响 B'。
- 验收（取 B' 或 A 时）：真机上登记 `fixtures/uidemo2.ts` → 引擎能启动且 `/uidemo2` 被转发（零 token）；
  无扩展时启动路径不回归（对照本 issue 的恢复实验）。

## 5【本机恢复实验（FACT，2026-10-11）】

1. `extensions` 编辑器写入 `/sdcard/Download/pipocket-ext/uidemo2js.js` → 冷启动后仍 `1 项`（持久化正常）；
2. 引擎仍崩（`.js` 走同一 jiti loader）；
3. 清理：`--extension` 卡删除 `uidemo2.ts` + 编辑器清空（回读 `0 项`）+ 删设备夹具目录；
4. 手动启动 ⇒ **引擎运行中（已自愈 0 次）**。

## 6【关联】

- `ISSUE-056.md`（扩展链 origin、0.87.1 jiti 保留记录）、`ISSUE-065.md`（手机侧清除语义复测被本 issue 阻塞）、
  `ISSUE-079.md`（1.0.4 资产换代）；
- TODO B8 残余、A11 残余（v1.2.14→ 累积改动复测点）。

## 7【阻塞面补充（2026-10-11，团队协作侦察）】

- 任何第三方扩展包都被本 issue 阻塞 ⇒ 包括用户级热门包 **`pi-subagents`（v0.77.0，团队协作）**：
  本机 RPC 实测其 `get_commands` 注册 19 条命令（17 条 subagent）、`/subagents-doctor` 零模型调用可执行；
  但 App 的 assetVersion 7 上只要登记扩展就会崩溃循环（本 issue §1/§5）。
- 修好本 issue 是「团队协作可行性」L1（同进程前台子代理）的**硬前置**；详见
  [RESEARCH.md](../../RESEARCH.md) **R18** 与 `_scratch/pi-subagents-recon-2026-10-11/README.md`。
