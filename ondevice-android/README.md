# 设备端安卓开发（PiPocket + Termux，ISSUE-051）

在安卓设备上用 PiPocket 的 AI（pi coding agent）写 Java App，**构建与安装全部在设备内完成**，
不需要电脑、不需要 Gradle。

## 组成

| 文件 | 作用 | 部署位置 |
|---|---|---|
| `android-build.sh` | 无 Gradle 构建流水线（aapt → javac → d8 → zipalign → apksigner），日志/退出码落盘 | Termux `~/bin/android-build.sh` |
| `.pi/skills/android-dev/SKILL.md` | 教 AI 建工程 / 触发构建 / 读错误 / 装包（pi 从 cwd 的 `.pi/skills/` 自动加载） | 工作区 `/sdcard/AndroidDev/.pi/skills/android-dev/` |
| `template/` | 最小 Java 工程模板（`cp -r template MyApp` 起步） | 工作区 `/sdcard/AndroidDev/template/` |

PiPocket 侧（已随 App 内置，见 `issues/ISSUE-051.md`）：

- 权限：`com.termux.permission.RUN_COMMAND`（需 `pm grant` 或用户授权）、
  `REQUEST_INSTALL_PACKAGES`
- `TermuxBridgeReceiver`：AI 用 `am broadcast` 触发，原生代码以本 App 身份启动
  Termux 的 RunCommandService（`am startservice` / `am start` 会因包名归属被系统拒绝）
- `FileProvider`（authority `com.pipocket.pipocket.fileprovider`）：content:// 拉起系统安装器

## 一次性准备

1. **Termux**（GitHub/F-Droid 版）：`pkg install openjdk-17 aapt aapt2 apksigner d8 ecj zipalign`
   （工具链明细与安装过程见 `docs/progress.md` phase-50；离线环境可用 PC 代下 .deb 再本地安装）
2. Termux `~/.termux/termux.properties` 写入 `allow-external-apps=true`，并让 Termux 进程重载
   （`termux-reload-settings` 或重启 Termux）
3. 部署脚本与工作区：
   ```
   adb push android-build.sh /data/local/tmp/ && run-as com.termux cp /data/local/tmp/android-build.sh ~/bin/
   adb push .pi /sdcard/AndroidDev/ && adb push template /sdcard/AndroidDev/
   ```
4. PiPocket 授权：`adb shell pm grant com.pipocket.pipocket com.termux.permission.RUN_COMMAND`
5. PiPocket「引擎」页把工作目录设为 `/sdcard/AndroidDev`，重启引擎

## AI 的使用方式（skill 内已写全）

```sh
# 构建（--user 0 不能省；App UID 默认 user -2 会被跨用户权限拒绝）
am broadcast --user 0 -n com.pipocket.pipocket/.TermuxBridgeReceiver -a com.pipocket.pipocket.TERMUX_RUN \
  --es path /data/data/com.termux/files/usr/bin/bash \
  --esa args "-c,/data/data/com.termux/files/home/bin/android-build.sh /sdcard/AndroidDev/MyApp" \
  --es workdir /sdcard/AndroidDev/MyApp

# 轮询：<项目>/.build/last_exit（0=成功）与 .build/build.log

# 安装（拉起系统安装器，用户点确认）
am broadcast --user 0 -n com.pipocket.pipocket/.TermuxBridgeReceiver -a com.pipocket.pipocket.INSTALL_APK \
  --es apk /sdcard/AndroidDev/MyApp/build/app-debug.apk
```

## 限制（如实）

- 仅 **Java + 框架 API**：无 androidx/AAR（缺 AGP 级资源合并）、无 Kotlin、无 Gradle
- Java 代码不能用 lambda / 方法引用（stub `android.jar` 无 `LambdaMetafactory`）
- Termux 需保持运行（MIUI/HyperOS 不允许外部冷启动它；被冻结时让用户打开一次 Termux）
- 安装需用户在系统安装器上点确认（Android 安全模型如此）
- 设备上读不到别的 App 的 logcat；调试靠约定写文件
- 构建资源：Termux 侧约 560MB（openjdk 及依赖），工作区在共享存储
