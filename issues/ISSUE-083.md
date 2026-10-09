# ISSUE-083 F3：会话命令面补齐（`/import`、`/tree`）

> **状态**：✅ **已落地 + 真机验证（2026-10-09，v1.2.2 / 191；代码 HEAD `dbee316`）**。
> 闸门：`dart analyze` 0 / 逻辑测试 **29/29 文件**（新增 `session_files_test`，46 断言）/ 单包前台构建 `√ Built … (68.9MB)` /
> 平板覆盖安装 `Success`（数据保留）/ 截图非白比 0.7755–0.9995（11 张）。
> 真机：`/tree` 空会话 `2/1/0/2`、**含分叉会话 `4/2/1/3/1`**；`/import` 成功（标题=首条消息、头 `3 条`、`$0.00`、
> 回执含落位路径）、失败可读回执、**跨工作区导入 ⇒ 工作区同步（`…/0/Download`）**、会话列表可见；
> 验完删除探针会话与 `/sdcard` fixture（设备还原）。证据 `_scratch/f3-verify-2026-10-09/README.md`；
> 交付记录 `releases/VERSIONS-v1.2.2.md`。
> **定位**：功能书 §6.7:698-704。App 的本地命令表当前只有 `/cd /pwd /ws /help`（`local_commands.dart:27-33`）；
> pi 的 24 个内置斜杠命令里（`dist/core/slash-commands.js:2-27`）**`/import`、`/tree` 在 App 侧完全没有对应入口**。
> **硬约束**：D12 零额外 token（两条命令都走 App 本地 + RPC，零模型调用）；D21 UI 冻结（只做增量，不动既有主视图）；
> D7 两条通道分离（RPC 帧通道，不混 CLI）。
> **来源**：用户 2026-10-09 选定（根 `TODO.md` §7 F3）；功能书 §6.7:698-704。

---

## 1. 背景：pi 侧语义与 RPC 可表达性（全部回源实测）

### 1.1 pi 的两个内置命令（TUI）

`dist/core/slash-commands.js`：

| 命令 | 原文描述 | 行 |
|---|---|---|
| `tree` | `Navigate session tree (switch branches)` | `:5` |
| `import` | `Import and resume a session from a JSONL file` | `:9` |

### 1.2 RPC 命令表（33 项）能表达多少（`dist/modes/rpc/rpc-mode.js`）

- **`/import`：没有对应命令**（全表无 import/resume）。但**可以拼出来**：
  会话文件 + `switch_session`（`rpc-mode.js` case）；pi 的 `switch_session` 会**采用目标文件头行的 `cwd`** 重建 runtime
  —— 这正是 App 既有「机制 1」（`session_manager.dart:240-243`，真机实测过的通道）。
  落位规则已有纯函数：`workspace_paths.dart:15-18` `sessionSlug(cwd)` = `<pihome>/sessions/--<cwd 去首斜杠、把 / : \ 换成 ->--`。
- **`/tree`：只能拿到数据，拿不到「就地切分支」**：
  - **有** `get_tree`（`:case "get_tree"` → `{tree, leafId}`）、`get_entries`、`get_fork_messages`、**`fork`**；
  - **没有** `navigate_tree`：pi 的 `AgentSession.navigateTree()`（`core/agent-session.js:3185` 起，注释原文
    *"Unlike fork() which creates a new session file, this stays in the same file."*）只经由
    `commandContextActions.navigateTree` 暴露给**扩展**（`rpc-mode.js:240-248`），**不在 RPC 命令 switch 里**。
  - `fork`（RPC）走 `runtimeHost.fork(entryId)` = **另存为新会话文件**（`:case "fork"`）。

### 1.3 树结构（`core/session-manager.js`）

- 条目 = append-only 树：每条有 `id`/`parentId`，`leaf` 指针记当前位置（`:624-626`）；
  `branch(id)` 把 leaf 移到更早的条目以开新分支（`:1161-1166`）——**该 API 未暴露给 RPC**。
- `getTree()` 返回 `[{entry, children[], label?, labelTimestamp?}, …]`（根数组，子节点按时间排序，`:1115-1151`）。

## 2. 【做什么】

1. **纯 Dart 层**（`app/lib/session_files.dart`，无 Flutter 依赖）：
   - `parseSessionHeader(firstLine)` —— 首行必须是 `{"type":"session",…}` 且带非空 `cwd`，否则 null；
   - `importTargetPath(...)` —— `<sessionsRoot>/<slug(cwd)>/<原名>`，重名自动 `-2/-3…`；
   - `summarizeSessionTree(data)` + `sessionTreeText(...)` —— 由 `get_tree` 结果汇总：条目数 / 分支端点 / 分叉点 /
     当前分支（根→叶）长度 / 当前叶之后是否还有其它分支。
2. **服务层**（`session_manager.dart`）：`importSessionFile(path)`（校验 → 落位到 sessions 目录 → `switch_session` →
   同步工作区链路）、`treeOverview()`（`get_tree` → 纯函数文案）。
3. **命令面**（`local_commands.dart` + `chat_page.dart`）：新增 `/import <文件路径>`、`/tree`，
   沿用既有本地命令机制（零模型调用）；流式输出中拒绝 `/import`（与 `/cd` 同口径：`switch_session` 会换掉 runtime）。
4. **逻辑测试**（`app/test/logic/session_files_test.dart`）：头行校验 / 落位与重名 / 树汇总。
5. **文档与闸门**：本文件 + INDEX、`TODO.md` §7.1、`CHANGELOG.md`、交付记录；analyze 0 + 逻辑测试全绿 + 单包构建 + 真机。

## 3. 【验收标准】

- [x] `/import <路径>`：真机导入一份 `.jsonl` ⇒ 聊天页切到该会话、会话列表出现该条、**零模型调用**（`$0.00`）
- [x] `/import` 失败闭合：文件不存在 ⇒ 可读回执（`✘ 导入失败：文件不存在：…`）；首行非 pi 会话 / 引擎未运行 ⇒ 同类回执（代码路径）
- [x] `/import` 导入**跨工作区**会话（header.cwd ≠ 当前工作区）⇒ 工作区链路同步（`…/0/Download`（已同步））
- [x] `/tree`：真机输出树概览（条目数/分支端点/分叉点/当前分支长度），与 `get_tree` 原文一致（空会话 `2/1/0/2`）
- [x] `/tree` 在**有分支**的会话上给出正确数字（fixture 含 1 处分叉 ⇒ `4/2/1/3/1`；比 fixture 多 1 条系 pi 追加的非消息条目）
- [x] `helpText()` 列出两条新命令；`dart analyze` 0；逻辑测试全绿；单包构建 + 覆盖 `releases/` + 平板装机 + 截图非白 > 0

> 未勾选项：无。**未验证项**见 §6（重名 `-2` 分支 / 相对路径分支 / 超大会话 `/tree` 耗时 / 手机侧装机）——**不计入 PASS**。

## 4. 已知不可达（如实登记，不当缺陷）

- **TUI `/tree` 的「就地切换分支」在 RPC 不可达**：`navigateTree` 只给扩展（§1.2）。App 侧能做的是
  「只读树概览」+ 经 **`fork` 另存为新会话文件**切分支（即既有的「长按消息 → 分叉」）。
  要达到 TUI 等价行为，需**自写 pi 扩展**并随资产分发（`commandContextActions.navigateTree` 可用），
  该路线**本项不做**，登记为后续可选项。
- `get_tree` 的 `tree` 承载全部条目（大会话体积大）：本项只做**计数与路径**，不做树的可视化渲染。

## 5. 证据

- 命令面：`dist/core/slash-commands.js:5,9`；`dist/modes/rpc/rpc-mode.js`（`get_tree`/`fork`/`switch_session` case）；
  `dist/modes/rpc/rpc-mode.js:240-248`（`navigateTree` 仅给扩展）；`dist/core/agent-session.js:3185` 起（`navigateTree` 注释）；
  `dist/core/session-manager.js:624-626,1115-1151,1161-1166`。
- App 侧：`app/lib/session_manager.dart:144-150,203-218,240-287`、`app/lib/workspace_paths.dart:15-18`、
  `app/lib/local_commands.dart`、`app/lib/chat_page.dart:743-821`。
- 本机解包路径与复现命令：`_scratch/pi-dist-inspect-2026-10-09/README.md`。

## 6. 未知 / 残余（不得当结论引用）

- [ ] `/import` 的**重名 `-2` 落位分支**：单测覆盖（`importTargetPath` 断言），真机未构造同名文件。
- [ ] `/import` 的**相对路径**分支：真机只走绝对路径（`resolveToAbsolute` 有既有单测）。
- [ ] **超大会话**的 `/tree` 耗时未测（`get_tree` 返回全部条目，本轮会话仅数条）。
- [ ] `/import` 导入**引擎正在流式输出**时：已按 `/cd` 同口径拒绝（代码路径），真机未构造该时序。
- [ ] 手机侧（PMA110）装机未验。
- [ ] **设计限制（非缺陷）**：TUI `/tree` 就地切分支不可达（§4）。
