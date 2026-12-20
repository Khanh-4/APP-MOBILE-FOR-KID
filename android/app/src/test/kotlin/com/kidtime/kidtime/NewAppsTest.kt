package com.kidtime.kidtime

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class NewAppsTest {

    private val known = setOf("com.google.android.youtube", "com.example.homework")

    @Test
    fun `an app missing from the snapshot is new`() {
        assertTrue(NewApps.isNew("com.example.game", isSystem = false, known = known))
    }

    @Test
    fun `apps already on the device are not new`() {
        // Kể cả khi con chỉnh lùi giờ máy: chỉ so tên gói, không so thời điểm cài.
        assertFalse(NewApps.isNew("com.example.homework", isSystem = false, known = known))
    }

    @Test
    fun `system apps are never new`() {
        assertFalse(NewApps.isNew("com.android.chrome", isSystem = true, known = known))
    }

    @Test
    fun `request has only the fields Security Rules allow from the device`() {
        val doc = NewApps.requestDoc("com.example.game", "Game")
        assertEquals(setOf("type", "packageName", "appName", "status"), doc.keys)
        assertEquals("new_app", doc["type"])
        assertEquals("pending", doc["status"])
    }
}
