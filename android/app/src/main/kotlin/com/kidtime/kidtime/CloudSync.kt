package com.kidtime.kidtime

/**
 * Phần thuần (không Android, không Firebase) của việc đồng bộ lên Firestore,
 * để test được trên JVM như [RuleEngine]. [FirestoreSync] dùng nó để biết
 * KHI NÀO ghi và ghi GÌ (docs/04-data-model.md; FR-05, FR-06; Khánh).
 */
object CloudSync {

    /**
     * Ghi tối đa mỗi 2 phút khi máy đang được dùng: dashboard trễ không quá 2 phút,
     * mà 8 giờ dùng máy chỉ tốn khoảng 480 lượt ghi (gói miễn phí: 20.000/ngày).
     */
    const val INTERVAL_MS = 2 * 60_000L

    /**
     * Có ghi ở tick này không. Lần đầu ([lastSyncAt] = 0) ghi ngay để phụ huynh
     * thấy máy online; sang ngày mới cũng ghi ngay để mở document của ngày mới.
     */
    fun shouldSync(now: Long, lastSyncAt: Long, day: String, lastSyncedDay: String?): Boolean =
        lastSyncAt == 0L || day != lastSyncedDay || now - lastSyncAt >= INTERVAL_MS

    /**
     * Khi màn hình tắt, service không đo gì nhưng vẫn báo "còn online" mỗi 10 phút.
     * Phụ huynh nhận cảnh báo mất kết nối khi `lastSeen` cũ hơn 30 phút (FR-16);
     * Android được phép giao báo thức trễ thêm [HEARTBEAT_WINDOW_MS], nên phải để dư.
     */
    const val HEARTBEAT_MS = 10 * 60_000L

    /** Báo thức không chính xác có thể trễ tới 75% khoảng hẹn. */
    const val HEARTBEAT_WINDOW_MS = HEARTBEAT_MS * 3 / 4

    /**
     * Có gửi heartbeat không, khi lần ghi gần nhất là [lastSeenAt]. Báo thức dùng
     * [minGap] = [INTERVAL_MS]: vừa ghi xong thì thôi, khỏi tốn lượt ghi. Vòng lặp
     * mỗi giây của service dùng [HEARTBEAT_MS].
     */
    fun shouldHeartbeat(now: Long, lastSeenAt: Long, minGap: Long = INTERVAL_MS): Boolean =
        lastSeenAt == 0L || now - lastSeenAt >= minGap

    /**
     * Document `children/{childId}/usage/{yyyy-MM-dd}`, chưa có `updatedAt`
     * (do [FirestoreSync] gắn giờ server). App chưa dùng phút nào thì bỏ, để
     * document nhỏ và biểu đồ không đầy app 0 phút.
     */
    fun usageDoc(totalMin: Int, appMin: Map<String, Int>, appName: (String) -> String): Map<String, Any> =
        mapOf(
            "totalMin" to totalMin,
            "apps" to appMin
                .filterValues { it > 0 }
                .mapValues { (pkg, min) -> mapOf("name" to appName(pkg), "min" to min) },
        )

    /** Các trường của `rules/current` mà [RuleEngine] đọc; trùng `deviceRuleFields` (Dart). */
    val RULE_FIELDS = listOf("dailyLimitMin", "appLimits", "blockedApps", "schedules", "bonus", "approvedApps")

    /**
     * Ghép `rules/current` ([rulesDoc], null nếu phụ huynh chưa đặt luật) với cờ
     * `paused` của `children/{id}` ([childDoc]) thành Map cùng dạng `updateRules`,
     * giống `deviceRulesFrom` bên Dart. Bỏ `updatedAt` (Timestamp không lưu được
     * thành JSON) và `appNames` (chỉ phụ huynh đọc).
     */
    fun deviceRules(childDoc: Map<String, Any?>?, rulesDoc: Map<String, Any?>?): Map<String, Any?> =
        buildMap {
            for (field in RULE_FIELDS) rulesDoc?.get(field)?.let { put(field, it) }
            put("paused", childDoc?.get("paused") == true)
        }
}
