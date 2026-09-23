# Kotlin 模板工程（Kotlin + 框架 API）

拷走即用：

```
cp -r template-kotlin MyApp
```

然后按需修改：

- `AndroidManifest.xml` 里的 `package`（如 `com.example.myapp` → 你的包名）
- `src/` 下的包目录要与 `package` 一致
- `res/values/strings.xml` 的 `app_name`
- `src/.../MainActivity.kt` 的界面

构建（AI 用 skill `android-dev` 里的命令触发；手动也可在 Termux 里跑）：

```
/data/data/com.termux/files/home/bin/android-build.sh /sdcard/AndroidDev/MyApp
```

产物：`MyApp/build/app-debug.apk`；日志：`MyApp/.build/build.log`。
Kotlin 构建比 Java 慢（kotlinc 启动约 20~40 秒），轮询建议 30 秒起、最多等 3 分钟。

限制：Kotlin/Java + 框架 API（无 androidx / AAR / Gradle），minSdk 24 / targetSdk 28。
Java 与 Kotlin 混编时只支持 Kotlin 调用 Java，不支持 Java 调用 Kotlin。
