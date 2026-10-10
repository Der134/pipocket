# ISSUE-072 聊天页统计条是独立的 SharedPreferences 读方（失败后显旧 `✓`；成功后也不刷新）—— F3

> **状态**：✅ **已修并真机复验 PASS（2026-09-29，v1.1.8/120 平板）**。补丁由 tb-fix（task-25）落地到 `app/lib/chat_page.dart`；
> 平板侧 tb-dev（task-26 B）在 v1.1.8/120 上逐条复验通过（详见下文「已落地 + 已复验」）。
> **归属变更**：手机侧已由本会话接管（`chat_page.dart` 归本会话，代码只由 tb-fix 改）。
> **可见面**：**仅平板/宽屏**（手机竖屏主动隐藏该文本，见下）。
> **发现**：2026-09-28 平板真机（v1.1.6/118）；**落盘**：phase-84 会话；**修复复验**：phase-85（v1.1.8/120）。

## 现象（真机逐字，`_scratch/tb81/evidence2/`）

| 时点 | 引擎页 hero | 聊天页统计条 |
|---|---|---|
| 自检**失败**后（`f12_chat_statsbar_after_fail.xml`） | `自检失败：请求失败。（原始错误：Connection error.）` | **`上次自检 2.8s ✓`** ← 旧成功串仍在 |
| 自检**成功**后（新值 1.9s，`f21_chat_statsbar_after_success.xml`） | `上次自检 1.9s ✓` | **仍为 `上次自检 2.8s ✓`** ← 连成功后也不更新 |

⇒ **两处都错**：
1. 失败态下仍显示旧成功串 —— **ISSUE-070（F1）未覆盖这个读方**（F1 修的是全局 notifier 的覆盖，这里是**绕过 notifier 的独立 SP 读方**）；
2. 成功后该读方**停留在旧值 2.8s** 不刷新 ⇒ **比 F1 更广：连正常更新路径都是断的**。

来源：`_scratch/tb81/evidence2/TASK6_REPORT.md` §6(a)。

## 根因（代码）

- **读方**：`app/lib/chat_page.dart:592-600` `_loadSelfTestReceipt()` 直接
  `SharedPreferences.getInstance()` → `sp.getDouble('engine.lastSelfTestSec')` → `setState(_selfTestText = '上次自检 Ns ✓')`；
  调用点只有 **initState**（`chat_page.dart:238`）——**一次性读**，之后**从不重读**、也**没有**监听 `engineSelfTestReceipt`。
- **展示面**：`chat_page.dart:1290` `selfTestText: isPhone ? null : _selfTestText`
  ⇒ 手机（`PiDensity.phone`）**主动隐藏**该文本（规格 §5 给费用/条数让位）⇒ **该缺陷只在平板/宽屏可见**。
- **页面常驻**：`ChatPage` 在 `IndexedStack` 内常驻（`app/lib/main.dart:134-142`），宽屏切换 slot2 时 State 由 `GlobalKey` 搬移保留
  （`app/lib/ui/panes.dart:30`）⇒ `initState` 不会再跑，`_selfTestText` 一直是初次读到的旧值。
- **写方（release 可达的）**：只有引擎页 `app/lib/ui/engine_page.dart:265-270`（`if (ok)` 才 `sp.setDouble(...)`）——
  所以「成功写 1.9s → 统计条仍 2.8s」完全可解释。
- **第二个写方在 release 不可达**：`chat_page.dart:570-590` 的 `_selfTest()`（`:586` 写 SP），
  其菜单项被 `if (kDebugMode)` 门控（`chat_page.dart:1412-1413`）⇒ release 包走不到
  （与 phase-81「写入点只有一处」的核查口径一致，`docs/progress.md:1646-1648`）。

## 建议修法（未实施，供 owner 判断）

> **2026-09-29 更新**：本节方向已由 tb-fix 落成**具体补丁 + 编译级验证**，见下文
> 「**修复方案（待应用，属手机会话）**」（补丁 `_scratch/tb81/f3/F3.patch`）。以下原文保留不改。

**让统计条订阅同一共享源**（`engineSelfTestReceipt`）而不是自己读 SP；SP 只保留「持久化初值」职责
（即：`engineSelfTestReceipt` 为 null 时才用 SP 初值，与 `engine_page._loadReceipt()` 现口径一致，
见 ISSUE-070）；
或在页面 `resumed` / Tab 切回时重读 SP（较弱，仍会与 notifier 语义漂移）。
**注意与 ISSUE-070 的一致性**：修完必须同时满足「失败态在统计条也保留」与「成功后统计条跟着刷新」两条判据。

## 未验证

- `[未验证]` **手机横屏（`phoneLandscape`）是否仍隐藏**：`isPhone` 按 `PiDensity.phone` 判定，横屏为 false ⇒ 预期会显示，**未实测**。
- ✅ **统计条在四栏 wide 下的刷新时机**——**已复验（v1.1.8/120，F3 ③）**：同屏三处（聊天统计条 / 引擎面板「已加载」/ 面板按钮）同为 `上次自检 1.7s ✓`。
- ✅ **修法验证判据已在真机跑过**——**v1.1.8/120 全部 PASS**（见下「已落地 + 已复验」）。

## 修复方案（待应用，属手机会话）

> **来源**：tb-fix `task-21` 产出 `_scratch/tb81/f3/F3-fix-spec.md`（18,434 B）+ `_scratch/tb81/f3/F3.patch`（4,397 B / 92 行）。
> **状态**：✅ **已落地 + 已真机复验 PASS（2026-09-29，v1.1.8/120）** —— 下方「已落地 + 已复验」节为最终结果；
> 本节保留**当时的**「待应用」口径与编译级验证记录（历史留档）。
> 补丁生成阶段 `app/lib/chat_page.dart` 属手机侧会话所有权 ⇒ 当时**未改仓库该文件**，只交接方案；
> 该文件后由 tb-fix（task-25）正式落地。

### 现状（file:line）
- `chat_page.dart:137-138` 字段 `String? _selfTestText;`；`:237-239` `initState` 调 `_loadSelfTestReceipt()`；
- **病根** `:592-600`：自己 `SharedPreferences` 读 `engine.lastSelfTestSec` 后 `setState` —— **只读一次、不订阅**任何共享源；
- `:259-273` `dispose` **没有**回执相关解绑；`:1284-1292` 唯一消费点 `selfTestText: isPhone ? null : _selfTestText`（手机档隐藏）；
- 共享设施**本来就有**：`ui/engine_page.dart:28-29` 全局 `engineSelfTestReceipt`（`:92`/`:106` add/remove、`:134-143` F1 守卫、`:259-272` 每次自检写全局）。
- 现象（真机）：失败后统计条仍显旧 `2.8s ✓`（`evidence2/f12_chat_statsbar_after_fail.xml`）；**成功后也不刷新**
  （v1.1.6 `f21_*`；v1.1.7 同屏对照 `evidence5/r_regression_wide_four_col.xml`：统计条 `上次自检 1.9s ✓` vs 引擎面板 `上次自检 5.6s ✓`）。

### 补丁内容（`_scratch/tb81/f3/F3.patch`：1 file changed, **34 insertions(+), 3 deletions(-), 6 hunks**）
1. **import 共享源**（`ui/engine_page.dart`）；无 import 环（全仓只有 `main.dart`/`ui/panes.dart` import `chat_page.dart`；跨页 import 本仓已有先例 `ui/panes.dart:6`）；
2. `initState` **订阅** `engineSelfTestReceipt.addListener(_onEngineSelfTestReceipt)`，`dispose` **解绑**（全局 notifier 长生命周期，必须 remove）；
3. `_loadSelfTestReceipt()` 改为「**进程内已有共享值时直接同步取到**（首帧即显示、不在 initState 里 setState）；否则读 SP 播种，且 **await 之后再查一次** `engineSelfTestReceipt.value == null` 防竞态」——
   **与 `engine_page._loadReceipt()` 的 F1 守卫是同一条规则**（全局有值就不许被 SP 旧值覆盖）；与 phase-81「旋转丢回执」修复互为镜像（spec §3）；
4. 统计条改用 `_selfTestBarText`（**32 字符限长**）：因为 `ui/chat.dart:590` 是 `Row` 里的**裸 `Text`**（无 `Flexible`/`maxLines`/`ellipsis`），
   而 F2a 之后失败回执约 260 字符会横向溢出（同文件 `:580` 的 cost/count 就包了 `Flexible` + `ellipsis`）；
   **完整回执仍在引擎页 hero**，本补丁**未**动 `ui/chat.dart`。

### 编译级验证（私有副本 `F:\workspace\tb81-f3-check`；**只证明「能编译 + 逻辑测试不回归 + 可干净应用」**）
- 流程：整树 robocopy → 基线 analyze 先验 → `git apply --check` **exit=0** → apply **cleanly** → 两条闸门；
- **闸门 A** `dart analyze`（补丁后）原文尾部：`Analyzing app... / No issues found! / analyze exit=0`
- **闸门 B** `pwsh tools\run-logic-tests.ps1`（补丁后）原文尾部：
  `settings_nested_test: 全部通过 / syntax_lexer: 全部通过 / workspace_paths_test: 全部通过 / 逻辑测试：19/19 全部通过 / logic-tests exit=0`
- **对真实仓库**的 `git apply --check F3.patch` 也 **exit=0**（只读校验，**未写入**；`chat_page.dart` sha256 仍为 `85C0314A…`，1620 行 / LF）。
- **未跑 `flutter build`**（按约束）；副本状态是「本补丁 + 手机会话当时在树上的改动」的合成态，非裸基线。

### 交接清单（apply → analyze → 装机 → 断网/联网各一次自检 → 看统计条）
1. 核对基线 `app/lib/chat_page.dart`（sha256 `85C0314A…`、1620 行、**LF**）；若已改动，按 6 个 hunk 手工 rebase（hunk 头见 spec §7）；
2. `git apply _scratch/tb81/f3/F3.patch`（或 `git apply --3way`）；
3. `cd app && dart analyze` → 期望 `No issues found!`；
4. 装机（**版本 bump 由 release 任务统一做**，补丁本身不动版本）；
5. **断网**自检一次（引擎页）→ 失败 → 切聊天页：统计条**不得**再显示旧 `✓`，应显示失败回执前 32 字符；
6. 恢复网络自检一次 → 成功 → 切回聊天页：统计条应变为**与 hero 逐字相同**的新 `Ns ✓`；
7. 附带判据：四栏同屏对照（统计条秒数 == 引擎面板秒数）、横竖旋转来回（phase-81 不回归）、手机档仍隐藏、冷启动仍显示 SP 上次成功值。
- 完整判据见 `_scratch/tb81/f3/F3-fix-spec.md` §5；**交接件**见 `_scratch/f3-coordination.md`（顶层 `_scratch/`，请手机会话完成后回写状态）。

### 待拍板 / 未验证（如实）
- ✅ **补丁已真机验证**（2026-09-29，v1.1.8/120，全部 PASS）——见下「已落地 + 已复验」。
- ✅ **`_selfTest()` 同源问题已落地**（原「待拍板」项）：`chat_page.dart:585-595` 现在**同时**写共享 notifier
  （`engineSelfTestReceipt.value = receipt;` `:592`）与本地字段（`:593`），并保留 SP 落盘（`:594-595`）；
  ⇒ 该 debug 入口不再与统计条不同源。
- ✅ **32 字符阈值已做真机溢出回归**：`logcat -d` **283,828 行**、`overflowed|RenderFlex` **0 命中**；
  统计条右边界竖 **2086 < 2136**、横 **2327 < 3200**（未越界）。
- `[未验证]`（仍适用）**行尾差异**：真仓库为 LF、副本 apply 后为 CRLF（`core.autocrlf` 归一），两边 `git apply --check` 均通过；用非 git 工具打补丁需注意行尾。

## 已落地 + 已复验（v1.1.8/120）

> **落地**：tb-fix `task-25` 已把 F3 补丁应用到 `app/lib/chat_page.dart`（代码只由 tb-fix 改）。
> **复验**：tb-dev `task-26 B`，2026-09-29，平板 `02888C1205441540`，**v1.1.8/120**；证据 `_scratch/tb81/f3-verify/TASK26B_REPORT.md`
> （`b_pre_state.txt`、`b1_*`、`b2_*`、`b3_*`、`b4_*`、`b5_*`、`b6_logcat.txt`、`b7_*`、`b9_final_state.txt` + 3 张截图）。

### 落地后的 file:line（冻结态）
- 冻结 SHA-256 = **`E1E744CBEFEF94B24B4DC79C5D01F0CC177E3DDAA4822187AF918FE952A5F252`**（1654 行）；
  `git diff --stat app/lib/chat_page.dart` = **+38 / −4**。
- `:29` `import 'ui/engine_page.dart';`（引入共享 `engineSelfTestReceipt`）；
- `:138-140` 字段注释改为「来源 = 跨页共享的 engineSelfTestReceipt（与引擎页 hero 同源）；冷启动那一帧由 SP 初始化」；
- `:242` `initState` `engineSelfTestReceipt.addListener(_onEngineSelfTestReceipt);`；`:272` `dispose` `removeListener`（解绑）；
- `:585-595` `_selfTest()` 现在**写共享 notifier**（`:592` `engineSelfTestReceipt.value = receipt;`）+ 本地同步（`:593`）+ 仍落盘 SP（`:594-595`）；
- `:601-607` `_onEngineSelfTestReceipt()`（监听回调；`mounted`/`null`/同值三重守卫）；
- `:609-625` `_loadSelfTestReceipt()`（进程内已有共享值时**同步取到**；否则读 SP 播种，且 `await` 后再查一次 `engineSelfTestReceipt.value == null` —— 与 `engine_page._loadReceipt()` 的 F1 守卫同规则）；
- `:627-634` `_selfTestBarText`（**32 字符截断 + `…`**，完整回执仍在 hero）；
- `:1324` 调用点 `selfTestText: isPhone ? null : _selfTestBarText`。

### 安装与基线
- 产物 sha256 **`E5725B7F6BF10E68B9356779B0C3AE67549F1717865A2966582E2DAB8A183D42`**（70,357,349 B，与 `VERSIONS-v1.1.8.md` 一致）；
  `install -r --user 0` → **`Success`**（2.7 s）；`versionName=1.1.8` / `versionCode=120`；
  rail **`v1.1.8`**；关于卡 `PiPocket v1.1.8 (120) · pi 0.87.1 · node 26.4.0（内嵌）`；
  会话 **1 条**（用户会话 `say a few phrases… / 13 条 / $0.04`）与「**已配置 3 家**」均保留。
- 复验起点（反例基线）：hero 与统计条当时**同为旧值** `上次自检 5.6s ✓`（两者一致，均为 SP 旧值）。

### F3 ① 断网失败 —— **PASS**
- `svc wifi disable` → `Active default network: none`；引擎页 hero 逐字：
  `… · 自检失败：网络不可达或超时 → 检查网络；若用了自定义 Base URL，确认其可访问。（原始错误：Connection error.）`
- 切聊天页统计条逐字（`b1_stats_fail.xml`，bounds `[1101,2731][2086,2778]`）：
  `自检失败：网络不可达或超时 → 检查网络；若用了自定义 Base…`
- **判据**：旧 `上次自检 5.6s ✓` **不再出现** ✓；显示的是失败回执**前 32 字符 + `…`**
  （截断长度逐字符核对：`自检失败：网络不可达或超时 → 检查网络；若用了自定义 Base` = **32 字**）。

### F3 ② 联网成功 —— **PASS**
- `svc wifi enable` → `Active default network: 113`；自检成功后 hero 与统计条**同为** `上次自检 1.7s ✓`（新值 ≠ 旧 5.6s）；
- **程序化字符串相等判定 `IDENTICAL = True`**（非目视）。

### F3 ③ 四栏同屏对照 —— **PASS（对旧反例的直接反证）**
横屏（`cur=3200x2136`）**同一屏**三处逐字一致：

| 位置 | bounds | 逐字原文 |
|---|---|---|
| 聊天页统计条 | `[2051,1667][2327,1714]` | `上次自检 1.7s ✓` |
| 引擎面板「已加载」卡 | `[2498,847][3165,1117]` | `扩展命令 ×1 / 工具 ×8 / 上次自检 1.7s ✓` |
| 引擎面板按钮 | `[2498,1540][3165,1625]` | `连通性自检（上次自检 1.7s ✓）` |

⇒ **直接反证本 issue 上文记录的旧反例**（v1.1.7 同屏 `1.9s ✓` vs `5.6s ✓`）。

### 旋转与冷启动 —— **PASS**
竖屏 → 横屏 3200×2136 → 转回竖屏：统计条恒为 `上次自检 1.7s ✓`（**不回退、不消失**，phase-81 不回归）；
`am force-stop` 冷启动后仍显示 SP 上次成功值 `上次自检 1.7s ✓`（**非空**）。

### 32 字符截断的溢出回归 —— **PASS**
`logcat -d` 扫描 **283,828 行** → `overflowed|RenderFlex` **0 命中**（更宽模式 `overflow|FlutterError|rendering` 亦 0）；
统计条右边界 竖 **2086 < 2136**、横 **2327 < 3200** ⇒ 未越界（`b6_logcat.txt`）。

### 收尾与备注
- 模型调用 **2 次**（1 次断网失败 + 1 次联网成功）；本轮自检会话已删（确认框路径逐字核对为 `…2026-09-28T18-16-13-254Z_….jsonl` = 02:16:13）；
  终态 `screen_off_timeout=300000`、引擎未运行、网络连通、仅 1 条用户会话（`b9_final_state.txt`）。
- **过程备注（已写入真机协议）**：本轮两次遇到 App 不在前台（`mCurrentFocusedWindow = com.miui.home`）导致 tap 打到桌面、
  出现一次「删除会话 bounds 为空」的**假读数**；处置 = **每次操作前先核 `mCurrentFocusedWindow`**，
  必要时 `keyevent 224` + `wm dismiss-keyguard` + `am start` 拉回前台（见 `docs/acceptance.md` §5 真机验证协议首条）。

### 仍未验证（如实）
- `[未验证]` **手机档（`isPhone=true`，统计条主动隐藏）未在 v1.1.8 复测**——属手机侧回归范围（`ph-runner` 待办）。
- `[未验证]` `_selfTest()`（debug 菜单项，`kDebugMode` 门控）的同源写入**只做了静态核对**（`:590-595`），未在真机点过该 debug 入口。

## 关联

- **ISSUE-070**（F1/F2a：全局 notifier 的读侧覆盖；本 issue 是**绕过**该 notifier 的第二读方）
- 代码（**落地后**行号）：`app/lib/chat_page.dart:29/138-140/242/272/585-595/601-607/609-625/627-634/1324`、
  `app/lib/main.dart:134-142`、`app/lib/ui/panes.dart:30`、`app/lib/ui/engine_page.dart:28-29/92/106/134-143/259-272`
- 证据：`_scratch/tb81/evidence2/f12_chat_statsbar_after_fail.xml`、`f21_chat_statsbar_after_success.xml`、
  `_scratch/tb81/evidence2/TASK6_REPORT.md` §6(a)；**修复复验** `_scratch/tb81/f3-verify/TASK26B_REPORT.md`

## 手机横屏残余更新（2026-10-11，v1.2.36 真机）

- 原未验证项 =「手机横屏（`phoneLandscape`）是否仍隐藏」；其历史展示面（聊天页统计条）已由 **ISSUE-090**（v1.2.12）
  改为**会话统计条**（实测随会话实时更新，本轮 B7 中逐字 `1 轮 · 1 步 · — / 0 tok · —`，非自检回执）。
- 自检回执当前唯一消费面 = **团队面板「自检与安全探针」行**（`chat_page.dart` 唯一消费点）：
  - 竖屏可读且失败回执正确（B7 判据③ PASS）；
  - **横屏面板不渲染该行**：6 次 dump + 5 次面板内滚动，内容恒为 `Dismiss`/团队标题/2 张成员卡
    （`_scratch/phone-closeout-2026-10-10/b7l2_sheet0..5.xml`）⇒ 该面在横屏不存在，**残余判 N/A（有证据）**；
  - 横屏同源可见面 = 引擎页 hero（B7 判据②：失败文案跨旋转保留）。
- 结论：**ISSUE-072 的手机横屏残余在当前版本已无对应展示面**，不再挂账；证据见 `b7_land2.txt` 与总报告 §5。
