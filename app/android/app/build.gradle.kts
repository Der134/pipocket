import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 发布签名（ISSUE-016）：凭据在 app/android/key.properties（已 gitignore），
// keystore 在 pipocket/releases/pipocket-release.keystore（已 gitignore，注意备份）。
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.pipocket.pipocket"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.pipocket.pipocket"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = keystoreProperties["storeFile"]?.let { rootProject.file(it) }
            storePassword = keystoreProperties["storePassword"] as String
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }

    // v2 UI 重构：双风格 = 两个独立 App（数据不互通，可同时安装）。
    // pipoc = PiPoC（暖白 Claude Code 风格，默认）；pipog = PiPoG（深色 Codex 风格）。
    // 构建必须带 --flavor（例如 flutter build apk --release --flavor pipoc ...）。
    flavorDimensions += "style"
    productFlavors {
        create("pipoc") {
            dimension = "style"
            applicationId = "com.pipocket.pipoc"
            manifestPlaceholders["fileproviderAuthority"] = "com.pipocket.pipoc.fileprovider"
            manifestPlaceholders["termuxPermission"] = "com.pipocket.pipoc.permission.TERMUX_BRIDGE"
            manifestPlaceholders["termuxRunAction"] = "com.pipocket.pipoc.TERMUX_RUN"
            manifestPlaceholders["termuxInstallAction"] = "com.pipocket.pipoc.INSTALL_APK"
        }
        create("pipog") {
            dimension = "style"
            applicationId = "com.pipocket.pipog"
            manifestPlaceholders["fileproviderAuthority"] = "com.pipocket.pipog.fileprovider"
            manifestPlaceholders["termuxPermission"] = "com.pipocket.pipog.permission.TERMUX_BRIDGE"
            manifestPlaceholders["termuxRunAction"] = "com.pipocket.pipog.TERMUX_RUN"
            manifestPlaceholders["termuxInstallAction"] = "com.pipocket.pipog.INSTALL_APK"
        }
    }

    // v2 双 App：Termux 桥动作名需要 BuildConfig.APPLICATION_ID 参与拼接。
    buildFeatures {
        buildConfig = true
    }

    packaging {
        // 内嵌引擎（ISSUE-017）：libnode.so 必须解压到 nativeLibraryDir 才能被 exec。
        // 新 AGP 默认 useLegacyPackaging=false（不落盘），这里强制传统解压模式。
        jniLibs {
            useLegacyPackaging = true
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
