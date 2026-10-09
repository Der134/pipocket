# PiPocket 交付版本清单 — v1.2.2 (191)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-09 21:5x。
> 本批 = **F3 会话命令面补齐**（ISSUE-083：本地命令 `/import` 与 `/tree`，两条都零模型调用）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.2 / 191** |
| 包名 / 应用标签 | `com.pipocket.pipoc` / **PiPocket** |
| 产物 | `releases/pipocket-v1.2.2-arm64-release.apk` |
| 体积 | **72,237,550 B** |
| sha256 | `5486018E0CB4786FFE103C58715D9A306A1307F75A533E7B0E9DCBC592818874` |
| 上一版 | v1.2.1 72,229,526 B sha256 `CB074D30…086B7B` ⇒ **不同**（+8,024 B） |
| 装机 | **平板** `02888C1205441540` 覆盖安装 `Success`（versionName=1.2.2 / versionCode=191，**数据保留**）；**手机 PMA110 本轮未接入** |
| 代码基线 | HEAD **`dbee316`**（`feat(session): F3 会话命令面补齐…`）——构建先行、提交紧随，`app/lib` 逐字节一致 |

## 2. 变更（ISSUE-083 F3）

### 2.1 回源结论（决定范围）

- pi 内置斜杠命令含 `tree`（`Navigate session tree (switch branches)`）与 `import`（`Import and resume a session from a JSONL file`）
  —— `dist/core/slash-commands.js:5,9`；**两者在 RPC 33 命令表里都没有同名命令**。
- `/import` **可拼出来**：会话文件 + `switch_session`（pi 采用目标文件头行 `cwd` 重建 runtime = App 既有「机制 1」）。
- `/tree` **只能拿数据**：有 `get_tree` / `get_entries` / `get_fork_messages` / `fork`；
  但**就地切分支**（`AgentSession.navigateTree()`，注释原文 *"Unlike fork() which creates a new session file, this stays in the same file."*）
  **只经 `commandContextActions` 给扩展**（`dist/modes/rpc/rpc-mode.js:240-248`），**不在 RPC 命令表**。

### 2.2 代码

- **`app/lib/session_files.dart`（新，纯 Dart）**：
  `parseSessionHeader`（首行须 `{"type":"session",…,"cwd"}`）；`importTargetPath`（`sessionsRoot/slug(cwd)/原名`，重名 `-2/-3…`，
  slug 复用 `workspace_paths.sessionSlug` ⇒ 与 pi 落位规则一致）；`summarizeSessionTree` + `sessionTreeText`
  （条目数 / 根数 / 分支端点 / 分叉点 / 当前分支长度 / 旁支条目数）。
- **`app/lib/session_manager.dart`**：`importSessionFile()`（校验 → 落位（已在 sessions 目录则原地）→ `switch_session`
  → 目标 cwd ≠ 当前工作区时同步 `WorkspaceManager` + `cwdOverride`）、`treeOverview()`；失败走返回值 + `ImportResult`。
- **`app/lib/local_commands.dart`**：命令表加 `/import <会话文件.jsonl>`、`/tree`（`helpText()` 自动收录）。
- **`app/lib/chat_page.dart`**：两条命令的本地处理（零 token 路径）；`/import` 在流式输出中拒绝（与 `/cd` 同口径）。
- **`app/test/logic/session_files_test.dart`（新，46 断言）**：头行校验 / 落位与重名 / 树汇总与容错 / 文案。

## 3. 闸门（全绿）

```
dart analyze        → No issues found!                                  ✅
逻辑测试            → 29/29 文件全绿（28 → 29：新增 session_files_test）✅
构建                → 单包 √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB) ✅
产物哈希            → 5486018E…818874，与 v1.2.1 不同                    ✅
装机                → 平板 Success；versionName=1.2.2 / versionCode=191  ✅
真机验页            → 非白比 0.7755–0.9995（11 张，均 ≫0）               ✅
/tree（空会话）     → 条目 2 / 端点 1 / 分叉点 0 / 当前分支 2            ✅
/tree（含分叉会话） → 条目 4 / 端点 2 / 分叉点 1 / 当前分支 3 / 旁支 1    ✅
/import（成功）     → 标题=首条消息、头 3 条、`$0.00`、回执含落位路径     ✅
/import（失败）     → 「文件不存在：…」可读回执（不静默）                 ✅
/import（跨工作区） → 头部路径 → `…/0/Download`，回执「（已同步）」       ✅
会话列表可见性      → 导入的会话置顶并标为当前                            ✅
设备还原            → 探针会话已删（页面命中 0）、`/sdcard` fixture 已删、工作区已切回 ✅
```

## 4. 本轮确立的口径

- **本地命令表新增两条**：`/import <文件>`、`/tree` —— 与 `/cd /pwd /ws /help` 同为**零 token** 路径
  （`parseLocalCommand` 命中即本地处理，绝不落到 `rpc(prompt)`）。
- **`/import` 落位规则必须与 pi 一致**（`<pihome>/sessions/--<cwd 去首斜杠、把 / : \ 换成 ->--/`），
  否则「切过去之后新会话写在哪」会跟「会话列表扫哪」对不上（复用 `workspace_paths.sessionSlug`，单一实现）。
- **导入跨工作区会话时，工作区链路三件套必须一起走**（`WorkspaceManager.setCurrentPath` + `cwdOverride` + 引擎侧
  `switch_session` 采用 header.cwd）——否则漂移成「引擎在新目录、App 标旧目录」（AGENTS §5.1）。
- 真机点按/输入口径（本轮实测补充）：**`adb shell input text` 的空格必须写 `%s`**（否则整串被 shell 拆开，只打进第一个词）；
  **平板竖屏导航是左侧 rail**（x≈95，引擎 322 / 会话 472 / 聊天 622 / 设置 772），手机才是底部导航（y≈2924）；
  **`input keyevent 66`（Enter）可当发送键**用。

## 5. 遗留（如实）

① `/tree` 的**就地切分支**不可达（`navigateTree` 只给扩展，见 §2.1）⇒ App 侧只有「只读概览 + fork 另存新会话文件」；
要做到 TUI 等价需**自写 pi 扩展**并随资产分发（本项不做，登记 ISSUE-083 §4）；
② `toolExposure` 无关（F2 事项）；本次未验：`/import` 的**重名 `-2` 分支**（单测覆盖，真机未构造）、
`/import` 的**相对路径**分支（真机只走绝对路径）、超大会话的 `/tree` 耗时、手机侧装机；
③ 探针 fixture 的会话条目为**手工构造**（入口格式取自 `core/session-manager.js` 的 `appendMessage`），
不是真实模型产出——但它证明了「外部文件能进列表、能上屏、能被 `get_tree` 计数」。

## 6. 证据

- 真机：`_scratch/f3-verify-2026-10-09/README.md`（7 步链路表 + 11 张截图 + 非白比/哈希 + 3 条坑位 + fixture）
- 源码回源：`_scratch/pi-dist-inspect-2026-10-09/`（`core/slash-commands.js`、`modes/rpc/rpc-mode.js`、
  `core/session-manager.js`、`core/agent-session.js`）
- App 侧：`app/lib/session_files.dart`、`app/lib/session_manager.dart`、`app/lib/local_commands.dart`、
  `app/lib/chat_page.dart`、`app/test/logic/session_files_test.dart`
