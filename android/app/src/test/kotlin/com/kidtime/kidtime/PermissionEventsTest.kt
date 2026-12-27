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

    /** usage vẫn tắt; overlay tắt, bật, tắt lại: phải ra hai lần mất overlay riêng. */
    @Test
    fun togglingASecondPermissionIsLoggedEveryTime() {
        var log = emptyList<Map<String, Any?>>()
        log = PermissionEvents.nextIncidents(log, 1L, listOf("usage"))
        log = PermissionEvents.nextIncidents(log, 2L, listOf("usage", "overlay"))
        log = PermissionEvents.nextIncidents(log, 3L, listOf("usage"))
        log = PermissionEvents.nextIncidents(log, 4L, listOf("usage", "overlay"))
        log = PermissionEvents.nextIncidents(log, 5L, emptyList())

        val events = log.flatMap(PermissionEvents::eventsOf)
        assertEquals(events.size, events.map { it.id }.toSet().size)
        assertEquals(
            listOf(1L, 2L, 4L),
            events.filter { it.type == "permission_lost" }.map { it.at },
        )
        assertEquals(
            listOf(5L, 3L, 5L),
            events.filter { it.type == "permission_restored" }.map { it.at },
        )
    }

    /** Hai quyền mất cùng lúc có cùng lostAt: sự kiện "có lại" không được trùng ID. */
    @Test
    fun permissionsLostTogetherHaveSeparateEvents() {
        val lost = PermissionEvents.nextIncidents(emptyList(), 1L, listOf("usage", "overlay"))
        val events = PermissionEvents.nextIncidents(lost, 2L, emptyList()).flatMap(PermissionEvents::eventsOf)
        assertEquals(4, events.map { it.id }.toSet().size)
    }

    @Test
    fun nothingChangesWhileTheSamePermissionIsMissing() {
        val log = PermissionEvents.nextIncidents(emptyList(), 1L, listOf("usage"))
        assertEquals(log, PermissionEvents.nextIncidents(log, 2L, listOf("usage")))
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
