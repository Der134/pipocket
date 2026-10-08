# PiPocket 交付版本清单 — v1.1.15 (127)

> 本文件是**唯一入库的交付记录**（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08。哈希由 Lead 对 `releases/` 交付副本复算（`Get-FileHash` SHA-256）。
> 本版主题：**设计稿组件级对齐第二期**——按 `renders/` 渲染图逐视口走查后的结构补齐 + 两处真机缺陷修复。

## 1. 版本

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.15 / 127** |
| 来源 | `app/pubspec.yaml`（`version: 1.1.15+127`）、`app/lib/app_version.dart`（`kAppVersion='v1.1.15'` / `kAppVersionCode=127`） |
| 包名 / SDK | `com.pipocket.pipoc` / `com.pipocket.pipog`；minSdk 24 / targetSdk 36 / compileSdk 36 |

> 说明：本里程碑先出过 v1.1.14/126（同批改动），构建后又修掉「签名条 `CrossAxisAlignment.stretch` 在无界高度下抛异常 ⇒ 引擎页 release 空白」，
> 故**升版重建为 v1.1.15/127** 并删除被取代的 v1.1.14 产物（台账只保留最终版，避免同版本两个哈希）。

## 2. 产物与哈希

| 文件 | 字节数 | SHA-256 |
|---|---|---|
| `releases/pipoc-v1.1.15-arm64-release.apk` | 72,176,402 | `30904B048BA8AA0FE6AEEA6076F7714CC6C0E7326CCCBC6FC23EB9BF39AF0C3C` |
| `releases/pipog-v1.1.15-arm64-release.apk` | 72,164,530 | `9020F75E561B417183DF5C6331278B58A8095BCEA72B4FAAB02D2D7413AB39FC` |

**签名**：`450abf95a807d7e4d39fe6dc8dec8f37c60b7fe5402c2891c0df6c6f4310b556`（与 v1.1.0~v1.1.13 同证书，覆盖安装保留数据）。
**版本闸门**：`aapt2 dump badging` → versionCode **127** / versionName **1.1.15**。

## 3. 本版内容（对照渲染图 `UI-Design-Gemini/renders/` 逐视口走查）

以 **bento 全套 10 个视口**为基准逐张比对（`tablet_wide_4pane` / `tablet_wide_engine` / `tablet_portrait` /
`phone_landscape` / `phone_portrait_{chat,engine,settings,mcp_hub,mcp_drawer,mcp_oauth}`），补齐以下结构：

1. **引擎页顶部 = 该主题的签名 KPI 条**（设计稿三个视口都有）：`PiSignatureStrip` 置于引擎页首屏
   （真机见 `pi 1.0.4 / assetVersion 7`、`工具 ×8 / 内置工具集`、`会话 4 / 当前工作区`、`MCP ×0`）。
   签名模块同时支持**「标题 / 大值 / 副行」三行结构**（`assetVersion 7`、`arm64-v8a` 这类副行）。
2. **会话右栏的「风格特色组件」= 签名 KPI 条**（原先是主题身份板，与运行时卡重复）：
   改为与设计稿一致的模块条，仍置于「工作区卡片 ↔ 底部动作键」之间。
3. **平板四栏第 2 行指标改为带标签胶囊**：`上下文 0%` / `$0.00` / `0 条`（手机竖屏仍为 `0% · $0 · 0 条` 纯文本，
   两种视口写法不同，按稿区分）。
4. **工具卡（平板四栏）**：成功徽标改为设计稿的 **`执行成功 · 0.0s ✓`**（手机竖屏仍 `1.7s ✓`）；
   MCP 工具卡正文新增 **`入参: {…}`** 行（设计稿 `入参: { "target": "all-tools", … }`）。
5. **会话栏右上角改「＋ 新建」文字按钮**（原为纯图标）；会话按工作区分组的 `工作区 · <cwd>` 行与稿一致。
6. **手机设置页两级树 + 顶部签名模块**（v1.1.13 已落地，本版随签名条修正一起回归）。
7. **缺陷修复（真机）**：
   - `PiSignatureStrip` 的 `Row(crossAxisAlignment: stretch)` 在 ListView（高度无界）下抛
     「infinite height」⇒ **release 版整页渲染空白**（引擎页首当其冲）。已去掉 stretch，真机复验正常。
   - 手机端 `pi mcp list` 长期不返回导致 MCP 页按钮置灰：**根因是手机资产仍是 assetVersion 5（旧版残留）**；
     重装资产后页面恢复可操作，「添加 Server」菜单正常弹出。`McpManager._run` 的**双层超时**护栏保留为防御。

> **勘误（2026-10-08）**：本文件初版登记的 pipoc 哈希**多打了一个 C**（65 位），
> 由「台账 ↔ 产物逐字节对账」发现并已修正为下方 64 位真值（30904B04…AF0C3C）。
> 教训：哈希必须**从产物复算后粘贴**，不可手抄（见 LESSONS.md L23 同族纪律）。

## 4. 验证状态

| 项 | 结论 |
|---|---|
| 宿主机闸门 | `dart analyze` → **No issues found!**；`tools/run-logic-tests.ps1` → **27/27** |
| 平板真机（Xiaomi Pad 7S Pro） | 引擎页首屏签名 KPI 条 ✅；会话右栏签名条 ✅；四栏指标胶囊 `上下文 0% / $0.00 / 0 条` ✅；会话栏「＋ 新建」✅；工具卡 `执行成功 · 0.0s ✓` + 结果摘要 ✅ |
| 手机真机（OPPO PMA110） | v1.1.15 覆盖安装 ✅；**资产重装**（设备 5 → 内嵌 7）后横幅消失、按钮组恢复 ✅；引擎页首屏签名条（PiPoC CHAPTER 01 + 会话 4）✅；设置两级树 ✅；MCP hub + 「添加 Server」菜单可弹出 ✅ |
| 未覆盖（如实） | 渲染图走查以 **bento 10/10 视口**为基准；其余 21 套为**同结构 + 各自签名形态**，未逐张比对（登记 TODO A13）；18 种签名形态实测 4 种（便当 / Win95 / VU / 章节）；OAuth 真实端点未验 |
