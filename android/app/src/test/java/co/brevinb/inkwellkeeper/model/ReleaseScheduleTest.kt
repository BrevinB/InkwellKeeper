package co.brevinb.inkwellkeeper.model

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate

class ReleaseScheduleTest {
    private val today = LocalDate.of(2026, 12, 15)

    @Test fun datedSetFlipsOnReleaseDay() {
        assertTrue(ReleaseSchedule.isUpcoming("2027-02-12", today))
        assertFalse(ReleaseSchedule.isUpcoming("2027-02-12", LocalDate.of(2027, 2, 12)))
    }

    @Test fun undatedSetIsUpcomingOnlyWhenMarkedUnreleased() {
        for (date in listOf(null, "", "TBD")) {
            assertTrue(ReleaseSchedule.isUpcoming(date, today, isReleased = false))
            assertFalse(ReleaseSchedule.isUpcoming(date, today, isReleased = true))
        }
    }

    @Test fun realDateWinsOverFlag() {
        assertFalse(ReleaseSchedule.isUpcoming("2026-07-17", today, isReleased = false))
    }
}
