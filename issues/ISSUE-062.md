# ISSUE-062 设置页数值行保存不生效（`_editInt` → `setNested` 路径）

状态：**已做离线加固，待真机复验**（2026-09-25；phase-71）

## 【离线定位结论】（phase-71）

- 把嵌套合并抽成纯函数 `lib/settings_merge.dart::applyNested`（设置页/Manager 共用），
  新增 `test/logic/settings_nested_test.dart`（17 断言）：新增/覆盖/删键/删空父键/
  脏数据（父键非对象）不抛错/JSON 往返 —— **全部通过**，即"合并 + 落盘数据"逻辑本身无 bug。
- 因此真机失败点收窄到 **UI 交互层**：最可能是自动化点"保存"时因 IME 布局变化没点准，
  `showDialog` 被 **modal barrier 点击关闭 → 返回 null → `_editInt` 静默 return**，
  既不保存也无提示（4 次复现中 2 次已 dump 确认输入框是新值，对话框却"正常关闭"）。
- 已做的两处加固（防同类静默丢失）：
  1. `_editInt` / `_editText` 对话框 `barrierDismissible: false`——点空白不再丢编辑；
  2. `onSave` 包 try/catch，失败弹「保存失败: …」；数值非整数时提示
     「请输入整数，或留空恢复默认」（不再把非法输入当"删键恢复默认"执行）。
- `setNested` 改用 `applyNested`，并修掉旧实现的一个隐患：`settings.json` 里
  `compaction` 若是脏数据（非对象），旧代码 `as Map` 抛 TypeError（UI 静默失败），
  新实现替换为对象继续写。
- 旁证排除：`setAutoCompaction` 走的是读-合并-写（不会清掉同父其它键）；
  `writeSettings` 浅合并顶层键，语义正确。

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

1. ~~定位并修复 `_editInt` 保存链路；补单测锁行为~~ **phase-71 已完成**
   （纯函数 + 17 断言 + 两处 UI 加固）。
2. **真机复验（待设备）**：改 `keepRecentTokens` → 行刷新新值 + 诊断包
   `settings.json` 出现 `compaction.keepRecentTokens` → 重启引擎生效。
3. 复验通过后即可走 ISSUE-061 的「调小 keepRecentTokens 造可压缩会话」路线；
   若仍失败，改用 **会话喂大**（对新会话灌 filler 输出到 >20k tokens）绕开设置改动。

## 被什么阻塞

真机复验需要平板（2026-09-25 用户收回设备）。
