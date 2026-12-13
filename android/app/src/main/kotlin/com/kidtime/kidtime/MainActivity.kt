package com.kidtime.kidtime

import android.Manifest
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Cửa vào phía native. Kênh `kidtime/control` theo hợp đồng
 * `docs/05-native-bridge.md`. Đã có: `getPermissionStatus`,
 * `openPermissionSettings`, `getUsageToday`, `startMonitoring`,
 * `stopMonitoring`, `getMonitoringStatus`.
 */
class MainActivity : FlutterActivity() {

    private val usageReader by lazy { UsageStatsReader(applicationContext) }

    // queryEvents có thể mất vài chục ms: chạy ngoài main thread rồi trả kết quả về main.
    private val worker = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CONTROL_CHANNEL)
            .setMethodCallHandler(::onControlCall)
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
        )
    }

    private fun permissionStatus(): Map<String, Any> {
        val power = getSystemService(Context.POWER_SERVICE) as PowerManager
        val notifications = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return mapOf(
            "usage" to usageReader.hasPermission(),
            "overlay" to Settings.canDrawOverlays(this),
            "notifications" to notifications.areNotificationsEnabled(),
            "batteryIgnored" to power.isIgnoringBatteryOptimizations(packageName),
            "location" to locationLevel(),
        )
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
        val intent = when (type) {
            "usage" -> Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
            "overlay" -> Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, packageUri)
            "battery" -> Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            else -> {
                result.error("BAD_ARGS", "type phải là usage/overlay/battery, nhận: $type", null)
                return
            }
        }
        runCatching { startActivity(intent) }
            .onSuccess { result.success(null) }
            .onFailure { result.error("NO_SETTINGS_SCREEN", it.message, null) }
    }

    private companion object {
        const val CONTROL_CHANNEL = "kidtime/control"
    }
}
