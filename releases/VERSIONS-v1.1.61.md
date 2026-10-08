# PiPocket 交付版本清单 — v1.1.61 (173)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08 23:5x。本批 = **逐套过第二轮 · 06 flat（现代纯平）**：三处设计元素缺陷（F-18/F-19/F-20）。
> ⚠️ 同日 **v1.1.60（172）为中间产物**：装机验过 F-18/F-19，但随即发现 F-20（彩色 codeBg 文字不可读）⇒
> 升版重建，v1.1.60 的 APK **已从 `releases/` 删除**（与 v1.1.14 同类处置），只留本版。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.61 / 173** |
| pipoc | 72,218,902 B · sha256 `FBB023616421BE5304F585D3F327C0B4F98A957A28709115A2465096418621DA` |
| pipog | 72,207,034 B · sha256 `16CABD90B25233E81ED1C9FDD7320575D4BBE655A3323664650F359DC05BD4CD` |
| 中间产物 v1.1.60（已删） | pipoc 72,218,590 / `F4ECB4B6…` · pipog 72,206,722 / `BA74947B…` |
| 装机 | 平板 `02888C1205441540`：pipoc 装 v1.1.61，`dumpsys` 复核 `versionName=1.1.61 / versionCode=173`，rail 版本位 `v1.1.61`；pipog 同批构建并入 `releases/`（**未装机复验**，Dart 同一冻结源） |
| 比对基线 | `font_scale=1.0`（出厂 1.25）；主题 = **06 现代纯平**（`pick.select` 语义反查命中：`App 主题（当前：现代纯平）`） |

## 2. 本轮修掉的缺陷（F-18 / F-19 / F-20，台账 §06 第二轮）

| # | 缺陷（现象） | 根因（回源） | 处置 |
|---|---|---|---|
| **F-18** | 06 引擎日志块/自检块是**深色板岩**，稿是**强调蓝 + 白字** | F-15 只补了「缺失 codeBg」的 6 套；06 属「**值不符**」：稿实底横条采样 = accent `#1E88E5`，spec 写的是 `#1E293B` | `codeBg: 0xFF1E88E5` / `codeHead: 0xFF1D4ED8`（与 07 同模式） |
| **F-19** | 引擎页「强制重启」= **红字红边**（稿中性）；聊天右栏「停止引擎」= 中性（稿**红**） | 危险色挂在 `restart` 上，右栏 `startStop` 未标 | 引擎页去掉 `danger`；右栏改 `danger: running` |
| **F-20** | 彩色 `codeBg` 实底上的文字不随亮度自适应（F-18 后聊天「展开输出」深字压蓝底，**真机实测几乎不可读**） | 只有引擎日志做了 `computeLuminance()<0.5` 自适应；工具输出/markdown 代码块/自检块/MCP CLI 块仍是固定 `t.text2`/`t.text` | 同一规则推广到 4 处（`chat.dart` `_toolLine`+`PiCodeBlock`、`engine_page.dart` 自检块、`mcp_page.dart` 两处） |

**量化复验（真机 v1.1.61，P3→sRGB 纠正后）**

| 项 | 稿 | 真机 | 判定 |
|---|---|---|---|
| 引擎页运行卡按钮区 **红占比** | 0.0006 | **0.0000**（改前 0.0148） | ✅ 强制重启已中性 |
| 4pane 右栏按钮栈 **红占比** | 0.0060 | **0.0099**（改前 0.0000） | ✅ 停止引擎已红 |
| 引擎日志块主色 | sRGB `#1E88E5` | P3 `#4286DE` = sRGB **`#1E88E5`**（逐字节） | ✅ |
| 遥测三块 蓝/绿/红 | `#1E88E5`/`#43A047`/`#E53935` | P3 纠正后 **Δ0/1/1** | ✅（首轮 Δ36/26/18 是 **P3 假缺陷**） |
| 工具卡展开输出 | — | 蓝底 **白字**（可读） | ✅（改前深灰压蓝底） |

## 3. 闸门

```
dart analyze   → "No issues found!"                                   ✅
逻辑测试       → 27/27 全部通过（tools/run-logic-tests.ps1）            ✅
构建输出       → "√ Built build\...\app-pipoc-release.apk (68.9MB)"    ✅（34.6s）
                 "√ Built build\...\app-pipog-release.apk (68.9MB)"    ✅（31.2s）
产物哈希       → 双 flavor 与 v1.1.60 / v1.1.59 **均不同**（防误标包）  ✅
源码冻结校验   → 工作区 vs 镜像 6 文件 sha256 逐一相同（drift = 0）      ✅
装机复核       → versionName=1.1.61 / versionCode=173                   ✅
实机复验       → ① 日志块/自检块 = 蓝底白字；② 展开工具输出 = 蓝底白字；
                 ③ 引擎页三键全中性；④ 右栏「停止引擎」红字红边         ✅（pipoc）
                 pipog：已构建入 releases/，**未装机复验**（如实）      ⚠️
```

## 4. 本轮**新发现的方法学事实**（影响后续所有取色比对）

**真机截图是 Display P3，不是 sRGB**（FACT，逐字节命中）：`adb screencap` 的像素是显示色域数值。
sRGB→P3 换算可复现真机值：accent `#1E88E5→#4286DE`、ok `#43A047→#5D9E52`、error `#E53935→#D3483E`、
codeBg `#1E293B→#20293A` 全部命中；中性色不变。
⇒ 首轮 06 报的「遥测块 Δ36/26/18」是**假缺陷**；正确做法是**真机图先 P3→sRGB 再比色**
（脚本 `_scratch/ui-plan-06-2026-10-08/p3_probe.py`）。已写入 `MEMORY.md` 与 `LESSONS.md` L27、
台账 §1 判据表 S5。

## 5. 06 遗留（如实，未改；理由见台账 §06）

1. **工作区路径框底色**：稿中性 `#E9ECEF`，真机用 `t.bgSoft`（06 = `#E3F2FD` 淡蓝）；稿的这类中间色
   **未落令牌**，且 05/07/08/16 四套稿等于各自 `paneAlt`、12/17/21 又不等于 ⇒ 口径不一致，不臆改。
2. **非官方主题的工具卡「入参」行无底色**：`chat.dart` 仅 `official ? t.codeBg : null`；而稿 01/06/07/12/16/21
   **六套都是实底条**。但**真机无法产出 MCP 工具卡**（无 MCP 端点，见 `TODO.md` B11）⇒ 无证据不动手。
3. **浅色 codeBg 主题的语法预设**：04/08/11/13 的 `syntax` 仍是 `vsDark`（浅底浅字），属 F-20/T-06 同类，
   待逐套过审时按稿定（本轮只处理 06 的可见面）。

## 6. 证据索引

| 内容 | 路径 |
|---|---|
| 台账（§06 第二轮 F-18…F-20 + §1 S5 P3 判据） | `_scratch/scheme-sweep-2026-10-08/DIFF-LEDGER.md` |
| 本轮证据包（脚本 + README + 拼图） | `_scratch/ui-plan-06-2026-10-08/`（`p3_probe.py` / `red_audit.py` / `button_ink_audit.py` / `convention.py` / `verify_fix.py`） |
| 改前抓图（三视口 + 顶部对齐版） | `_scratch/scheme-sweep-2026-10-08/06-flat/r2/` |
| 改后抓图（v1.1.60） | `06-flat/r2fix/` |
| 改后抓图（v1.1.61，含工具卡展开） | `06-flat/r2fix2/` |
| 复核包（R1–R4） | `06-flat/review-r2/`（改前）、`06-flat/review-r2fix/`（v1.1.60） |
| 工具链新增 | `tools/pass_r2.py`（单套第二轮抓图）/ `review_r2.py`（R1–R4 落 `review-<phase>/`）/ `recap_top.py`（回顶抓图）；`cmp.py` 支持 `SWEEP_PHASE` |
