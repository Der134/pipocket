**FACT 事实｜PiPocket Linux 用户空间实验，2026-11-11。** 用户明确选择按 DSH Go 的用户空间路线实验，原版本保持不变。分支为 `codex/linux-experiment`，起点为 `main` 的 `7182ed947b97aba909dd39858d0ac0455b53262f`；未叠加 1.5 候选，也没有加入独立 Linux 内核。

**FACT 事实｜实验身份独立。** 应用标识为 `com.pipocket.linuxlab`，本轮调试包为 `com.pipocket.linuxlab.debug`，名称为 PiPocket Linux Lab；仅使用调试签名。应用版本声明仍为 1.4.4/253，Pi 资产仍为 12 / Pi 1.3.0。安装目录、配置、会话与原包 `com.pipocket.pipoc` 分开，本轮未复制原版凭据或用户数据，也未修改 DSH Go。来源：本分支 Gradle、资源名、pubspec、引擎清单及任务操作记录。

**FACT 事实｜默认启动规格为 EngineService → PRoot → Ubuntu/glibc → Linux Node → Pi。** 常驻引擎与一次性命令仍分开；工作区绑定到相同绝对路径；引擎配置通过 SettingsManager 写入当前启动对应的 home。旧 Android 版 Node 资产仍保留在本实验包中，但默认进程启动器改用 Linux Node。来源：`app/lib/engine_runtime_deps.dart`、`engine_service.dart`、`settings_manager.dart`、`linux_runtime.dart`、`linux_rootfs.dart`。

**FACT 事实｜运行时取自公开上游。** Ubuntu Base 24.04.5、Node 24.22.1、Termux PRoot 5.1.107.102；没有复制 DSH Go 的应用代码或根文件系统。所有下载来源、来源哈希、原始和修改后的 native 库哈希写入 `app/assets/linux/manifest.json`；相关许可证保留在根文件系统中。没有新增 Dart 依赖。

| 项目 | FACT：本轮固定值 |
|---|---|
| 根文件系统 | `app/assets/linux/rootfs.tar.gz`，77,156,028 字节 |
| 根文件系统 SHA256 | `796dd02e90c8f33c59542af27badc8bbbda8054c9220be54caadc5d4dbdc7686` |
| 解压 tar 大小 | 244,746,240 字节；不等于设备实际占用空间 |
| 来宾工具 | Node/npm/npx、Bash/sh、Ubuntu Base 自带命令 |
| native 库 | libproot、libproot-loader、libtalloc、libandroid-shmem |
| Android 目标版本 | 36；未降低为 DSH Go 的 28 |

**FACT 事实｜安装器先校验再启用。** 压缩包先落本应用私有暂存目录并校验 SHA256，再流式解码和解包；拒绝越界路径、链接循环、链接祖先写入、重复项目及特殊设备，恢复可执行权限后写标记并改名。允许 Linux 上合法的 dpkg 冒号文件名；Windows 整树落盘明确拒绝这类名称，避免替代数据流。真实根文件系统元数据和 Android 模拟器内的完整安装均已核查。来源：安全逻辑测试、`validation-runtime/metadata-result.json`、设备安装标记与权限回读。

**FACT 事实｜停止先请求正常退出。** 普通停止先发送取消消息，再关闭标准输入，让现有 Pi 的输入结束处理执行清理；未在预算内结束时才向本次 PRoot 发退出信号。PRoot 的退出信号会强制清理其跟踪进程，因此不能把该兜底等同数据已正常落盘。宿主停止、重启、真实管道及配置回归最终为 138/138，原先两条失败和修正后的完整复跑日志均保留。来源：`engine_service.dart` 与 `validation-runtime/final-runtime.log`、`final-runtime.json`。

**FACT 事实｜已构建两个独立调试产物。** `pipocket-linuxlab-debug.apk` 使用正常界面入口；`pipocket-linuxlab-probe-debug.apk` 使用 `test/device/linux_runtime_probe.dart`，启动后自动进行不调用模型的本地检查。探针原判据包括 Linux Node/glibc、shell、子 Node、临时文件往返、Pi 版本，以及两轮引擎启动、读取状态和停止；失败即停止后续检查，不把未执行项算通过。

**FACT 事实｜最终本地检查。** `dart analyze` 零问题；`tools/run-logic-tests.ps1` 最终 59/59；`tools/run-runtime-tests.py` 最终 138/138，完整日志和源码哈希保留。正常界面包 198,922,051 字节，SHA256 `686895dd6e4fefd2da52b2bedcb0a41d68dae4df41d85af6469640eaa6d8b2af`；根文件系统和四个 native 库与清单逐项匹配，APK ZIP 校验通过。界面截图及语义树已复读 Node 24.22.1。正常包在最后显示值修正后构建；探针包在此前构建，仅界面显示值不同，引擎、安装和停止代码一致。上述宿主检查及界面观察不表示 Linux Node 执行已通过。

**FACT 事实｜API 36 模拟器的执行检查失败。** 使用本任务专用 x86_64 模拟器及 ARM64 翻译层，三轮检查均未在原定 30 秒内完成。最终冻结探针没有收到 `node-entered` 的输出，清理信号发送成功，但五秒内没有取得进程退出回调；回执明确保留未知退出。根文件系统安装成功不等于 Node/Pi 可用；Pi 版本和后续两轮引擎检查均未执行。最终探针交付副本与设备回拉 APK 哈希一致。来源：`attempt-3/device-result.json`、`attempt-3/identity.json`。

**UNKNOWN 未知｜超时根因及真实 ARM64 可用性。** 该模拟器仍运行 x86 内核，不能仅凭支持 ARM64 应用推断 PRoot 的寄存器跟踪与加载器改写等价于物理 ARM64。本轮没有形成翻译层归因证据；平板随后已从 adb 断开，因此缺少真实 ARM64 安装、执行、停止和资源证据。[Android ARM 翻译说明](https://android-developers.googleblog.com/2020/03/run-arm-apps-on-android-emulator.html)、[精确 PRoot 寄存器实现](https://github.com/termux/proot/blob/v5.1.107.102/src/tracee/reg.c)。

**FACT 事实｜证据身份更正。** 前两轮最初的 `identity.json` 采集了当时正在变化的构建镜像哈希，不能直接绑定设备回执；原记录保留，另附 `identity-correction.json`。第一轮安装包哈希未取得，第二轮已补设备回拉身份。最终冻结探针及普通界面包均改为先固定交付副本，再安装和回拉逐字节核对，不沿用前两轮的身份假设。

**FACT 事实｜本轮范围仍有限。** 根文件系统未加入 Git、Python 或 1.5 候选的完整工具链；DNS 目前是资产固定的 1.1.1.1/8.8.8.8，尚未跟随 Android 系统配置；不支持覆盖升级已有 Linux 根文件系统。本轮没有模型计费请求、联网工具验证、正式签名、正式包覆盖升级或数据迁移验证。

**UNKNOWN 未知｜是否优于当前路径。** 缺少同一物理 ARM64 设备、同一 Pi 和工作区下的工具完成情况、启动时间、内存、停止恢复与数据完整性对照。本实验只建立独立代码路径、可构建产物和可复跑判据，不构成替换原版本或发布通过。

**FACT 事实｜复核结论。** 本轮暴露的合法 POSIX 名称、共享配置路径及关闭管道时序问题已通过真实归档或真实文件/管道回归修正；失败原始证据保留。证据和产物保存在任务交付目录，原主线不吸收本实验改动。

**FACT 事实｜交付位置。** `D:\PiAndroidTemp\deliveries\linux-experiment-20261111-8f31` 保存普通实验包、探针包、REPORT.md、EVIDENCE.zip、APK-IDENTITY.json、PROVENANCE.json 及收尾校验。代码存于原产品仓的独立实验分支；D 盘任务工作树在归档、提交和校验后清理。
