# PiPocket 交付版本清单 — v1.2.50 (239)

> 生成：2026-10-11。本批 = 用户报障两项：**① 手机 02/03 设计方案顶部遥测条竖排（应横排）**；
> **② 手机底部黄字报错（pi 的 MCP 探活告警）**。平板端 02/03 经复核无回归、无同款黄字。
> 证据：`_scratch/phone-fix-2026-10-11/`（`pick_02restore.txt`、`pick_03.txt`、`restart_check.txt`、
> `tablet_verify2.txt`、`tablet_mcp.txt`、`tablet_banner.txt`、`shots/`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.50 / 239** |
| 产物 | `pipocket-v1.2.50-arm64-release.apk` · **75,170,402 B** |
| sha256 | `22CF3BA188A33FC090D3BEEA69B4214EA296549E787411D1C0EA18E2113D9312`（`releases/` 与构建镜像 `app-release.apk` 双处一致；`testzip()` None） |
| 装机 | 平板 `02888C1205441540` ✅ 2026-10-11 16:47:29（`1.2.50 / 239`）；手机 `3B1647011PA00000` ✅ 2026-10-11 17:11:18（覆盖 `1.2.49 / 238`） |
| 闸门 | `dart analyze` **0**；逻辑测试 **49/49**（无新增测试：本次只改 UI 排版阈值 + 清理设备数据） |

## 2. ① 手机 02/03 顶部遥测条：竖排 → 横排（用户报障）

**根因（FACT，回源代码）**：`app/lib/ui/theme_signature.dart` 里 **只有 swiss(02) 与 glass(03)** 走专用构造器
（`_telemetrySwiss:328` / `_telemetryGlass:419`，分派见 `_telemetry:1430-1434`），这两个构造器此前按
`c.maxWidth < 420` 切「纵向堆叠」。手机内容宽 ≈332dp ⇒ 被误判成「窄列」而竖排；
其余 20 套走 `_renderSkin`（`compact = maxWidth < 420` 时**仍是三格横排**，只降字号）⇒ 只有 02/03 出问题。

**修复**：两处阈值 **420 → 260**（真正的极窄槽位才竖排），并新增 `compact` 降档（字号/内边距/图标）避免标签与值被省略。
依据：手机稿 `swiss_phone_portrait_engine.png` / `glass_phone_portrait_engine.png`（360dp）**明确三列横排**；
平板稿（wide）同样是三列，故 `>=420` 走非 compact 分支，**平板视觉零变化**。

**真机判据（FACT，几何）——「三模块标签 top-y 极差 < 40px ⇒ 横排」**：

| 设备 / 主题 | 三标签 box（top-y / left-x） | 极差 | 结果 |
|---|---|---|---|
| 手机 02 swiss | `RPC 延迟(371,86)` / `APP 内存(371,531)` / `MCP 节点(371,977)` | **0** | 横排 ✅（`shots/pick_02restore_top.png`） |
| 手机 03 glass | `RPC 延迟(240,184)` / `APP 内存(240,642)` / `MCP 生态(240,1092)` | **0** | 横排 ✅（`shots/pick_03_top.png`） |
| 平板 02 swiss | 三格合并节点 `box=(250,127,2076,398)` = 1826×271（宽>2×高） | — | 单行横排 ✅（`shots/tablet2_theme02_engine.png`） |
| 平板 21 pipoc | `box=(250,127,2076,412)` = 1826×285 | — | 单行横排 ✅（`shots/tablet2_theme21_engine.png`） |

> 平板语义树把三格合并为一个宽扁节点，故用「宽 > 2×高」判据；手机是三个独立标签节点，用 top-y 极差判据。

**还原**：手机主题 = **02 瑞士极简**（改动前即此值，已复读确认）；平板主题 = **21 PiPoC 暖白**（前一轮遗留 03，已还原）。

## 3. ② 手机底部黄字：pi 的 MCP 探活告警（测试残留，非代码缺陷）

**现象（FACT，用户截图 + 真机）**：手机底部黄字
`MCP servers need attention: probe-oauth-phone: failed: fetch failed / Run /mcp to fix.`，
由 `extension_ui_host.dart:145-157` 把 pi 的 `extension_ui_request/notify(notifyType=warning)` 渲染成 SnackBar。

**根因（FACT）**：手机 `pihome/mcp.json` 里残留了 **测试用临时 HTTP MCP 服务器 `probe-oauth-phone`**
（`_scratch/phone-closeout-2026-10-10/tools/oauth_setup.py:16` 定义，URL `http://127.0.0.1:8899/mcp-auth`
指向已下线的 host mock）——引擎每次启动探活失败即告警。真机管理页复读：
`probe-oauth-phone | http | 连接失败 | URL: http://127.0.0.1:8899/mcp-auth | 暴露策略: direct | fetch failed`。

**处置（FACT）**：经 App 内入口 设置 → MCP 服务器管理 → **删除**（用户手动执行）⇒ 列表回 **`未配置 MCP 服务器`**（截图 `shots/final_mcp_empty.png`）。
**复验**：`am force-stop` + 冷启动，**20s 高频采样 0 次**命中 `MCP servers need attention` / `probe-oauth-phone`，
且 **0 帧 `[ext-ui notify]`**（`ext-ui` 帧会落引擎日志，见 `engine_service.dart:656`）；引擎正常就绪（截图 `shots/restart_t16.png`）。

## 4. 平板端同款检查（用户要求）

- **MCP 配置**：平板 MCP 管理页 = **`未配置 MCP 服务器`**（截图 `shots/tablet_mcp2.png`），无 `probe-oauth-phone`
  ⇒ 与 `_scratch/a12-stdio-oauth-2026-10-10/README.md §3` 的「用完即删」一致。
- **冷启动采样**：`force-stop` + 冷启动 15s，**0 次**黄字命中、**0 帧** `[ext-ui notify]`（`tablet_banner.txt`，截图 `shots/tablet_banner_t03/08/13.png`）。
- **结论**：平板**无**同款黄字问题。

## 5. 残余 / 未做

- 黄字根因是**测试残留**而非产品缺陷；「真机测试写入的用户可见配置（MCP server / 扩展登记）必须同一轮删除 + 空态复读」
  本轮已升级为 **AGENTS §5.3 ⑦**（见 LESSONS **L71**）。
- 未做：手机侧 OAuth 成功态（与 A12/A13 同项，需可用真实端点）；本批未触碰引擎资产/扩展面。
- 手机 `assetVersion` 与 `uidemo2` 扩展登记属上一轮（`VERSIONS-v1.2.49.md §6`）范围，本批未改。
