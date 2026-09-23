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
