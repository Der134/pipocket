# PiPocket 交付版本清单 — v1.2.1 (190)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-09 21:2x。
> 本批 = **F2 工具暴露管理**（ISSUE-082：MCP 4 级 `exposure` + 工具级 `toolExposure`，直读写 `pihome/mcp.json`）。
> 打包方式沿用 v1.2.0 起的**单包**（不带 `--flavor`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.1 / 190** |
| 包名 / 应用标签 | `com.pipocket.pipoc` / **PiPocket** |
| 产物 | `releases/pipocket-v1.2.1-arm64-release.apk` |
| 体积 | **72,229,526 B** |
| sha256 | `CB074D306BBFAB2243BAC75874C912C2B83C9C13A6449B5D81D9F721DF086B7B` |
| 上一版 | v1.2.0 72,216,786 B sha256 `28502D28…68A238` ⇒ **不同**（+12,740 B） |
| 装机 | **平板** `02888C1205441540` 覆盖安装 `Success`（versionName=1.2.1 / versionCode=190，**数据保留**：引擎就绪 `deepseek-v4-pro`）；**手机 PMA110 本轮未接入** |
| 代码基线 | HEAD **`4f5290d`**（`feat(mcp): F2 工具暴露管理…`）——构建先行、提交紧随，`app/lib` 逐字节一致 |

## 2. 变更（ISSUE-082 F2）

### 2.1 纯 Dart 配置层（`app/lib/mcp_config.dart`）

- 新增 `mcpExposureAliases` / `mcpExposureCanonical` / `isMcpExposure`（`codemode-deferred → codemode`；
  **`model-only` 不合法**——MCP 只有 4 级，真机拒绝）。
- 新增 `McpFileEntry` + `mcpFileEntries(text)`：从 `mcp.json` 原文读出**服务器级 exposure + 工具级覆盖**
  （`pi mcp list --json` **读不回**用户配置的 `toolExposure`，见 §3 依据）。
- 新增 `setMcpExposureIn` / `setMcpToolExposureIn`：**写回语义逐条对齐 pi `updateMcpServerConfig`**
  —— `codemode` 写非覆盖项 ⇒ 删键（回默认）；别名归一；保留原缩进 + 末尾换行；其余字段/服务器/顶层键不动；
  **未知服务器 / 非法值 / `toolExposure` 结构坏 / 坏 JSON ⇒ 抛错且不落盘**（失败闭合）。
- `McpServer` 增 `overridePath`（`list --json` 的 `override` 字段）：有项目级覆盖时 UI 禁用编辑。

### 2.2 归口 `SettingsManager`（架构纪律 §5.1）

`readMcpText` / `mcpEntries` / `setMcpExposure` / `setMcpToolExposure`；**只写全局** `<pihome>/mcp.json`，
项目级 `.pi/mcp.json` 仍只读。

### 2.3 UI（`app/lib/ui/mcp_page.dart`，增量）

- hub 卡片「暴露策略」行改为**可点**（带 `›`），显示**配置文件**值 + `工具级覆盖 ×N` + 运行态工具数。
- 新增「暴露策略」抽屉：服务器级 4 级下拉 + 工具级覆盖列表（`＋ 添加` / 逐条改值 / 删除）；
  保存 = 直写 mcp.json → 自动重启引擎 → 重载（与既有「重启引擎生效」口径一致）；
  只读态（项目级服务器 / 被项目覆盖 / 全局文件无该条目）禁用编辑并写明原因。

## 3. 闸门（全绿）

```
dart analyze        → No issues found!                                 ✅
逻辑测试            → 28/28 文件全绿（mcp_config_test 新增 44 条断言）  ✅
构建                → 单包 √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB) ✅
产物哈希            → CB074D30…086B7B，与 v1.2.0 不同                   ✅
装机                → 平板 Success；versionName=1.2.1 / versionCode=190 ✅
真机验页            → 非白比 0.8556–0.9995（11 张，均 ≫0，无整页空白）  ✅
数据保留            → 引擎就绪 deepseek-v4-pro（凭证/配置未丢）          ✅
F2 链路（写）       → 抽屉改 exposure=deferred + 覆盖 special_tool=hidden → 卡片「deferred · 工具级覆盖 ×1」 ✅
F2 链路（pi 回读）  → `pi mcp list --json` 回显 `"exposure": "deferred"`、`"errors": []` ✅
F2 持久            → 引擎重启 + 页面重载后重开抽屉，覆盖仍在；保存按钮 disabled（未变）✅
设备还原            → 探针服务器已删除（回到「未配置 MCP 服务器」）        ✅
```

## 4. 本轮确立的口径

- **改 exposure / toolExposure 一律直写 `mcp.json`**：`pi mcp` **无** `--tool-exposure`（`extensions/mcp/cli.js:212-225`），
  且 `mcp add` 同名**整体替换**条目（`extensions/mcp/config.js:152-162`）⇒ 走 CLI 会**丢 url/env/headers**。
  （修订 D19 的「不直接读写 mcp.json」→ 新增 **DECISIONS D23**。）
- **写前必过 pi 的四值校验**（非法值会让 pi 整条跳过该服务器并记 `errors`）。
- 真机点按坐标（平板**竖屏**，v1.2.1 实测）：rail 设置 **(95,772)**；设置页「MCP 协议生态」导航 **(475,1152)**；
  该组「管理 →」**(1893,345)**；MCP 页「添加 Server」**(1991,152)**；
  ⚠️ **软键盘弹出时 `uiautomator dump` 坐标与截图会错位**（本次差 ≈320px）——**有 IME 时必须用截图量测互校**。

## 5. 遗留（如实）

① `toolExposure` 的**生效**暴露未验证（`list --json` 的该字段是从「已连接工具的生效暴露」反推的，
本机无可用 MCP 端点 ⇒ 不输出；本轮只证「文件回读持久 + pi 校验无错」）；
② 含 `*` 的匹配式真机匹配行为未验证（源码级已回源：精确名优先 → 首个命中的通配式）；
③ 手机侧装机未验；④ 探针用的 `https://example.com/mcp` 为 405 不可用端点（配置面验证不受影响）。

## 6. 证据

- 真机：`_scratch/f2-verify-2026-10-09/README.md`（11 张截图 + 非白比/哈希复算 + CLI 原文 + 坑位记录）
- 真机实验（范围定案「4 级，`model-only` 不可达」）：`_scratch/mcp-exposure-probe-2026-10-09/README.md`
- 源码回源（本机解包 `pi.tgz`）：`_scratch/pi-dist-inspect-2026-10-09/pi-apk/dist/core/mcp-servers.js`、
  `dist/extensions/mcp/config.js`、`dist/extensions/mcp/cli.js`
- App 侧：`app/lib/mcp_config.dart`、`app/lib/settings_manager.dart`、`app/lib/ui/mcp_page.dart`、
  `app/test/logic/mcp_config_test.dart`
