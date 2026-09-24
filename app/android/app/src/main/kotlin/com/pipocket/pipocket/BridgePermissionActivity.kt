package com.pipocket.pipocket

import android.app.Activity
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle

/**
 * ISSUE-051 补丁：Termux 桥的运行时权限申请页（透明，无界面）。
 *
 * 为什么需要它：Termux 把 `com.termux.permission.RUN_COMMAND` 声明成 **dangerous**
 * （两台真机 `dumpsys package permissions` 实测 prot=dangerous），也就是运行时权限——
 * 只写在 manifest 的 uses-permission 里并不会自动生效。平板那台是当时用
 * `adb shell pm grant` 授上的；OPPO/ColorOS 直接拒绝 shell 的 pm grant
 * （SecurityException: Neither user 2000 nor current process has
 * android.permission.GRANT_RUNTIME_PERMISSIONS），结果手机上的桥永远报
 * SecurityException → 构建静默失败，而 App 侧从头到尾没提示过。
 *
 * 所以由接收器在捕获 SecurityException 时拉起本页：用户点一次「允许」，
 * 本页再把当初那条 TERMUX_RUN 广播原样重发一次，AI 侧不用重试第二轮。
 *
 * 防环：重发的 intent 带着 `perm_prompted`，接收器见到它就不再拉起本页
 * （否则「已授权但 Termux 仍然拒绝」——比如 allow-external-apps 没开——会来回打转）。
 */
class BridgePermissionActivity : Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (checkSelfPermission(TERMUX_RUN_PERMISSION) == PackageManager.PERMISSION_GRANTED) {
            resend()
            finish()
            return
        }
        requestPermissions(arrayOf(TERMUX_RUN_PERMISSION), REQ_RUN_COMMAND)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        if (requestCode == REQ_RUN_COMMAND &&
            grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        ) resend()
        finish()
    }

    /** 把接收器转发来的 extras 原样再广播一次（本 App 持有签名级桥权限，能送达）。 */
    private fun resend() {
        val run = Intent(intent.action ?: TermuxBridgeReceiver.ACTION_RUN).apply {
            component = ComponentName(packageName, TermuxBridgeReceiver::class.java.name)
            intent.extras?.let { putExtras(it) }
            putExtra(TermuxBridgeReceiver.EXTRA_PERM_PROMPTED, true)
        }
        sendBroadcast(run)
    }

    companion object {
        const val TERMUX_RUN_PERMISSION = "com.termux.permission.RUN_COMMAND"
        private const val REQ_RUN_COMMAND = 4102
    }
}
