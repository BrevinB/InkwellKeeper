//
//  CardInks.swift
//  Inkwell Keeper
//
//  Ink matching that understands dual-ink cards. The catalog stores them as one string joined
//  with "-" (e.g. "Ruby-Sapphire"), so comparing that string to a single ink, or passing it to
//  `InkColor.fromString`, silently drops every dual-ink card. Use these helpers instead.
//

import Foundation

enum CardInks {

    /// Every ink a card belongs to: one for most cards, two for dual-ink cards.
    static func inks(of inkColor: String?) -> Set<InkColor> {
        guard let inkColor else { return [] }
        let parts = inkColor
            .split(whereSeparator: { $0 == "-" || $0 == "," || $0 == "/" })
            .compactMap { InkColor.fromString($0.trimmingCharacters(in: .whitespaces)) }
        return Set(parts)
    }

    /// Whether the card belongs to `ink`, so a Ruby filter shows Ruby-Sapphire cards.
    static func matches(_ inkColor: String?, ink: InkColor) -> Bool {
        inks(of: inkColor).contains(ink)
    }

    /// Whether the card can go in a deck playing `deckInks`. A dual-ink card needs both of its
    /// inks in the deck. Cards with no ink (e.g. some quest cards) fit any deck.
    static func fits(_ inkColor: String?, deckInks: Set<InkColor>) -> Bool {
        let cardInks = inks(of: inkColor)
        return cardInks.isEmpty || cardInks.isSubset(of: deckInks)
    }
}
