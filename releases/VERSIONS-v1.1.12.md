# PiPocket 交付版本清单 — v1.1.12 (124)

> 本文件是**唯一入库的交付记录**：`releases/*.apk` 按仓库约定被 `.gitignore` 排除，二进制不入库，
> 因此哈希与校验口径以此文件为准。
> 生成时间：2026-10-08。哈希由 Lead 在落盘后对 `releases/` 交付副本复算（`Get-FileHash` SHA-256）。

## 1. 版本

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.12 / 124** |
| 来源 | `app/pubspec.yaml`（`version: 1.1.12+124`）、`app/lib/app_version.dart`（`kAppVersion='v1.1.12'` / `kAppVersionCode=124`） |
| 包名 | `com.pipocket.pipoc`（PiPoC）、`com.pipocket.pipog`（PiPoG） |
| minSdk / targetSdk / compileSdk | 24 / 36 / 36 |
| ABI | 归档声明 `arm64-v8a` |

## 2. 产物与哈希

| 文件（工作区路径） | 字节数 | SHA-256 |
|---|---|---|
| `releases/pipoc-v1.1.12-arm64-release.apk` | 72,139,034 | `5923C3175710057BF0DC36D43E7016C3D65EAF7FB93D0277B2E160428CFC404D` |
| `releases/pipog-v1.1.12-arm64-release.apk` | 72,127,158 | `56692BF209A51BE953655622C87E438978EB60F2096B2F738D35E8EC46795909` |

**签名**：与 v1.1.0~v1.1.11 同一证书 `450abf95a807d7e4d39fe6dc8dec8f37c60b7fe5402c2891c0df6c6f4310b556` ⇒ 同签名覆盖安装保留数据。

**体积变化**：v1.1.11 = 75,261,202 B → v1.1.12 = 72,139,034 B（**−3,122,168 B**）。
原因：引擎资产换代后 `pi.tgz` 由 12,414,480 B 降到 **9,224,210 B**（裁剪：去 `@esbuild`/`@types`/`*.map`/`*.md`/docs/test；
保留 1.0.4 全部运行时外部依赖），净减体积大于本期新增的 MCP UI 代码。

## 3. 本版内容

### 3.1 ISSUE-079：pi 引擎换代 0.87.1 → 1.0.4（assetVersion 6 → 7）

- **资产三件套**：`app/assets/engine/pi.tgz` = **9,224,210 B**，sha256
  `b031b80163efa8385f43e9f9cf959f7c99bb2cb407cf146fe8813fc07af36c8b`；解包 **5,780 文件 / 45,162,991 B**；
  `engine_manifest.json` = `{"assetVersion": 7, "piVersion": "1.0.4"}`（逐字）。
- 顶层唯一目录 `pi-apk/`（`pi-apk/dist` + `pi-apk/node_modules`），与 App 既有路径假设一致
  （`engine_setup.dart` 期望 `pi-apk/dist/bundle/cli.js`）。
- **裁剪口径**：以 bundle 实际引用的外部包为根做依赖闭包，剔除 `@esbuild`、`@types`、`*.map`、`*.md`、
  `docs/`、`test(s)/`、`examples/`；保留 `openai` / `@google/genai` / `@aws-sdk/*` / `quickjs-wasi` /
  `@silvia-odwyer/photon-node` / `@earendil-works/*` 等运行时依赖（与 0.87.1 资产同口径，避免供应商回归）。
- **本地探针**（node 24 + 该资产，无凭证）：`get_state` / `get_commands` / `get_available_models` /
  `get_available_thinking_levels` / `get_session_stats` / `get_entries` / `get_fork_messages` /
  `new_session` / `set_*` / `abort` / `compact` 全部返回结构合法的 response；
  `switch_session.sessionPath` = 成功、`set_model{provider,modelId}` 参数解析正确（错误文本证明已解析）。
- **App 侧适配（代码，2 处）**：
  1. `get_session_stats` 在 1.0.4 **移除 `contextUsage`** ⇒ 新增 `EngineService.percentFromStats()`：
     优先旧字段，否则 `tokens.total / get_state.model.contextWindow` 折算百分数，取不到即占位（不猜）。
  2. `prompt/steer/follow_up` 响应新增 **`data.disposition`**；`handled` = 被扩展命令消费、**不会起 run**
     ⇒ `chat_page` 不再死等 `agent_settled`（`_handledNoRun()`，`_send` 与 `_selfTest` 两处收尾）。
- **models-store**：1.0.4 起该文件是 **pi 自管的用户级商店**（首启写 `{}`，目录内嵌在 dist）⇒
  App 由「每次启动无条件覆盖」改为 **write-if-missing**（`engine_setup._ensurePiHome`），
  出厂种子同步改为 `{}`（避免把 0.87.1 时代的旧目录灌进 1.0.4）。
- **真机（平板）**：装 v1.1.12 后引擎页横幅「资产已过期（设备 6 / 内嵌 7）」→「重装引擎资产」
  （进度「已解压 N 个文件」）→ 横幅消失；**设置「关于」卡实时探测逐字 `pi 1.0.4`**；
  真机 prompt 往返（`ok104on104`）、**bash 工具卡**（`echo hello-pocket-99` → ✓ + 输出回执）、流式渲染均 PASS。

### 3.2 ISSUE-080：MCP 管理 UI（首版）

- 新增 `app/lib/mcp_config.dart`（纯 Dart，可测）：`pi mcp list --json` 解析、`pi mcp add` 参数构造、
  OAuth URL 提取、`mcpServers` 名称索引；`app/lib/mcp_manager.dart`：把 `pi mcp list/add/remove/login/logout`
  接到 App 的**一次性 CLI 通道**；`app/lib/ui/mcp_page.dart`：列表（名称/暴露/作用域/状态/工具/原始错误）+
  新增 stdio/HTTP + 删除 + 登录（复制授权 URL 兜底）+ 退出登录 + **项目级 `.pi/mcp.json` 只读展示** + CLI 原文。
- 设置页新增「扩展与生态 → **MCP 服务器**」组与二级导航项（管理入口）。
- 真机 PASS：组与页面渲染；`pi mcp list --json` 退出码 0；**UI 新增** `demo-ui`（stdio `/system/bin/sh`）
  → 卡片如实显示 `codemode / 全局 / failed` + 原始错误；**UI 删除** → 回到空列表（设备无残留）。
- 未验证（如实）：HTTP 新增与 OAuth 登录复制（离线无可用 MCP/授权端点）；「启停」首版以
  `exposure=hidden`（不暴露）表达，进程级启停留待 pi 的 `/mcp` 命令通道（TODO B11）。

## 4. 构建口径（可复现）

- 私有副本：`F:\workspace\pipocket-rel-build\app`（`robocopy /MIR`，排除 build/.dart_tool/.gradle*/key.properties/local.properties）。
- 环境：`JAVA_HOME=C:\Program Files\Java\jdk-22`、`GRADLE_USER_HOME=F:\workspace\.gradle-home-b`。
- 命令：`flutter build apk --release --flavor pipoc|pipog --target-platform=android-arm64`（前台；各 23.1s）。
- 落盘后对 `releases/` 副本复算 SHA-256 ⇒ 与上表逐字节一致。

## 5. 验证状态

| 项 | 结论 |
|---|---|
| 版本闸门 | `dumpsys package`：versionName 1.1.12；两包 versionCode=124（aapt2 复核见 v1.1.11 同法） |
| 宿主机闸门 | `dart analyze`（app）→ **No issues found!**；`tools/run-logic-tests.ps1` → **27/27**（新增 `mcp_config_test`） |
| 引擎闸门 | 关于卡实时 `pi 1.0.4`；assetVersion 7；本地 RPC 探针全绿；真机 prompt/工具卡/流式 PASS |
| MCP 闸门 | 设置组 + 页面 + CLI 通道 + UI 新增/删除 真机 PASS |
| 未覆盖（如实） | 手机侧（OPPO PMA110）按用户要求延后；compact 回执与图片附件未在 1.0.4 复测；codemode 未真机跑（App 默认工具集 8 项不含它）；HTTP/OAuth 真机未验 |
