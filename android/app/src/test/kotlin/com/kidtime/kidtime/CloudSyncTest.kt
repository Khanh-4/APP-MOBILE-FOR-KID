package com.kidtime.kidtime

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class CloudSyncTest {

    private val t0 = 1_000_000L

    @Test
    fun firstTickSyncsRightAway() {
        assertTrue(CloudSync.shouldSync(t0, lastSyncAt = 0L, day = "2026-12-20", lastSyncedDay = null))
    }

    @Test
    fun waitsForTheIntervalOnTheSameDay() {
        val day = "2026-12-20"
        assertFalse(CloudSync.shouldSync(t0 + CloudSync.INTERVAL_MS - 1, t0, day, day))
        assertTrue(CloudSync.shouldSync(t0 + CloudSync.INTERVAL_MS, t0, day, day))
    }

    @Test
    fun aNewDaySyncsRightAway() {
        assertTrue(CloudSync.shouldSync(t0 + 1_000, t0, "2026-12-21", "2026-12-20"))
    }

    @Test
    fun usageDocMatchesTheDataModel() {
        val doc = CloudSync.usageDoc(
            totalMin = 72,
            appMin = mapOf("com.google.android.youtube" to 42, "com.roblox.client" to 30),
        ) { pkg -> if (pkg == "com.google.android.youtube") "YouTube" else pkg }

        assertEquals(72, doc["totalMin"])
        assertEquals(
            mapOf(
                "com.google.android.youtube" to mapOf("name" to "YouTube", "min" to 42),
                "com.roblox.client" to mapOf("name" to "com.roblox.client", "min" to 30),
            ),
            doc["apps"],
        )
    }

    @Test
    fun appsWithZeroMinutesAreLeftOut() {
        val doc = CloudSync.usageDoc(5, mapOf("a" to 5, "b" to 0)) { it }
        assertEquals(setOf("a"), (doc["apps"] as Map<*, *>).keys)
    }
}
