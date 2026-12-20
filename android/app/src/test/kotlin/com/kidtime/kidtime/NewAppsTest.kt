package com.kidtime.kidtime

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class NewAppsTest {

    @Test
    fun `an app installed after monitoring started is new`() {
        assertTrue(NewApps.isNew(firstInstallTime = 2_000, isSystem = false, since = 1_000))
    }

    @Test
    fun `apps installed before monitoring started are not new`() {
        assertFalse(NewApps.isNew(firstInstallTime = 500, isSystem = false, since = 1_000))
    }

    @Test
    fun `system apps are never new`() {
        // Cập nhật app hệ thống (Chrome, YouTube) có thể đổi thời điểm cài.
        assertFalse(NewApps.isNew(firstInstallTime = 2_000, isSystem = true, since = 1_000))
    }

    @Test
    fun `nothing is new before the baseline is set`() {
        assertFalse(NewApps.isNew(firstInstallTime = 2_000, isSystem = false, since = 0))
    }

    @Test
    fun `request has only the fields Security Rules allow from the device`() {
        val doc = NewApps.requestDoc("com.example.game", "Game")
        assertEquals(setOf("type", "packageName", "appName", "status"), doc.keys)
        assertEquals("new_app", doc["type"])
        assertEquals("pending", doc["status"])
    }
}
