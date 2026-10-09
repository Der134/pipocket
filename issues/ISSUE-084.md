# ISSUE-084 F4：资源管理 UI（Skills / Prompt Templates / Themes）

> **状态**：✅ **已落地 + 真机验证（2026-10-09，v1.2.4 / 193；代码 HEAD `dbf2e19`）**。
> 闸门：`dart analyze` 0 / 逻辑测试 **30/30 文件**（新增 `resource_catalog_test`，39 断言）/ 单包前台构建 `√ Built … (68.9MB)` /
> 平板覆盖安装 `Success`（数据保留）/ 截图非白比 0.6845–0.9986。
> 真机：经**设置页 `skills`/`prompts`/`themes` 路径列表**把 `/sdcard` 样例接进来 ⇒ 资源页 **技能 1 / 提示模板 1 / 主题 1**
> 逐条与 pi 命令表对应、点开可读**原文**、清空后三节空态给出目录与命名规则；验完设备已还原。
> **本轮另修一个真机发现的缺陷**：v1.2.3 主题条目跨目录时回落成 `<pihome>/themes/…` **假路径** ⇒ 改为按实际目录填路径
> （未传 dir 则 `path=null` 由页面显示「未给出路径」），v1.2.3 作废为中间构建（产物已删）。
> 证据 `_scratch/f4-verify-2026-10-09/README.md`；交付记录 `releases/VERSIONS-v1.2.4.md`。
> **定位**：功能书 §6.4:622-631。设置页已有「扩展与技能」组（`settings_page.dart:1051-1077`）但只有**路径列表编辑**
> （`skills`/`prompts`/`themes` 三个字符串数组），**看不到实际装载了什么**。
> **硬约束**：D12 零额外 token（纯本地读取）；D21 UI 冻结（**新增**入口，不动既有卡片主视图）；D7 通道分离（只读走 RPC `get_commands` + 本地文件读，不碰 CLI 帧）。
> **来源**：用户 2026-10-09 选定（根 `TODO.md` §7 F4）；本机解包回源 `_scratch/pi-dist-inspect-2026-10-09/`。

---

## 1. 背景：pi 的资源发现规则（全部回源实测）

### 1.1 技能（skills）

| 项 | 事实 | 出处 |
|---|---|---|
| 用户级目录 | **`<pihome>/skills`**（递归找 `SKILL.md`；**含 `SKILL.md` 的目录即技能根，不再下钻**） | `core/skills.js:355`、`:117-119,137` |
| 项目级目录 | `<cwd>/.pi/skills` | `core/skills.js:356` |
| 显式路径 | `settings.skills`（等价 `--skill`），不存在只登记 warning | `core/skills.js:377-382` |
| 名称/描述 | 来自 frontmatter；**name 必须 `^[a-z0-9-]+$`**（不首尾连字符、无 `--`）、**description 必填** | `core/skills.js:58-88` |
| 重名 | 先加载者胜（用户级先于项目级），冲突进 diagnostics | `core/skills.js:334-352` |
| RPC 可见性 | `get_commands` 里以 **`name: "skill:<名字>"`**、`source: "skill"`、`sourceInfo{path,scope,baseDir}` 出现 | `modes/rpc/rpc-mode.js`（`get_commands` case） |
| 调用 | `/skill:<名字> [args]` 在 **prompt 阶段被展开**成技能正文（`_expandSkillCommand`） | `core/agent-session.js:1540,1657` |

### 1.2 提示模板（prompt templates）

| 项 | 事实 | 出处 |
|---|---|---|
| 用户级目录 | **`<pihome>/prompts/*.md`**（**非递归**） | `core/prompt-templates.js:168-183` |
| 项目级目录 | `<cwd>/.pi/prompts/*.md` | `core/prompt-templates.js:184` |
| 名称 | **文件名去掉 `.md`** | `core/prompt-templates.js:102` |
| frontmatter | `description`、`argument-hint`；描述缺省取正文首个非空行 | `core/prompt-templates.js:104,114` |
| RPC 可见性 | `get_commands` 里 `source: "prompt"` + `sourceInfo{path,…}` | 同上 |

### 1.3 主题（themes）

- 目录 **`<pihome>/themes`**（`core/config.js:500`）；`core/package-manager.js:71,2015-2066` 把 `themes` 当作可自动发现的资源类型收集；
  **消费方是 TUI**（`modes/interactive/theme/theme.js`）—— core 侧只记录路径。
- ⇒ **对 RPC 宿主（本 App）是否生效 = UNKNOWN**（无任何 RPC 命令读主题、App 自己也有一套 22 主题体系）。
  本项**只做「存在性展示 + 明确标注」**，不声称其生效（UNKNOWN 不得当结论）。

## 2. 【做什么】（v1 = **只读**资源页）

1. **纯 Dart 目录层**（`app/lib/resource_catalog.dart`，无 Flutter 依赖）：把 `get_commands` 的原始列表
   （App 已有缓存 `EngineService.piCommands` + `refreshCommands()`）解析成 `skill` / `prompt` 两类条目
   （名称去 `skill:` 前缀、来源 source、scope、描述、`sourceInfo.path`、`baseDir`、`argument-hint`），
   按原顺序分组 + 去重；主题目录的文件名 → `theme` 条目。
2. **资源页**（`app/lib/ui/resources_page.dart`）：
   - 三节：**技能 / 提示模板 / 主题（TUI 专用，标注不消费）**；
   - 每条：名称 + 来源徽标（user/project/path）+ 描述 + 路径（省略号）；点击 → 抽屉显示**原文**
     （按 `sourceInfo.path` 读；读不到/无路径 ⇒ 明确说明原因，不静默）；
   - 空态：写明**该往哪个目录放**（`<pihome>/skills/<name>/SKILL.md`、`<pihome>/prompts/<name>.md`）与命名规则；
   - 顶部刷新（重新 `refreshCommands()`）+ 底部说明「资源在会话启动时装配 ⇒ 新增后重启引擎生效」。
3. **设置页挂点**：`扩展与技能` 组新增一行 `资源（技能 / 提示模板 / 主题） → 管理`（与 MCP 组的「管理 →」同构）。
4. **逻辑测试**（`app/test/logic/resource_catalog_test.dart`）：解析/分组/去重/前缀剥离/坏输入容错/主题映射。
5. **文档与闸门**：本文件 + INDEX、`TODO.md` §7.1、`CHANGELOG.md`、交付记录；analyze 0 + 逻辑测试全绿 + 单包构建 + 真机。

## 3. 【验收标准】

- [x] 真机：资源页列出 `get_commands` 里的技能与提示模板（名称/来源/描述/路径），与 pi 侧命令表**逐条对应**（1/1/1）
- [x] 点击条目能看到**原文**（读的是 `sourceInfo.path` 指向的真实文件）；无路径/读失败 ⇒ 明确说明
- [x] 空态写明目录与命名规则（`<pihome>/skills/<name>/SKILL.md`、`<pihome>/prompts/<name>.md`）
- [x] 主题节显示主题文件（`<pihome>/themes` + `settings.themes` 显式目录）并**明确标注**「TUI 专用、App 不消费」（UNKNOWN 不写成事实）
- [x] 设置页「扩展与技能」组入口可点且不影响既有行
- [x] `dart analyze` 0；逻辑测试全绿；单包构建 + 覆盖 `releases/` + 平板装机 + 截图非白 > 0

> 未勾选项：无。**未验证项**见 §5（themes 生效性 / `enableSkillCommands` 门控 / 项目级目录 / 写入能力 / 手机侧装机）——**不计入 PASS**。

## 4. 只读/可写边界（**本项定案**）

- **v1 只读**。理由（三条，均为实证）：
  ① **写入必须复制 pi 的目录扫描 + frontmatter 校验**（§1.1/1.2 的规则），那正是 D19 的教训面（绕过 pi 的语义收敛点 ⇒ 一升级就漂移）；
  ② 写文件后必须**重启引擎**才生效，且 App 内**没有文件选择器**可用（`dir_picker.dart` 只能选目录、写死「选择工作区」、
  root 固定共享存储 ⇒ 走不进 `/data/user/0/…`；见 TODO §7.1 F4 侦察）⇒ 导入 UX 只能「手输源路径」，用户侧价值低；
  ③ 用户可用的**等价零风险通道已存在**：设置页的 `skills`/`prompts`/`themes` **路径列表**可指向 `/sdcard` 目录
  （真机验证即用此通道注入样例，见 §5），无需把文件搬进 App 私有目录。
- **登记后续候选（F4b，未立项）**：若要写入，需先解决「目录选择器参数化」（`dir_picker` 加 root/标题/手输路径参数）
  与「写入后 pi 侧 reload」（RPC **无** `reload` 命令，扩展可用 `ctx.reload()`）两个前置。

## 5. 未知 / 残余（不得当结论引用）

- [ ] **themes 对 RPC 宿主是否生效 = UNKNOWN**：无 RPC 命令读主题、core 只记录路径；本项只做存在性展示。
- [ ] `enableSkillCommands=false` 时命令表是否仍列出 `skill:*`：`get_commands` 的 skill 循环未见门控
      （`rpc-mode.js`），但**未真机对照**（本轮不动该开关）。
- [ ] 项目级 `.pi/skills`、`.pi/prompts` 真机未验证（需在共享存储工作区里造目录 + `defaultProjectTrust=always`）。
- [ ] 大会话/大目录下的资源页性能未测（本轮资源数少）。

## 6. 证据

- 发现规则：`core/skills.js:58-88,117-119,137,316-382`；`core/prompt-templates.js:92-128,168-184`；
  `core/config.js:500`；`core/package-manager.js:71,2015-2066`；`modes/rpc/rpc-mode.js`（`get_commands` case）；
  `core/agent-session.js:1540,1657`（`/skill:` 展开）。
- App 侧：`app/lib/engine_service.dart:66-82`（`piCommands`/`refreshCommands`）、`app/lib/settings_page.dart:1051-1081`（挂点）。
- 本机解包与复现：`_scratch/pi-dist-inspect-2026-10-09/README.md`。
