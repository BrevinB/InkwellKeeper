package co.brevinb.inkwellkeeper.stats

import co.brevinb.inkwellkeeper.data.CollectedCard
import org.junit.Assert.assertEquals
import org.junit.Test

/** Mirrors the iOS CollectionTotalsTests. */
class CollectionTotalsTest {
    private val rows = listOf(row(1, 2.0, 4), row(2, 10.0, 1), row(3, null, 3))

    private fun row(number: Int, price: Double?, quantity: Int) =
        CollectedCard(cardId = "T-$number", name = "Card $number", setName = "Test", price = price, quantity = quantity)

    @Test
    fun everyCopyIsCountedAndPriced() {
        assertEquals(CollectionTotals(cards = 8, unique = 3, value = 18.0), CollectionTotals.of(rows))
    }

    @Test
    fun livePricesReplaceStoredOnes() {
        val live = mapOf(rows[0].toLorcanaCard().variantAwareId to 3.0)
        assertEquals(22.0, CollectionTotals.of(rows, live).value, 0.001)
    }
}
