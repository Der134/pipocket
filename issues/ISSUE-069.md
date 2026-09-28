# ISSUE-069 横屏键盘弹起时左 rail 下半部被 IME 覆盖（**待拍板是否算缺陷**）

> **状态**：🆕 2026-09-28 phase-82 真机发现，**未修、未定性**。
> **本文只登记现象与机制线索，不给修法结论，也不判 PASS/FAIL** —— 是否算缺陷、要不要修，**待产品/Lead 拍板**。
> **发现场次**：phase-82（`_scratch/ph2_report.md` §①P2 尾注「附带观察」）+ 独立验证复现
> （`_scratch/ph2_verify.md` §7.4：「我复跑时同样看到（`v_ime_l.png`），**现象为真**……是否该修属设计决策，**未判**」）。

## 1. 现象

手机**横屏**（`user_rotation=1`，`cur=3168×1440` = **792dp 宽** ⇒ 走宽屏 rail 形态而非底部 NavigationBar），
在聊天页聚焦输入框、软键盘弹起（`mInputShown=true`、`mImeWindowVis=3`）后：

- IME 键盘顶边 = **y=577**（`InsetsSource type=ime frame=[0,577][3168,1440]`，全屏宽）。
- 左 rail 四个导航项里：
  - **「引擎」`[232,388][312,564]`** —— 底边 564 ≤ 577，**仍在键盘之上可见**；
  - **「会话」`[232,588][312,764]`、「聊天」`[232,788][312,964]`、「设置」`[232,988][312,1164]`**
    —— 三项**整体落在 IME 区内**（「会话」顶边 588 只比键盘顶边 577 低 11px）。
- **像素级复核**（`_scratch/ph2v/v_ime_l.png`，3168×1440 原图，本轮亲自看图）：键盘底色自 y≈577 起
  **铺满整屏宽度**（含 rail 所在的左侧 x≈100–240px 区域），rail 下半部（会话/聊天/设置）被键盘**视觉覆盖**；
  截图里 rail 只剩 π logo 与「引擎」图标可见。
- 即：**键盘态下 rail 的后三个导航入口不可见（且其区域被判给键盘绘制）**。

> 说明：三项导航项在语义树里 `clickable=true`、bounds 正常（`_scratch/ph2v/v_ime_l.xml`）——
> 现象是**显示被覆盖**，不是「节点消失/UI 崩」（后者是 phase-82 过程坑 §⑤.2 的另一个话题）。

## 2. 机制线索（**只写线索，不据此定性**）

1. **全局 IME 缩放是关的**：`pipocket/app/lib/main.dart:187` `resizeToAvoidBottomInset: false`
   （注释原文：`ColorOS 横屏不触发 Scaffold 的 IME 缩放（实测输入区被键盘盖住）：关闭全局缩放，由聊天页底部自己消费 viewInsets`）。
   因此键盘弹起时 **App 窗口不被 resize**（报告 §⑤.2 实测 `app=3168×1440` 未变），键盘只是画在上面。
2. **聊天页自己消费 `viewInsets`**：`chat_page.dart:1278-1282` 的 `AnimatedPadding`
   （`padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom)`）把统计条 + 输入区整体上移
   ⇒ 输入框 `[624,369][2928,529]` 恰好停在键盘上方（余量 48px=12dp）。**这是 ISSUE-036 判 PASS 的那条路径。**
3. **rail 不消费 `viewInsets`**：`PiRail` 是 `app/lib/ui/nav.dart:41-61` 的
   `Container(width: 76/56)` + `Column`（logo → 四个 `_RailItem` → `Spacer` → 版本号），
   内部**没有任何 `MediaQuery.viewInsets` 消费**；全仓 `viewInsets` 只出现在
   `chat_page.dart:1207`、`chat_page.dart:1282`、`ui/providers_page.dart:302`、`ui/primitives.dart:662`。
   ⇒ rail 自身不随键盘上移，其下半部留在键盘带内。
4. 因此「输入框不越界」与「rail 下半部被覆盖」**是同一套设计的两个面**：只有消费 `viewInsets` 的子树会让位。
   **本条到此为止 —— 是否应当让 rail 也让位（或反之维持现状）属产品判断，本文不给结论。**

## 3. 待拍板（**明确未决**）

需要产品/Lead 判断的问题（本文不做选择）：

- 键盘态下用户的**主路径是输入框**（rail 覆盖是否可接受）——如果键盘态下不需要切页，可能**不构成缺陷**；
- 若认为键盘态下仍需一键切「会话/聊天/设置」（例如想中途离开当前会话），则需列入修复；
- 与 **ISSUE-036 的验收口径**不要混：ISSUE-036 判的是**输入框/底边 inset**（已 PASS），
  本现象是同一轮取证里的**附带观察**，属独立事项。

## 4. 证据

| 证据 | 内容 |
|---|---|
| `_scratch/ph2_report.md` §①P2 行尾注 | runner 原始记录：`⚠️ 附带观察：横屏键盘弹起时左 rail 下半部（会话/聊天/设置）被 IME 覆盖（semantics 报告 设置 [232,988][312,1164] 落在 IME 区内），与本项判据（输入框/底边 inset）无关，另行记录` |
| `_scratch/ph2_verify.md` §7.4 | 独立验证复跑确认现象为真（`v_ime_l.png`），**未判是否该修** |
| `_scratch/ph2v/v_ime_l.xml` | `rotation="1"`；rail 节点 bounds：`引擎 [232,388][312,564]`、`会话 [232,588][312,764]`、`聊天 [232,788][312,964]`、`设置 [232,988][312,1164]` |
| `_scratch/ph2v/v_ime_l.png` | 像素级复核：键盘自 y≈577 起铺满全宽，rail 下部被覆盖（sha256 `8d5c931f…c182ea`，3168×1440） |
| `_scratch/ph2/p2_04_land_ime.xml`、`p2_05_land_ime.png`、`p2_dumpsys_window_displays.txt` | 第一次取证：IME `InsetsSource id=3 type=ime frame=[0,577][3168,1440]`、`mInputShown=true`、`mImeWindowVis=3`；输入框 `[624,369][2928,529]` |
| 代码点 | `pipocket/app/lib/main.dart:185-187`、`pipocket/app/lib/chat_page.dart:1276-1282`、`pipocket/app/lib/ui/nav.dart:41-61` |

## 5. 未验证 / 边界（如实）

- **只验了手机横屏 792dp + ColorOS 默认输入法**：平板（854/1280dp）、自由窗口均**没有**本现象的证据；
  不同 IME 的键盘高度不同，覆盖范围会随之变化。
- **竖屏形态的同类现象：只有过程观察，未按本 issue 判据取证**。phase-83 过程记录（`_scratch/ph3_report.md` §⑤.3）写：
  「竖屏软键盘会盖住底部 Tab：键盘弹起时 Tab 栏下移到 `[0,2908][…]` 且被键盘覆盖，此时 tap 任何 Tab 都会点到键盘上」。
  ⇒ 迹象表明「键盘覆盖导航」**不是横屏专属**，但那是取证途中顺手记录、**没有**几何 + 像素级取证
  （也没采样 IME `InsetsSource` 顶边），**不能当成本 issue 的竖屏证据**，只能作为「待拍板范围可能要扩到竖屏」的线索。
- **未做点击穿透测试**：没有验证「键盘态下点 rail 原坐标」到底是键盘吃掉还是 rail 仍收到事件（只证明了绘制被覆盖 + 语义节点仍在）。
- **无用户报告**：目前只有取证观察，没有真实用户诉求；这也是本文主张「待拍板」而非直接开修的原因。
- 与本现象同轮取证但**互不相同**的两件事（避免混淆）：ISSUE-036 的输入框 inset = **PASS**；
  ISSUE-068 的默认模型 410 = **另一独立缺陷**。

## 6. 关联

- ISSUE-036（横屏/自由窗口 inset 验收；其 checkbox 已由本轮补证勾选，见 `_scratch/ph3_docpatch.md`）
- ISSUE-042（窄屏 <700dp 走底部 NavigationBar；792dp 横屏不在该路径）
- `_scratch/ph2_report.md` §⑤.2（键盘弹起时 Flutter 语义节点大幅减少 ≠ UI 崩）
- `_scratch/ph3_report.md` §⑤.3（phase-83 过程记录：竖屏键盘盖住底部 Tab —— 仅线索，见 §5）
