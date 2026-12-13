package com.kidtime.kidtime

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import android.os.Process
import java.util.Calendar

/**
 * Đọc thời gian dùng app trong ngày từ UsageStatsManager (FR-05).
 *
 * Dùng `queryEvents` thay vì `queryUsageStats(INTERVAL_DAILY)`: bucket ngày của
 * hệ thống không bắt đầu đúng nửa đêm giờ địa phương, nên cộng sự kiện
 * RESUMED/PAUSED cho số phút khớp với "hôm nay" mà trẻ và phụ huynh hiểu.
 */
class UsageStatsReader(private val context: Context) {

    /** Quyền Usage Access phải bật tay trong Cài đặt; không xin được bằng hộp thoại. */
    fun hasPermission(): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName,
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName,
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    /** Kết quả theo hợp đồng `getUsageToday`: `{totalMin, apps: {pkg: min}}`. */
    fun usageToday(now: Long = System.currentTimeMillis()): Map<String, Any> {
        val start = startOfDay(now)
        return summarize(foregroundMillis(start, now))
    }

    /** Cộng thời gian mỗi package ở foreground trong khoảng [start, end). */
    private fun foregroundMillis(start: Long, end: Long): Map<String, Long> {
        val manager = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val events = manager.queryEvents(start, end)
        val totals = HashMap<String, Long>()
        // Mỗi package có thể chuyển giữa nhiều Activity; ghép RESUMED/PAUSED theo
        // từng Activity để không mất đoạn nào khi Activity mới mở trước khi cũ dừng.
        val resumedAt = HashMap<String, Long>() // key: "pkg/class"
        val seen = HashSet<String>()
        val event = UsageEvents.Event()

        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val pkg = event.packageName ?: continue
            val key = "$pkg/${event.className}"
            when (event.eventType) {
                RESUMED -> {
                    resumedAt.putIfAbsent(key, event.timeStamp)
                    seen.add(key)
                }
                PAUSED, STOPPED -> {
                    val from = resumedAt.remove(key)
                        // Activity đã mở từ trước nửa đêm: PAUSED đầu tiên không có
                        // RESUMED, tính từ đầu ngày. STOPPED ngay sau PAUSED thì bỏ qua.
                        ?: if (seen.add(key)) start else continue
                    totals.merge(pkg, event.timeStamp - from, Long::plus)
                }
            }
        }
        // Activity vẫn đang mở lúc đọc: tính tới hiện tại.
        for ((key, from) in resumedAt) {
            totals.merge(key.substringBefore('/'), end - from, Long::plus)
        }
        return totals
    }

    /**
     * Đổi mili-giây theo package thành kết quả gửi qua kênh:
     * `mapOf("totalMin" to Int, "apps" to Map<String, Int>)`.
     *
     * - Bỏ launcher hệ thống, thanh hệ thống và chính KidTime: trẻ không "dùng app" ở đó.
     * - `totalMin` làm tròn xuống từ TỔNG mili-giây, không cộng phút đã làm tròn
     *   của từng app; nếu không, nhiều lần mở app vài chục giây sẽ không bao giờ
     *   được tính vào giới hạn ngày.
     * - `apps` chỉ giữ app đã đủ 1 phút, nên tổng các app có thể nhỏ hơn `totalMin`.
     */
    private fun summarize(millisByPackage: Map<String, Long>): Map<String, Any> {
        val ignored = setOfNotNull(systemHomePackage(), context.packageName, SYSTEM_UI)
        val counted = millisByPackage.filterKeys { it !in ignored }
        val apps = counted
            .mapValues { (_, millis) -> (millis / MILLIS_PER_MINUTE).toInt() }
            .filterValues { it > 0 }
        val totalMin = (counted.values.sum() / MILLIS_PER_MINUTE).toInt()
        return mapOf("totalMin" to totalMin, "apps" to apps)
    }

    /**
     * Launcher mặc định, chỉ khi nó là app hệ thống; ngược lại trả `null` (vẫn tính).
     *
     * Không bỏ qua MỌI app khai báo intent HOME: app nào cũng khai báo được,
     * nên trẻ có thể cài một "launcher" để thời gian dùng không bị đếm. Launcher
     * bên thứ ba bị đếm thừa còn hơn bỏ sót.
     */
    private fun systemHomePackage(): String? {
        val home = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val info = context.packageManager
            .resolveActivity(home, PackageManager.MATCH_DEFAULT_ONLY)
            ?.activityInfo ?: return null
        // Chưa chọn launcher mặc định thì kết quả là hộp chọn của hệ thống ("android").
        if (info.packageName == "android") return null
        val isSystem = (info.applicationInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0
        return if (isSystem) info.packageName else null
    }

    private fun startOfDay(now: Long): Long = Calendar.getInstance().apply {
        timeInMillis = now
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }.timeInMillis

    private companion object {
        // ACTIVITY_RESUMED/PAUSED (API 29) có cùng giá trị với MOVE_TO_FOREGROUND/BACKGROUND
        // cũ, nên dùng hằng số chung để chạy được cả trên minSdk 26.
        const val RESUMED = 1
        const val PAUSED = 2
        const val STOPPED = 23 // ACTIVITY_STOPPED, API 29

        const val MILLIS_PER_MINUTE = 60_000L
        const val SYSTEM_UI = "com.android.systemui"
    }
}
