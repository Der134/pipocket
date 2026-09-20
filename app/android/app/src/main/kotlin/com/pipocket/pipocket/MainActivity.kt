package com.pipocket.pipocket

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * PiPocket 主 Activity：提供两个 MethodChannel 供 Dart 侧调用。
 *
 * 1. pipocket/native — 获取原生路径信息（nativeLibraryDir、CPU 架构）
 *    为什么需要：Android 10+ 禁止 exec 数据目录文件，jniLibs 里的 lib*.so
 *    安装后解压到 nativeLibraryDir，这是唯一允许 exec 自带二进制的位置。
 *
 * 2. pipocket/engine_fg — 控制前台 Service 的启停
 *    为什么需要：HyperOS 3.0 后台策略激进，需要前台 Service 保活引擎进程。
 *    Dart 侧在 EngineService.start() 成功后调 startForeground，
 *    EngineService.stop() 时调 stopForeground。
 */
class MainActivity : FlutterActivity() {
    private val nativeChannel = "pipocket/native"
    private val fgChannel = "pipocket/engine_fg"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Channel 1：原生路径信息（已有功能，保持不变）
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, nativeChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "nativeLibraryDir" -> result.success(getNativeLibraryDir())
                    "is64BitArm" -> result.success(android.os.Build.SUPPORTED_ABIS.contains("arm64-v8a"))
                    else -> result.notImplemented()
                }
            }

        // Channel 2：前台 Service 控制（Phase 11 新增）
        // 引擎启动时拉起前台 Service → 通知栏常驻 → 系统不杀进程
        // 引擎停止时关闭前台 Service → 通知消失 → 恢复正常后台策略
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, fgChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startForeground" -> {
                        EngineForegroundService.start(this)
                        result.success(true)
                    }
                    "stopForeground" -> {
                        EngineForegroundService.stop(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun getNativeLibraryDir(): String {
        return (applicationContext as Context).applicationInfo.nativeLibraryDir
    }
}
