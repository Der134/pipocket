# ISSUE-062 设置页数值行保存不生效（`_editInt` → `setNested` 路径）

状态：**未修**（2026-09-25 真机 v1.0.6 发现，阻塞 ISSUE-061 的 keepRecentTokens 路线）

## 【现象】

平板上修改「压缩与重试」组里的数值行（点击 → 弹输入框 → 清空 → 输入新值 →
点「保存」），对话框正常关闭，但：

1. 行上的值仍显示旧值（`_reload()` 后未变）；
2. 引擎页「导出诊断包」里 `piHome/settings.json` 完全没有任何 `compaction` 键
   ——即**写盘没有发生**，不是 UI 刷新问题。

## 【复现记录】（小米平板 25053RP5CC，v1.0.6/106）

| 时间 | 操作 | 结果 |
|------|------|------|
| 15:16 | `keepRecentTokens` 20000→8000（未 dump 输入框） | 未写入 |
| 15:24 | 同上，DEL 清空 + `input text 8000` | 未写入 |
| 16:25 | 同上，保存前 uiautomator dump 确认输入框=`8000` | 未写入 |
| 17:19 | `reserveTokens` 16384→16000，保存前确认输入框=`16000` | 未写入 |

对照（同页、同 App）：
- 下拉框「HTTP 空闲超时」= `_choice` → `SettingsManager.setValue`：**写入正常**
  （曾实测 `httpIdleTimeoutMs: 30000`；选回默认后键被删除）。
- 启动参数开关（`--offline` 等）走 `engineArgs.json`：正常。
- 引擎启动时 `_ensureShellPath` 合并写 settings.json：正常（shellPath 一直在）。

三次保存均伴随「对话框关闭」→ `showDialog` 的返回值可能是 `null`
（`_editInt` 里 `if (r == null) return;` 会静默放弃保存），也可能是
`setNested` 抛错被异步吞掉。需要加最小定位（无需真机）：

1. `_editInt` 保存回调里先 `print`/写调试日志（或给 `_reload` 加错误提示）；
2. 把 `showDialog` 的返回值在保存前落日志，区分「返回 null」vs「写盘失败」；
3. 桌面 widget 测试：`_editInt` + `SettingsManager.setNested` 单测（tmp 目录）。

## 【影响】

- 设置页所有数值行（`compaction.reserveTokens` / `compaction.keepRecentTokens` /
  `retry.maxRetries` / `retry.baseDelayMs` 等）在真机上无法通过 UI 修改。
- ISSUE-061 的「临时调小 keepRecentTokens 让大会话可压缩」真机验证路线被阻断。

## 【做什么】

1. 定位并修复 `_editInt` 保存链路；补 widget/单测锁行为。
2. 修复后回填真机验证（值写入 + 行刷新 + 诊断包一致）。

## 被什么阻塞

需要占用平板复验；代码侧定位可离线进行。
