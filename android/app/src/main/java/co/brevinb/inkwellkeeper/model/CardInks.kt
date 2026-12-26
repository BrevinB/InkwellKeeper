package co.brevinb.inkwellkeeper.model

/**
 * Ink matching that understands dual-ink cards. The catalog stores them as one string joined with
 * "-" (e.g. "Ruby-Sapphire"), so comparing that string to a single ink, or passing it to
 * [InkColor.fromString], silently drops every dual-ink card. Mirrors iOS `CardInks`.
 */
object CardInks {
    /** Every ink a card belongs to: one for most cards, two for dual-ink cards. */
    fun inks(inkColor: String?): Set<InkColor> =
        inkColor?.split('-', ',', '/')?.mapNotNull { InkColor.fromString(it.trim()) }?.toSet().orEmpty()

    /** Whether the card belongs to [ink], so a Ruby filter shows Ruby-Sapphire cards. */
    fun matches(inkColor: String?, ink: InkColor): Boolean = ink in inks(inkColor)

    /** Whether the card can go in a deck playing [deckInks]. Dual-ink cards need both inks; inkless cards fit any deck. */
    fun fits(inkColor: String?, deckInks: Set<InkColor>): Boolean {
        val card = inks(inkColor)
        return card.isEmpty() || deckInks.containsAll(card)
    }
}
