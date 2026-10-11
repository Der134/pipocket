# ISSUE-065 扩展 `setTitle/setStatus/setWidget` 上屏丢失（v2 重写回归，phase-79 修复）

> **状态**：✅ 已修复并真机验证（2026-09-27/28 平板 25053RP5CC **v1.1.3/115**；2026-09-28 手机 OPPO
> PMA110 **v1.1.5/117** 复验 PASS —— ⚠️ **手机实拍档位是横屏 792dp**
> （`ph31_m5_landscape_card_evidence.png`），**竖屏 360dp 同卡未单独实拍**，见下「未验证」第 1 条）。
> **背景**：`app/lib/ui/engine_page.dart` 有 4 处注释引用 ISSUE-065，但仓库里一直没有这个文件——
> 本文按 `docs/progress.md` 的 phase-79 段与 `issues/ISSUE-056.md` 尾项补记，供追溯。
> **归属**：v2 重写（phase-72~74）丢功能的回归，与 ISSUE-064 同属「重写丢状态/回显」家族；
> 它不是新缺陷，而是**旧结论与真机不符**被 phase-79 复验暴露出来的。

## 起因：为什么会在 phase-79 才被发现

- v1（`pages.dart` 的 `_ExtCommandsCard`）确实读桥里的 `statusText / widgets / lastTitle` 并回显到引擎卡；
  phase-72~74 的 v2 重写把这段整块丢了，宿主里只剩一句注释（`extension_ui_host.dart:58`
  「上屏呈现按 issue 分期留待下一轮」）。
- 于是 **v1.1.0~v1.1.2 实际不上屏**，而 `ISSUE-056.md` 正文与 `docs/progress.md` 一直记着「上屏成立」
  （phase-59 的结论建立在 v1 代码上）——phase-79 按文档预期去验，才把它暴露出来。
- 手机侧同一个问题：手机引擎页就是共享的 `EnginePage`（`main.dart:136`），
  所以 v1.1.0~v1.1.2 的手机同样不上屏。

## 修复（v1.1.3 / 115，phase-79，`app/lib/ui/engine_page.dart`）

| # | 位置（当前行号） | 改动 |
|---|---|---|
| ① | `:325-326`、`:336-342` | `_EnginePageState` 订阅 `extensionUi` 流 **+ `engine.status`**（后者覆盖「引擎停止/重启会清空桥里的落点，而清空不发流事件」，ISSUE-059 #4），落点变化即重绘 |
| ② | `:395-404` | `dispose()` 解绑上述两个监听（含 `_extSub?.cancel()`） |
| ③ | `:683-701` | `_extCard()` 按 v1 语义回显 `标题：…` / `状态 <key>：<值>` / widget 行，全部 `maxLines:1 + TextOverflow.ellipsis` |
| ④ | `:1078` | 四栏引擎面板徽章「扩展 ×N」→「扩展命令 ×N」（原来与页面版「扩展 ×N（文件数）」同名不同义），仅 `_EnginePaneState`（wide）可见 |

> 追溯备注：`_scratch/ph_pending.md`（T-B 盘点）引用的行号是 `:321/332/679/1074`，是同一批改动的早期行号；
> 修复后又叠了其它改动，当前实际引用点为 `:325/336/683/1078`。

## 真机验收

### 平板（phase-79，v1.1.3，Xiaomi 25053RP5CC，夹具 `fixtures/uidemo2.ts`，全程零模型调用）

| 验收项 | 结果 |
|---|---|
| 加载可见性 | ✅ 引擎页卡显示扩展路径 + `扩展 ×1 · 扩展命令 ×2 · 工具 ×8 · 信任已开启` |
| 命令转发 | ✅ `/uidemo2` 不再回本地帮助，pi 侧执行扩展（对话框链启动） |
| 跨 Tab 可达 | ✅ 夹具先 `setTimeout` 4 秒再动 UI，发送后切到引擎页仍能收到 `uidemo2 confirm`（确定性） |
| 对话框取消路径 | ✅ 点「否」→ 扩展收到 `confirm 返回 false`，后续步骤继续、无挂起 |
| `set_editor_text` | ✅ 输入框出现 `EDITOR-MARKER-8899` |
| **上屏** | ✅ **修后**实拍 `标题：TITLE-MARKER-7788` / `状态 uidemo2：K1-状态-已写入` / `W1-line-1` / `W1-line-2` |
| 清除语义 | ✅ status/widget 传 `undefined` → 运行结束后两行消失、只剩标题 |
| 停引擎清空落点 | ✅ 停止引擎后「标题」行消失（`cancelAll()` 的可观测半边） |
| 面板徽章口径 | ✅ 修后显示「扩展命令 ×2」 |
| 「请求未答时点停止引擎」 | ⚠️ **真机不可达 → 不可验证**：对话框是根导航模态 + 全屏 barrier，未答完时够不到「停止引擎」；release 无 run-as 也不能从外部杀引擎。`cancelAll()` 有单测兜底 |

### 手机复验（phase-81，v1.1.5/117，OPPO PMA110，**横屏 792dp 实拍**，零 token）

> ⚠️ **档位写准**：唯一的手机卡证据是**横屏 792dp**（`ph31_m5_landscape_card_evidence.png`）；
> **竖屏 360dp 同卡未单独实拍**（夹具文案太短、省略号未触发，见下「未验证」第 1 条）。
> 本节的 PASS 只声明「手机（横屏）上屏成立」，**不要读成竖屏 360dp 窄屏结论**。

- 流程：推 `fixtures/uidemo2.ts` → `/storage/emulated/0/pi agent/ext/uidemo2.ts`（sha256 与本地逐字符一致
  `60592c21…58dea7`）→ 设置页 `--extension` 登记 → 强制重启引擎 → 聊天 `/uidemo2`（**零模型调用**）→ 引擎页卡实拍。
- 结果（证据 `_scratch/ph/`）：登记 `ph23_m5_ext_dialog.png/.xml`、`ph24_m5_ext_registered.png/.xml`；
  重启后 `ph25_m5_after_restart_engine.png/.xml`；**引擎卡实拍 `ph31_m5_landscape_card_evidence.png`**
  （另 `ph30_m5_landscape_poll*.png`）；`set_editor_text` `ph32_m5_editor_marker.png/.xml`；
  notify 三色 `ph33_m5_notify_07/09/12.png`。
- 逐行命中：`标题：TITLE-MARKER-7788` / `状态 uidemo2：K1-状态-已写入` / `W1-line-1` / `W1-line-2`；
  重启后引擎页 `扩展 ×1 / 扩展命令 ×2`。

## 未验证 / 不可验证（如实）

1. **「窄屏单行省略号出现」这一步无证据**（phase-81）：夹具文案都很短
   （`W1-line-1`、`TITLE-MARKER-7788`、`K1-状态-已写入`），360dp 下**不触发省略**。
   代码路径 `engine_page.dart:690/694/698` 均为 `maxLines:1 + ellipsis`，
   「单行不换行」已由实拍的行高几何证明，但「省略号字面出现」未取证。
2. **手机侧清除语义（status/widget 传 `undefined` 后两行消失）与「停引擎清空落点」未在 phase-81 单独复拍**
   —— 这两条只有 phase-79 平板证据，手机侧引用时不要当成手机已验。

## 验收闸门

- v1.1.3（phase-79）：`dart analyze` 零问题；`tools/run-logic-tests.ps1` 18/18；`check-engine-libs.dart` 22 ELF。
- v1.1.5（phase-81 复验）：三项闸门同口径通过（`_scratch/ph/ph60_dart_analyze.txt` / `ph62_logic_tests.txt` /
  `ph63_engine_libs.txt`）。

## 关联

- `issues/ISSUE-056.md`（phase-59 原记录与更正、phase-79 逐项补验）
- `docs/progress.md` phase-79 段、phase-81 段（M5）
- ISSUE-059 #4（引擎停止清空落点不发流事件）；ISSUE-064（同族：重写/重建丢状态与回显）

## 手机侧残余更新（2026-10-11，v1.2.36 真机复测尝试）

- **ISSUE-066 helper 项已顺手复验 = PASS**（安装对话框 helper 不含 `npm:@foo/bar`；原文 `b8.txt`）。
- **本 issue 的「清除语义 + 停引擎清空落点」手机侧复测 = 阻塞（新立项 [ISSUE-098](ISSUE-098.md)）**：
  在 assetVersion 7（pi 1.0.4）上，登记 `fixtures/uidemo2.ts` 后引擎即崩溃循环
  （stderr `Failed to load extension … Cannot find module 'jiti'`，`jiti-static-loader`）；换纯 `.js` 夹具同样失败
  （同一 loader）⇒ 任何扩展都无法加载，夹具路径不可达。移除两处扩展登记后手动启动恢复「引擎运行中（已自愈 0 次）」。
- 因此上文「手机侧清除语义与停引擎清空落点未单独复拍」的**状态不变**（仍只有平板证据），并首次给出**明确阻塞原因**；
  ISSUE-098 修复后按本文件「手机复验（phase-81）」同法补做即可（零 token）。
- 证据：`_scratch/phone-closeout-2026-10-10/README.md` §6、`diag/`、`jiti-probe/`。

## 手机侧闭环（2026-10-11，v1.2.49 / 238，零 token）

**判据（真机原始日志 `_scratch/phone-closeout-2026-10-10/REPORT.txt`）**：
- 写入：`/uidemo2` ⇒ 引擎卡 `uidemo2: 这是 warn`（`setStatus` 生效）；
- 清除：再次 `/uidemo2` ⇒ 引擎卡 `uidemo2: 已请求清除 status/widget，结束`；
- **停引擎后引擎卡残留 = `[]`** ⇒ 「停引擎清空落点」**PASS（手机侧）**。
原先阻塞于 pi 1.0.4 资产缺 jiti（⇒ ISSUE-098），v9 资产修复后本项在手机侧得以复测通过；双端（平板 v1.2.37 / 手机 v1.2.49）一致。
