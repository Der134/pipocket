# ISSUE-045 引擎页两处"过期提示"：引擎运行中仍显示未运行文案

## 【做什么】

平板验收（Xiaomi 25053RP5CC，Android 16，854dp 宽，NavigationRail 布局）时发现，
引擎页在**引擎运行中**仍显示两处过时文案（截图 `_scratch/tab_check3.png`）：

1. 工作目录卡片：`引擎未运行：下次启动引擎时使用该目录。`
   - 根因：`_WorkspaceCardState.build` 读 `_svc.status.value`（`pages.dart:468`），
     但该 State **从未订阅 `status`**——父页（引擎页）虽然订阅了，
     `const _WorkspaceCard()` 在父 rebuild 时被短路复用，子树根本不重建，
     于是文案冻结在引擎启动前那一刻。
2. 主卡片：`安装完成，可以启动引擎了`（`_installMsg`）在引擎启动后依然挂着。
   - 根因：`_installMsg` 只在下一次安装时才被覆盖，启动引擎不清理它。

## 修复

| 位置 | 改动 |
|---|---|
| `_WorkspaceCardState` | `initState` 加 `_svc.status.addListener(_onStatus)`，`dispose` 移除（与引擎页父级同模式） |
| 引擎页主卡片 | `_installMsg` 只在**非 running/starting** 时显示（`busy` 已算好，复用） |

无新增纯函数逻辑（纯属订阅接线 + 显示门控），沿用既有逻辑测试套件回归。

## 【验收标准 checkbox】

- [x] `dart analyze` 零问题；逻辑测试 7 文件全绿（官方 runner `tools/run-logic-tests.ps1`
      退出码 0；顺手修了该脚本无 BOM 导致 PowerShell 5.1 解析失败的问题）
- [x] 平板真机：启动引擎后，工作目录文案翻成「引擎运行中：切换会立即生效…」
     （`_scratch/tab_fix2.png`）；停止后恢复「引擎未运行…」（`_scratch/tab_fix3.png`）——
      订阅双向生效
- [x] `_installMsg` 门控为代码级验证（analyze 通过，复用已有 `busy` 标志；
      该分支需"资产未就绪"才可达，本轮真机未触发）
- [x] 四页截图复查无溢出（宽布局回归）

## 【被什么阻塞】

无。
