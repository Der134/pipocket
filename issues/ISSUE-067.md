# ISSUE-067 旋转后引擎页「上次自检」回执丢失（且转回来不恢复）——phase-81 手机真机复现并修复

> **状态**：✅ 已修复并手机真机复验 PASS（2026-09-28，OPPO PMA110 360×792dp，**v1.1.5/117**）。
> **发现**：phase-81 手机端验收（A7 读侧专项），**手机档稳定复现**。
> **归属**：ISSUE-064 家族「跨密度重建丢状态」的同类回归——phase-77 只修了 ChatPage 的
> State 搬移（T5），**没有覆盖引擎页 VM 的读侧**。
> **代码引用备注**：修复处注释按 phase 号标注（`engine_page.dart:133-135`），issue 号由本文档补记
> （本轮 phone-docs 只写文档、不改代码）。

## 症状

引擎页 hero 副标题在**竖屏**显示 `… · 电池白名单 ✓ · 上次自检 1.8s ✓`；
**一旋转到横屏就消失**，**转回竖屏也不恢复**，只有 `am force-stop` 重启 App 才回来。
（纯展示信息：不改变功能、不产生费用、不需网络。）

## 复现（确定性，手机 v1.1.4/116；`_scratch/ph/`）

1. `am force-stop com.pipocket.pipoc` → 重开 → 引擎页 → 回执**在**
   （v1.1.4 证据 `ph52_a7_receipt_after_restart.png/.xml`；`ph80_fixcheck_portrait_before.png`
   是 **v1.1.5 修复后**复验拍的同态图，同一文件下文「复验」也引用——档位口径由 T-D 指出，此处写准）
2. `settings put system user_rotation 1` → 引擎页 → 回执**丢**
   （修复前：`ph54_m4_landscape_engine.png/.xml`、`ph57_a7_rotate_hero.xml`）
3. 转回竖屏 → 仍**不在**（`ph57_a7_rotate_hero.xml`）
4. 再 `am force-stop` → 重开 → 又在（`ph58_a7_receipt_fresh_process.png`）

对照（同一轮的前置事实）：写侧只在成功时落盘（`engine_page.dart:249-261`，ISSUE-064 T10），
读侧把回执拼进引擎页 hero 副标题且**手机可见**（修复前 `:487-494`，本轮加 4 行后现为 `:491-498`）——
一次真实自检后立刻显示 `上次自检 1.8s ✓`（`ph51_a7_selftest_receipt.png/.xml`），
`am force-stop` 重开后仍在（`ph52_a7_receipt_after_restart.png/.xml`），所以**持久化读侧本身是对的**。

## 根因

`app/lib/ui/engine_page.dart`（修复前行号）：

- `attach()`（`:95`）调 `_loadReceipt()`；
- `_loadReceipt()`（`:127-135`）**只**给全局 `ValueNotifier engineSelfTestReceipt` 赋值；
- `selfTestText` 的唯一赋值点在监听回调 `_onReceipt()`（`:110-113`）；
- 手机旋转 `360×792 ↔ 792×360` 会跨 `PiDensity` 重建引擎页 → **新 VM** 重新 `attach()` →
  `_loadReceipt()` 赋的是**与全局 notifier 完全相同的字符串**；
- Flutter 的 `ValueNotifier` **赋同一个值不会通知**（`value == oldValue` 直接 return）
  → `_onReceipt` 不触发 → 新 VM 的 `selfTestText` 恒为 `null`。

## 修复（最小改动，4 行）

`app/lib/ui/engine_page.dart` 的 `_loadReceipt()`（现 `:127-138`）：设置完全局 notifier 后补一次本 VM 同步。

```dart
final secs = sp.getDouble('engine.lastSelfTestSec');
if (secs != null) {
  engineSelfTestReceipt.value = '上次自检 ${secs.toStringAsFixed(1)}s ✓';
  // 手机旋转会跨密度重建引擎页 → 新 VM 只能靠监听拿回执，而 ValueNotifier
  // 赋**同一个值不会通知**：回执随即从 hero 副标题消失，且转回来也不恢复，
  // 必须重启 App 才回来（phase-81 真机复现）。这里补一次本 VM 的同步。
  _onReceipt();
}
```

## 复验（v1.1.5 / 117）

`ph80_fixcheck_portrait_before.png` → `ph81_fixcheck_landscape.png` → `ph82_fixcheck_portrait_after.png/.xml`：
三档（竖→横→竖）**全部 `回执可见=True`**，脚本判定 `VERDICT: PASS（跨旋转保留）`。

**T-D 独立复验（2026-09-28，零 token，`_scratch/phv_a067_*`）**：三档同样都含 `上次自检 1.8s ✓`；
并用**反证**排掉了「页面其实没重建」这一最强伪结论——点开「展开完整日志」后旋转一圈，VM 字段
`logExpanded` 复位（`_scratch/phv_vm_p3.xml`）⇒ 引擎页确实跨密度重建，遗留的回执只可能来自新增的
`_onReceipt()`。独立验证报告：`_scratch/ph_verify.md` §5.1。

## 未验证 / 边界（如实）

- **平板侧未复验**：ISSUE-064 T5 的 GlobalKey 方案与本文的 `_onReceipt()` 补同步在平板旋转
  （854↔1280，`tablet`↔`wide`）上是否同样闭环，**本轮没有设备证据**（phase-81 只连了手机）。
  代码路径相同，但**不要当成平板已验**。
- **与 ISSUE-064 T10 不是同一个缺陷**：T10 是「失败也落盘 → 假 ✓」，本轮**没有**重测失败路径；
  本文只覆盖「读侧同值不通知」这一半。
- 收尾残留：`engine.lastSelfTestSec = 1.8`（13:43 那次真实自检写入）**没有 UI 可清除**，
  清它需 `pm clear`（本轮明令禁止）→ 属**可接受的展示残留**，不是缺陷（见 `ph_report` §9.1）。

## 关联

- ISSUE-064（T5 跨密度重建丢状态、T10 假 ✓）；`docs/progress.md` phase-81 段「缺陷 1」
- `_scratch/ph_report.md` §3 A5、§4.1、§7
