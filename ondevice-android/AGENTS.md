# AndroidDev 工作区约定

- 本目录用于在设备上开发 Android App（Java 或 Kotlin + 框架 API）。
- 构建走 Termux 桥，命令与流程见 `.pi/skills/android-dev/SKILL.md`（先读它）。
- 新工程从 `template/`（Java）或 `template-kotlin/`（Kotlin）拷贝，不要从零手写目录结构。
- 构建产物在 `<项目>/build/app-debug.apk`，安装需要用户点确认。
- 不要试图在设备上跑 Gradle / androidx —— 不支持（Kotlin 已支持）。
