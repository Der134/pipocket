# ISSUE-077 手机侧：App 重启后**引擎未自动拉起** → **已定性：非缺陷（预期行为）**

> **⚠️ 结论更正（2026-09-29 task-30 D2 对照实验后）**：**这不是缺陷**。
> 自动拉起**跟随 force-stop 之前的引擎运行状态**：运行中 → 重启 → 拉起（**2/2**）；已停止 → 重启 → 保持停止（**2/2**）。
> task-28 那次 force-stop **之前引擎本来就是停止的**（02:03 基线 `pidof pi` 空、02:09 界面已是「引擎已停止」）
> ⇒「重启后仍未运行」是**符合预期**的，**不是自愈失败**。详见下「对照实验与定性」。
> **编号说明**：任务书原写「ISSUE-039（新）」，但 **ISSUE-039 已被既有 issue 占用**（一键连通性自检）
> ⇒ 写前复核后分配为 **ISSUE-077**。
> **发现**：2026-09-29 02:09，ph-runner（task-28）；**定性**：task-30 D2；设备 OPPO PMA110 / Android 16 / ColorOS。
> **落盘 / 更正**：phase-85 手机侧接管会话（tb-docs）。
> **保留下方「现象（时间线）」为原始观测**（当时按缺陷登记），供对照。

## 现象（时间线，task-28 原始观测 —— 已由下文更正为预期行为）

| 时刻 | 动作 | 结果（原文/实测） |
|---|---|---|
| 02:09 前 | App 内引擎页文案 | `engine_active 标记` / **`存在 · 重开自动拉起`**（`app/lib/ui/engine_page.dart:738`） |
| 02:09 | `am force-stop com.pipocket.pipoc` → 冷启动 | `pidof pi` = **空**；界面显示 **`引擎已停止`** |
| 之后 | 需**手点「启动引擎」**才起来 | 与上面文案所承诺的「重开自动拉起」**矛盾** |

- 证据：`_scratch/ph-takeover/REPORT.md` §顺带发现 2（`:130`）、`dump-18-after-restart.xml`、`dump-19-engine-fresh.xml`、`dump-20-engine-starting.xml`。

## 与 phase-81 的关系（**必须一起读，防止夸大**）

- **phase-81 在手机上「重开自动拉起」是 2/2 成功**（`docs/progress.md:1586` 原文）：
  「装包后首次启动 8s 拉起；13:25 显式 `am force-stop` → 重开 **t+3s** 恢复
  （`ph46_engine_after_autorecover.png/.xml`）→ **手机端 2/2 次都恢复**，未复现平板『装包后首启未自动恢复（1/3）』」。
- ⇒ 本 issue 的准确表述是「**某条件下未复现自动拉起**」（本轮 **1 次**），
  **不得**写成「该功能失效」或「稳定不拉起」。

## 对照实验与定性（2026-09-29 task-30 D2）—— **非缺陷（预期行为）**

**实验设计**：按「force-stop **之前**的引擎状态」分两组，各 2 次。

- **Case A：force-stop 前引擎「运行中」→ 重启后自动拉起 —— 2/2 成功**（与 phase-81 手机侧 2/2 一致）

  | 轮次 | force-stop 前 | force-stop 后 | 冷启动后 30s | 引擎页文案 |
  |---|---|---|---|---|
  | A1 | 02:53:28 `pidof pi=24882` | `[]` | 02:54:01 `pidof pi=25499` | 引擎运行中 |
  | A2 | 02:54:05 `pidof pi=25499` | `[]` | 02:54:38 `pidof pi=25765` | 引擎运行中 |

- **Case B：UI 点「停止引擎」后再 force-stop → 重启后保持停止 —— 2/2 不拉起**

  | 轮次 | 停止后 | 冷启动后 25s | 引擎页文案 |
  |---|---|---|---|
  | B1 | 02:55:21 tap「停止引擎」→ `pidof pi=[]` | 02:55:52 `[]` | 引擎已停止 |
  | B2 | （上一轮已是停止态） | 02:56:29 `[]` | 引擎已停止 |

**结论**：**自动拉起跟随 force-stop 之前的引擎运行状态**（运行中→拉起；已停止→保持停止）。
task-28 那次 force-stop **之前引擎本来就是停止的** ⇒ 属 Case B ⇒ **符合预期、不是缺陷**；
**task-28 的「未自动拉起（与文案矛盾）」表述作废**，本 issue 标题与状态已更正。
证据 `_scratch/ph-takeover/D2-autostart-log.txt`、`D2-t1-after.xml`、`D2-B1-*.xml`、`D2-B2-*.xml`、`D-evidence.md` §D2。

## 次要发现（**文案**问题，**与「自愈失败」无关、不升格为功能缺陷**）

- 引擎页那句 `engine_active 标记 存在 · 重开自动拉起` 是**静态文案**：引擎**已停止**时它照样写「存在 · 重开自动拉起」
  （`D2-B1-stopped.xml` 为证；`D2-B1-pre.xml`（运行中）与 `D2-t1-after.xml`（重启后）**三份 dump 逐字相同**）
  ⇒ **该文案不能当拉起判据**，也确实可能让用户误以为「必然会拉起」。
- 性质：**文案/交互提示问题（次要）**。本会话**未单独开新 issue**（避免与「自愈失败」混为一谈）；
  若 Lead 要单立一条，可直接指向 `_scratch/ph-takeover/D2-B1-stopped.xml`。

## 代码线索（**线索，未验证**）

- 恢复标记与自动恢复：`app/lib/engine_service.dart`
  - `:114-118` 标记用途说明（`static const _activeMarker = 'engine_active'`；「App 启动时若标记存在且引擎未运行 → 自动拉起」）；
  - `:121-131` 写/删标记（失败静默）；
  - `:133-147` `autoResumeIfNeeded()`：`marker 不存在 → false`；`isRunning || status == starting → false`；
    否则 `start(userInitiated: false)` 并返回 `true`；异常**静默**返回 `false`（`:143-146`）。
- 文案点：`app/lib/ui/engine_page.dart:738`。
- ⇒ 若自动恢复失败，UI 只表现为「引擎已停止」，**没有把失败原因带出来**（失败静默）——这是最需要取证的一环。

## 未验证（如实）

- `[未验证]` **触发条件**：与 `am force-stop` 的时机/前台状态/标记写入竞态/`start()` 内部失败 中的哪一环有关 ——
  本轮**未取 `autoResumeIfNeeded()` 返回值**，也未取 `lastError`。**（更正后该条只作历史留档：对照实验已证明行为符合预期，无需再追"触发条件"）**
- `[未验证]` **是否在 v1.1.8/120 复现**（观测版本 v1.1.6/118）——**已由 task-30 对照实验部分回答**：v1.1.8/120 上 Case A 2/2 拉起、Case B 2/2 不拉起。
- `[未验证]` 标记文件当时的**实际存在性与内容**（未 `run-as` 读取；只读到 UI 文案）——**仍适用**（release 无法读标记）。
- `[未验证]` **复现率**：本轮 1 次；phase-81 手机上 2/2 成功 ⇒ 不能给概率/稳定性结论。**（更正后：该 1 次属于 Case B，非异常）**
- `[未验证]` **未测路径**：本轮只覆盖「`am force-stop` + 冷启动」；「运行中被系统杀进程后自愈」属 **ISSUE-050** 域，本轮未测。

## 关联

- **定性证据**：`_scratch/ph-takeover/D-evidence.md` §D2、`D2-autostart-log.txt`、`D2-t1-after.xml`、`D2-B1-stopped.xml`、`D2-B2-*.xml`
- 原始观测（task-28）：`_scratch/ph-takeover/REPORT.md` §顺带发现 2；`dump-18-after-restart.xml`、`dump-19-engine-fresh.xml`、`dump-20-engine-starting.xml`
- phase-81 同机成功（Case A 的独立佐证）：`docs/progress.md:1586`、`_scratch/ph/ph46_engine_after_autorecover.png/.xml`
- 代码：`app/lib/engine_service.dart:114-147`、`app/lib/ui/engine_page.dart:738`
