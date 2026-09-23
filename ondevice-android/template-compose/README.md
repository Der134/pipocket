# Compose 模板工程（AGP + Kotlin + Jetpack Compose，设备内构建）

拷走即用：

```
cp -r template-compose MyComposeApp
```

然后按需修改：

- `settings.gradle.kts` 的 `rootProject.name`
- `app/build.gradle.kts` 的 `namespace` / `applicationId`（如 `com.example.myapp` → 你的包名）
- `app/src/main/java/` 下的包目录要与 namespace 一致
- `app/src/main/res/values/strings.xml` 的 `app_name`
- `app/src/main/java/.../MainActivity.kt` 的界面（Compose）

构建（AI 用 skill `android-dev` 里的命令触发；手动也可在 Termux 里跑）：

```
/data/data/com.termux/files/home/bin/gradle-build.sh /sdcard/AndroidDev/MyComposeApp
```

产物：`MyComposeApp/build/app-debug.apk`（约 10MB）；日志：`MyComposeApp/.build/build.log`。

## 硬性约定（版本别动，动了必炸）

- **`org.jetbrains.kotlin.plugin.compose` 版本必须 = AGP 9.1 内置 Kotlin 版本（2.2.10）**
- **compileSdk 36 只能用 Compose UI ≤ 1.11.x**（1.12+ 要求 compileSdk 37）；material3 1.4.0
- **不要加 `org.jetbrains.kotlin.android` 插件**（AGP 9 内置 Kotlin）
- `android.aapt2FromMavenOverride` 与 `org.gradle.jvmargs` 不能删
- 主题用系统 `@android:style/Theme.Material.Light.NoActionBar`（不需要 appcompat）

## 代价与限制

- 首次构建含依赖下载约 1 分钟（增量 20~60 秒）；APK ~10MB
- minSdk 24 / targetSdk 28；无 NDK；无多模块
- 构建需 127.0.0.1 回环（VPN 要放行 Termux，否则 `gradle-build.sh` 报 exit 4）
- 不用 Compose 的普通工程用 `template-gradle`（更小更快）
