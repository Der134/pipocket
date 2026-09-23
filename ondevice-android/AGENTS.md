# AndroidDev 工作区约定

- 本目录用于在设备上开发 Android App（Java/Kotlin + 框架 API，或 Gradle + androidx）。
- 构建走 Termux 桥，命令与流程见 `.pi/skills/android-dev/SKILL.md`（先读它）。
- 新工程从 `template/`（Java 轻量）、`template-kotlin/`（Kotlin 轻量）、
  `template-gradle/`（Gradle + androidx）或 `template-compose/`（Jetpack Compose）拷贝，
  不要从零手写目录结构。
- 构建产物在 `<项目>/build/app-debug.apk`，安装需要用户点确认。
- 简单 App 优先轻量路线（快）；要 androidx/标准工程才用 Gradle（首次构建要下载依赖）。

## 禁删清单（Termux 私有目录，删了要重装/重下）

以下路径**任何清理动作都不要碰**（包括未来会话里的临时脚本）：

- `~/.gradle` —— Gradle 依赖缓存（约 900MB；删了下次构建要重下几百 MB）
- `~/android-sdk` —— Gradle 用的伪 SDK（可由 `~/bin/setup-gradle-sdk.sh` 重建，但没必要删）
- `~/bin` —— 构建脚本（android-build.sh / gradle-build.sh / setup-gradle-sdk.sh）
- `~/.android/debug.keystore` —— debug 签名密钥（删了重新生成新 key，已装 App 无法覆盖升级）

清理测试工程时只删明确的项目目录；不要 `rm -rf ~/`，也不要按通配符批量删 Termux home。

