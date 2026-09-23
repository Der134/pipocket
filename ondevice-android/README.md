# 设备端安卓开发（PiPocket + Termux，ISSUE-051/052/054）

在安卓设备上用 PiPocket 的 AI（pi coding agent）写 Android App，**构建与安装全部在设备内完成**，
不需要电脑。两条路线：

- **轻量**（`android-build.sh`）：Java/Kotlin + 框架 API，5~60 秒出包
- **Gradle/AGP**（`gradle-build.sh`）：标准工程 + androidx（AAR/资源合并），首次 1~2 分钟

## 组成

| 文件 | 作用 | 部署位置 |
|---|---|---|
| `android-build.sh` | 轻量构建流水线（aapt → javac/kotlinc → d8 → zipalign → apksigner），日志/退出码落盘 | Termux `~/bin/android-build.sh` |
| `gradle-build.sh` | Gradle/AGP 构建（/sdcard 工程暂存到私有目录，产物回写），日志/退出码落盘 | Termux `~/bin/gradle-build.sh` |
| `setup-gradle-sdk.sh` | 组装 Gradle 用伪 SDK（platform 36 + build-tools 36 + licenses），幂等 | Termux `~/bin/setup-gradle-sdk.sh` |
| `.pi/skills/android-dev/SKILL.md` | 教 AI 选路线 / 建工程 / 触发构建 / 读错误 / 装包 | 工作区 `/sdcard/AndroidDev/.pi/skills/android-dev/` |
| `template/` | 最小 **Java** 轻量模板 | 工作区 `/sdcard/AndroidDev/template/` |
| `template-kotlin/` | 最小 **Kotlin** 轻量模板 | 工作区 `/sdcard/AndroidDev/template-kotlin/` |
| `template-gradle/` | **Gradle + androidx + Kotlin** 模板 | 工作区 `/sdcard/AndroidDev/template-gradle/` |
| `template-compose/` | **Gradle + Jetpack Compose** 模板（版本已锁） | 工作区 `/sdcard/AndroidDev/template-compose/` |
| （共享存储）`.tools/android-36.jar` | 编译用 API 36 android.jar（26.5MB） | `/sdcard/AndroidDev/.tools/` |
| （共享存储）`.tools/core-lambda-stubs.jar` | javac 编译 lambda 所需（AGP 同款，16.7KB） | `/sdcard/AndroidDev/.tools/` |
| （共享存储）`.tools/sdk-meta/` | 伪 SDK 元数据（platform/build-tools/licenses，PC 侧从 SDK 复制） | `/sdcard/AndroidDev/.tools/` |

PiPocket 侧（已随 App 内置，见 `issues/ISSUE-051.md`）：

- 权限：`com.termux.permission.RUN_COMMAND`（需 `pm grant` 或用户授权）、
  `REQUEST_INSTALL_PACKAGES`
- `TermuxBridgeReceiver`：AI 用 `am broadcast` 触发，原生代码以本 App 身份启动
  Termux 的 RunCommandService（`am startservice` / `am start` 会因包名归属被系统拒绝）
- `FileProvider`（authority `com.pipocket.pipocket.fileprovider`）：content:// 拉起系统安装器

## 一次性准备

1. **Termux**（GitHub/F-Droid 版）：`pkg install openjdk-17 aapt aapt2 apksigner d8 ecj zipalign`
   （工具链明细与安装过程见 `docs/progress.md` phase-50；离线环境可用 PC 代下 .deb 再本地安装）
   - Kotlin（ISSUE-052）：`pkg install kotlin`（2.4.20，87.7MB .deb，依赖 openjdk-21；
     代理不通时同样走「PC 代下 → `dpkg -i`」，注意 `run-as` 进程读不了 `/sdcard`，
     .deb 要放 `/data/local/tmp`）
2. Termux `~/.termux/termux.properties` 写入 `allow-external-apps=true`，并让 Termux 进程重载
   （`termux-reload-settings` 或重启 Termux）
3. Gradle 路线（ISSUE-054，可选）：
   ```
   apt-get -o Acquire::http::Proxy=false -o Acquire::https::Proxy=false install -y gradle aidl
   ~/bin/setup-gradle-sdk.sh          # 组装 ~/android-sdk（幂等；--force 重建）
   ```
4. 部署脚本与工作区：
   ```
   adb push android-build.sh gradle-build.sh setup-gradle-sdk.sh /data/local/tmp/ \
     && run-as com.termux cp /data/local/tmp/{android-build.sh,gradle-build.sh,setup-gradle-sdk.sh} ~/bin/
   adb push .pi /sdcard/AndroidDev/ && adb push template template-kotlin template-gradle /sdcard/AndroidDev/
   adb push .tools/sdk-meta /sdcard/AndroidDev/.tools/
   ```
5. PiPocket 授权：`adb shell pm grant com.pipocket.pipocket com.termux.permission.RUN_COMMAND`
6. PiPocket「引擎」页把工作目录设为 `/sdcard/AndroidDev`，重启引擎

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

Gradle 工程把上面 `android-build.sh` 换成 `gradle-build.sh` 即可（触发/轮询/安装方式完全一致）。

## 限制（如实）

- 轻量路线：仅 Java/Kotlin + 框架 API（无 androidx/AAR）；混编只支持 Kotlin 调用 Java；
  Kotlin 构建 30~120s
- Gradle 路线（ISSUE-054）：支持 androidx；**Compose 已支持**（`template-compose`，
  ISSUE-055，版本锁：compose 插件 2.2.10 / UI 1.11.4 / material3 1.4.0）；
  **NDK / 多模块 / release 签名未验证**；
  首次构建需下载依赖（1~2 分钟）；AGP 9 内置 Kotlin（不要加 kotlin-android 插件）；
  aapt2 必须走 `android.aapt2FromMavenOverride`
- Termux 需保持运行（MIUI/HyperOS 不允许外部冷启动它；被冻结时让用户打开一次 Termux）
- 安装需用户在系统安装器上点确认（Android 安全模型如此）；MIUI 的 adb 安装可能被拦，
  走 `/sdcard/Download` 手点或 PiPocket 安装桥
- 设备上读不到别的 App 的 logcat；调试靠约定写文件
- 构建资源：Termux 侧约 2.6GB（含 kotlin/gradle/伪 SDK/Gradle 缓存 ~750MB），工作区在共享存储
