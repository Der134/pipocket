# ISSUE-026 工作区（工作目录）与文件导入对话 —— 能力查证 + 落地

## 背景

用户问了两件事：

1. PiPocket 要不要做「新建工作区 / 选择工作区 / 导入文件夹作为工作区」？
2. pi agent 能不能「导入任意格式文件进入对话」？

本文是**查证结论**（依据 pi 官方文档 + 本地 pi 0.85.1 实测），并给出落地项。

---

## 一、查证结论：pi **没有「工作区」这个抽象**

pi 里等价的概念是**工作目录（cwd）**，也就是「在哪个目录启动 pi」。

依据（pi.dev/docs/latest）：

- Sessions 文档原文：
  > Sessions auto-save to `~/.pi/agent/sessions/`, **organized by working directory**.
- `/resume` 的说明：
  > opens an interactive session picker **for the current project**.
- Usage 文档的 Project Trust 一节：
  > pi asks before trusting **a project folder** that contains project-local settings …
  > Before the trust decision, pi loads only context files, user/global extensions …
  > Project-local extensions … are loaded only after **the project is trusted**.
  > This split also applies **when switching to a session from a different cwd
  > whose trust has not been resolved in the current process**.

也就是说 pi 的模型是：

| pi 概念 | 载体 | 说明 |
|---|---|---|
| 项目 / 工作目录 | 进程 cwd | 启动时决定；会话按 cwd 分组 |
| 项目设置 | `<cwd>/.pi/settings.json` | 需项目被信任才加载 |
| 项目信任 | `~/.pi/agent/trust.json` + `defaultProjectTrust` | `ask`(默认) / `always` / `never` |
| 项目级安装 | `pi install -l` | 装到项目而不是全局 |
| 上下文文件 | `<cwd>` 及父目录的 `AGENTS.md` / `CLAUDE.md` | 自动向上遍历 |

**没有任何 RPC 命令能设置 cwd。** RPC 文档全表扫过，没有 cwd / working_directory
参数；`bash` 也没有 cwd 字段（只能 `cd x && ...` 间接操作）。
RPC 里只有 `new_session` / `switch_session` 带**会话文件路径**，那是会话存储位置，
不是工作目录。

所以「工作区」在 PiPocket 里的正确映射是：

- **新建工作区** = 指定一个目录 → 用它作为 cwd 启动引擎
- **选择工作区** = 换 cwd 重启引擎（会话列表随之切换成该目录的会话）
- **导入文件夹作为工作区** = 用系统目录选择器选一个文件夹 → 设为 cwd

---

## 二、查证结论：导入文件进对话**部分支持**

### CLI 侧（支持）

Usage 文档 File Arguments 一节原文：

```bash
pi @prompt.md "Answer this"
pi -p @screenshot.png "What's in this image?"
pi @code.ts @test.ts "Review these files"
```

- `@` 前缀 = 把文件内容带进这条消息，**可多个**，启动参数。
- 交互式编辑器里：输入 `@` 会**模糊搜索项目文件**；Ctrl+V 粘贴图片、拖入终端。
- 管道也行：`cat README.md | pi -p "Summarize this text"`。
- `!command` 执行 shell 并把输出发给模型；`!!command` 只执行不发。

### RPC 侧（**只支持图片**）

RPC 文档 `prompt` 命令的字段是 `id` / `type` / `message` / `images` / `streamingBehavior`：

```json
{"type": "prompt", "message": "What's in this image?",
 "images": [{"type": "image", "data": "base64-encoded-data", "mimeType": "image/png"}]}
```

- `steer` / `follow_up` 同样支持 `images`。
- **没有通用的 file attachments 字段。** 类型定义里存在
  `Attachment {fileName, content, extractedText, preview}`，
  `UserMessage` 里也有 `"attachments": []`，但 **RPC 的 prompt 层没有暴露它**。

### 对 PiPocket（B1，走 RPC 通道）的结论

| 文件类型 | 能不能进对话 | 走法 |
|---|---|---|
| 图片 | ✅ | `prompt.images` base64（`{"type":"image","data":..,"mimeType":..}`） |
| 文本/代码/配置/任意文本 | ✅（间接） | 放进工作目录 → 让 agent 用 `read` / `grep` / `bash` 工具读 |
| PDF / Office / 二进制 | ✅（间接） | 同上；能否解析取决于模型是否吃这种输入 / agent 用 bash 转文本 |
| 一次消息内直接附任意文件 | ❌ | RPC 层没有这个能力 |

**关键判断**：pi 的设计是「agent 有 read/bash 工具，能自己读工作目录里的文件」——
所以「导入文件」这件事在 pi 的模型里不是"上传"，而是**"把文件放进工作目录"**。
这也和第一节的结论对上了：**工作目录才是核心，文件导入是它的副产品。**

---

## 三、PiPocket 现状（都是占位，未接线）

| 位置 | 现状 | 问题 |
|---|---|---|
| `EngineService.start()` | `_cwd = support.path`（App 私有目录） | **工作目录写死**，用户永远改不了 |
| 引擎页「工作目录」卡片 | 硬编码文本 `/storage/emulated/0/Documents`，「更换」是纯 `Text` 无点击 | 假 UI |
| 引擎页「信任该项目（--approve）」 | `bool on = true` 局部 state | 不落盘、不传参，开关无效果 |
| 设置页「项目信任默认（defaultProjectTrust）」 | 真实写 settings.json | ⚠️ 但引擎启动时没传 `--approve`，非交互模式下 `ask` 等价于 `never` |

最后一条是**真实功能缺陷**：Usage 文档明写

> Non-interactive modes (`-p`, `--mode json`, and `--mode rpc`) do not show a trust prompt.
> Without an applicable saved trust decision, they use `defaultProjectTrust` from global settings:
> **`ask` (default) and `never` ignore those project resources**, while `always` trusts them.

PiPocket 用 `--mode rpc`，属于非交互模式 → 默认值 `ask` 的实际行为是
**忽略项目级资源**（`.pi/settings.json`、项目扩展）。用户以为"选了 ask 会问我"，
实际是静默忽略。

## 验收标准（本 issue 落地项）

- [ ] 引擎页「工作目录」卡片接线：显示真实 cwd + 系统目录选择器换目录
- [ ] 换目录后提示「重启引擎生效」，重启后会话列表切到该目录的会话
- [ ] 「信任该项目」开关真实落盘，并在 `EngineService.start()` 里转成 `--approve` / `--no-approve`
- [ ] 设置页 `defaultProjectTrust` 的副标题补上「RPC 模式下 ask 等价于 never」的说明
- [ ] 附件导入：聊天页支持选图片 → `prompt.images` base64（ISSUE-010 余项）
- [ ] 附件的「非图片文件」路径：引导用户"放进工作目录，让 agent 自己读"，不做伪造的上传 UI
- [ ] `dart analyze` 零问题；真机验证

## 被什么阻塞

- 目录选择器需要 `file_picker` 或 `SAF`（`ACTION_OPEN_DOCUMENT_TREE`）→ 要加依赖 / 写原生。
- 「换目录重启引擎」会丢掉当前 cwd 的会话上下文，需要明确的用户确认流程。
- 图片附件（base64）依赖 ISSUE-010 余项先做。

## 事实依据（别凭记忆改）

- `pi.dev/docs/latest/sessions` —— 会话按 working directory 分组存储。
- `pi.dev/docs/latest/usage` —— File Arguments（`@file`）、Project Trust、CLI Reference。
- `pi.dev/docs/latest/rpc` —— `prompt` 的 `images` 字段；无 cwd/attachment 命令。
- 本地 pi 0.85.1 实测：顶层 `--help` 列出 `--approve/-a`、`--no-approve/-na`；
  没有 `--cwd`、没有 `workspace` 子命令。
