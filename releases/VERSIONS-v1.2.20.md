# PiPocket 交付版本清单 — v1.2.20 (209)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10。
> 本批 = **A9 补齐：会话列表「只看当前工作区」开关（默认关，不改变既有行为）**（用户「都做」中的非付费项）。
> 证据包：`_scratch/paid-batch-a-2026-10-10/README.md` §13（+ `shots/pa9_*`、`shots/pa10_*`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.20 / 209** |
| 产物 | `pipocket-v1.2.20-arm64-release.apk` |
| 体积 | **72,327,070 B** |
| sha256 | `5A351C90C84AFF5A92FABFA81A0A665D5347EBAA511A427D6C3F162ADB16CCB5` |
| 装机 | 平板 `02888C1205441540`：**versionName=1.2.20**（覆盖安装，数据保留） |

产物复核：与 v1.2.19 哈希不同 ✓；`releases/` **双读一致** ✓；`zipfile.testzip()` = None ✓；与构建镜像一致 ✓。

## 2. A9：会话列表按工作区过滤（补齐）

**现状核对（FACT，v1.2.19）**：**分组早已实现** —— `ui/sessions_page.dart:141,245,323` 按 `cwd` 渲染「工作区 · <cwd>」组头，
当前会话另有左侧强调条 + 主题高亮底；**过滤未实现**。

**实现（外科手术式，默认关）**：

| 文件 | 改动 |
|---|---|
| `lib/session_files.dart` | 新增纯函数 `filterSessionsByWorkspace(sessions, currentCwd, onlyCurrent)`：`onlyCurrent=false` ⇒ **原样返回同一 List 实例**（零改动）；`true` ⇒ 只留 `cwd` 与当前工作区逐字相同者；当前工作区为空/未知 ⇒ **不过滤**（保守） |
| `lib/ui/sessions_page.dart` | 新增 `_onlyCurrentWs`（**默认 false**，SharedPreferences key `sessionsOnlyCurrentWorkspace` 持久化）；`_reload()` 里在搜索之后按当前工作区（`WorkspaceManager.instance.currentPath()`，与 §5.1 单一链路同源）过滤；搜索行右侧新增开关：关时显示 **`全部工作区`**、开时显示 **`当前工作区 N/M`**（N=过滤后条数、M=过滤前总数） |
| `test/logic/session_workspace_filter_test.dart` | **新增 14 条**（关时同一实例、开时只留同工作区、无匹配⇒空、当前 cwd 为空/空白⇒不过滤、trim、会话 cwd 空被剔除 + 5 条接线契约） |

## 3. 真机验证（FACT，v1.2.20）

| 步 | 结果 |
|---|---|
| ① 默认（关） | 开关文本 **`全部工作区`**；**7 条**会话；组头 3 个（含 `/…/pi agent/default` 与 `/…/Download`） |
| ② 打开开关 | 开关文本 **`当前工作区 6/7`**；**6 条**；**组头 1 个**（`/storage/emulated/0/pi agent/default`）⇒ 异工作区那条被剔除 ✓ |
| ③ 关回 | **`全部工作区`**；**7 条**（恢复） ✓ |
| ④ 开 → **重启 App** | 仍为 **`当前工作区 6/7`**、6 条 ⇒ **持久化生效** ✓ |
| ⑤ 复原为默认关 | `全部工作区`、7 条 ✓ |
| ⑥ 清理 | 探针会话（A3SMALL）与我在 Download 误产生的空会话**均已删除**；剩 5 条全是用户会话；工作区 = `/storage/emulated/0/pi agent/default`（头栏 `…/pi agent/default` 佐证）；自动旋转恢复 |

边界如实：**当前工作区未知（`currentPath()` 为空）时不过滤**（宁可多显示）——该分支只由纯函数测试覆盖（设备上未构造该场景）。

## 4. 闸门

```
dart analyze      → No issues found!                                  ✅
逻辑测试          → 38/38 全部通过（+session_workspace_filter_test 14 条）  ✅
构建（前台/镜像） → √ Built build\app\outputs\flutter-apk\app-release.apk (69.0MB)  EXIT=0  ✅
产物 / 装机       → 双读 + zip + 镜像一致；平板 1.2.20 覆盖安装         ✅
```

## 5. 残余（如实，不计 PASS）

1. **组头可能不连续**（新观察）：列表按 `mtime` 排序而分组只看**相邻**是否同 cwd ⇒ 7 条会话出现 **3 个组头**（default/Download/default）。
   与本次改动无关（既有行为）；若要「同工作区聚在一起」需改为**按 cwd 排序再按 mtime**，属新取舍 ⇒ 待拍板。
2. **过滤作用于搜索之后**：搜索命中与「只看当前工作区」是**与**关系（同时开时可能空列表）——按设计，但未与用户确认。
3. 开关在 `pane`（四栏窄列）与整页布局下都渲染；本轮真机验证以**横屏整页 + 四栏**两种布局都观察到（截图 `pa9_01`/`pa10_01`）。
