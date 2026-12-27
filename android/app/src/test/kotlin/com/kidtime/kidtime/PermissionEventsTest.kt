package com.kidtime.kidtime

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class PermissionEventsTest {

    private fun incident(restoredAt: Long = 0L, missing: List<String> = listOf("usage")) =
        mapOf<String, Any?>("lostAt" to 1_000L, "restoredAt" to restoredAt, "missing" to missing)

    @Test
    fun anOpenIncidentOnlyReportsTheLoss() {
        val event = PermissionEvents.eventsOf(incident()).single()
        assertEquals("permission_lost", event.type)
        assertEquals(listOf("usage"), event.missing)
        assertEquals(1_000L, event.at)
    }

    @Test
    fun aRestoredIncidentReportsBothTimes() {
        val events = PermissionEvents.eventsOf(incident(restoredAt = 5_000L))
        assertEquals(listOf("permission_lost", "permission_restored"), events.map { it.type })
        assertEquals(listOf(1_000L, 5_000L), events.map { it.at })
    }

    @Test
    fun theSameIncidentAlwaysGetsTheSameId() {
        val both = PermissionEvents.eventsOf(incident(missing = listOf("usage", "overlay"))).single()
        val swapped = PermissionEvents.eventsOf(incident(missing = listOf("overlay", "usage"))).single()
        assertEquals(both.id, swapped.id)
        // Restored không đổi ID của lần mất quyền đã gửi trước đó.
        assertEquals(
            PermissionEvents.eventsOf(incident()).single().id,
            PermissionEvents.eventsOf(incident(restoredAt = 5_000L)).first().id,
        )
    }

    @Test
    fun losingASecondPermissionIsANewEvent() {
        val one = PermissionEvents.eventsOf(incident()).single()
        val two = PermissionEvents.eventsOf(incident(missing = listOf("usage", "overlay"))).single()
        assertNotEquals(one.id, two.id)
    }

    @Test
    fun anIncidentIsFinishedOnlyWhenRestoredAndFullySent() {
        val open = incident()
        assertFalse(PermissionEvents.isFinished(open, PermissionEvents.eventsOf(open).map { it.id }.toSet()))
        val closed = incident(restoredAt = 5_000L)
        val ids = PermissionEvents.eventsOf(closed).map { it.id }
        assertFalse(PermissionEvents.isFinished(closed, setOf(ids.first())))
        assertTrue(PermissionEvents.isFinished(closed, ids.toSet()))
    }

    /** JSON đọc lại từ prefs cho số nhỏ thành Int, không phải Long. */
    @Test
    fun numbersReadBackFromJsonWork() {
        val raw = mapOf<String, Any?>("lostAt" to 1_000, "restoredAt" to 0, "missing" to listOf("overlay"))
        assertEquals(1_000L, PermissionEvents.eventsOf(raw).single().at)
    }
}
