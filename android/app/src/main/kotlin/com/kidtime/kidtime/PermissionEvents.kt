package com.kidtime.kidtime

import android.content.Context
import android.util.Log
import com.google.firebase.FirebaseApp
import com.google.firebase.Timestamp
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.firestore.FieldValue
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.FirebaseFirestoreException
import java.util.Date
import java.util.concurrent.Executor

/**
 * Báo phụ huynh khi con tắt (và bật lại) quyền bắt buộc, bằng document trong
 * `children/{id}/events` (FR-16, docs/04-data-model.md; người phụ trách: Khánh).
 *
 * Nguồn là nhật ký [MonitorPrefs.permissionIncidents]: ghi xuống máy trước, gửi
 * sau, nên mất mạng hay service bị tắt cũng không mất dấu vết. Security Rules
 * chỉ cho máy con TẠO sự kiện, nên mất quyền và có lại quyền là hai document.
 *
 * Mọi hàm và callback chạy trên luồng tick ([executor]), vì nhật ký được sửa
 * theo kiểu đọc rồi ghi.
 */
class PermissionEvents(
    private val context: Context,
    private val prefs: MonitorPrefs,
    private val executor: Executor,
) {
    // true ngay từ đầu: gửi nốt những lần chưa gửi của lần chạy trước.
    private var dirty = true
    private var retryAt = 0L
    private val sending = HashSet<String>()

    /** Nhật ký vừa đổi: lần [push] kế tiếp phải đọc lại. */
    fun changed() {
        dirty = true
    }

    /** Gửi các sự kiện còn thiếu. Gọi được ở mọi tick: không có gì mới thì trả về ngay. */
    fun push(now: Long, childId: String?) {
        if (!dirty || now < retryAt || childId == null) return
        if (FirebaseApp.getApps(context).isEmpty()) return
        if (FirebaseAuth.getInstance().currentUser == null) return
        dirty = false
        val sent = prefs.sentPermissionEvents
        val events = FirebaseFirestore.getInstance()
            .collection("children").document(childId).collection("events")
        for (event in prefs.permissionIncidents.flatMap(::eventsOf)) {
            if (event.id in sent || !sending.add(event.id)) continue
            val doc = mapOf(
                "type" to event.type,
                "missing" to event.missing,
                "at" to Timestamp(Date(event.at)),
                "seen" to false,
                "createdAt" to FieldValue.serverTimestamp(),
            )
            events.document(event.id).set(doc).addOnCompleteListener(executor) { task ->
                sending.remove(event.id)
                // PERMISSION_DENIED: thường là sự kiện đã có (lần trước tới server nhưng
                // mất xác nhận, gửi lại thành "sửa"). Coi như đã gửi, như [NewApps].
                val denied = (task.exception as? FirebaseFirestoreException)?.code ==
                    FirebaseFirestoreException.Code.PERMISSION_DENIED
                if (task.isSuccessful || denied) {
                    Log.i(TAG, "Đã báo phụ huynh: ${event.type} ${event.missing} (denied=$denied)")
                    markSent(event.id)
                } else {
                    Log.w(TAG, "Không gửi được ${event.id}", task.exception)
                    retryAt = System.currentTimeMillis() + RETRY_MS
                    dirty = true
                }
            }
        }
    }

    private fun markSent(id: String) {
        val sent = prefs.sentPermissionEvents + id
        val (done, open) = prefs.permissionIncidents.partition { isFinished(it, sent) }
        prefs.removePermissionIncidents(done.map(::lostAtOf).toSet())
        val stillNeeded = open.flatMap(::eventsOf).map { it.id }.toSet()
        prefs.sentPermissionEvents = sent.filterTo(HashSet()) { it in stillNeeded }
    }

    /** Một document sẽ ghi vào `events`. */
    data class Event(val id: String, val type: String, val missing: List<String>, val at: Long)

    companion object {
        private const val TAG = "KidTimePermission"
        private const val RETRY_MS = 60_000L

        private fun lostAtOf(incident: Map<String, Any?>): Long =
            (incident["lostAt"] as? Number)?.toLong() ?: 0L

        /**
         * Các sự kiện của một lần mất quyền. ID cố định theo lần đó, nên gửi lại
         * không tạo bản trùng; thiếu thêm quyền thứ hai thì ID đổi, thành sự kiện mới.
         */
        fun eventsOf(incident: Map<String, Any?>): List<Event> {
            val lostAt = lostAtOf(incident)
            val restoredAt = (incident["restoredAt"] as? Number)?.toLong() ?: 0L
            val missing = (incident["missing"] as? List<*>).orEmpty().filterIsInstance<String>().sorted()
            return buildList {
                add(Event("permission_lost_${lostAt}_${missing.joinToString("-")}", "permission_lost", missing, lostAt))
                if (restoredAt != 0L) {
                    add(Event("permission_restored_$lostAt", "permission_restored", missing, restoredAt))
                }
            }
        }

        /** Con đã bật lại quyền và mọi sự kiện đã gửi: xoá được khỏi nhật ký. */
        fun isFinished(incident: Map<String, Any?>, sent: Set<String>): Boolean {
            val events = eventsOf(incident)
            return events.any { it.type == "permission_restored" } && events.all { it.id in sent }
        }
    }
}
