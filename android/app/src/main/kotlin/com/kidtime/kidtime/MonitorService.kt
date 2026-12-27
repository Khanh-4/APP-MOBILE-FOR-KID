package com.kidtime.kidtime

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import java.time.LocalDateTime
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Foreground service chạy nền trên máy con (FR-05, FR-09, ADR-005; người phụ trách: Khánh).
 *
 * Mỗi [TICK_MS] xem app nào đang mở và áp luật ([RuleEngine]): hiện [LockOverlay]
 * khi phải khoá, gửi cảnh báo trước 5 và 1 phút. Số phút dùng hôm nay được tính
 * lại mỗi [USAGE_REFRESH_MS], ghi vào [MonitorPrefs] và thông báo cố định.
 * Bật/tắt bằng [start]/[stop]; [BootReceiver] bật lại sau khi khởi động máy.
 */
class MonitorService : Service() {

    private lateinit var prefs: MonitorPrefs
    private lateinit var usageReader: UsageStatsReader
    private lateinit var tracker: ForegroundTracker
    private lateinit var overlay: LockOverlay
    private lateinit var powerManager: PowerManager
    private lateinit var cloud: FirestoreSync
    private lateinit var cloudRules: FirestoreRules
    private lateinit var newApps: NewApps
    private lateinit var permissionEvents: PermissionEvents
    private val mainHandler = Handler(Looper.getMainLooper())

    // Chỉ đọc/ghi trên luồng [thread] (tick), trừ [overlay] chạy trên main.
    private var rules = Rules.NONE
    private var totalMin = 0
    private var appMin: Map<String, Int> = emptyMap()
    private var lastUsageAt = 0L
    private var exempt: Set<String> = emptySet()
    private var shownLock: LockReason? = null
    private var lockedPackage: String? = null
    // null: chưa kiểm tra lần nào, để lần đầu luôn đồng bộ thông báo với thực tế.
    private var missingShown: List<String>? = null
    private val warned = HashSet<String>()

    // Đọc UsageStats ngoài main thread, nhưng vẫn tuần tự nên không cần khóa.
    private lateinit var thread: HandlerThread
    private lateinit var handler: Handler

    /**
     * Cài app mới thì xin phụ huynh duyệt ngay, không đợi con mở app (FR-12).
     * Gỡ hẳn app thì quên nó, để cài lại (hoặc app khác trùng tên gói) là app mới.
     */
    private val packageReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val pkg = intent.data?.schemeSpecificPart ?: return
            // Cập nhật app cũng gửi REMOVED rồi ADDED, kèm EXTRA_REPLACING; giữ tên gói.
            val replacing = intent.getBooleanExtra(Intent.EXTRA_REPLACING, false)
            val action = intent.action
            handler.post {
                when {
                    action == Intent.ACTION_PACKAGE_REMOVED && !replacing -> newApps.forgetUninstalled(pkg)
                    action == Intent.ACTION_PACKAGE_ADDED -> {
                        newApps.forget(pkg)
                        if (newApps.isNew(pkg)) newApps.requestApproval(prefs.childId, pkg, prefs.rules)
                    }
                }
            }
        }
    }

    /**
     * Báo thức [CloudSync.HEARTBEAT_MS]: màn hình tắt thì [tick] bỏ qua việc đồng bộ,
     * và CPU ngủ sâu thì `postDelayed` cũng đứng, nên phụ huynh sẽ tưởng máy con
     * mất kết nối. Chạy trên luồng tick. Hệ thống giữ CPU thức tới khi `finish()`.
     */
    private val heartbeatReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            scheduleHeartbeat()
            val pending = goAsync()
            val finished = AtomicBoolean(false)
            val finish = { if (finished.compareAndSet(false, true)) pending.finish() }
            // Mất mạng thì Task không xong: không giữ máy thức chờ nó.
            handler.postDelayed({ finish() }, HEARTBEAT_TIMEOUT_MS)
            runCatching {
                cloud.heartbeat(
                    System.currentTimeMillis(),
                    prefs.childId,
                    isMonitoring = usageReader::hasPermission,
                    onDone = finish,
                )
            }
                .onFailure {
                    Log.w(TAG, "Heartbeat lỗi", it)
                    finish()
                }
        }
    }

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
        tracker = ForegroundTracker(applicationContext)
        overlay = LockOverlay(this) { handler.post { reaskLockedApp() } }
        powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        cloud = FirestoreSync(applicationContext)
        cloudRules = FirestoreRules(applicationContext, prefs)
        newApps = NewApps(applicationContext, prefs)
        newApps.rememberInstalled()
        thread = HandlerThread("kidtime-monitor").also { it.start() }
        handler = Handler(thread.looper)
        permissionEvents = PermissionEvents(applicationContext, prefs) { handler.post(it) }
        createChannels()
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_PACKAGE_ADDED)
            addAction(Intent.ACTION_PACKAGE_REMOVED)
            addDataScheme("package")
        }
        // Broadcast hệ thống vẫn tới receiver không export.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(packageReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(packageReceiver, filter)
        }
        val heartbeatFilter = IntentFilter(ACTION_HEARTBEAT)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(heartbeatReceiver, heartbeatFilter, null, handler, Context.RECEIVER_NOT_EXPORTED)
        } else {
            // Trước Android 13 receiver động luôn export; app khác gửi action này thì
            // cùng lắm máy con báo online thêm, và CloudSync đã chặn ghi dồn dập.
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(heartbeatReceiver, heartbeatFilter, null, handler)
        }
        scheduleHeartbeat()
        rulesDirty = true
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
        unregisterReceiver(packageReceiver)
        unregisterReceiver(heartbeatReceiver)
        alarmManager().cancel(heartbeatIntent())
        handler.removeCallbacksAndMessages(null)
        thread.quitSafely()
        // Tắt giám sát thì không được để màn khoá kẹt lại trên máy.
        mainHandler.removeCallbacksAndMessages(null)
        cloudRules.stop()
        overlay.hide()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    /**
     * Chạy mỗi [TICK_MS] trên luồng nền: biết app đang mở, mỗi [USAGE_REFRESH_MS]
     * tính lại số phút, rồi hỏi [RuleEngine] có phải khoá hay cảnh báo không.
     */
    private fun tick() {
        // Nghe luật trước mọi lệnh return: Tạm dừng phải tới máy cả khi màn hình
        // tắt hay thiếu quyền, để lúc con mở máy là khoá ngay.
        val childId = prefs.childId
        if (childId != cloudRules.listeningTo) mainHandler.post { cloudRules.ensure(childId) }
        // Màn hình tắt thì không ai dùng app: bỏ qua cho đỡ tốn pin.
        if (!powerManager.isInteractive) {
            // Xiaomi có thể hoãn báo thức heartbeat tới vài ngày khi KidTime chưa được
            // bỏ tối ưu pin; lúc máy thức vì việc khác thì tranh thủ báo online.
            runCatching {
                cloud.heartbeat(
                    System.currentTimeMillis(),
                    prefs.childId,
                    isMonitoring = usageReader::hasPermission,
                    minGap = CloudSync.HEARTBEAT_MS,
                )
            }.onFailure { Log.w(TAG, "Heartbeat lỗi", it) }
            return
        }
        val hasUsage = usageReader.hasPermission()
        checkPermissions(hasUsage = hasUsage, hasOverlay = Settings.canDrawOverlays(this))
        // Trước lệnh return bên dưới: mất Usage Access chính là lúc cần báo nhất.
        runCatching { permissionEvents.push(System.currentTimeMillis(), prefs.childId) }
            .onFailure { Log.w(TAG, "Không báo được sự kiện mất quyền", it) }
        // Thiếu Usage Access thì không biết app nào đang mở: không làm gì được nữa.
        // Thiếu overlay thì vẫn chạy tiếp để cảnh báo, chỉ không vẽ được màn khoá.
        if (!hasUsage) return
        val now = System.currentTimeMillis()
        if (now - lastUsageAt >= USAGE_REFRESH_MS) refreshUsage(now)
        if (rulesDirty) {
            rules = prefs.rules
            rulesDirty = false
        }

        val today = LocalDateTime.now()
        // FR-05, FR-06: phụ huynh thấy số phút, pin, lần online cuối kể cả khi
        // app trên máy con đã đóng. Lỗi đồng bộ không được làm hỏng việc khoá.
        runCatching {
            cloud.maybePush(now, today.toLocalDate().toString(), prefs.childId, totalMin, appMin)
        }.onFailure { Log.w(TAG, "Đồng bộ Firestore lỗi", it) }

        val foreground = runCatching { tracker.current(now) }.getOrNull()
            ?.takeUnless { it in exempt }
        val fresh = if (foreground != null && newApps.isNew(foreground)) setOf(foreground) else emptySet()
        val decision = RuleEngine.decide(rules, today, totalMin, appMin, foreground, fresh)
        // Bù khi lỡ broadcast cài app (service chưa chạy lúc cài).
        if (decision.lock == LockReason.NEW_APP) newApps.requestApproval(prefs.childId, foreground!!, rules)
        applyLock(decision.lock, foreground)
        if (decision.lock == null && foreground != null) {
            maybeWarn(today.toLocalDate().toString(), foreground, decision.minutesLeft)
        }
    }

    /**
     * Con có thể tắt quyền trong Cài đặt; Android không cho app chặn việc đó.
     * Khi thiếu quyền bắt buộc: hiện thông báo cố định ưu tiên cao (bấm vào mở
     * KidTime, nơi `ChildGate` bắt cấp lại quyền) và lưu thời điểm mất quyền
     * vào [MonitorPrefs.permissionLostAt]; [PermissionEvents] báo cho phụ huynh.
     */
    private fun checkPermissions(hasUsage: Boolean, hasOverlay: Boolean) {
        // Khoá ổn định ("usage", "overlay") cho nhật ký; tên tiếng Việt cho thông báo.
        val missing = buildList {
            if (!hasUsage) add("usage")
            if (!hasOverlay) add("overlay")
        }
        if (missing == missingShown) return
        missingShown = missing
        val now = System.currentTimeMillis()
        if (missing.isEmpty()) {
            prefs.permissionLostAt = 0L
            prefs.recordPermissionRestored(now)
            permissionEvents.changed()
            notificationManager().cancel(PERMISSION_NOTIFICATION_ID)
            lastUsageAt = 0L // tick sau đo lại và trả thông báo cố định về số phút
            return
        }
        if (prefs.permissionLostAt == 0L) prefs.permissionLostAt = now
        prefs.recordPermissionLost(now, missing)
        permissionEvents.changed()
        val names = missing.map {
            getString(if (it == "usage") R.string.permission_usage_name else R.string.permission_overlay_name)
        }
        if (!hasUsage) updateNotification(getString(R.string.monitor_needs_permission))
        val notification = Notification.Builder(this, ALERT_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_monitor)
            .setContentTitle(getString(R.string.permission_lost_title))
            .setContentText(getString(R.string.permission_lost_text, names.joinToString(", ")))
            .setContentIntent(openAppIntent())
            .setOngoing(true)
            .build()
        notificationManager().notify(PERMISSION_NOTIFICATION_ID, notification)
        Log.w(TAG, "Mất quyền: $missing")
    }

    private fun refreshUsage(now: Long) {
        val usage = runCatching { usageReader.usageToday(now) }
            .onFailure { Log.w(TAG, "Không đọc được UsageStats", it) }
            .getOrNull() ?: return
        @Suppress("UNCHECKED_CAST")
        appMin = usage["apps"] as Map<String, Int>
        val total = usage["totalMin"] as Int
        if (total != totalMin || lastUsageAt == 0L) {
            updateNotification(getString(R.string.monitor_usage_today, total))
        }
        totalMin = total
        prefs.lastTotalMin = total
        prefs.lastTickAt = now
        lastUsageAt = now
        // Danh sách launcher có thể đổi khi con cài launcher khác.
        exempt = tracker.exemptPackages()
    }

    /**
     * Overlay phải thêm/bỏ trên main thread. Khi đang phải khoá, gọi [LockOverlay.show]
     * ở MỌI tick (nó tự bỏ qua nếu đang hiện đúng lý do): nút trên overlay tự ẩn
     * nó, nên nếu chỉ post khi lý do đổi, con quay lại app thật nhanh sẽ né được khoá.
     */
    /** Nút "Xin bố mẹ lại" trên màn khoá app mới; chạy trên luồng tick. */
    private fun reaskLockedApp() {
        val pkg = lockedPackage
        if (shownLock != LockReason.NEW_APP || pkg == null) {
            mainHandler.post { overlay.showNote(R.string.lock_message_new_app) }
            return
        }
        newApps.reask(prefs.childId, pkg) { message -> mainHandler.post { overlay.showNote(message) } }
    }

    private fun applyLock(reason: LockReason?, packageName: String?) {
        lockedPackage = if (reason == null) null else packageName
        if (reason == null) {
            if (shownLock != null) mainHandler.post { overlay.hide() }
        } else {
            if (reason != shownLock) {
                // Chỉ báo khi vừa chuyển sang khoá / đổi lý do, không báo mỗi tick.
                Log.i(TAG, "Khoá: ${reason.wire}")
                NativeEvents.lockShown(reason, packageName)
            }
            mainHandler.post { overlay.show(reason) }
        }
        shownLock = reason
    }

    /**
     * Cảnh báo một lần ở mỗi mốc [WARN_AT] cho mỗi app trong ngày (FR-09).
     * Nhảy thẳng từ 10 xuống 3 phút thì chỉ báo mốc 5, không báo dồn.
     */
    private fun maybeWarn(date: String, pkg: String, minutesLeft: Int?) {
        if (minutesLeft == null) return
        val threshold = WARN_AT.lastOrNull { minutesLeft <= it } ?: return
        val key = "$date|$pkg|$threshold"
        if (!warned.add(key)) return
        // Đánh dấu luôn các mốc lớn hơn, để tụt từ 1 phút không báo lại mốc 5.
        WARN_AT.filter { it > threshold }.forEach { warned.add("$date|$pkg|$it") }
        val notification = Notification.Builder(this, ALERT_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_monitor)
            .setContentTitle(getString(R.string.warning_title))
            .setContentText(getString(R.string.warning_text, minutesLeft))
            .setAutoCancel(true)
            .build()
        notificationManager().notify(WARNING_NOTIFICATION_ID, notification)
        NativeEvents.warning(minutesLeft, pkg)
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

    /** Không dùng báo thức chính xác: trễ vài phút không sao, và khỏi xin thêm quyền. */
    private fun scheduleHeartbeat() {
        alarmManager().setAndAllowWhileIdle(
            AlarmManager.ELAPSED_REALTIME_WAKEUP,
            SystemClock.elapsedRealtime() + CloudSync.HEARTBEAT_MS,
            heartbeatIntent(),
        )
    }

    private fun heartbeatIntent(): PendingIntent = PendingIntent.getBroadcast(
        this,
        0,
        Intent(ACTION_HEARTBEAT).setPackage(packageName),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun alarmManager() = getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun openAppIntent(): PendingIntent = PendingIntent.getActivity(
        this,
        0,
        Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun buildNotification(text: String): Notification {
        val openApp = openAppIntent()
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

    private fun createChannels() {
        val monitor = NotificationChannel(
            CHANNEL_ID,
            getString(R.string.monitor_channel_name),
            // LOW: không kêu, không rung; thông báo chỉ để hệ thống biết service đang chạy.
            NotificationManager.IMPORTANCE_LOW,
        )
        // HIGH: cảnh báo sắp hết giờ phải hiện nổi lên trên app con đang dùng.
        val alerts = NotificationChannel(
            ALERT_CHANNEL_ID,
            getString(R.string.alerts_channel_name),
            NotificationManager.IMPORTANCE_HIGH,
        )
        notificationManager().createNotificationChannels(listOf(monitor, alerts))
    }

    private fun notificationManager() =
        getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    companion object {
        private const val TAG = "KidTimeMonitor"
        private const val CHANNEL_ID = "kidtime_monitor"
        private const val NOTIFICATION_ID = 1001
        private const val ALERT_CHANNEL_ID = "kidtime_alerts"
        private const val WARNING_NOTIFICATION_ID = 1002
        private const val PERMISSION_NOTIFICATION_ID = 1003

        private const val ACTION_HEARTBEAT = "com.kidtime.kidtime.HEARTBEAT"

        /** Dưới 10 giây, hạn mà hệ thống cho một broadcast xử lý xong. */
        private const val HEARTBEAT_TIMEOUT_MS = 8_000L

        /** 1 giây: màn khoá hiện ≤ 2 giây sau khi mở app bị chặn (NFR-02). */
        private const val TICK_MS = 1_000L

        /** Tính lại số phút dùng; đắt hơn nhiều so với xem app đang mở. */
        private const val USAGE_REFRESH_MS = 10_000L

        /** Mốc cảnh báo, từ lớn đến nhỏ (FR-09). */
        private val WARN_AT = listOf(5, 1)

        /** Đặt khi `updateRules` hoặc [FirestoreRules] lưu luật mới; tick kế tiếp đọc lại từ prefs. */
        @Volatile
        var rulesDirty: Boolean = true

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
