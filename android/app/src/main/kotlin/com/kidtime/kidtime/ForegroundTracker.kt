package com.kidtime.kidtime

import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.telecom.TelecomManager

/**
 * Biết app nào đang ở trên màn hình, đủ nhanh để khoá trong ≤ 2 giây (NFR-02).
 *
 * Chỉ đọc các sự kiện MỚI kể từ lần trước (con trỏ [cursor]) thay vì quét lại
 * cả ngày mỗi giây. Lần đầu quét lùi [INITIAL_LOOKBACK_MS] để biết app đang mở
 * từ trước khi service chạy.
 */
class ForegroundTracker(private val context: Context) {

    private val manager =
        context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
    private var cursor = 0L
    private var current: String? = null

    /** Package đang ở foreground, hoặc null nếu chưa biết. */
    fun current(now: Long = System.currentTimeMillis()): String? {
        val from = if (cursor == 0L) now - INITIAL_LOOKBACK_MS else cursor
        val events = manager.queryEvents(from, now)
        val event = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            if (event.eventType == RESUMED) current = event.packageName
        }
        cursor = now
        return current
    }

    /**
     * App không bao giờ bị khoá: KidTime (để con xin thêm giờ), màn hình chính
     * ĐANG LÀ MẶC ĐỊNH (khoá launcher thì máy không dùng được nữa), thanh hệ
     * thống và app gọi điện mặc định (gọi khẩn cấp luôn phải được).
     *
     * Launcher và app gọi điện chỉ được miễn khi là APP HỆ THỐNG. Vai trò
     * "mặc định" thì con tự đổi được: nếu miễn theo vai trò, con có thể cài một
     * game khai báo intent HOME, đặt nó làm launcher mặc định và né khoá. Launcher
     * bên thứ ba vẫn bị khoá như app thường (thà khoá thừa còn hơn bỏ sót, giống
     * cách [UsageStatsReader] đếm giờ); con vẫn mở được KidTime từ màn khoá.
     */
    fun exemptPackages(): Set<String> {
        val home = context.packageManager
            .resolveActivity(
                Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME),
                PackageManager.MATCH_DEFAULT_ONLY,
            )
            ?.activityInfo?.packageName
            // Chưa chọn launcher mặc định: kết quả là hộp chọn của hệ thống.
            ?.takeUnless { it == "android" }
        val dialer = (context.getSystemService(Context.TELECOM_SERVICE) as? TelecomManager)
            ?.defaultDialerPackage
        return buildSet {
            add(context.packageName)
            add(SYSTEM_UI)
            listOfNotNull(home, dialer).filter(::isSystemApp).forEach(::add)
        }
    }

    /** Cài sẵn trong máy (kể cả đã cập nhật qua Play); trẻ không tự cài được app như vậy. */
    private fun isSystemApp(pkg: String): Boolean {
        val flags = runCatching { context.packageManager.getApplicationInfo(pkg, 0).flags }
            .getOrNull() ?: return false
        val systemBits = ApplicationInfo.FLAG_SYSTEM or ApplicationInfo.FLAG_UPDATED_SYSTEM_APP
        return (flags and systemBits) != 0
    }

    private companion object {
        const val RESUMED = 1 // ACTIVITY_RESUMED / MOVE_TO_FOREGROUND
        const val INITIAL_LOOKBACK_MS = 3 * 60 * 60 * 1000L
        const val SYSTEM_UI = "com.android.systemui"
    }
}
