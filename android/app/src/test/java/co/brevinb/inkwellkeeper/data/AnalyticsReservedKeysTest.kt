package co.brevinb.inkwellkeeper.data

import java.io.File
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * TelemetryDeck silently drops parameters named like its own signal fields, so a
 * `mapOf("type" to …)` passed to Analytics.send never reaches the dashboard. Mirrors iOS
 * AnalyticsEventTests: scan every Analytics.send call in the sources for a reserved key.
 */
class AnalyticsReservedKeysTest {
    @Test
    fun noAnalyticsCallUsesAReservedParameterKey() {
        val root = File("src/main/java")
        assertTrue("source root not found from ${File(".").absolutePath}", root.isDirectory)
        val call = Regex("""Analytics\.send\((.*)""")
        val offenders = root.walk().filter { it.extension == "kt" }.flatMap { file ->
            file.readLines().withIndex().mapNotNull { (i, line) ->
                val args = call.find(line)?.groupValues?.get(1) ?: return@mapNotNull null
                val bad = Analytics.RESERVED_KEYS.filter { args.contains("\"$it\" to") }
                if (bad.isEmpty()) null else "${file.name}:${i + 1} uses $bad"
            }
        }.toList()
        assertTrue("Reserved TelemetryDeck keys in Analytics.send: $offenders", offenders.isEmpty())
    }
}
