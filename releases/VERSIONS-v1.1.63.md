# PiPocket 交付版本清单 — v1.1.63 (175)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-09 00:2x。本批 = **用户报修：页头第 2 行三项指标（上下文 % / 金额 / 条数）
> 应「按序、贴紧聊天框最右侧」，且要应用到所有设计主题**（F-21）。
> ⚠️ 同日 **v1.1.62（174）为中间产物**：只把指标组在**自身 flex 份额内**右对齐，真机复验间距仍有
> **56.8dp**（未达标）⇒ 补掉根因（份额余量留在行尾）后升版重建；v1.1.62 的 APK **已从 `releases/` 删除**。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.63 / 175** |
| pipoc | 72,218,994 B · sha256 `4690FBF05A11FBB96A60483129285EEFEDA8447DE180383E9AA5B669A2F91037` |
| pipog | 72,207,126 B · sha256 `0A791F5E86316768DED55E873B1BEC746FB9770D15590C87BC45232713C6775F` |
| 中间产物 v1.1.62（已删） | pipoc 72,218,990 / `A5E9788B…` · pipog 72,207,126 / `C7DEE3B1…` |
| 装机 | 平板 `02888C1205441540`：pipoc 装 v1.1.63（`versionName=1.1.63 / versionCode=175`）；pipog 同批构建入 `releases/`（**未装机复验**） |
| 验证主题 | **06 flat**（主验）+ **21 pipoc**（跨主题抽验，证明与主题无关），验完已**切回 06** |

## 2. F-21 根因与修复（`app/lib/ui/chat.dart` 页头第 2 行）

**现象**：三项指标浮在聊天栏中间，距右框很远（先量到 **127.2dp**，稿仅 **19.0dp**）。

**根因（两层，逐层修）**：

1. 指标组原来是 `Flexible(flex:3)` + 内层 `Row(mainAxisSize.min, MainAxisAlignment.end)`
   —— `MainAxisAlignment.end` 在 `MainAxisSize.min` 下**是空操作**（容器收缩到内容宽度，没有余量可分）。
2. 改成 `Align(centerRight)` 后仍差 43dp：**另一组 `Flexible(flex:4)`（模型键 + 思考键）的内容窄于它
   分到的份额**，`Flexible` 是 loose ⇒ 它按内容宽度占位，**剩余份额落在行尾**
   （`mainAxisAlignment.start`）⇒ 后一组永远贴不到右框。

**修复**：两组都改 **`Expanded`（FlexFit.tight）**，份额之和 = 行宽 ⇒ 指标组右边缘 = 页头右内边距边
（14dp）+ `Align(centerRight)` 保证组内容靠右。**不涉及主题分支 ⇒ 天然作用于全部 22 套主题**
（页头是共享组件，`chipsMetrics/metricsOneLine` 由 `chat_page` 统一传入）。

## 3. 量化复验（真机，DPR 2.5；聊天栏右框 = 982.8dp）

| 状态 | 第 2 行最右元素右缘 | 距聊天栏右框 |
|---|---|---|
| 改前 v1.1.61 | 855.6dp | **127.2dp** |
| 中间版 v1.1.62（只右对齐、份额仍 loose） | 926.0dp | 56.8dp |
| **改后 v1.1.63** | **963.6dp** | **19.2dp** |
| **稿 RENDER（06 flat）** | 951.0dp（聊天栏右框 970.0dp） | **19.0dp** ✅ |

**跨主题抽验**：21 pipoc 同一位置 = 963.6dp / **19.2dp**（与 06 一致 → 与主题无关）✅

## 4. 闸门

```
dart analyze   → "No issues found!"                                   ✅
逻辑测试       → 27/27 全部通过（tools/run-logic-tests.ps1）           ✅
构建输出       → "√ Built ... app-pipoc-release.apk (68.9MB)"（51.7s） ✅
                 "√ Built ... app-pipog-release.apk (68.9MB)"（47.9s） ✅
产物哈希       → 双 flavor 与 v1.1.62 均不同（防误标包）               ✅
装机复核       → versionName=1.1.63 / versionCode=175                  ✅
实机复验       → 06 / 21 两套主题：间距 19.2dp（稿 19.0dp）            ✅（pipoc）
                 pipog：未装机复验（如实）                             ⚠️
```

## 5. 证据

| 内容 | 路径 |
|---|---|
| 改前 / 改后 / 稿 三者并排（06） | `_scratch/ui-plan-06-2026-10-08/flush_fix_triple.png` |
| 跨主题并排（06 vs 21） | `_scratch/ui-plan-06-2026-10-08/flush_cross_theme.png` |
| 量测脚本 | `flush_measure2.py` / `verify_flush.py` / `cross_theme_flush.py`（`_scratch/ui-plan-06-2026-10-08/`） |
| 抓图 | `_scratch/scheme-sweep-2026-10-08/06-flat/r3/`（v1.1.62，中间版）、`r4/`（v1.1.63） |
| 台账 | `_scratch/scheme-sweep-2026-10-08/DIFF-LEDGER.md` §F-21 |
