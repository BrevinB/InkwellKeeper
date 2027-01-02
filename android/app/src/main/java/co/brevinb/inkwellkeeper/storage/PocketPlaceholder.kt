package co.brevinb.inkwellkeeper.storage

import co.brevinb.inkwellkeeper.model.LorcanaCard
import kotlinx.serialization.Serializable

/**
 * A binder pocket kept empty on purpose. Automatic placement (bulk add, auto-fill, scans,
 * moves) skips it; only the card it's waiting for, or a card the collector puts there by
 * hand, may fill it.
 */
@Serializable
data class PocketPlaceholder(
    val slot: Int,
    /** The card this pocket is waiting for; both null when it's simply kept empty. */
    val setName: String? = null,
    val cardNumber: Int? = null,
) {
    fun isFor(card: LorcanaCard): Boolean =
        cardNumber != null && cardNumber == card.cardNumber && setName == card.setName
}
