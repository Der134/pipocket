package com.pipocket.pipocket

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat

/**
 * 引擎前台 Service：保证 pi 子进程在后台不被系统杀死。
 *
 * 为什么需要这个：
 * HyperOS 3.0（基于 Android 16）的电池策略非常激进，App 切后台约 30 秒后
 * 系统可能暂停甚至杀死进程。pi 的一次 reasoning 可能持续几十秒到几分钟，
 * 如果没有前台 Service，引擎在长对话中必然被杀。
 *
 * 前台 Service 会在通知栏显示一条常驻通知（"Pi 引擎运行中"），
 * 告知系统"这个 App 正在做用户关心的后台工作"，从而获得保活豁免。
 *
 * 生命周期：
 * - Flutter 的 EngineService.start() 成功后通过 MethodChannel 调用 startForeground
 * - Flutter 的 EngineService.stop() 时通过 MethodChannel 调用 stopForeground
 * - App 被用户完全退出时 Service 自动销毁
 */
class EngineForegroundService : Service() {

    companion object {
        // 通知渠道 ID（Android 8.0+ 必须）
        private const val CHANNEL_ID = "pipocket_engine_channel"
        // 前台通知的固定 ID
        private const val NOTIFICATION_ID = 1001

        /**
         * 便捷启动方法：从任意 Context 启动前台 Service。
         * Android 8.0+ 必须用 startForegroundService 而非 startService。
         */
        fun start(context: Context) {
            val intent = Intent(context, EngineForegroundService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        /**
         * 便捷停止方法：停止前台 Service。
         */
        fun stop(context: Context) {
            context.stopService(Intent(context, EngineForegroundService::class.java))
        }
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // ISSUE-050：intent == null 表示这是系统（START_STICKY）在进程被杀后的重启，
        // 而不是 Dart 侧调用 startForeground。此时 pi 子进程并不存在，
        // 通知不能再说"运行中"（那正是 ISSUE-027 消灭过的幻觉状态），
        // 改说"已被系统停止"，用户点按回 App 后由 Dart 侧自动恢复引擎。
        val restartedBySystem = intent == null

        // 构建点击通知时回到 App 的 Intent
        val tapIntent = Intent(this, MainActivity::class.java).apply {
            // FLAG_ACTIVITY_SINGLE_TOP：如果 Activity 已在栈顶则不重建
            addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        val pendingIntent = PendingIntent.getActivity(
            this, 0, tapIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        // 构建常驻通知：低优先级，不发声不震动，仅在通知栏常驻
        // ISSUE-035：小图标必须用自绘单色 alpha 图标（白色 π）。
        // 此前用 android.R.drawable.ic_menu_manage（系统图标），Android 要求
        // 单色 alpha，系统图标在多数 ROM 上渲染成白色方块。
        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(if (restartedBySystem) "Pi 引擎已被系统停止" else "Pi 引擎运行中")
            .setContentText(
                if (restartedBySystem) "点按返回 App 恢复引擎（系统后台限制）"
                else "正在运行 pi coding agent，点击返回 App"
            )
            .setSmallIcon(R.drawable.ic_stat_engine)
            .setContentIntent(pendingIntent)
            .setOngoing(true)           // 不可滑动清除
            .setSilent(true)            // 无声无振
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .build()

        // 启动前台 Service。Android 14+ 需要在 manifest 声明 foregroundServiceType。
        startForeground(NOTIFICATION_ID, notification)

        // ISSUE-050：START_STICKY —— 被系统（非用户）杀死后请求系统重启本 Service。
        // 实测背景：ColorOS 的 o-stop 在 App 失去前台约 26 秒后杀进程，前台 Service 无效；
        // 该重启是尽力而为（OEM 可能不给），真正的兜底是 Dart 侧 engine_active 标记
        // （重开 App 自动恢复引擎，见 EngineService.autoResumeIfNeeded）。
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }

    /**
     * 创建通知渠道（Android 8.0+ 必须，且只需创建一次，重复调用安全）。
     * 渠道设置为 IMPORTANCE_LOW：在通知栏可见但不发声不弹出。
     */
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Pi 引擎服务",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "pi coding agent 引擎运行时的常驻通知"
                setShowBadge(false)
            }
            val mgr = getSystemService(NotificationManager::class.java)
            mgr.createNotificationChannel(channel)
        }
    }
}
