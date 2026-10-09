# ISSUE-081 F1：codemode / tool_search 启用（pi 1.0.4 内置扩展落地）

> **状态**：🟢 **已立项（2026-10-09）**；**U9 探针 PASS**（真机运行时可跑，证据 `_scratch/u9-probe-2026-10-09/README.md`）；
> **设备级激活 A/B PASS**（`defaultTools` 加 `"codemode"` ⇒ 请求 tools 数组 8→9，实测 **+2,112 B/请求**，证据 `_scratch/codemode-activation-probe-2026-10-09/README.md`）；
> **App 侧代码已改**（`settings_merge.dart` 纯函数 + `settings_manager.dart` 委托 + 设置页说明；`dart analyze` 0 / 逻辑测试 **28/28**）。
> **阻塞**：无外部阻塞。**待拍板已定**：用户 2026-10-09 选 **(a) 接受 token 增量、但默认关闭、由用户手动开**（实测增量 ≈0.5–0.7k token/请求，只在开启后产生）。
> **仍未验证**：设置页开关的**真机 UI 链路**（待装机截图）；端到端脚本执行（模型 → `codemode` → 脚本内调工具）。
> **定位**：pi 0.99.0 起 codemode / tool_search 为**内置扩展**（`dist/extensions/index.js:9-11`），
> **注册但默认不激活**（`dist/extensions/codemode/index.js:5-7`）；App 原为降级态——默认工具集 8 项不含二者。
> **来源**：用户 2026-10-09 选定（根 `TODO.md` §7 F1）；`RESEARCH.md` R13/R16-U9；功能书 §5.2:520-527、§6.3:607-620。

---

## 1. 背景（能力与边界，全部实证）

- **激活开关（1.0.4 源码实证）**：`codemode` 以 `defaultActive: false` 注册；官方注释原文
  "Activate it with `--tools`, the `defaultTools` setting, or `setActiveTools()`"（`extensions/codemode/index.js:5-7`）。
  引擎侧：未传 `--tools` 时 `initialActiveToolNames = settingsManager.getDefaultTools() ?? DEFAULT_TOOL_NAMES`
  （`core/agent-session.js`；`DEFAULT_TOOL_NAMES = ["read","bash","edit","write"]`）。
  ⇒ **`settings.json` 的 `defaultTools` 加入 `"codemode"` 即激活**；App 当前不传 `--tools`，该路径成立。
- **工具名**：`CODEMODE_TOOL_NAME = "codemode"`（`extensions/codemode/tool.js:31`）；tool_search 同理为独立内置扩展。
- **运行时**：QuickJS（`quickjs-wasi`，纯 WASM）+ 每脚本一个 `worker_threads` Worker；沙箱内**无 Node API / 无文件系统 / 无网络 / 无定时器**，
  唯一能力是调用注入的工具与 `models`（功能书 §6.3）。
- **真机可行性（本轮实测）**：`libnode.so v26.4.0` 上 wasm 编译 41ms、VM 起 317ms、工具桥 139ms、总 529ms；
  沙箱内 `typeof fetch === "undefined"`（隔离成立）；宿主收到脚本发起的工具调用（`hostCalls=1`）。
- **打包完整性**：资产含 `quickjs-wasi`（`quickjs.wasm` 637,405 B + 5 个 WASI 扩展 `.so`）与 `@earendil-works/pi-codemode`；
  App 走 `dist/bundle/cli.js` ⇒ runtime = bundled-node ⇒ worker 解析为 `dist/bundle/chunks/codemode-worker.js`（**资产内存在**，74,623 B）。
- **App 侧现状（障碍）**：`settings_manager.dart:184-210` 的工具开关是**硬编码 8 项**
  （read/bash/powershell/edit/write/grep/find/ls），`setToolEnabled` 会**整体重写** `defaultTools` 列表
  ⇒ 现在的 UI 表达不了 `codemode`，直接加键会被下一次开关操作抹掉。

## 2. 【做什么】

1. **工具集开关扩展**（最小改动，`settings_manager.dart`）：把工具清单从硬编码 8 项改为「8 项 + 内置扩展工具」，
   新增 `codemode`（可选 `tool_search`）；`toolStates()`/`setToolEnabled()` 保持现有语义
   （整体重写 `defaultTools`，不引入 `+name/-name` 新机制——除非 §5 拍板要求）。
2. **设置页 UI**：工具分区加开关 + 一句白话说明（「沙箱脚本工具：模型可写 JS 脚本批量调用工具，省上下文」）；
   **必须写明「重启引擎后生效」**（`defaultTools` 是启动期读取，无 RPC 热改通道——与 MCP 页同口径）。
3. **工具卡渲染核查**（`chat.dart` 工具卡 + `codeBg` 亮度自适应）：codemode 的工具卡要能显示**脚本源码 + 输出**，
   不得 overflow / 不得整页空白（AGENTS §5.2）；沿用 F-20 的「彩色 `codeBg` 文字按亮度自适应」规则。
4. **失败路径可见**：脚本语法错 / 超时 / 沙箱崩溃要有可读回执（不许静默 no-op——ISSUE-075 教训）。
5. **文档与闸门**：更新 `TODO.md` §7 F1 状态、`CHANGELOG.md`、交付记录；每版跑 analyze / 逻辑测试 / 双 flavor / 双端装机 / 截图验页。

## 3. 【验收标准】

- [ ] 设置页可开/关 `codemode`，写入 `settings.json` 的 `defaultTools`；**重启引擎后**该工具真的进入活跃工具集
      （**引擎级已证**：设备 A/B 实测 tools 8→9，见 §5 与 `_scratch/codemode-activation-probe-2026-10-09/`；**App UI 链路待装机截图**）
- [ ] **A/B 对照**：开 → 真机会话内一次 codemode 工具调用成功（工具卡显示脚本与输出）；关 → 同一会话链路下该工具不再出现（F-016「开关必须配能证伪的对照」）
- [ ] 回归：关闭态下既有 8 项工具行为不变（read/bash/edit/write/grep/find/ls/powershell 至少各 1 次可用证据）
- [ ] 失败态：脚本语法错 / 超时 / 沙箱错误各有一条可读回执（截图或工具卡原文）
- [ ] 逻辑测试：`defaultTools` 合并/重写语义（含既有 8 项不被丢）有断言，`run-logic-tests.ps1` 全绿
- [ ] `dart analyze` 0 问题；双 flavor 前台构建 + 覆盖 `releases/`；平板装机 + 截图验页（非白比 > 0）

## 4. 【被什么阻塞】

- **无外部阻塞**。唯一前置 U9 已 PASS。
- 需用户知悉的成本项：端到端验收需要 **≥1 次真实模型调用**（会走用户凭证计费；按 F-018 教训，先标价、限次）。

## 5. token 成本（**已拍板 (a)**，含实测）

- **FACT**：`codemode` 激活后其工具描述进入请求上下文；`codemode.inlineBudget` 默认约 **3000 估算 token**（功能书 §6.3:619）。
- **冲突**：D12（2026-09-24）写「引入第三方包的前提是**任何功能零额外 token 消耗**」。codemode 是 pi 内置扩展（非第三方包），
  但它确实**增加每轮请求的 prompt token**。
- **用户拍板（2026-10-09）**：选 **(a) 接受增量、但默认关闭、由用户手动开启**。
- **实测对照（假 key + 设备本地 mock provider，零真实调用）**：`defaultTools` 8 项 → 9 项（加 codemode）时
  `bodyBytes` **9,026 → 11,138（+2,112 B）**、`systemPromptBytes` 2,776 → 2,963；按 3.5–4 B/token 粗估 ≈ **0.5–0.7k token/请求**，
  **远低于** `inlineBudget` 默认 3000。默认关闭 ⇒ 不开启时该增量为 0。
  证据 `_scratch/codemode-activation-probe-2026-10-09/README.md`。

## 6. 未知 / 残余（不得当结论引用）

- [ ] 端到端（模型 → `codemode` 工具 → 脚本 → 真实工具）**未跑过**：本轮只验运行时 + 工具桥 + 引擎级激活。
- [x] ~~`defaultTools` 含 `codemode` 时引擎是否真的激活~~ → **已证（2026-10-09 设备 A/B）**：请求 tools 数组 8→9 含 `codemode`（`_scratch/codemode-activation-probe-2026-10-09/`）。
- [ ] **App UI 链路未验证**：设置页开关 → `settings.json` → 引擎生效，需装机截图 + 诊断包 settings.json 双证据。
- [ ] `tool_search` 与 codemode 的**协同**（`deferred` 暴露的 MCP 工具经 `tool_search` 载入）未验。
- [ ] codemode 工具卡在 Flutter 侧的实际渲染形态未知（需一次真实调用才能定稿）。

## 7. 证据

- 运行时探针（U9）：`_scratch/u9-probe-2026-10-09/README.md`、`u9_probe.mjs`（真机 529ms / 本地基线 216ms）
- **激活 A/B + token 实测**：`_scratch/codemode-activation-probe-2026-10-09/README.md`、`mock_openai.mjs`
- 资产解包实证：`pi.tgz`（9,224,210 B，assetVersion 7）→ `pi-apk/dist/extensions/{index.js,codemode/*}`、
  `node_modules/{quickjs-wasi,@earendil-works/pi-codemode}`、`dist/bundle/chunks/codemode-worker.js`
- 引擎侧语义：`dist/core/agent-session.js`（`initialActiveToolNames` / `usesDefaultTools`）、`dist/core/settings-manager.js`（`DEFAULT_TOOL_NAMES`）
- App 侧代码：`app/lib/settings_merge.dart`（纯函数 `toolStatesFrom`/`toggleTool`）、`app/lib/settings_manager.dart`（委托）、
  `app/lib/settings_page.dart`（工具组说明文案）、`app/test/logic/tool_list_test.dart`（22 断言）
