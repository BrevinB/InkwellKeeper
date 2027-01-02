package co.brevinb.inkwellkeeper.stats

import co.brevinb.inkwellkeeper.data.CollectedCard

/** Whole-collection totals counting every copy, by the same rules as [CollectionStatsSnapshot]. */
data class CollectionTotals(val cards: Int, val unique: Int, val value: Double) {
    companion object {
        fun of(records: List<CollectedCard>, livePrices: Map<String, Double> = emptyMap()): CollectionTotals {
            var cards = 0
            var value = 0.0
            for (record in records) {
                val quantity = maxOf(1, record.quantity)
                cards += quantity
                val live = if (livePrices.isEmpty()) null else livePrices[record.toLorcanaCard().variantAwareId]
                val price = live ?: record.price
                if (price != null && price > 0) value += price * quantity
            }
            return CollectionTotals(cards, records.size, value)
        }
    }
}
