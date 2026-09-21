# ISSUE-040 会话搜索——会话多了以后找得回来

## 【做什么】

会话页列表已经**跨工作区**（listSessions 递归扫全部 sessions 目录），但没有任何
过滤手段。加一个搜索框：

- `SessionManager.searchSessions(query)`：在 listSessions 结果上过滤
  **title / cwd 包含关键词**（大小写不敏感）——零新增 IO（标题本来就是首条用户消息，
  listSessions 扫描时已提取）；
- SessionsPage：标题行下加搜索框（250ms 防抖），过滤列表；搜索态下每项显示
  **cwd 短名**（跨工作区找会话时辨认用）；空结果给明确文案。

**明确不做**（记录取舍）：正文深扫（关键词出现在第 61 行之后的消息里）——需要全文
逐行 IO，会话文件可达数 MB，在 UI 线程的收益/风险比不划算；标题 = 首条用户消息，
已覆盖大多数"找回那个会话"的场景。留二期，做的话配 isolate。

## 【验收标准 checkbox】

- [x] 搜索框输入关键词 → 列表实时过滤（标题或 cwd 命中），清空恢复全量
      （真机：搜 "ok" 只剩「连通性自检…」会话；清空恢复 2 项）
- [x] 搜索态下列表项显示 cwd 短名（真机：「…/pi agent/workspace 9-21 14:40」）
- [x] 无匹配给明确文案（真机：搜 "zzz" → 「没有匹配「zzz」的会话（只搜标题与工作区路径）」）
- [x] `dart analyze` 零问题；逻辑测试全绿（6 文件）
- [x] 真机验证 PASS（2026-09-21）

### 实现说明

- 防抖 250ms（Timer），清空自动回全量列表；`SessionManager.shortCwd` 供搜索态显示；
- 正文深扫不做（理由见规格），文案里已向用户说明搜索范围。

## 【被什么阻塞】

无。

## 事实依据

- `session_manager.dart:35` listSessions（递归扫全部、头行 + 前 60 行取标题）
- `pages.dart:522` SessionsPage（列表无过滤）
