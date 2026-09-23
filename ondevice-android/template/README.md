# 模板工程（Java + 框架 API）

拷走即用：

```
cp -r template MyApp
```

然后按需修改：

- `AndroidManifest.xml` 里的 `package`（如 `com.example.myapp` → 你的包名）
- `src/` 下的包目录要与 `package` 一致
- `res/values/strings.xml` 的 `app_name`
- `src/.../MainActivity.java` 的界面

构建（AI 用 skill `android-dev` 里的命令触发；手动也可在 Termux 里跑）：

```
/data/data/com.termux/files/home/bin/android-build.sh /sdcard/AndroidDev/MyApp
```

产物：`MyApp/build/app-debug.apk`；日志：`MyApp/.build/build.log`。

限制：Java/Kotlin + 框架 API（无 androidx / AAR / Gradle），minSdk 24 / targetSdk 28。
Kotlin 工程用 `template-kotlin`；Java 现可用 lambda（构建脚本已补 core-lambda-stubs）。
