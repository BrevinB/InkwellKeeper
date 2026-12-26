package co.brevinb.inkwellkeeper.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Dual-ink cards ("Ruby-Sapphire") must not vanish from deck, collection or wishlist filters. */
class CardInksTest {
    @Test fun parsesDualInk() {
        assertEquals(setOf(InkColor.RUBY, InkColor.SAPPHIRE), CardInks.inks("Ruby-Sapphire"))
        assertEquals(setOf(InkColor.EMERALD), CardInks.inks("emerald"))
        assertTrue(CardInks.inks(null).isEmpty())
    }

    @Test fun filterMatchesEitherInk() {
        assertTrue(CardInks.matches("Ruby-Sapphire", InkColor.RUBY))
        assertTrue(CardInks.matches("Ruby-Sapphire", InkColor.SAPPHIRE))
        assertFalse(CardInks.matches("Ruby-Sapphire", InkColor.STEEL))
    }

    @Test fun deckFitNeedsBothInks() {
        assertTrue(CardInks.fits("Ruby-Sapphire", setOf(InkColor.RUBY, InkColor.SAPPHIRE)))
        assertFalse(CardInks.fits("Ruby-Sapphire", setOf(InkColor.RUBY, InkColor.STEEL)))
        assertTrue(CardInks.fits("Ruby", setOf(InkColor.RUBY, InkColor.STEEL)))
        assertTrue(CardInks.fits(null, setOf(InkColor.AMBER)))
    }
}
