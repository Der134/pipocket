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

## 3.1 取证要求（已派 `ph-runner`；**本节不下结论、不判 PASS/FAIL**）

> 目的：把「算不算缺陷」的判断建立在**可复核的量化证据**上。本节只列**要什么证据**，
> **不预设**「是缺陷/不是缺陷」，也不替代 §3 的待拍板。
> **取证归属**：已派给 **`ph-runner`**；证据**全部落 `_scratch/ph-takeover/`**（建议命名 `rail_ime_*.xml` / `rail_ime_*.png` / `rail_ime_geom.txt`）。
> 手机侧已由本会话接管（`chat_page.dart` 归本会话，但**代码只由 tb-fix 改**）。

### 需要的三项量化证据（缺一不可）

1. **rail 可视区坐标**
   - 键盘**弹起前后各一次** `uiautomator dump`：逐项给出四个导航项的 **`content-desc` + `bounds` 原文**
     （`引擎` / `会话` / `聊天` / `设置`），以及 rail 容器自身的 bounds；
   - 同时记录 `dumpsys window displays` 的 **`cur=WxH`**（当前显示尺寸）与 `wm density`；
     `wm size` 可记但**不作为**屏宽判据（不随旋转，见 `docs/progress.md` phase-84 环境坑 #3）；
   - 两次 dump 必须**同一朝向**（如需旋转，转完重新 dump，且先 `rm -f` → `uiautomator dump` → 等 1.2s 再读）。
2. **IME 顶边**
   - `dumpsys window` 里 IME 的 **`InsetsSource type=ime frame=[…]` 原文**（本 issue 现有值是 `[0,577][3168,1440]`）；
     附 `dumpsys input_method` 的 **`mInputShown`**（`mIsInputViewShown` 是滞后标志，**不可**单独判「键盘在屏」）；
   - 若某 ROM 不打印 IME frame，必须给出**替代来源**并写明方法（例如截图逐行像素边缘检测 + 阈值 + 采样列），
     替代值一律标 **`[推断]`**，不得与系统读数混写。
3. **重叠像素 / dp**
   - 对每个导航项给出「**项 bounds ∩ IME frame**」的**矩形交集逐项数值（px）**（有交集=被覆盖，无交集=未覆盖）；
   - 换算 **dp**（除以 density）：给出**重叠高度 dp** 与「键盘顶边之上的 rail 可视高度 dp」；
   - **像素级佐证**：同尺寸截图 + 逐行扫描（键盘底色自哪一行起铺满整屏宽、在 rail 所在的 x 范围内覆盖了多少行），
     给出截图 **sha256** 与图幅（如 `3168×1440`）。

### 方法学附加要求（便于复核）

- **键盘态 / 无键盘态成对取证**（可比性）；两态都要 `mInputShown` 与 IME frame。
- 若要把范围扩到**竖屏底部 Tab**（本 issue §5 只记为线索），请用**同一口径**一并取证；否则明确写「本轮未取」。
- **加分项（非三项之一）**：点击穿透——键盘态下点 rail 原坐标，dump 是否发生页面切换（记录点击前后 dump 与是否切换）；
  仅当做了才写结论，未做写「未取证」。

### 明确不做的（避免越权）

- 本节**不判** PASS/FAIL、**不判**算不算缺陷、**不给修法**——仍待产品/Lead 拍板（§3）；
- 不把「语义树里 `clickable=true`」当成「用户可点到」（本轮只证明了**绘制被覆盖** + 语义节点仍在）。

## 3.2 量化取证结果（2026-09-29 phase-85；**仍不下结论、不判 PASS/FAIL**）

> 来源：ph-runner `task-28` → `_scratch/ph-takeover/ISSUE-069-evidence.md` + `REPORT.md` §6
> （设备 OPPO PMA110，1440×3168 @640dpi ⇒ **4 px = 1 dp**；**取证基线为手机 v1.1.6/118**）。
> 本节只落**数据**；是否算缺陷、要不要修**仍待 Lead/产品拍板**（§3）。

| 项 | 数值/原文 |
|---|---|
| **rail 可视区** | 竖屏 rail 背景可见 **y=160..576**（**417 px = 104 dp**）；y≥577 起被键盘像素截断（`#F0EEE6` → `#383939/#2C2D2E`） |
| **IME 顶边** | `dumpsys window windows` 原文：`Window{… InputMethod}` `frame=[0,160][3168,1440]`、`mGivenContentInsets=[0,417][0,0]` ⇒ 不透明键盘顶边 **y = 160+417 = 577**；像素级 8 列（x=20/120/260/400/800/1584/2400/3000）首暗行**全为 577** |
| **重叠像素 / dp** | 「引擎」`[232,388][312,564]` 重叠 **0 px**（完全可见）；「会话」`[232,588][312,764]` **176 px = 44 dp**；「聊天」`[232,788][312,964]` **176 px = 44 dp**；「设置」`[232,988][312,1164]` **176 px = 44 dp**；**合计 528 px = 132 dp**，占导航栈 y=388..1164（776 px = 194 dp）的 **68.0%** |
| **rail 是否移动** | 键盘弹起前后两次 uiautomator 的 rail 四项 bounds **完全相同**（`dump-05-land-chat.xml` vs `dump-06-land-ime.xml`）⇒ rail 未上移 |
| **对照（同一时刻）** | 内容区 **自适应正常**：EditText `[624,1136][2928,1296]` → `[624,369][2928,529]`（底边 529 = 577−48）；底部 y=1343..1440 全为键盘底色、y=1400 中央 `#B7B7B8` 为手势条，**无游离白/黑条** |
| **App 窗口** | `frame=[0,0][3168,1440]`、`mGivenContentInsets=[0,0][0,0]` ⇒ 系统未裁剪窗口，App 自行按 `viewInsets` 布局 |

**口径（再次强调）**：以上全部为**量化事实**；**本 issue 仍未定性**（§3 的待拍板问题一条未答），
也**不给出修法**。证据文件：`_scratch/ph-takeover/06-land-ime.png`、`raw-windows-ime.txt`、
`dump-05-land-chat.xml`、`dump-06-land-ime.xml`、`ISSUE-069-evidence.md`。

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
