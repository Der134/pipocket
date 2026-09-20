# ISSUE-029 在对话框里切换工作区（`/cd`）——零模型调用

## 用户需求

> 「希望在对话框实现类似桌面端进入工作目录的方法……且这种方法不需要与模型通信产生费用」

两条硬约束：**① 在聊天输入框里用命令切换工作目录；② 绝不产生模型调用（不花钱）。**

## 一、先纠正一个前提

**pi 0.85.1 没有 `/cd` 命令。** 从 bundle 里抽出的内置斜杠命令共 23 个：

```
/settings /model /tree /thinking /scoped-models /export /import /share /copy
/name /session /changelog /hotkeys /fork /clone /trust /login /logout /new
/compact /resume /reload /quit
```

`/cd`、`/cwd`、`/directory` 都不在其中（全 bundle 搜 `name:"cd"` 无命中）。
终端里的「进入工作区」实际做法是 **`cd /path && pi`** —— 工作目录在**进程启动时**定死。

**但工作机制上有一条运行时可切换的路**，见下一节。所以用户要的体验可以做，只是
实现不是"转发一个 pi 命令"，而是**我们自己在 App 层实现**。

## 二、pi 里 cwd 的绑定关系（全部来自 bundle 源码，不是猜的）

```
SessionManager.open(path, sessionDir, cwdOverride):
  cwd = cwdOverride ?? header.cwd ?? process.cwd()
  dir = sessionDir ?? resolve(path, '..')

getDefaultSessionDirPath(cwd) = <agentDir>/sessions/--<cwd 去掉开头 /、把 / : \ 换成 ->--
                              例：/data/user/0/com.pipocket/files/proj
                               → sessions/--data-user-0-com.pipocket-files-proj--

CURRENT_SESSION_VERSION = 3
session 文件头：{"type":"session","version":3,"id":"<uuidv7>","timestamp":"<iso>","cwd":"<绝对路径>"}
```

两个关键的 runtimeHost 方法：

| 方法 | cwd 从哪来 | 能否换 cwd |
|---|---|---|
| `newSession()` | `this.cwd`（当前 runtime 的 cwd） | ❌ 不能 |
| `switchSession(path)` | **目标 session 文件的 `header.cwd`** | ✅ **能** |

`switchSession` 的实现：

```js
let sessionManager = SessionManager.open(sessionPath, void 0, options?.cwdOverride);
assertSessionCwdExists(sessionManager, this.cwd);   // 目标目录必须真实存在
await this.teardownCurrent("resume", ...);
this.apply(await this.createRuntime({
  cwd: sessionManager.getCwd(),        // ← 工作目录跟着 session 文件走
  ...
}));
```

RPC 侧的暴露情况：

- `{"type":"switch_session","sessionPath":"…"}` ✅ 存在（不带 cwdOverride）
- `{"type":"new_session","parentSession":"…"}` ⚠️ 存在，但**改不了 cwd**
- **没有任何 RPC 命令能直接设 cwd**

**→ 结论：RPC 层面上「切工作目录」的唯一入口是 `switch_session`，
而它依赖目标 session 文件里记录的 cwd。**

## 三、两条可行机制

> **⚠️ 本节的机制 1 已实测验证通过，见文末「实测记录」。**

### 机制 1：种一个 session 文件 + `switch_session`（推荐，零重启）

pi 的 session 格式是公开的，`SessionManager.open` 只读文件头。所以：

1. App 在 `<pihome>/sessions/--<slug(目标目录)>--/` 下写一个**最小合法 session 文件**：

```json
{"type":"session","version":3,"id":"<uuidv7 形状>","timestamp":"<ISO8601>","cwd":"/目标/绝对/路径"}
```

文件名沿用 pi 的约定：`<ISO 把 : 和 . 换成 ->_<uuid>.jsonl`
（真机上观察到的实例：`2026-09-20T13-47-40-127Z_01a0bf12-….jsonl`）。

2. 发 `{"type":"switch_session","sessionPath":"<该文件>"}`。

3. runtime 被重建，`cwd` = 目标目录，sessionDir = 目标目录自己的 sessions 目录
   （因为 `dir = resolve(path, '..')`）→ **和"在该目录里新开一个 pi"完全等价**。

**优点**：不重启进程（无 2~4s 停机、不打断前台 Service）、**零模型调用**、
历史会话按目录天然隔离。

**必须处理的前提**：`assertSessionCwdExists` 会在目标目录**不存在**时抛
`MissingSessionCwdError`（文案：`Stored session working directory does not exist: …`）。
所以 `/cd` 之前 App 必须先自己校验目录存在且可读写 —— 反正 App 与引擎同一个 uid，
能读就能读。

**已经访问过的工作区**：直接 `switch_session` 到该目录下最近一个 session 即可，
连"种文件"都不用。

### 机制 2：重启引擎并改 `workingDirectory`（兜底）

`EngineService.start()` 里已经是 `Process.start(node, [...], workingDirectory: _cwd)`，
只要把写死的 `_cwd = support.path` 变成可配置项即可。

**优点**：实现最简单，行为与 `cd /path && pi` 完全一致，**零模型调用**。
**缺点**：2~4s 停机、进程内状态清零（session 在磁盘上，不会丢）。

**用法**：作为机制 1 失败时的兜底，以及给用户一个显式的「重启引擎」按钮。

## 四、⚠️ Android 上的真正拦路虎：目录能不能被引擎读到

引擎是 App 的**子进程**，跑在同一个 uid 下，做的是**裸文件系统 I/O**（不是 ContentResolver）。
所以目录可见性由 Android 的存储策略决定，而不是由我们选没选到：

| 位置 | App/引擎能否直接读写 | 说明 |
|---|---|---|
| `/data/user/0/<pkg>/…`（私有目录） | ✅ | 当前 `_cwd = support.path` 就在这 |
| `getExternalFilesDir()` → `/sdcard/Android/data/<pkg>/files` | ✅ 无需权限 | 文件管理器不易浏览，但可用 |
| MediaStore 里的照片/视频/音频 | ✅（读） | 只能通过 MediaStore，不是裸路径 |
| `/sdcard/Documents`、`/sdcard/Download` 等任意目录 | ❌ **默认不行** | Android 11+ 分区存储拦截裸路径访问 |
| 同上，但声明 `MANAGE_EXTERNAL_STORAGE` 并获授权（"所有文件访问"） | ✅ | **自签名侧载 APK 可用**，上架 Play 才受限 |

**关键坑：SAF 选出来的 URI 不能当 cwd。** `ACTION_OPEN_DOCUMENT_TREE` 给的是内容 URI +
一次性授权，引擎做裸路径 `open()` 时这个授权**不起作用**。所以：

- 要支持"任意文件夹作为工作区" → **必须声明 `MANAGE_EXTERNAL_STORAGE`**，
  引导用户去系统设置勾「所有文件访问权限」；
- SAF 选择器只用来**取一个方便的路径字符串**
  （`DocumentsContract.getTreeDocumentId(uri)` → `primary:Documents/foo` →
  `/storage/emulated/0/Documents/foo`），拿到路径后再按普通目录用。

> 也就是说：引擎页现在那张写死显示 `/storage/emulated/0/Documents` 的「工作目录」卡片，
> **在没申请 MANAGE_EXTERNAL_STORAGE 的情况下即便接线了也是不可用的**。必须先补权限。

## 五、实现方案

### 5.1 聊天输入框的本地命令（不发给 pi → 零费用）

在 `_send()` 里，**先于任何 RPC 调用**做本地命令拦截：

```dart
// 关键：命中本地命令就 return，绝不落到 _svc.rpc(...)
if (text.startsWith('/')) {
  final handled = await _handleLocalCommand(text);
  if (handled) return;          // ← 零 token
}
```

首批命令：

| 命令 | 作用 |
|---|---|
| `/cd <path>` | 切到该目录为工作区 |
| `/cd` | 打开工作区选择器（已知工作区列表 + 「选择文件夹…」） |
| `/pwd` | 显示当前工作目录 |
| `/ws list\|add\|remove` | 维护工作区列表（可选） |

未命中的 `/xxx` **原样发给 pi**（保持 pi 自己的命令可用），但要注意：
**pi 自己的命令在 RPC 模式下不能靠"发一条 `/compact` 文本"触发** ——
`/compact`/`/model` 这些在 App 里已经有对应的 RPC 命令（`compact`/`set_model`）。
所以本地命令表里应把常用 pi 命令**映射到 RPC 命令**，而不是把文本丢给模型。

本地命令的结果以**灰色系统消息**形式回显在聊天流里（与用户/助手消息视觉区分），
让用户看到"工作区已切换到 X"，而不是什么都没有。

### 5.2 `WorkspaceManager`（新模块）

职责：

- 持久化工作区列表与"当前工作区"（`shared_preferences` 或 `pihome/workspaces.json`）
- `enter(path)`：校验目录 → 机制 1 → 失败回退机制 2
- 种 session 文件（uuid + ISO 时间戳 + 文件名规则）
- 提供"该目录下最近的 session 文件"查询

不要把它塞进 `EngineService` —— EngineService 的职责是进程 + JSONL 帧，
工作区是会话层概念，按现有分层应放 `SessionManager` 旁边或独立。

### 5.3 切换后的界面刷新

- 重新 `get_entries`（新 session 是空的）
- **重载会话列表**（pi 按 cwd 分组存 session，列表要跟着变）
- 顶部显示当前工作目录（顺手把引擎页那张假卡片接上真数据）
- 聊天流里插一条系统消息：「已进入工作区 /path（会话历史按目录隔离）」

### 5.4 项目信任（必须一并处理）

进入新项目目录后，pi 要判断是否加载该目录的 `.pi/settings.json` 与项目扩展。
Issues：

- `--mode rpc` 属非交互模式，**`defaultProjectTrust=ask` 的实际行为是"忽略"**
  （`ask` 与 `never` 等价，不弹框）。
- `--approve` 是**进程级**参数 → 机制 1（不重启）**加不了**。
- 官方文档说：有 saved trust decision 时就用它 → 所以可以写
  `<pihome>/trust.json`（**待验证**：RPC 模式下是否真的读它）。

**方案**：`/cd` 时提示该目录是否有 `.pi` 资源；用户选择"信任"则
①写 `trust.json`（若验证有效）或 ②把 `defaultProjectTrust` 设为 `always`，
或 ③用机制 2 重启并带 `--approve`。三条路按验证结果选。

## 六、验收标准

- [ ] 聊天框输入 `/cd <已访问过的目录>` → **不发任何 prompt**（抓 RPC 日志确认零 `prompt` 帧）、
      工作目录真的变了（`get_state.sessionFile` 路径 + `bash pwd` 双重确认）
- [ ] `/cd <全新目录>` → 自动种 session 文件并切换成功，失败时回退重启引擎
- [ ] `/cd` → 打开选择器；SAF 选目录后能拿到可用路径
- [ ] 切换后：会话列表换成新目录的、`bash`/`read` 的相对路径基准跟着变、
      `AGENTS.md` 按新目录重新加载（用 `get_state` 或实际影响验证）
- [ ] 目标目录不可读/不存在 → 明确报错（不能只是没反应）
- [ ] 申请 `MANAGE_EXTERNAL_STORAGE` 后，`/sdcard/Documents` 可作为工作区（**真机实测**）
- [ ] 引擎页「工作目录」卡片显示真实 cwd，「更换」按钮真实可用（不再是假 UI）
- [ ] `dart analyze` 零问题

## 七、被什么阻塞 / 待验证

1. **`trust.json` 在 RPC 模式下是否生效** —— 需实测（写一个条目后看项目级设置是否加载）。
2. **`MANAGE_EXTERNAL_STORAGE` 在 HyperOS 3.0 上的授权路径** —— 需真机确认
   （`ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION` 能否直达授权页）。
3. **`switch_session` 对"种出来的空 session"是否能稳定接受** —— 需实测
   （版本号 3、uuidv7 形状 id、文件名规则都要对上）。
4. 机制 1 与 2 的边界：**引擎正在流式输出时不能切**（`isStreaming` 为真应拒绝并提示）。

## 八、优先级

**P1**。零模型调用这条硬约束，机制 1/2 都天然满足 —— 因为整个动作是**本地进程/文件操作**，
跟模型没有任何关系。这是本方案在费用上的根本保证：**我们从不通过 prompt 告诉模型"换目录"，
而是真的把运行时的工作目录换掉。**

## 九、实测记录（机制 1 已跑通）

脚本：`_scratch/probe-cd-switch.mjs`（真 pi 0.85.1 起 RPC，**全程无任何模型调用**）

引擎以 `cwd = DIR_A` 启动，测试用 App 侧完全一样的手法种一个
`cwd = DIR_B` 的最小 session 文件（只有头行），然后 `switch_session`：

| 步骤 | 动作 | 结果 |
|---|---|---|
| ① | `get_state` | `sessionFile` 在 `sessions/--…-pi-ws-a--/` 下 |
| ③ | `switch_session` 指向种出的文件 | **`success: true`** |
| ④ | `get_state` | `sessionFile` 变成 `sessions/--…-pi-ws-b--/…` ✅ |
| ⑦⑧ | 再 `new_session` + `get_state` | **新会话也落在 `--…-pi-ws-b--/` 下** ✅ |
| ⑥ | `switch_session` 指向 `cwd` 不存在的 session | `success: false`，报 `MissingSessionCwdError`，**引擎不崩** ✅ |

判定：

```
✅ 切换后 sessionFile = 我们种的文件          → true
✅ 新会话落在 DIR_B 的 sessions 目录下         → true   （= 与"在该目录新开一个 pi"等价，设计成立）
✅ 目标目录不存在时报错且不崩                  → true
```

反例的报错原文（**最后一行直接印出了切换后的 cwd**，这是 cwd 确实变了的硬证据）：

```
Stored session working directory does not exist: F:\…\pi-ws-missing-xyz
Session file: F:\…\sessions\--F--workspace-…-pi-ws-missing-xyz--\2026-09-20T13-57-44-114Z_….jsonl
Current working directory: F:\…\pi-ws-b
```

> 注：本机环境的 pi 找不到 bash（`No bash shell found`，只搜 `C:\Program Files\Git\…`），
> 所以没能用 `bash pwd` 做二次确认。但 ④ 的 sessionFile 落点与 ⑥ 报错里印出的
> `Current working directory` 已足够证明 cwd 变更成立。
> **Android 设备上 bash 是可用的（ISSUE-021 已验证），届时可用 `bash pwd` 再确认一次。**

**结论：`/cd` 可以做到「不重启引擎、不花一分钱」。**

## 十、事实依据

- pi 源码 `dist/bundle/chunks/chunk-JVUZSMYM.js`：
  `SessionManager.open` / `getDefaultSessionDirPath` / `CURRENT_SESSION_VERSION=3` /
  `switchSession` / `newSession` / `assertSessionCwdExists` / `BUILTIN_SLASH_COMMANDS`
- 抽事实用的脚本：`_scratch/cdcheck.py`、`_scratch/sessdir.py`、`_scratch/slash.py`
- `issues/ISSUE-026.md`：工作区与文件导入的能力查证（工作目录 = cwd 的结论）
