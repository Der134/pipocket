---
name: android-dev
description: Build and install a Java or Kotlin Android APK entirely on this device. Use when the user asks to create, modify, build, or install an Android app in this workspace. Covers project layout, the Termux build bridge, error handling, and installing the result.
---

# Android 开发（设备内构建）

本机没有 Gradle，构建由 Termux 工具链完成（aapt → javac/kotlinc → d8 → zipalign → apksigner）。
支持 **Java 和 Kotlin**（Kotlin 2.4 已装，stdlib 自动打进 dex）。
你（AI）负责写代码 + 触发构建 + 读日志修错 + 让用户装包。

## 环境事实

- 工作区根：`/sdcard/AndroidDev`（通常就是当前 cwd）
- 构建脚本（Termux 侧）：`/data/data/com.termux/files/home/bin/android-build.sh <项目目录>`
- 构建日志：`<项目>/.build/build.log`；退出码：`<项目>/.build/last_exit`
- 产物：`<项目>/build/app-debug.apk`（debug 签名，可直接安装）
- 编译用 **API 36** 的 android.jar（`/sdcard/AndroidDev/.tools/android-36.jar`），minSdk 24 / targetSdk 28
- 只支持 **Java/Kotlin + 框架 API**（无 androidx / AAR / Gradle）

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
- 本机读不到其它 App 的 logcat：装好后让用户描述现象/截图
- 需要用户操作时（装包确认、授权），明确告诉用户要做什么
