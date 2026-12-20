package com.kidtime.kidtime

import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.provider.Settings
import android.util.Log
import android.view.LayoutInflater
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.TextView

/**
 * Lớp khoá toàn màn hình vẽ đè lên app đang mở (FR-09, ADR-005).
 *
 * Mọi hàm phải gọi trên main thread (WindowManager gắn view vào looper gọi nó).
 * Không tự ẩn: [MonitorService] gọi [hide] khi app trên cùng không còn bị khoá,
 * ví dụ sau khi con bấm "Về màn hình chính".
 */
class LockOverlay(private val context: Context) {

    private val windowManager =
        context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private var view: View? = null
    private var shownReason: LockReason? = null

    val isShowing: Boolean get() = view != null

    fun show(reason: LockReason) {
        if (!Settings.canDrawOverlays(context)) {
            Log.w(TAG, "Chưa có quyền hiển thị trên app khác, không khoá được")
            return
        }
        if (shownReason == reason && view != null) return
        val root = view ?: inflate().also { added ->
            runCatching { windowManager.addView(added, layoutParams()) }
                .onFailure {
                    Log.w(TAG, "Không thêm được overlay", it)
                    return
                }
            view = added
        }
        root.findViewById<TextView>(R.id.lock_title).setText(titleOf(reason))
        root.findViewById<TextView>(R.id.lock_message).setText(messageOf(reason))
        // Thêm giờ chỉ mở được khoá do hết giờ; app mới, giờ nghỉ, tạm dừng thì không.
        root.findViewById<Button>(R.id.lock_ask).visibility =
            if (reason == LockReason.APP_LIMIT || reason == LockReason.DAILY_LIMIT) View.VISIBLE else View.GONE
        shownReason = reason
    }

    fun hide() {
        val current = view ?: return
        runCatching { windowManager.removeView(current) }
        view = null
        shownReason = null
    }

    private fun inflate(): View {
        val root = LayoutInflater.from(context).inflate(R.layout.lock_overlay, null)
        root.findViewById<Button>(R.id.lock_home).setOnClickListener { goHome() }
        root.findViewById<Button>(R.id.lock_ask).setOnClickListener { openKidTime() }
        return root
    }

    private fun goHome() {
        val home = Intent(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_HOME)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(home)
        hide()
    }

    /** Mở KidTime để con xin thêm giờ (màn xin thêm giờ ở Flutter, FR-11). */
    private fun openKidTime() {
        val intent = Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        context.startActivity(intent)
        hide()
    }

    private fun layoutParams() = WindowManager.LayoutParams(
        WindowManager.LayoutParams.MATCH_PARENT,
        WindowManager.LayoutParams.MATCH_PARENT,
        WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
        // Không có FLAG_NOT_FOCUSABLE/NOT_TOUCHABLE: overlay nhận hết chạm và
        // phím Back, nên app bên dưới không dùng được.
        WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
        PixelFormat.OPAQUE,
    )

    private fun titleOf(reason: LockReason) = when (reason) {
        LockReason.PAUSED -> R.string.lock_title_paused
        LockReason.SCHEDULE -> R.string.lock_title_schedule
        LockReason.BLOCKED -> R.string.lock_title_blocked
        LockReason.NEW_APP -> R.string.lock_title_new_app
        LockReason.APP_LIMIT, LockReason.DAILY_LIMIT -> R.string.lock_title_limit
    }

    private fun messageOf(reason: LockReason) = when (reason) {
        LockReason.PAUSED -> R.string.lock_message_paused
        LockReason.SCHEDULE -> R.string.lock_message_schedule
        LockReason.BLOCKED -> R.string.lock_message_blocked
        LockReason.NEW_APP -> R.string.lock_message_new_app
        LockReason.APP_LIMIT -> R.string.lock_message_app_limit
        LockReason.DAILY_LIMIT -> R.string.lock_message_daily_limit
    }

    private companion object {
        const val TAG = "KidTimeLock"
    }
}
