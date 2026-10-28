# PiPocket 交付版本清单 — v1.4.4 (253)

> 生成：2026-10-28。**状态：平板已装 release**（2026-10-29 00:09:58 覆盖安装、数据保留）；
> 手机未装（仍 v1.4.3 / 252）。前置交付 v1.4.3 / 252；本版为**会话批量多选与四项批量操作**。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.4.4 / 253** |
| release APK | `pipocket-v1.4.4-arm64-release.apk` · **77,876,582 B** |
| release APK sha256 | `60c6f7c41998f9a18e3fb3f85ec93304f98d118f1dbec6ef5a6b35c2037eca2c` |
| zip 完整性 | `zipfile.testzip()` = None（439 entries） |
| 引擎 | assetVersion 12 / pi 1.3.0 / Node 26.4.0（未变） |
| 闸门 | `dart analyze` **0**；逻辑测试 **56/56**（新增 `session_selection_test`，12 条断言） |
| 构建 | 镜像 `F:\workspace\pipocket-rel-build\app`，`flutter build apk --release --target-platform=android-arm64 --no-pub`；首建 Gradle **80.1s**、修复前缀尾空格后重建 **32.1s**，两次均 `√ Built build\app\outputs\flutter-apk\app-release.apk` |
| 装机 | 平板 `02888C1205441540`：1.4.4/253 @ 2026-10-29 00:09:58；`firstInstallTime=2026-09-26 12:41:19` 未变；设备回拉 `base.apk` 同哈希 |
| AAB | **本轮未打**（只做 APK 装机验证；Play 提审材料仍为开放项） |

## 2. 本批变更（相对 v1.4.3 / 252）

1. **会话批量多选**：新增纯逻辑 `SessionSelection`（进入/切换/全选/裁掉不可见项/退出）与
   `test/logic/session_selection_test.dart`（先 RED 后实现）。
2. **会话列表**（`ui/sessions_page.dart`，同时服务「会话」页与平板聊天窗左侧会话列）：
   - **长按**会话卡进入多选并选中该项；多选态点按卡片切换选中；卡片带勾选圈与强调描边。
   - 顶栏变「已选 N / 全选（已全选时变取消全选）/ 取消」；底部操作条：**删除 / 导出 / 克隆 / 重命名**；
     仅选中 1 个时额外显示**更多**，保留原有单会话菜单（继续/重命名/克隆/分叉/导出 HTML/删除）。
   - **批量删除**：确认框列出前 3 个标题与剩余数量；逐个删文件；若含当前会话则新建空会话重新锚定。
   - **批量导出**：逐个切过去导出 HTML，打包为一个 ZIP 后走系统「另存为」（SAF 一次只能存一个文件）。
   - **批量克隆**：逐个切换克隆；**批量重命名**：填前缀后逐个追加；两者结束后切回原当前会话。
   - 操作期间显示「正在克隆 2/2…」等进度并禁用卡片/操作；搜索或工作区过滤后自动裁掉不可见选中项。
3. **重命名成功位**：`SessionManager.renameSession` 补 `_ensureRpcOk`（引擎拒绝不再被当成改名成功），
   并用 `finally` 保证 `backTo` 仍会切回。
4. **重命名前缀保留尾空格**：`_askPrefix` 原来对输入 `trim()`，会把「归档 · 」的尾空格吃掉（变成「归档 ·标题」）；
   改为只拒绝空白输入、原样返回前缀。首建 APK 已装后复测发现该问题 ⇒ 修复并重建（最终产物 `60c6f7c4…`，首建 `5586639f…` 已取代）。
5. 全页会话头部文案追加「长按会话可多选」；`theme_fidelity_test` 的 aurora 选中卡断言随多选卡口径更新。

## 3. 验证

### 3.1 本地闸门
- `dart analyze` = `No issues found!`。
- 逻辑测试 **56/56**（`tools/run-logic-tests.ps1`，`exit=0`）；新增 `session_selection_test` 12 条断言。
- `aapt2 dump badging`：`versionCode='253' versionName='1.4.4'`，minSdk 24 / targetSdk 36 / arm64-v8a。
- APK `zipfile.testzip()` = None；构建前后哈希不同（v1.4.3 `0afc0fb5…` → 首建 `5586639f…` → 修复后最终 `60c6f7c4…`）。

### 3.2 平板（`02888C1205441540`）
- **两次安装（同一版本号，最终以第二次为准）**：
  - 首建 `5586639f…` 于 `2026-10-28 23:49:13` 覆盖装 ⇒ 完成四项批量操作、全选/取消全选、单选中「更多」、整页布局全测；
  - 修复前缀尾空格后重建 `60c6f7c4…` 于 `2026-10-29 00:09:58` 覆盖装 ⇒ 复测「前缀带尾空格」重命名与删除。
- 两次安装 `firstInstallTime=2026-09-26 12:41:19` 均未变（数据保留）；最终设备回拉 `base.apk` = 镜像 = `releases/` = `60c6f7c4…`。
- 真机路径（首建）：长按进入多选 → 已选 1/2 → 批量克隆 2 → 前缀重命名 2 → 导出 ZIP（2 个 HTML，
  380,522 / 366,994 B，`testzip=None`）→ 批量删除 2 → 回到 9 行可见列表、无 `probe` 残留；
  全选 = 64（当前过滤全部会话），取消全选后四个操作禁用；单选中「更多」菜单 6 项完整；整页布局同样通过。
- 最终重建复测：克隆 1 个 → 前缀输入 `probe `（尾空格）→ 标题为 `probe Count from 1 to 300…`（空格保留）→ 批量删除 1 → 无 `probe` 残留。
- 批量切换会话后均切回原当前会话「Count from 1 to 300」；收尾点「新建」回到「新会话」，工作区不变。
- 日志：Flutter exception/overflow/assert 0 命中。**零模型调用**（未发送提示词）。
- 证据：`_scratch/batch-select-2026-10-28/`（README + shots + uiautomator XML）。

### 3.3 未覆盖 / UNKNOWN
- 批量删除**包含当前会话**的分支未实测（代码路径：`newSession()` 重新锚定）。
- 引擎流式中途执行批量克隆/导出未测。
- 手机端未装 v1.4.4（仍 1.4.3 / 252）。
