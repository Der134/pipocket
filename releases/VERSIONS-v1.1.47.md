# PiPocket 交付版本清单 — v1.1.47 (159)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08 18:5x。本批 = **遥测卡宽度自适应**（修「聊天右栏显示不全」）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.47 / 159** |
| pipoc | 72,190,094 B · sha256 `6BDE3E512115C8961A651483D61D8A77138BED39373C1038C0AE522AE81887A3` |
| 安装 | 平板已装 v1.1.47（当前风格 04 neubrutalism） |
| 被取代 | v1.1.46/158（产物已删） |

## 2. 缺陷与修复（FACT，用户实测指正）

**现象**：聊天页**右栏（引擎栏）**的遥测槽**内容显示不全** —— 三卡被压成 `RPC …` / `5…`、`APP 内…` / `3…`、`MCP …`。

**根因**：`_telemetryBrutal()` / `_telemetryGlass()` 用 **`Row` + 3×`Expanded`**（为**满宽**引擎页设计），
但聊天右栏是**窄列**（约 250dp）⇒ 每卡仅 ~80dp，标签与值被 `TextOverflow.ellipsis` 截断。

**修复**：两个变体都改 **`LayoutBuilder` 宽度自适应**：
- `maxWidth < 420` ⇒ **纵向堆叠**（每卡满宽，`CrossAxisAlignment.stretch`，间距 8）；
- 否则 ⇒ 三卡横排（`Expanded`）。

**复验**：聊天右栏 = `RPC 延迟 / ⚡755ms / pi 1.0.4`、`APP 内存 / 360MB / 8 工具`、`MCP 生态 …` **完整无截断** ✅；
整页健康度：聊天 0.096 / 引擎 0.292（无空白）。
截图 `_scratch/per-style-2026-10-08/v147_pane_slot.png`、`v147_engine_top.png`。

## 3. 闸门（构建三校验）

```
analyze → "No issues found!"                     ✅
build   → 输出匹配 "Built build ... (68.8MB)"      ✅
copy 前 → 源 sha256 6BDE3E51… ≠ 上一版 B5D9622D…   ✅
```

## 4. 仍待处理（用户同一条反馈的另一半）

- **「字体内容都不对」**：逐套遥测的**字体/文案**尚未逐套回稿核对（目前仅形态与配色按稿；标签为通用 `RPC 延迟 / APP 内存 / MCP 生态`），
  需按每套稿确认字号/字重/大小写/副行文案。
- swiss 变体（`_telemetrySwiss`，三列竖分隔）**尚未做宽度自适应** ⇒ 窄列下同样可能截断，下一批修。
- 第五套起逐套比对；手机侧验证。
