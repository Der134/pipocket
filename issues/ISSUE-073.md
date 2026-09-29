# ISSUE-073 两项「验收项/设计意图与实测行为不符」：ISSUE-034 错误行未落盘（F4）+ ISSUE-058 修2 运行态资产过期提示条不可达（D-C）

> **状态（2026-09-29 phase-86 更新）**：**两项均已处置**。第一部分 F4 —— 用户拍板「**改验收口径，不改代码**」；第二部分 D-C —— **已修**（运行态重算资产状态 + 提示条文案修正），源码契约测试 21 断言通过。
> **状态（历史，保留原文）**：⚠️ **均未修**（登记类 issue；D-C 有代码级根因，F4 需拍板口径）。
> **发现**：2026-09-28 平板真机（v1.1.5/117 与 v1.1.6/118；D-C 用私有副本 debug 验证包 `.tbverify`）。
> **落盘**：phase-84 会话。**本文件含两个独立条目，替换任一前请整体阅读。**
> （下文全部为 phase-84 原始记录，**不删**；处置结论与真机证据见文末「phase-86」节。）

---

## 第一部分：F4 —— ISSUE-034「错误行落盘」**实测未达成**（引擎日志只记 start/exit）

> **phase-86 处置（2026-09-29）**：用户拍板**采纳下文「待拍板选项」的 A 方案 —— 改验收口径、不改代码**。
> 本节的事实、影响、A/B 选项原文**全部保留**；落地口径见文末「phase-86」节。

> **性质**：**验收口径 vs 实现能力的缺口**，需产品/Lead 拍板「改验收口径」还是「扩展日志」。

### 事实（真机，`_scratch/tb81/evidence2/`）

失败后导出诊断包（snackbar 回执原文给出绝对路径）→ pull 到 `T6_diagnostics_after_fail.txt`（145 行）：

- 引擎日志段标题在 `L8`（`════ 引擎日志（最近 400 行，已脱敏）════`）；
- 该段**最后一行是引擎启动**：`L127: 21:58:40 ════ 引擎启动（cwd=/storage/emulated/0/pi agent/default）════`；
- **没有**本次 22:01 自检失败的**任何**错误行（全文检索 `自检|原始错误|Connection|error|失败` 仅命中旧的 `uidemo2: 这是 error`）。

第一轮（v1.1.5）的两次失败同样如此：`_scratch/tb81/evidence/D1_selftest_failure_rootcause.txt` §2
逐字给出两次诊断包的引擎日志段——**只有 `引擎启动 / 引擎退出 code=143` 与历史 `[ext-ui …]` 两类行**。

来源：`evidence2/TASK6_REPORT.md` §6(b)、`evidence/D1_selftest_failure_rootcause.txt`。

### 影响

- ISSUE-034 的「错误行落盘」验收项**仍未达成**（失败只上屏到 hero/气泡，**不落引擎日志**）；
- 它是第一轮自检失败**根因无法定位**的第二层原因：ISSUE-070（F2a）修好了「UI 侧 raw 可见」，
  但**引擎侧日志依然没有错误行** ⇒ 若失败发生在用户没看屏幕的时刻，证据仍然只剩 UI 那一行。
- `issues/INDEX.md` 对 ISSUE-034 记「✅ 真机 PASS（泄漏扫描 0）」——**那条 PASS 指的是「脱敏/导出」**，
  与「错误行落盘」不是同一判据 ⇒ 建议同步把口径写清（`docs/acceptance.md` §5 已登记，见本次落盘）。

### 待拍板选项（本 issue 不下结论）

- **A. 改验收口径**：把 ISSUE-034 的验收限定为「引擎 start/exit + `[ext-ui]` 事件落盘且导出脱敏」，
  错误行落盘另立新项；
- **B. 扩展日志**：让 prompt 级失败（含 `stopReason=error` / `errorMessage` / HTTP 状态）也写进引擎日志。
  代码入口在 `app/lib/ui/engine_page.dart:240-273`（`runSelfTest` 的 rpc 回执）与引擎事件流，
  属改码范畴，需评估日志噪音与脱敏。

### 未验证

- `[未验证]` **pi 自身是否把错误写在别处**（pi 私有目录/标准错误）而未被诊断包捕获——本轮未查（release 无 `run-as`，无法读 App 私有目录）。
- `[未验证]` 非自检类失败（聊天 prompt 失败）是否同样不落盘——本轮样本只有自检失败。

---

## 第二部分：D-C —— ISSUE-058 修 2「运行态资产过期提示条」**构造不出**（未复现/FAIL）

> **phase-86 处置（2026-09-29）**：**已修** —— 回前台对账重算资产状态（运行态只刷提示条，不动引擎状态），
> 「引擎运行中 + 资产过期」可共存；提示条文案改为并列 marker 实际值与内嵌期望值。下文事实与根因**全部保留**。

> **来源**：`_scratch/tb81/evidence3/TASK8_REPORT.md` §3（私有副本 debug 验证包 `com.pipocket.pipoc.tbverify`，`run-as` 解锁）。
> **关联**：ISSUE-058（phase-61 尾巴三件之「运行态资产过期提示条」）。

### 事实

- 构造（按计划）：引擎**运行中**（`pidof pi` = 32669，marker 有效 = 5）→ 用
  `run-as com.pipocket.pipoc.tbverify` 把 `<support>/…/.installed` 里的 marker 降为 `assetVersion:1`
  → HOME 后台再 `am start` 回前台（触发「回前台对账 `get_state` + `touch status`」）→ dump 引擎页。
- **结果**（`dc_01_running_stale_marker.xml` / `.png`）：引擎页仍是
  `引擎运行中 / 前台 Service · specialUse · 已自愈 0 次（退避 1s/2s/4s ×3） · 电池白名单未加`；
  全页检索 `资产已过期|重装引擎资产` → **hits = 0**，提示条不出现；`pidof pi` = 32669（引擎确实仍在运行）。
- 对照组（**冷启动**时改 marker）**能**出条：`am force-stop` 后重开 → 引擎页原文
  `引擎资产已过期：设备 assetVersion 5 与内嵌版本不一致，停止引擎后点「安装资产」重装，下次启动生效。`
  按钮由 `安装引擎资产` 变 `重装引擎资产`（`db_01_marker_v1_banner.xml`/`.png`）。
  （附注：提示条里的 `设备 assetVersion 5` 取的是**内嵌 manifest 的期望值**而非 marker 实际值，措辞易误读——非本判据。）

### 根因（有代码依据，非猜测）

1. `svc.assetsNeedsUpdate` 只在 **App 初始化**时算一次（`app/lib/engine_service.dart:98-104` 调
   `EngineSetup.assetsStatus()`）；回前台对账只做 `get_state + touch status`，**不重算资产状态**
   ⇒ 运行中改 marker 不会被发现。
2. 冷启动时若 marker 过期，`assetsStatus().installed = false`（`app/lib/engine_setup.dart:112-121`），
   而启动引擎会抛 `引擎资产尚未安装：请先点下方「安装引擎资产」…`（`app/lib/engine_service.dart:234`、`:597`）
   ⇒ **「引擎运行中」与「过期提示条」在本实现下无法共存**（冷启动能显示条但引擎起不来；引擎能跑时又不再重算）。

### 建议（未拍板）

若要真正的**运行态**提示，需在「回前台对账」或引擎状态轮询里**重新计算** `assetsStatus()`；
并把「运行中 + 资产过期」定义为可共存状态（否则提示条永远只能在引擎起不来时出现）。

### 未验证（如实）

- `[未验证]` 该 debug 包（`.tbverify`）验证后已卸载、marker 已还原；本 issue 的结论**未在 release 包上复现**
  （release 无 `run-as`，无法构造同一条件）。
- `[未验证]` 修法（在对账路径里重算）改动范围与副作用未评估。

---

## 关联

- F4：`issues/INDEX.md`（ISSUE-034 行）、`_scratch/tb81/evidence2/T6_diagnostics_after_fail.txt`（L8/L127）、
  `_scratch/tb81/evidence/D1_selftest_failure_rootcause.txt` §2、`app/lib/ui/engine_page.dart:240-273`
- D-C：`issues/ISSUE-058.md`、`_scratch/tb81/evidence3/TASK8_REPORT.md` §3、
  `app/lib/engine_service.dart:98-104/234/597`、`app/lib/engine_setup.dart:112-121`
- ISSUE-070（F2a：UI 侧 raw 已可见；F4 是「引擎侧日志仍无错误行」的另一半）

---

## phase-86（2026-09-29）处置

### 第一部分 F4 —— 用户拍板：**改验收口径，不改代码**

- **拍板内容**（用户，2026-09-29）：ISSUE-034 的验收**限定为**「引擎 start/exit + `[ext-ui]` 事件落盘且导出脱敏」；
  **「prompt 级错误行落盘」另立新项**，并**如实标注「实测未达成」**。
- 即：上文「待拍板选项」的 **A 方案被采纳**，**B 方案（扩展日志）不做** ⇒ **本项零代码改动**。
- 支撑证据不变（真机原文）：失败后诊断包的引擎日志段**最后一行是引擎启动**、无任何本次失败的错误行
  —— `_scratch/tb81/evidence2/T6_diagnostics_after_fail.txt` L8（段标题）/ L127（末行 = `引擎启动`）。
- `[未验证]`（照旧保留）：**pi 是否把错误写在别处**（pi 私有目录 / stderr）而未被诊断包捕获；
  **非自检类失败是否同样不落盘**。
- 关联既有口径：`issues/INDEX.md` 对 ISSUE-034 记的「✅ 真机 PASS（泄漏扫描 0）」**只指「脱敏/导出」**，
  与「错误行落盘」不是同一判据 —— 本次改口径把这一点写死。

### 第二部分 D-C —— 已修（运行态资产过期提示条现在可达）

**修法（`app/lib/engine_service.dart`）**

- `:95-130` 新增 `assetsMarkerVersion` 与 `refreshAssetsStaleness()`：**只刷 `assetsNeedsUpdate` + marker 实际版本**，
  **不改 `assetsReady`、不写 status、不碰 `_proc`**，`catch` 静默（对账路径不允许因探测异常抛给调用方）。
- `:412-420` `reconcile()` **首行** `await refreshAssetsStaleness();` ⇒ 回前台对账现在会**重算**资产状态
  （修掉上文「根因 1」）。
- **为什么不复用 `refreshAssetsReady()`**：`ui/engine_page.dart` 的 `actions()` 只看 `ready == false` 就把整行按钮换成
  「重装引擎资产」⇒ 引擎运行中若把 `ready` 置 false，会连「**停止引擎 / 强制重启**」一起消失，
  而提示条那句「**停止引擎后重装**」就无从执行。运行态只刷提示条 ⇒「**引擎运行中 + 资产过期**」**真正可共存**
  （正对上文「根因 2」的诉求）。

**文案修复（真机可见）**

- `ui/engine_page.dart:425-432`：原先把**内嵌 manifest 的期望值**写成「设备 assetVersion」（即上文对照组括注所指的误读），
  现改为**并列 marker 实际值与期望值**。真机实测原文（v1.1.10，**收编 v5 marker 的设备**）：

  > `引擎资产已过期：设备已装 assetVersion 5、内嵌 assetVersion 6，停止引擎后点「重装引擎资产」，下次启动生效。`

- 同处把「点『安装资产』重装」改为「点『**重装引擎资产**』」，与引擎页实际按钮文案一致。

**未验证（如实）**

- `[未验证]` **release 上无法构造「运行中 marker 变旧」**：release 无 `run-as`，改不了 marker ⇒
  `reconcile()` 的重算只有**代码级 + 源码契约测试**：`app/test/logic/asset_staleness_test.dart`（**21 条断言**，
  本次独立复核 = `check(` 22 处 − 1 处函数定义）；
  **变异验证**：删掉 `reconcile()` 里的 `await refreshAssetsStaleness();` 会 **FAIL**。
  原 debug 验证包（`.tbverify`）路线**仍是唯一真机构造手段**（上文「未验证」第 1 条照旧）。
- ⇒ 「提示条文案」有真机证据（冷启动过期态，见上）；「**运行态**重算后提示条真的出现」是**代码级 + 契约测试**，
  **不得**写成已真机验证。
