package com.kidtime.kidtime

import android.content.Context
import android.util.Log
import com.google.firebase.FirebaseApp
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.ListenerRegistration

/**
 * Nghe luật của máy con trên Firestore ngay trong [MonitorService], nên phụ huynh
 * bấm Tạm dừng, đổi luật hay duyệt thêm giờ đều tới máy con kể cả khi app đã
 * đóng (ADR-005; FR-09, FR-10, FR-11; Khánh).
 *
 * Nghe `children/{childId}` (cờ `paused`) và `children/{childId}/rules/current`,
 * ghép bằng [CloudSync.deviceRules] rồi lưu vào [MonitorPrefs] y như `updateRules`
 * từ Flutter, nên service áp luật mới ở tick sau. Mất mạng hay bị chặn đọc thì
 * giữ luật cũ đã lưu, không bao giờ mở khoá vì thiếu dữ liệu.
 *
 * Mọi hàm chạy trên main thread, cùng luồng với callback của Firestore, nên
 * không cần khoá. Tick (luồng nền) chỉ đọc [listeningTo]; thấy khác childId thì
 * post [ensure] sang main. Nhờ vậy listener tự đăng ký khi Firebase vừa sẵn sàng
 * (máy vừa liên kết xong). Gọi [stop] khi service dừng.
 */
class FirestoreRules(private val context: Context, private val prefs: MonitorPrefs) {

    /** childId đang nghe; tick đọc từ luồng khác nên cần @Volatile. */
    @Volatile
    var listeningTo: String? = null
        private set
    private var registrations: List<ListenerRegistration> = emptyList()

    private var childDoc: Map<String, Any?>? = null
    private var childLoaded = false
    private var rulesDoc: Map<String, Any?>? = null
    private var rulesLoaded = false
    private var lastSaved: Map<String, Any?>? = null

    fun ensure(childId: String?) {
        if (childId == listeningTo) return
        stop()
        if (childId == null) return
        // Chưa cấu hình Firebase hoặc chưa đăng nhập (chưa liên kết): thử lại tick sau.
        if (FirebaseApp.getApps(context).isEmpty()) return
        if (FirebaseAuth.getInstance().currentUser == null) return

        val child = FirebaseFirestore.getInstance().collection("children").document(childId)
        listeningTo = childId
        registrations = listOf(
            child.addSnapshotListener { snap, error ->
                if (error != null) return@addSnapshotListener onError("children/$childId", error)
                // Hồ sơ con không có (bị xoá, hoặc cache trống lúc mất mạng):
                // không biết có đang Tạm dừng không, nên giữ luật cũ.
                if (snap == null || !snap.exists()) return@addSnapshotListener
                childDoc = snap.data
                childLoaded = true
                save()
            },
            child.collection("rules").document("current").addSnapshotListener { snap, error ->
                if (error != null) return@addSnapshotListener onError("rules/current", error)
                if (snap == null) return@addSnapshotListener
                // "Chưa đặt luật" chỉ tin khi server xác nhận. Cache trống lúc
                // service khởi động không có mạng cũng trả về exists() == false,
                // và lưu nó sẽ xoá luật đã lưu, tức mở khoá máy.
                if (!snap.exists() && snap.metadata.isFromCache) return@addSnapshotListener
                rulesDoc = snap.data
                rulesLoaded = true
                save()
            },
        )
    }

    fun stop() {
        registrations.forEach { it.remove() }
        registrations = emptyList()
        listeningTo = null
        childDoc = null
        rulesDoc = null
        childLoaded = false
        rulesLoaded = false
        lastSaved = null
    }

    /**
     * Chỉ lưu khi CẢ HAI document đã về ít nhất một lần (giống bản Dart): lưu
     * sớm với nửa dữ liệu sẽ thành "không có luật" và mở khoá máy trong chốc lát.
     */
    private fun save() {
        if (!childLoaded || !rulesLoaded) return
        val rules = CloudSync.deviceRules(childDoc, rulesDoc)
        if (rules == lastSaved) return // đổi trường khác (lastSeen, pin...) thì bỏ qua
        lastSaved = rules
        prefs.saveRules(rules)
        MonitorService.rulesDirty = true
        Log.i(TAG, "Nhận luật mới từ Firestore (paused=${rules["paused"]})")
    }

    private fun onError(what: String, error: Exception) {
        // Ví dụ phụ huynh xoá con (permission-denied). Listener đã ngừng: lần ensure
        // sau với cùng childId sẽ không đăng ký lại, tránh lặp lỗi mỗi giây.
        Log.w(TAG, "Không nghe được $what, giữ luật cũ", error)
    }

    private companion object {
        const val TAG = "KidTimeRules"
    }
}
