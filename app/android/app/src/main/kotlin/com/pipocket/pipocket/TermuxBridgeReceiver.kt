package com.pipocket.pipocket

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.content.FileProvider
import java.io.File

/**
 * ISSUE-051：PiPocket → Termux 桥（两个动作）。
 *
 * 为什么需要它：AI 的 bash 工具只能敲命令行，而 `am` CLI 会把调用方包名硬编码成
 * com.android.shell，与 App 的 UID 不匹配 → 被系统/MIUI 拒绝（真机实测：
 * ① `am startservice` → "Error: Can't start from invalid source: <uid>"；
 * ② `am start` → "Permission Denial: package=com.android.shell does not belong to uid=<uid>"）。
 * 真机探针实验证明：**原生 Context.startService / startForegroundService 可以正常拉起
 * Termux 的 RunCommandService**（app 持有 com.termux.permission.RUN_COMMAND 时）。
 *
 * 所以由本 App 内的广播接收器承担「原生调用」，AI 只需发同 App 内广播（注意 App UID
 * 调用 `am broadcast` 必须显式 `--user 0`，否则默认 user -2 会触发跨用户权限拒绝）：
 *
 *   am broadcast --user 0 -n com.pipocket.pipocket/.TermuxBridgeReceiver \
 *     -a com.pipocket.pipocket.TERMUX_RUN \
 *     --es path /data/data/com.termux/files/usr/bin/bash \
 *     --esa args "-c,/path/to/script /path/to/project" \
 *     --es workdir /sdcard/AndroidDev/MyApp
 *
 *   am broadcast --user 0 -n com.pipocket.pipocket/.TermuxBridgeReceiver \
 *     -a com.pipocket.pipocket.INSTALL_APK \
 *     --es apk /sdcard/AndroidDev/MyApp/build/app-debug.apk
 *
 * 接收器对外导出的前提是调用方持有签名级权限（只有同签名的本 App 才持有）。
 * 失败会追加写入 /sdcard/AndroidDev/.bridge/bridge.log，供 AI 读取排错。
 */
class TermuxBridgeReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_RUN -> handleRun(context, intent)
            ACTION_INSTALL -> handleInstall(context, intent)
            else -> return
        }
    }

    /** 安装桥：content:// + 系统安装器（`am start` 从 App UID 调用会被 "package=com.android.shell
     *  does not belong to uid" 拒绝，真机实测）。 */
    private fun handleInstall(context: Context, intent: Intent) {
        val apkPath = intent.getStringExtra(EXTRA_APK)
        if (apkPath.isNullOrEmpty()) {
            bridgeLog("FAIL install missing apk extra")
            return
        }
        val file = File(apkPath)
        if (!file.exists()) {
            bridgeLog("FAIL install apk not found: $apkPath")
            return
        }
        try {
            val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
            val install = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(install)
            bridgeLog("OK install $apkPath")
        } catch (e: Exception) {
            bridgeLog("FAIL install ${e.javaClass.simpleName}: ${e.message} | $apkPath")
        }
    }

    private fun handleRun(context: Context, intent: Intent) {
        val path = intent.getStringExtra(EXTRA_PATH)
        val args = intent.getStringArrayExtra(EXTRA_ARGS) ?: emptyArray()
        val workdir = intent.getStringExtra(EXTRA_WORKDIR)
        if (path.isNullOrEmpty()) {
            bridgeLog("FAIL missing path extra")
            return
        }

        val run = Intent(TERMUX_RUN_ACTION).apply {
            setClassName(TERMUX_PACKAGE, TERMUX_SERVICE)
            putExtra("com.termux.RUN_COMMAND_PATH", path)
            putExtra("com.termux.RUN_COMMAND_ARGUMENTS", args)
            if (!workdir.isNullOrEmpty()) putExtra("com.termux.RUN_COMMAND_WORKDIR", workdir)
            putExtra("com.termux.RUN_COMMAND_BACKGROUND", true)
        }

        val summary = "path=$path args=${args.joinToString(" ")} workdir=${workdir ?: "-"}"
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(run)
            } else {
                context.startService(run)
            }
            bridgeLog("OK fgs $summary")
        } catch (e: Exception) {
            try {
                context.startService(run)
                bridgeLog("OK svc(fallback) $summary")
            } catch (e2: Exception) {
                bridgeLog("FAIL ${e.javaClass.simpleName}: ${e.message} / fallback ${e2.javaClass.simpleName}: ${e2.message} | $summary")
                // RUN_COMMAND 是 Termux 声明的 dangerous 运行时权限：没授上就是这条异常。
                // 手机上 adb 也授不了（ColorOS 拒 shell 的 pm grant），只能让用户点一次「允许」。
                if (isSecurity(e) && isSecurity(e2)) askRunCommandPermission(context, intent, summary)
            }
        }
    }

    private fun isSecurity(e: Exception) = e is SecurityException

    /** 拉起透明的权限申请页；它拿到授权后会把这条广播原样重发。 */
    private fun askRunCommandPermission(context: Context, intent: Intent, summary: String) {
        if (intent.getBooleanExtra(EXTRA_PERM_PROMPTED, false)) {
            bridgeLog("SKIP prompt (already asked once) $summary")
            return
        }
        try {
            val ask = Intent(intent).setClassName(context.packageName, BridgePermissionActivity::class.java.name)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                .putExtra(EXTRA_PERM_PROMPTED, true)
            context.startActivity(ask)
            bridgeLog("PROMPT runtime permission com.termux.permission.RUN_COMMAND | $summary")
        } catch (e: Exception) {
            bridgeLog("FAIL prompt ${e.javaClass.simpleName}: ${e.message} | $summary")
        }
    }

    private fun bridgeLog(line: String) {
        try {
            val dir = File(BRIDGE_DIR)
            if (!dir.exists()) dir.mkdirs()
            File(dir, "bridge.log").appendText("${System.currentTimeMillis()} $line\n")
        } catch (_: Exception) {
        }
    }

    companion object {
        // v2 双 App：动作名跟随 applicationId（ccom.pipocket.pipoc/.pipog），
        // 避免两 App 同时安装时广播互相串台。
        @JvmField
        val ACTION_RUN = "${BuildConfig.APPLICATION_ID}.TERMUX_RUN"

        @JvmField
        val ACTION_INSTALL = "${BuildConfig.APPLICATION_ID}.INSTALL_APK"
        const val EXTRA_PATH = "path"
        const val EXTRA_ARGS = "args"
        const val EXTRA_WORKDIR = "workdir"
        const val EXTRA_APK = "apk"
        /** 权限页重发时带上的标记：接收器据此不再二次拉起弹窗（防环）。 */
        const val EXTRA_PERM_PROMPTED = "perm_prompted"
        private const val TERMUX_RUN_ACTION = "com.termux.RUN_COMMAND"
        private const val TERMUX_PACKAGE = "com.termux"
        private const val TERMUX_SERVICE = "com.termux.app.RunCommandService"
        private const val BRIDGE_DIR = "/sdcard/AndroidDev/.bridge"
    }
}
