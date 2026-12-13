package com.kidtime.kidtime

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * Kênh `kidtime/events` (docs/05-native-bridge.md): [MonitorService] báo lên
 * Flutter khi hiện màn khoá hoặc cảnh báo sắp hết giờ.
 *
 * Service và Activity chạy chung một process nên dùng một object tĩnh. Chỉ có
 * [sink] khi Flutter đang nghe; lúc app đóng, sự kiện bị bỏ (cố ý: thứ cần lưu
 * để báo phụ huynh đi qua [MonitorPrefs], không qua kênh này).
 */
object NativeEvents : EventChannel.StreamHandler {
    const val CHANNEL = "kidtime/events"

    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var sink: EventChannel.EventSink? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    /** Engine bị huỷ mà không gọi [onCancel] (Activity đóng hẳn). */
    fun detach() {
        sink = null
    }

    fun lockShown(reason: LockReason, packageName: String?) = emit(
        mapOf("type" to "lock_shown", "reason" to reason.wire, "packageName" to packageName),
    )

    fun warning(minutesLeft: Int, packageName: String) = emit(
        mapOf("type" to "warning", "minutesLeft" to minutesLeft, "packageName" to packageName),
    )

    /**
     * EventSink chỉ được gọi trên main thread, còn tick chạy ở luồng nền. Đọc
     * [sink] BÊN TRONG post để không gửi vào engine đã huỷ giữa chừng.
     */
    private fun emit(event: Map<String, Any?>) {
        mainHandler.post { sink?.success(event) }
    }
}
