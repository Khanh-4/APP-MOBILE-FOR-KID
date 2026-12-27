package com.kidtime.kidtime

import android.content.Context
import android.os.BatteryManager
import android.util.Log
import com.google.android.gms.tasks.Task
import com.google.firebase.FirebaseApp
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.firestore.FieldValue
import com.google.firebase.firestore.FirebaseFirestore

/**
 * Ghi số phút dùng hôm nay, mức pin và lần online cuối lên Firestore ngay trong
 * [MonitorService], nên vẫn chạy khi app đã đóng (ADR-005; FR-05, FR-06; Khánh).
 *
 * Dùng chính phiên đăng nhập ẩn danh mà phần Flutter tạo lúc liên kết máy:
 * FlutterFire và code này dùng chung Firebase SDK native trong cùng process,
 * nên Security Rules nhận ra đây là máy của con (`deviceUid == auth.uid`).
 *
 * Chỉ gọi từ luồng tick. Không chặn luồng: Firestore trả về Task, mất mạng thì
 * SDK tự xếp hàng các lần ghi và gửi lại khi có mạng.
 */
class FirestoreSync(private val context: Context) {

    private var lastSyncAt = 0L
    private var lastSeenAt = 0L
    private var lastSyncedDay: String? = null
    private val labels = HashMap<String, String>()

    fun maybePush(now: Long, day: String, childId: String?, totalMin: Int, appMin: Map<String, Int>) {
        if (childId == null) return
        if (!CloudSync.shouldSync(now, lastSyncAt, day, lastSyncedDay)) return
        if (!canWrite()) return
        lastSyncAt = now
        lastSyncedDay = day

        val db = FirebaseFirestore.getInstance()
        val child = db.collection("children").document(childId)
        val usage = CloudSync.usageDoc(totalMin, appMin, ::appLabel) +
            ("updatedAt" to FieldValue.serverTimestamp())
        // Ghi đè cả document của ngày: số phút trong ngày chỉ tăng, bản mới luôn đủ.
        child.collection("usage").document(day).set(usage)
            .addOnFailureListener { Log.w(TAG, "Không ghi được usage/$day", it) }

        writeLastSeen(now, childId)
    }

    /**
     * Chỉ báo máy còn online và mức pin, dùng khi màn hình tắt. Không đụng tới
     * [lastSyncAt], để con mở máy là số phút được ghi ngay. [onDone] luôn được
     * gọi đúng một lần khi ghi xong; mất mạng thì chỉ gọi khi có mạng lại.
     * [isMonitoring] chỉ được hỏi khi đã tới lúc ghi: không còn giám sát được thì
     * không báo online, để phụ huynh vẫn thấy máy con mất kết nối.
     */
    fun heartbeat(
        now: Long,
        childId: String?,
        isMonitoring: () -> Boolean,
        minGap: Long = CloudSync.INTERVAL_MS,
        onDone: () -> Unit = {},
    ) {
        if (childId == null || !CloudSync.shouldHeartbeat(now, lastSeenAt, minGap) ||
            !isMonitoring() || !canWrite()
        ) {
            onDone()
            return
        }
        writeLastSeen(now, childId).addOnCompleteListener { onDone() }
    }

    /**
     * Không có Firebase (chưa cấu hình) hoặc chưa đăng nhập (chưa liên kết máy)
     * thì không ghi được, thử lại ở lượt sau.
     */
    private fun canWrite(): Boolean =
        FirebaseApp.getApps(context).isNotEmpty() && FirebaseAuth.getInstance().currentUser != null

    /** Rules chỉ cho máy con đổi đúng các trường này của hồ sơ con. */
    private fun writeLastSeen(now: Long, childId: String): Task<Void> {
        lastSeenAt = now
        val fields = buildMap<String, Any> {
            batteryLevel()?.let { put("batteryLevel", it) }
            put("lastSeen", FieldValue.serverTimestamp())
        }
        return FirebaseFirestore.getInstance().collection("children").document(childId).update(fields)
            .addOnFailureListener { Log.w(TAG, "Không ghi được lastSeen", it) }
    }

    /** Tên app con thấy (YouTube...), nhớ lại để không hỏi PackageManager mỗi lần. */
    /** App không thấy được (gói hệ thống ẩn) thì giữ tên gói. */
    @Suppress("DEPRECATION") // Bản dùng ApplicationInfoFlags cần API 33; minSdk là 26.
    private fun appLabel(pkg: String): String = labels.getOrPut(pkg) {
        runCatching {
            val pm = context.packageManager
            pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString()
        }.getOrDefault(pkg)
    }

    private fun batteryLevel(): Int? {
        val bm = context.getSystemService(Context.BATTERY_SERVICE) as? BatteryManager ?: return null
        return bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY).takeIf { it in 0..100 }
    }

    private companion object {
        const val TAG = "KidTimeSync"
    }
}
