# AndroidDev 工作区约定

- 本目录用于在设备上开发 Android App（Java/Kotlin + 框架 API，或 Gradle + androidx）。
- 构建走 Termux 桥，命令与流程见 `.pi/skills/android-dev/SKILL.md`（先读它）。
- 新工程从 `template/`（Java 轻量）、`template-kotlin/`（Kotlin 轻量）、
  `template-gradle/`（Gradle + androidx）或 `template-compose/`（Jetpack Compose）拷贝，
  不要从零手写目录结构。
- 构建产物在 `<项目>/build/app-debug.apk`，安装需要用户点确认。
- 简单 App 优先轻量路线（快）；要 androidx/标准工程才用 Gradle（首次构建要下载依赖）。

