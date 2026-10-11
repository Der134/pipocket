# PiPocket 交付版本清单 — v1.2.37 (226)

> 生成：2026-10-11。本批 = **ISSUE-098 修复（pi 资产补 `jiti`）+ 团队协作前置打通**：
> ① `pi.tgz` 重打包，补 `pi-apk/node_modules/jiti@2.7.0`；`engine_manifest.json` assetVersion **7 → 8**（pi 仍 1.0.4）；
> ② 真机验证：扩展（`.ts`）可加载、引擎稳定运行、扩展命令 `/uidemo2` 执行成功（零 token）；
> ③ 顺带取得「团队协作」可行性实证：**同一个 pi 1.0.4 + 新资产可直接加载 `pi-subagents`（19 条命令）**。
> 证据包：`_scratch/pi-subagents-stage0-2026-10-11/`（`stage0*.txt`、`shots/`）、`_scratch/pi-subagents-recon-2026-10-11/`（`probe_*.out.txt`、`pi104_jiti_experiment.md`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.37 / 226** |
| 产物 | `pipocket-v1.2.37-arm64-release.apk` · **72,760,962 B** |
| sha256 | `23334D3ADE3CB43DF9B69145C975A67760C12A8FDFE850348C457B3CDF0FE231` |
| 内嵌资产 | `pi.tgz` sha256 `6069A859E49A1C1051997D72A5943D7A4D676B59DDCB1EEE9948A84BBFF4EF2A` · 9,652,448 B（旧 8.80 MB → 新 9.21 MB，+`node_modules/jiti`） |
| 装机 | 平板 `02888C1205441540` ✅（覆盖安装，数据保留，`lastUpdateTime=2026-10-11 07:28:30`）；**手机 `3B1647011PA00000` 本轮未接入 ⇒ 待补装** |
| 三处同哈希 | 构建镜像 `app-release.apk`（07:26）= `releases/` 副本（双读一致 + `zipfile.testzip()` = None）= 设备 `pm path` 拉回 `base.apk` ✅ 三处均 `23334D3A…` |

## 2. 改动

### 2.1 `pi.tgz` 重打包：补 `node_modules/jiti@2.7.0`（ISSUE-098 修法 A）

- 依据（FACT）：`pi-apk/package.json` 声明 `"jiti": "2.7.0"`，扩展 loader `dist/bundle/chunks/jiti-static-loader-E6ANQD5T.js`
  解析 `jiti` 时从 **pi 包自身目录**向上查找 ⇒ 旧资产（无 `node_modules`）必然 `Cannot find module 'jiti'`，
  而扩展加载失败对 pi 是**致命**的（进程退出 → App 自愈 3 次后判异常）。
- 修法：按上游布局把 `jiti` 打进 `pi-apk/node_modules/jiti`；本地用**同一 pi 1.0.4 bundle** 做 A/B（`probe_pi104_jiti.mjs`）：
  原样 ⇒ 逐字复现 `Cannot find module 'jiti'`（require stack 与手机端**同哈希** chunk）；补 jiti 后 ⇒ 扩展加载成功（stderr 空）。
- 未改任何 Dart 逻辑；仅 `assets/engine/pi.tgz` + `assets/engine/engine_manifest.json`（assetVersion 8）+ 版本号三处（`pubspec.yaml`、`app_version.dart` 两常量）。

### 2.2 资产升级路径（真机）

- assetVersion 7 → 8 ⇒ 引擎页出现横幅「引擎资产已过期…」+ 按钮 `重装引擎资产`；点按后 re-extract，`assetVersion 8` 生效（横幅消失、hero 由「引擎未就绪（先安装资产）」变「引擎已停止」）。
- 前提纪律：**必须在引擎已停止时点按**（横幅原文即此口径）。

## 3. 真机验证（FACT，平板；零 token）

| # | 判据 | 结果 |
|---|---|---|
| 1 | 资产重装生效 | 横幅消失 + hero `引擎已停止`（marker = 8） |
| 2 | 扩展登记（`.ts`） | 设置 → `extensions（本地扩展路径）` = `/sdcard/Download/pipocket-ext/uidemo2.ts`，回读 **1 项** |
| 3 | **引擎可运行（ISSUE-098 判据）** | 启动后 **`引擎运行中`**、`扩展命令 ×3`、**无崩溃/无自愈** |
| 4 | 扩展命令执行 | 聊天页发送 `/uidemo2`（零 token）⇒ 引擎卡出现 **`标题：TITLE-MARKER-7788`** |
| 5 | 交互弹层 | 夹具 confirm 上屏：`uidemo2 confirm` +「请点「取消」以验证 cancelled 路径」+ 按钮 **是 / 否** |
| 6 | cancelled 路径 | 点「否」后回引擎卡：标题保留、无 K1/W1 行（清除路径按夹具语义执行） |
| 7 | 设备还原 | 登记 **0 项**、夹具目录已删、composer 清空、引擎停止、IME 恢复（讯飞 FlyIME enabled） |

**零计费核对**：聊天页 `上下文 0% · $0.00 · 0 条` ⇒ 全程无模型调用。

## 4. 团队协作前置实证（FACT，本机预演）

- 用**同一个新 pi 资产**（pi 1.0.4 + jiti）加载 `pi-subagents@0.77.0`：`--mode rpc` 下 `get_commands` **success=true，19 条命令**（17 条 subagent），stderr 空 ⇒ **不必先升引擎**。
- `/subagents-doctor` 经 RPC 执行成功（零模型调用），报告含 `async support: available`（Windows 宿主）等运行面信息。
- 用户拍板 **B**（放开 L1 前台委派 + L2 团队页；L3 后台异步/worktree 不做）⇒ 见 `DECISIONS.md` **D24**；可行性全文 `RESEARCH.md` **R18**。

## 5. 残余（UNKNOWN / 待办）

- **手机侧 v1.2.37 未装**（设备未接入）；补装后需复跑：资产重装 + 扩展登记 + `/uidemo2`（手机侧 B8/ISSUE-065 残余随之闭环）。
- ISSUE-065 的 `setStatus/setWidget` **卡片行**在本轮未见（标题行正常）⇒ 未判定为缺陷，登记 TODO 复核。
- 扩展清单未做「依赖清单 ↔ tgz 成员」对账脚本（本轮只补了 jiti 一项）；`package.json` 其余 `dependencies` 是否还有未打包项 = UNKNOWN。
