# PiPocket 产品需求文档（A1）

> 版本 v1.0 ｜ 2026-09-20 ｜ 依据：`docs/rpc-probe.md` 实测（pi 0.85.1）
> 定位：安卓平板上的图形界面客户端，通过局域网 WebSocket 桥接操控电脑上已装的 pi coding agent。
> 手机端**不持有任何 API Key**，pi 只跑在电脑端。

## 0. 总原则（2026-09-24 用户拍板，约束所有后续功能）

**任何功能都不能造成额外的 token 消耗，应与桌面端相当。**

- 发给模型的上下文（system prompt、工具声明、会话文本）必须与桌面 TUI 走同一引擎路径；
  禁止为渲染、排版、交互增强而追加模型调用或改写消息内容。
- 一切呈现层能力（Markdown、LaTeX、流程图、思维导图、高亮等）只做**客户端本地渲染**：
  两端消费同一份模型输出文本，渲染差异不产生 token 差异。
- 违反本条的功能（如"让模型把公式转成图片描述"）一律否决或降级为纯客户端方案。

## 1. 架构

> ⚠️ 本节为 v1 原始架构（遥控电脑），已被 §9 的 B1 纯本机架构取代，保留作决策溯源；
> §2-§5 的页面/数据结构/映射表仍然有效。

```mermaid
flowchart LR
    subgraph Android["安卓平板 Xiaomi Pad 7S Pro"]
        APP["PiPocket App<br/>Flutter / Material 3<br/>minSdk 26"]
    end
    subgraph PC["Windows 电脑"]
        BR["bridge（Node ≥22）<br/>HTTP(REST) + WebSocket<br/>子进程管理 / 认证 / 会话扫描"]
        PI["pi --mode rpc<br/>stdin/stdout JSONL"]
        FS["~/.pi/agent/<br/>settings.json · sessions/<br/>extensions/ · skills/ …"]
        BR <-->|JSONL| PI
        BR --- FS
    end
    APP <-- "REST：配对/列表/设置/文件" --> BR
    APP <-- "WS：RPC 双向转发（token 认证）" --> BR
    PI -->|API Key| DS["DeepSeek 等供应商"]
```

- **桥接**是唯一有文件系统权限的一层：拉起/重启 pi 子进程、转发 JSONL、扫描会话文件、代理 `pi install` 等命令、读写 `settings.json`。
- **App** 只说两种话：WS 上透传 pi 的 RPC 命令/事件；REST 调桥接的管理接口。
- pi 进程崩溃由桥接自动重启（保活），App 无感重连后用 `get_entries since` 游标补齐断线期间的消息。

## 2. 页面清单

| 页面 | 目的 | 核心元素 |
|------|------|----------|
| **P1 连接页（v2：引擎页）** | 管理本机内嵌引擎与凭证 | 引擎状态卡（node/pi 版本、运行中/已停止、启动/停止按钮、内嵌自检）、API Key 一次性录入（写入私有目录 auth.json，已配置供应商列表展示，绝不回显 key）、工作目录选择（App 私有/共享存储）、项目信任开关（`--approve`/`--no-approve`）；~~远程桥接连接~~降级为后续可选迭代（二维码/配对 token 随之移除，无需相机权限） |
| **P2 会话列表** | 管理电脑端 pi 会话 | 会话卡片（名称/时间/消息数/费用）、继续、删除、重命名、导出 HTML、新建会话按钮、按时间排序 |
| **P3 聊天页** | 与 pi 对话 | 消息流（用户/助手/思考折叠/工具调用折叠卡）、流式打字区、发送/停止按钮、模型与思考档位快捷下拉、steering/followUp 发送模式询问、附件（图片/文件）、上下文用量与费用条、立即压缩入口、长按消息分叉 |
| **P4 设置页** | pi 全部设置项图形化（见 §5 映射表） | 分组：模型、工具、会话、压缩与重试、扩展与技能、上下文文件、项目信任、网络、Shell、图片、本地模型(llama.cpp)、关于 |
| **P5 关于页** | 版权与说明 | “基于 MIT 开源项目 pi（@earendil-works/pi-coding-agent）构建，非官方客户端”、版本、桥接/pi 版本检查更新入口；**不使用 pi 官方 logo** |

## 3. 数据结构字段表

### 3.1 App 本地（SharedPreferences）

| 结构 | 字段 | 说明 |
|------|------|------|
| `BridgeConfig` | `name` `host` `port` `token` `workDir` | 连接配置；workDir 为电脑端 pi 启动目录 |
| `AppPrefs` | `themeMode`(跟随系统/亮/暗) `fontSize` `showThinking` `autoReconnect` `lastSessionPath` | 纯 App 偏好，不写回 pi |

### 3.2 桥接 REST（`http://host:port/api/...`，除 `/pair` 外都要求 `Authorization: Bearer <token>`）

| 端点 | 方法 | 返回/作用 |
|------|------|-----------|
| `/api/info` | GET | `BridgeInfo`：bridgeVersion、piVersion、platform、hostname、lanAddresses[]、workDir、sessionDir、piRunning、paired |
| `/pair` | POST `{token}` | 首次配对校验；返回 `{ok:true}`；错误尝试限速 |
| `/sessions` | GET | `SessionSummary[]`（桥接扫描 sessionDir 的 JSONL 文件并解析头部） |
| `/sessions/delete` | POST `{file}` | 删除会话文件（仅限 sessionDir 内路径，防目录穿越） |
| `/settings` | GET / PUT | 读/写 `~/.pi/agent/settings.json`（PUT 做键白名单 + JSON 校验 + 写前备份） |
| `/workdir/list` | GET `{path?}` | 列电脑目录（供连接页选工作目录，限普通目录浏览） |
| `/agent/start` | POST `{workDir, model?, thinkingLevel?, approve?, offline?}` | 拉起/换参重启 pi 子进程 |
| `/agent/stop` | POST | 优雅退出 pi 子进程 |
| `/exec` | POST `{cmd, args}` | 白名单代理执行 `pi install/remove/update/list/config`，返回 stdout/stderr/exitCode |
| `/export` | GET `{file}` | 下载 export_html 产出的 HTML（仅 sessionDir 白名单） |
| `/qrcode` | GET | 连接串的 PNG（App 也可手动输） |

### 3.3 WS 通道（`ws://host:port/ws?token=...`）

信封统一为 `{ch:"rpc", data:<pi 的 JSONL 原文>}`（App→桥接→pi 透传）与 `{ch:"ctrl", ...}`（桥接→App 控制事件）：

| ctrl.type | data | 说明 |
|-----------|------|------|
| `hello` | `{piState, sessionId, workDir}` | 连接握手成功 |
| `pi-exited` | `{code, autoRestart}` | pi 子进程退出（桥接自动重启则随后发 `hello`） |
| `bridge-busy` | - | pi 未启动时 App 侧提示可一键启动 |

### 3.4 消息模型（App 内存态，来源见 rpc-probe.md 实测）

| 结构 | 字段 | 说明 |
|------|------|------|
| `ChatMessage` | `role`(user/assistant/toolResult) `blocks[]` `usage?` `timestamp` `streaming` | assistant 的 content 为块数组 |
| `Block` | `type`(text/thinking/toolCall) `text?` `thinking?` `toolCall{id,name,arguments}` | 按 `contentIndex` 组装 |
| `ToolEvent` | `toolCallId` `toolName` `args` `state`(running/done/error) `partialOutput` `result?` `isError` `startAt` `endAt?` | 由 `tool_execution_*` 三事件驱动（字段以批次3补测为准 ⚠️） |
| `SessionSummary` | `file` `id` `name?` `mtime` `messageCount` `cost?` | 头部字段以批次3实测为准 ⚠️ |
| `BridgeInfo` | 见 3.2 | - |

## 4. 关键交互逻辑

### 4.1 连接状态机

```mermaid
stateDiagram-v2
    [*] --> Idle: 打开 App
    Idle --> Connecting: 点连接/扫码
    Connecting --> AuthFailed: token 错(401)
    Connecting --> Unreachable: WS 连接超时/拒连
    Connecting --> Connected: 握手+hello
    AuthFailed --> Connecting: 改 token 重试
    Unreachable --> Connecting: 检查桥接/网络后重试
    Connected --> Connected: RPC 事件流
    Connected --> Reconnecting: WS 断开
    Reconnecting --> Connected: 指数退避重连成功→get_entries 补齐
    Reconnecting --> Unreachable: 多次失败
```

- **桥接不可达**：WS `connect` 失败/超时 → 连接页与聊天页顶部红条“桥接不可达”，可重试。
- **认证失败**：HTTP 401 / WS 握手拒绝 → 提示 token 不匹配。
- **模型报错**：`agent_end`/`turn_end` 中 `stopReason:"error"`、`auto_retry_end{success:false}`、`response{success:false}` → 聊天页错误气泡，**与断线区分展示**。
- **pi 崩溃**：`ctrl.pi-exited` → 桥接自动重启 pi → App 收到新 `hello` → 用 `get_entries{since:最后entryId}` 补齐；仍持有会话上下文。

### 4.2 发送与流式

输入框发送 → 若 pi 空闲发 `prompt`；若正在流式 → 弹出选择：**接管(steer)/追加(followUp)/取消**（对应 `streamingBehavior`）。流式渲染：`message_update` 的 `text_delta` 追加正文、`thinking_delta` 追加思考折叠区、`toolcall_start/end` 生成工具卡。`agent_settled` 结束一轮并刷新费用/用量。

### 4.3 工具调用折叠卡

默认折叠一行：工具名 + 参数摘要（如 `bash: ls -la`）+ 状态点。展开显示完整参数与输出（`tool_execution_update` 的 `partialResult` 覆盖式刷新）。错误红边。运行中可发 `abort`/`abort_bash`。

### 4.4 会话管理

列表页数据来自 REST `/sessions`（桥接扫描）。继续 = 桥接以 `--resume <file>` 重启 pi 或 RPC `switch_session`（批次3实测后定 ⚠️）。重命名 = `set_session_name`。分叉 = 长按消息 → `get_fork_messages` → `fork`。导出 = `export_html` → `/export` 下载到手机。删除 = 桥接文件删除（二次确认）。

## 5. pi 功能 → 界面映射表（全量，不留空白）

图例：机制〔RPC〕=RPC 命令即时生效；〔启动参数〕=桥接重启 pi 生效；〔settings〕=写 settings.json；〔桥接代理〕=桥接执行 pi CLI；〔App 本地〕=App 偏好。

| # | pi 功能 | 图形入口 | 机制 | 生效时机 |
|---|--------|---------|------|---------|
| 1 | 供应商/模型选择（defaultProvider/defaultModel） | 设置-模型（下拉，数据源 `get_available_models`） | 〔settings〕＋聊天页〔RPC set_model〕即时切换 | 下次启动 / 即时 |
| 2 | 思考档位（defaultThinkingLevel、modelThinkingLevels） | 设置-模型；聊天页快捷档位条 | 〔settings〕＋〔RPC set_thinking_level〕（受 thinkingLevelMap 限制，仅显示该模型支持的档位） | 下次启动 / 即时 |
| 3 | 模型轮换范围（enabledModels） | 设置-模型-轮换列表 | 〔settings〕 | 下次启动 |
| 4 | 8 个内置工具开关（read/bash/powershell/edit/write/grep/find/ls） | 设置-工具（8 个开关） | 〔settings defaultTools〕 | 重启 pi |
| 5 | 工具全禁/排除（--no-builtin-tools/--exclude-tools 高级） | 设置-工具-高级 | 〔启动参数〕 | 重启 pi |
| 6 | 思考预算（thinkingBudgets） | 设置-工具-高级（JSON 编辑器校验后写入） | 〔settings〕 | 下次启动 |
| 7 | 思考显示（hideThinkingBlock） | 设置-模型＋聊天页眼球开关 | 〔settings〕＋〔App 本地〕 | 即时(App)/下次启动(pi) |
| 8 | 会话：新建 | 列表页/聊天页按钮 | 〔RPC new_session〕或重启 pi | 即时 |
| 9 | 会话：继续/切换 | 列表页“继续” | 〔启动参数 --resume〕或〔RPC switch_session〕 ⚠️批次3定 | 即时 |
| 10 | 会话：分叉 | 聊天页长按消息 | 〔RPC get_fork_messages + fork〕 | 即时 |
| 11 | 会话：克隆 | 聊天页菜单 | 〔RPC clone〕 | 即时 |
| 12 | 会话：重命名 | 列表页长按 / 聊天页标题 | 〔RPC set_session_name〕 | 即时 |
| 13 | 会话：删除 | 列表页 | 〔桥接代理〕删文件 | 即时 |
| 14 | 会话：导出 HTML | 列表页/聊天页菜单 | 〔RPC export_html〕＋ REST 下载 | 即时 |
| 15 | 会话名初始（--name） | 新建会话对话框 | 〔启动参数〕 | 启动 |
| 16 | 会话存储位置（sessionDir） | 设置-会话 | 〔settings〕＋桥接同步切换扫描目录 | 下次启动 |
| 17 | 手动压缩 | 聊天页菜单“立即压缩” | 〔RPC compact〕（可带自定义指令输入框） | 即时 |
| 18 | 自动压缩开关与参数（compaction.enabled/reserveTokens/keepRecentTokens） | 设置-会话 | 〔RPC set_auto_compaction〕＋〔settings〕 | 即时/下次启动 |
| 19 | 自动重试（retry.*） | 设置-高级 | 〔RPC set_auto_retry〕＋〔settings〕 | 即时/下次启动 |
| 20 | 消息队列模式（steeringMode/followUpMode） | 设置-高级 | 〔RPC set_steering_mode/set_follow_up_mode〕＋〔settings〕 | 即时/下次启动 |
| 21 | 扩展/技能/模板/主题安装（npm/git 源） | 设置-扩展-安装（输入源地址，勾选项目级/用户级） | 〔桥接代理 pi install/remove/update/list〕 | 即时装载下次会话 |
| 22 | 扩展等资源开关（packages/extensions/skills/prompts/themes 配置） | 设置-扩展-已安装列表（逐项开关） | 〔settings〕（确切键名批次3按 docs/extensions.md 核实 ⚠️） | 下次启动 |
| 23 | 命令面板（扩展命令/技能/模板调用，get_commands） | 聊天页输入框 `/` 提示列表 | 〔RPC get_commands〕＋〔prompt /name〕 | 即时 |
| 24 | llama.cpp 本地模型（/llama） | 设置-本地模型＋聊天页 `/llama` | 〔prompt /llama〕（get_commands 已实测可见）；llama 配置项 ⚠️批次3按 docs/llama-cpp.md 落实 | 即时 |
| 25 | 上下文文件（AGENTS.md/CLAUDE.md 自动发现） | 设置-上下文文件（开关＋当前目录检测结果列表） | 〔启动参数 --no-context-files〕＋〔桥接代理〕fs 检测 | 重启 pi |
| 26 | 项目信任（defaultProjectTrust、--approve/--no-approve） | P1 连接页选目录时＋设置-信任（trust.json 列表管理 ⚠️格式批次3核实） | 〔启动参数〕＋〔settings〕 | 启动 |
| 27 | 离线模式（--offline / PI_OFFLINE） | 设置-网络-离线开关 | 〔启动参数〕 | 重启 pi |
| 28 | 版本检查与遥测（PI_SKIP_VERSION_CHECK、enableInstallTelemetry/enableAnalytics） | 设置-网络-隐私 | 〔启动参数〕＋〔settings〕 | 下次启动 |
| 29 | HTTP 代理（httpProxy） | 设置-网络 | 〔settings〕 | 下次启动 |
| 30 | 图片设置（images.autoResize/blockImages） | 设置-图片 | 〔settings〕 | 下次启动 |
| 31 | 图片输入（@image / prompt.images） | 聊天页附件-相册/拍照 | 〔RPC prompt.images base64〕（文档已定义 ⚠️往返批次3实测） | 即时 |
| 32 | 文件输入（@file） | 聊天页附件-文件 | 〔桥接代理〕上传落盘临时目录→消息内 @路径 ⚠️批次3实测 | 即时 |
| 33 | Shell 配置（shellPath/shellCommandPrefix） | 设置-Shell | 〔settings〕 | 下次启动 |
| 34 | npm 命令（npmCommand） | 设置-高级 | 〔settings〕 | 下次启动 |
| 35 | pi 主题（内置 dark/light/自定义主题安装） | 设置-扩展-主题（影响电脑端 TUI；App 自身配色独立提供亮/暗/跟随系统） | 〔settings theme〕 | 下次启动 |
| 36 | 供应商凭证状态（auth.json 已配置哪些家） | 设置-模型-凭证状态（只显示“已配置/未配置”，**绝不显示 key**） | 〔桥接代理〕读 auth.json 的键名集合 | 即时 |
| 37 | OAuth 订阅登录 | 设置-模型-凭证（按钮“在电脑上完成登录”＋状态展示） | 桥接无法代完成交互式 OAuth → 引导电脑端（见 §6） | - |
| 38 | pi 本体更新（pi update self/扩展/模型目录） | 设置-关于-检查更新 | 〔桥接代理 pi update〕 | 即时 |
| 39 | pi 版本/环境变量诊断 | 设置-关于 | 〔桥接代理〕pi --version、关键 env 摘要 | 即时 |
| 40 | 通知/组件类扩展 UI（notify/setWidget/setStatus） | 聊天页横幅与卡片 | 〔RPC extension_ui_request〕按 §6 降级渲染 | 即时 |
| 41 | 扩展交互对话框（select/confirm/input/editor） | App 原生对话框 | 〔RPC extension_ui_request/extension_ui_response〕 ⚠️批次3实测 | 即时 |
| 42 | TUI 专属项（键位/全屏/编辑器/边距等） | **不做**，设置页底部灰字说明“仅桌面 TUI 生效” | - | - |

## 6. 无法图形化的项与替代（实话实说）

| 项 | 原因 | 替代交互 |
|----|------|---------|
| TUI 外观/键位（keybindings、fullscreen*、editorPaddingX、externalEditor） | 手机无终端，无意义 | 不提供；设置页灰字标注“仅桌面 TUI”。⚠️ 2026-09-24 更正：**消息渲染不在“不提供”之列**——桌面 TUI 本地渲染 markdown（marked+highlight.js）、LaTeX→Unicode（pi-tui/latex.js）、mermaid 流程图/时序图→字符画（grok-mermaid），App 按 §0 总原则应做客户端等价或更优渲染，不追加 token |
| 扩展 `ctx.ui.custom()` 自定义组件 | RPC 下返回 `undefined`（文档明示） | 扩展回退到 select/confirm/notify 文本组件，App 按原生对话框渲染 |
| OAuth 交互式登录（/login 订阅账号） | 需要电脑浏览器与终端交互，桥接不能代签 | 凭证状态页展示“已配置/未配置”＋按钮跳转说明文档，指引电脑端完成；完成后 App 即时可用 |
| pi 首次启动引导（TUI 交互式 setup） | 非交互模式不触发 | 桥接始终以非交互参数拉起 pi，无此场景 |
| 电脑端剪贴板贴图 | 无直接通道 | App 附件替代（相册/文件） |
| 终端内 `@file` 直接引用手机文件 | 手机文件不在电脑 | 图片走 `prompt.images` base64；其余文件由桥接上传落盘后 @ 引用（批次3验证 ⚠️） |

## 7. 本版砍掉的范围（与理由）

1. **mDNS/自动发现桥接**：国产 ROM（含 HyperOS）mDNS 行为不可靠，误报率高；手动输入一次＋二维码扫码＋历史记录已覆盖，收益≈0。
2. **语音输入/朗读**：系统输入法已带，App 层重复建设。
3. **手机端直接编辑扩展源码**：场景低频且复杂度高；安装/开关已图形化，源码编辑留给电脑。
4. **会话树可视化（/tree 全功能）**：MVP 只做分叉/克隆入口与当前分支展示；全树浏览砍掉，后续迭代。
5. **多语言 i18n**：界面固定中文（代码内字符串集中存放，便于后续加）。
6. **sub-agent / plan mode / 主题市场 / iOS / 桌面端**：拍板禁做。

## 8. 验收

逐条 PASS/FAIL 见 `docs/acceptance.md`（批次4产出）；UI 依据 `docs/ui-spec.md`（A2，批次2产出后锁定）。

## 9. 架构变更记录（2026-09-20，用户拍板）

**变更**：从"App ↔ 电脑桥接 ↔ pi"变更为 **B1 纯本机**——pi 内嵌进 App 单包运行，不依赖电脑、不依赖 Termux（详见 `issues/ISSUE-017.md` 实测）。

```mermaid
flowchart LR
    subgraph APK["PiPocket 单 APK（Android）"]
        UI["Flutter UI（本文件 §2-§5 全部沿用）"]
        BR2["内嵌桥接（node 进程，绑 127.0.0.1）"]
        NODE["libnode.so（jniLibs，26.4.0 ARM64）"]
        PI2["pi --mode rpc（node 子进程）"]
        KEY["key 录入页 → 私有目录 auth.json"]
        NODE --> BR2 --> PI2
        UI <-- WS/REST 127.0.0.1 --> BR2
        KEY -.写入.-> PI2
    end
    PI2 -->|API Key| LLM["供应商 API"]
```

- §1-§8 的页面、映射表、数据结构**全部沿用**；仅以下调整：
  1. P1 连接页变为「引擎状态 + key 录入（一次性）+ 工作目录选择（App 私有/共享存储）」，远程连接留作后续迭代；
  2. 桥接代码形态从"电脑端 npm 工程"改为"随 APK 内置的 node 脚本"，REST 仍绑 127.0.0.1，认证 token 仍保留（防本机其他 App 访问）；
  3. pi 的 `PI_CODING_AGENT_DIR` 指向 App 私有目录；8 工具中的 bash 需要 App 内置 shell（busybox/bash，ISSUE-021）；
  4. 远程桥接（原 ISSUE-001~005）降级为可选迭代；新主线 ISSUE-017~021。
- 闸门实测结论（A/B 已过）：ARM64 node 26.4.0 + pi 0.85.1 RPC 在真机跑通；单 APK 形态可行。
