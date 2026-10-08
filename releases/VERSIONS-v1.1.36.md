# PiPocket 交付版本清单 — v1.1.36 (148)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08 17:5x。本批 = **手机引擎页「引擎运行中」以下的排版修正**（用户实测指正）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.36 / 148** |
| pipoc | 72,185,790 B · sha256 `FEA411D5E34E1C4D93C9ACAC0FC7DEBA79C836CB7303395781B51DDE62A8C68F` |
| pipog | 未构建（本批仅手机窄屏分支；登记待办） |
| 安装 | 手机 `3B1647011PA00000` 已装 v1.1.36 |
| 被取代（同批迭代，产物已删） | v1.1.35/147 |

## 2. 缺陷与根因（FACT）

**现象**（用户指正）：「手机引擎页面，引擎运行中下面图标全都排版有误」。

**定位**（放大并排比对 `_scratch/phone-sweep-2026-10-08/cmp_eng_below.png`，稿 vs 真机 v1.1.35）：
「引擎运行中」卡为**满宽**，而其下的 4 张 KPI 卡（pi版本 / Node / 上下文 / 本会话花费）却**居中变窄**、
与上方卡片左右不对齐 —— 稿中它们是**满宽且左右对齐**。

**根因**：v1.1.35 把 KPI 由 2×2 改单列时写成 `Column(children: [...])`，
`Column` 默认 `crossAxisAlignment: center` ⇒ 子项按**固有宽度**排布（卡片收缩居中）。

**修复**：`Column(crossAxisAlignment: CrossAxisAlignment.stretch, ...)`。

**复验**：`cmp_eng_below2.png` —— KPI 卡已满宽、与运行卡严格左右对齐 ✅。

## 3. 同批确认（用户澄清）

- 「设置页去左导航」**只适用手机竖屏**：`settings_page.dart` 中 `navW == 0`（宽度 <600dp）时直接返回内容列；
  **平板 ≥600dp 仍是两级树**（左导航 + 右内容），本批未动平板。

## 4. 闸门

| 项 | 结论 |
|---|---|
| `dart analyze`（workdir = `pipocket/app`） | **No issues found!** |
| 真机 | 手机已装 v1.1.36，引擎页并排复验通过 |

## 5. 未完成 / 已知残余

1. **KPI 值字号**：稿中 `1.0.4` 更大更粗，真机偏小一档（`cmp_eng_below2.png` 可见）⇒ 需按稿调大（下批）。
2. pipog v1.1.36 构建；平板安装（窄屏分支不影响平板行为）。
3. MCP hub 页比对（待 dump 定位 `管理 →`）。
