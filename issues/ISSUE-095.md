# ISSUE-095 — 重命名会话在 UI 上完全不可见（`set_session_name` 生效但两处标题都不读名字）

> 立项：2026-10-10（批次 D「重命名/克隆/分叉逐项」真机取证时发现，平板 v1.2.17）。
> 状态：✅ **已修复 + 真机验证（v1.2.19 / 208）**。
> 证据：`_scratch/paid-batch-a-2026-10-10/README.md` §10.2（`shots/pd6_*`、`shots/pd7_*`、`shots/pd8_*`）。

## 1【做什么】

**现象（FACT）**：会话页长按 → 「重命名」→ 对话框里字段回读证明输入生效（清空后为空、输入后为 `PD-RENAMED3`）
→ 点确认 → **卡片标题纹丝不动**（仍是首条用户消息 `reply with exactly EXPORTOK`）。

**根因（FACT）**：
1. `SessionManager.listSessions()` 的 `title` **只取首个用户消息**（`session_manager.dart:86-110`）；
2. 聊天页 `_sessionTitle` 同样只取首条用户消息（`chat_page.dart:153-162`）；
3. pi 侧其实**真的落盘**了名字：`set_session_name` → `appendSessionInfo(name)` 追加
   `{"type":"session_info","id","parentId","timestamp","name"}`；`getSessionName()` **从后往前取最后一条**
   （engine bundle `chunks/chunk-H33F2TZD.js`）；`get_state` 回执里**本来就带 `sessionName`** —— App 一个字都没用。

⇒ 用户视角：**重命名功能完全无效**（这正是「文件里有名字、界面里没有」的经典假失败）。
⇒ **同时反证**：rename RPC 一直是成功的（旧版改的名字在新版列表里立刻显示出来）。

## 2【怎么改的】

- **`session_files.dart`**（纯函数，可测）：`sessionNameFromLines(lines)`（取**最后**一条非空 `session_info.name`，
  与 pi 同口径；坏 JSON / 被截断半行跳过）＋ `sessionNameFromTail(tail)`（供只读尾部）。
- **`session_manager.dart`**：`listSessions()` 头部扫描时顺带收集 `session_info.name`；
  **扫不到就只读文件尾部 16KB** 再找（不整份读，沿用 ISSUE-040 的取舍）；`title` = **名字优先**，其次首条用户消息；
  结果新增 `name` 字段。
- **`chat_page.dart`**：新增 `_sessionName`（来自 `get_state.sessionName`）；`_sessionTitle` 名字优先；
  **重命名成功后立刻 `_refreshState()` 回读** ⇒ 顶栏当场改名。
- **测试**：`session_name_test.dart` 14 条纯函数断言（逻辑测试 37/37）。

## 3【验收标准】

- [x] 已命名的会话在**列表**里显示名字（真机：`PD-RENAMED3 今天 13:27 · 3 条 · <$0.01`）。
- [x] 已命名的会话在**聊天页顶栏**显示名字（真机：顶栏 = `PD-RENAMED3`）。
- [x] 名字解析与 pi 同口径（**最后一条** `session_info`；空名不覆盖；坏行不炸）。
- [x] 闸门：analyze 0 + 逻辑测试 37/37 + 单包构建 + 三处哈希一致 + 装机 1.2.19。
- [ ] **未做**：聊天页 ⋮ 菜单里改名的**当场**回读未单独取证（本轮验证走「旧版改名 → 新版可见」路径）；
      搜索口径取舍（title 现在是名字 ⇒ 按首条消息搜不到已命名会话）未与用户确认。

## 4【被什么阻塞】

无（已闭环）。残余见 §3 最后一条。
