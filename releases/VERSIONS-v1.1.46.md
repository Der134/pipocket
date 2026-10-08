# PiPocket 交付版本清单 — v1.1.46 (158)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08 18:5x。本批 = **第四套（04 neubrutalism）遥测三卡按稿**。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.46 / 158** |
| pipoc | 72,189,598 B · sha256 `B5D9622D2A8C9F2336BB8C76F14D0962CE58DA0BC677F0B519F8DA5D0FF38FEE` |
| 安装 | 平板已装 v1.1.46（当前风格 04 neubrutalism） |
| 被取代 | v1.1.45/157（产物已删） |

## 2. 缺陷与修复（FACT，稿 vs 真机）

**稿**（`neubrutalism_tablet_wide_engine.png` / `_phone_portrait_settings.png`）：顶部 = **三块彩色卡横排** ——
`RPC 延迟 0.18ms`（黄）、`APP 内存 68MB`（青）、`MCP 生态 28次`（洋红），**3px 黑边 + 硬阴影（0 模糊）**，文字**居中**。
**真机改前**：`pi 版本 / 工具 ×8 / MCP 活跃 ×0`（我自拟形态，无遥测三卡）。

**修复**：`piSignatureByTheme['neubrutalism'] → telemetry`；新增 `_telemetryBrutal()`：
三卡 = 彩色底 + `Border.all(t.text, 3)` + `BoxShadow(t.text, Offset(4,4), blurRadius: 0)`，标签/值行/副行**居中**。

**配色取舍（重要）**：本套令牌 `accent #FFE500`（黄，与稿第一卡**完全一致**）、`ok #70E000`、`error #FF5757`；
稿的**青 / 洋红**在令牌表里没有对应槽位 ⇒ 本批用 `ok` / `errText` 顶上，**不硬编码设计专有色**（保持主题可切）。
登记为待议：是否为本套新增青/洋红令牌，或接受用 ok/error 代替。

**复验**：真机三卡为黄/绿/红 + 3px 黑边 + 硬阴影 + 居中文本；整页**非白像素比 0.292**（无空白）✅。
截图 `_scratch/per-style-2026-10-08/nbrut_v146.png` / `nbrut_top_v146.png`；并排 `cmp_nbrut.png`。

## 3. 闸门（构建三校验）

```
analyze → "No issues found!"                    ✅
build   → 输出匹配 "Built build ... (68.8MB)"     ✅
copy 前 → 源 sha256 B5D9622D… ≠ 上一版 AE0378F8…  ✅
```

## 4. 未完成

1. 稿的青/洋红配色待议（见 §2）。
2. 第五套起逐套比对（三处：聊天右栏 / 引擎页顶 / 设置页顶）。
3. 手机侧同批验证；CHANGELOG 本批条目待补。
