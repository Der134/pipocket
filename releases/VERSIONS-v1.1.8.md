# PiPocket 交付版本清单 — v1.1.8 (120)

> 本文件是**唯一入库的交付记录**：`releases/*.apk` 按仓库约定被 `.gitignore`（第 9 行）排除，
> 二进制不入库（每个 70MB 级），因此哈希与校验口径以此文件为准。
> 生成时间：2026-09-29 02:13（tb-build / task-27）。哈希由 tb-build 在落盘后**逐字节复算**
> （构建输出 ↔ `releases/` 交付副本比对相等）；Lead 如需独立复算，以本表为基准。

## 1. 版本

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.8 / 120** |
| 来源 | `app/pubspec.yaml:19`（`version: 1.1.8+120`）、`app/lib/app_version.dart:11,14`（`kAppVersion='v1.1.8'` / `kAppVersionCode=120`） |
| 包名 | `com.pipocket.pipoc`（PiPoC）、`com.pipocket.pipog`（PiPoG） |
| minSdk / targetSdk / compileSdk | 24 / 36 / 36 |
| ABI | 归档声明 `arm64-v8a`（插件 AAR 另带 `armeabi-v7a`/`x86_64` 的少量 `.so`，见 `badging` 输出） |

## 2. 产物与哈希

| 文件（工作区路径） | 字节数 | SHA-256 |
|---|---|---|
| `releases/pipoc-v1.1.8-arm64-release.apk` | 70,357,349 | `E5725B7F6BF10E68B9356779B0C3AE67549F1717865A2966582E2DAB8A183D42` |
| `releases/pipog-v1.1.8-arm64-release.apk` | 70,345,517 | `4851899E9F8844A49D8CD5B3F8030FB1A0EB0512DB22CCD1CE98ADA4363D6637` |

**签名**（两 flavor 同一证书，`apksigner verify --print-certs`）：

```
Signer #1 certificate DN: CN=PiPocket, OU=Personal, O=PiPocket, L=Unknown, ST=Unknown, C=CN
Signer #1 certificate SHA-256 digest: 450abf95a807d7e4d39fe6dc8dec8f37c60b7fe5402c2891c0df6c6f4310b556
```

与 v1.1.1 / v1.1.4 / v1.1.5 / v1.1.6 / v1.1.7 的签名一致 ⇒ 同签名覆盖安装保留数据。

## 3. 构建口径（可复现）

- 私有副本构建（不在仓库内）：`F:\workspace\tb81-build4`，`robocopy` 同步 `pipocket\app`（**包含 `.dart_tool` 与 `pubspec.lock`**，否则会触发联网 `pub get`；本机 `HTTPS_PROXY=127.0.0.1:7897` 已失效）。
- 环境：`JAVA_HOME=C:\Program Files\Java\jdk-22`（**必须钉住**；PATH 上的 Oracle JDK 27 会打断 Gradle jlink）、`GRADLE_USER_HOME=F:\workspace\.gradle-home-tb`、`GRADLE_OPTS=-Dorg.gradle.workers.max=1 -Dorg.gradle.vfs.watch=false`。
- 命令（前台、`--no-pub`）：`flutter build apk --release --flavor pipoc|pipog --target-platform=android-arm64`。
- 耗时：pipoc 164.3s（Gradle 自报 162.2s）、pipog 80.0s（77.2s），合计 244.3s；**未命中 Gradle 锁、未触发 `pub get`**（构建期间另有会话在跑，java 进程数 0→2，但无锁等待）。
- **源码冻结校验**：构建前后对 `pubspec.yaml` / `app_version.dart` / `chat_page.dart` / `chat_reducer.dart` / `error_attribution.dart` / `main.dart` / `app/build.gradle.kts` 逐一比对 SHA-256 ⇒ **0 drift**（构建输入未被并发改动）。

## 4. 验证状态（截至本文件生成）

| 项 | 结论 |
|---|---|
| 版本闸门 | `aapt2 dump badging`：`com.pipocket.pipoc`/`pipog` 均 **versionCode=120 / versionName=1.1.8** |
| 签名 | `apksigner`：`450abf95…10b556`（两包一致） |
| 宿主机闸门 | `dart analyze` → No issues found（tb-fix task-25 执行）；纯逻辑测试 **19/19** 通过（tb-build 在 `tb81-build4` 副本独立复跑，0 FAIL） |
| F3（ISSUE-072）静态证据 | `git diff --stat app/lib/chat_page.dart` = **+38 / −4**；统计条改订阅共享 `engineSelfTestReceipt`（`addListener`/`removeListener`）、`_selfTestBarText` 32 字符截断防溢出；`libapp.so` 内含 `v1.1.8` 常量 |
| 平板真机（Xiaomi Pad 7S Pro） | ✅ **F3 真机复验全 PASS（2026-09-29，tb-dev task-26 B，v1.1.8/120）**：安装 sha256 `E5725B7F…A183D42` 一致、`install -r` **Success**（2.7s）、**120 / 1.1.8**、rail `v1.1.8`、关于卡 `PiPocket v1.1.8 (120)`、会话与「已配置 3 家」保留。**①断网失败**：聊天页统计条 `自检失败：网络不可达或超时 → 检查网络；若用了自定义 Base…`（**旧 `5.6s ✓` 不再出现**；截断 = 32 字 + `…`）；**②联网成功**：hero 与统计条**同为** `上次自检 1.7s ✓`（**`IDENTICAL = True`**）；**③四栏同屏**：统计条/引擎面板「已加载」/面板按钮三处同为 `1.7s ✓`（**直接反证旧反例 1.9s vs 5.6s**）；**④旋转**竖→横→竖不回退；**⑤冷启动**仍显示 SP 上次成功值；**⑥溢出回归**：`logcat -d` **283,828 行**、`overflowed` / `RenderFlex` **0 命中**，统计条右边界竖 **2086 < 2136** / 横 **2327 < 3200**。模型调用 2 次；本轮自检测试会话已删。证据 `_scratch/tb81/f3-verify/TASK26B_REPORT.md`、`b9_final_state.txt` |
| 手机真机（OPPO PMA110） | ✅ **装机 PASS（2026-09-29，ph-runner task-28）**：产物 sha256 `E5725B7F…A183D42` 一致 → `install -r` **Success** → **120 / 1.1.8**；`firstInstallTime` 未变（**未 `pm clear`/`uninstall`**）；**会话 4 条**与「**已配置 3 家**」保留；关于卡 `PiPocket v1.1.8 (120) · pi 0.87.1 · node 26.4.0（内嵌）`。四页（引擎/会话/聊天/设置）× 竖横回归无裁切/重叠，`logcat -d` **7159 行** `overflowed` / `RenderFlex` **0 命中**（注：release 包通常不打印 RenderFlex 溢出，此项只作「无显式报错」证据）。证据 `_scratch/ph-takeover/REPORT.md` §2/§7、`install-v1.1.8.txt`、`dump-25/29-*.xml`、`sheet-*.png`。**O5 图片附件：已由 task-30 复核为 PASS（视觉模型）** —— 手机 picker **39 个 id**（`opencode-go/*` **33** 个）中**唯一带 `vision`** 的是 `opencode-go/deepseek-v4-flash-vision-exp`；换到该模型后逐字母读出随机码 `Z-Q-7-MARBLE-4419`、三图形**颜色+位置+朝向全对**、连「底部说明行被右边缘裁切」都对 ⇒ **图片通道成立**；task-28 在**文本模型**下记的 FAIL **更正为「模型无视觉能力所致」**（「App 未真正发出图片字节」分支被排除）。**次要问题**：文本模型下 App 仍写「（附件：图片，已作为视觉输入）」且不提示（已登记 `ISSUE-028` 附注）。⚠️ 平板 phase-78 的 O5 PASS 用的是**同一视觉模型但不同设备/探针图** ⇒ **两处分别标注**。另：手机侧清理 **78 删 / `/sdcard` 根目录仅剩 10 个用户文档**；`screen_off_timeout` 已还原 **1800000**（+ `stay_on_while_plugged_in=15`）。证据 `_scratch/ph-takeover/A-O5-vision-evidence.md`、`A-model-ids.txt`、`C-cleanup-evidence.md`、`B-timeout-restore.md`、`D-evidence.md` |
| 未覆盖 | 本版未做「APK ↔ HEAD mtime」全量对账（v1.1.0~v1.1.7 一贯缺口，见 `docs/acceptance.md` §6 O1） |

> ⚠️ 本节的「验证状态」栏在 tb-dev 平板复验完成后**由 task-29 更新**（写入 F3 的逐字原文与 PASS/FAIL）。

## 5. 与上一版的关系

- `releases/` 中 v1.0.x ~ v1.1.7 全部保留，未删除（含 v1.1.7 及其清单 `VERSIONS-v1.1.7.md`）。
- v1.1.8 相对 v1.1.7 的唯一功能改动：**F3（ISSUE-072）** —— 聊天页统计条此前独立读一次 SP、不订阅共享回执，
  导致自检失败后仍显示旧 `上次自检 Ns ✓`、成功后也不刷新；本版改为订阅 `engineSelfTestReceipt` 同源刷新，
  并按 32 字符截断显示（完整回执仍在引擎页 hero 副标题）。`_selfTest()` 同步补了同源写入（task-25）。
  另有版本号 bump（119 → 120）。
