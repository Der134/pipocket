# ISSUE-094 — 冷启动后引擎栏「导出 HTML」报 `Bad state: 当前没有会话文件`（会话列表也无「当前会话」高亮）

> 立项：2026-10-10（批次 D 真机取证时发现，平板 v1.2.17）。
> 状态：✅ **已修复 + 真机验证（v1.2.18 / 207）**。
> 证据：`_scratch/paid-batch-a-2026-10-10/README.md` §10.1（`shots/pd3_*`、`shots/pe2_*`）。

## 1【做什么】

**现象（FACT）**：
- **A**：`am force-stop` + 重新拉起 App（冷启动）后**直接**点引擎栏「导出 HTML」⇒ `导出失败：Bad state: 当前没有会话文件`；同一时刻会话列表也**没有「当前会话」高亮**。
- **B**：先**切一次会话**再点导出 ⇒ `已导出 /data/user/0/com.pipocket.pipoc/files/pihome/exports/<id>.html` ✓。

**根因（FACT）**：`currentSessionFile` 只由 `switchSession()`（`session_manager.dart:155`）与 `newSession()`（:192）同步；
冷启动后引擎自己恢复到某个会话，但 App 侧**没有任何人写**这个字段 ⇒ 依赖它的两处（引擎栏导出、会话页高亮）都失效。

## 2【怎么改的】

- **`session_manager.dart`**：新增 `syncSessionFile()`（公开，拉 `get_state`）与 `applyState(data)`
  （用**已有** `get_state` 回执，**非空才写**，不覆盖既有值；真正的「无会话清空」仍由 switch/new 负责）。
- **`chat_page.dart`**：`_refreshState()` 拿到 `get_state` 后调 `applyState(data)`（**零额外 RPC**）。
- **`ui/engine_page.dart`**：`refresh()` 调 `syncSessionFile()`（不进聊天页、一开 App 就点导出也能用）。
- **测试**：`session_file_sync_test.dart` 9 条接线契约（逻辑测试 36/36）。

## 3【验收标准】

- [x] 冷启动后直接点引擎栏「导出 HTML」**不再**报 `Bad state`（改成引擎侧语义 `Nothing to export yet` / 或直接成功）。
- [x] 冷启动 → 发一条消息 → **不切会话**导出 ⇒ `已导出 …html`（真机 `shots/pe2_01_exported.png`）。
- [x] 闸门：`dart analyze` 0 + 逻辑测试 36/36 + 单包构建 + 三处哈希一致 + 装机 1.2.18。
- [ ] **未做**：会话列表「当前会话」高亮的**像素级**确认（只修了数据源，未做视觉判据）。

## 4【被什么阻塞】

无（已闭环）。残余见 §3 最后一条。
