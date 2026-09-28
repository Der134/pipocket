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

> **阶段 1 实现状态（2026-09-20 phase-27）**：权限 + `WorkspaceManager` + 引擎页卡片接线 +
> 目录浏览器已落地，`dart analyze` 零问题，纯逻辑离线断言全通过。真机验证见下。

### 阶段 1（已实现）

- [x] `AndroidManifest` 声明 `MANAGE_EXTERNAL_STORAGE`（自签名侧载，不受 Play 上架限制）
- [x] `MainActivity` 新增 `pipocket/storage` 通道：
      `hasAllFilesAccess` / `openAllFilesAccessSettings` / `sharedStorageRoot` / `appExternalFilesDir`
- [x] `WorkspaceManager`：持久化（当前 + 最近 8 个）、目录校验（**真读一次**）、
      `sessionSlug` / `seedSession` / `latestSessionFile`、权限桥
- [x] `EngineService.cwdOverride`：工作目录可配置（不再写死 `support.path`）；
      目录不存在时给**可读错误**而不是让 `Process.start` 抛 errno
- [x] `SessionManager.enterWorkspace(path)`：机制 1 → 失败回退机制 2，返回结构化结果
- [x] 引擎页「工作目录（工作区）」卡片接真数据 + 「更换」打开目录浏览器（不再是假 UI）
- [x] `DirPicker`：面包屑（点任意段跳转）、最近工作区、权限横幅 + 去授权/重新检测、
      只列可读目录、异步列举 + 上限 400 避免卡 UI
- [x] `_scratch/verify-workspace.dart`：slug / uuidv7 / 头行 JSON / 转义 / 文件名
      **含与真 pi 生成目录名的交叉验证**，全部通过

### 阶段 1 真机验收（Xiaomi Pad 7S Pro / HyperOS 3.0）

| 验收项 | 结果 |
|---|---|
| 卡片显示真实 cwd | ✅ `/storage/emulated/0/Android/data/com.pipocket.pipocket/files`（不再是硬编码） |
| 未授权提示 | ✅ 卡片右上角「未开「所有文件访问」」+ 浏览器内黄色横幅 |
| 「更换」打开浏览器 | ✅ 面包屑 / 最近工作区 / `.. 上一层` / 「使用此目录」都在 |
| 面包屑可跳转 | ✅ 点任意段直接跳过去 |
| 「去授权」 | ✅ **直达系统「所有文件访问权限」页**，开关就在眼前（未代用户开启） |
| 未授权时读不到 /sdcard | ✅ 点 `/storage` → 「打不开这个目录：Permission denied」（**实测证实权限必需**） |
| 切换不重启引擎 | ✅ 切换前后 `pi` 进程 PID 均为 **4854**（未变） |
| 切换真的生效 | ✅ 会话列表顶部出现刚种下的空会话（时间戳与切换时刻一致） |
| 持久化 | ✅ 强停 App 再启动，卡片仍是切换后的路径 |

### ⚠️ 真机测试暴露的两个真问题（已修）

1. **`/` 能通过校验，但它只读** —— `validate()` 原来只检查"可读"，
   而 `/` 是可读的 → 用户真在 `/` 上点「使用此目录」就会得到一个
   **agent 根本写不进文件的工作区**。
   **修法**：`validate()` 增加**试写**（在工作目录里建一个 `.pipocket-write-probe`
   再删掉）；不可写直接给出可执行文案「目录不可写（…）；工作区需要可写，请换一个目录」。
2. **面包屑把 `/` 当根是死路** —— App 的 uid **列不了 `/`**（SELinux 拦掉，
   `list()` 返回空且**不抛异常**，所以界面显示的是"这个目录下没有子目录"，
   连错都不报）。
   **修法**：导航根改为**共享存储根**（`/storage/emulated/0`），
   面包屑首段是「共享存储」，`.. 上一层` 到根为止（`_canGoUp`）。
   App 根之外的路径（如私有目录）仍允许向上，不受影响。

> 这两条都是**只有真机跑一遍才会暴露**的问题：单看代码，"可读"和"可上"都合情合理。
> 修复后已补进 `_scratch/verify-workspace.dart` 第 6 组断言锁住行为。

### 已实测（2026-09-28 phase-83 手机真机 **PASS**；原「尚未验证」已关闭）

- [x] 开「所有文件访问」后，`/sdcard/Documents` 作为工作区可用
      （**phase-83 D1 PASS**：引擎页工作区卡原文 `/storage/emulated/0/Documents`；`/pwd` 回执
      `当前工作区：/storage/emulated/0/Documents`（零费用）；证据 `_scratch/ph3/d1_04_documents.xml`、`d1_05_after_switch.xml`）
- [x] 开权限后引擎的 `bash` / `read` 在那个目录里能读写
      （**phase-83 D1 PASS，1 次计费调用**：chip `deepseek · deepseek-v4-pro`，让模型 bash 两次 ——
      `pwd` 输出字面 = `/storage/emulated/0/Documents`，`ls -a` 列出 `.Android_f0fcd2bde58f4ae8`、
      `.Android_41c16f666a8a4666`、`.19af23407bb8203dcc920c98bba56c32.obb`、`Lark`、`Obsidian`、`OcrScanner`；
      **切回双证**：`/pwd` = `/storage/emulated/0/pi agent/workspace` + 会话页分组头
      `工作区 · /storage/emulated/0/pi agent/workspace`。证据 `_scratch/ph3/d1_14_pwd_result.xml`、
      `d1_19_reply_full.xml`、`d1_25_after_switchback.xml`、`_scratch/ph3_report.md` §①D1）

> 判据说明：`/pwd` **只读 SharedPreferences**，不能单独证明引擎真实 cwd —— 本项的 PASS 依据是
> **模型 bash 的 `pwd` 输出**（引擎内进程真实 cwd）。本轮**未代开权限**（沿用用户此前已授予的
> `MANAGE_EXTERNAL_STORAGE: allow`），与下方历史说明不冲突。

> 这一步需要用户在系统页里手动勾选（我已验证入口能直达，但**没有代开** ——
> 那是设备级权限，应该由用户自己决定）。

### 阶段 2/3（阶段 2 已实现，见下）

- [x] 聊天框 `/cd` `/pwd` `/ws` `/help` 本地命令（复用 `SessionManager.enterWorkspace`）
- [x] **阶段 2/3 手机侧闭环（2026-09-29 phase-85）**：GUI 选 `/storage/emulated/0/Documents` 作工作区
      + `/pwd` 零 token 证切换 + 模型 `read` 相对路径成功（详见上文「阶段 2/3 手机侧闭环」）
- [ ] SAF 单目录授权（给不愿开全盘权限的用户）
- [ ] 会话列表按当前工作区过滤/分组

### 阶段 2/3 手机侧闭环（2026-09-29 phase-85 接管复验；**PASS**）

> 来源：ph-runner `task-28` → `_scratch/ph-takeover/ISSUE-029-evidence.md`、`REPORT.md` §4
> （设备 OPPO PMA110 / Android 16 / ColorOS，360×792dp；阶段 2 与 3-A 在 **v1.1.6/118** 做，阶段 3-B 在 **v1.1.8/120** 做）。

- **阶段 2（GUI 路线）——PASS**：引擎页工作区卡 →「更换工作区…」→ **App 内自带文件浏览器**
  （**不是 SAF、无系统选择器**；面包屑 `共享存储 / / / pi agent / workspace`，顶部有「最近」chip）
  → 选 `Documents` → 「在当前目录新开会话」；工作区卡变为 `/storage/emulated/0/Documents`，
  底部 toast 原文 **「已设为工作区（引擎下次启动生效）」**。
  权限前置实测：`appops get com.pipocket.pipoc MANAGE_EXTERNAL_STORAGE` → `Uid mode: MANAGE_EXTERNAL_STORAGE: allow`
  （**接手时已是允许**，本轮**未代开**）。
  证据 `dump-10-wspicker.xml`、`dump-11-wsdocuments.xml`、`dump-12-new-session-docs.xml`。
- **阶段 3-A（`/pwd` 零 token 证明切换）——PASS**：启动引擎后发 `/pwd` → 气泡原文
  `当前工作区：/storage/emulated/0/Documents（引擎正在运行；会话按目录分组保存，工具的相对路径也以它为准。）`；
  同刻统计条 `上下文 0% · $0.00 · 0 条` ⇒ **零模型调用**。证据 `23-pwd-result.png`。
- **阶段 3-B（模型 `read` 相对路径）——PASS**：探针文件 `/sdcard/Documents/ph_probe_note.txt`
  （内容含 `RANDOM CODE: ZQ7-MARBLE-4419`）→ 模型调用 `read · { "path": "ph_probe_note.txt", … } ✓`
  → 最终答复逐字 **`ZQ7-MARBLE-4419`** ⇒ 相对路径确实落在新工作区。
  证据 `35-reply-state.png`、`dump-34-reply-probe.xml`、`dump-35-reply2.xml`。
- **方法学说明**：这是**另一条路径**的独立复验（GUI 选目录 + `read` 工具），
  与上文 phase-83 D1 的 `bash pwd` 证据**互补**（不互相替代，也不改写其结论）。
- **仍未闭环**：`SAF 单目录授权`（主动降级为可选，checkbox 仍 `[ ]`）；`会话列表按当前工作区过滤/分组`（仍 `[ ]`）。

## 附：阶段 2 实现记录（聊天框本地命令）

### 一条硬约定：`/` 开头的输入**永远不会发给模型**

在 `_send()` 里、**任何 RPC 调用之前**拦截：

```dart
if (text.startsWith('/') && !rawInput.startsWith(' ')) {
  final cmd = parseLocalCommand(text);
  if (cmd != null) { _input.clear(); await _handleLocalCommand(cmd); return; }  // ← 零 token
}
```

**未知命令也不发模型**，而是回一条本地提示 + 可用命令列表 + 相近命令猜测。
理由：用户打 `/` 开头本来就是在跟 App 说话；把 `/cd /foo` 当普通消息发出去，
既没有效果又产生一次模型调用 —— 这是最坏的一种「静默失败」。

**转义**：行首多加一个空格 → 当普通文本发给模型。
选这个方式是因为它是唯一做到「用户看到的和发出去的一致」的转义。

### 命令表（`lib/local_commands.dart`）

| 命令 | 作用 |
|---|---|
| `/cd <目录>` | 进入工作区；支持绝对/相对路径、`.`、`..`、含空格的路径 |
| `/cd` | 打开目录选择器（与 GUI 按钮**共用同一个 `enter()`**） |
| `/pwd` | 显示当前工作区 |
| `/ws` | 列出最近用过的工作区 |
| `/help` | 显示本地命令列表 |

- **可发现性**：输入框在 `/` 开头时弹出补全条（ActionChip，点一下补全），
  空态 hint 也改成「发送消息…（/ 开头是本地命令，不花钱）」。
  打字命令最大的弱点就是"不提示没人知道有命令"，这条专门补它。
- **回显**：本地命令结果以**居中小字灰底**的 system note 出现在对话流里，
  与用户/助手消息视觉区分。这些 note 存在 `_notices` 里，
  **不参与 `_refreshState` 的重建**（切工作区会重建消息列表，否则刚看到的提示会被刷没），
  上限 12 条。
- `/cd` 成功后 `enterWorkspace` 会触发 `sessionChanged` → 聊天页自动重载新工作区的会话。
- 顺带把输入框的 `enabled: _svc.isRunning` 去掉 —— **引擎没跑时也要能用 `/cd`**。

### 离线断言（`_scratch/verify-workspace.dart` 第 7 组，全部通过）

覆盖：普通消息不误判、无参命令、大小写不敏感、**参数保留内部空格**
（Android 路径常含空格）、单独 `/` 引导 help、未知命令 known=false、
绝对/相对/`./`/`../`/空参/重复斜杠/中文空格/根处上跳不越界。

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

## 十、入口选型：`/cd` 打字命令 vs 图形化点按钮（决策记录）

### 先厘清：两者不是并列方案，是**同一个核心的两个前端**

不管用哪种入口，下面这些都必须做，且**完全一样**：

- 工作区切换机制（种 session 文件 + `switch_session`，或重启引擎）
- 目标目录校验（存在 + 可读写）
- 会话列表刷新、cwd 持久化、`get_entries` 重载
- `MANAGE_EXTERNAL_STORAGE` 权限申请与引导
- 项目信任处理

**所以"哪个更可行"其实只在比「输入层」和「错误面」。** 技术可行性上两者等价。

### 输入层对比

| 维度 | `/cd <路径>` | 图形化按钮 + 选择器 |
|---|---|---|
| 输入**已知路径** | ✅ 一行搞定 | 要点几次 |
| 输入**未知路径**（要在 /sdcard 里翻） | ❌ **必须记住并手打完整路径** | ✅ **浏览式选择，这是杀手锏** |
| Android 路径特征 | ❌ `/storage/emulated/0/文档/项目/子目录` 又长又难打，**打错是最主要的失败源** | ✅ 不用打 |
| 代码量 | 极小（字符串解析 + 命令表） | 中等（按钮 + 列表/浏览器 UI） |
| 新增依赖 | 0 | 0 |
| 可发现性 | ❌ 不写提示用户不会知道有这命令 | ✅ 按钮看得见 |
| 「最近/常用工作区」 | 要额外做补全 | ✅ 天然就是个列表 |
| 权限申请时机 | ❌ 尴尬：用户打完路径才发现没权限 | ✅ 在"选文件夹"那一步顺势引导 |
| 出错面 | 路径打错 / 相对路径 / 拿到 URI 当路径用 | 选择器给什么就是什么 |
| 与现有 UI 的一致性 | 新范式（聊天框目前只有 popup menu） | ✅ **正好把引擎页那张已有的假卡片接线** |
| 自动化 / 复现 | ✅ 可写进脚本、可粘贴 | ❌ 只能手点 |

### 一个决定性的判断：GUI **并不能绕过**真正的难点

SAF 的 `ACTION_OPEN_DOCUMENT_TREE` 给的是**内容 URI + 一次性授权**，
而引擎做的是**裸文件系统 I/O**，那个授权对 `open()` 不起作用。
所以 GUI 选完之后，仍然要：① 把 URI 转成文件系统路径；② 该路径仍要过
`MANAGE_EXTERNAL_STORAGE` 那道闸口。

**⇒ GUI 不解决难题，它只是把难题放进流程里，顺手把"选"这一步变舒服。**
这一点必须在选型时说清楚，别指望 GUI 能省掉权限工作。

### 由此得出一个更直的实现路线：**放弃 SAF，自建目录浏览器**

既然 cwd 必须是真实路径、引擎又是裸 I/O、权限反正都要申请，那么：

| 方案 | 需要权限 | 需要 URI→路径转换 | 需要原生代码 | 评价 |
|---|---|---|---|---|
| SAF 选择器 | 仍需要（转成路径后用） | ✅ 需要（非 primary volume 不可靠） | ✅ 需要 MethodChannel | **多余的一层** |
| **自建目录浏览器** | 需要 | ❌ 不需要（直接 `Directory(path).listSync()`） | ❌ 不需要 | **更直**（列表 UI 而已） |

自建浏览器的额外好处：只列出**可读**的目录（避免用户选了打不开的）、
能顺手做「最近工作区」「新建文件夹」。
SAF 只在一个场景下更优：**用户不愿给"所有文件访问"、只想授权某一个目录** —— 可作为二期。

### 结论

**图形化按钮更有可行性**（作为主入口），理由不是"它能解决难题"，而是：

1. **共享同一个核心**，增量成本与 `/cd` 的解析层量级相当；
2. 它**消灭了最容易失败的一环**——手打 Android 长路径；
3. 它能顺势承载**权限引导**和**最近工作区**，把两个最麻烦的流程内化；
4. 它**直接接线已有 UI**（引擎页「工作目录 + 更换」卡片现在是假 UI），一致性成本为零。

**而 `/cd` 几乎白送**（就是个字符串解析，复用同一个 `WorkspaceManager.enter()`），
在"已知路径""粘贴路径""写脚本"场景无可替代 —— 所以**两个都做，GUI 为主、`/cd` 为辅**。

> ⚠️ **硬要求：两条入口必须调用同一个 `enter(path)`。**
> 否则一定会漂移成"按钮能进、命令进不去"这类分裂 bug。
> 验收时两条入口要各跑一遍，结果必须一致。

### 排期建议

1. **阶段 1（最小闭环，必须先做）**：`MANAGE_EXTERNAL_STORAGE` + 权限引导 →
   `WorkspaceManager`（含 `enter()`）→ 引擎页卡片接线 + 自建目录浏览器。
2. **阶段 2（几乎白送）**：`/cd` `/pwd` 本地命令，复用 `enter()`。
3. **阶段 3（可选）**：SAF 单目录授权（给不愿开全盘权限的用户）、`/ws` 工作区列表管理。

## 十一、GUI 路线的额外未知项已排除

`MANAGE_EXTERNAL_STORAGE` 的引导路径在真机（Xiaomi Pad 7S Pro / HyperOS 3.0）上**可直达**：

```
$ adb shell cmd package resolve-activity \
    -a android.settings.MANAGE_APP_ALL_FILES_ACCESS_PERMISSION \
    -d package:com.pipocket.pipocket
  name=com.android.settings.Settings$AppManageExternalStorageActivity   ← 直达本 App 的授权页

$ adb shell cmd package resolve-activity -a android.settings.MANAGE_ALL_FILES_ACCESS_PERMISSION
  name=com.android.settings.Settings$ManageExternalStorageActivity       ← 兜底：全盘权限列表页
```

两个 intent 都能解析，所以 GUI 方案的权限引导**一条 intent 就能落地**，
不需要教用户自己去设置里翻菜单。

（用 `resolve-activity` 而不是真的 `am start`，是为了不在用户设备上弹出设置页。）

## 十二、事实依据

- pi 源码 `dist/bundle/chunks/chunk-JVUZSMYM.js`：
  `SessionManager.open` / `getDefaultSessionDirPath` / `CURRENT_SESSION_VERSION=3` /
  `switchSession` / `newSession` / `assertSessionCwdExists` / `BUILTIN_SLASH_COMMANDS`
- 抽事实用的脚本：`_scratch/cdcheck.py`、`_scratch/sessdir.py`、`_scratch/slash.py`
- `issues/ISSUE-026.md`：工作区与文件导入的能力查证（工作目录 = cwd 的结论）
