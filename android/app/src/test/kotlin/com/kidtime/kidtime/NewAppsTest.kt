package com.kidtime.kidtime

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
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
    fun `uninstalled apps drop out of the snapshot`() {
        // Gỡ app cũ rồi cài app khác trùng tên gói thì phải là app mới.
        val kept = NewApps.keepInstalled(known, installed = setOf("com.example.homework", "com.example.game"))
        assertEquals(setOf("com.example.homework"), kept)
        assertTrue(NewApps.isNew("com.google.android.youtube", isSystem = false, known = kept))
    }

    @Test
    fun `request id is stable per install and changes on reinstall`() {
        val first = NewApps.requestId("com.example.game", firstInstallTime = 1_000)
        assertEquals(first, NewApps.requestId("com.example.game", firstInstallTime = 1_000))
        assertNotEquals(first, NewApps.requestId("com.example.game", firstInstallTime = 2_000))
        assertFalse("ID không được có dấu /", '/' in first)
    }

    @Test
    fun `can ask again only when no request is still pending`() {
        assertTrue(NewApps.canReask(listOf("denied")))
        assertTrue(NewApps.canReask(emptyList()))
        assertTrue(NewApps.canReask(listOf("denied", "approved", null)))
        assertFalse(NewApps.canReask(listOf("denied", "pending")))
    }

    @Test
    fun `re-ask ids differ from the automatic request and from each other`() {
        val auto = NewApps.requestId("com.example.game", firstInstallTime = 1_000)
        val first = NewApps.reaskId("com.example.game", firstInstallTime = 1_000, previous = 1)
        val second = NewApps.reaskId("com.example.game", firstInstallTime = 1_000, previous = 2)
        assertEquals(3, setOf(auto, first, second).size)
        assertEquals(first, NewApps.reaskId("com.example.game", firstInstallTime = 1_000, previous = 1))
    }

    @Test
    fun `request has only the fields Security Rules allow from the device`() {
        val doc = NewApps.requestDoc("com.example.game", "Game")
        assertEquals(setOf("type", "packageName", "appName", "status"), doc.keys)
        assertEquals("new_app", doc["type"])
        assertEquals("pending", doc["status"])
    }
}
