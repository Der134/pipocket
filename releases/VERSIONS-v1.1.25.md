# PiPocket 交付版本清单 — v1.1.25 (137) 【进行中】

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08。**状态：进行中**（全方案审计在跑，见 §5）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.25 / 137** |
| pipoc | 72,185,606 B · sha256 `962F87F1E3FFD4CF4CD189FF9A2BAC323D8C4F43B980C2B6F229267F9FA25897` |
| pipog | **未构建**（本批仅改 PipPoC 可见行为？——否：改动为通用，pipog 需同批构建，登记为待办） |
| 安装 | 平板 `02888C1205441540` 已装 pipoc v1.1.25 |
| 被取代 | v1.1.24/136（同批，产物已删除） |

## 2. 本批改动（用户 2026-10-08 新要求）

| 要求（原话要点） | 实现 | 验证 |
|---|---|---|
| 「限制 AI 模型更换的按钮长度」 | `PiChatTopBar.modelMaxWidth`：手机 104dp / 平板 150dp（原先 240dp） | **FACT**：uiautomator dump 模型键 `(933,245)-(1308,307)` = 375px ≈150dp |
| 「必须保证 AI 模型、思考级别、上下文比例、金额统计、条数都在同一行」 | 第 2 行改 `metricsOneLine`：三项指标一律胶囊 + `Row`（超宽逐个省略，**不换行**）；`chipsMetrics: true` 全视口生效 | **FACT**：dump 五项 y 区间全部落在 `245–307` 同一行（模型 933–1308 / 思考 1325–1583 / 上下文 1652–1832 / 金额 1844–2001 / 条数 2014–2169） |
| 「点开上下文按钮应能看到漂浮气泡框显示完整上下文统计数据」 | 上下文胶囊 `onTap` → `_showStatsBubble`（`showMenu` 贴键悬浮），行：上下文占用 / 上下文窗口 / 已用·输入·输出 tokens / 消息条数 | **FACT**：真机实测气泡内容 `7.35% · 1000000 tokens · 1621621 · 75253 · 56832 · 128`（`_scratch/pixel-2026-10-08/11_bubbles.png` 左） |
| 「金额同理」 | 金额胶囊 `onTap` → 同款气泡，行：本会话花费 / 消息条数 / 累计·输入·输出 tokens | **FACT**：气泡显示 `$0.0499 · 128 · 1621621 · 75253 · 56832`（同上图右） |
| 数据真实性 | 全部取自 `get_session_stats` 原文；`contextWindow` 按需取 `get_state.model.contextWindow`；缺字段显示 `—` | 代码：`chat_page._showStatsBubble` |

## 3. 闸门

- `dart analyze` → **No issues found!**（注：批中曾出现一次瞬时 `6 issues`，重跑为 0；已按门槛复核）
- `tools/run-logic-tests.ps1` → 见 §5 审计报告（本批未重跑，登记为待办）
- pipoc 已构建并覆盖 `releases/`；**pipog 未构建**（待办）

## 4. 未完成

- pipog v1.1.25 构建 + 装机；手机侧验证。
- 第 3~5 遍逐按钮核对（输入区 / rail+会话栏 / 引擎栏+引擎页+设置页+MCP 页）。
- 全 22 套方案的审计结果汇总（见 §5）。

## 5. 全方案审计（自动化，进行中）

脚本：`_scratch/scheme-audit-2026-10-08/sweep.py`（用 `uiautomator dump` 按文本定位元素，**不猜坐标**；
每套方案 5 个检查点：① 表头一行化 ② 上下文气泡 ③ 金额气泡 ④ 引擎页可滚到底 ⑤ 设置页可达），
输出 `report.tsv` + 每套方案的 3 张截图（chat/engine/settings）。跑完后按该表逐套修复。
