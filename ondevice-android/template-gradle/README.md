# Gradle 模板工程（AGP + Kotlin + androidx，设备内构建）

拷走即用：

```
cp -r template-gradle MyGradleApp
```

然后按需修改：

- `settings.gradle.kts` 的 `rootProject.name`
- `app/build.gradle.kts` 的 `namespace` / `applicationId`（如 `com.example.myapp` → 你的包名）
- `app/src/main/java/` 下的包目录要与 namespace 一致
- `app/src/main/res/values/strings.xml` 的 `app_name`
- `app/src/main/java/.../MainActivity.kt` 的界面

构建（AI 用 skill `android-dev` 里的命令触发；手动也可在 Termux 里跑）：

```
/data/data/com.termux/files/home/bin/gradle-build.sh /sdcard/AndroidDev/MyGradleApp
```

产物：`MyGradleApp/build/app-debug.apk`（构建在 Termux 私有暂存目录，产物回写）；
日志：`MyGradleApp/.build/build.log`；退出码：`MyGradleApp/.build/last_exit`。

## 硬性约定（改了会坏）

- **不要加 `org.jetbrains.kotlin.android` 插件**：AGP 9 内置 Kotlin，加了直接报错
- `org.gradle.jvmargs` 不能删（AGP 需要约 1.5G 堆；`gradle-build.sh` 已适配其守护进程行为）
- `gradle.properties` 的 `android.aapt2FromMavenOverride` 不能删（AGP 自带的 aapt2 是 x86_64）
- 依赖只能从 google()/mavenCentral() 拉（设备需能直连或已配代理）
- 首次构建要下载 AGP/androidx（1~2 分钟），之后增量 10~30 秒
- 加 Compose **未验证**，先别用

限制：minSdk 24 / targetSdk 28；无 NDK；无多模块（单 `:app`）。
框架-only（无 androidx/Gradle）的轻量工程用 `template/`（Java）或 `template-kotlin/`（Kotlin）。
