# ISSUE-079 阶段 1：pi 引擎资产换代 0.87.1 → **1.0.4**（assetVersion 6 → 7）

> **状态**：✅ **已修 PASS（2026-10-08，v1.1.12 / 124；平板）**——引擎换代落地并真机验证；
> 残余（手机侧、compact/图片/codemode 复测、`rpc-probe.md` 口径回填）见 §7。
> **前置**：根 `RESEARCH.md` §6（R11~R16，2026-10-06 升级研究）；根 `pi-agent-feature-book.md`（本机 1.0.3 功能书）；
> `pi.dev/changelog` 2026-10-05 抓页（`_scratch/pi-changelog.txt`）。
> **背景一句话**：内嵌引擎停在 0.87.1（2026-09-24 phase-56 升级所得），此后 pi 经 0.99.0（codemode / MCP / 工具暴露 /
> 虚拟模型）、1.0.0（全屏 TUI / codemode 瘦身 / 图像生成）到 **1.0.4**（2026-10-05）——本 issue 把引擎换代补齐，
> 它是阶段 2 全部新能力的**地基**。

---

## 1. 决策与目标（已拍板）

| 点 | 拍板值 | 拍板人/时间 |
|---|---|---|
| 目标版本 | **1.0.4**（不逐版追、不先上 1.0.3） | 用户 2026-10-06 |
| 资产版本 | `assetVersion` **6 → 7**（发布口径 #1：换 `pi.tgz` 必 bump，否则老装机永跑旧资产） | 同上 |
| 阶段定位 | 「阶段 1 立项」——阶段 2（MCP UI 等）**不得绕过本项先行** | 同上 |

## 2. 【做什么】

1. **获取 1.0.4 运行集**：从 npm 拉 `@earendil-works/pi-coding-agent@1.0.4` **及其完整依赖树**（先例：ISSUE-018 / phase-56）。
   本机 `F:\Pi` 现状是 1.0.3 ⇒ 需先取 1.0.4（npm registry 或 pi.dev 安装器）；1.0.4 与 1.0.3 差异极小
   （`--tools` 通配 / `--no-mcp` / codemode `tools.read()` 回图，见 `_scratch/pi-changelog.txt:50-99`）。
2. **裁剪（沿用 ISSUE-018 原则）**：剔构建期/非本平台/未用供应商（`@esbuild/*`、`@aws-sdk/*`、`@types/*`、
   包内 `*.md`/`*.map`/`docs/`/`test*`）；**必留新增依赖**：`@earendil-works/{chord,pi-ai,pi-agent-core,pi-codemode,pi-mcp,pi-tui}`、
   `quickjs-wasi`（`quickjs.wasm` + `extensions/*.so`）、`@silvia-odwyer/photon-node`、`typebox`、`jiti`、`undici`、
   `highlight.js`、`grok-mermaid`、`proper-lockfile`、`ignore`/`minimatch`、`hosted-git-info`、`semver`、`cross-spawn`、
   `brace-expansion`、`diff`、`chalk`、`yaml`（1.0.3 `package.json` dependencies 实测清单，见 RESEARCH R14）。
   首轮**不删** `pi-tui` 桌面 `.node` prebuilds（0.87.1 资产同口径已保留且 RPC 全通；瘦身另立可选子项）。
3. **打包 `pi.tgz`**：顶层唯一目录 `pi-apk/`（与现资产同构：`pi-apk/dist` + `pi-apk/node_modules`）；
   更新 `app/assets/engine/engine_manifest.json` = `{"assetVersion": 7, "piVersion": "1.0.4"}`。
4. **App 侧适配（代码，外科手术式）**：
   a. **消费 `data.disposition`**（0.99.0 新增）：`prompt`/`steer`/`follow_up` 响应中 `handled` = 被扩展命令/输入
      处理器消费、**不会起 run** ⇒ 不得死等 `agent_settled`（RESEARCH R14-①，U12 需先读 `chat_page.dart` 发送链路确认）。
   b. **RPC 字段漂移复测**：R3 的 7 处差异（`get_commands` sourceInfo / `contextUsage.percent` 百分数小数 /
      `--no-session` 无 sessionFile / AssistantMessage 附加字段 / thinkingLevelMap / steeringMode 默认值）在 1.0.4 回源对照，
      更新 `pipocket/docs/rpc-probe.md`（顶部版本口径一并回填，E5）。
   c. 确认真机 `settings.json` 既有键在 1.0.4 无移除/改名（`shellPath`/`npmCommand`/`httpIdleTimeoutMs`/`compaction.*` 等）。
5. **出厂资产复核（顺带）**：`app/assets/engine/settings.json` 的 `defaultModel` 改真实 id（ISSUE-074 / A2 口径）；
   内置默认模型表复核（ISSUE-068 / A1 的 410 问题——**是否同批处理待拍板，不阻塞主体**）。
6. **验证链（无证据不得写 PASS）**：
   - 本地探针：managed node + 1.0.4 资产跑 `--mode rpc`（复用 `_scratch/probe-*.mjs` 方法论）——冒烟：
     `get_state` → `prompt` → 工具调用（read/bash/edit/write）→ 会话操作。
   - **codemode 实测**（新能力验收点 U9）：`quickjs-wasi` 在 libnode.so 上可用（纯 `WebAssembly.*` 加载，无 `node:wasi` 依赖，
     grep 已证；**真机仍需跑一次脚本坐实**）。
   - 真机闸门：双机（平板 `02888C1205441540` / 手机 `3B1647011PA00000`）「资产过期提示 → 重装 → 启动」→
     对话 / 工具卡 / 图片附件 / compact 回执 / 七项会话操作全回归。
7. **交付**：重打双 flavor APK（构建纪律 §5.2：镜像目录 + keystore + `JAVA_HOME=jdk-22`），**覆盖 `releases/`**，
   版本号三处同步（`pubspec.yaml` / `app_version.dart` / `main.dart`），登记 CHANGELOG。

## 3. 【验收标准】

- [ ] `pi.tgz` 顶层唯一目录 `pi-apk/`；`engine_manifest.json` = **assetVersion 7 / piVersion 1.0.4**（逐字核对）
- [ ] 资产三件套登记：tgz 体积 / sha256 / 解包文件数与字节数（对齐 ISSUE-078 §2 口径）
- [ ] 本地探针：1.0.4 资产 RPC 冒烟全过（`get_state`/`prompt`/`set_model`/`compact` 帧可解析）
- [ ] 真机「关于卡」逐字 `pi 1.0.4`（对照现 `pi 0.87.1 · node 26.4.0`）
- [ ] 空会话首条 prompt 成功（**若同批修 A1**：默认模型不再 410；未修则登记现状）
- [ ] 工具卡（read/bash/edit/write）+ 图片附件（`prompt.images`）+ 流式渲染 + compact 回执不回归（双机截图）
- [ ] 七项会话操作回归：列表 / 继续 / 新建 / 删除 / 重命名 / 分叉 / 克隆 / 导出 HTML
- [ ] `disposition: "handled"` 路径不死等（读码 + 至少一个扩展命令真机用例）
- [ ] codemode：真机跑一次 `builtin:codemode` 脚本成功（或如实登记失败 + 回滚评估）
- [ ] `dart analyze` 零问题；`tools/run-logic-tests.ps1` 全绿（基线 24/24 不缩水）
- [ ] 双 flavor APK 重打并覆盖 `releases/`；sha256 与体积登记；版本三处同步无漂移
- [ ] `docs/rpc-probe.md` 版本口径回填（E5）或标注「历史留档」

## 4. 【被什么阻塞】

- **无外部阻塞**；执行前提两条：① 联网获取 1.0.4 包（npm 源）；② 双机在线（真机闸门）。
- **待拍板子项（不阻塞主体）**：A1（410 引导/默认表）是否随本批；`pi-tui` 桌面 prebuilds 是否瘦身。
- **依赖链**：本项是 **ISSUE-080（MCP UI）及其后阶段 2 全部项的硬前置**。

## 5. 已知风险与对策

| 风险 | 等级 | 对策 |
|---|---|---|
| `quickjs-wasi` 在 libnode.so 实测失败（WASI shim 异常） | 中 | 本地探针**先于**真机做；失败则 codemode 降级为「不启用」（`defaultTools` 不含 `codemode` 时它是惰性的），**不阻塞主链** |
| 裁剪误删新依赖导致真机 `MODULE_NOT_FOUND` | 中 | 裁剪后本地探针跑通才打包（R10 教训：解 `pi.tgz` 本地复现）；`tools/check-engine-libs.dart` 扩展核对 |
| 体积膨胀超预期（现 APK 73.7MB 基线） | 低 | 首轮实测增量后如实登记；瘦身选项（docs/man/examples 剔除）预算 ≈3.6 MiB（R14） |
| RPC 字段漂移打穿现有 UI | 中 | 1a/1b 适配点先行；真机闸门覆盖七项会话操作 |
| 1.0.4 引入新事件/新工具卡未渲染 | 低 | `engine_service.dart` 事件广播为透传设计（`_onLine:557-564`）；工具卡有缺省回显 |

## 6. 关联

- 研究依据：根 `RESEARCH.md` §6（R11 版本链 / R12 命令集 33=33 / R13 增量分域 / R14 适配点 / R16-U9~U12）
- 先例：ISSUE-018（首次资产打包）、phase-56（0.85.1→0.87.1 升级，`4cbd072`）、ISSUE-078（assetVersion 5→6）
- 同批可选项：ISSUE-074（A2 出厂默认）、ISSUE-068（A1 410）、TODO B9（APK↔HEAD 对账）
- 后续：ISSUE-080（MCP 管理 UI，**阻塞于本项**）、阶段 2 其余四项（codemode 工具卡 / 9 命令补齐 / 包管理 GUI / skills·prompts UI）

## 7. 落地记录（2026-10-08，v1.1.12 / 124，平板）

**已 PASS**

- 资产：`pi.tgz` 9,224,210 B sha256 `b031b801…36c8b`；解包 5,780 文件 / 45,162,991 B；顶层唯一 `pi-apk/`；
  `engine_manifest.json` = `{"assetVersion": 7, "piVersion": "1.0.4"}`。
- 裁剪：bundle 引用闭包为根（剔 `@esbuild`/`@types`/`*.map`/`*.md`/docs/test），保留 1.0.4 运行时依赖（含 provider SDK，避免回归）。
- 本地探针（无凭证）：`get_state`/`get_commands`/`get_available_models`/`get_available_thinking_levels`/
  `get_session_stats`/`get_entries`/`get_fork_messages`/`new_session`/`set_*`/`abort`/`compact` 均返回合法 response；
  `switch_session{sessionPath}` = 成功；`set_model{provider,modelId}` 参数解析正确。
- App 适配：① `percentFromStats()`（`get_session_stats` 不再有 `contextUsage`）；
  ② `_handledNoRun()`（`disposition=handled` 不死等 `agent_settled`）；③ `models-store.json` 改 write-if-missing + 种子 `{}`。
- 真机（Xiaomi Pad 7S Pro）：横幅「设备 6 / 内嵌 7」→「重装引擎资产」→ 横幅消失；**关于卡实时 `pi 1.0.4`**；
  prompt 往返 `ok104on104`；**bash 工具卡** + ✓ + 输出回执；流式渲染；会话列表/新建/切换路径可用。
- 闸门：`dart analyze` 0 问题；逻辑测试 27/27；双 flavor 构建并覆盖 `releases/`（`VERSIONS-v1.1.12.md`）。

**未验证（如实，登记 TODO B12）**

- 手机侧（OPPO PMA110）装机与回归：用户 2026-10-08 拍板延后。
- compact 回执（小会话短路 + 大会话 stall 史）、图片附件（`prompt.images`）、codemode 真机脚本
  （App 默认工具集 8 项不含 codemode ⇒ 属风险表预告的「不启用」降级态）、七项会话操作全量（本轮验了列表/新建/切换）。
- `docs/rpc-probe.md` 版本口径回填（原 §3 验收项 E5）未做。
