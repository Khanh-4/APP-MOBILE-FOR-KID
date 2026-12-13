package com.kidtime.kidtime

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Bật lại [MonitorService] sau khi khởi động máy hoặc cập nhật app (NFR-03),
 * nếu phụ huynh đã bật giám sát. Không cần mở app Flutter.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            -> runCatching { MonitorService.startIfEnabled(context) }
        }
    }
}
