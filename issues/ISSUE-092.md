# ISSUE-092 — 引擎栏「工作区」卡跨工作区操作后不刷新（+ 切换会话是否应同步工作区的 UNKNOWN）

> 立项：2026-10-10（平板端全量交付闭环，功能面零成本回归时发现）。
> 状态：✅ **已修复 + 真机 A/B PASS（2026-10-10，v1.2.15 / 204）** —— 用户拍板：**「切换会话应同步工作区」**（B 选 (a)），
> 并一并修 A（卡片刷新）。代码里程碑见 [../releases/VERSIONS-v1.2.15.md](../releases/VERSIONS-v1.2.15.md)。
> 证据：`_scratch/tablet-closeout-2026-10-10/README.md` §10（+ `shots/op18_*.png`、`shots/op15_03_switch_to_default.png`）。

## 0【结论（2026-10-10 修复）】

| 项 | 处置 | 落点 |
|---|---|---|
| **A** 卡片不刷新 | 引擎页 `attach/detach` 订阅 `sessionChanged`；新增 `refreshWorkspace()` 只重取工作区 + 会话数，`refresh()` 复用 | `ui/engine_page.dart` |
| **B** 切会话不同步工作区 | `switchSession()` 成功位校验后、`sessionChanged++` 前 → `_syncWorkspaceForSession(path)`：读目标会话头行 cwd，按**纯函数** `workspaceToSync` 判据写 `setCurrentPath` + `cwdOverride` + `_enteredPath` | `session_manager.dart`、`session_files.dart` |
| 回执口径 | `importSessionFile` 改为**切换前**记录当前工作区（否则「（已同步）」永远不显示）+ 幂等兜底 | `session_manager.dart` |

**真机 A/B（零成本，每阶段断言方向 + 归一化尾两段）**：①`/cd` default ⇒ 两处 `pi agent/default` ✅；
②`/cd` Download ⇒ 两处 `0/Download` ✅；③**工作区 = Download 时切到 `pi agent/default` 组会话 ⇒ 两处同变 `pi agent/default`** ✅（修复判据）；
④ 还原 ✅。闸门：analyze 0 / 逻辑测试 **34/34**（+`session_workspace_sync_test`）/ 单包构建 / 装机 1.2.15。

**仍开放（UNKNOWN，未计入 PASS）**：引擎**进程实际 cwd** 无零成本回读手段（本轮判据 = App 侧两处 UI 一致，
依据 pi `switch_session` 采用目标文件头 cwd 的既有结论）；`renameSession` 跨工作区瞬时双切未取样；手机侧未装机。

---

## 1【做什么】（原始立项文本，保留）

两件事，须一起拍板（它们同源：**页头 / 引擎卡 / 引擎真实 cwd 三者的口径**）：

1. **A（显示陈旧，推荐修）**：`/import` 或 `/cd` 等**改变工作区**的操作之后，
   引擎栏「工作区」卡（`engine_page.dart:161-171` 的 `_ws.currentPath()`）**不刷新**，仍显示旧路径；
   同一屏里聊天页头（`chat_page.dart:1891-1895` 的 `_svc.cwdOverride`）**已是新路径**。
   ⇒ 二选一：(a) 让引擎页订阅工作区/会话变更通知并 `refresh()`；(b) 若确认卡片语义就是「引擎 cwd」，改文案或改数据源。
2. **B（口径待定）**：会话列表 `_continue` → `SessionManager.switchSession` 只发 RPC，
   **不同步** `WorkspaceManager.currentPath()` / `cwdOverride`；而 pi 侧 `switch_session` 会采用**目标文件头行的 `cwd`**
   ⇒ 选了**别的分组**的会话后，「页头显示的 workspace」与「引擎实际 cwd」可能不一致。
   ⇒ 二选一：(a) 切换会话时一并 `enterWorkspace(目标 cwd)`（与 §5.1「工作区链路不可漂移」一致，但会连带换工作区）；
   (b) 明确「页头 = App 级工作区，引擎 cwd 由 pi 会话决定」并在文案上写清（不动代码）。

## 2【验收标准】（✅ = 2026-10-10 v1.2.15 已达成）

- [x] A：任一改变工作区的操作（`/cd`、跨工作区 `/import`、**切会话**）后，**同一屏内**「聊天页头路径」与「引擎栏工作区卡路径」**一致**；
      判据 = 真机 `uiautomator dump` 双节点取尾两段逐字相同（本轮 `op18` 四阶段全 PASS）。
- [x] A 回归：非跨工作区操作（同组会话切换、引擎启停、主题切换）不引起卡片异常（`workspaceToSync` 同值 ⇒ 不写、不抖；9 条纯函数断言）。
- [x] B：按 **(a)** 落地——「切换会话后页头 = 目标会话 cwd」有真机证据（`op18` 步骤 ③），且既有会话操作未改（菜单六项 + 删除仍 PASS，见 v1.2.14 证据 §4）。
- [x] 闸门：`dart analyze` 0 + 逻辑测试 **34/34** + 单包构建 + 装机 1.2.15 + 产物三处同哈希。
- [ ] **残余（未计 PASS）**：引擎**进程实际 cwd** 的独立回读（缺零成本只读命令）；`renameSession` 跨工作区瞬时双切样本；手机侧装机。

## 3【被什么阻塞】

- ~~阻塞 = 需要用户拍板~~ ⇒ **已拍板（2026-10-10）：「切换会话应同步工作区」**；代码侧无技术阻塞，已落地并复验。
- 依赖信息（已具备）：`session_manager.dart:298-304`（import 同步两处）、`session_manager.dart:355-393`（`enterWorkspace`）、
  `sessions_page.dart:385-404`（`_continue`）、`engine_page.dart:161-171`（卡片数据源）。

## 4 证据（FACT / INFERENCE 分开）

- **FACT**：`/import` 跨工作区 fixture 后，页面回执「已导入并切换 … 工作区：`/storage/emulated/0/Download`（已同步）」，
  聊天页头 = `…/0/Download`；**同一屏**引擎栏工作区卡仍为 `/storage/emulated/0/pi agent/default`（`op3_02_import_mcp.png`）。
- **FACT**：随后选 `pi agent/default` 组的会话 `hi`，页头**仍** `…/0/Download`（`ws1_hi.png`）。
- **FACT**：把 App **重启**后，引擎栏工作区卡显示 `/storage/emulated/0/Download`（`ws3` 探针输出：
  节点 `(2495,950,3165,1215)` 原文 `工作区 /storage/emulated/0/Download …`）⇒ 持久值确已是 Download。
- **INFERENCE**：故 A 属**显示陈旧**（卡片未在变更后重取），不是持久层错；被推翻条件 = 若重启后仍显示旧值，则应改判为持久层未写。
- **UNKNOWN**：引擎进程**实际** cwd 在选中 `hi` 之后是哪一个（缺证据：需要能回读 cwd 的零成本探针，
  例如给 `/cd` 加只读子命令或从 `get_tree` 载荷取 cwd）；判定方法 = 加一条只读 RPC/本地命令后复测。
