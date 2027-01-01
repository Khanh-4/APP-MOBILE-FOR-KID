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

    /** FR-05: khi có mạng, số phút lên Firestore ít nhất mỗi phút một lần. */
    @Test
    fun syncsAtLeastOnceAMinute() {
        val day = "2026-12-20"
        assertTrue(CloudSync.shouldSync(t0 + 60_000L, t0, day, day))
    }

    @Test
    fun aNewDaySyncsRightAway() {
        assertTrue(CloudSync.shouldSync(t0 + 1_000, t0, "2026-12-21", "2026-12-20"))
    }

    @Test
    fun heartbeatIsSkippedRightAfterAnotherWrite() {
        assertTrue(CloudSync.shouldHeartbeat(t0, lastSeenAt = 0L))
        assertFalse(CloudSync.shouldHeartbeat(t0 + CloudSync.INTERVAL_MS - 1, t0))
        assertTrue(CloudSync.shouldHeartbeat(t0 + CloudSync.INTERVAL_MS, t0))
    }

    @Test
    fun tickHeartbeatWaitsForTheLongerGap() {
        val gap = CloudSync.HEARTBEAT_MS
        assertFalse(CloudSync.shouldHeartbeat(t0 + gap - 1, t0, gap))
        assertTrue(CloudSync.shouldHeartbeat(t0 + gap, t0, gap))
    }

    /** Dashboard báo mất kết nối khi quá 30 phút: báo thức trễ hết mức vẫn chưa bị báo nhầm. */
    @Test
    fun aLateHeartbeatDoesNotLookOffline() {
        val worstGap = CloudSync.INTERVAL_MS + CloudSync.HEARTBEAT_MS + CloudSync.HEARTBEAT_WINDOW_MS
        assertTrue(worstGap < 30 * 60_000L)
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

    @Test
    fun deviceRulesKeepsOnlyRuleFieldsAndAddsPaused() {
        val rules = CloudSync.deviceRules(
            childDoc = mapOf("paused" to true, "name" to "Bin", "batteryLevel" to 80L),
            rulesDoc = mapOf(
                "dailyLimitMin" to mapOf("sun" to 240L),
                "bonus" to mapOf("date" to "2026-12-20", "minutes" to 15L),
                "appNames" to mapOf("com.google.android.youtube" to "YouTube"),
                "updatedAt" to Any(), // Timestamp trên Firestore
            ),
        )
        assertEquals(setOf("dailyLimitMin", "bonus", "paused"), rules.keys)
        assertEquals(true, rules["paused"])
    }

    @Test
    fun deviceRulesWithoutRulesDocIsOnlyPaused() {
        assertEquals(mapOf("paused" to false), CloudSync.deviceRules(mapOf("name" to "Bin"), null))
        assertEquals(mapOf("paused" to false), CloudSync.deviceRules(null, null))
    }

    @Test
    fun ruleEngineReadsWhatFirestoreSends() {
        // Firestore trả số nguyên dạng Long; RuleEngine phải đọc được.
        val rules = Rules.fromMap(
            CloudSync.deviceRules(
                mapOf("paused" to false),
                mapOf(
                    "dailyLimitMin" to mapOf("sun" to 240L),
                    "bonus" to mapOf("date" to "2026-12-20", "minutes" to 15L),
                ),
            ),
        )
        assertEquals(240, rules.dailyLimitMin[java.time.DayOfWeek.SUNDAY])
        assertEquals(15, rules.bonusMinutes)
        assertFalse(rules.paused)
    }
}
