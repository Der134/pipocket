package com.pipocket.pipocket

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * PiPocket 主 Activity：提供三个 MethodChannel 供 Dart 侧调用。
 *
 * 1. pipocket/native — 获取原生路径信息（nativeLibraryDir、CPU 架构）
 *    为什么需要：Android 10+ 禁止 exec 数据目录文件，jniLibs 里的 lib*.so
 *    安装后解压到 nativeLibraryDir，这是唯一允许 exec 自带二进制的位置。
 *
 * 2. pipocket/engine_fg — 控制前台 Service 的启停
 *    为什么需要：HyperOS 3.0 后台策略激进，需要前台 Service 保活引擎进程。
 *
 * 3. pipocket/storage — 共享存储访问状态（ISSUE-029）
 *    为什么需要：工作区（cwd）必须是**真实文件系统路径**，而引擎是 App 的子进程、
 *    做裸文件系统 I/O —— SAF 给的内容 URI 授权对它不起作用。
 *    所以要让用户把 /sdcard 下任意目录当工作区，只能申请「所有文件访问」
 *    (MANAGE_EXTERNAL_STORAGE)，并引导用户去系统设置开启。
 */
class MainActivity : FlutterActivity() {
    private val nativeChannel = "pipocket/native"
    private val fgChannel = "pipocket/engine_fg"
    private val storageChannel = "pipocket/storage"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Channel 1：原生路径信息（已有功能，保持不变）
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, nativeChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "nativeLibraryDir" -> result.success(getNativeLibraryDir())
                    "is64BitArm" -> result.success(android.os.Build.SUPPORTED_ABIS.contains("arm64-v8a"))
                    // ISSUE-030：返回键退后台（不销毁 Activity）。
                    // 为什么由 Dart 决定时机：只有 Dart 知道导航栈状态——对话框/二级页
                    // 的返回要先被它们消费，只有根页面无路可退时才调这里。
                    // 为什么不能让 Activity 自己 finish：Activity 销毁会连带销毁
                    // Flutter engine，Dart 会清理自己派生的 pi 子进程（ISSUE-027）。
                    "moveTaskToBack" -> {
                        moveTaskToBack(true)
                        result.success(true)
                    }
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

        // Channel 3：共享存储访问（ISSUE-029 工作区）
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, storageChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Android 11(30)+ 才有 Environment.isExternalStorageManager()；
                    // 更低版本走 legacy 外部存储（有 READ/WRITE 即视为可用）。
                    "hasAllFilesAccess" -> result.success(hasAllFilesAccess())
                    "openAllFilesAccessSettings" -> {
                        result.success(openAllFilesAccessSettings())
                    }
                    // 共享存储根目录（通常是 /storage/emulated/0），做目录浏览器起点
                    "sharedStorageRoot" ->
                        result.success(Environment.getExternalStorageDirectory().absolutePath)
                    "appExternalFilesDir" ->
                        result.success(getExternalFilesDir(null)?.absolutePath ?: "")
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasAllFilesAccess(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            true // 旧版本用 legacy 权限模型，不在本 Channel 管辖范围
        }
    }

    /** 直达本 App 的「所有文件访问」授权页；失败则退到全盘权限列表页。 */
    private fun openAllFilesAccessSettings(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return false
        return try {
            startActivity(
                Intent(
                    Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                    Uri.parse("package:$packageName")
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
            true
        } catch (e: Exception) {
            try {
                startActivity(
                    Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
                true
            } catch (e2: Exception) {
                false
            }
        }
    }

    private fun getNativeLibraryDir(): String {
        return (applicationContext as Context).applicationInfo.nativeLibraryDir
    }
}
