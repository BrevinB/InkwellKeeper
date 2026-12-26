package co.brevinb.inkwellkeeper.model

import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.listSaver

/**
 * The filter state behind FilterBar: type, ink, variant, set, rarity and franchise. Collection,
 * Wishlist and Card Search all filter through [apply], so they behave the same. Mirrors iOS
 * `CardListFilter`.
 */
data class CardListFilter(
    val type: CardFilter = CardFilter.ALL,
    val ink: InkColorFilter = InkColorFilter.ALL,
    val variant: VariantFilter = VariantFilter.ALL,
    val setName: String? = null,
    val rarity: CardRarity? = null,
    val franchise: String? = null,
) {
    val activeCount: Int
        get() = listOf(
            type != CardFilter.ALL, ink != InkColorFilter.ALL, variant != VariantFilter.ALL,
            setName != null, rarity != null, franchise != null,
        ).count { it }

    val hasActiveFilters: Boolean get() = activeCount > 0

    /** [franchiseOf] supplies the franchise; stored collection rows don't carry it. */
    fun matches(card: LorcanaCard, franchiseOf: (LorcanaCard) -> String?): Boolean {
        if (!type.matches(card.type)) return false
        if (ink != InkColorFilter.ALL) {
            val color = InkColor.fromString(ink.rawValue) ?: return false
            if (!CardInks.matches(card.inkColor, color)) return false
        }
        if (variant != VariantFilter.ALL && !variant.matches(card.variant)) return false
        if (setName != null && card.setName != setName) return false
        if (rarity != null && card.rarity != rarity) return false
        if (franchise != null && franchiseOf(card) != franchise) return false
        return true
    }

    fun apply(cards: List<LorcanaCard>, search: String = "", franchiseOf: (LorcanaCard) -> String?): List<LorcanaCard> {
        val query = search.trim()
        return cards.filter { card ->
            if (query.isNotEmpty() && !card.name.contains(query, ignoreCase = true) && !card.cardText.contains(query, ignoreCase = true)) {
                return@filter false
            }
            matches(card, franchiseOf)
        }
    }

    companion object {
        /** Set and franchise choices for a list: only values its cards have; sets in [setOrder]. */
        fun options(cards: List<LorcanaCard>, setOrder: List<String>, franchiseOf: (LorcanaCard) -> String?): Pair<List<String>, List<String>> {
            val present = cards.map { it.setName }.toSet()
            val sets = setOrder.filter { it in present } + (present - setOrder.toSet()).sorted()
            val franchises = cards.mapNotNull(franchiseOf).toSet().sortedWith(String.CASE_INSENSITIVE_ORDER)
            return sets to franchises
        }

        /** Survives configuration changes in `rememberSaveable`. */
        val Saver: Saver<CardListFilter, Any> = listSaver(
            save = { listOf(it.type.name, it.ink.name, it.variant.name, it.setName, it.rarity?.name, it.franchise) },
            restore = {
                CardListFilter(
                    type = CardFilter.valueOf(it[0] as String),
                    ink = InkColorFilter.valueOf(it[1] as String),
                    variant = VariantFilter.valueOf(it[2] as String),
                    setName = it[3] as String?,
                    rarity = (it[4] as String?)?.let(CardRarity::valueOf),
                    franchise = it[5] as String?,
                )
            },
        )
    }
}
