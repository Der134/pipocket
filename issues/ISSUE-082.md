# ISSUE-082 F2：MCP 工具暴露管理（4 级 `exposure` + `toolExposure`，直读写 `<pihome>/mcp.json`）

> **状态**：✅ **已落地 + 真机验证（2026-10-09，v1.2.1 / 190；代码 HEAD `4f5290d`）**。
> 闸门：`dart analyze` 0 / 逻辑测试 **28/28 文件**（本文件新增 44 条断言）/ 单包前台构建 `√ Built … (68.9MB)` /
> 平板覆盖安装 `Success`（数据保留）/ 截图非白比 0.8556–0.9995（11 张，无整页空白）。
> 真机链路：抽屉改 `exposure=deferred` + 覆盖 `special_tool=hidden` ⇒ 卡片 `deferred · 工具级覆盖 ×1`；
> **`pi mcp list --json` 回显 `"exposure": "deferred"` 且 `"errors": []`**（pi 自身配置加载器 = 独立判据）；
> 引擎重启 + 页面重载后重开抽屉覆盖仍在（持久）；验完已删除探针服务器（设备还原）。
> 证据 `_scratch/f2-verify-2026-10-09/README.md`（11 张截图 + 非白比 + CLI 原文）；交付记录 `releases/VERSIONS-v1.2.1.md`。
> **范围定案（真机实验后）**：原候选「工具暴露**五级** UI」⇒ **修正为「MCP 4 级 `exposure` + 服务器级/工具级 `toolExposure`」**
> —— 第五级 `model-only` 在 MCP 上**不可达**（真机 `EXIT=1`：`exposure must be one of "codemode", "deferred", "direct", "hidden"`）。
> 证据 `_scratch/mcp-exposure-probe-2026-10-09/README.md`；范围同步见根 `TODO.md` §7 / §7.1。
> **定位**：功能书 §5.3:529-540（工具暴露等级）；ISSUE-080（MCP 管理 UI 首版）的**范围补全**——
> 首版只做了「新增时选 exposure」，**没有**对既有服务器改 exposure、也没有任何 `toolExposure` 入口（App 侧 0 命中）。
> **硬约束**：D12 零额外 token（本项纯本地文件读写，零 token）；D19 的「App 不直接读写 mcp.json」**由本项修订**（见 §5）；
> D21 UI 冻结下只做**增量**（不改令牌语义、不动既有卡片主视图结构）。
> **来源**：用户 2026-10-09 选定（根 `TODO.md` §7 F2）；功能书 §5.3:529-540。

---

## 1. 背景（能力与边界，全部实证）

- **MCP 只有 4 级暴露**（`dist/core/mcp-servers.js:37` `MCP_EXPOSURES = ["codemode","deferred","direct","hidden"]`）；
  `codemode-deferred` 是**别名**，pi 落盘/回显时规范化为 `codemode`（`:39` `MCP_EXPOSURE_ALIASES`）。
- **工具级覆盖 `toolExposure`** = 服务器条目下的 map：`{ "<工具名或含 * 的匹配式>": "<4 级之一>" }`；
  解析顺序 = **精确名 →（按书写序）首个命中的通配式 → 服务器级 `exposure` → 缺省 `codemode`**
  （`dist/core/mcp-servers.js:126-136` `getMcpToolExposure`）。
- **校验在 pi 侧**：非法值 ⇒ 该服务器**整条被跳过**并进 `errors[]`（`config.js:83-87`）⇒ App **只能写 4 个合法值**。
- **为什么必须直读写文件（而不是走 `pi mcp` CLI）**：
  ① CLI **无** `--tool-exposure` 选项（`extensions/mcp/cli.js:212-225` 选项表实测）；
  ② `pi mcp add <同名>` 会**整体替换**该条目（`extensions/mcp/config.js:152-162`），而 App 的 `add()` 不回填
  `command`/`url`/`args`/`env`/`headers`/`description` ⇒ 改 exposure 走 CLI 会**丢配置**；
  ③ `pi mcp list --json` 的 `toolExposure` 是**从「已连接工具的生效暴露」反推**的覆盖项（`cli.js:369-376`：
  `connection.tools` 为空则不输出）⇒ **读不回用户配置的 toolExposure**，只能读配置文件。
- **pi 自身的写入口语义（照抄，不发明）**：`updateMcpServerConfig`（`config.js:123-147`）—— 写 `exposure` 时，
  若值为 `codemode` **且该条目不是覆盖项**（无 `command`/`url`/`type`）⇒ **删除 `exposure` 键**（回到默认）；
  写文件时保留其余内容与原缩进（`config.js:190-192`）。
- **两级文件与覆盖关系**：全局 `<pihome>/mcp.json`；项目 `<cwd>/.pi/mcp.json`（仅受信任项目加载）。
  项目条目**替换**同名全局条目；**无 `command`/`url`/`type` 的项目条目只覆盖** `enabled`/`exposure`/`toolExposure`
  （`config.js:36` `OVERRIDE_KEYS`、`:64-82`）⇒ 有项目覆盖时，改全局 exposure **不生效**（UI 必须禁用并说明）。
- **App 侧现状**：`mcp_config.dart:14` 已有 4 级常量与中文文案；`mcp_page.dart:251` 只**只读**显示 `暴露策略:`；
  exposure 唯一写入点 = 新增抽屉（`mcp_page.dart:358,383,411-417`，走 `pi mcp add`）；`toolExposure` **0 命中**。

## 2. 【做什么】

1. **纯 Dart 配置层**（`app/lib/mcp_config.dart`，不依赖 Flutter）：mcp.json 条目解析 + 两处写回纯函数
   （`setMcpExposureIn` / `setMcpToolExposureIn`），语义与 pi `updateMcpServerConfig` 对齐；
   失败**闭合**（服务器不存在 / 值非法 / JSON 坏 ⇒ 抛错，绝不写坏文件）。
2. **归口 `SettingsManager`**（架构纪律 §5.1）：`readMcpText` / `mcpEntries` / `setMcpExposure` / `setMcpToolExposure`，
   读写 `<pihome>/mcp.json`；只写**全局**文件，项目级 `.pi/mcp.json` 仍只读。
3. **UI（增量）**：MCP hub 卡片的「暴露策略」行改为**可点** ⇒ 打开「暴露策略」抽屉：服务器级 4 级选择 +
   工具级覆盖列表（增/改/删，允许 `*` 匹配式）；保存后**重启引擎生效**（与既有口径一致）；
   有项目级覆盖或项目级服务器时**禁用编辑**并写明原因。
4. **卡片显示**：暴露策略按**配置文件**显示（`toolExposure` 覆盖项数一并显示），运行态仍取 `pi mcp list --json`。
5. **逻辑测试**：`app/test/logic/mcp_config_test.dart` 扩断言（保留其他字段/服务器、别名归一、`codemode` 回默认删键、
   非法输入抛错、通配式、空 map 删键）。
6. **文档与闸门**：ISSUE 本文件 + INDEX、`DECISIONS.md` D23（修订 D19 的「不直接读写 mcp.json」）、
   `MEMORY.md` 架构约定、`TODO.md` §7.1、`CHANGELOG.md` + 交付记录。

## 3. 【验收标准】

- [x] 纯函数：写 exposure/toolExposure 后**其余字段（command/args/url/env/headers/description/enabled/timeout/auth）
      与其他服务器、顶层键逐字保留**（逻辑测试断言）
- [x] 与 pi 语义对齐：`codemode` 写入非覆盖项 ⇒ **删键**（回默认）；`codemode-deferred` ⇒ 落盘为 `codemode`；
      非法值/未知服务器/坏 JSON ⇒ **抛错且不落盘**
- [x] 真机：卡片可改 exposure ⇒ 重启引擎后 **`pi mcp list --json` 回显该值**（pi 自身配置加载器 = 独立判据）
- [x] 真机：工具级覆盖写入后**回读持久**（重进抽屉仍在），且 `pi mcp list --json` **`errors` 为空**（pi 校验通过）
- [x] 项目级覆盖/项目级服务器：编辑入口禁用且写明原因（不改项目文件）
- [x] `dart analyze` 0 问题；`tools/run-logic-tests.ps1` 全绿；单包前台构建 + 覆盖 `releases/`；
      平板装机 + 截图验页（非白比 > 0）

> 未勾选项：无。**未验证项**见 §6（`toolExposure` 生效暴露 / 通配式真机匹配 / 手机侧装机）——**不计入 PASS**。

## 4. 【被什么阻塞】

- **无外部阻塞**（真机 `02888C1205441540` 在线）。
- **判据缺口（如实）**：`toolExposure` 不经 `pi mcp list --json` 回显（`cli.js:369-376`），
  真机只能证「文件回读持久 + pi 校验无错」；要拿到**生效暴露**证据需一个**可连接的 MCP 端点**（当前无）。

## 5. 与 D19 的冲突（必须显式修订）

D19（2026-10-08）明确 **Rejected ②「App 直接读写 mcp.json 文件」**，理由 = 「会绕过 pi 的字段语义收敛点，
引擎一升级即漂移」。本项**必须**直写该文件（§1 三条实证：无 CLI 入口 / CLI 会丢配置 / CLI 读不回 `toolExposure`）
⇒ 处置：**新增 D23 修订 D19**，并把风险控制写进代码——① 只写 pi 定义的 4 个值（写前校验）；
② 不发明字段语义，写回行为逐条对齐 `updateMcpServerConfig`；③ 写前解析失败即拒绝；
④ 项目级文件继续只读。

## 6. 未知 / 残余（不得当结论引用）

- [ ] `toolExposure` **生效**暴露未验证（需可连接的 MCP 端点；`pi mcp list --json` 不直出配置值）。
      已证的是：**写入持久 + pi 校验无错（`errors: []`）**。
- [ ] 通配式（含 `*`）在真机的实际匹配行为未验证（源码级已回源：`toolPatternRegExp`，精确名优先）。
- [ ] 写文件与 pi 自身写文件（`/mcp` TUI）并发时的竞态未测（App 侧无并发写入口）。
- [ ] `autoEnableCodemode`（顶层键）未纳入 UI（本项不碰，保留用户原值）。
- [ ] 手机侧（PMA110）装机未验（本轮未接入）。

## 7. 证据

- 真机实验（4 级 / 别名 / `model-only` 拒绝 / `toolExposure` 静默接受但不回显）：
  `_scratch/mcp-exposure-probe-2026-10-09/README.md`
- 源码回源（本机解包 `pi.tgz`，assetVersion 7）：`_scratch/pi-dist-inspect-2026-10-09/pi-apk/dist/`
  - `core/mcp-servers.js:37-39,107-136,141-159`（取值 / 别名 / 解析顺序 / 校验）
  - `extensions/mcp/config.js:36,64-82,105-117,123-162,181-193`（两级文件 / 覆盖键 / 写回语义 / 缩进保留）
  - `extensions/mcp/cli.js:212-225,369-376`（无 `--tool-exposure`；`list --json` 的 `toolExposure` 是反推值）
- App 侧落点：`app/lib/mcp_config.dart`、`app/lib/settings_manager.dart`、`app/lib/ui/mcp_page.dart`、
  `app/test/logic/mcp_config_test.dart`
