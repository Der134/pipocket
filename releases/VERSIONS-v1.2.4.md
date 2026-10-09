# PiPocket 交付版本清单 — v1.2.4 (193)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-09 23:0x。
> 本批 = **F4 资源管理 UI**（ISSUE-084：技能 / 提示模板 / 主题**只读**清单 + 原文查看）。
> ⚠️ **v1.2.3 / 192 是中间构建**：装机后即发现「主题条目跨目录时显示**假路径**」缺陷，已修 + 升版重建，
> **该产物已删除**（处置同 v1.1.14/126）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.4 / 193** |
| 包名 / 应用标签 | `com.pipocket.pipoc` / **PiPocket** |
| 产物 | `releases/pipocket-v1.2.4-arm64-release.apk` |
| 体积 | **72,248,402 B** |
| sha256 | `6536A7FFF975459227196FEC7332C4D77630F647CD7B7022FC7541929C73FCC4` |
| 上一版（交付） | v1.2.2 72,237,550 B sha256 `5486018E…818874` ⇒ **不同**（+10,852 B） |
| 装机 | **平板** `02888C1205441540` 覆盖安装 `Success`（versionName=1.2.4 / versionCode=193，**数据保留**）；**手机 PMA110 本轮未接入** |
| 代码基线 | HEAD **`dbf2e19`**（`feat(resources): F4 资源页…`）——构建先行、提交紧随，`app/lib` 逐字节一致 |

## 2. 变更（ISSUE-084 F4）

### 2.1 回源结论（决定数据源）

- **技能**：`<pihome>/skills/**/SKILL.md`（含 `SKILL.md` 的目录即技能根）+ `<cwd>/.pi/skills` + `settings.skills` 显式路径；
  name 必须 `^[a-z0-9-]+$`、description 必填（`core/skills.js:58-88,316-382`）。
- **提示模板**：`<pihome>/prompts/*.md`（非递归）+ `<cwd>/.pi/prompts/*.md`；名称 = 文件名；
  frontmatter `description` / `argument-hint`（`core/prompt-templates.js:92-128,168-184`）。
- **主题**：`<pihome>/themes`（`core/config.js:500`）+ `settings.themes`；消费方是 **TUI**
  ⇒ **对 RPC 宿主是否生效 = UNKNOWN**（页面如实标注，不写成事实）。
- **关键取舍**：技能/提示模板的清单**直接取 RPC `get_commands`**（pi 自己扫描+校验的权威结果，App 已有缓存
  `EngineService.piCommands`），不在 App 里重做目录扫描与 frontmatter 校验 —— 避免 D19 类语义漂移。

### 2.2 代码

- **`app/lib/resource_catalog.dart`（新，纯 Dart）**：`resourcesFromCommands`（分拣 `skill`/`prompt`：剥 `skill:` 前缀、
  **保持 pi 顺序**、同名同类去重、坏输入返回空）；`themeEntriesFrom(names, {scope, dir})`（只认 `.json`；
  **传了 dir 才填文件全路径，未传则 `path=null`，绝不编造 `<pihome>/themes/…`**）；分组标题 / 来源徽标 / 空态文案。
- **`app/lib/ui/resources_page.dart`（新）**：三节清单 + 原文抽屉（读 `sourceInfo.path` 的真实文件，
  读不到/无路径⇒明确说明）+ 空态给目录与命名规则 + 主题节「TUI 专用」徽标 + 顶部刷新（重新 `get_commands`）。
- **`app/lib/settings_page.dart`**：「扩展与技能」组新增 `资源（技能 / 提示模板 / 主题）  查看 →`。
- **`app/test/logic/resource_catalog_test.dart`（新，39 断言）**。

## 3. 闸门（全绿）

```
dart analyze        → No issues found!                                  ✅
逻辑测试            → 30/30 文件全绿（29 → 30：新增 resource_catalog_test）✅
构建                → 单包 √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB) ✅
产物哈希            → 6536A7FF…73FCC4，与 v1.2.2 不同                   ✅
装机                → 平板 Success；versionName=1.2.4 / versionCode=193  ✅
真机验页            → 非白比 0.6845–0.9986（4 张，均 ≫0）               ✅
资源页清单          → skills 1 / prompts 1 / themes 1，逐条与 pi 命令表对应（名称/来源/描述/路径）✅
原文可读            → 技能抽屉显示 SKILL.md 逐字原文（frontmatter + 正文）✅
空态               → 三节各给目录与命名规则；主题节标注「未经验证」     ✅
设备还原            → 三个路径列表回 0 项、`/sdcard` 样例目录已删       ✅
```

## 4. 本轮确立的口径

- **资源页只读**（ISSUE-084 §4 定案）：写入等于自己重做 pi 的扫描+校验（D19 教训面）、且写后需重启引擎、
  而 App 内无文件选择器（`dir_picker` 只能选目录且 root 固定共享存储）⇒ v1 只读。
  **用户等价零风险通道**：设置页 `skills`/`prompts`/`themes` 路径列表可指向 `/sdcard` 目录（本轮即用此通道注入样例）。
- **回退值必须与数据来源同源**：主题条目可能来自多个目录（`<pihome>/themes` 与 `settings.themes`），
  页面**不得**用单一 `$_piHome/themes/<name>.json` 兜底 —— 那就是编造路径（v1.2.3 实测缺陷，见 §5）。
- **清单取 pi 的 `get_commands`，不自己解析资源文件**：pi 已做扫描与校验，重复实现=漂移风险。

## 5. 交付物复核（2026-10-09 收尾发现并处置，如实）

**FACT**：本轮收尾复核时发现 `releases/pipocket-v1.2.4-arm64-release.apk` **不是合法 zip**（`zipfile.testzip()` → `BadZipFile`），
逐字节比对显示**前 48 MiB 与构建镜像一致、自偏移 50,331,648（= 48 MiB 整）起至末尾全部不同**（21,786,462 字节差异），
但**体积与 mtime 与镜像完全相同**（复制时 `File.Copy` 保留了源时间戳）；复制当场比对的哈希是**正确**的（`6536A7FF…`）。

**FACT（三条同向反证 ⇒ 交付物本体无恙）**：
① 构建镜像 `…\pipocket-rel-build\app\build\app\outputs\flutter-apk\app-release.apk` = `6536A7FF…73FCC4`，zip 合法（440 条目，`testzip()` 通过）；
② **设备实装** `pm path com.pipocket.pipoc` 拉回的 `base.apk` = **同一哈希** `6536A7FF…73FCC4`、同样 72,248,402 B、zip 合法；
③ `git` 未跟踪该文件（`pipocket/.gitignore: releases/*.apk`）⇒ 不是版本控制碰坏的。

**处置**：从镜像**重拷**并**双次读取复核**（相隔数秒两次 `sha256` 均 = `6536A7FF…`）+ `zipfile.testzip()` 通过；
顺带复核近期四份交付物（v1.2.0 / v1.2.1 / v1.2.2 / v1.2.4）：**哈希与各自记录一致、zip 全部合法**（仅 v1.2.4 副本曾损坏）。

**UNKNOWN（根因）**：无我方命令写入该路径；损坏时间窗临近一次工具调用被中断 + adb daemon 重启，但**未复现**
⇒ 不能断言成因（文件系统回写异常 / 外部进程 / 复制工具），下次需在同一路径做大文件复制时加监控才能判定。
**规则化**：[AGENTS.md](AGENTS.md) §5.2「收尾必须复核交付物本身」+ [LESSONS.md](LESSONS.md) **L35**。

**INVARIANT（本版交付判据）**：交付物哈希 = **设备实装 `base.apk` 哈希 = 构建镜像哈希 = `6536A7FFF975459227196FEC7332C4D77630F647CD7B7022FC7541929C73FCC4`**（三处一致）。

## 6. 遗留（如实）

① **themes 对 RPC 宿主是否生效 = UNKNOWN**（无 RPC 命令读主题；本项只做存在性展示）；
② `enableSkillCommands=false` 时命令表是否仍列 `skill:*` 未真机对照（本轮不动该开关）；
③ 项目级 `.pi/skills`、`.pi/prompts` 未真机验证（需在共享存储工作区造目录 + `defaultProjectTrust=always`）；
④ 资源页**写入能力**未做（F4b 候选：需先解决目录选择器参数化 + 写后 pi 侧 reload——RPC **无** `reload` 命令）；
⑤ 手机侧装机未验。
⑥ v1.2.3/192 为**中间构建**（主题假路径缺陷），产物已删除、未交付。

## 7. 证据

- 真机：`_scratch/f4-verify-2026-10-09/README.md`（注入通道说明 + 5 步链路 + 4 张截图非白比 + fixture 哈希 + 3 条坑位）
- 源码回源：`_scratch/pi-dist-inspect-2026-10-09/`（`core/skills.js`、`core/prompt-templates.js`、`core/config.js`、
  `core/package-manager.js`、`core/settings-manager.js:839-866`、`modes/rpc/rpc-mode.js`）
- App 侧：`app/lib/resource_catalog.dart`、`app/lib/ui/resources_page.dart`、`app/lib/settings_page.dart`、
  `app/test/logic/resource_catalog_test.dart`
