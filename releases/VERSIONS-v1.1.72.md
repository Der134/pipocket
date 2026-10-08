# PiPocket 交付版本清单 — v1.1.72 (184)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-09 04:1x。本批 = **遗留收口四项**（用户指令「先收口再15」）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.72 / 184** |
| pipoc | 72,218,326 B · sha256 `5D7D9ED7EF19E6AF66F3D4D7914C3264E94AA8EAFBA3DCED05E815AC47CFCB9F` |
| pipog | 72,206,458 B · sha256 `1E527FF06123FECDD4BDB18B2C2ED2887D67792D541F30E0ACD54B512263FC8A` |
| 装机 | 平板 `02888C1205441540`：pipoc 装 v1.1.72（`versionName=1.1.72 / versionCode=184`）；pipog 同批构建入 `releases/`（**未装机复验**） |
| 验证 | 12 story 复抓（`12-story/r3fix/`）：页首章节块 + 整页体检（竖屏 0.4094 / 横屏 0.4979 非白，整页无空白） |

## 2. 收口四项

### ① 聊天栏 pane 底 → **结案：不是缺陷**

- **FACT**：跨 **18 套稿**审计（`*_tablet_wide_4pane.png`，取**页头下方空处** y 78–118 dp）：
  **13 套 = 画布色（Δ0）**（07/09/10/11/12/13/14/15/16/18/19/20/21/22），05 = card(Δ0)、08 = card(Δ0)、
  06 = paneAlt(Δ3)、17 = card(Δ6)。
- **FACT**：实现即用**画布色** ⇒ **多数派一致（用户口径 1「按多数派」）**。
- **FACT**：v1.1.68–71 交付记录里那些「聊天栏底 Δ7/Δ10/Δ12」来自**取到设计稿消息气泡/卡片**的采样点
  （另一组坐标 y 470–520 同样落在内容上）⇒ **假缺陷**（LESSONS L28 同族）。**不改代码。**

### ② F-32（12 story 章节块标题）→ **按稿删除**

- **FACT**：稿（引擎稿 + 竖屏稿）章节块 = `CHAPTER 01 · 运行遥测` **直接接三指标**，**无「章节进行中」标题**；
  稿的左竖条实测 **56dp**（贯穿 label + 三指标）。
- **FACT**：改法 —— 删标题；结构改 `IntrinsicHeight + Row(stretch)` 让竖条贯通整块
  （AGENTS §5.2 明确「需要等高分栏用 `IntrinsicHeight`」；规避无界高度 + `stretch` 的整页空白史）。
  真机复验：标题消失、竖条贯通、**整页完整**（横屏 nonwhite 0.4979 / 竖屏 0.4094，rail = v1.1.72）。
- **ASSUMPTION　假设**：该状态文案在「引擎运行中」卡与 rail 徽章已可见，故属可删的重复信息。
  **影响面**：若判为需保留，回滚只需恢复 `_telStory` 中那 3 行 `Text(facts.running ? …)`。

### ③ 13 executive 文案变体 → **结案：维持统一文案**

- **FACT**：稿第 3 列标题/副行在第 13 套里是 `MCP 成功率` / `100% SLA`，而 06/07 等套与实现一致为
  `MCP 生态` / `100% OK`；`_triad()` 三格文案**跨 26 套共用**。
- **INFERENCE　推断**：按用户口径 1（多数派）与「不为单套做特例」，**维持统一文案**；稿的差异属 mock 变体。
  **要翻案**：给出「多数稿用 `MCP 成功率`」的证据即可逐套改（26 份特例）。

### ④ 浅色 `codeBg` 主题的语法预设 → **修正（5 套）**

- **FACT**：仓库既有约定 —— 浅色 `codeBg` 的 05 `#F1F1F1` 与 12 `#F5F0E6` **已是** `vsLight`；
  而同样浅底的 **04 `#FFDE59` / 08 `#D7E3FC` / 11 `#FEF3C7` / 13 `#F1F5F9`** 走**默认 `vsDark`**、
  **16 `#FFD166`** 显式 `vsDark` ⇒ 浅底浅字。
- **FACT（量化）**：最差语法色对比度（WCAG，关键字/字符串/注释取最差）
  `neubrutalism 1.99→3.88`、`softui 2.05→3.98`、`feature 2.37→4.61`、`executive 2.41→4.69`、`memphis 1.83→3.56`
  （脚本 `_scratch/ui-plan-14-2026-10-09/contrast_audit.py`）。
- **FACT**：处置 = 这 5 套补/改 `syntax: PiSyntaxPreset.vsLight`（**只改主题令牌，不动渲染逻辑**）。
- **UNKNOWN　未知**：真机上**markdown 代码块**的直接目视复验仍缺 —— **需要一条含 ``` 的会话消息**；
  本轮以「引擎日志块 + 数值对比度」为证。

## 3. 闸门

```
dart analyze   → "No issues found!"                                  ✅
逻辑测试       → 27/27 全部通过（tools/run-logic-tests.ps1）          ✅
构建输出       → "√ Built ... app-pipoc-release.apk (68.9MB)"（50.8s）✅
                 "√ Built ... app-pipog-release.apk (68.9MB)"（44.0s）✅
产物哈希       → 双 flavor 与 v1.1.71 均不同（防误标包）              ✅
装机复核       → versionName=1.1.72 / versionCode=184                 ✅
实机复验       → 12 章节块（标题已删 + 竖条贯通）✅；整页完整 ✅
                 pipog：未装机复验（如实）                            ⚠️
```

## 4. 收口后仍开着的项

1. **UNKNOWN**：markdown 代码块的**真机目视**验证（需带 ``` 的会话消息）。
2. **UNKNOWN**：工具卡「入参」条的验证（需 MCP 端点；判据见 `VERSIONS-v1.1.67.md` §5）。
3. **FACT**：会话栏分组表头按用户拍板**保留**。
4. **UNKNOWN**：pipog 未装机复验；手机侧等平板完成后再验。

## 5. 证据

| 内容 | 路径 |
|---|---|
| 聊天栏 pane 18 套审计 / 对比度审计 / 语法补齐脚本 | `_scratch/ui-plan-14-2026-10-09/`（`contrast_audit.py` / `fix_syntax.py` / `syntax_audit.py`） |
| F-32 交付图 | `_scratch/ui-plan-14-2026-10-09/F32_story_heading.png` |
| 12 复抓 | `_scratch/scheme-sweep-2026-10-08/12-story/r3fix/` |
| 台账 | `_scratch/scheme-sweep-2026-10-08/DIFF-LEDGER.md` §12 第二轮（F-32）/ §14（收口记录） |
