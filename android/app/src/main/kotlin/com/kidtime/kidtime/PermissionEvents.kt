package com.kidtime.kidtime

import android.content.Context
import android.util.Log
import com.google.firebase.FirebaseApp
import com.google.firebase.Timestamp
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.firestore.DocumentReference
import com.google.firebase.firestore.FieldValue
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.FirebaseFirestoreException
import com.google.firebase.firestore.Source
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

    /** Ghi vào nhật ký khi danh sách quyền đang thiếu đổi thành [missing]. */
    fun record(now: Long, missing: List<String>) {
        val before = prefs.permissionIncidents
        val after = nextIncidents(before, now, missing)
        if (after == before) return
        prefs.permissionIncidents = after
        dirty = true
    }

    /** Gửi các sự kiện còn thiếu. Gọi được ở mọi tick: không có gì mới thì trả về ngay. */
    fun push(now: Long, childId: String?) {
        if (!dirty || now < retryAt || childId == null) return
        if (FirebaseApp.getApps(context).isEmpty()) return
        if (FirebaseAuth.getInstance().currentUser == null) return
        dirty = false
        val sent = prefs.sentPermissionEvents
        val child = FirebaseFirestore.getInstance().collection("children").document(childId)
        val events = child.collection("events")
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
                val denied = (task.exception as? FirebaseFirestoreException)?.code ==
                    FirebaseFirestoreException.Code.PERMISSION_DENIED
                when {
                    task.isSuccessful -> {
                        Log.i(TAG, "Đã báo phụ huynh: ${event.type} ${event.missing}")
                        markSent(event.id)
                    }
                    denied -> confirmAfterDenied(child, event.id)
                    else -> retryLater(event.id, RETRY_MS, task.exception)
                }
            }
        }
    }

    /**
     * Bị từ chối có hai nghĩa: sự kiện đã có trên server (lần trước mất xác nhận,
     * gửi lại thành "sửa"), hoặc máy này không còn được ghi (đã gỡ liên kết).
     * Rules chỉ cho đọc hồ sơ con khi máy còn liên kết, mà còn liên kết thì được
     * tạo sự kiện mới; nên đọc được nghĩa là sự kiện đã có. Không đọc được thì
     * giữ nguyên nhật ký, không được coi là đã báo.
     */
    private fun confirmAfterDenied(child: DocumentReference, id: String) {
        val uid = FirebaseAuth.getInstance().currentUser?.uid
        child.get(Source.SERVER).addOnCompleteListener(executor) { task ->
            if (uid != null && task.isSuccessful && task.result?.getString("deviceUid") == uid) {
                Log.i(TAG, "Sự kiện đã có trên server: $id")
                markSent(id)
            } else {
                retryLater(id, DENIED_RETRY_MS, task.exception)
            }
        }
    }

    private fun retryLater(id: String, delayMs: Long, cause: Exception?) {
        Log.w(TAG, "Chưa báo được $id, thử lại sau", cause)
        sending.remove(id)
        retryAt = System.currentTimeMillis() + delayMs
        dirty = true
    }

    private fun markSent(id: String) {
        sending.remove(id)
        val sent = prefs.sentPermissionEvents + id
        val open = prefs.permissionIncidents.filterNot { isFinished(it, sent) }
        prefs.permissionIncidents = open
        val stillNeeded = open.flatMap(::eventsOf).map { it.id }.toSet()
        prefs.sentPermissionEvents = sent.filterTo(HashSet()) { it in stillNeeded }
    }

    /** Một document sẽ ghi vào `events`. */
    data class Event(val id: String, val type: String, val missing: List<String>, val at: Long)

    companion object {
        private const val TAG = "KidTimePermission"
        private const val RETRY_MS = 60_000L
        private const val DENIED_RETRY_MS = 60 * 60_000L

        private fun time(incident: Map<String, Any?>, key: String): Long =
            (incident[key] as? Number)?.toLong() ?: 0L

        private fun missingOf(incident: Map<String, Any?>): List<String> =
            (incident["missing"] as? List<*>).orEmpty().filterIsInstance<String>().sorted()

        /**
         * Nhật ký sau khi danh sách quyền đang thiếu đổi thành [missing]: đóng các
         * lần đã bật lại, mở một lần mới cho mỗi quyền vừa mất. Tách theo từng
         * quyền để tắt/bật quyền thứ hai nhiều lần vẫn được ghi đủ từng lần, dù
         * quyền thứ nhất vẫn đang tắt.
         */
        fun nextIncidents(
            incidents: List<Map<String, Any?>>,
            now: Long,
            missing: List<String>,
        ): List<Map<String, Any?>> {
            val updated = incidents.map {
                val restored = time(it, "restoredAt") == 0L && missingOf(it).none { p -> p in missing }
                if (restored) it + ("restoredAt" to now) else it
            }
            val open = updated.filter { time(it, "restoredAt") == 0L }.flatMap(::missingOf)
            return updated + (missing - open.toSet()).map {
                mapOf("lostAt" to now, "restoredAt" to 0L, "missing" to listOf(it))
            }
        }

        /** Các sự kiện của một lần mất quyền. ID cố định, nên gửi lại không tạo bản trùng. */
        fun eventsOf(incident: Map<String, Any?>): List<Event> {
            val lostAt = time(incident, "lostAt")
            val restoredAt = time(incident, "restoredAt")
            val missing = missingOf(incident)
            val key = "${lostAt}_${missing.joinToString("-")}"
            return buildList {
                add(Event("permission_lost_$key", "permission_lost", missing, lostAt))
                if (restoredAt != 0L) {
                    add(Event("permission_restored_$key", "permission_restored", missing, restoredAt))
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
