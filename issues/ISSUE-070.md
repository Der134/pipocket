# ISSUE-070 失败自检被 SP 旧成功回执覆盖（F1）+ 自检回执丢弃 `原始错误：<raw>`（F2a）

> **状态**：✅ 代码已修 + **平板真机复验 PASS**（2026-09-28，Xiaomi Pad 7S Pro `02888C1205441540`，**v1.1.6/118**）。
> **发现**：第一轮平板真机（v1.1.5/117）复现 F1；F2a 由同轮「根因不可取证」暴露。
> **跨端同源**：同一代码路径。手机旋转会**重建** `_EnginePageState`（`main.dart:145-156`），
> 平板旋转**不重建**（`tablet`↔`wide` 同构 `Row`，`main.dart:157-172`），但平板 wide 右列 `EnginePane`
> 是**新 VM**（`ui/engine_page.dart:980-981`）⇒ 两条路径都会触发 `_loadReceipt()`。
> **归属**：**ISSUE-064 T10「假 ✓」家族的镜像**——phase-77/81 修的是**写侧**（失败也落盘 → 假 ✓），
> 本 issue 是**读侧**（新 VM 用 SP 旧成功串**覆盖**本会话的失败态）；与 **ISSUE-067** 同族
> （「新 VM + notifier 赋值」），但**不是** ISSUE-067 记载的那条症状（ISSUE-067 是「同值不通知 → 回执丢」）。
> **落盘**：2026-09-28 平板侧 phase-84 会话登记（代码由 tb-fix 在授权写盘范围内修，v1.1.7/119 为统一发布版本）。

## 现象

1. **F1**：一次**失败**的自检，其失败文案在**任何新 VM `attach()`** 时被 SP 里的**旧成功回执**覆盖。
   第一轮平板三段 dump 逐字（`_scratch/tb81/evidence/`）：
   - `r4b_selfcheck_result_portrait.xml` → hero 末段 `自检失败：请求失败。`
   - `r4b_failstate_wide.xml` → `上次自检 2.8s ✓`（**转横屏即被覆盖**）
   - `r4b_failstate_back_portrait.xml` → 仍是 `上次自检 2.8s ✓`（**转回竖屏也不恢复**）
   - 即：用户看到的失败提示「消失」并变成一次并不存在的成功（覆盖的是全局 notifier ⇒ 所有 VM 同步成假 ✓）。
2. **F2a**：即便失败文案保留，自检回执也用 `friendlyError(...).split('\n').first` 把末尾的
   `原始错误：<raw>` **整段丢掉**（`engine_page.dart:250-252`，修复前行号）——界面、诊断包、logcat 三处都拿不到原始错误。
   真实代价：第一轮两次自检失败的**根因至今无法定位**
   （`_scratch/tb81/evidence/D1_selftest_failure_rootcause.txt`：诊断包该时间点一行都没有；logcat 定向 grep **0 / 333,860 行**）。

## 复现（确定性）

**第一轮（v1.1.5/117，覆盖路径）**
1. 竖屏引擎页 →「连通性自检」→ 确认框「发送」→ 等回执：hero = `自检失败：请求失败。`（`r4b_selfcheck_result_portrait.xml`）。
2. `wm user-rotation lock 1`（横 `wide`，新建右列 `EnginePane` VM）→ dump → hero 变 `上次自检 2.8s ✓`（`r4b_failstate_wide.xml`）。
3. `wm user-rotation lock 0` → dump → 仍 `上次自检 2.8s ✓`（`r4b_failstate_back_portrait.xml`）。

**第二轮（v1.1.6/118，修复后复验）**：断网制造失败（`svc wifi disable`）→ 竖/横/转回三档逐字记录，见下「真机复验原文」。

## 根因

`app/lib/ui/engine_page.dart`：

- 回执的**唯一共享源**是全局 `final engineSelfTestReceipt = ValueNotifier<String?>(null);`（`:29`）；
- 每个 `EngineViewModel` 在 `attach()`（`:85-97`）里 `addListener(_onReceipt)`（`:92`）并调 `_loadReceipt()`（`:95`）；
- `selfTestText`（hero 副标题、pane 徽章/按钮）的**唯一赋值点**是监听回调 `_onReceipt()`（`:110-113`）；
- **修复前** `_loadReceipt()` 在**任何**新 VM attach 时**无条件**执行
  `engineSelfTestReceipt.value = '上次自检 ${secs}s ✓'`（修复前 `:132`），把**仅存内存**的失败文案覆盖掉；
- 失败态**不落盘**（写侧只在 `ok` 时 `sp.setDouble('engine.lastSelfTestSec', secs)`，现 `:256-270`），
  所以 SP 里永远是**上一次成功**的值 → 失败串与 SP 串**不同** → 该赋值**会**通知 → 所有 VM 同步成**假 ✓**。

两个缺陷叠加成一条链：`ValueNotifier` **赋同一个值不会通知**（ISSUE-067 的那一半，phase-81 已修）
+ `_loadReceipt()` **无条件覆盖**（本 issue 的另一半，本轮修）。

**静态侧先导证据**：`_scratch/tb81/static/static-issue067.md` §5.2（C5b）在真机复现**之前**就用代码推导出该路径与三个前置条件
（① SP 有 `engine.lastSelfTestSec`；② 本进程内发生过一次失败自检；③ 随后发生任何「新 VM attach」），
并标注「前置条件缺一不可，故真机可见性列 NEEDS-CONFIRMATION」—— 第一轮真机正是把 ①②③ 全部凑齐。

## 修复（最小改动）

`app/lib/ui/engine_page.dart:127-145`（现状）：

```dart
Future<void> _loadReceipt() async {
  try {
    // F1（phase-81 真机复现）：… 现在只在全局无值时补 SP：全局已有值 ⇒ 本会话已有更新的结果（成功或失败），
    // 一律不覆盖，跨页共享语义不变。
    if (engineSelfTestReceipt.value == null) {
      final sp = await SharedPreferences.getInstance();
      final secs = sp.getDouble('engine.lastSelfTestSec');
      if (secs != null) {
        engineSelfTestReceipt.value = '上次自检 ${secs.toStringAsFixed(1)}s ✓';
      }
    }
    // phase-81 修过的另一半照旧：ValueNotifier 赋**同一个值不会通知**，新 VM 只能靠这次显式同步拿回执；
    // 全局有值（含本会话失败态）时也走这里取到值。
    _onReceipt();
  } catch (_) {}
}
```

- **空值守卫**（`:134`）：全局已有值时不写 SP —— 保住本会话更新的成功/失败态；
- **无条件 `_onReceipt()`**（`:143`）：保留 phase-81 的「新 VM 显式同步」，且**任何**分支都同步本 VM；
- 跨页共享语义不变（注意 **ISSUE-072/F3**：聊天页统计条实际还有**独立 SP 读方**，不受本修复覆盖）。

**F2a 的修复**：新增纯函数 `selfTestFailureReceipt(String? raw)`（`app/lib/chat_reducer.dart:152-173`），
引擎页改用它拼回执（`engine_page.dart:256-261`）：

```dart
engineSelfTestReceipt.value = ok
    ? '上次自检 ${secs.toStringAsFixed(1)}s ✓'
    : '自检失败：${selfTestFailureReceipt(err ?? '回复为空（content 空数组）')}';
```

`selfTestFailureReceipt`：动作行 + `（原始错误：<raw>）`，**仍是单行**（raw 的换行/制表折算成空格），
raw **截断上限 `selfTestRawMax = 200`**（`:152-154`），保证 hero 副标题（以 ` · ` 拼接的单段文本）与 pane 徽标不被撑爆。

## 真机复验原文（v1.1.6/118，`_scratch/tb81/evidence2/`）

失败态制造：`svc wifi disable`（实测 `wifi_on=0`、`Active default network: none`）→ 引擎页自检 → 确认框「发送」。

| 档 | 证据 | hero 原文 |
|---|---|---|
| 竖屏（失败） | `f9_portrait_fail.xml` / `.png` | `自检失败：请求失败。（原始错误：Connection error.）` |
| 横屏（`wm user-rotation lock 1`） | `f10_wide_after_fail.xml` | **同上，逐字一致** |
| 转回竖屏（`lock 0`） | `f11_portrait_after_fail_back.xml` | **同上，逐字一致** |

- **F1 PASS**：旧成功串 `上次自检 2.8s ✓` 全程未复现（`evidence2/TASK6_REPORT.md` §4）。
- **F2a PASS**：`（原始错误：Connection error.）` 上屏 —— 上一轮完全缺失的根因原文已可取证。
- **补充（第一轮遗留项已关）**：`svc wifi enable` 后自检成功，竖/横/转回三档均 `上次自检 1.9s ✓`
  （`f18/f19/f20_*`；`1.9s ≠ 旧值 2.8s` ⇒ 确系本次新结果，且跨旋转保留）。
- **含 F2d 的包再复验（task-15，同串仍保留）**：`v2_f2d_fail_1.xml` 里 `（原始错误：Connection error.）` 仍在
  ⇒ F2a 未回归（该包 hero 动作行已变网络文案，见 ISSUE-071）。

## 未验证 / 边界（如实）

- `[未验证]` **手机侧失败态覆盖路径未复测**：手机旋转跨 `phone` 边界会**重建** `_EnginePageState`
  （`main.dart:145-156`；`docs/progress.md:1780` 有反证），同代码路径**预期同样覆盖**，但**手机侧未测**。
- `[未验证]` **第一轮两次失败自检的根因仍未知**：取证能力（F2a）已修，但**历史 raw 已永久丢失**。
  高置信推断（**不是结论**）：当时 `defaultProvider=deepseek` 而无该 provider 凭证，
  pi 报 `No API key for deepseek/deepseek-v4-flash`（小写 k），而修前 `friendlyError` 只认大写 `'API Key'` → 落兜底 `请求失败。`
  （依据 `evidence/D1_selftest_failure_rootcause.txt` §3 + ISSUE-071 的 F2b；无原文行可因果绑定）。
- `[未验证]` **raw 上限 200 字符的真机行为**：超长原始错误只上屏前 200 字符 + `…`（单测覆盖，
  `friendly_error_test.dart:61-63`），但**真机未构造超长 raw**。
- **理论边界（不是本 issue 引入）**：`_loadReceipt()` 是 async，若 `await` 期间 VM 被 `detach()`→`dispose()`，
  显式 `_onReceipt()` 会 `notifyListeners()`。release（AOT，assert 关闭）下已 dispose 的 `ChangeNotifier` 直接 return，安全；
  debug 下 `debugAssertNotDisposed` 可能报断言。该暴露面在修复前就存在，未观测到异常（`_scratch/ph_verify.md:64` 同口径）。
- `[未验证]` **与 ISSUE-064 T10 的写侧关系**：本轮**没有**重测「失败也落盘 → 假 ✓」的写侧（写侧 phase-77 已修）。

## 关联

- **ISSUE-064**（T10 写侧「失败也落盘」；本 issue 是它的读侧镜像）
- **ISSUE-067**（同族：新 VM + `ValueNotifier` 赋值）
- **ISSUE-071**（F2b `No API key for …` 大小写敏感漏匹配——第一轮失败无法归因的候选解释之一）
- **ISSUE-072**（F3：聊天页统计条独立 SP 读方，不受本修复覆盖）
- 静态：`_scratch/tb81/static/static-issue067.md` §5.1/§5.2
- 真机：`_scratch/tb81/evidence/SUMMARY.md` §R4b、`_scratch/tb81/evidence2/TASK6_REPORT.md` §4、`_scratch/tb81/evidence4/TASK15_REPORT.md` V2
- 代码：`app/lib/ui/engine_page.dart:29/85-97/110-113/127-145/256-270`、`app/lib/chat_reducer.dart:152-173`
- 单测：`app/test/logic/friendly_error_test.dart:44-67`
