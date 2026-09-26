# ISSUE-060 compact 的"效果"在 App 里看不见：回执无 tokens 差值 + 上下文占比几乎不降 + 占比段短暂消失

> 起因：2026-09-25 phase-64 平板跑 O4 在线回归（`docs/acceptance.md` O4 行）。
> compact 的 RPC 链路本身是通的（对话框 → 回执 → 计费一次 → 压缩后历史仍在），
> 但**三条可观测性缺陷**让人无法判断"这次压缩到底省了多少"。零 token 原则下，
> 用户为一次压缩付了钱却看不到收益，等于没有反馈。

## 【做什么】

1. **回执没有 tokens 差值** —— `chat_page.dart:950-956` 读 `data.tokensBefore` / `data.estimatedTokensAfter`
   拼「压缩完成：X → ~Y tokens」；实测 0.87.1 的 `compact` 响应里这两个字段**都没有**，
   于是永远只弹兜底文案「压缩完成」（真机抓到的就是这条）。
   修法（不依赖 pi 返字段）：App 在发起压缩前用 `get_session_stats` 取一次 `contextUsage`，
   压缩完成后再取一次，自己算差值写进回执 —— 数据源与用量条完全一致，不需要新 RPC。
2. **上下文占比几乎不降，无法证明压缩有效** —— 实测同一会话连压两次：
   `3.05% → 2.95%`，第二次后回到 `2.97%`。要么 pi 的 compact 在这个量级（25 条 / 约 3.8k tokens）
   上近似空转，要么 `contextUsage.percent` 算的是整条 transcript 而不是压缩后的活动窗口。
   需要一次**有量级的**复测（比如 150+ 条长输出）才能定性；先按"未证实有效"记着，别写进卖点。
3. **压缩后"上下文 X%"整段消失一小会儿** —— 实测压缩刚结束时用量条变成
   `本会话 $0.0337 · 23 条`（少了上下文段），下一次 `_refreshStats()` 才恢复。
   根因是 `get_session_stats` 在那一刻不返 `contextUsage`，而 `chat_page.dart:394` 是
   `if (pct != null)` 直接不渲染。修法：拿不到时显示上一次的值或 `上下文 —`，别整段消失
   （用量条宽度跳动 + 信息缺失，比显示占位更糟）。

## 【验收标准】

- [~] 压缩回执出现具体数字：修法落地为纯函数 `app/lib/compact_receipt.dart` + 7 断言单测
      （三档降级全覆盖）；**真机"`压缩完成：~1626 → ~1626 tokens`"证据已撤回**（见下）。
- [x] **修正（ISSUE-061）**：真机小会话那条回执是**假成功**——pi 实际返回
      `success=false "Nothing to compact (session too small)"`（1ms、零模型调用），
      旧代码不检查 `success` 才显示成"压缩完成"。已在 phase-67 修：失败显示真实原因，
      小会话给「会话太小，无需压缩（未调用模型）」。**真正的端到端成功回执仍待复测**
      （被 opencode-go 摘要请求 stall 阻塞，见 ISSUE-061）。
- [x] ~~一次有量级的复测能观察到明显下降~~ → **2026-09-26 phase-74 已实证有效**：
      21.6k tokens 会话在健康 provider 上 compact 成功（~15s），同会话上下文占比
      **8% → 1%**（≈ −87%），会话可继续对话。此前"不具备可证效果"的结论是
      **provider stall + keepRecentTokens 默认 20k（保留过多）** 叠加造成的假象，
      详见下方「#3 收益实证」。
- [x] 压缩前后用量条三段不整段消失：真机抓到 `上下文 — · 本会话 $0.0307 · 17 条`
      （压缩后 `get_session_stats` 长时间不返 `contextUsage`），占位渲染按预期工作。
- [x] `flutter analyze` 零告警、`run-logic-tests.ps1` **13/13** 全绿。

## 【#2 复测结论】（2026-09-25，deepseek-v4.1-flash / opencode-go，小米平板）

| 会话规模 | 操作 | 结果 |
|---|---|---|
| 3 条 / 0.16%（~1.6k tokens） | compact | **1ms 返回 `Nothing to compact (session too small)`、零模型调用**（旧代码显示成假回执 `~1626 → ~1626`，见 ISSUE-061） |
| 17 条 / 2.97%（~29.7k tokens） | compact | 约 5–8 分钟后计费 +$0.0020；任务跨过了 App 旧 180s 超时；完成后 `contextUsage` 消失（显示 `上下文 —`），后续加一轮新消息才恢复为 2.83%（相对 2.97% 仅 −0.14pp，且含新消息增量） |
| 13 条 / 2.01%（~20k tokens） | compact ×3（含 qwen3.8-flash 对照） | **>10 分钟无响应、未计费、上下文不变**（pi 0% CPU，疑似摘要调用挂起）→ 根因见 **ISSUE-061**：provider 侧摘要请求 stall，pi 最坏要 ~20 分钟才报错 |

**结论**：compact 的链路是通的（计费发生、压缩后摘要保住历史——见 acceptance O4），
但**耗时不稳定且随会话规模显著恶化**（20k tokens 上 >10 分钟无响应），
`contextUsage.tokens` 也**几乎不降**（小会话实测零收益）。以"省钱/腾上下文"为使用预期是不可靠的；
本 issue 至此不再把它当卖点，后续若要继续排查，建议换供应商/模型做对照（属 pi 侧行为）。

## 【#3 收益实证】（2026-09-26 phase-74，小米平板，opencode-go）

前置：ISSUE-062 复验通过后 `compaction.keepRecentTokens=8000`（默认 20000），
`httpIdleTimeoutMs=30000`；用 bash filler 造出 5 条 / 8%（≈21151 tokens）会话。

| 操作 | 结果 |
|---|---|
| compact（deepseek-v4.1-flash） | ✅ ~8s，「压缩完成（压缩前 ~21151 tokens，压缩后统计暂不可用）」 |
| compact（qwen3.8-flash / kimi-k2.6 交叉） | ✅ ~15s / ~15s（~20378 / ~21592 tokens），见 ISSUE-061 phase-74 |
| 压缩后发一条小消息触发统计恢复 | ✅ 正常答复；用量条 **8% → 1%**（同一模型窗口） |

**结论**：compact 在健康 provider + 合理 `keepRecentTokens` 下**确实省上下文且可观测**
（约 -87%）。#2 表中"2.97% → 2.83% 几乎不降"是 keepRecent=20k 的预期结果（21k 会话的
可压缩部分本来就少）+ 统计恢复时机问题，不作为"无效"依据。#1 的回执/占位/超时修复全部
真机生效；「压缩后统计暂不可用 → 下一回合恢复」符合 pi 行为（ISSUE-061 证据 B）。

## 【#1 附带修复：App 侧超时】

真机发现 ~30k tokens 的 compact 要数分钟，旧 `timeout: 180s` 会在 pi 实际已成功并计费之后
才超时报错（回执永远看不到）。已改为 `Duration(minutes: 10)` 并加注释（`chat_page.dart`）。

## 【被什么阻塞】

无。#2 复测（2026-09-25）与 #3 收益实证（2026-09-26 phase-74）均已完成。

## 影响面

`app/lib/chat_page.dart` 的 `_refreshStats()`（改返回 `int?` + `上下文 —` 占位）与 compact 分支
（前后各取一次统计算差值 + 超时 180s→10min）；新增纯函数 `app/lib/compact_receipt.dart`
与 `app/test/logic/compact_receipt_test.dart`。不动引擎、不动 RPC 面、不引入新依赖。
