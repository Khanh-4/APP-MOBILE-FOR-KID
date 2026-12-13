package com.kidtime.kidtime

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.DayOfWeek
import java.time.LocalDateTime
import java.time.LocalTime

class RuleEngineTest {

    // Thứ Hai 14/12/2026.
    private val monday = LocalDateTime.of(2026, 12, 14, 15, 0)
    private val youtube = "com.google.android.youtube"

    private fun decide(
        rules: Rules,
        now: LocalDateTime = monday,
        total: Int = 0,
        apps: Map<String, Int> = emptyMap(),
        foreground: String? = youtube,
    ) = RuleEngine.decide(rules, now, total, apps, foreground)

    @Test
    fun `no rules never locks`() {
        assertEquals(Decision(null, null), decide(Rules.NONE, total = 999))
    }

    @Test
    fun `exempt or unknown foreground never locks, even when paused`() {
        assertNull(decide(Rules(paused = true), foreground = null).lock)
    }

    @Test
    fun `app limit locks when used up and reports minutes left before`() {
        val rules = Rules(appLimits = mapOf(youtube to 30))
        assertEquals(LockReason.APP_LIMIT, decide(rules, apps = mapOf(youtube to 30)).lock)
        assertEquals(Decision(null, 4), decide(rules, apps = mapOf(youtube to 26)))
    }

    @Test
    fun `daily limit uses today's weekday`() {
        val rules = Rules(dailyLimitMin = mapOf(DayOfWeek.MONDAY to 60, DayOfWeek.TUESDAY to 0))
        assertEquals(LockReason.DAILY_LIMIT, decide(rules, total = 60).lock)
        assertEquals(Decision(null, 10), decide(rules, total = 50))
    }

    @Test
    fun `minutes left is the smaller of app and daily`() {
        val rules = Rules(
            dailyLimitMin = mapOf(DayOfWeek.MONDAY to 120),
            appLimits = mapOf(youtube to 30),
        )
        assertEquals(3, decide(rules, total = 117, apps = mapOf(youtube to 5)).minutesLeft)
    }

    @Test
    fun `bonus only counts on its own date`() {
        val rules = Rules(
            appLimits = mapOf(youtube to 1),
            bonusDate = "2026-12-14",
            bonusMinutes = 15,
        )
        assertEquals(Decision(null, 14), decide(rules, apps = mapOf(youtube to 2)))
        val yesterday = rules.copy(bonusDate = "2026-12-13")
        assertEquals(LockReason.APP_LIMIT, decide(yesterday, apps = mapOf(youtube to 2)).lock)
    }

    @Test
    fun `reason priority is paused, schedule, blocked, then limits`() {
        val everything = Rules(
            paused = true,
            schedules = listOf(schedule(1, "14:00", "16:00")),
            blockedApps = setOf(youtube),
            appLimits = mapOf(youtube to 0),
        )
        assertEquals(LockReason.PAUSED, decide(everything).lock)
        assertEquals(LockReason.SCHEDULE, decide(everything.copy(paused = false)).lock)
        assertEquals(
            LockReason.BLOCKED,
            decide(everything.copy(paused = false, schedules = emptyList())).lock,
        )
    }

    @Test
    fun `overnight schedule belongs to the day it starts`() {
        // Giờ ngủ chỉ đêm thứ Hai: 21:30 thứ Hai -> 06:30 thứ Ba.
        val sleep = schedule(1, "21:30", "06:30")
        assertTrue(sleep.isActive(monday.withHour(22)))
        assertTrue(sleep.isActive(monday.plusDays(1).withHour(2)))
        assertFalse(sleep.isActive(monday.plusDays(1).withHour(7)))
        // 02:00 thứ Hai thuộc đêm Chủ nhật, không có trong days.
        assertFalse(sleep.isActive(monday.withHour(2)))
        assertFalse(sleep.isActive(monday.withHour(21).withMinute(29)))
    }

    @Test
    fun `same-day schedule end is exclusive`() {
        val school = schedule(1, "07:00", "11:30")
        assertTrue(school.isActive(monday.withHour(7).withMinute(0)))
        assertFalse(school.isActive(monday.withHour(11).withMinute(30)))
    }

    @Test
    fun `fromMap reads the firestore shape and skips bad fields`() {
        val rules = Rules.fromMap(
            mapOf(
                "dailyLimitMin" to mapOf("mon" to 120, "xyz" to 5, "sun" to "nope"),
                "appLimits" to mapOf(youtube to 30L),
                "blockedApps" to listOf("com.example.game", 42),
                "schedules" to listOf(
                    mapOf("name" to "Giờ ngủ", "days" to listOf(1, 2), "start" to "21:30", "end" to "06:30"),
                    mapOf("name" to "hỏng", "days" to listOf(1), "start" to "25:99", "end" to "06:30"),
                ),
                "bonus" to mapOf("date" to "2026-12-14", "minutes" to 15),
                "paused" to true,
            ),
        )
        assertEquals(mapOf(DayOfWeek.MONDAY to 120), rules.dailyLimitMin)
        assertEquals(mapOf(youtube to 30), rules.appLimits)
        assertEquals(setOf("com.example.game"), rules.blockedApps)
        assertEquals(1, rules.schedules.size)
        assertEquals(15, rules.bonusMinutes)
        assertTrue(rules.paused)
    }

    private fun schedule(day: Int, start: String, end: String) = Schedule(
        name = "test",
        days = setOf(DayOfWeek.of(day)),
        start = LocalTime.parse(start),
        end = LocalTime.parse(end),
    )
}
