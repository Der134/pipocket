# PiPocket 交付版本清单 — v1.1.7 (119)

> 本文件是**唯一入库的交付记录**：`releases/*.apk` 按仓库约定被 `.gitignore`（第 9 行）排除，
> 二进制不入库（每个 70MB 级），因此哈希与校验口径以此文件为准。
> 生成时间：2026-09-29（phase-84 收尾）。哈希均由 Lead 在落盘后**独立复算**。

## 1. 版本

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.7 / 119** |
| 来源 | `app/pubspec.yaml:19`（`version: 1.1.7+119`）、`app/lib/app_version.dart:11,14`（`kAppVersion='v1.1.7'` / `kAppVersionCode=119`） |
| 包名 | `com.pipocket.pipoc`（PiPoC）、`com.pipocket.pipog`（PiPoG） |
| minSdk / targetSdk / compileSdk | 24 / 36 / 36 |
| ABI | 归档声明 `arm64-v8a`（插件 AAR 另带 `armeabi-v7a`/`x86_64` 的少量 `.so`，见 `badging` 输出） |

## 2. 产物与哈希

| 文件（工作区路径） | 字节数 | SHA-256 |
|---|---|---|
| `releases/pipoc-v1.1.7-arm64-release.apk` | 70,357,213 | `794983A1ACECE793E40FDB9DD1B002BEADD168031491AB41E00B70035BD02E60` |
| `releases/pipog-v1.1.7-arm64-release.apk` | 70,345,473 | `ECFC976DDD508058B7A59ACB40F7B3F1A1BF7CDAE79639C72461B1507FDED2FB` |

**签名**（两 flavor 同一证书，`apksigner verify --print-certs`）：

```
Signer #1 certificate DN: CN=PiPocket, OU=Personal, O=PiPocket, L=Unknown, ST=Unknown, C=CN
Signer #1 certificate SHA-256 digest: 450abf95a807d7e4d39fe6dc8dec8f37c60b7fe5402c2891c0df6c6f4310b556
```

与 v1.1.1 / v1.1.4 / v1.1.5 / v1.1.6 的签名一致 ⇒ 同签名覆盖安装保留数据。

## 3. 构建口径（可复现）

- 私有副本构建（不在仓库内）：`F:\workspace\tb81-build3`，`robocopy` 同步 `pipocket\app`（**包含 `.dart_tool` 与 `pubspec.lock`**，否则会触发联网 `pub get`）。
- 环境：`JAVA_HOME=C:\Program Files\Java\jdk-22`（**必须钉住**；PATH 上的 Oracle JDK 27 会打断 Gradle jlink）、`GRADLE_USER_HOME=F:\workspace\.gradle-home-tb`、`GRADLE_OPTS=-Dorg.gradle.workers.max=1 -Dorg.gradle.vfs.watch=false`。
- 命令（前台、`--no-pub`）：`flutter build apk --release --flavor pipoc|pipog --target-platform=android-arm64`。
- 耗时：pipoc 72.8s、pipog 52.6s（合计 125.4s）。产物与交付副本哈希逐一复核相等。

## 4. 验证状态（截至本文件生成）

| 项 | 结论 |
|---|---|
| 宿主机闸门 | `dart analyze` → No issues found；纯逻辑测试 **19/19** 通过（Lead 于冻结树独立复跑） |
| 平板真机（Xiaomi Pad 7S Pro） | 已装 **1.1.7/119**；rail `v1.1.7`、设置「关于」卡 `PiPocket v1.1.7 (119)` |
| 三合一复验 | **F1**（失败文案跨旋转不回退）+ **F2a**（`原始错误：…` 上屏）+ **F2d**（网络类网络动作） 均 PASS；断网失败态竖/横/转回三档逐字一致 |
| 联网自检成功态 | `上次自检 5.6s ✓` 竖/横/转回三档保留 |
| 回归 | 四栏并置、rail 版本、设置滚到底均正常；`logcat` 216,266 行中 `overflowed\|RenderFlex` **0 命中** |
| 未覆盖 | 本版未做「APK ↔ HEAD mtime」全量对账（v1.1.0~v1.1.7 一贯缺口，见 `docs/acceptance.md` §6 O1） |

## 5. 与上一版的关系

- `releases/` 中 v1.0.x ~ v1.1.6 全部保留，未删除。
- v1.1.6 曾出现「同号不同内容」的两个 118（手机侧与平板验证包各一），本版 **1.1.7** 为两会话改动的**统一重打**，用于消除该歧义。
