# PiPocket 交付版本清单 — v1.1.16 (128)

> 本文件是**唯一入库的交付记录**（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08。哈希由 Lead 对 `releases/` 交付副本复算（`Get-FileHash` SHA-256）。
> 本版主题：**手机侧全量回归收尾**（引擎启动 / 工具调用 / MCP 增删）+ 工具卡窄屏写法对齐 + 多风格结构抽样核对。

## 1. 版本

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.16 / 128** |
| 来源 | `app/pubspec.yaml`（`version: 1.1.16+128`）、`app/lib/app_version.dart`（`kAppVersion='v1.1.16'` / `kAppVersionCode=128`） |
| 包名 / SDK | `com.pipocket.pipoc` / `com.pipocket.pipog`；minSdk 24 / targetSdk 36 / compileSdk 36 |

## 2. 产物与哈希

| 文件 | 字节数 | SHA-256 |
|---|---|---|
| `releases/pipoc-v1.1.16-arm64-release.apk` | 72,176,534 | `87613E175C88939CEA524C94E088895DDFFA51F141C5E068C2A6CD15876E0363` |
| `releases/pipog-v1.1.16-arm64-release.apk` | 72,164,662 | `AE80B3F7CEBB085AD266F57D1A4C7A2CE18BACFBEE520D901D479BFE1DABB048` |

**签名**：`450abf95a807d7e4d39fe6dc8dec8f37c60b7fe5402c2891c0df6c6f4310b556`（同证书，覆盖安装保留数据）。
**版本闸门**：`aapt2 dump badging` → versionCode **128** / versionName **1.1.16**；两机（平板 + 手机）均已安装。

## 3. 本版内容

1. **手机侧全量回归（此前最薄弱的一环，v1.1.15 修好资产后完成）**：
   - **引擎启动**：手机点「启动引擎」→ 运行中（按钮变「停止引擎」，pi 1.0.4 / assetVersion 7）✅
   - **完整工具调用**：`Use the bash tool to run: echo phone-ok` → 工具卡 + `phone-ok` 回执 + 助手回复 ✅
   - **MCP UI 新增**：抽屉表单（服务器标识 `phone-demo` / 执行命令 `/system/bin/sh` / 暴露 `direct`）→ 保存 →
     卡片显示 **连接失败** + 原始错误（`MCP request timed out after 60000ms`）✅
   - **MCP UI 删除**：确认框 → 回到空列表，设备无残留 ✅
2. **工具卡窄屏写法对齐**：手机竖屏用 `0.0s ✓`（原误用平板写法 `执行成功 · 0.0s ✓`）；平板四栏保持 `执行成功 · … ✓`。
   判定同 `layout_breakpoints`（宽度 < 700 ⇒ `PiDensity.phone`）。
3. **多风格结构抽样核对**：`13-executive` / `17-vaporwave` 的 `tablet_wide_4pane` 与 bento 基准**结构一致**
   （会话栏 +新建 / 聊天两行标头 / 工具卡 / 引擎栏「运行时·已加载(MCP 节点 ×N)·工作区·签名条·四按钮」），
   差异确认为**主题 chrome（令牌 + 背景特效 + 签名形态）**，无新增结构类型。

## 4. 验证状态

| 项 | 结论 |
|---|---|
| 宿主机闸门 | `dart analyze` → **No issues found!**；`tools/run-logic-tests.ps1` → **27/27** |
| 手机真机（OPPO PMA110） | 引擎启动 ✅；工具卡 `0.0s ✓` + `dense-ok` 回执 ✅；MCP UI 新增（失败态如实显示）✅；MCP UI 删除后空列表 ✅ |
| 平板真机 | v1.1.16 覆盖安装成功（本版未改平板行为；v1.1.15 的签名条/胶囊/按钮已验） |
| 未覆盖（如实） | 220 张渲染图仅走查 bento 全套 10/10 + `13`/`17` 的 4 栏抽样（其余按同结构）；18 种签名形态实测 4 种；OAuth 真实端点未验 |
