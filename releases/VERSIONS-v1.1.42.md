# PiPocket 交付版本清单 — v1.1.42 (154)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08 18:4x。本批 = **逐风格流程固化 + swiss（02）遥测条按稿改为「白底黑框单卡」**。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.42 / 154** |
| pipoc | 72,188,798 B · sha256 `7253CBD50B082996DD7977D8018DF76AFF8EF7BF8A9BD7459F9B5345A65FAD82` |
| 安装 | 平板已装 v1.1.42（当前风格 02 swiss） |
| 被取代 | v1.1.41/153（swiss 误用彩色分块形态，产物已删） |

## 2. 用户新增的流程要求（**本批起生效**）

> 「**每切到一套，立即检查 `F:\workspace\pi-mobile\UI-Design-Gemini` 里对应序号的设计方案，以后也如此**」

落地：每套固定三处比对（用户点名的三处）：
1. **聊天界面右栏（引擎部分）**；
2. **引擎页面最上面**（遥测条）；
3. **设置页面最上面**（遥测条）。
判据：`UI-Design-Gemini/renders/<id>_tablet_wide_4pane.png`、`<id>_tablet_wide_engine.png`、`<id>_phone_portrait_engine.png`、`<id>_phone_portrait_settings.png`。

## 3. swiss（02）缺陷与修复（FACT）

**用户给出目标图**：swiss 遥测条 = **白底 + 黑框单卡**，标题 `SWISS TELEMETRY`（暗红 mono）+ 右上**红底徽标 `1.0.4 PASS`**，
内部**三列带竖分隔**（`RPC 延迟 0.18ms / APP 内存 68MB / MCP 节点 28次`，标签灰、值黑色粗体、副行灰）。
**我此前的实现**（v1.1.41）= 彩色分块（红底 hero + 绿/橙两块）—— **形态错误**（那是 bento 的形态）。

**修复**：`_telemetry()` 内按 `spec.id` 分派 → 新增 `_telemetrySwiss()`（白底黑框 + 红徽标 + 三列竖分隔，
竖线用 `IntrinsicHeight` 等高，**不使用 `stretch`** 以遵守 AGENTS §5.2 新规）。

**复验**：真机引擎页顶部 = 白底黑框卡 + 红底 `1.0.4 PASS` + 三列（`RPC 延迟` / `APP 内存 354MB · 8 工具` / `MCP 节点 0 次 · 3 智能体`）；
整页**非白像素比 0.157**（空白阈值 <0.02）✅。截图 `swiss_eng_v142.png` / `swiss_top_v142.png` / `swiss_pane_v142.png`。

## 4. 闸门

- `dart analyze`（workdir = `pipocket/app`）→ **No issues found!**
- 真机整页健康度 0.157（无空白）。

## 5. 未完成（登记）

1. swiss 稿中 `MCP 节点 28 次` 的**值用红色**（我们目前统一黑色）；`14.2 fps / 120 FPS / 100% OK` 类副行为演示值（D20 不落，改用真值）。
2. swiss `TOOLS / NODE / SESSIONS` 三块（稿：黑框白底全大写）仍为浅底灰标签。
3. bento（01）与 pipoc/pipog（21/22）的遥测形态已分别按稿；**其余 18 套待逐套比对**。
4. 聊天右栏在 swiss 下的位置/顺序复核（本轮只验顶部遥测条与整页健康度）。
