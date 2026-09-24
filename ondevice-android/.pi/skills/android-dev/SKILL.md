---
name: android-dev
description: Build and install a Java or Kotlin Android APK entirely on this device. Use when the user asks to create, modify, build, or install an Android app in this workspace. Covers project layout, the Termux build bridge, error handling, and installing the result.
---

# Android 开发（设备内构建）

本机有两条构建路线（都在 Termux 里完成，无需电脑）：

| 路线 | 适用 | 脚本 | 能力 |
|---|---|---|---|
| 轻量（默认） | 框架 API 就够 | `~/bin/android-build.sh` | Java/Kotlin + 框架 API；无 androidx |
| Gradle/AGP | 要 androidx/标准工程 | `~/bin/gradle-build.sh` | AGP 9 + Kotlin + androidx（AAR/资源合并） |
| Compose | 要 Jetpack Compose UI | `~/bin/gradle-build.sh` | 同上 + Compose（用 `template-compose`，版本已锁） |

你（AI）负责写代码 + 触发构建 + 读日志修错 + 让用户装包。

## 环境事实

- 工作区根：`/sdcard/AndroidDev`（通常就是当前 cwd）
- 构建脚本（Termux 侧）：`~/bin/android-build.sh`（轻量）/ `~/bin/gradle-build.sh`（Gradle）
- 构建日志：`<项目>/.build/build.log`；退出码：`<项目>/.build/last_exit`
- 产物：`<项目>/build/app-debug.apk`（debug 签名，可直接安装）
- 轻量路线编译用 **API 36** 的 android.jar（`.tools/android-36.jar`），minSdk 24 / targetSdk 28
- Gradle 路线用伪 SDK `~/android-sdk`（已就绪，别动；`~/bin/setup-gradle-sdk.sh --force` 可重建）

## 标准流程

1. 新建工程：`cp -r template MyApp`（Java）或 `cp -r template-kotlin MyApp`（Kotlin）；也可修改现有工程
2. 写代码：`AndroidManifest.xml` / `res/` / `src/**.java` 或 `src/**.kt`（包名按需修改，目录要同步）
3. 触发构建（**必须用这条广播命令**；`am startservice` 会被系统拒绝，不要用）：
```
am broadcast --user 0 -n com.pipocket.pipocket/.TermuxBridgeReceiver -a com.pipocket.pipocket.TERMUX_RUN --es path /data/data/com.termux/files/usr/bin/bash --esa args "-c,/data/data/com.termux/files/home/bin/android-build.sh /sdcard/AndroidDev/MyApp" --es workdir /sdcard/AndroidDev/MyApp
```
   - **`--user 0` 不能省**：App UID 调 `am broadcast` 默认 user -2，会被跨用户权限检查拒绝
   - 原理：PiPocket 的 TermuxBridgeReceiver 收到广播后，以本 App 身份原生启动 Termux 的
     RunCommandService（`am` CLI 的包名/UID 不匹配会被系统拒，实测报 "invalid source"）
   - 参数规则：`--esa args` 按逗号分隔 → 参数里**不能有逗号**；`-c` 与脚本体是同一个参数
   - 启动失败会写 `/sdcard/AndroidDev/.bridge/bridge.log`；若 30 秒内 `last_exit` 都没出现，
     多半是 Termux 被系统冻结 → 请用户打开一次 Termux 再重试
   - **`bridge.log` 已经是 `OK fgs` 但 `last_exit` 永远不出现**（手机 ColorOS 上实测）：
     Termux 退后台 5~25 秒会被 Hans 冻结，此时 `startForegroundService` 被**静默丢弃**，
     不排队、把 Termux 唤回前台也不会补发。唯一解是请用户到
     设置 → 电池 / 应用启动管理 给 Termux 开「允许后台活动 + 自启动」，然后重跑这条广播。
     别反复重试，也别自己 `sleep` 等它。
   - **放行之后手机上还剩一步要盯**：放行只是让 Hans 在收到 StartService 时解冻
     （logcat 里 `unfreeze … reason: StartService`），但构建跑到第 5~6 步它**会再冻一次**，
     连 bash/java 子进程一起挂起 —— 构建是**暂停不是失败**，把 Termux 切回前台十几秒就继续跑完。
     所以手机上触发构建后要先告诉用户：「这一两分钟把 Termux 留在前台别切走」，
     再轮询 `last_exit`。平板（HyperOS）没这个问题。
   - 你自己（引擎的 bash 工具）跑在 App 进程里，**没有 `bash`，只有 `/system/bin/sh`**：
     广播命令直接执行，或 `sh <脚本文件>`；写 `bash xxx.sh` 会 exit 127。
   - **bridge.log 里出现 `SecurityException ... without permission com.termux.permission.RUN_COMMAND`**：
     这是 Termux 的**运行时权限**没授（`dumpsys` 实测它是 dangerous 级，不是 signature）。
     PiPocket 会自动弹一次系统授权框 → 告诉用户点「允许」，授权成功后桥会自动重发这条广播，
     不需要你重跑；如果用户错过了弹窗，让他到 设置 → 应用 → PiPocket → 权限 里手动允许
     （部分国产 ROM 的 adb `pm grant` 会被拒，别指望命令行兜底）
4. 轮询结果（构建异步；纯 Java 约 5~30 秒，含 Kotlin 约 30~120 秒）：
```
sleep 20; cat /sdcard/AndroidDev/MyApp/.build/last_exit; tail -n 60 /sdcard/AndroidDev/MyApp/.build/build.log
```
   - `last_exit` 不存在 = 还在构建；`0` = 成功；非 0 = 失败（见错误码）
5. 安装（拉起系统安装器，需要用户在设备上点确认）：
```
am broadcast --user 0 -n com.pipocket.pipocket/.TermuxBridgeReceiver -a com.pipocket.pipocket.INSTALL_APK --es apk /sdcard/AndroidDev/MyApp/build/app-debug.apk
```
   - 若没弹出安装器：确认 PiPocket 在前台（后台启动 Activity 受限），或让用户到文件管理器手动点装

## Gradle 工程（标准 Android 工程，支持 androidx）

**什么时候用**：用户要 androidx / Material / 标准 Android 工程结构，或工程里已有
`settings.gradle.kts`。只需要框架 API 的简单 App 用上面的轻量路线（更快）。

1. 新建：`cp -r template-gradle MyGradleApp`（改 `namespace`/`applicationId` 与包目录）；
   **要 Jetpack Compose 就用 `cp -r template-compose MyComposeApp`**（版本已锁，别升级依赖）
2. 触发构建（与轻量路线同一条桥，只换脚本）：
```
am broadcast --user 0 -n com.pipocket.pipocket/.TermuxBridgeReceiver -a com.pipocket.pipocket.TERMUX_RUN --es path /data/data/com.termux/files/usr/bin/bash --esa args "-c,/data/data/com.termux/files/home/bin/gradle-build.sh /sdcard/AndroidDev/MyGradleApp" --es workdir /sdcard/AndroidDev/MyGradleApp
```
   - 工程在 `/sdcard` 时会自动暂存到 Termux 私有目录构建，产物回写 `<项目>/build/app-debug.apk`
3. 轮询（**首次构建要下载依赖 1~2 分钟；增量 10~30 秒**）：
```
sleep 60; cat /sdcard/AndroidDev/MyGradleApp/.build/last_exit; tail -n 80 /sdcard/AndroidDev/MyGradleApp/.build/build.log
```
4. 安装：同轻量路线（`INSTALL_APK` 广播）

**硬性约定（改了会坏）**：
- **不要加 `org.jetbrains.kotlin.android` 插件**：AGP 9 内置 Kotlin，加了直接报错
- 不要删 `gradle.properties` 里的 `android.aapt2FromMavenOverride`（AGP 自带的 aapt2 是 x86_64）
- **`template-compose` 的版本别动**：compose 插件必须 = AGP 内置 Kotlin 版本（2.2.10）；
  Compose UI 1.11.4 是 compileSdk 36 的上限（1.12+ 要 37）；material3 1.4.0 / activity-compose 1.11.0
- Compose 构建更慢（首次含下载约 1 分钟、增量 20~60 秒），APK 约 10MB——别当成卡死
- NDK / 多模块不支持
- 依赖下载需要设备能访问 google()/mavenCentral()（直连或代理）；下载失败就回退轻量路线
- **Gradle 需要 127.0.0.1 回环**：若开着 FlClash 等 VPN 且未放行 Termux，构建会以
  exit 4 失败（脚本自检）。处理：请用户关闭 VPN 或把 Termux 加入分应用代理白名单，然后重试。
  轻量路线（android-build.sh）不受 VPN 影响。

**回退规则**：Gradle 构建失败且 10 分钟内修不好，或用户只要框架 API → 改用
`template` / `template-kotlin` + `android-build.sh`。

## 错误码

| exit | 步骤 | 常见原因 |
|---|---|---|
| 11 | aapt（资源） | AndroidManifest / res 写错、资源名非法、包名不一致 |
| 12 | javac（编译） | Java 语法/类型错误（日志里有文件名与行号）|
| 13 | d8（dex） | 少见（class 版本/输入为空）|
| 14 | aapt add | APK 写入失败 |
| 15 | zipalign | 少见 |
| 16/17/18 | 签名/校验 | keystore 问题 |
| 19 | kotlinc（Kotlin 编译） | Kotlin 语法/类型错误（日志里有文件名与行号）|
| 2 | gradle-build：不是 Gradle 工程 | 工程缺 `settings.gradle.kts`（框架-only 工程请用 `android-build.sh`）|
| 3 | gradle-build：SDK 未就绪 | 跑 `~/bin/setup-gradle-sdk.sh` |
| 4 | gradle-build：回环被 VPN 阻断 | 请用户关 FlClash 或把 Termux 加白名单（Gradle 守护进程要走 127.0.0.1）|
| 11 | gradle-build：assembleDebug 失败 | 看日志里 Gradle 输出（依赖下载/语法/资源错误）|
| 12 | gradle-build：APK 未生成 | 少见（Gradle 报成功但没产物）|

## 注意事项

- 工程必须放在 `/sdcard` 下（Termux 只能读共享存储，读不到 App 私有目录）
- 触发命令的参数**不能含逗号**（广播 extras 按逗号切分）
- 构建失败先读 `build.log` 再改代码，别盲目重试
- 改 manifest 的 `package` 时，`src/` 包目录要同步改
- **Java 可以用 lambda / 方法引用**（构建脚本已按 AGP 同款方式补 `core-lambda-stubs.jar`）；
  Kotlin 也可放心用 lambda（stdlib 会自动 dex 进包）
- 混编（同一工程 Java + Kotlin）：只支持 **Kotlin 调用 Java**；Java 引用 Kotlin 类会编译失败，
  拆分时避免这种方向
- **Kotlin 构建慢**：kotlinc 启动约 20~40 秒属正常，别当成卡死；首次触发后等 30 秒再开始轮询
- Gradle 构建产物路径与轻量路线一致（`<项目>/build/app-debug.apk`），安装命令不用变
- 本机读不到其它 App 的 logcat：装好后让用户描述现象/截图
- **禁删清单**：`~/.gradle`、`~/android-sdk`、`~/bin`、`~/.android/debug.keystore` 都不要清理
  （详见工作区 `AGENTS.md`）；清理测试工程只删明确目录，别用通配符删 home
- 需要用户操作时（装包确认、授权），明确告诉用户要做什么
