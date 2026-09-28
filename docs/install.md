# PiPocket 安装指南

> 版本：**v1.1.5（117）**（B1 纯本机架构，双风格两个 APK：PiPoC / PiPoG，无需电脑、无需 Termux）
> 更新日期：**2026-09-28**

## 1. 交付物

| 项 | 说明 |
|----|------|
| 安装包 | `releases/pipoc-v1.1.5-arm64-release.apk`（PiPoC 暖白，70,355,989 B，sha256 `F799C745…A1A49`）/ `releases/pipog-v1.1.5-arm64-release.apk`（PiPoG 深色，70,343,989 B，sha256 `85656A85…81EA`），均已签名；上一版 v1.1.4 / v1.1.3 / v1.1.2 / v1.1.1 / v1.1.0 同名保留；开发期自行构建 `app-<flavor>-debug.apk` |
| 包名 | `com.pipocket.pipoc`（PiPoC）/ `com.pipocket.pipog`（PiPoG）——两个独立 App，可同时安装、数据互不相通 |
| 签名 | 两个 APK 为同一自签名证书 CN=PiPocket（SHA-256 `450abf95…10b556`，与 v1.1.4/v1.1.1 一致），故可同签名覆盖升级、保留数据；keystore 在 `releases/pipocket-release.keystore`（已 gitignore，**务必自行备份**，丢失将无法覆盖升级） |
| 体积 | 内嵌 node 26.4.0 ARM64 引擎 + pi 0.87.1（资产 assetVersion 5）+ bash 工具链；v1.1.5 含「旋转丢引擎页回执」修复（ISSUE-067） |
| 系统要求 | Android 7.0（API 24 / minSdk 24）及以上，仅 arm64-v8a（targetSdk 36） |
| 目标设备 | Xiaomi Pad 7S Pro（25053RP5CC，Android 16 / SDK 36）+ OPPO PMA110 手机端 **360×792dp** 窄屏（Android 16 / ColorOS 16）实测通过（v1.1.5 双 flavor 覆盖安装、会话与凭证保留） |

> ⚠️ debug 与 release 签名不同，**不能互相覆盖安装**。从 debug 换 release 需先卸载
> （会清空 App 私有数据：API Key、会话记录），重装后重新录入 key。

## 2. 安装方式

### 2.1 adb 安装（推荐，开发/验收用）

```powershell
# 多台设备同时连接时必须指定 serial
#   小米平板：02888C1205441540     OPPO 手机：3B1647011PA00000
adb -s 02888C1205441540 install -r releases/pipoc-v1.1.5-arm64-release.apk   # PiPoC（暖白）
adb -s 02888C1205441540 install -r releases/pipog-v1.1.5-arm64-release.apk   # PiPoG（深色）

adb -s 3B1647011PA00000 install -r releases/pipoc-v1.1.5-arm64-release.apk   # 手机同理

# 开发期 debug 包（`flutter build apk --debug --flavor pipoc|pipog`）：
adb -s 02888C1205441540 install -r app/build/app/outputs/flutter-apk/app-pipoc-debug.apk
```

### 2.2 从源码构建（可选）

```powershell
# ⚠️ 必须先钉 JDK 22：PATH 上的 Oracle JDK 27 会打断 Gradle 的 jlink/JdkImageTransform，
#    两个 flavor 都会构建失败（横幅只给一段 AGP 提示，容易误判）。phase-81 交付轮踩过。
$env:JAVA_HOME="C:\Program Files\Java\jdk-22"
cd app
flutter build apk --release --flavor pipoc --target-platform=android-arm64   # PiPoC
flutter build apk --release --flavor pipog --target-platform=android-arm64   # PiPoG
# 产物：build/app/outputs/flutter-apk/app-<flavor>-release.apk（约 67MB）
```

### 2.3 手动安装

把 APK 拷贝到手机/平板，文件管理器点击安装（要哪个风格就拷哪个，两者可同时安装）。首次安装需允许「安装未知来源应用」。

## 3. 首次启动

1. **引擎落盘**：首次启动后在引擎页点「安装引擎资产」，把内嵌的 node 引擎与 pi 资产解压到 App 私有目录，耗时约 1~2 分钟，仅一次；装完点「启动引擎」。
2. **录入 API Key**：设置 → 供应商凭证（38 家目录里选一家，如 DeepSeek），粘贴供应商 API Key。
   - Key 写入 App 私有目录 `auth.json`，**绝不明文回显**；
   - 凭证状态只显示「已配置/未配置」。
3. **验证引擎**：引擎状态卡显示 node/pi 版本与「运行中」即就绪。

## 4. 权限说明

| 权限 | 用途 |
|------|------|
| 网络 | 调用供应商 LLM API |
| 前台服务（specialUse） | 保持内嵌引擎在后台存活，切 App 不中断会话 |
| 存储（可选） | 选择共享存储作为工作目录时需要；用 App 私有目录则不需要 |

App **不申请**相机、通讯录、定位等与功能无关的权限。

## 5. 卸载与数据

- 卸载 App 会同时删除该 App 私有目录下的引擎资产、会话记录与 `auth.json`（含 API Key）；PiPoC / PiPoG 各自独立，`pm clear com.pipocket.pipoc`（或 `com.pipocket.pipog`）只清掉对应的那一个。
- 如需保留会话，请先在会话列表使用「导出 HTML」。
- v1.0.x 的旧包 `com.pipocket.pipocket` 自 v1.1 起不再交付：新包名与旧包不同，**不会覆盖安装旧版，旧数据也不迁移**（旧包可自行卸载）。

## 6. 常见问题

| 现象 | 处理 |
|------|------|
| 引擎状态卡在「启动中」 | 杀掉 App 重进（触发重新落盘）；仍不行则在系统设置里对**对应的那个 App**（PiPoC 或 PiPoG）清除应用数据 |
| 提问报供应商错误 | 检查 key 是否录入、额度是否充足、网络是否可访问供应商 API |
| 切后台会话中断 | 确认系统未限制 PiPocket 后台活动（小米：设置→应用→省电策略→无限制） |
