# PiPocket 交付版本清单 — v1.1.58 (170) ⚠️ **已被 v1.1.59 取代（pipog 欠账已由 v1.1.59 还清）**

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08 22:4x。本批 = **用户指令「一个方案一个方案过，从第五方案开始」的第二轮**（平板）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.58 / 170** |
| pipoc | 72,218,310 B · sha256 `E5EAC323DC472926355D0B37D942E766F34E9AB97FEBBA5DB8B7C69049766133` |
| pipog | ⏳ **仍为 v1.1.54 / 166（未重打）** —— 已由 **v1.1.59**（pipog 72,206,546 B / `2269B87B…`）还清 |
| 装机 | 平板 `02888C1205441540`：pipoc 已装并 `dumpsys` 复核 `versionName=1.1.58`；**`font_scale` 已钉 1.0** |

## 2. 本轮修掉的缺陷（逐条回源，详见台账 §F-12…F-16）

| # | 缺陷 | 根因 | 处置 |
|---|---|---|---|
| F-12 | 05 巨型 RPC 值**压扁**（用户：`132ms` 认不出） | `piTitle` 把 05 的 `titleLetterSpacing = -2.5`（为 72–96pt 巨排定的字距）套到 26dp | 字距**按字号等比**（`× size/72`）+ `maxLines:1/softWrap:false` |
| F-13 | 页头第 2 行三项指标**未紧贴右框** | 页头内边距沿用 `msgPadH = 24dp`（稿实测左 ≈16 / 右 ≈10dp） | 页头单独用 **14dp** |
| F-14 | 模型键长 provider 仍省略 | 键宽受 `Flexible` 分配限制、各套字体宽度不同 | `PiChip` 改 `FittedBox(fit: scaleDown)`：**缩字号不丢字** |
| F-15 | **07 色彩多处不对 = 一整类**：`codeBg` 在 04/07/08/10/11/13 **六套缺失**（浅色兜底是深色 `#262624`）；16 memphis 值不符 | 令牌层浅色兜底取深色 | 逐套**按稿采样**写回：04 `#FFDE59` ｜ 07 `#2563EB` ｜ 08 `#D7E3FC` ｜ 10 `#1D3884`（稿为渐变）｜ 11 `#FEF3C7` ｜ 13 `#F1F5F9` ｜ 16 `#FFD166`；并让**日志文字按 codeBg 亮度自适应** |
| F-16 | 07 签名格文字**左对齐**（稿为居中） | `_skin('dimensional')` 未设 `center` | `center: true` |

**比对基线纠正（方法学）**：平板 `font_scale` 出厂 **1.25**，设计稿按 **1.0** 出图 ⇒ 文字大 25%，
制造「模型键省略」「标题偏大」等**假缺陷**。比对前必须钉 1.0（已写入 `MEMORY.md`「验证陷阱」）。

## 3. 闸门

```
dart analyze   → "No issues found!"                 ✅
逻辑测试       → 27/27 全部通过                       ✅
构建输出       → "√ Built build\...\app-pipoc-release.apk (68.9MB)" ✅
装机复核       → versionName=1.1.58                   ✅
实机复验       → 05 `34.8ms` 字形正常 / 模型键完整 / 指标贴右；
                 07 签名格居中 + 引擎日志块 = 强调蓝白字 ✅
pipog          → ⏳ 未重打（本文件顶部已标注）
```

## 4. 逐套过进度（用户指令：05 起逐套）

| 套 | 状态 |
|---|---|
| 05 / 06 / 07 | ✅ 已过并复验（残余见 `TODO.md` A19 表） |
| 08–22 | ⏳ 待过（08 softui / 09 oled / 10 hero / 11 feature / 13 executive / 16 memphis 已被 F-15 波及，重点复核） |

## 5. 证据索引

| 内容 | 路径 |
|---|---|
| 台账（含 F-12…F-16 + S4 基线） | `_scratch/scheme-sweep-2026-10-08/DIFF-LEDGER.md` |
| 单套深度复核包 | `_scratch/scheme-sweep-2026-10-08/<NN>-<id>/review/{R1_structure,R2_controls,R3_text,R4_tokens}` |
| 逐套改前/改后截图 | `<NN>-<id>/{,post/,post-v151/,post-v152/,check/}` |
| 本轮实机复验图 | `VERIFY-05.png`（页头 + 签名槽）、`VERIFY-07.png` |
| 工具链 | `tools/{pi,pick,sweep,cmp,sheet,review,digest,bands,panebands,audit,textprobe,logbox_probe}.py` |
