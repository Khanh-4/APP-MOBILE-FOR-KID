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
     * Thời điểm (epoch ms) service phát hiện thiếu quyền bắt buộc (Usage Access
     * hoặc overlay); 0 khi đủ quyền. Giữ mốc ĐẦU TIÊN để phụ huynh biết con
     * tắt quyền từ lúc nào (gửi lên Firestore khi có đồng bộ).
     */
    var permissionLostAt: Long
        get() = prefs.getLong(KEY_PERMISSION_LOST_AT, 0L)
        set(value) = prefs.edit().putLong(KEY_PERMISSION_LOST_AT, value).apply()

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
