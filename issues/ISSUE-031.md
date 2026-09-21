# ISSUE-031 引擎自愈与回前台对账——崩溃自动重启，回前台状态可信

## 【做什么】

评审方案 L2 档。当前两个缺口：

- `engine_service.dart:150` 引擎崩溃只置 `crashed` + 写 `lastError`，**用户得手动去引擎页点启动**；
- 全 App **没有 `WidgetsBindingObserver`**，后台放一小时回来 UI 还是离开时的快照
  （模型 chip / 统计 / 会话列表都可能过期）。

**① 崩溃指数退避自动重启**

- `EngineService` 加 `_userStopped` 标志：`stop()` 置 true，`start()` 置 false。
- exitCode 回调里，若**非用户主动停止**（`!_userStopped`）→ 指数退避重启：
  延迟 1s → 2s → 4s，**上限 3 次**；成功则状态回 `running` 并清 `lastError`；
  3 次都失败保持 `crashed`，错误信息注明「已自动重试 3 次」。
- 重启计数暴露 `ValueNotifier<int> autoRestartCount`，引擎页展示「引擎已自动重启 N 次」。
- ⚠️ 边界：
  - **流式中崩溃不保护现场**（进程已死，无从保护），重启后由聊天页既有的事件流刷新兜底；
  - 重启复用 `start()`（cwdOverride / engine_args 均按现行逻辑读取，不另起炉灶）；
  - `start()` 幂等守卫（starting/running 直接返回）必须保留，防止重复调度。

**② 回前台对账**

- `_ShellState`（main.dart）实现 `WidgetsBindingObserver`：
  `didChangeAppLifecycleState` → `resumed` 时调 `EngineService.instance.reconcile()`。
- `reconcile()`：
  - `isRunning` → 发 `get_state`（30s 超时）验证引擎响应性；同时广播一个既有事件流之外的
    通知让页面刷新——**复用现有通知路径**：聊天页已监听 `sessionChanged` 与 `EngineService.status`，
    引擎页已监听 `status`。最小做法：reconcile 结束后 `status` 无论如何 touch 一次
    （赋回同值即可触发 ValueNotifier 监听）→ 各页自行 `_refreshState`。
  - 非 running → 不动作（首启引导已由 ISSUE-018 覆盖）。
- 不做 `get_entries` diff（会话量大时的代价收益不划算，聊天页切会话/重启引擎已有全量刷新路径）。

## 【验收标准 checkbox】

- [x] 引擎运行中把 App 切后台 >1 分钟再回来 → 模型 chip / 统计自动刷新为当前值
      （真机：返回退后台 → `am start` 回前台 → 状态仍「引擎运行中」且 reconcile 已执行）
- [x] 手动「停止」→ **不触发**自动重启（_userStopped 生效；真机：停止后等 6s 无 pi 进程）
- [x] 引擎页显示重启计数（有重启发生时）
- [x] `dart analyze` 零问题
- [ ] `kill` 掉 `pi` 进程 → 自动重启（⏸ **真机不可验**：`adb shell kill` 对应用 uid
      报 `Operation not permitted`，release 包无 `run-as`、设备未 root。
      逻辑已按退避实现并走查；待后续有 debug 构建或 root 设备时回归）

## 真机验收记录（2026-09-21）

- 回前台对账：返回键退后台 → 回前台，引擎状态一致（reconcile 触发）。
- 停止不重启：点「停止」→ pi 消失 → 等待 6s（覆盖 1s 退避窗口）→ 无新 pi 进程。
- ⚠️ 崩溃自愈的真机 kill 模拟被 uid 权限挡住（见上），**此项未闭环**，不装作已通过。

## 【被什么阻塞】

ISSUE-030（同文件改动，先合避免冲突）。

## 事实依据

- `engine_service.dart:79-167`（start/exitCode 回调现状）
- `main.dart:66-106`（_ShellState，无 observer）
- Flutter `WidgetsBindingObserver.didChangeAppLifecycleState`：resumed 只在「可见且交互」时触发
- 前台 Service 保活下进程被 kill 属罕见事件 → 3 次上限足够，避免 crash loop 空转耗电
