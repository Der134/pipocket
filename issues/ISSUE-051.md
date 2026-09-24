# ISSUE-051 PiPocket ↔ Termux 桥：在设备上用 AI 做安卓开发（phase-50，已实现并真机验证）

> 起因：用户要在安卓设备上直接用 PiPocket 的 AI 做安卓开发（2026-09-23 拍板走 Termux 路线）。
> 结果：**端到端跑通** —— AI 从零建 Java 工程 → 设备内构建 APK → 拉起系统安装器 →
> 装机运行（真机截图确认界面为 AI 写的文案 `Hello AI from PiPocket`）。

## 【做什么】

### A. PiPocket 侧（桥）

`am` CLI 从 App UID 调用有两个死路（真机实测）：

| 命令 | 报错 | 原因 |
|---|---|---|
| `am startservice … RunCommandService` | `Error: Can't start from invalid source: <uid>` | `am` 把调用方包名硬编码为 `com.android.shell`，与 App UID 不匹配 |
| `am start -a VIEW -d file://…apk` | `Permission Denial: package=com.android.shell does not belong to uid=<uid>` | 同上 |

真机探针实验（`com.pipocket.bridgeprobe`）证明：**原生 `Context.startService` /
`startForegroundService` 可以正常拉起 Termux 服务**（App 持有 RUN_COMMAND 时）。

因此实现 `TermuxBridgeReceiver`（`app/.../TermuxBridgeReceiver.kt`），两个动作：

- `com.pipocket.pipocket.TERMUX_RUN`：原生启动 Termux `RunCommandService`
  （`--es path` / `--esa args` / `--es workdir`）
- `com.pipocket.pipocket.INSTALL_APK`：`FileProvider`（authority
  `com.pipocket.pipocket.fileprovider`）+ content:// 拉起系统安装器（`--es apk`）

AI 用 `am broadcast` 触发（同 App 内广播，接收器受签名级权限保护）。**`--user 0` 必须显式写**：
App UID 调 `am broadcast` 默认 user -2，会被跨用户权限检查拒绝（AI 实测发现）。

Manifest 变更：`com.termux.permission.RUN_COMMAND`、`REQUEST_INSTALL_PACKAGES`、
自定义签名权限 `com.pipocket.pipocket.permission.TERMUX_BRIDGE`、接收器、FileProvider。
启动/安装失败会写 `/sdcard/AndroidDev/.bridge/bridge.log`（供 AI 排错）。

### B. Termux 侧：`~/bin/android-build.sh`（入库：`ondevice-android/android-build.sh`）

- 入参项目目录；产出 `<项目>/build/app-debug.apk`；日志 `<项目>/.build/build.log`；
  退出码 `<项目>/.build/last_exit`（0 成功；11~18 对应各步骤）
- 流水线：aapt（资源 + R.java，`-I /system/framework/framework-res.apk`）→ javac
  （`-bootclasspath $PREFIX/share/java/android.jar`）→ d8 → aapt add dex → zipalign → apksigner
- debug keystore 固定在 `~/.android/debug.keystore`（不存在则生成）
- 关键坑：Termux 的 `android.jar` 只有 class **没有框架资源** → aapt 必须用设备自带
  `/system/framework/framework-res.apk` 当 `-I`

### C. 共享工作区 `/sdcard/AndroidDev`（入库：`ondevice-android/`）

- `template/`：最小 Java 工程模板（manifest + res + src）
- `.pi/skills/android-dev/SKILL.md`：pi 0.85.1 从 **cwd 的 `.pi/skills/`** 加载项目级 skill
  （源码确认：`loadSkills` 只查 cwd，不向上遍历），教模型：建工程、触发构建（含 `--user 0`）、
  轮询日志、错误码、装包、以及「Java 不能用 lambda（stub android.jar 无 LambdaMetafactory）」
- `README.md`（工作区说明）+ `AGENTS.md`（工作区约定）

## 【验收标准 checkbox】

- [x] `dart analyze` 零问题；逻辑测试全绿（改动仅 manifest + 原生接收器，无 Dart 逻辑）
- [x] 权限生效：PiPocket 能成功调用 Termux（`bridge.log`：`OK fgs …`；对照：`am` CLI 被拒）
- [x] 构建脚本真机 PASS：项目在 /sdcard，产物 `MyApp/build/app-debug.apk`（12,691 B），
      `apksigner verify` v2+v3，`.build/last_exit=0`
- [x] 端到端：AI 从零建 App → 构建 → 安装 → 启动运行（`Hello AI from PiPocket`，截图
      `_scratch/tab_ai_e2e.png`；安装器由 `com.miui.packageinstaller` 拉起）
- [x] 文档同步（本 issue + INDEX + acceptance + progress + 项目记忆）

## 【被什么阻塞】

无。已知限制（如实，已写入 skill 与 `ondevice-android/README.md`）：

- 仅 Java + 框架 API（无 androidx/AAR、无 Kotlin、无 Gradle）
- Java 不能用 lambda / 方法引用（javac + stub android.jar 找不到 LambdaMetafactory）
- Termux 必须保持运行：MIUI/HyperOS 不允许外部冷启动它（`am kill` 后原生 startService
  也拉不起来；Termux 在前台运行过即可）；失败写 bridge.log，AI 会请用户打开一次 Termux
- 安装需用户在系统安装器点确认；PiPocket 需在前台（后台启动 Activity 受限）
- 设备上读不到别的 App 的 logcat（Android 10+ 限制）；调试靠约定写文件

## 事实依据（2026-09-23/24 平板 25053RP5CC 实测）

- Termux 0.119.0-beta.3（DEBUGGABLE）；工具链：openjdk-17/21、ecj、dx、d8、aapt、aapt2、
  apksigner、zipalign（自带）、git、node、npm、python；apt 经 FlClash 代理 `127.0.0.1:7890`
  （设备 DNS 直连不通，首轮 47 个 .deb 由 PC 代下后本地安装）
- 探针 App（debuggable + RUN_COMMAND）三路对照：
  `native startService` ✅ / `native startForegroundService` ✅ / `am startservice` ❌
  → 命令确实在 Termux 执行（`~/probe_native_svc.txt`、`~/probe_native_fgs.txt`）
- Termux 首次拒绝执行的原因：`RunCommandService requires allow-external-apps … true`
  → 写入 `~/.termux/termux.properties` 并让 Termux 进程重载后通过
- 端到端产物：`/sdcard/AndroidDev/MyApp/build/app-debug.apk`；bridge.log 两条
  `OK fgs …` / `OK install …`；装机后启动截图
- 环境坑：MIUI 的 `adb install` 要求「USB 安装」开关 + **屏幕解锁**（锁屏时
  `INSTALL_FAILED_USER_RESTRICTED`）

## 手机端补录（2026-09-25 01:0x–01:5x，OPPO PMA110 / ColorOS）

平板跑通后，同一套桥在手机上**从来没通过**。拆下来是两个独立问题，第一个是 PiPocket 的真 bug：

### 1）`com.termux.permission.RUN_COMMAND` 是运行时权限，App 从不申请（已修，v1.0.3）

`dumpsys package permissions` 两台机器都是 `prot=dangerous`，也就是**运行时权限**——
manifest 里写 `uses-permission` 并不会自动生效。平板那台是当时用 `adb shell pm grant`
授上的（`dumpsys package com.pipocket.pipocket` 里 `granted=true`），而 ColorOS 直接拒绝
shell 的 grant：`SecurityException: Neither user 2000 nor current process has
android.permission.GRANT_RUNTIME_PERMISSIONS`。结果手机上的桥永远抛
`SecurityException: Not allowed to start service ... without permission com.termux.permission.RUN_COMMAND`，
而 App 侧一声不吭，AI 只看到"广播发出去了但没有输出"。

修法（`BridgePermissionActivity` + 接收器 catch）：捕获 SecurityException 后拉起一个透明
Activity 弹系统授权框，用户点「允许」→ 原样重发那条 TERMUX_RUN 广播（带 `perm_prompted`
标记防环）。真机时序：`FAIL SecurityException` → `PROMPT runtime permission` → 用户点允许
→ `OK fgs`，全链路不需要 AI 重试第二轮。

### 2）ColorOS Hans 冻结 Termux：桥发得出、命令跑不了（未解，需用户设置）

授权修好之后 `bridge.log` 已经是 `OK fgs`，但 Termux 侧什么都不执行。logcat 抓到了原因：

```
01:40:01 OplusHansManager: freeze uid: 10486 com.termux pids: [15918, 12092] scene: LcdOn
01:40:01 OplusBinderProxy: proxyBinder uid: 10486 pkg: com.termux proxy: true calling: OFreezer
01:40:46 ActivityManager: Broadcasting TERMUX_RUN …   ← 接收器正常执行，startForegroundService 不抛异常
```

Termux 退后台 **5~25 秒**就被冻结，冻结期间 `startForegroundService` 被**静默丢弃**：
既不排队（事后把 Termux 唤回前台也不会补发），也没有任何通知/日志。试过的绕法全部无效：

| 绕法 | 结果 |
|---|---|
| `dumpsys deviceidle whitelist +com.termux` | 照冻 |
| `am set-standby-bucket com.termux 10`（ACTIVE） | 照冻 |
| Termux 内 `termux-wake-lock`（PARTIAL_WAKE_LOCK） | 照冻（Hans 仍 add wakelock 后冻结） |
| 触发后立刻把 Termux 切回前台 | 冻结前发出的请求不补发，`.build/` 始终不出现 |
| `cmd appops set … RUN_ANY_IN_BACKGROUND allow` | shell 无 `MANAGE_APP_OPS_MODES`，ColorOS 拒绝 |
| 从 adb 直接发桥广播 | 接收器要签名级权限，adb 拿不到 → 静默丢弃（连 bridge.log 都不写） |

结论：**手机上要跑构建路线，必须用户自己在系统设置里给 Termux 放行后台**（设置 → 电池/应用启动管理
→ Termux → 允许后台活动 + 自启动）。这是设备策略，不是 App 能绕的；SKILL.md 与 AGENTS.md 已写明判据
（`OK fgs` 但 30 秒无 `last_exit` = Termux 被冻结）。

### 手机端依赖与端到端（本轮实测）

- apt **直连可用**（`packages-cf.termux.dev` 1 秒拿到索引），不需要平板当年的代理/离线 deb 方案。
- `setup-phone-dev.sh` 装上：openjdk-17（默认 java 走 21.0.12）、ecj、aapt、d8、dx、apksigner、
  zipalign、aidl、git、kotlin 2.4.20；脚本自拷贝到 `~/bin`。**`aapt2` 在 Termux repo 无包**
  （平板那台有）→ 手机的 Gradle 路线还差这一环，轻量路线不受影响。
- 端到端：`android-build.sh` 七步全过 → `/sdcard/AndroidDev/PhoneDemo/build/app-debug.apk`（672KB）
  → `INSTALL_APK` 广播 → 系统安装器（点「允许 PiPocket 安装应用」）→ 装好并启动，界面显示
  "KOTLIN · ON-DEVICE · BUILD"。构建那一步本轮是直接敲在 Termux 里跑的（被上面的冻结挡住），
  安装那一步走的是桥。
- 引擎沙箱里**没有 `bash`**（`bash xxx.sh` → exit 127）：pi 的 bash 工具跑在 App 进程里，
  只有 `/system/bin/sh`。给它的指令要写成 `sh <file>` 或直接一条 `am` 命令。

### 2b）换包对照 + 一次误判的更正（03:0x–03:2x）

为了排除"手机 Termux 包本身有问题"，把平板那台 **debug 签名的同名 APK**（0.119.0-beta.3，
签名 `db86cf3c` vs 手机 release `7c3fcce`）装到了手机（卸载重装，依赖靠 `setup-phone-dev.sh`
30 秒装回）。结论：**换包没有任何差异**，桥依旧停在 `OK fgs` 无产物。

真正的分水岭是这条对照：

| 触发方 | Termux 状态 | intent | 结果 |
|---|---|---|---|
| PiPocket 接收器（App UID） | 后台（会被 Hans 冻结） | `act=com.termux.RUN_COMMAND` | `startForegroundService` 不抛异常，但 `onStartCommand` **从未被调用**（logcat 里 Termux 侧零日志） |
| Termux 自己 `am`（前台） | 前台 | 同上 + `-a` | **`INNER5_OK` 写出**，命令真的执行了 |

也就是说：**这台手机的 RUN_COMMAND 执行链本身完全正常**（bash 起、参数对、能写 /sdcard），
唯一断点是「从后台 App 跨进程投递到被冻结的 Termux」。

⚠️ 中途我误判过一次"Termux 连自己调用都不执行"，原因是 `am start-foreground-service -n 组件`
**不带 `-a` 时 action 是 null**，Termux 直接回 `Invalid intent action to RunCommandService: null`。
而且这条 errmsg 默认看不见——要把 `/data/data/com.termux/shared_prefs/com.termux_preferences.xml`
里的 `log_level` 从 1 改成 2（debug 版可 `run-as` 直接改）才会打全。
教训：**给 Termux 写任何自测脚本，`-a com.termux.RUN_COMMAND` 不能省**，
且"没日志"不等于"没执行"，先确认日志级别。

### 2c）放行后手机端端到端 PASS（2026-09-25 03:33–03:39）

用户在系统设置给（重装后的）Termux 放行后台活动后，Hans 的行为从"丢弃"变成"按需解冻"：

```
03:33:03.330 OplusHansManager: unfreeze uid: 10493 com.termux pids: [10571] reason: StartService
03:33:03.333 Termux.RunCommandService: onStartCommand     ← 桥的投递到了
03:33:03.351 Termux.TermuxService: onStartCommand         ← 第二跳（真正执行）也到了
03:33:03     === android-build 2026-09-25 03:33:03 ===    ← build.log 头部与 onStartCommand 同秒
03:33:13.332 OplusHansManager: freeze uid: 10493 com.termux pids: [10571, 13820, 14054]
```

链路：**聊天里一句话 → pi 的 bash 工具发 TERMUX_RUN → 接收器 → RunCommandService →
android-build.sh 七步 → `build/app-debug.apk`(672KB) → `INSTALL_APK` 广播 → 系统安装器 →
`com.example.myapp` 装好并启动**（firstInstallTime 03:37:56，界面 "KOTLIN · ON-DEVICE · BUILD"）。

⚠️ 但手机上还剩一个真实体验问题：构建跑到第 5~6 步时 Hans **又把它冻住了**（连 bash/java 子进程
一起），构建是**暂停而不是失败**——把 Termux 切回前台后 15 秒内跑完 `[7/7] apksigner` → `BUILD OK`。
所以手机侧操作规范写进 skill：**触发构建后把 Termux 留在前台直到 `last_exit` 出现**，
否则一条 Kotlin 构建（正常 30~120 秒）会挂在那里看起来像卡死。
