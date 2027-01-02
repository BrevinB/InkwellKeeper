package co.brevinb.inkwellkeeper.storage

import co.brevinb.inkwellkeeper.model.CardVariant
import co.brevinb.inkwellkeeper.model.LorcanaCard

data class AutoFillOptions(
    /** One copy per card, counting normal and foil as the same card. */
    val oneOfEach: Boolean = false,
    /** When only one printing of a card goes in, use the foil if there is one. */
    val preferFoil: Boolean = false,
    /** Keep an empty pocket for every missing number (one set, in number order only). */
    val gapsForMissing: Boolean = false,
)

/** What auto-fill will do, in pocket order. Pure, so the choices can be tested and previewed. */
data class AutoFillPlan(val steps: List<Step>) {
    sealed interface Step
    data class Place(val card: LorcanaCard) : Step
    data class Gap(val setName: String, val number: Int) : Step

    val cardCount: Int get() = steps.count { it is Place }
    val gapCount: Int get() = steps.count { it is Gap }

    companion object {
        /**
         * @param sorted candidate cards, already in the chosen order, one entry per printing
         * @param copies unsorted copies by identity key
         * @param inBinder cards the binder already holds
         * @param gapSet the set to leave gaps for, or null for none
         * @param printings every number in [gapSet] and its catalog printing
         */
        fun forOpenBinder(
            sorted: List<LorcanaCard>,
            copies: Map<String, Int>,
            inBinder: List<StoredCard>,
            placeholders: List<PocketPlaceholder>,
            options: AutoFillOptions,
            gapSet: String? = null,
            printings: Map<Int, CardVariant> = emptyMap(),
        ): AutoFillPlan {
            val cards = if (options.oneOfEach) {
                val held = inBinder.map { cardKey(it.setName, it.cardNumber, it.name) }.toSet()
                sorted.groupBy { cardKey(it.setName, it.cardNumber, it.name) }
                    .filterKeys { it !in held }
                    .values.map { pick(it, options.preferFoil) }
            } else {
                sorted.flatMap { card -> List(copies[card.identityKey] ?: 0) { card } }
            }
            if (!options.gapsForMissing || gapSet == null) return AutoFillPlan(cards.map(::Place))

            val present = (cards.filter { it.setName == gapSet }.mapNotNull { it.cardNumber } +
                inBinder.filter { it.setName == gapSet }.mapNotNull { it.cardNumber }).toSet()
            val waiting = placeholders.filter { it.setName == gapSet }.mapNotNull { it.cardNumber }.toSet()
            // The whole main set gets pockets; the Enchanteds and Epics after it only as far as the
            // collector has got, so a normal set doesn't end in pages of blanks.
            val lastMain = printings.filterValues { it == CardVariant.NORMAL }.keys.maxOrNull() ?: 0
            val last = maxOf(lastMain, present.maxOrNull() ?: 0)
            // Counting 1..lastMain keeps pockets lined up even where the catalog has no card for a
            // number (Into the Inklands #4 is the unnumbered 4a–4e puppies).
            val missing = ((1..lastMain) + printings.keys).distinct().filter { it <= last && it !in present && it !in waiting }.sorted()

            val steps = mutableListOf<Step>()
            var next = 0
            for (card in cards) {
                val number = card.cardNumber ?: Int.MAX_VALUE
                while (next < missing.size && missing[next] < number) steps += Gap(gapSet, missing[next++])
                steps += Place(card)
            }
            while (next < missing.size) steps += Gap(gapSet, missing[next++])
            return AutoFillPlan(steps)
        }

        /** Checklist binders: one printing for each numbered pocket that is still free. */
        fun forChecklist(
            sorted: List<LorcanaCard>,
            occupied: Set<Int>,
            preferFoil: Boolean,
            pocket: (LorcanaCard) -> Int?,
        ): AutoFillPlan = AutoFillPlan(
            sorted.mapNotNull { card -> pocket(card)?.takeIf { it !in occupied }?.let { it to card } }
                .groupBy({ it.first }, { it.second })
                .values.map { Place(pick(it, preferFoil)) },
        )

        private fun pick(printings: List<LorcanaCard>, preferFoil: Boolean): LorcanaCard =
            printings.firstOrNull { (it.variant == CardVariant.FOIL) == preferFoil } ?: printings.first()

        private fun cardKey(setName: String, number: Int?, name: String) = "$setName|${number ?: name}"
    }
}
