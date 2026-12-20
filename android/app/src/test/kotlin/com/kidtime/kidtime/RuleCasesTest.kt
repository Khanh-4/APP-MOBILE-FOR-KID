package com.kidtime.kidtime

import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.time.LocalDateTime

/**
 * Chạy bộ ca `test/domain/rule_cases.json`, dùng chung với
 * `test/domain/rule_engine_test.dart`, để RuleEngine Kotlin (máy con) và bản
 * Dart (phụ huynh) luôn ra cùng quyết định. Đường dẫn file do Gradle truyền
 * vào qua system property `kidtime.ruleCases` (android/app/build.gradle.kts).
 */
class RuleCasesTest {

    @Test
    fun `every shared rule case gives the expected decision`() {
        val path = System.getProperty("kidtime.ruleCases")
            ?: error("Thiếu system property kidtime.ruleCases (chạy qua Gradle)")
        val cases = JSONArray(File(path).readText(Charsets.UTF_8))
        assertTrue("rule_cases.json không có ca nào", cases.length() > 0)

        val failures = (0 until cases.length()).mapNotNull { i ->
            val case = cases.getJSONObject(i)
            val expect = case.getJSONObject("expect")
            val expected = Decision(
                lock = expect.optStringOrNull("lock")
                    ?.let { wire -> LockReason.entries.first { it.wire == wire } },
                minutesLeft = if (expect.isNull("minutesLeft")) null else expect.getInt("minutesLeft"),
            )
            val apps = case.getJSONObject("apps").let { obj ->
                obj.keys().asSequence().associateWith { obj.getInt(it) }
            }
            val actual = RuleEngine.decide(
                rules = Rules.fromMap(toPlain(case.getJSONObject("rules")) as Map<*, *>),
                now = LocalDateTime.parse(case.getString("now")),
                totalMin = case.getInt("totalMin"),
                appMin = apps,
                foreground = case.optStringOrNull("foreground"),
                newApps = case.optJSONArray("newApps")
                    ?.let { arr -> (0 until arr.length()).map { arr.getString(it) }.toSet() }
                    .orEmpty(),
            )
            if (actual == expected) null
            else "${case.getString("name")}: mong $expected, nhận $actual"
        }
        assertTrue(failures.joinToString("\n"), failures.isEmpty())
    }

    private fun JSONObject.optStringOrNull(key: String): String? =
        if (isNull(key)) null else getString(key)

    /** JSONObject/JSONArray → Map/List như dữ liệu nhận qua MethodChannel. */
    private fun toPlain(value: Any?): Any? = when (value) {
        null, JSONObject.NULL -> null
        is JSONObject -> value.keys().asSequence().associateWith { toPlain(value.get(it)) }
        is JSONArray -> (0 until value.length()).map { toPlain(value.get(it)) }
        else -> value
    }
}
