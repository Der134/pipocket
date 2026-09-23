# ISSUE-053 设备端 Gradle/AGP 可行性探针（档 3）：全链路 PASS（phase-52）

> 起因：档 1（Kotlin 无 Gradle）完成后，用户拍板上档 3 探针——验证 Gradle + AGP 能否在平板上
> 构建标准 Android 工程（androidx + Kotlin）。
> 结果：**探针全链路 PASS** —— Gradle 9.7.1 + AGP 9.1.0 + 内置 Kotlin + androidx appcompat
> 在 Termux（aarch64）构建成功，APK 装机运行（界面 `AGP + Kotlin + androidx + on-device`）。
> 未做 Compose（下一步可选项，见文末）。

## 【做什么】

探针范围：小工程 + 一个 androidx 依赖 + Kotlin 源码，验证「拼装可用 SDK + AGP 构建 + 装机」。

### A. 工具（Termux）
- `apt install gradle` → **9.7.1**（168MB；代理没开时 apt 会走失效的 127.0.0.1:7890，
  用 `-o Acquire::http::Proxy=false -o Acquire::https::Proxy=false` 直连安装）
- `apt install aidl`（16.0.0.4-2，build-tools 校验必需）
- 直连网络可用（dl.google.com / repo1.maven.org 均 200），**无需代理**即可下 Maven 依赖

### B. 伪 SDK（`~/android-sdk`，71MB）
- `platforms/android-36/`：`android.jar`（26.5MB）+ **`build.prop`** + `core-for-system-modules.jar`
  + `framework.aidl` + `sdk.properties` + 真实 `source.properties`
  （缺 `build.prop` → `Build properties not found for package`）
- `build-tools/36.0.0/`：
  - Termux 软链：`aapt` `aapt2` `aidl` `d8` `dx` `zipalign` `apksigner`
  - 真实文件：`core-lambda-stubs.jar` `runtime.properties` `NOTICE.txt` `lib/d8.jar` `lib/apksigner.jar`
  - 占位（仅过校验）：`dexdump` `split-select` `llvm-rs-cc`（exit 0 脚本）
  - 真实 `source.properties`（缺 aapt/aidl/lib → `Installed Build Tools revision is corrupted`）
- `licenses/`：PC SDK 的 7 个 license 文件

### C. 工程配置（关键三项）
- `local.properties`：`sdk.dir=/data/data/com.termux/files/home/android-sdk`
- `gradle.properties`：
  - **`android.aapt2FromMavenOverride=/data/data/com.termux/files/usr/bin/aapt2`**
    （AGP 从 Maven 下的是 x86_64 Linux 二进制，aarch64 跑不了 → daemon startup failed）
  - `android.useAndroidX=true`、`org.gradle.jvmargs=-Xmx1536m`、`org.gradle.daemon=false`
- **不要加 `org.jetbrains.kotlin.android` 插件**：AGP 9 内置 Kotlin 支持，加了会直接报错
  （`no longer required for Kotlin support since AGP 9.0`）；Kotlin 源码直接放 `src/main/java`

## 【验收标准 checkbox】

- [x] Gradle 9.7.1 安装并可运行（`gradle --version`）
- [x] 伪 SDK 被 AGP 识别（platform 36 + build-tools 36.0.0 校验通过）
- [x] Java + androidx appcompat：`BUILD SUCCESSFUL`，APK 3,220,222 B
- [x] Kotlin（AGP 9 内置）+ androidx：`BUILD SUCCESSFUL`（`compileDebugKotlin` 执行），APK 3,221,563 B
- [x] 离线校验：`aapt dump badging` → `com.example.probe`，compileSdk 36，label `AGP Probe`
- [x] 装机运行：界面 `AGP + Kotlin + androidx + on-device`（androidx 主题生效 + Kotlin lambda 运行，
      `_scratch/tab_agp_kt_probe.png`）
- [x] 文档同步（本 issue + INDEX + acceptance + progress + 项目记忆）

## 【被什么阻塞】

无。探针范围内全部通过。

## 事实依据（2026-09-24 小米平板 25053RP5CC 实测）

- 构建耗时：Java 版 10s、Kotlin 版 15s（**增量**，依赖缓存已热；首次含下载约 1~2 分钟）
- 磁盘占用：`~/.gradle` 666MB + `~/android-sdk` 71MB + 工程 17MB（Termux usr 1.9GB）
- 依赖来源：AGP 9.1.0 与 androidx 从 Google Maven 直连下载成功（该网络环境 DNS 正常）
- 踩坑链（按出现顺序）：
  1. `Failed to find target with hash string 'android-36'` → platform 缺 `build.prop` 等
  2. `Installed Build Tools revision 36.0.0 is corrupted` → build-tools 缺 `aapt`/`aidl`/`lib/*.jar` 等
  3. `AAPT2 Daemon startup failed` → 用 `android.aapt2FromMavenOverride` 换 aarch64 aapt2
  4. `org.jetbrains.kotlin.android` 插件被 AGP 9 拒绝 → 删除插件，走内置 Kotlin
- 未验证：Compose（需额外编译器插件与大量依赖）、AIDL 实际使用、NDK、多模块、签名 release

## 结论与后续选项

**Gradle/AGP 路线在设备上可行**，代价是 ~750MB 环境 + 伪 SDK 拼装 + 三个已知坑。

产品化（若要上）：写 `setup-gradle-sdk.sh` 一键组装伪 SDK + skill 增加 Gradle 构建流程 +
模板工程 + 失败回退到档 1 流水线。另可选：Compose 探针。
