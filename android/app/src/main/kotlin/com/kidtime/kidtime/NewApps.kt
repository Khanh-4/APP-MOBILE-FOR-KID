package com.kidtime.kidtime

import android.content.Context
import android.content.pm.ApplicationInfo
import android.util.Log
import com.google.firebase.FirebaseApp
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.firestore.FieldValue
import com.google.firebase.firestore.FirebaseFirestore

/**
 * App mới cài trên máy con bị khoá tới khi phụ huynh duyệt (FR-12; Khánh).
 *
 * "Mới" là app không phải app hệ thống, cài lần đầu SAU [MonitorPrefs.newAppsSince]
 * (lúc service chạy lần đầu trên máy). Dựa vào `firstInstallTime` nên không
 * phải lưu danh sách app cũ, và cập nhật app không làm nó thành "mới".
 *
 * Phát hiện xong thì tự gửi yêu cầu `new_app` lên `children/{id}/requests`
 * (cùng dạng `ChildRequest.toMap` bên Dart), phụ huynh duyệt là
 * `rules.approvedApps` có tên gói và [RuleEngine] thôi khoá.
 *
 * Chỉ gọi từ luồng tick của [MonitorService].
 */
class NewApps(private val context: Context, private val prefs: MonitorPrefs) {

    private val cache = HashMap<String, Boolean>()
    private val sending = HashSet<String>()

    /** [pkg] có phải app mới cài chưa được duyệt sẵn hay không (chưa xét `approvedApps`). */
    fun isNew(pkg: String): Boolean = cache.getOrPut(pkg) {
        val info = runCatching { context.packageManager.getPackageInfo(pkg, 0) }.getOrNull()
            // Không thấy gói (không khai báo trong <queries>): không biết, coi như cũ.
            ?: return@getOrPut false
        val system = (info.applicationInfo?.flags ?: 0) and ApplicationInfo.FLAG_SYSTEM != 0
        isNew(info.firstInstallTime, system, prefs.newAppsSince)
    }

    /** Gói vừa được cài lại hoặc gỡ: tính lại lần sau. */
    fun forget(pkg: String) {
        cache.remove(pkg)
    }

    /**
     * Gửi yêu cầu duyệt [pkg] cho phụ huynh, mỗi app một lần cho mỗi hồ sơ con.
     * Mất mạng thì Firestore tự xếp hàng; chưa có Firebase/đăng nhập thì thử
     * lại ở lần gọi sau.
     */
    fun requestApproval(childId: String?, pkg: String, rules: Rules) {
        if (childId == null || pkg in rules.approvedApps) return
        val key = "$childId|$pkg"
        if (key in sending || prefs.hasRequestedApp(key)) return
        if (FirebaseApp.getApps(context).isEmpty()) return
        if (FirebaseAuth.getInstance().currentUser == null) return
        sending.add(key)
        // Ghi là "đã gửi" ngay: add() trả lời khi server nhận, lúc mất mạng có
        // thể mất rất lâu, và tick kế tiếp không được gửi trùng.
        prefs.addRequestedApp(key)
        FirebaseFirestore.getInstance()
            .collection("children").document(childId).collection("requests")
            .add(requestDoc(pkg, appLabel(pkg)) + ("createdAt" to FieldValue.serverTimestamp()))
            .addOnSuccessListener { Log.i(TAG, "Đã xin phụ huynh duyệt app mới $pkg") }
            .addOnFailureListener {
                // Bị từ chối (Rules, hết phiên): cho phép gửi lại lần sau.
                Log.w(TAG, "Không gửi được yêu cầu duyệt $pkg", it)
                prefs.removeRequestedApp(key)
            }
            .addOnCompleteListener { sending.remove(key) }
    }

    @Suppress("DEPRECATION") // Bản dùng ApplicationInfoFlags cần API 33; minSdk là 26.
    private fun appLabel(pkg: String): String = runCatching {
        val pm = context.packageManager
        pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString()
    }.getOrDefault(pkg)

    companion object {
        private const val TAG = "KidTimeNewApps"

        /** App cài sau [since] (epoch ms, 0 = chưa đặt mốc) và không phải app hệ thống. */
        fun isNew(firstInstallTime: Long, isSystem: Boolean, since: Long): Boolean =
            since > 0 && !isSystem && firstInstallTime > since

        /** Các trường Security Rules cho máy con tạo (`firestore.rules`, `requests`). */
        fun requestDoc(pkg: String, appName: String): Map<String, Any> = mapOf(
            "type" to "new_app",
            "packageName" to pkg,
            "appName" to appName,
            "status" to "pending",
        )
    }
}
