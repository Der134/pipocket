# PiPocket 交付版本清单 — v1.1.28 (140)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08 15:20。本批 = **全 22 套主题的令牌级配色审计 + 4 处按渲染图校正**。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.28 / 140** |
| pipoc | 72,185,658 B · sha256 `23E40033F6AD67FC38911D30CB9F02C6B0BE516235785145902838266EA0E2AE` |
| pipog | 72,173,786 B · sha256 `D663ADE50F6E8777B22538CB4371848219C2FD610B75FB9AE8E0A6E5C260E91A` |
| 安装 | 平板 `02888C1205441540` 已装 pipoc v1.1.28 ✅；手机仍未连接（`3B1647011PA00000` not found） |
| 处理过程 | v1.1.27/139 因**逻辑测试 26/27**（按钮对比度门槛）判废，产物删除；本版把 `feature` 回退原值后 27/27 |

## 2. 本批做了什么（全 22 套令牌 ↔ 官方渲染图逐套对账）

方法（**不依赖真机、可复跑**）：`_scratch/palette-audit-2026-10-08/token_vs_render.py`
——解析 `theme_specs.dart` 每套的 `canvas / card / accent / accentStrong` 令牌值，
与对应 `renders/<theme>_tablet_wide_4pane.png` 上「空白区 / 助手卡 / 引擎栏主按钮」的实测中位色逐通道比对。

**审计结论（FACT）**：`card` 20/22 套 Δ0（`glass` 21、`skeuomorphic` 50 为例外，玻璃/皮革质感所致）；
主按钮色 19/22 套 Δ0；`canvas` Δ5–28（渲染图带渐变/纹理）。

**按渲染图校正的 4 处（FACT，Δ 见括号）**：

| 主题 | 令牌 | 改前 | 改后 | 渲染图实测 |
|---|---|---|---|---|
| softui | accent | `#8B5CF6`（紫） | **`#3B82F6`** | `#3B82F6`（蓝，Δ72→0） |
| oled | accent | `#00FF66`（霓虹绿） | **`#22C55E`** | `#22C55E`（Δ34→0） |
| swiss | accent | `#E6261F` | **`#E60000`** | `#E60000`（Δ34→0） |
| organic | accent | `#606C38` | **`#4A572C`** | `#4A572C`（Δ22→0） |

**未采纳（附理由）**：
- `feature` accent 渲染图为 `#F2AC1C`（原 `#F59E0B`，Δ17）：改为渲染值后**项目自带按钮对比度门槛
  （≥2.0）失败** ⇒ 尊重既有硬约束，回退原值，登记为「已知 7% 偏差」。
  （过程教训：中途我把 `accentContrast` 误写成 6 位 `0xC86E06`（缺 alpha），导致回退正则不匹配、
  测试继续红；已定位并修正——**LESSONS 级教训：写入颜色字面量必须 8 位 ARGB，且改后要跑测试**。）
- `memphis` / `neubrutalism` / `pipog` 的「按钮色差异」= **采样假象或设计有意**（memphis 深粉、neubrutalism 黄、
  pipog 白底按钮），非缺陷。
- `skeuomorphic` card Δ50：渲染图皮革卡带高光渐变，采样点不确定 ⇒ **UNKNOWN**，需目视复核后再定。

## 3. 闸门

| 项 | 结论 |
|---|---|
| `dart analyze`（单独执行） | **No issues found!** |
| `tools/run-logic-tests.ps1` | **27/27 全部通过** ✅ |
| 构建 | pipoc + pipog 均构建并覆盖 `releases/`（versionCode 140） |
| 真机 | 平板已装 v1.1.28；手机未连接 ⇒ 手机侧未验证 |

## 4. 未完成（承接 A16）

1. 手机侧安装与验证（设备断开）。
2. 第 3~5 遍逐按钮核对（输入区 / rail+会话栏 / 引擎栏+引擎页+设置页+MCP 页）。
3. 22 套 × 真机逐页审计：脚本 `_scratch/scheme-audit-2026-10-08/sweep2.py` 本轮失败（设置页导航漂移），
   需按 §5 修法重做（滑到底 + 强调色像素定位「选择主题」 + `keyevent 4` + 页面指纹断言）。
4. `skeuomorphic` card 目视复核。
