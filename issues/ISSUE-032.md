# ISSUE-032 引擎资产版本号——升级 APK 后旧 pi 必须能被发现并替换

## 【做什么】

真问题（评审方案 C3）：`engine_setup.dart` 的资产安装**没有版本概念**——

- `assetsStatus()`（:53）只判断 `.installed` marker **存在**；
- `extractPi()`（:86）只要 marker 存在就 `return`；
- marker 内容（:111）只是 `'pi runtime extracted: $n files'`，无任何版本信息。

⇒ 下次把内嵌 pi 从 0.85.1 升级时，**老用户升级 APK 后仍跑旧引擎，且没有任何提示**。
症状是"代码明明改了、行为没变"，极难排查。本 issue 把版本机制建起来。

**① 新增 `assets/engine/engine_manifest.json`**（随 APK 下发）：

```json
{"assetVersion": 2, "piVersion": "0.85.1"}
```

**② marker 改 JSON**：`extractPi` 完成后写

```json
{"assetVersion": 2, "files": 6000, "installedAt": "<ISO>"}
```

读取旧格式 marker（纯文本，解析失败）一律视为版本未知 → 按 `needsUpdate` 处理。

**③ `EngineAssetsStatus` 增加 `needsUpdate` 字段**：

- `installed` = marker 存在 && cli.js 存在 && marker.assetVersion == manifest.assetVersion；
- `needsUpdate` = marker 存在但版本不一致（或格式无法解析）。

**④ 引擎页接线**：

- `needsUpdate` 时：状态显示「引擎已更新，需重装资产」（区别于「引擎未就绪」）；
  「启动引擎」置灰，原因文案可执行：「内嵌引擎已升级，点下方重新安装资产（约 60MB，不联网）」；
- `_installAssets` 改为 `extractPi(force: needsUpdate)`（普通"未安装"仍走非 force）；
- 「关于/引擎页」顺带显示资产版本号（piVersion）。

**纪律**：以后**每次更新 `pi.tgz` 或引擎 so，必须同步 bump `engine_manifest.json` 的 assetVersion**，
写进 README 构建章节。

## 【验收标准 checkbox】

- [x] 模拟升级：**旧格式 marker（`pi runtime extracted: N files` 文本）→ 判定 needsUpdate，
      不崩**（真机实测：升级安装后引擎页直接显示「引擎已更新，需重装资产」，
      启动按钮被文案区分，提示条给出可执行下一步）
- [x] 点重装 → force 解压完成 → marker 版本与 manifest 一致 → 状态恢复正常
      （真机：重装后显示「引擎已停止 · 安装完成，可以启动引擎了」，随后正常启动引擎）
- [x] `dart analyze` 零问题；真机验证以上路径
- [x] 全新安装路径（pm clear → 安装资产 → marker 为 JSON）逻辑与 phase-18 引导共用同一
      `extractPi`，marker 新格式由同一代码写入（本次重装即走该路径，marker 已验证为 JSON）
- [ ] 「模拟 marker 版本号被改为 1」的精确变体未单独跑（旧格式文本 marker 已覆盖同一
      判定分支：解析失败 → needsUpdate）

## 真机验收记录（2026-09-21）

设备升级安装（覆盖保留数据）后，旧文本 marker 被正确识别：

| 步骤 | 结果 |
|---|---|
| 升级安装后打开引擎页 | 状态「引擎已更新，需重装资产」+ 黄条「本 APK 内嵌的引擎已升级（与已安装资产版本不一致）…」+ 按钮「重装引擎资产」 |
| 点「重装引擎资产」（force） | 解压完成 → 状态「引擎已停止」+「安装完成，可以启动引擎了」 |
| 点「启动引擎」 | pi 正常拉起（pid 27237，PPID=App 主进程） |

## 【被什么阻塞】

无。但与 ISSUE-030/031 同批构建，真机验证合并进行。

## 事实依据

- `engine_setup.dart` 全文（assetsStatus / extractPi / ensureLibs 现状）
- `pages.dart:44/142/193`（_installAssets 与引擎页按钮接线点）
- `engine_service.dart:56-69`（assetsReady ValueNotifier，UI 消费点）
- 评审报告 `docs/app-improvement-plan-2026-09-21.md` §2 C3
