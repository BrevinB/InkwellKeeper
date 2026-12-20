package co.brevinb.inkwellkeeper.ui

import co.brevinb.inkwellkeeper.ui.components.AIReportReason
import co.brevinb.inkwellkeeper.ui.components.aiReportBody
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ReportAIResponseTest {
    @Test fun bodyIncludesReasonPromptAndResponse() {
        val body = aiReportBody("Rules Assistant", AIReportReason.OFFENSIVE, "Can Elsa sing?", "Yes, she can.")
        assertTrue(body.contains("Reason: Offensive or inappropriate"))
        assertTrue(body.contains("Feature: Rules Assistant"))
        assertTrue(body.contains("Can Elsa sing?"))
        assertTrue(body.endsWith("Yes, she can."))
    }

    @Test fun omitsPromptSectionWhenMissing() {
        val body = aiReportBody("AI Deck Builder", AIReportReason.OTHER, null, "deck")
        assertFalse(body.contains("What was asked"))
    }

    @Test fun truncatesVeryLongResponses() {
        val body = aiReportBody("AI Strategy Guide", AIReportReason.INACCURATE, null, "x".repeat(20_000))
        assertTrue(body.length < 7_000)
    }
}
