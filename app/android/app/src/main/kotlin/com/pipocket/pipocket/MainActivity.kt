package com.pipocket.pipocket

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// 提供原生侧信息：nativeLibraryDir 是 Android 10+ 唯一允许 exec 自带二进制的位置
// （jniLibs 里的 lib*.so 安装后解压到这里）。Dart 侧经 MethodChannel 读取。
class MainActivity : FlutterActivity() {
    private val channelName = "pipocket/native"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "nativeLibraryDir" -> result.success(getNativeLibraryDir())
                    "is64BitArm" -> result.success(android.os.Build.SUPPORTED_ABIS.contains("arm64-v8a"))
                    else -> result.notImplemented()
                }
            }
    }

    private fun getNativeLibraryDir(): String {
        return (applicationContext as Context).applicationInfo.nativeLibraryDir
    }
}
