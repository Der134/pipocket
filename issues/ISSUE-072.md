# ISSUE-072 聊天页统计条是独立的 SharedPreferences 读方（失败后显旧 `✓`；成功后也不刷新）—— F3

> **状态**：⚠️ **未修**（登记类 issue）。**文件归属冲突**：`app/lib/chat_page.dart` 由手机侧会话负责
> （该会话同期在改 `main.dart` / `settings_page.dart`，并新增 `app/lib/app_version.dart`）⇒ 本会话只登记证据、不改码。
> **可见面**：**仅平板/宽屏**（手机竖屏主动隐藏该文本，见下）。
> **发现**：2026-09-28 平板真机（v1.1.6/118）；**落盘**：phase-84 会话。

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
- `[未验证]` **统计条在四栏 wide 下的刷新时机**（切页/Tab 是否触发重读）——本轮只验证了 initState 一次性读数。
- `[未验证]` **修法验证判据尚未在真机跑过**（本 issue 未修）。

## 修复方案（待应用，属手机会话）

> **来源**：tb-fix `task-21` 产出 `_scratch/tb81/f3/F3-fix-spec.md`（18,434 B）+ `_scratch/tb81/f3/F3.patch`（4,397 B / 92 行）。
> **状态：补丁已就绪、已完成编译级验证；⚠️ 未经真机验证**。`app/lib/chat_page.dart` 属**手机会话**所有权 ⇒ 本次落盘**未改仓库该文件**，只交接方案。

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
- `[未验证]` **补丁未经真机验证**（无设备、未跑构建）——F3 的最终验收属手机会话范围。
- `[待拍板]` `chat_page.dart:570-590` 的 `_selfTest()`（菜单项 `连通性自检（debug）`，受 `:1412-1413` `kDebugMode` 门控）
  **仍只写 `_selfTestText` + SP、不写共享 notifier** ⇒ 与统计条不同源；是否 +1 行同源**待拍板**（本补丁有意保持最小）。
- `[未验证]` **32 字符阈值未经真机目视**（约 10.5sp mono ≈ 每字符 6.3px ≈ 200px 的估算；四栏列宽未实测）。
- `[未验证]` **行尾差异**：真仓库为 LF、副本 apply 后为 CRLF（`core.autocrlf` 归一），两边 `git apply --check` 均通过；用非 git 工具打补丁需注意行尾。

## 关联

- **ISSUE-070**（F1/F2a：全局 notifier 的读侧覆盖；本 issue 是**绕过**该 notifier 的第二读方）
- 代码：`app/lib/chat_page.dart:238/570-590/592-600/1290/1412-1413`、`app/lib/main.dart:134-142`、
  `app/lib/ui/panes.dart:30`、`app/lib/ui/engine_page.dart:265-270`
- 证据：`_scratch/tb81/evidence2/f12_chat_statsbar_after_fail.xml`、`f21_chat_statsbar_after_success.xml`、
  `_scratch/tb81/evidence2/TASK6_REPORT.md` §6(a)
