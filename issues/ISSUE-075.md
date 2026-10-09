# ISSUE-075 引擎运行中单击会话行**无反应且无任何提示**（静默 no-op）—— 会话切换的「无异常即成功」缺口

> **状态**：✅ **已修 + 真机 PASS（2026-09-29 phase-86，平板 Xiaomi Pad 7S Pro；版本归属两口径见文末「phase-86」节）**；同轮**更正了本 issue 的原归因**（原「dump 字节数不变 ⇒ 静默 no-op」判据**测不到高亮移动**，见文末「phase-86」节）。
> **状态（历史，保留原文，勿据以判当前）**：⚠️ **未修**（登记类 issue，2026-09-28/29 平板真机两次独立观测）：
> **v1.1.6/118**（task-16，`_scratch/tb81/evidence5/TASK16_REPORT.md` B-3c）与 **v1.1.7/119**（task-20，`K3_RETRY_AND_BC_REPORT.md` (b)）都复现。
> **落盘**：phase-84 收口会话（task-20）。
> （下文「现象 / 复现步骤 / 代码线索 / 未验证 / 建议修法」为 phase-84 原始记录，**一字不删**；结论以文末 phase-86 节为准。）

## 现象

**引擎在运行、且具备切换条件时，单击会话列表里的会话行完全无反应**：页面停在列表、内容零变化、**连一条 snackbar 都没有**
（既没有成功反馈，也**没有** `切换失败：引擎未运行` 这类失败提示）。

**第一次观测（v1.1.6/118，task-16 B-3c）**：为排除「先前取消造成 abort 泄漏」而 `am force-stop` 重开、想重开 filler 会话再压一次，
连试 2 次点击该行（行中心 `1163,572`、标题区 `400,572`）——dump 字节数**恒为 9030 不变**（`b3c_opened2.xml`、`b3c_opened3.xml`）。
**当时 tb-dev 曾把它误归因成「引擎可能没运行」**——该归因**已被后续核对推翻**（见下）。

**第二次观测（v1.1.7/119，task-20 (b)）—— 判据齐备**：

- 前置：**引擎运行中**（`pidof pi = 16866`）；当前是**草稿会话**（新建、未发消息），列表里是**用户会话**（非当前）⇒ **具备「可切换」条件**；
- 操作：点用户会话行（`1163,572`），**tap 后立刻连抓 3 次 dump**（约 +1s/+2s/+3s）；
- 结果：`b_click_1.xml` / `b_click_2.xml` / `b_click_3.xml` **字节数完全相同（8426）**、**仍停在会话列表**；
  `b_click_after.xml` 同样 8426。
- **命中确认（本次落盘时复核 dump）**：该坐标落在会话行节点内——`content-desc="say a few phrases of greetings in 100 languages in world&#10;09-27 · 13 条 · $0.04"`，
  bounds `[245,492][2081,657]` ⇒ **tap 确实落在用户会话行上**（不是点到空白/其它控件）；
- **无 snackbar**：三次 dump 中都没有 `切换失败：…` 或任何其它提示文案。

⇒ 按判据（**引擎运行中 + 具备切换条件 + 点行无反应 + 无任何提示**）⇒ **确认缺陷**（第一轮的「引擎没运行」归因作废）。

> **⚠️ 归因更正（2026-09-29 phase-86，原文保留在上行）**：上行的**判据本身**（点击前后 dump 字节数完全相同）**测不到
> 「当前会话」高亮是否移动** —— 该标记是**纯颜色高亮 + 左侧 accent 边**（`app/lib/ui/sessions_page.dart:256-283` 的 `active`），
> **uiautomator 的 dump 看不到颜色变化** ⇒ 「确认缺陷」的**归因不成立**（更正是对判据的，不是对现象的：
> 「点了没反应」的体感为真，缺口是**成功后无文字反馈、也不跳页**）。详见文末「phase-86」节。

## 复现步骤（平板）

1. 启动引擎（引擎页「启动引擎」→ `pidof pi` 非空）；
2. 进聊天页点「新会话」（得到**草稿会话**，当前会话 ≠ 列表里的历史会话）；
3. 进会话页，**单击**列表中的历史会话行（非长按）；
4. 观察：页面不切换、无 snackbar、dump 与点击前逐字节相同（等价判据：`FileHash`/字节数不变）。

## 代码线索（需自行判断，未逐条证实）

- 行点击接线：`app/lib/ui/sessions_page.dart:269` `onTap: () => _continue(s)`；`:270` `onLongPress: () => _showMenu(s)`。
- **静默返回点 1（明确存在）**：`_continue()`（`sessions_page.dart:366-375`）**第一条语句**就是
  `if (file == _sess.currentSessionFile) return;`（`:368`）——**同会话点击直接 return，无任何提示**（设计意图可理解，但用户无法区分「点了当前会话」与「点了别的会话却没反应」）。
- **静默返回点 2（更可疑，与「无异常」有关）**：`SessionManager.switchSession()`（`app/lib/session_manager.dart:123-128`）
  `await _svc.rpc({'type':'switch_session', 'sessionPath': path}, timeout: 20s)` 之后**没有检查 `r['success']`**；
  而 `EngineService.rpc()`（`app/lib/engine_service.dart:476-488`）对**任何** `type == 'response'` 帧都直接 `complete(obj)`
  （`engine_service.dart:438-440`），**不因 `success:false` 抛异常** ⇒ 若 pi 回 `success:false`，则
  `switchSession` 正常返回 → `_syncSessionFile()` → `sessionChanged.value++` → `_reload()`（`sessions_page.dart:371`）
  ⇒ **不抛异常、不 toast、页面看起来没变** = 与观测到的静默 no-op 完全一致。
- 失败路径**有**提示（说明「没提示」本身就是异常信号）：`catch (e) { _toast('切换失败：$e'); }`（`sessions_page.dart:373`）、
  引擎未运行时 `rpc` 会抛 `RpcException('引擎未运行')`（`engine_service.dart:478`）——若走到这两条，界面上会出现文案。
- 对照实现（会检查成功位）：`chat_page.dart:667` `if (r['success'] != true && mounted) {…}`、`chat_page.dart:1124` `if (r['success'] == false) {…}`
  ⇒ **会话切换这条链路是唯一不做成功位校验的调用之一**（同文件另有 `newSession()` `session_manager.dart:131-136`，同样未校验）。

## 未验证（如实）

- `[未验证]` **具体走了哪条静默路径**：可能是 ① `:368` 同会话守卫、② pi 回 `success:false`（无异常）、③ tap 未触发 `InkWell`、
  ④ 其它。本地无法区分（需要 `switch_session` 的原始响应帧）。
- `[未验证]` **是否与「草稿会话（当前会话无文件）」有关**：草稿态下 `currentSessionFile` 的取值（null / 空串 / 已materialize 的路径）未取证；
  若为 null，则 `:368` 守卫**不会**触发，指向静默返回点 2。
- `[未验证]` **长按菜单里的「继续此会话」是否同样静默失败**（走的是同一个 `_continue()`，`sessions_page.dart:406-407`）——未单独实测。
- `[未验证]` **是否与 `switch_session` 本身在 pi 侧失败有关**（例如目标会话与当前 runtime 冲突）——需要引擎侧原始响应。
- `[未验证]` **v1.1.7/119 的复现率**：本轮只做了一次 3-dump 序列（3 次判定一致），未做多次重复计数。

## 建议修法（未实施，供判断）

> **phase-86 处置**：第 **1**、**2** 条**已实施**（同会话不再静默、`switchSession`/`newSession` 校验成功位）；
> 并按第 **3** 条的取向（「避免『点了没反应』这类不可诊断体感」）在**成功**路径也补了一条 toast。三条原文保留。

1. `_continue()` 在**任何**提前返回路径上都给用户明确反馈（例如「已是当前会话」提示，或至少不掉链子）；
2. `switchSession()` **校验 `r['success']`**，失败时抛出/返回错误 → 由调用方 `_toast` 提示（与 `chat_page.dart:667` 的既有口径一致）；
3. 若确有「静默无操作」的合法场景，也应有轻量 toast/日志，避免「点了没反应」这一类不可诊断体感。

## 关联

- 首次观测：`_scratch/tb81/evidence5/TASK16_REPORT.md` B-3c（当时误归因「引擎没运行」；`b3c_opened2/3.xml`）
- 判据齐备的复现：`_scratch/tb81/evidence5/K3_RETRY_AND_BC_REPORT.md` (b)（`pidof pi=16866`；`b_click_1..3.xml`、`b_click_after.xml`）
- 代码：`app/lib/ui/sessions_page.dart:269/270/366-375`（`_continue` 静默守卫与 toast 路径）、
  `app/lib/session_manager.dart:123-136`、`app/lib/engine_service.dart:438-440/476-488`、
  对照：`app/lib/chat_page.dart:667/1124`
- 同族（「无异常⇒视为成功/无提示」）：**ISSUE-071**（`rpc` 层的错误映射缺口）、**ISSUE-073**（日志层无痕）

---

## phase-86（2026-09-29）：已修 + 真机 PASS，**并更正原归因**

### 归因更正（重要，先读这一节）

- **原判据（原文保留在上文「现象」节）**：「点击前后 dump 字节数完全相同 ⇒ 静默 no-op」。
- **为什么不成立**：会话列表的「当前会话」标记是**纯颜色高亮 + 左侧 accent 边**
  （`app/lib/ui/sessions_page.dart:256-283` 的 `active`，暖色主题下另有 `t.accent` 的 3px 左边框）；
  **uiautomator 的 dump 看不到颜色变化** ⇒ 原判据**测不到高亮是否移动**，
  因此原「**确认缺陷**」的**归因**不成立（观测记录与原文一字未删，见上文）。
- **真实缺口**（更正后的定性）：**成功后既无文字反馈、也不跳转到聊天页** ⇒ 用户体感仍是「点了没反应」。
  本轮补了**成功 toast**；**刻意不跳页**（是否跳页属产品决策，未擅自改变导航语义）。

### 修法（代码）

- `app/lib/session_manager.dart:20-36` 新增 `_rpcSucceeded` / `_ensureRpcOk`（口径：`r['success'] != true` 即失败）；
  `:144-150` `switchSession` **在同步会话文件之前**校验 `r['success'] != true` 即抛 `RpcException`；
  `:153-159` `newSession` **同口径**（= 上文「建议修法」第 2 条 + 第 3 条点名的 `newSession()` 同族缺口）。
- `app/lib/ui/sessions_page.dart:366-380` `_continue()`：同会话守卫改为 `_toast('已是当前会话')` 再返回
  （原先 `:368` 直接静默 `return`）；成功路径补 `_toast('已切换到：$title')`（`:381`）。

### 真机验证（平板 Xiaomi Pad 7S Pro `02888C1205441540`）

> ⚠️ **版本归属（两种口径并列，本文件未独立复核装机记录）**：代码注释口径 = **v1.1.9**
> （`app/lib/ui/sessions_page.dart:378`：「ISSUE-075 真机补充（**v1.1.9**）」）；交付口径 = **v1.1.10/122**
> （同 phase 的中间产物 → 交付版，二者在 `sessions_page.dart` / `session_manager.dart` 上代码相同）。
> 与 ISSUE-069 的「观测版本 v1.1.9/121 / 交付版 v1.1.10/122」属**同型**区分。

| 判据 | 结果 | 结论 |
|---|---|---|
| 同会话点击 | toast **`已是当前会话`**（此前**完全静默**） | **PASS** |
| 草稿会话下点历史会话行 | **切换真的成功**（切到聊天页后显示该会话 `13 条 · $0.04`），且新增 toast **`已切换到：say a few phrases of greetings in 100 languages in world`** | **PASS** |

### 行为改变（如实登记，均为「失败可见化」，非功能扩张）

1. `renameSession()` 内部两次调用 `switchSession`，现在**失败会抛错** → `_rename` 的 `catch` 会 toast「重命名失败」
   （**原先会静默改错会话却提示成功** —— 这是被本次修正顺带堵上的真实风险）。
2. `enterWorkspace()` **机制 1** 现在能感知 `success:false` → **落回机制 2 重启引擎**
   （原先静默返回「未重命名 / 未重启引擎」的成功文案）。
   与 `session_manager.dart:244` 注释里「**机制 1 不可用时（切不过去）→ 机制 2**」的既有设计意图**一致** ⇒ 属**修正**，非回归。

### 未修（如实登记，同族缺口仍在）

- `forkFrom` / `cloneSession` / `exportHtml` / `renameSession` 内 `set_session_name` / `renameCurrent`
  **仍不校验 `success`**（本次只覆盖 `switchSession` / `newSession` / `_continue`）。

### 未验证（如实）

- `[未验证]` **第三类静默路径**（tap 未命中 `InkWell` / pi 侧运行时冲突）—— 本轮未取得原始响应帧，未能逐一排除。
- `[未验证]` **widget 级测试**（本机 `flutter test` 起不来）；现为**源码契约断言**
  （变异验证 2 处实测 FAIL 后已还原）。
- `[未验证]` 同会话 toast 与「长按菜单 → 继续此会话」（`sessions_page.dart:395` 菜单项 → `:417` 调 `_continue`）的路径一致性未单独实测。

---

## 11. A5 收尾：同族五处已修（2026-10-10，v1.2.7 / 196，代码 HEAD `309a4a8`）

§「未修（同族缺口仍在）」列的五处**全部补齐**（外加把 `forkPoints` 一并纳入 —— 它属同一类「把失败说成没有」）：

| 方法 | RPC type 校验 | 原坏行为（已消） |
|---|---|---|
| `exportHtml` | `export_html` | 失败仍返回路径 ⇒ 弹「已导出」而文件不存在 |
| `forkPoints` | `get_fork_messages` | 失败返回空表 ⇒ UI 说「没有可分叉的用户消息」 |
| `forkFrom` | `fork` | 失败仍弹「已分叉到新会话」 |
| `cloneSession` | `clone` | 失败仍弹「已克隆为新会话」 |
| `renameCurrent` | `set_session_name` | 空名回 `success:false` ⇒ 弹「已重命名」而名字没变 |

- **实现口径**：统一走既有 `_ensureRpcOk(r, <type>)`；**先校验、后副作用**（`_syncSessionFile()` / `sessionChanged++` 在校验之后）；
- **可见性**：五个方法的调用点（`sessions_page.dart` / `chat_page.dart` / `ui/engine_page.dart`）**本来就有** `catch` + `_toast`/`showSnackBar` ⇒ 抛异常即用户可见，未改 UI；
- **测试**：`app/test/logic/rpc_result_guard_test.dart` 新增 **19 条**契约断言（五方法的存在性/顺序 + 四个调用点 toast 文本存在性）；全量 **30/30 文件**绿；
- **真机（FACT）**：停引擎后「克隆」⇒ **「克隆失败：引擎未运行」**、「导出 HTML」⇒ **「导出失败：引擎未运行」**（原为假成功）；
  证据 `_scratch/a5-verify-2026-10-10/`（截图 3 张 + dump），验证后引擎已恢复运行。

**仍未修 / 未验证（如实）**：① 回执里 `cancelled: true` 仍不区分（`success:true`+`cancelled:true` 视为成功）；
② 「引擎运行中 pi 回 `success:false`」的真机样本未构造（本机验的是「引擎未运行」路径）⇒ 该分支由契约断言覆盖。
