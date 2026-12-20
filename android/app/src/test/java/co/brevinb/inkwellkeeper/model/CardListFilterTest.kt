package co.brevinb.inkwellkeeper.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Mirrors iOS CardListFilterTests / FranchiseWishlistPlannerTests. */
class CardListFilterTest {
    private fun card(name: String, type: String = "Character", rarity: CardRarity = CardRarity.COMMON, set: String = "The First Chapter",
                     ink: String = "Amber", variant: CardVariant = CardVariant.NORMAL, franchise: String? = null) =
        LorcanaCard(id = name, name = name, cost = 1, type = type, rarity = rarity, setName = set, imageUrl = "", variant = variant, franchise = franchise, inkColor = ink)

    private val franchises = mapOf("Elsa" to "Frozen", "Let It Go" to "Frozen", "Moana" to "Moana")
    private val franchiseOf: (LorcanaCard) -> String? = { franchises[it.name] }

    @Test fun songsAreActionsAndSongs() {
        assertTrue(CardFilter.SONG.matches("Action - Song"))
        assertTrue(CardFilter.ACTION.matches("Action - Song"))
        assertFalse(CardFilter.SONG.matches("Action"))
        assertTrue(CardFilter.LOCATION.matches("Location"))
    }

    @Test fun franchiseUsesLookup() {
        val cards = listOf(card("Elsa"), card("Moana"), card("Let It Go", type = "Action - Song"))
        assertEquals(listOf("Elsa", "Let It Go"), CardListFilter(franchise = "Frozen").apply(cards, franchiseOf = franchiseOf).map { it.name })
    }

    @Test fun filtersCombine() {
        val cards = listOf(
            card("A", rarity = CardRarity.RARE, ink = "Ruby-Sapphire"),
            card("B", rarity = CardRarity.RARE, set = "Hyperia City", ink = "Ruby"),
            card("C", ink = "Ruby"),
        )
        val f = CardListFilter(ink = InkColorFilter.RUBY, setName = "The First Chapter", rarity = CardRarity.RARE)
        assertEquals(listOf("A"), f.apply(cards, franchiseOf = franchiseOf).map { it.name })
        assertEquals(3, f.activeCount)
    }

    @Test fun plannerSkipsOwnedWishlistedAndSpecials() {
        val catalog = listOf(
            card("Elsa", franchise = "Frozen"), card("Elsa E", variant = CardVariant.ENCHANTED, franchise = "Frozen"),
            card("Anna", franchise = "Frozen"), card("Moana", franchise = "Moana"),
        )
        val lookups = FranchiseWishlistPlanner.Lookups({ it.franchise }, { it.id == "Elsa" }, { false })
        assertEquals(listOf("Anna"), FranchiseWishlistPlanner.cardsToAdd("Frozen", catalog, FranchiseWishlistPlanner.Options(), lookups).map { it.id })
        val all = FranchiseWishlistPlanner.Options(includeSpecialPrintings = true, skipOwned = false)
        assertEquals(listOf("Elsa", "Elsa E", "Anna"), FranchiseWishlistPlanner.cardsToAdd("Frozen", catalog, all, lookups).map { it.id })
        assertEquals(listOf("Frozen" to 2, "Moana" to 1), FranchiseWishlistPlanner.franchiseCounts(catalog) { it.franchise })
    }
}
