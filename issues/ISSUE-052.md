# ISSUE-052 设备端 Kotlin 支持（档 1）：kotlinc + API36 android.jar（phase-51，真机验证 PASS）

> 起因：用户要「在平板上用 pi/deepseek 直接开发安卓」，档 1 = 无 Gradle 流水线补 Kotlin 与现代 API。
> 结果：**Kotlin/Java 双回归真机 PASS**，Kotlin App 装机运行（界面文本由 Kotlin lambda 生成）。
> 桥路径（PiPocket AI 触发）待用户验收。

## 【做什么】

### A. Termux 侧工具
- 安装 `kotlin` 2.4.20（apt；代理未开时 PC 代下 87.7MB .deb → `/data/local/tmp` → `dpkg -i`）
- 部署编译 stub 到共享存储 `/sdcard/AndroidDev/.tools/`：
  - `android-36.jar`（PC SDK `platforms/android-36`，26.5MB）替代 Termux 自带 API 24 级旧 stub
  - `core-lambda-stubs.jar`（build-tools 36.0.0，16.7KB）—— javac 编译 lambda 必需（AGP 同款做法）

### B. `android-build.sh`（升级，Java/Kotlin 双支持）
- 步骤：aapt → javac（有 .java 时）→ kotlinc（有 .kt 时）→ d8 → aapt add → zipalign → apksigner
- Kotlin：`kotlinc -jvm-target 1.8`，classpath 含 javac 产物（**Kotlin 可调 Java；反向不支持**）；
  `kotlin-stdlib.jar` 一并 d8 进包；`classes*.dex` 兜底多 dex
- 新退出码 **19 = kotlinc 失败**；`TOOLS` 可环境变量覆盖（便于无 /sdcard 挂载环境测试）
- `AJAR` 缺失时回退 Termux 旧 stub（向后兼容）

### C. skill / 模板 / 约定
- `SKILL.md`：Kotlin 流程、错误码 19、混编方向限制、Kotlin 构建轮询建议（30s 起、最多 3 分钟）
- 新增 `template-kotlin/`（MainActivity.kt 用 lambda 验证）
- `AGENTS.md`、`README.md`、`template/README.md` 同步（Kotlin 已支持；Gradle/androidx 仍不做）

## 【验收标准 checkbox】

- [x] Kotlin 安装：`kotlinc -version` → `kotlinc-jvm 2.4.20 (JRE 21.0.12)`
- [x] Kotlin 构建：`template-kotlin` → `last_exit=0`，APK 672,147 B，v2+v3 签名
- [x] Java 回归 + lambda：`template` + LambdaProbe → `last_exit=0`，APK 12,691 B（与 phase-50 一致）
- [x] 装机运行：`adb install` Success → 界面 `KOTLIN · ON-DEVICE · BUILD`（lambda 运行正确，
      `_scratch/tab_kt_e2e.png`）
- [x] 桥路径：PiPocket 里让 pi 用 `template-kotlin` 建 `KotlinDemo` 并构建 →
      `bridge.log: OK fgs` / `OK install`，`last_exit=0`，装机运行（用户实测 +
      `_scratch/tab_kt_bridge_e2e.png`，界面 `来自 PiPocket 的 Kotlin`）
- [x] 文档同步（本 issue + INDEX + acceptance + progress + 项目记忆）

## 【被什么阻塞】

无。桥路径验收已完成（2026-09-24 01:26 用户真机跑通）。

注：桥路径只能由 PiPocket 触发 —— PiPocket 是 release 包（无 run-as），shell 又拿不到
Termux `RUN_COMMAND` 权限（`pm grant` 对未申请的权限无效，实测已证伪）。

## 事实依据（2026-09-24 小米平板 25053RP5CC 实测）

- Termux：`kotlin 2.4.20`（dpkg 离线装）；kotlinc 首次运行有 jansi `libc.so.6` 警告（无害）
- 构建日志（Kotlin）：`[2/7] javac (1 files)` = R.java；`[3/7] kotlinc (1 files)`；
  d8 后 APK 672KB（stdlib 进包）
- 构建日志（Java）：`[2/7] javac (3 files)`（R.java + MainActivity + LambdaProbe）
- 环境坑：`run-as com.termux` 读/写都碰不了 `/sdcard`（存储挂载隔离）；
  Termux（untrusted_app）写不了 `/data/local/tmp`（SELinux `shell_data_file`）；
  中转必须 `/data/local/tmp`（shell 写）→ Termux 私有目录（run-as 写）
- 测试可复用路径：`TOOLS=/data/local/tmp/<dir> ~/bin/android-build.sh <项目>`（Termux UID 直跑）
- 桥路径证据（2026-09-24）：`bridge.log` 01:25:50 `OK fgs … KotlinDemo`、01:26:31 `OK install`；
  `KotlinDemo/.build/last_exit=0`；APK 672,147 B（01:26）；用户界面实测 + `_scratch/tab_kt_bridge_e2e.png`
