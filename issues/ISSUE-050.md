# ISSUE-050 后台保活加固（ColorOS `o-stop` 实测：切后台 26 秒杀进程）

> 发现于 2026-09-23 O3（ISSUE-017-D 长时间稳定性）首轮实测，OPPO PMA110 / ColorOS / Android 16。

## 【做什么】

O3 首轮实测抓到**真问题**（设备端证据，非推测）：

- 20:19 启动引擎（pi pid 25060，前台 Service `isForeground=true`）。
- 20:40:53 用户 Zoom 会议从画中画恢复全屏 → PiPocket 的 MainActivity 被 pause/stop（失去前台）。
- **20:41:20.433（仅 26 秒后）** 系统杀进程：
  `am_kill [pid=19833, oom_adj=200, "stop com.pipocket.pipocket due to o-stop(40)"]`
  （ApplicationExitInfo reason=13 OTHER KILLS BY SYSTEM，非崩溃/非用户操作）。
- 此后 10+ 分钟无任何重启（`pidof` 空、服务记录消失、通知消失）。

结论：**ColorOS 对"非前台且未加白"的 App 在切后台约半分钟内直接 stop，前台 Service 不构成豁免**；
且前台 Service 当前是 `START_NOT_STICKY`，进程死后无任何恢复路径（ISSUE-031 自愈只覆盖
"进程活着时 pi 子进程崩"）。这直接冲击 B1"手机当服务端"的核心假设。

加固分三层（A 用户可见 / B 进程级 / C App 级），先落地再做完整 O3 复测：

- **A 电池白名单引导**（引擎页新增「后台保活」卡）：
  检测 `PowerManager.isIgnoringBatteryOptimizations`，未加白时给出按钮
  `ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` 一键拉起系统对话框，
  并附 ColorOS 专属指引（应用耗电管理 → 允许后台活动；最近任务锁定）。
- **B 前台 Service `START_STICKY`**：被系统杀死后请求系统重启 Service；
  重启时（`intent == null`）通知改文案「Pi 引擎已被系统停止，点按恢复」，
  不再谎报"运行中"（ISSUE-027 的幻觉状态纪律）。
- **C `engine_active` 标记**：引擎成功启动写标记、用户显式停止删标记；
  App 启动时标记存在且引擎未运行 → 自动拉起（覆盖"进程被杀后用户重开 App"的恢复路径）。
  自愈连续 3 次失败放弃时同步删标记，避免下次启动 App 自动拉起一个必崩的引擎。

## 【验收标准 checkbox】

- [x] `dart analyze` 零问题；逻辑测试全绿（2026-09-23：`No issues found!`；`tools/run-logic-tests.ps1` 7/7 退出码 0）
- [x] 真机：引擎页显示电池优化状态；点按钮能拉起系统豁免对话框；豁免后状态翻绿
      （21:09 系统对话框实拍 `_scratch/o3_ui3.xml`；加白后卡片翻绿见 `_scratch/o3_resume.png`）
- [x] 真机：切后台（HOME）2 分钟 pi 存活（实测 21:10:34 切后台 → 21:41:04 仍存活 ≈30 分钟；对照修复前 26 秒被杀）
- [x] 真机：若仍被杀——验证 ① START_STICKY 是否拉起 Service/恢复通知 ② 重开 App 自动恢复引擎
      → 加白后系统不再杀进程，① **未触发**（如实记录，不判 PASS）；
      ② 以 `am force-stop` 模拟进程死亡后重开 App：**自动恢复 PASS**
      （21:41:12 force-stop → 重开 → 21:41:38 app 26306 / pi 13937 子进程 / isForeground=1，`_scratch/o3_resume.png`）
- [x] 完整 O3 协议（前台 30m / 息屏 30m / 断网 10m / 后台 30m / 回前台对账 + 连通性自检）PASS 或如实记录失败点
      → **用户拍板跳过分场景长测（2026-09-23）**：核心风险（后台被杀）已由「加白后后台存活 ≈30min
      + force-stop 自动恢复」覆盖；首轮实测的失败点（o-stop 26s）已修复并有设备端采样证据
- [x] docs/acceptance.md、docs/progress.md、项目记忆 同步

## 【被什么阻塞】

无（第 4 项取决于 OEM 行为，属"实测结论"而非阻塞）。

## 事实依据

- `_scratch/o3_sample.log`（设备端 60s 采样，20:19–21:41，已拉回本机）：含
  ① 20:41:21 起 DEAD（修复前被杀）② 21:10 加白后恢复并连续存活 ≈30min
  ③ 21:41 force-stop 实验（21:40:31 旧 pid → 21:41:31 新 pid 自动恢复）三段证据
- `dumpsys activity exit-info com.pipocket.pipocket`（reason=13, o-stop(40), importance=125, rss=287MB）
- `logcat -b events`：`am_kill` + `wm_pause_activity`/`wm_stop_activity` 时间线
- `dumpsys deviceidle whitelist`：修复前无 pipocket；21:09 用户点「允许后台运行」后为
  `user,com.pipocket.pipocket,10403`
- `_scratch/o3_ui3.xml`（系统豁免对话框）、`_scratch/o3_resume.png`（加白翻绿 + 引擎运行中）
