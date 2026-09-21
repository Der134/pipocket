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

- [ ] 全新安装（`pm clear` 后）→ 资产未安装 → 安装 → marker 为 JSON 且含 assetVersion
- [ ] 模拟升级：手工把 marker 改成 `"assetVersion": 1`（或旧文本格式）→ 引擎页显示
      「需重装资产」，启动按钮置灰且原因可执行
- [ ] 点重装 → force 解压完成 → marker 版本与 manifest 一致 → 可正常启动引擎
- [ ] 老格式 marker（`pi runtime extracted: N files` 文本）→ 判定 needsUpdate，不崩
- [ ] `dart analyze` 零问题；真机验证以上路径

## 【被什么阻塞】

无。但与 ISSUE-030/031 同批构建，真机验证合并进行。

## 事实依据

- `engine_setup.dart` 全文（assetsStatus / extractPi / ensureLibs 现状）
- `pages.dart:44/142/193`（_installAssets 与引擎页按钮接线点）
- `engine_service.dart:56-69`（assetsReady ValueNotifier，UI 消费点）
- 评审报告 `docs/app-improvement-plan-2026-09-21.md` §2 C3
