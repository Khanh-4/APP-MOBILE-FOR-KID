package com.kidtime.kidtime

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.util.Log

/**
 * Foreground service chạy nền trên máy con (FR-05, ADR-005; người phụ trách: Khánh).
 *
 * Mỗi [TICK_MS] đọc số phút dùng hôm nay, ghi vào [MonitorPrefs] và cập nhật
 * thông báo cố định. Tuần 3 sẽ thêm áp luật và màn khóa vào [tick].
 * Bật/tắt bằng [start]/[stop]; [BootReceiver] bật lại sau khi khởi động máy.
 */
class MonitorService : Service() {

    private lateinit var prefs: MonitorPrefs
    private lateinit var usageReader: UsageStatsReader

    // Đọc UsageStats ngoài main thread, nhưng vẫn tuần tự nên không cần khóa.
    private lateinit var thread: HandlerThread
    private lateinit var handler: Handler

    private val tickRunnable = object : Runnable {
        override fun run() {
            tick()
            handler.postDelayed(this, TICK_MS)
        }
    }

    override fun onCreate() {
        super.onCreate()
        prefs = MonitorPrefs(this)
        usageReader = UsageStatsReader(applicationContext)
        thread = HandlerThread("kidtime-monitor").also { it.start() }
        handler = Handler(thread.looper)
        createChannel()
        isRunning = true
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // intent == null: hệ thống khởi động lại service START_STICKY sau khi kill.
        if (!prefs.enabled) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (!enterForeground(prefs.lastTotalMin)) {
            stopSelf()
            return START_NOT_STICKY
        }
        handler.removeCallbacks(tickRunnable)
        handler.post(tickRunnable)
        return START_STICKY
    }

    override fun onDestroy() {
        isRunning = false
        handler.removeCallbacksAndMessages(null)
        thread.quitSafely()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun tick() {
        if (!usageReader.hasPermission()) {
            updateNotification(getString(R.string.monitor_needs_permission))
            return
        }
        val totalMin = runCatching { usageReader.usageToday()["totalMin"] as Int }
            .onFailure { Log.w(TAG, "Không đọc được UsageStats", it) }
            .getOrNull() ?: return
        prefs.lastTotalMin = totalMin
        prefs.lastTickAt = System.currentTimeMillis()
        updateNotification(getString(R.string.monitor_usage_today, totalMin))
    }

    /**
     * Android 12+ có thể từ chối startForeground khi app đang ở nền
     * (ForegroundServiceStartNotAllowedException); khi đó trả về false.
     */
    private fun enterForeground(totalMin: Int): Boolean = runCatching {
        val notification = buildNotification(getString(R.string.monitor_usage_today, totalMin))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }.onFailure { Log.w(TAG, "Không vào được foreground", it) }.isSuccess

    private fun updateNotification(text: String) {
        notificationManager().notify(NOTIFICATION_ID, buildNotification(text))
    }

    private fun buildNotification(text: String): Notification {
        val openApp = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_monitor)
            .setContentTitle(getString(R.string.monitor_title))
            .setContentText(text)
            .setContentIntent(openApp)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .build()
    }

    private fun createChannel() {
        val channel = NotificationChannel(
            CHANNEL_ID,
            getString(R.string.monitor_channel_name),
            // LOW: không kêu, không rung; thông báo chỉ để hệ thống biết service đang chạy.
            NotificationManager.IMPORTANCE_LOW,
        )
        notificationManager().createNotificationChannel(channel)
    }

    private fun notificationManager() =
        getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    companion object {
        private const val TAG = "KidTimeMonitor"
        private const val CHANNEL_ID = "kidtime_monitor"
        private const val NOTIFICATION_ID = 1001
        private const val TICK_MS = 60_000L

        /** Bật giám sát cho [childId] và chạy service ngay (gọi từ app đang mở). */
        fun start(context: Context, childId: String) {
            MonitorPrefs(context).apply {
                this.childId = childId
                enabled = true
            }
            startIfEnabled(context)
        }

        /** Tắt giám sát; không tự bật lại khi khởi động máy. */
        fun stop(context: Context) {
            MonitorPrefs(context).enabled = false
            context.stopService(Intent(context, MonitorService::class.java))
        }

        fun startIfEnabled(context: Context) {
            if (!MonitorPrefs(context).enabled) return
            context.startForegroundService(Intent(context, MonitorService::class.java))
        }

        /**
         * Service có đang chạy không. Activity và service cùng tiến trình nên cờ
         * này đủ tin cậy; không dựa vào thông báo vì Android 13+ ẩn nó khi chưa
         * cấp POST_NOTIFICATIONS.
         */
        @Volatile
        var isRunning: Boolean = false
            private set
    }
}
