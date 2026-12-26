package co.brevinb.inkwellkeeper.model

/** Which catalog cards "Add a Franchise…" adds to the Wishlist. Mirrors iOS `FranchiseWishlistPlanner`. */
object FranchiseWishlistPlanner {
    data class Options(val includeSpecialPrintings: Boolean = false, val skipOwned: Boolean = true)

    class Lookups(
        val franchiseOf: (LorcanaCard) -> String?,
        val isOwned: (LorcanaCard) -> Boolean,
        val isWishlisted: (LorcanaCard) -> Boolean,
    )

    /** Franchise → regular-card count, biggest first. */
    fun franchiseCounts(catalog: List<LorcanaCard>, franchiseOf: (LorcanaCard) -> String?): List<Pair<String, Int>> =
        catalog.filter { it.variant == CardVariant.NORMAL }
            .mapNotNull(franchiseOf)
            .groupingBy { it }.eachCount()
            .toList()
            .sortedWith(compareByDescending<Pair<String, Int>> { it.second }.thenBy { it.first })

    fun cardsToAdd(franchise: String, catalog: List<LorcanaCard>, options: Options, lookups: Lookups): List<LorcanaCard> {
        val seen = HashSet<String>()
        return catalog.filter { card ->
            lookups.franchiseOf(card) == franchise &&
                (options.includeSpecialPrintings || card.variant == CardVariant.NORMAL) &&
                !(options.skipOwned && lookups.isOwned(card)) &&
                !lookups.isWishlisted(card) &&
                seen.add(card.id)
        }
    }
}
