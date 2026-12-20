package com.kidtime.kidtime

import android.content.Context
import android.content.pm.ApplicationInfo
import android.util.Log
import com.google.firebase.FirebaseApp
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.firestore.FieldValue
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.FirebaseFirestoreException

/**
 * App mới cài trên máy con bị khoá tới khi phụ huynh duyệt (FR-12; Khánh).
 *
 * "Mới" là app không phải app hệ thống và không có trong [MonitorPrefs.knownApps],
 * danh sách tên gói chụp lúc service chạy lần đầu trên máy ([rememberInstalled]).
 * Không so thời điểm cài (`firstInstallTime`): con chỉnh lùi giờ máy trước khi
 * cài là lách được. Cập nhật app không đổi tên gói nên không thành "mới"; gỡ
 * hẳn app thì tên bị bỏ khỏi danh sách ([forgetUninstalled]), nên cài lại (hay
 * cài app khác trùng tên gói) phải xin duyệt lại.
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

    /**
     * Lần đầu service chạy trên máy: mọi app đang thấy được là app "cũ".
     * Thấy được = app có biểu tượng trên màn hình chính và launcher
     * (`<queries>` trong AndroidManifest), cũng là những app con mở được.
     */
    fun rememberInstalled() {
        @Suppress("DEPRECATION") // Bản dùng PackageInfoFlags cần API 33; minSdk là 26.
        val installed = runCatching { context.packageManager.getInstalledPackages(0) }
            .onFailure { Log.w(TAG, "Không đọc được danh sách app", it) }
            .getOrNull()?.mapTo(HashSet()) { it.packageName }
            ?: return // thử lại lần service chạy sau
        val known = prefs.knownApps
        if (known == null) {
            prefs.knownApps = installed
            Log.i(TAG, "Đã ghi nhớ ${installed.size} app có sẵn trên máy")
            return
        }
        // Bù cho các lần gỡ app lúc service không chạy (lỡ broadcast).
        val kept = keepInstalled(known, installed)
        if (kept.size != known.size) prefs.knownApps = kept
    }

    /** App vừa bị gỡ hẳn (không phải cập nhật): lần sau cài lại là app mới. */
    fun forgetUninstalled(pkg: String) {
        cache.remove(pkg)
        // Cài lại thì gửi yêu cầu mới, không coi là "đã xin" từ lần trước.
        prefs.removeRequestedAppsFor(pkg)
        val known = prefs.knownApps ?: return
        if (pkg in known) prefs.knownApps = known - pkg
    }

    /** [pkg] có phải app mới cài hay không (chưa xét `approvedApps`). */
    fun isNew(pkg: String): Boolean {
        cache[pkg]?.let { return it }
        val known = prefs.knownApps ?: return false
        val info = runCatching { context.packageManager.getPackageInfo(pkg, 0) }.getOrNull()
            // Không đọc được gói: chưa biết, coi như cũ để không khoá nhầm màn hệ
            // thống, nhưng không nhớ kết quả này, tick sau hỏi lại.
            ?: return false
        val system = (info.applicationInfo?.flags ?: 0) and ApplicationInfo.FLAG_SYSTEM != 0
        return isNew(pkg, system, known).also { cache[pkg] = it }
    }

    /** Gói vừa được cài lại hoặc gỡ: tính lại lần sau. */
    fun forget(pkg: String) {
        cache.remove(pkg)
    }

    /**
     * Gửi yêu cầu duyệt [pkg] cho phụ huynh, mỗi lần cài một yêu cầu cho mỗi hồ
     * sơ con. Mất mạng thì Firestore tự xếp hàng; chưa có Firebase/đăng nhập thì
     * thử lại ở lần gọi sau.
     *
     * ID document cố định theo lần cài ([requestId]), không dùng `add()`: mạng
     * chập chờn làm mất xác nhận thì SDK gửi lại, `add()` sẽ thành hai yêu cầu.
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
            .document(requestId(pkg, firstInstallTime(pkg)))
            .set(requestDoc(pkg, appLabel(pkg)) + ("createdAt" to FieldValue.serverTimestamp()))
            .addOnSuccessListener { Log.i(TAG, "Đã xin phụ huynh duyệt app mới $pkg") }
            .addOnFailureListener {
                // PERMISSION_DENIED: thường là yêu cầu đã có (lần gửi trước tới server
                // nhưng mất xác nhận, lần gửi lại thành "sửa", chỉ phụ huynh được sửa).
                // Giữ dấu "đã gửi", không thì mỗi tick đang khoá lại ghi một lần.
                val denied = (it as? FirebaseFirestoreException)?.code ==
                    FirebaseFirestoreException.Code.PERMISSION_DENIED
                Log.w(TAG, "Không gửi được yêu cầu duyệt $pkg (denied=$denied)", it)
                if (!denied) prefs.removeRequestedApp(key)
            }
            .addOnCompleteListener { sending.remove(key) }
    }

    /**
     * Con bấm "Xin bố mẹ lại" trên màn khoá: gửi yêu cầu mới nếu mọi yêu cầu
     * trước cho [pkg] đã được trả lời (thường là bị từ chối). Còn yêu cầu đang
     * chờ thì không gửi, để con không bấm liên tục làm phiền bố mẹ.
     * [done] nhận chuỗi để hiện trên màn khoá, gọi trên main thread.
     */
    fun reask(childId: String?, pkg: String, done: (Int) -> Unit) {
        if (childId == null || FirebaseApp.getApps(context).isEmpty() ||
            FirebaseAuth.getInstance().currentUser == null
        ) {
            done(R.string.lock_reask_failed)
            return
        }
        val requests = FirebaseFirestore.getInstance()
            .collection("children").document(childId).collection("requests")
        // Hai điều kiện bằng: Firestore ghép index một trường, không cần index riêng.
        requests.whereEqualTo("type", "new_app").whereEqualTo("packageName", pkg).get()
            .addOnSuccessListener { snap ->
                val statuses = snap.documents.map { it.getString("status") }
                if (!canReask(statuses)) {
                    done(R.string.lock_reask_pending)
                    return@addOnSuccessListener
                }
                requests.document(reaskId(pkg, firstInstallTime(pkg), statuses.size))
                    .set(requestDoc(pkg, appLabel(pkg)) + ("createdAt" to FieldValue.serverTimestamp()))
                    .addOnSuccessListener {
                        Log.i(TAG, "Đã xin lại phụ huynh duyệt $pkg")
                        done(R.string.lock_reask_sent)
                    }
                    .addOnFailureListener {
                        Log.w(TAG, "Không gửi lại được yêu cầu duyệt $pkg", it)
                        done(R.string.lock_reask_failed)
                    }
            }
            .addOnFailureListener {
                Log.w(TAG, "Không đọc được yêu cầu cũ của $pkg", it)
                done(R.string.lock_reask_failed)
            }
    }

    private fun firstInstallTime(pkg: String): Long =
        runCatching { context.packageManager.getPackageInfo(pkg, 0).firstInstallTime }.getOrDefault(0L)

    @Suppress("DEPRECATION") // Bản dùng ApplicationInfoFlags cần API 33; minSdk là 26.
    private fun appLabel(pkg: String): String = runCatching {
        val pm = context.packageManager
        pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString()
    }.getOrDefault(pkg)

    companion object {
        private const val TAG = "KidTimeNewApps"

        /** Bỏ khỏi [known] các app không còn cài trên máy. */
        fun keepInstalled(known: Set<String>, installed: Set<String>): Set<String> =
            known intersect installed

        /** App không phải app hệ thống và không có trong danh sách app có sẵn [known]. */
        fun isNew(pkg: String, isSystem: Boolean, known: Set<String>): Boolean =
            !isSystem && pkg !in known

        /**
         * ID yêu cầu: cùng một lần cài luôn ra cùng ID (gửi lại không tạo bản
         * trùng), cài lại thì `firstInstallTime` đổi nên là yêu cầu mới.
         */
        fun requestId(pkg: String, firstInstallTime: Long): String = "new_app_${pkg}_$firstInstallTime"

        /**
         * Được xin lại khi không còn yêu cầu nào đang chờ. Không có yêu cầu nào
         * (lần gửi tự động chưa tới server, hoặc phụ huynh đã xoá) cũng được.
         */
        fun canReask(statuses: List<String?>): Boolean = statuses.none { it == "pending" }

        /**
         * ID lần xin lại thứ [previous]: khác ID lần gửi tự động ([requestId]),
         * cố định theo số yêu cầu đã có nên bấm hai lần nhanh không tạo hai bản.
         */
        fun reaskId(pkg: String, firstInstallTime: Long, previous: Int): String =
            "${requestId(pkg, firstInstallTime)}_r$previous"

        /** Các trường Security Rules cho máy con tạo (`firestore.rules`, `requests`). */
        fun requestDoc(pkg: String, appName: String): Map<String, Any> = mapOf(
            "type" to "new_app",
            "packageName" to pkg,
            "appName" to appName,
            "status" to "pending",
        )
    }
}
