package com.kidtime.kidtime

import java.time.DayOfWeek
import java.time.LocalDateTime
import java.time.LocalTime

/**
 * Luật của một máy con, theo `children/{childId}/rules/current` cộng `paused`
 * (docs/04-data-model.md, `updateRules` trong docs/05-native-bridge.md).
 *
 * Kotlin thuần, không phụ thuộc Android, để unit test trên JVM (NFR-12).
 */
data class Rules(
    /** Giới hạn tổng theo thứ; thiếu ngày nào thì ngày đó không giới hạn tổng. */
    val dailyLimitMin: Map<DayOfWeek, Int> = emptyMap(),
    val appLimits: Map<String, Int> = emptyMap(),
    val blockedApps: Set<String> = emptySet(),
    val schedules: List<Schedule> = emptyList(),
    /** Ngày (`yyyy-MM-dd`) được duyệt thêm giờ và số phút thêm (FR-11). */
    val bonusDate: String? = null,
    val bonusMinutes: Int = 0,
    /** App mới cài đã được phụ huynh duyệt (FR-12). */
    val approvedApps: Set<String> = emptySet(),
    val paused: Boolean = false,
) {
    companion object {
        val NONE = Rules()

        private val DAY_KEYS = mapOf(
            "mon" to DayOfWeek.MONDAY, "tue" to DayOfWeek.TUESDAY,
            "wed" to DayOfWeek.WEDNESDAY, "thu" to DayOfWeek.THURSDAY,
            "fri" to DayOfWeek.FRIDAY, "sat" to DayOfWeek.SATURDAY,
            "sun" to DayOfWeek.SUNDAY,
        )

        /**
         * Đọc từ Map nhận qua MethodChannel (hoặc JSON đã lưu). Trường sai kiểu
         * bị bỏ qua thay vì làm hỏng cả bộ luật: thà áp thiếu một luật còn hơn
         * không áp luật nào.
         */
        fun fromMap(map: Map<*, *>): Rules {
            val bonus = map["bonus"] as? Map<*, *>
            return Rules(
                dailyLimitMin = (map["dailyLimitMin"] as? Map<*, *>).orEmpty()
                    .mapNotNull { (k, v) ->
                        val day = DAY_KEYS[k] ?: return@mapNotNull null
                        val min = (v as? Number)?.toInt() ?: return@mapNotNull null
                        day to min
                    }.toMap(),
                appLimits = (map["appLimits"] as? Map<*, *>).orEmpty()
                    .mapNotNull { (k, v) ->
                        val pkg = k as? String ?: return@mapNotNull null
                        val min = (v as? Number)?.toInt() ?: return@mapNotNull null
                        pkg to min
                    }.toMap(),
                blockedApps = (map["blockedApps"] as? List<*>).orEmpty()
                    .filterIsInstance<String>().toSet(),
                schedules = (map["schedules"] as? List<*>).orEmpty()
                    .mapNotNull { (it as? Map<*, *>)?.let(Schedule::fromMap) },
                bonusDate = bonus?.get("date") as? String,
                bonusMinutes = (bonus?.get("minutes") as? Number)?.toInt() ?: 0,
                approvedApps = (map["approvedApps"] as? List<*>).orEmpty()
                    .filterIsInstance<String>().toSet(),
                paused = map["paused"] as? Boolean ?: false,
            )
        }
    }
}

/**
 * Khung giờ cấm (FR-08). [days] theo ISO: 1 = thứ Hai ... 7 = Chủ nhật, là
 * ngày khung giờ BẮT ĐẦU. [end] trước [start] nghĩa là khung kéo qua nửa đêm.
 */
data class Schedule(
    val name: String,
    val days: Set<DayOfWeek>,
    val start: LocalTime,
    val end: LocalTime,
) {
    fun isActive(now: LocalDateTime): Boolean {
        val time = now.toLocalTime()
        val today = now.dayOfWeek
        return if (start <= end) {
            today in days && time >= start && time < end
        } else {
            // Qua đêm: phần tối thuộc hôm nay, phần sáng thuộc khung của hôm qua.
            (today in days && time >= start) ||
                (today.minus(1) in days && time < end)
        }
    }

    companion object {
        fun fromMap(map: Map<*, *>): Schedule? = runCatching {
            Schedule(
                name = map["name"] as? String ?: "",
                days = (map["days"] as List<*>)
                    .map { DayOfWeek.of((it as Number).toInt()) }.toSet(),
                start = LocalTime.parse(map["start"] as String),
                end = LocalTime.parse(map["end"] as String),
            )
        }.getOrNull()
    }
}

/** Lý do khoá; [wire] là giá trị `reason` của sự kiện `lock_shown`. */
enum class LockReason(val wire: String) {
    PAUSED("paused"),
    SCHEDULE("schedule"),
    BLOCKED("blocked"),
    NEW_APP("new_app"),
    APP_LIMIT("app_limit"),
    DAILY_LIMIT("daily_limit"),
}

/**
 * [lock] khác null: phải hiện màn khoá. [minutesLeft]: số phút còn lại nhỏ nhất
 * của app đang mở (giới hạn riêng hoặc tổng ngày), null nếu không giới hạn.
 */
data class Decision(val lock: LockReason?, val minutesLeft: Int?)

object RuleEngine {

    /**
     * Quyết định cho app [foreground] đang mở. [foreground] là null khi đang ở
     * màn hình chính, KidTime hoặc app được miễn: khi đó không bao giờ khoá.
     *
     * [newApps]: các app máy con biết là mới cài sau khi bắt đầu giám sát
     * (FR-12); app trong đó mà chưa có trong [Rules.approvedApps] thì bị khoá.
     *
     * Thứ tự ưu tiên lý do: tạm dừng > giờ cấm > app bị chặn > app mới chờ
     * duyệt > giới hạn app > giới hạn ngày; lý do đứng trước là lời giải thích rõ nhất cho trẻ.
     * Thêm giờ được duyệt hôm nay cộng vào cả giới hạn ngày lẫn giới hạn app,
     * để "xin thêm 15 phút" mở được app vừa bị khoá (kịch bản demo 2).
     */
    fun decide(
        rules: Rules,
        now: LocalDateTime,
        totalMin: Int,
        appMin: Map<String, Int>,
        foreground: String?,
        newApps: Set<String> = emptySet(),
    ): Decision {
        if (foreground == null) return Decision(lock = null, minutesLeft = null)
        if (rules.paused) return Decision(LockReason.PAUSED, 0)
        if (rules.schedules.any { it.isActive(now) }) return Decision(LockReason.SCHEDULE, 0)
        if (foreground in rules.blockedApps) return Decision(LockReason.BLOCKED, 0)
        if (foreground in newApps && foreground !in rules.approvedApps) {
            return Decision(LockReason.NEW_APP, 0)
        }

        val bonus = if (rules.bonusDate == now.toLocalDate().toString()) rules.bonusMinutes else 0
        val appLeft = rules.appLimits[foreground]
            ?.let { it + bonus - (appMin[foreground] ?: 0) }
        val dailyLeft = rules.dailyLimitMin[now.dayOfWeek]
            ?.let { it + bonus - totalMin }

        if (appLeft != null && appLeft <= 0) return Decision(LockReason.APP_LIMIT, 0)
        if (dailyLeft != null && dailyLeft <= 0) return Decision(LockReason.DAILY_LIMIT, 0)
        val left = listOfNotNull(appLeft, dailyLeft).minOrNull()
        return Decision(lock = null, minutesLeft = left)
    }
}
