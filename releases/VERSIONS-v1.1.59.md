# PiPocket 交付版本清单 — v1.1.59 (171)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08 23:0x。本批 = **用户指令「把 UI 方案实现的第五个的问题解决」**：05 夸张极简
> 巨型 RPC 值「字体还是扁的」（F-12 的后续 —— F-12 只治了字距，字形本身仍宽）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.59 / 171** |
| pipoc | 72,218,418 B · sha256 `152CB95C1DAEA4152236F100DB3FEE1127DD4F19EF047DB095303EC99D562F71` |
| pipog | 72,206,546 B · sha256 `2269B87B268EA1D67ACDA16FB9E336079B8E35C72EDC4F6B75E64888822C7C1F` |
| 装机 | 平板 `02888C1205441540`：**双 flavor 均已装** —— pipoc / pipog `dumpsys package` 均为 `versionName=1.1.59 / versionCode=171`；pipoc rail 版本位显示 `v1.1.59`；`font_scale` 已钉 **1.0** |
| 实机复验范围 | 05 字形比对在 **pipoc** 上完成（设置页宽卡 26dp + 引擎栏窄槽 16dp 两条分支各一张）；pipog 仅复核「已装 + 版本位」，**05 皮肤未在 pipog 上重跑**（Dart 代码同一冻结源，见 §3 冻结校验） |
| 上一版对照 | pipoc v1.1.58 = 72,218,310 B / `E5EAC323…`；pipog 上一个是 **v1.1.54**（v1.1.58 遗留欠账，本批还清） |

## 2. 本轮修掉的缺陷（F-17，台账 §F-17）

**现象**（用户 2026-10-08 复报）：05「夸张极简」遥测卡的巨型 RPC 值**字形扁**（`0.56ms` 看起来又宽又矮）。

**根因（逐字形量测回源）**：F-12 之后该值仍走 `piTitle` ⇒ 05 的 `titleFont = **Syne**`，而
`fontWeight: w800` 会落到 Syne 的 **ExtraBold** 实例（Syne 只有一个 `Weight 400–800` 轴）。
Syne ExtraBold 的数字/小写是**超宽**字形：

| 量（真机像素，DPR 2.5） | 稿 `exaggerated_tablet_wide_engine.png` | 改前 v1.1.58 | 改后 v1.1.59 |
|---|---|---|---|
| 数字宽高比（`0`/`5`/`6`） | 0.61–0.72 | **1.32–1.79**（≈稿 2.5 倍宽） | **0.75–0.83** |
| 数字高度 | 18dp（=45px） | 34/43/44px（Syne 数字**不等高**） | 47px（18.8dp，一律等高） |
| 单位 `ms` | **小号字尾**：x 高 7dp、宽 16dp | 与数字**同号**：`m` 单字 101×33px，`ms` 合计 154px | x 高 19px、合计 ≈48px |
| 单位 x 高 / 数字高 | **0.389** | 0.62 | **0.404** |

> 「1 稿像素 = 1dp」的依据（**FACT**）：平板 `wm size` = 3200×2136、`wm density` = **400**（DPR 2.5）
> ⇒ 逻辑视口 **1280×854**，与稿 canvas 1280×854 **完全一致**。

**处置**（`app/lib/ui/theme_signature.dart` · `_telExaggeratedBody`，单文件单方法）：

1. 巨型值由整串 `Text` 改 `Text.rich`：**数字 + 小号单位**两段（`TextSpan` 天然基线对齐）；
2. 数字改用 05 的 **body 族 `Inter` w800**（`piText`）——数字宽高比 0.66–0.70，与稿差分 ≤4%；
3. 单位 `ms` 缩到 **×0.53**（Inter 的 x 高/数字高 = 0.555/0.75 ⇒ 0.53×0.555/0.75 = 0.39 ≈ 稿 0.389）；
4. 删掉为 Syne 打的等比字距补丁（`titleLetterSpacing × size/72`）与 `applyScale:false` 用法；
   **字号、内边距、卡片 chrome、其余两格文案一律不动**（外科手术式）。

**为什么不是「继续用 Syne 调字距」**：Syne 数字宽高比 1.5–1.8，即使字距归零也只把整串缩 ~3%，
无法接近稿的 0.61–0.72（宽 2.5 倍）；且稿的 `ms` 本就是小号字尾 —— 这是**字形选择 + 字号层级**两个问题。

## 3. 闸门

```
dart analyze   → "No issues found!"                                  ✅
逻辑测试       → 27/27 全部通过（tools/run-logic-tests.ps1）           ✅
构建输出       → "√ Built build\...\app-pipoc-release.apk (68.9MB)"   ✅（101.6s）
                 "√ Built build\...\app-pipog-release.apk (68.9MB)"   ✅（36.9s）
产物哈希       → 双 flavor sha256 与上一版**均不同**（防误标包）       ✅
装机复核       → pipoc / pipog 均 versionName=1.1.59 / versionCode=171  ✅
源码冻结校验   → 工作区 vs 构建镜像：pubspec / app_version / theme_signature
                 三文件 sha256 **逐一相同**（drift = 0）                   ✅
实机复验       → 设置页（宽卡 26dp）`302ms` 与引擎栏（窄槽 16dp）`826ms`
                 均为「窄高数字 + 小号 ms」；定量见 §2 表             ✅（pipoc）
                 pipog：已装 + 版本位 `v1.1.59`；05 皮肤未重跑          ⚠️ 如实标注
```

## 4. 逐套过进度（用户指令：05 起逐套）

| 套 | 状态 |
|---|---|
| 05 | ✅ 已过 + 二轮复验（F-12 字距 → **F-17 字形/单位**）；残余：聊天栏/输入区底色稿纯白 vs 令牌 canvas `#F5F4F0`（Δ15，U8，未拍板） |
| 06 / 07 | ✅ 已过并复验（残余见 `TODO.md` A19 表） |
| 08–22 | ⏳ 待过（08 softui / 09 oled / 10 hero / 11 feature / 13 executive / 16 memphis 已被 F-15 波及，重点复核） |

## 5. 证据索引（本批新增 `_scratch/ui-plan-05-2026-10-08/`）

| 内容 | 路径 |
|---|---|
| 改前真机（设置页宽卡） | `shot_00_now.png`（v1.1.58） |
| 改后真机（引擎栏窄槽 / 设置页宽卡） | `shot_01_v1159_engine.png`、`shot_03_v1159_settings.png` |
| **三方并排（稿×2.5 / 改前 / 改后）** | `FINAL-before-after.png` |
| 定量脚本 | `final_verify.py`（卡片边框定位 + 逐字形 ink）、`card_ink.py`、`verify_measure.py` |
| 字形反查（判定真机字体 = Syne 800） | `syne_weight_cmp.png`（Syne 400/700/800 vs 真机剪影）、`axis_check.py` |
| 候选字体标定 | `numface_cmp.png`、`glyph_ratio.py`（逐字形宽高比）、`sim_fix_v2.py`（修复前离屏仿真） |
| 台账 | `_scratch/scheme-sweep-2026-10-08/DIFF-LEDGER.md` §F-17 |

> ⚠️ **工具坑（已登记 LESSONS）**：`Inter-VF.ttf` 有**两根轴**（`Optical size`、`Weight`）。
> PIL `set_variation_by_axes([800])` 会把 800 写进**第一根轴**（opsz）⇒ 量到的其实是 **w400**。
> 必须按轴序传 `[opsz, wght]`，否则「候选字体标定」结论会整体错位。
