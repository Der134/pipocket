# ISSUE-046 删除冗余测试文件（重复覆盖 + 本机跑不起来的 widget 烟雾）

## 【做什么】

删两个测试文件，不丢覆盖：

1. `app/test/clipboard_key_test.dart`（删）
   - ISSUE-022 时代的旧版 key 解析测试，`flutter_test` 风格，本机跑不起来；
   - 与 `app/test/logic/key_parse_test.dart`（ISSUE-033 现行，可跑）重复覆盖同一函数
     `parsePastedKey`；
   - 删除前把旧文件独有的 3 条用例（等号两侧空格 / `Kimi=abc` 混合大小写名 /
     `export K="…"` 组合）收编进新文件并跑通 —— 新文件为旧文件的**超集**
     （19 → 22 断言，0 失败）。

2. `app/test/widget_test.dart`（删）
   - 唯一的 widget 测试，只断言启动后能找到"引擎"文本；
   - `flutter_test` 在本机起不来（ISSUE-033 已定调：纯逻辑测试是统一入口），
     此文件在本仓库工作流里永远执行不到，只会静默腐烂；
   - 无文档引用它；`PiPocketApp` 本体不受影响。

其余 7 个 `app/test/logic/*_test.dart` 全部对应仍在被 import 的实现
（attach / chat_reducer+revealStep / key_parse / restart_policy /
scroll_follow / workspace_paths），保留。

## 【验收标准 checkbox】

- [x] `key_parse_test` 22 断言全绿（含收编的 3 条）
- [x] 官方 runner `tools/run-logic-tests.ps1` 退出码 0（仍为 7 文件）
- [x] `dart analyze` 零问题
- [x] 无文档引用被删文件（已 grep 确认）

## 【被什么阻塞】

无。
