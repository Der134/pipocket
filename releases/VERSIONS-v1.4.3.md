# PiPocket 交付版本清单 — v1.4.3 (252)

> 生成：2026-10-21。**状态：双端已装 release** —— 手机 03:02:34、平板 03:42:21（均覆盖安装、数据保留）。
> 前置交付 v1.4.2 / 251；本版为 **Play 前台服务（FGS）合规修复**。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.4.3 / 252** |
| release APK | `pipocket-v1.4.3-arm64-release.apk` · **77,847,794 B** |
| release APK sha256 | `0afc0fb51bcdf32bdec2e563bf050617fd3962fa1cdf98035a7c5a6a29d6da97` |
| release AAB（商店用） | `pipocket-v1.4.3-arm64-release.aab` · **88,411,790 B** |
| release AAB sha256 | `9e49e56f477844c0ac7379113ce7d269ba1ba7ddf5d721726a366af74523164d` |
| zip 完整性 | APK / AAB 均 `zipfile.testzip()` = None |
| 引擎 | assetVersion 12 / pi 1.3.0 / Node 26.4.0（未变） |
| 闸门 | `dart analyze` **0**；逻辑测试 **55/55**（新增 `notification_permission_test` 6 断言） |
| 装机 | 双端 **release 1.4.3/252**：手机 2026-10-21 03:02:34、平板 03:42:21；`firstInstallTime` 均未变（数据保留），双端回拉 `base.apk` 同哈希 |

## 2. 本批变更（相对 v1.4.2 / 251）

Play 合规扫描（`play-policy-insights`，报告见
`.scratch/play_policy_insights_88202d87-aa01-45a4-8be8-c67cea737f62/compliance_report.md`）发现 2 个真实的 FGS 问题，本版修复：

1. **Android 13+ 从未请求通知权限** ⇒ 前台服务常驻通知不可见。
   新增 Dart 纯判定 `shouldRequestNotificationPermission(sdkInt, granted)`（API 33+ 且未授权才请求），
   引擎启动后经 `pipocket/engine_fg` 通道读取 `notificationState` 并调用 `requestNotificationPermission`
   （`MainActivity.kt`）；拒绝/异常不影响引擎运行。
2. **START_STICKY 空转** ⇒ 系统杀进程后 Service 自动重启，没有引擎却 `startForeground`（可被判「前台服务空转」）。
   `EngineForegroundService` 改为 **START_NOT_STICKY**，并删除「已被系统停止」的前台分支；系统杀进程后不再自动拉起，
   用户重开 App 由 `engine_active` 标记自动恢复引擎后再进前台。
3. **`specialUse` 说明扩写**：manifest 的 `PROPERTY_SPECIAL_USE_FGS_SUBTYPE` 从 8 词改为完整理由
   （本地子进程、长任务需后台完成、无标准类型适用、通知可见）。

## 3. 验证

### 3.1 本地闸门
- `dart analyze` = `No issues found!`。
- 逻辑测试 **55/55**（TDD：先写 `notification_permission_test` 并观察 RED，再实现；6 条断言全过）。
- APK `aapt dump badging`：`versionCode='252' versionName='1.4.3'`，targetSdk 36 / minSdk 24。
- APK 权限仅 `INTERNET` / `FOREGROUND_SERVICE` / `FOREGROUND_SERVICE_SPECIAL_USE` / `POST_NOTIFICATIONS` + 私有接收器权限。
- manifest 内 specialUse 说明已按新版写入（aapt xmltree 回读逐字命中）。

### 3.2 手机（`3B1647011PA00000`）
- 覆盖装 1.4.3/252（`lastUpdateTime=2026-10-21 03:02:34`，`firstInstallTime=2026-09-26 14:27:43` 未变）。
- **权限弹窗（FACT）**：首次启动弹出「允许 “PiPocket” 向你发送通知?」；点「允许」后
  `dumpsys package` = `POST_NOTIFICATIONS: granted=true`。截图 `shots/134-v143-permission.png`。
- **常驻通知可见（FACT）**：重启 App 后，通知栏出现 **「Pi 引擎运行中 / 正在运行 pi coding agent，点击返回 App」**
  （`dumpsys notification` id=1001，`FOREGROUND_SERVICE|ONGOING`；截图 `shots/137-fgs-notification.png`）。
- **无空转（FACT）**：`am force-stop` 后 3 秒 `dumpsys activity services com.pipocket.pipoc` **无 ServiceRecord**；
  重新打开 App 后引擎自动恢复，Service `isForeground=true foregroundId=1001 types=0x40000000`。
- **零模型调用**；界面花费 `$0.00`。

### 3.3 平板（`02888C1205441540`，2026-10-21 03:42 补装）
- `install -r` 覆盖装 **1.4.3 / 252**（`lastUpdateTime=2026-10-21 03:42:21`，`firstInstallTime=2026-09-26 12:41:19` 未变 ⇒ 数据保留）；
  设备回拉 `base.apk` sha256 = `0afc0fb5…d6da97`，与 `releases/` 一致。
- 启动后引擎运行中（pid 存在，`pi` 子进程），版本 rail 显示 **v1.4.3**。
- `POST_NOTIFICATIONS` = `granted=true`（安装后即为已授权，未捕获权限弹窗）；通知栏可见 **「Pi 引擎运行中」**
  （`dumpsys notification` id=1001，`FOREGROUND_SERVICE|ONGOING`；截图 `shots/140–141-tablet-*`）。
- **无空转（FACT）**：`am force-stop` 后无 ServiceRecord；重开 App 后引擎自动恢复，Service
  `isForeground=true foregroundId=1001 types=0x40000000`，通知记录存在。

## 4. 已知限制 / 未做

- ~~**平板未装 v1.4.3**~~ ⇒ ✅ 已补装（2026-10-21 03:42:21，见 §3.3）。
- ~~**AAB 构建报 strip 失败**~~ ⇒ ✅ **已定位并修复（2026-10-21）**：根因 = SDK 缺 `cmdline-tools`，
  Flutter 用 `apkanalyzer` 复核 AAB 符号时无法定位 build-tools（`Cannot locate latest build tools`），
  于是即使 AAB 内已有 `BUNDLE-METADATA/.../libflutter.so.sym` + `libapp.so.sym` 也判失败。
  已把可用的 `cmdline-tools/latest` 安装到 `D:\Android\sdk` ⇒ `flutter build appbundle` **exit 0**，
  AAB 重新构建后 sha256 **不变**（`9e49e56f…23164d`）。
- **Play Console 提审材料仍未提交**（FGS 声明+演示视频、Data safety、内容分级、商店页/隐私政策 URL）。
  Data safety 建议值见审计报告；FGS 说明可直接复用 manifest 文案。
- 手机通知权限已由本轮测试授予（用户可见状态变化）；如需恢复「未授权」，需在系统设置中关闭。
