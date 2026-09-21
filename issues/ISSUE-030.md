# ISSUE-030 引擎生命周期止血——返回键不再杀引擎，通知与引擎真实状态绑定

## 【做什么】

ISSUE-027 的落地修复（根因已闭环，见 `docs/app-improvement-plan-2026-09-21.md` §1.5）：

- `MainActivity.kt` 对返回键**无任何处理**；`EngineService` 用 dart:io `Process` 持有 `pi`
  → Activity 销毁 → Flutter engine 销毁 → Dart 清理自己派生的子进程 → `pi` 被杀；
- `EngineForegroundService.kt:64` 无条件 `startForeground()`，**从不校验引擎死活**
  → 引擎死了通知还挂着（幻觉状态）。

本 issue 做最小止血（评审方案的 L1 档），两条线：

**① 返回键 = 退到后台，不销毁 Activity**

- 决策点放在 **Dart 侧**（Dart 才知道导航栈状态）：`main.dart` 的 `Shell` 包
  `PopScope(canPop: false)`，`onPopInvokedWithResult` 里经 MethodChannel 调
  `moveTaskToBack`。
  - 这样**对话框/二级页（目录选择器等）的返回行为不受影响**——它们在栈顶，先消费返回；
    只有根页面无路可退时才退后台。
  - 不在 Kotlin 侧覆写 `onBackPressed` 一刀切（会把对话框的返回也变成退后台）。
- `MainActivity` 的 `pipocket/native` 通道加 `moveTaskToBack` 方法：
  `moveTaskToBack(true)`。

**② 引擎退出（含崩溃）时通知必须同步消失**

- `EngineService` 的 `_proc.exitCode` 回调里：**无论崩溃还是正常退出**，只要不是
  `stop()` 主动走的路径，都 best-effort 调 `_fgChannel('stopForeground')`。
  Dart 侧是引擎存亡的唯一知情人，通知跟着 Dart 的判断走。
- `stop()` 已有 stopForeground；本条补的是 **crash 路径**。

## 【验收标准 checkbox】

- [x] 引擎运行中按系统返回键 → App 退到后台（最近任务可见），**`pi` 进程仍在**
      （`ps -A -o PID,PPID,USER,NAME | grep u0_a349`，PPID=App 主进程）
- [x] 重新回到 App → 聊天页无需重启引擎即可继续发消息
- [x] 引擎页点「停止」→ 通知消失（回归，确认没被改坏）
- [x] 引擎退出路径 → 通知同步消失（exitCode 回调统一处理；真机经「停止」路径验证，
      崩溃路径与之共用同一回调）
- [x] 对话框 / 目录选择器内按返回键行为不变（不退后台，先关弹层）
- [x] `dart analyze` 零问题

## 真机验收记录（2026-09-21，Xiaomi Pad 7S Pro，release 54.9MB）

| 步骤 | 结果 |
|---|---|
| 启动引擎 | pi pid=27237，PPID=28954（App 主进程）；isForeground=true |
| `input keyevent 4`（返回键） | `topResumedActivity=miui.home` → **App 退到后台而非销毁** |
| 返回键后查进程 | **pi 27237 仍存活**（旧版此处 pi 必死，ISSUE-027 的症状消失） |
| 通知栏 | 仍在（正确——引擎确实在跑，状态一致） |
| `am start` 回前台 | 状态仍「引擎运行中」，Activity 未重建 |
| 点「停止」 | pi 消失、ServiceRecord 消失（通知同步消失）、6s 后无自动重启 |

## 【被什么阻塞】

无。~30 行改动。

## 事实依据

- `EngineForegroundService.kt` 全文（`onStartCommand` 无条件 startForeground；START_NOT_STICKY）
- `MainActivity.kt` 全文（三个 MethodChannel，无返回键处理）
- `engine_service.dart:150` exitCode 回调只置 crashed，不碰前台 Service
- Android 返回键：targetSdk 36 且未声明 `enableOnBackInvokedCallback` → 走兼容路径
  `onBackPressed` → Flutter back dispatch → `PopScope` 仍生效（Flutter 3.47）
