package com.kidtime.kidtime

import android.Manifest
import android.app.AppOpsManager
import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.Process
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Cửa vào phía native. Kênh `kidtime/control` theo hợp đồng
 * `docs/05-native-bridge.md`. Đã có: `getPermissionStatus`,
 * `openPermissionSettings`, `getUsageToday`, `startMonitoring`,
 * `stopMonitoring`, `getMonitoringStatus`.
 */
class MainActivity : FlutterFragmentActivity() {

    private val usageReader by lazy { UsageStatsReader(applicationContext) }

    // queryEvents có thể mất vài chục ms: chạy ngoài main thread rồi trả kết quả về main.
    private val worker = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    // Kết quả `requestNotificationPermission` chờ onRequestPermissionsResult.
    private var pendingNotificationResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CONTROL_CHANNEL)
            .setMethodCallHandler(::onControlCall)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, NativeEvents.CHANNEL)
            .setStreamHandler(NativeEvents)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        NativeEvents.detach()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        worker.shutdown()
        super.onDestroy()
    }

    private fun onControlCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getPermissionStatus" -> result.success(permissionStatus())
            "openPermissionSettings" -> openPermissionSettings(call.argument("type"), result)
            "getUsageToday" -> {
                if (!usageReader.hasPermission()) {
                    result.error("PERMISSION_DENIED", "Usage Access chưa được bật", null)
                    return
                }
                worker.execute {
                    val outcome = runCatching { usageReader.usageToday() }
                    mainHandler.post {
                        outcome.fold(
                            onSuccess = { result.success(it) },
                            onFailure = { result.error("USAGE_FAILED", it.toString(), null) },
                        )
                    }
                }
            }
            "startMonitoring" -> startMonitoring(call.argument("childId"), result)
            "stopMonitoring" -> {
                val allowed = MonitorPrefs(this).canStop(call.argument("pin"))
                if (allowed) MonitorService.stop(this)
                result.success(allowed)
            }
            "getMonitoringStatus" -> result.success(monitoringStatus())
            "requestNotificationPermission" -> requestNotificationPermission(result)
            "updateRules" -> {
                val rules = call.arguments as? Map<*, *>
                if (rules == null) {
                    result.error("BAD_ARGS", "updateRules cần một Map luật", null)
                } else {
                    MonitorPrefs(this).saveRules(rules)
                    MonitorService.rulesDirty = true
                    result.success(null)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun startMonitoring(childId: String?, result: MethodChannel.Result) {
        if (childId.isNullOrBlank()) {
            result.error("BAD_ARGS", "Thiếu childId", null)
            return
        }
        // Không có Usage Access thì service chạy cũng không đo được gì.
        if (!usageReader.hasPermission()) {
            result.error("PERMISSION_DENIED", "Usage Access chưa được bật", null)
            return
        }
        runCatching { MonitorService.start(this, childId) }
            .onSuccess { result.success(null) }
            .onFailure { result.error("START_FAILED", it.toString(), null) }
    }

    private fun monitoringStatus(): Map<String, Any?> {
        val prefs = MonitorPrefs(this)
        return mapOf(
            "enabled" to prefs.enabled,
            "running" to MonitorService.isRunning,
            "childId" to prefs.childId,
            "lastTotalMin" to prefs.lastTotalMin,
            "lastTickAt" to prefs.lastTickAt,
            "permissionLostAt" to prefs.permissionLostAt,
            "permissionIncidents" to prefs.permissionIncidents,
        )
    }

    private fun permissionStatus(): Map<String, Any?> {
        val power = getSystemService(Context.POWER_SERVICE) as PowerManager
        val notifications = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return mapOf(
            "usage" to usageReader.hasPermission(),
            "overlay" to Settings.canDrawOverlays(this),
            "notifications" to notifications.areNotificationsEnabled(),
            "batteryIgnored" to power.isIgnoringBatteryOptimizations(packageName),
            "location" to locationLevel(),
            "autostart" to xiaomiAutostart(),
        )
    }

    /**
     * Quyền "Tự khởi động" của Xiaomi, mặc định tắt: khi tắt, hệ thống không gửi
     * BOOT_COMPLETED và MY_PACKAGE_REPLACED tới [BootReceiver]. Android không có
     * API công khai để đọc nó nên phải gọi AppOps theo số hiệu riêng của Xiaomi.
     * Trả về null khi không phải máy Xiaomi hoặc không đọc được.
     */
    private fun xiaomiAutostart(): Boolean? {
        if (!Build.MANUFACTURER.equals("Xiaomi", ignoreCase = true)) return null
        return runCatching {
            val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            val check = AppOpsManager::class.java.getMethod(
                "checkOpNoThrow",
                Int::class.javaPrimitiveType,
                Int::class.javaPrimitiveType,
                String::class.java,
            )
            check.invoke(appOps, XIAOMI_OP_AUTOSTART, Process.myUid(), packageName) ==
                AppOpsManager.MODE_ALLOWED
        }.onFailure { Log.w(TAG, "Không đọc được quyền Tự khởi động", it) }.getOrNull()
    }

    private fun locationLevel(): String {
        fun granted(permission: String) =
            checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

        if (!granted(Manifest.permission.ACCESS_FINE_LOCATION) &&
            !granted(Manifest.permission.ACCESS_COARSE_LOCATION)
        ) {
            return "none"
        }
        val background = Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            granted(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
        return if (background) "always" else "foreground"
    }

    private fun openPermissionSettings(type: String?, result: MethodChannel.Result) {
        val packageUri = Uri.parse("package:$packageName")
        // Thử lần lượt: intent đúng nhất trước, trang chung hơn sau (một số máy
        // Xiaomi/Oppo không có trang riêng).
        val intents = when (type) {
            "usage" -> listOf(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
            "overlay" -> listOf(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, packageUri))
            "notifications" -> listOf(
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName),
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, packageUri),
            )
            // Hộp thoại "Cho phép chạy nền" ngay trong app, thay vì bắt tìm app trong danh sách.
            "battery" -> listOf(
                Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, packageUri),
                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
            )
            "autostart" -> listOf(
                Intent().setComponent(
                    ComponentName(
                        "com.miui.securitycenter",
                        "com.miui.permcenter.autostart.AutoStartManagementActivity",
                    ),
                ),
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, packageUri),
            )
            else -> {
                result.error(
                    "BAD_ARGS",
                    "type phải là usage/overlay/notifications/battery/autostart, nhận: $type",
                    null,
                )
                return
            }
        }
        val opened = intents.any { intent -> runCatching { startActivity(intent) }.isSuccess }
        if (opened) {
            result.success(null)
        } else {
            result.error("NO_SETTINGS_SCREEN", "Không mở được trang cài đặt cho $type", null)
        }
    }

    /**
     * Android 13+: hiện hộp thoại xin POST_NOTIFICATIONS và trả về đã cấp hay chưa.
     * Nếu con đã từ chối hẳn, hệ thống không hiện hộp thoại mà trả về `false`
     * ngay; khi đó Dart mở trang cài đặt thông báo.
     */
    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(notificationsEnabled())
            return
        }
        if (pendingNotificationResult != null) {
            result.error("BUSY", "Đang chờ hộp thoại quyền thông báo", null)
            return
        }
        pendingNotificationResult = result
        requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_NOTIFICATIONS,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_NOTIFICATIONS) return
        pendingNotificationResult?.success(notificationsEnabled())
        pendingNotificationResult = null
    }

    private fun notificationsEnabled(): Boolean =
        (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .areNotificationsEnabled()

    private companion object {
        const val CONTROL_CHANNEL = "kidtime/control"
        const val REQUEST_NOTIFICATIONS = 2001
        const val TAG = "KidTimeMain"

        /** Số hiệu AppOps của "Tự khởi động" trên MIUI/HyperOS. */
        const val XIAOMI_OP_AUTOSTART = 10008
    }
}
