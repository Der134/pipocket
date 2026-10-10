# PiPocket 交付版本清单 — v1.2.18 (207)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10。
> 本批 = **ISSUE-094 修复：冷启动后引擎栏「导出 HTML」报 `Bad state: 当前没有会话文件`**（批次 D 真机取证时发现）。
> 证据包：`_scratch/paid-batch-a-2026-10-10/README.md` §10（+ `shots/pd3_*`、`shots/pe2_*`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.18 / 207** |
| 产物 | `pipocket-v1.2.18-arm64-release.apk` |
| 体积 | **72,294,422 B** |
| sha256 | `C5B049E876B88A5070923B8A8D4A294C1E2EB5AB700FB2CB032EE10CBE52DDD5` |
| 装机 | 平板 `02888C1205441540`：**versionName=1.2.18**（覆盖安装，数据保留） |

产物复核：与 v1.2.17 哈希不同 ✓；`releases/` **双读一致** ✓；`zipfile.testzip()` = None ✓；与构建镜像一致 ✓。

## 2. 缺陷与修复（ISSUE-094）

**FACT（真机 A/B，v1.2.17）**：
- **A** 冷启动后**直接**点引擎栏「导出 HTML」⇒ `导出失败：Bad state: 当前没有会话文件`；会话列表也没有「当前会话」高亮；
- **B** 先切一次会话再点导出 ⇒ `已导出 /data/user/0/com.pipocket.pipoc/files/pihome/exports/….html` ✓
  ⇒ 判据：`currentSessionFile` 只有 `switchSession`/`newSession` 会写（`session_manager.dart:155,192,201`），**冷启动后无人写**。

**修复（外科手术式，零额外 RPC 优先）**：

| 文件 | 改动 |
|---|---|
| `lib/session_manager.dart` | 新增公开 `syncSessionFile()`（拉 `get_state`）与 `applyState(data)`（用**已有**回执，非空才写，避免覆盖既有值） |
| `lib/chat_page.dart` | `_refreshState()` 解析 `get_state` 后调 `_sess.applyState(data)`（**零额外 RPC**） |
| `lib/ui/engine_page.dart` | `refresh()` 调 `_sess.syncSessionFile()`（用户不进聊天页、一开 App 就点导出也能成功） |
| `test/logic/session_file_sync_test.dart` | **新增 9 条接线契约**（两条入口存在、applyState 非空才写、聊天页在 get_state 之后调用、引擎页 refresh 调用、导出判据未改） |

**真机验证（FACT，v1.2.18）**：
① 冷启动直点导出 ⇒ 错误从 App 侧 `Bad state:` 变为**引擎侧** `export_html 被引擎拒绝：Nothing to export yet - start a conversation first`
（⇒ `sessionFile` 已有值、请求真的发到引擎）；
② 冷启动 → 发一条消息 → **不切会话**直接导出 ⇒ `已导出 …/exports/2026-10-10T05-21-45-119Z_01a12442….html` ✓（会话卡同时出现「已导出」标记）。

## 3. 闸门

```
dart analyze      → No issues found!                                   ✅
逻辑测试          → 36/36 全部通过（+session_file_sync_test 9 条）      ✅
构建（前台/镜像） → √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB)  EXIT=0  ✅
产物 / 装机       → 双读 + zip + 镜像一致；平板 1.2.18 覆盖安装          ✅
```

## 4. 未验证（如实）

1. 会话列表「当前会话」高亮的**视觉**判据未取证（我的文本过滤取不到高亮表达方式）——仅修了数据源（同一 `currentSessionFile`），未做像素级确认。
2. 聊天页 ⋮ 菜单里的「导出 HTML」入口在冷启动下的回执未捕获到 toast（UNKNOWN，不判定）。
