# PiPocket 交付版本清单 — v1.2.32 (221)

> 生成：2026-10-10。本批 = **A8 残余**：导入**进度反馈**（原生 → Dart 回推 + 进度弹窗）+ 「最近」路径行为核实。
> 证据包：`_scratch/paid-batch-a-2026-10-10/README.md` §28（+ `qd*`/`qe*`/`qf1` 脚本与截图）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.32 / 221** |
| 产物 | `pipocket-v1.2.32-arm64-release.apk` · **72,331,006 B** |
| sha256 | `55B43DFAB6558E65C464714791AFF053C9F59948602F0F63530D1F3D639D006E` |
| 装机 | 平板 `02888C1205441540` ✅（覆盖安装，数据保留） |

## 2. 改了什么

| 侧 | 内容 |
|---|---|
| Kotlin | 同一 `pipocket/picker` 通道**双向使用**：`copyTree` 每 **25** 个文件（`IMPORT_PROGRESS_EVERY`）在 UI 线程 `invokeMethod("importProgress", {copied})` 回推 |
| Dart `workspace_manager` | `onImportProgress` 回调 + `_ensureProgressHook()`（幂等装处理器，读 `args['copied']`） |
| Dart `dir_picker` | 导入期间显示**不可点掉**的「正在导入…」弹窗：`已拷贝 N 个文件`（300ms 轮询刷新）+ 上限提示；结束 `ticker.cancel()` 并解除回调 |

契约测试 `a8_import_progress_test`（**17 条**）⇒ 逻辑测试 **45/45**。

## 3. 验证（如实）

| 项 | 结果 |
|---|---|
| 契约 + 闸门 | ✅ analyze 0 / 45/45 / 单包构建 / 产物双读 + zip + 镜像一致 / 装机 1.2.32 |
| App 回归 | ✅ 装机后前台正常、**v1.2.32**、引擎运行中、**5 条用户会话**、`accel=1` |
| **「最近」含导入目录** | ✅ **实测已满足**（浏览器页 dump：`最近 = default / saf-import-test / Download`）⇒ 先前「导入目录不进最近」的登记**有误**（`setCurrentPath()` 本就写入 `_kRecent`） |
| **进度弹窗真机取证** | ⚠️ **未取得**：SAF 选择器导航在**残留态**下三次未到达「允许」步（选择器停在旧视图，`Download`/夹具名匹配不到），App 未回前台 ⇒ 无进度窗口截图。**不声称 PASS** |

## 4. 残余与下一步

1. **进度弹窗的真机取证**：先 `am force-stop com.google.android.documentsui` 清掉选择器状态，再从 App 干净走一遍；
   建议**顺手改善**：给 `ACTION_OPEN_DOCUMENT_TREE` 加 `EXTRA_INITIAL_URI`（指向共享存储根/Download）—— 既让用户少点几步，也让自动化有确定起点。
2. 大目录上限 5000 仍是**截断**语义（无「已截断」提示）。
3. 进度按「文件数」计数，不含字节数（超大单文件时进度跳动不明显）。
