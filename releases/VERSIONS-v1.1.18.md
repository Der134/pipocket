# PiPocket 交付版本清单 — v1.1.18 (130)

> 本文件是**唯一入库的交付记录**（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08。哈希由 Lead 对 `releases/` 交付副本复算（`Get-FileHash` SHA-256）。
> 本版主题：**用户实测反馈的四类 UI 问题修复**（底边遮挡 / 会话高亮 / 设置页数据表头 / 引擎栏核对）。

## 1. 版本

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.18 / 130** |
| 来源 | `app/pubspec.yaml`（`version: 1.1.18+130`）、`app/lib/app_version.dart`（`kAppVersion='v1.1.18'` / `kAppVersionCode=130`） |
| 包名 / SDK | `com.pipocket.pipoc` / `com.pipocket.pipog`；minSdk 24 / targetSdk 36 / compileSdk 36 |

> 中间构建 v1.1.17/129 在改动会话卡片配色后即被取代（同一里程碑内），产物已删除，台账只留最终版。

## 2. 产物与哈希

| 文件 | 字节数 | SHA-256 |
|---|---|---|
| `releases/pipoc-v1.1.18-arm64-release.apk` | 72,176,630 | `C38110A2FB9FA285CE0D6766A65839DF865745B10471E2932E172E3D849525FB` |
| `releases/pipog-v1.1.18-arm64-release.apk` | 72,164,758 | `22B3CD2646C8C682ED2D045F78B03F4B644D463DB84D398C8B1A190FD198F3BB` |

**签名**：`450abf95a807d7e4d39fe6dc8dec8f37c60b7fe5402c2891c0df6c6f4310b556`；两机（平板 + 手机）均已覆盖安装。

## 3. 本版内容（用户 2026-10-08 实测反馈）

| # | 用户反馈（原话摘要） | 处理 | 证据 |
|---|---|---|---|
| 1 | **红色圈**：「最下面的『停止引擎』会被平板导航按钮彻底挡住，页面也拖不到底部」 | **根因**：`main.dart` 的 body 是 `SafeArea(bottom: false)`，页面内容一直画到系统导航条下面。改为背景仍铺满、**页面内容让出 `MediaQuery.viewPadding.bottom`** | `04_pane_bottom.png`：四按钮（连通性自检 / 导出 HTML / 诊断包 / 停止引擎）全部在导航条**上方**可见可点；`02_bottom_s.png` 引擎页底、设置页底同样不再被压 |
| 2 | **黄色圈**：「当前对话应有设计方案同款的突出显示」 | 会话列表改为**卡片**：当前会话 = 主题软强调底色 + 强调色描边 + **左侧 5px 强调条** + 加粗标题 + **卡片内「工作区 · <cwd>」行**（严格对照 `bento_tablet_wide_4pane.png` 裁切比对） | `05_crop.png`（`hi` 当前会话）、`07_crop.png`；设计稿裁切 `render_sessions.png` |
| 3 | **绿色圈**：「聊天页绿色圈出部分完全错误，检查 UI 设计和渲染图」 | 核对设计稿 `render_enginepane.png`：引擎栏应为 **运行时 / 已加载(含 `MCP 节点 ×N`) / 工作区 / 主题签名条 / 四按钮**；v1.1.12 截图里的「PiPoC 暖白典雅 + 色板 + pi版本/Node/工具/上次自检」身份板**已在 v1.1.15 删除**，本版确认现网为签名条 | `01_chat_s.png`、`04_pane_bottom.png` vs `render_enginepane.png` |
| 4 | **表头数据条**：「引擎和设置页面表头应有对应当前 UI 风格的数据化特别显示表头」 | 引擎页 v1.1.15 已有；本版把**设置页**的签名 KPI 条从「仅手机」放开到**所有宽度**（组件内部自适应） | `08_top_s.png`（平板设置页顶：`CHAPTER 01 · RUNTIME` + 会话 5） |
| 5 | **紫色圈**：「该按当前主题深色处理的图标没深色处理」 | 复核：顶栏图标走 `PiIconButton` ⇒ `PiTokens.text2`（主题感知），**浅色/深色两套实测均可读**（深色见 `09_header.png`：白标题 + 浅灰图标）。**未能复现该问题** ⇒ 以当前构建截图回问用户具体指哪一处（不猜、不假装修好） | `09_header.png`（PiPoG 深色）、`06_top_s.png`（PiPoC 浅色） |

## 4. 验证状态

| 项 | 结论 |
|---|---|
| 宿主机闸门 | `dart analyze` → **No issues found!**；`tools/run-logic-tests.ps1` → **27/27** |
| 平板真机 | 底边遮挡修复 ✅；会话卡片高亮 ✅；设置页数据表头 ✅；引擎页/设置页底部可达 ✅；深色包（PiPoG）顶栏对比度 ✅ |
| 手机真机 | v1.1.18 覆盖安装 ✅（本版改动为全局布局，手机同样受益；底边让位在手机为手势条高度） |
| 未覆盖（如实） | 紫色圈问题**未复现**（等用户指认）；220 张渲染图仍只走查 bento 全套 + 13/17 抽样；OAuth 真实端点未验 |
