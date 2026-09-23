# ISSUE-054 设备端 Gradle 产品化（档 3 落地，phase-53）

> 起因：ISSUE-053 探针 PASS 后用户拍板产品化——让 pi 以后能直接写标准 Android 工程（androidx）。
> 交付：`setup-gradle-sdk.sh`（一键组装伪 SDK）+ `gradle-build.sh`（/sdcard 工程暂存构建）
> + `template-gradle/` + skill/README/AGENTS 更新。
> 真机：setup 重建 PASS；模板工程 `BUILD SUCCESSFUL in 22s`，APK 3,220,906 B。
> 桥路径（PiPocket 触发 /sdcard 工程）待用户用 pi 验收。

## 【做什么】

### A. `setup-gradle-sdk.sh`（Termux `~/bin/`）
- 从共享存储元数据一键组装 `~/android-sdk`（platform 36 + build-tools 36.0.0 + licenses）
- 幂等（`.ready` 标记）；`--force` 重建；`TOOLS` 可环境变量覆盖
- 前置检查：gradle/aidl 未装、元数据缺失 → 明确报错（含直连 apt 安装命令）
- 二进制用 Termux aarch64 软链（aapt/aapt2/aidl/d8/dx/zipalign/apksigner）；
  dexdump/split-select/llvm-rs-cc 占位过 AGP 校验

### B. `gradle-build.sh`（Termux `~/bin/`）
- 与 `android-build.sh` 同一套约定：`<项目>/.build/build.log` + `last_exit` + 产物
  `<项目>/build/app-debug.apk`
- **/sdcard 工程先暂存到 `~/gradle-work/<name>`** 再构建（Gradle 直接跑 FUSE 共享存储不可靠），
  产物回写；已在 Termux 私有目录的工程原地构建
- 用 `setsid` 跑 Gradle（单次守护进程在 adb shell 前台会话下连不上，实测）
- **回环自检**：VPN（FlClash）开着且未放行 Termux 时 127.0.0.1 被阻断 → 提前报 exit 4 +
  处理指引（关 VPN 或把 Termux 加分应用白名单），不再让 AI 看到晦涩的 daemon 报错
- 退出码：0 成功 / 2 非 Gradle 工程 / 3 SDK 未就绪 / 4 回环被阻断 / 11 gradle 失败 / 12 无 APK

### C. `template-gradle/`（工作区）
- AGP 9.1.0 + Kotlin（AGP 内置，不加 kotlin-android 插件）+ androidx appcompat
- `gradle.properties` 两个不能动的键：`android.aapt2FromMavenOverride`（x86_64 aapt2 换 aarch64）、
  `org.gradle.jvmargs`（AGP 需 ~1.5G 堆；配合 gradle-build.sh 的 setsid 模式）

### D. skill / 文档
- SKILL.md：双路线表（轻量 vs Gradle）、Gradle 流程、硬性约定、回退规则、新错误码
- AGENTS.md / README.md / template-gradle/README.md 同步

## 【验收标准 checkbox】

- [x] `setup-gradle-sdk.sh --force` 从零重建 PASS（platform/build-tools/licenses 齐全）
- [x] `gradle-build.sh` 模板工程：`BUILD SUCCESSFUL in 22s`，APK 3,220,906 B，`last_exit=0`
- [x] 回环自检生效：VPN 开着时 exit 4 + 指引（实测）
- [x] 桥路径：pi 用 `template-gradle` 建 `GradleDemo` → 构建 `BUILD SUCCESSFUL in 17s` →
      安装运行（界面 `来自 PiPocket 的 Gradle`，`_scratch/tab_gradle_bridge_e2e.png`；
      `/sdcard` → `~/gradle-work/` 暂存路径同步验证通过）
- [x] 文档同步（本 issue + INDEX + acceptance + progress + 项目记忆）

## 【被什么阻塞】

无。桥路径验收已完成（2026-09-24 02:55 用户真机跑通）。
注意事项：Gradle 构建期间 FlClash VPN 需关闭或放行 Termux 回环（脚本自检 exit 4 会提示）；
Termux 被 HyperOS 冻结时首次广播会静默无输出，打开一次 Termux 重试即可（skill 已写明）。

## 事实依据（2026-09-24 小米平板 25053RP5CC 实测）

- 构建耗时：模板工程 22s（依赖缓存已热；新工程首次含下载 1~2 分钟）
- **VPN 回环阻断**：FlClash VPN 开启期间，Termux 的 127.0.0.1 TCP 全部超时（进程内 socket
  也超时；shell UID 正常）→ Gradle 报 `Could not connect to the Gradle daemon`；
  VPN 关闭 + 启动一次 Termux 后恢复（外网/回环均 200）
- **force-stop 副作用**：`am force-stop com.termux` 会让 Termux 进入 stopped 状态，
  Android 掐掉其网络；启动一次 Termux 即恢复——诊断时别把它当"VPN 残留"
- 磁盘：`~/.gradle` 666MB + `~/android-sdk` 71MB + 暂存工程（`~/gradle-work/`）
- 桥路径证据（2026-09-24 02:55）：`bridge.log` 两次 `OK fgs`（首次 Termux 被冻结静默 ~5 分钟，
  打开 Termux 后重发成功）+ `OK install`；`GradleDemo/.build/last_exit=0`；
  `BUILD SUCCESSFUL in 17s`；APK 3,220,914 B；装机 lastUpdateTime 02:56:18

## 产品化后的使用方式（pi 侧）

```
cp -r template-gradle MyGradleApp        # 改 namespace/包目录
am broadcast --user 0 -n com.pipocket.pipocket/.TermuxBridgeReceiver \
  -a com.pipocket.pipocket.TERMUX_RUN --es path /data/data/com.termux/files/usr/bin/bash \
  --esa args "-c,/data/data/com.termux/files/home/bin/gradle-build.sh /sdcard/AndroidDev/MyGradleApp" \
  --es workdir /sdcard/AndroidDev/MyGradleApp
# 轮询 .build/last_exit（0=成功）；安装同 INSTALL_APK 广播
```
