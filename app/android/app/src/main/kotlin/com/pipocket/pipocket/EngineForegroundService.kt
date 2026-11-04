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
import android.os.Handler
import android.os.Looper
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
        private val handler = Handler(Looper.getMainLooper())
        val completions = FgsCompletion { delay, action ->
            val runnable = Runnable(action)
            handler.postDelayed(runnable, delay)
            val cancel: () -> Unit = { handler.removeCallbacks(runnable) }; cancel
        }
        private var running = false

        // 通知渠道 ID（Android 8.0+ 必须）
        private const val CHANNEL_ID = "pipocket_engine_channel"
        // 前台通知的固定 ID
        private const val NOTIFICATION_ID = 1001

        /**
         * 便捷启动方法：从任意 Context 启动前台 Service。
         * Android 8.0+ 必须用 startForegroundService 而非 startService。
         */
        fun start(context: Context, request: Long) {
            val intent = Intent(context, EngineForegroundService::class.java).putExtra("completion", request)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        /**
         * 便捷停止方法：停止前台 Service。
         */
        fun stop(context: Context, request: Long) {
            val requested = context.stopService(Intent(context, EngineForegroundService::class.java))
            if (!requested) completions.complete(request,
                if (running || completions.hasStarting()) "UNKNOWN：服务停止状态无法确认" else null)
        }
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Play FGS 合规（v1.4.3）：只有 Dart 侧确认 pi 子进程已启动才进入前台。
        // 旧实现允许 START_STICKY 在系统杀进程后重启 Service，此时没有引擎却仍
        // startForeground ⇒ 审核可判「前台服务空转」。现在改为 START_NOT_STICKY：
        // 系统杀进程后不再自动拉起；用户重开 App 由 Dart 的 engine_active 标记自动恢复
        // （EngineService.autoResumeIfNeeded），进入前台时引擎一定存在。

        val request = intent?.getLongExtra("completion", -1L) ?: -1L
        try {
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
        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Pi 引擎运行中")
            .setContentText("正在运行 pi coding agent，点击返回 App")
            .setSmallIcon(R.drawable.ic_stat_engine)
            .setContentIntent(pendingIntent)
            .setOngoing(true)           // 不可滑动清除
            .setSilent(true)            // 无声无振
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .build()

        // 启动前台 Service。Android 14+ 需要在 manifest 声明 foregroundServiceType。
        startForeground(NOTIFICATION_ID, notification)
        running = true
        completions.complete(request)
        } catch (error: Exception) {
            completions.complete(request, "UNKNOWN：前台服务启动失败（${error.javaClass.simpleName}）")
            stopSelf(startId)
        }

        // Play FGS 合规：不请求系统重启（否则会出现「无引擎的前台服务」）。
        return START_NOT_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
        running = false
        completions.destroyed()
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
