# ISSUE-027 返回到根页面会杀掉 pi 引擎进程（前台 Service 却仍常驻）

## 现象

真机（Xiaomi Pad 7S Pro / HyperOS）实测：

1. 引擎页点「启动引擎」→ `pi` 子进程起来（`ps` 可见 PID，PPID = App 主进程 PID），
   前台 Service `isForeground=true`。
2. 在聊天页按**系统返回键**（不是 App 内的返回）→ Activity 结束。
3. `ps` 复查：**`pi` 子进程消失**，但 `com.pipocket.pipocket` 主进程仍在，
   且 `EngineForegroundService` 依然 `isForeground=true`（通知栏仍在）。
4. 重新进入 App → 聊天页显示「启动引擎后可用」，模型 chip 是 `…`。

也就是说：**引擎死了，但保活通知还挂着**，UI 与真实状态不一致。

## 影响

- 用户"退出一下再回来"，引擎已经没了，但界面/通知暗示它还在跑 → 误导。
- 前台 Service 存在的意义就是"别让系统杀引擎"，结果引擎自己先死了，保活形同虚设。

## 初步判断（待验证）

`EngineForegroundService` 只保住了 **App 进程**，没保住 **Dart 侧的 `Process` 句柄**：
Activity 结束时 Flutter engine 被销毁 → `EngineService` 的 `_proc` 随之丢失，
而 `pi` 子进程默认会随父进程/进程组清理而退出（或被子进程退出监听逻辑主动处理）。

需要确认的分叉点：
1. Activity 销毁时 Flutter engine 是否被销毁（`FlutterActivity` 默认 `shouldDestroyEngineWithHost=true`）。
2. `EngineService` 是否在 Activity 销毁路径上被动过（`stop()` / dispose）。
3. `pi` 是被系统连同进程组杀掉，还是被 App 主动 kill。

## 验收标准

- [ ] 定位到确切的杀进程路径（日志 + `ps` 时间线）
- [ ] 返回键退出后重新进入，引擎状态与 UI 一致（要么引擎还活着，要么 UI 明确显示已停止 + 通知栏同步消失）
- [ ] 前台 Service 与引擎生命周期绑定：引擎不在时不得继续显示"运行中"通知
- [ ] 真机验证：返回 → 重进 → 发一条消息能正常跑

## 被什么阻塞

无。优先级 **P1** —— 不影响单次使用，但会让"引擎在跑"这个状态长期不可信。

## 发现途径

ISSUE-023 / ISSUE-025 真机验证时，为收起软键盘误按系统返回键而暴露（见 2026-09-20 日志）。
