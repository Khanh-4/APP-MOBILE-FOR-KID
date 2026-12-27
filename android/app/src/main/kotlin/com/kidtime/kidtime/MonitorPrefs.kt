package com.kidtime.kidtime

import android.content.Context
import android.content.pm.ApplicationInfo
import org.json.JSONArray
import org.json.JSONObject
import java.security.MessageDigest

/**
 * Trạng thái giám sát lưu ở native (SharedPreferences), vì [BootReceiver] và
 * [MonitorService] phải đọc được khi app Flutter chưa mở.
 */
class MonitorPrefs(context: Context) {

    private val prefs = context.applicationContext
        .getSharedPreferences(FILE_NAME, Context.MODE_PRIVATE)

    /** Phụ huynh đã bật giám sát cho máy này (giữ qua khởi động lại máy). */
    var enabled: Boolean
        get() = prefs.getBoolean(KEY_ENABLED, false)
        set(value) = prefs.edit().putBoolean(KEY_ENABLED, value).apply()

    /** ID hồ sơ con trên Firestore (`children/{childId}`) mà máy này thuộc về. */
    var childId: String?
        get() = prefs.getString(KEY_CHILD_ID, null)
        set(value) = prefs.edit().putString(KEY_CHILD_ID, value).apply()

    /**
     * SHA-256 của PIN phụ huynh, dạng hex. Hiện luôn `null`: PIN sẽ được gửi
     * xuống cùng luật qua `updateRules` (FR-15, chưa làm).
     */
    var pinHash: String?
        get() = prefs.getString(KEY_PIN_HASH, null)
        set(value) = prefs.edit().putString(KEY_PIN_HASH, value).apply()

    /** Kết quả lần đo gần nhất của service, để Dart đọc và sau này đồng bộ lên Firestore. */
    var lastTotalMin: Int
        get() = prefs.getInt(KEY_LAST_TOTAL_MIN, 0)
        set(value) = prefs.edit().putInt(KEY_LAST_TOTAL_MIN, value).apply()

    /** Thời điểm (epoch ms) service đo lần cuối; 0 nếu chưa đo. Dùng làm `lastSeen`. */
    var lastTickAt: Long
        get() = prefs.getLong(KEY_LAST_TICK_AT, 0L)
        set(value) = prefs.edit().putLong(KEY_LAST_TICK_AT, value).apply()

    /**
     * Trạng thái HIỆN TẠI: lúc (epoch ms) bắt đầu thiếu quyền bắt buộc (Usage
     * Access hoặc overlay), 0 khi đang đủ quyền. Lịch sử nằm ở [permissionIncidents].
     */
    var permissionLostAt: Long
        get() = prefs.getLong(KEY_PERMISSION_LOST_AT, 0L)
        set(value) = prefs.edit().putLong(KEY_PERMISSION_LOST_AT, value).apply()

    /**
     * Nhật ký các lần mất quyền CHƯA báo cho phụ huynh, cũ trước mới sau:
     * `{lostAt, restoredAt (0 = vẫn đang thiếu), missing: ["usage", "overlay"]}`.
     *
     * Không xoá khi con bật lại quyền: tắt rồi bật lại nhanh vẫn để lại dấu
     * vết. Chỉ đồng bộ Firestore mới được xoá, sau khi đã gửi lên thành công.
     * Giữ tối đa [MAX_INCIDENTS] lần gần nhất để prefs không phình mãi.
     */
    val permissionIncidents: List<Map<String, Any?>>
        get() = readIncidents().let { arr -> (0 until arr.length()).map { toMap(arr.getJSONObject(it)) } }

    /**
     * Bắt đầu lần mất quyền mới, hoặc thêm quyền thiếu vào lần đang mở (lấy
     * hợp: thiếu cả hai rồi bật lại một thì vẫn ghi là đã từng thiếu cả hai).
     */
    fun recordPermissionLost(at: Long, missing: List<String>) {
        val arr = readIncidents()
        val last = arr.optJSONObject(arr.length() - 1)
        if (last != null && last.optLong("restoredAt") == 0L) {
            val before = last.optJSONArray("missing")
                ?.let { old -> (0 until old.length()).map { old.getString(it) } }
                .orEmpty()
            last.put("missing", JSONArray((before + missing).distinct()))
        } else {
            arr.put(JSONObject().put("lostAt", at).put("restoredAt", 0L).put("missing", JSONArray(missing)))
        }
        while (arr.length() > MAX_INCIDENTS) arr.remove(0)
        prefs.edit().putString(KEY_PERMISSION_INCIDENTS, arr.toString()).apply()
    }

    /** Đóng lần mất quyền đang mở (con đã bật lại quyền). */
    fun recordPermissionRestored(at: Long) {
        val arr = readIncidents()
        val last = arr.optJSONObject(arr.length() - 1) ?: return
        if (last.optLong("restoredAt") != 0L) return
        last.put("restoredAt", at)
        prefs.edit().putString(KEY_PERMISSION_INCIDENTS, arr.toString()).apply()
    }

    /** Xoá các lần mất quyền đã báo xong cho phụ huynh ([PermissionEvents]), nhận ra theo `lostAt`. */
    fun removePermissionIncidents(lostAt: Set<Long>) {
        if (lostAt.isEmpty()) return
        val arr = readIncidents()
        val kept = JSONArray()
        for (i in 0 until arr.length()) {
            val item = arr.getJSONObject(i)
            if (item.optLong("lostAt") !in lostAt) kept.put(item)
        }
        prefs.edit().putString(KEY_PERMISSION_INCIDENTS, kept.toString()).apply()
    }

    /** ID các sự kiện đã gửi của những lần mất quyền còn trong nhật ký. */
    var sentPermissionEvents: Set<String>
        get() = prefs.getStringSet(KEY_SENT_PERMISSION_EVENTS, null)?.toSet().orEmpty()
        set(value) = prefs.edit().putStringSet(KEY_SENT_PERMISSION_EVENTS, value).apply()

    private fun readIncidents(): JSONArray =
        prefs.getString(KEY_PERMISSION_INCIDENTS, null)
            ?.let { runCatching { JSONArray(it) }.getOrNull() }
            ?: JSONArray()

    /**
     * Tên gói các app đã có trên máy lúc service chạy lần đầu (FR-12, [NewApps]);
     * null khi chưa chụp. App không có trong đây (và không phải app hệ thống)
     * là app mới. Không đổi khi liên kết lại.
     */
    var knownApps: Set<String>?
        // Sao chép: không được sửa Set mà getStringSet trả về.
        get() = prefs.getStringSet(KEY_KNOWN_APPS, null)?.toSet()
        set(value) = prefs.edit().putStringSet(KEY_KNOWN_APPS, value).apply()

    /** Các app mới đã xin phụ huynh duyệt, khoá `"childId|tên gói"`. */
    fun hasRequestedApp(key: String): Boolean = key in requestedApps()

    fun addRequestedApp(key: String) {
        prefs.edit().putStringSet(KEY_REQUESTED_APPS, requestedApps() + key).apply()
    }

    fun removeRequestedApp(key: String) {
        prefs.edit().putStringSet(KEY_REQUESTED_APPS, requestedApps() - key).apply()
    }

    /** Quên mọi lần đã xin duyệt [pkg] (với mọi hồ sơ con), ví dụ khi app bị gỡ. */
    fun removeRequestedAppsFor(pkg: String) {
        val all = requestedApps()
        val kept = all.filterNot { it.endsWith("|$pkg") }.toSet()
        if (kept.size != all.size) prefs.edit().putStringSet(KEY_REQUESTED_APPS, kept).apply()
    }

    // Sao chép: không được sửa Set mà getStringSet trả về.
    private fun requestedApps(): Set<String> =
        prefs.getStringSet(KEY_REQUESTED_APPS, null)?.toSet().orEmpty()

    /**
     * Luật đang áp dụng (`updateRules`). Lưu dạng JSON để service vẫn áp luật
     * sau khi bị kill hoặc khởi động lại máy, khi chưa nhận được luật mới.
     * JSON hỏng hoặc chưa có luật thì trả [Rules.NONE] (không khoá gì).
     */
    val rules: Rules
        get() = prefs.getString(KEY_RULES, null)
            ?.let { json -> runCatching { Rules.fromMap(toMap(JSONObject(json))) }.getOrNull() }
            ?: Rules.NONE

    fun saveRules(map: Map<*, *>) {
        prefs.edit().putString(KEY_RULES, JSONObject(map).toString()).apply()
    }

    /**
     * Có cho phép tắt giám sát với [pin] người dùng vừa nhập hay không
     * (`stopMonitoring` trong docs/05-native-bridge.md).
     *
     * [storedHash] là [pinHash] (null khi phụ huynh chưa đặt PIN); so sánh với
     * [sha256Hex] của [pin]. [pin] là null hoặc rỗng khi gọi mà không nhập PIN.
     */
    fun canStop(pin: String?, storedHash: String? = pinHash): Boolean {
        // Chưa đặt PIN: chỉ bản debug được tắt (để thử khi FR-15 chưa có).
        // Bản release từ chối, để con không tự tắt được khi phụ huynh quên đặt PIN.
        if (storedHash == null) return debuggable
        if (pin.isNullOrEmpty()) return false
        // So sánh thời gian hằng: không lộ hash khớp được bao nhiêu ký tự.
        return MessageDigest.isEqual(
            sha256Hex(pin).toByteArray(Charsets.UTF_8),
            storedHash.toByteArray(Charsets.UTF_8),
        )
    }

    private val debuggable =
        (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0

    companion object {
        private const val FILE_NAME = "kidtime_monitor"
        private const val KEY_ENABLED = "enabled"
        private const val KEY_CHILD_ID = "child_id"
        private const val KEY_PIN_HASH = "pin_hash"
        private const val KEY_LAST_TOTAL_MIN = "last_total_min"
        private const val KEY_LAST_TICK_AT = "last_tick_at"
        private const val KEY_RULES = "rules_json"
        private const val KEY_PERMISSION_LOST_AT = "permission_lost_at"
        private const val KEY_PERMISSION_INCIDENTS = "permission_incidents"
        private const val KEY_SENT_PERMISSION_EVENTS = "sent_permission_events"
        private const val MAX_INCIDENTS = 50
        private const val KEY_KNOWN_APPS = "known_apps"
        private const val KEY_REQUESTED_APPS = "requested_apps"

        /** JSONObject/JSONArray lồng nhau thành Map/List thường cho [Rules.fromMap]. */
        private fun toMap(json: JSONObject): Map<String, Any?> =
            json.keys().asSequence().associateWith { toPlain(json.get(it)) }

        private fun toPlain(value: Any?): Any? = when (value) {
            is JSONObject -> toMap(value)
            is JSONArray -> (0 until value.length()).map { toPlain(value.get(it)) }
            JSONObject.NULL -> null
            else -> value
        }

        fun sha256Hex(text: String): String =
            MessageDigest.getInstance("SHA-256")
                .digest(text.toByteArray(Charsets.UTF_8))
                .joinToString("") { "%02x".format(it) }
    }
}
