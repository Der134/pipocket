plugins {
    id("com.android.application") version "9.1.0" apply false
    // 版本必须 = AGP 9.1 内置 Kotlin 版本（2.2.10）；改了要跟 AGP 的 Kotlin 对齐
    id("org.jetbrains.kotlin.plugin.compose") version "2.2.10" apply false
}
