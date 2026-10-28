# PiPocket 安装指南

> 版本：**v1.4.4 / 253**（**单 App**：包名 `com.pipocket.pipoc`，应用标签 PiPocket；22 套主题运行时可切换，默认 21 PiPoC 暖白）
> 更新日期：**2026-10-28**
> 交付记录：`releases/VERSIONS-v1.4.4.md`；架构与决策见仓库根 `README.md` 与 `DECISIONS.md`。

> 已更正（2026-10-28）：原文停留「v1.1.10 / 122，双风格两个 APK（PiPoC / PiPoG），两个独立包名可同时安装」。
> 该形态已由 **D22（2026-10-09）合并为单 App** 取代：只有一个包 `com.pipocket.pipoc`，双风格降级为**运行时可切换的主题**
> （21 = PiPoC 暖白默认 / 22 = PiPoG 深色）。依据：`app/android/app/build.gradle.kts:31,63-65`（`applicationId = "com.pipocket.pipoc"`，
> 「原 pipoc/pipog 双 flavor 已删除，构建不再需要 --flavor」）；`app/pubspec.yaml:19` = `version: 1.4.4+253`。

## 1. 交付物

| 项 | 说明 |
|----|------|
| 安装包 | `releases/pipocket-v1.4.4-arm64-release.apk` · **77,876,582 B** · sha256 `60c6f7c4…7eca2c`（已签名） |
| 商店包 | 本版**未打 AAB**；v1.4.3 的 `pipocket-v1.4.3-arm64-release.aab`（88,411,790 B / `9e49e56f…3164d`）仍为最近一份（Play 提审材料仍待补） |
| 包名 / 版本 | `com.pipocket.pipoc` · versionCode **253** · versionName **1.4.4** |
| 签名 | 自签名证书 CN=PiPocket，SHA-256 `450abf95a807d7e4d39fe6dc8dec8f37c60b7fe5402c2891c0df6c6f4310b556`；与历史版本同证书 ⇒ **可覆盖升级、保留数据**。keystore 在 `releases/pipocket-release.keystore`（已 gitignore，**务必自行备份**，丢失将无法覆盖升级） |
| 内嵌引擎 | ARM64 **Node 26.4.0** + **pi 1.3.0**（RPC 模式，资产 **assetVersion 12**）+ bash 工具链 + **内置 npm 11.19.0**（`npm.tgz` 3.39 MB） |
| 系统要求 | Android 7.0（API 24 / minSdk 24）及以上；targetSdk 36 |
| CPU 架构 | **仅 arm64-v8a 有完整引擎**。APK 内 `armeabi-v7a` / `x86_64` 只含插件附属库（`libdartjni.so`、`libdatastore_shared_counter.so`），**没有** `libnode.so` / `libbash.so` ⇒ 32 位或 x86 设备装上也起不了引擎 |
| 目标设备 | Xiaomi Pad 7S Pro（25053RP5CC，Android 16 / HyperOS）与 OPPO PMA110（360×792dp 窄屏，Android 16 / ColorOS 16）均有真机交付记录 |

> ⚠️ 自 v1.2.0 起**不再有 `pipoc-` / `pipog-` 前缀的产物**。历史双包（`releases/pipoc-v1.1.10-…apk` 等）保留在盘上仅作留档，
> 与当前单包**不同包名、不可互相覆盖**，也不迁移数据。

## 2. 安装方式

### 2.1 adb 安装（推荐，开发/验收用）

```powershell
# 多台设备同时连接时必须指定 serial
#   小米平板：02888C1205441540     OPPO 手机：3B1647011PA00000
adb -s 02888C1205441540 install -r releases/pipocket-v1.4.4-arm64-release.apk
adb -s 3B1647011PA00000 install -r releases/pipocket-v1.4.4-arm64-release.apk

# 开发期 debug 包（构建类型 debug 同样用发布证书签名，可覆盖安装 release 且保留数据）：
#   flutter build apk --debug --target-platform=android-arm64
adb -s 02888C1205441540 install -r app/build/app/outputs/flutter-apk/app-debug.apk
```

> `adb install -r` 不会清数据。覆盖前后可用 `dumpsys package com.pipocket.pipoc | Select-String firstInstallTime` 复核
> —— **`firstInstallTime` 未变 = 数据保留**（本项目历次交付的验收判据之一）。

### 2.2 从源码构建（可选）

```powershell
# ⚠️ 必须先钉 JDK 22：PATH 上的 Oracle JDK 27 会打断 Gradle 的 jlink/JdkImageTransform，
#    构建失败时横幅只给一段 AGP 提示，容易误判。
$env:JAVA_HOME="C:\Program Files\Java\jdk-22"
cd app

# 合并后（D22，2026-10-09 起）：**单包构建，不带 --flavor**
flutter build apk --release --target-platform=android-arm64
# 商店包：flutter build appbundle --release --target-platform=android-arm64

# 产物：build/app/outputs/flutter-apk/app-release.apk（约 74.2MiB / 77.8MB）
```

> - **必须前台运行**：构建放到后台任务会被约 2 分钟看门狗静默掐断，且 Gradle 文件锁失败。
> - 本仓库推荐用**镜像目录**构建（robocopy 同步到 `F:\workspace\pipocket-rel-build\app`，排除
>   `build/ .dart_tool/ .gradle*/ key.properties local.properties`），且 **robocopy 与 flutter build 分两条命令**。
> - 镜像首次构建若报 pub.dev 不可达：先 `flutter pub get --offline`，之后加 `--no-pub`。
> - 构建失败会留下**上一版旧产物**（`app-release.apk` 仍是旧文件）⇒ 复制进 `releases/` 前必须核对
>   sha256 与上一版**不同**、且输出含 `Built build`。

### 2.3 手动安装

把 APK 拷贝到手机/平板，用文件管理器点击安装。首次安装需允许「安装未知来源应用」。

## 3. 首次启动

1. **引擎落盘**：首次启动后进引擎页点「安装引擎资产」，把内嵌的 node 引擎与 pi 资产解压到 App 私有目录，
   耗时约 1~2 分钟（仅一次）；装完点「启动引擎」。
2. **录入 API Key**：设置 → 供应商凭证（目录共 38 家，如 DeepSeek），粘贴供应商 API Key。
   - Key 写入 App 私有目录 `auth.json`，**绝不明文回显**；凭证状态只显示「已配置 / 未配置」。
   - ⚠️ pi 在**启动时**才读 `auth.json` / `models.json` ⇒ 录 Key 或改 Base URL 后**需重启引擎**才生效。
3. **通知权限（Android 13+）**：引擎启动后会请求通知权限，用于显示「Pi 引擎运行中」的常驻通知
   （前台服务保活所需）。拒绝不影响引擎运行，但通知不可见。
4. **验证引擎**：引擎状态卡显示 node / pi 版本与「运行中」即就绪。

> ⚠️ **升级须知（assetVersion 11 → 12，v1.4.1 起）**：覆盖安装新 APK 后**首次启动会提示「引擎资产已过期」**。
> 这是既有防线（ISSUE-032）的**预期行为**：在引擎页先停止引擎、再点「重装引擎资产」，过期提示条消失后引擎才能启动。
> **API Key、会话数据、工作区不受影响。**

## 4. 权限说明

| 权限 | 用途 |
|------|------|
| `INTERNET` | 调用供应商 LLM API |
| `FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_SPECIAL_USE` | 保持内嵌引擎在后台存活，切 App 不中断会话（常驻通知） |
| `POST_NOTIFICATIONS` | Android 13+ 显示上述常驻通知（前台服务可见性要求） |

- **App 不申请任何存储权限**（无 `MANAGE_EXTERNAL_STORAGE`、无读写外部存储）。工作区固定为 App 专属外部目录
  `/sdcard/Android/data/com.pipocket.pipoc/files`（无需权限）；系统里的其他目录经 **SAF 选目录 → 一次性拷贝**导入
  （D30 / v1.4.2）；导出走系统「另存为」。
- App **不申请**相机、通讯录、定位等与功能无关的权限；**不收集任何遥测**。

## 5. 卸载与数据

- 卸载 App 会同时删除其私有目录下的引擎资产、会话记录与 `auth.json`（含 API Key）。
- 如需保留会话，请先在会话列表使用「导出 HTML」（v1.4.2 起走系统「另存为」选择保存位置）。
- 早期 `com.pipocket.pipocket`（v1.0.x）与 `com.pipocket.pipog`（v2 双 App 期）均**不再交付**：包名不同，
  **不会覆盖安装、旧数据也不迁移**，可自行卸载。

## 6. 常见问题

| 现象 | 处理 |
|------|------|
| 引擎状态卡在「启动中」 | 杀掉 App 重进（触发重新落盘）；仍不行则在系统设置里清除应用数据（会清 key 与会话） |
| 提示「引擎资产已过期」 | 引擎页先停止引擎 → 点「重装引擎资产」，完成后重新启动 |
| 提问报供应商错误 | 检查 key 是否录入、额度是否充足、网络是否可访问供应商 API；改过 key/baseUrl 需重启引擎 |
| 切后台会话中断 | 确认系统未限制 PiPocket 后台活动（小米：设置→应用→省电策略→无限制）；ColorOS 另有电池白名单入口（引擎页可拉起） |
| 装上了但引擎起不来（32 位 / x86 设备） | 本包引擎仅 arm64-v8a，请换 64 位 ARM 设备 |
| 旧工作区提示「已不可用」 | v1.4.2 的 SAF 迁移提示：原 `/sdcard/...` 工作区在新权限模型下不可读，需重新选择并导入目录 |

## 规范依据

`docs/install.md` 属过程明细层（三层文档权威：根十文档 → `pipocket/docs/` → `archive/`），
冲突时以工作区根 [PROJECT.md](../../PROJECT.md) / [CHANGELOG.md](../../CHANGELOG.md) 为准。
