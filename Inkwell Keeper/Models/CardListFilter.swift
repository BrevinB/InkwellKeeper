//
//  CardListFilter.swift
//  Inkwell Keeper
//
//  The filter state behind FilterBar: card type, ink, variant, set, rarity and franchise.
//  Collection, Wishlist and Card Search all filter through `apply`, so they behave the same.
//

import Foundation

struct CardListFilter: Equatable {
    var type: CardFilter = .all
    var ink: InkColorFilter = .all
    var variant: VariantFilter = .all
    /// Set name, e.g. "The First Chapter". Nil means every set.
    var setName: String?
    var rarity: CardRarity?
    /// Franchise, e.g. "Frozen". Nil means every franchise.
    var franchise: String?

    var activeCount: Int {
        [type != .all, ink != .all, variant != .all, setName != nil, rarity != nil, franchise != nil]
            .filter { $0 }
            .count
    }

    var hasActiveFilters: Bool { activeCount > 0 }

    mutating func clear() {
        self = Self()
    }

    /// Whether one card passes every active filter. `franchiseOf` supplies the card's
    /// franchise (stored collection rows don't carry it; see `SetsDataManager.franchise(for:)`).
    func matches(_ card: LorcanaCard, franchiseOf: (LorcanaCard) -> String?) -> Bool {
        if !type.matches(card.type) { return false }
        if ink != .all {
            guard let inkColor = InkColor(rawValue: ink.rawValue),
                  CardInks.matches(card.inkColor, ink: inkColor) else { return false }
        }
        if variant != .all && !variant.matches(card.variant) { return false }
        if let setName, card.setName != setName { return false }
        if let rarity, card.rarity != rarity { return false }
        if let franchise, franchiseOf(card) != franchise { return false }
        return true
    }

    /// Search text (name or rules text) plus every active filter. Order is preserved.
    func apply(
        to cards: [LorcanaCard],
        searchText: String = "",
        franchiseOf: (LorcanaCard) -> String?
    ) -> [LorcanaCard] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return cards.filter { card in
            if !query.isEmpty,
               !card.name.localizedStandardContains(query),
               !card.cardText.localizedStandardContains(query) {
                return false
            }
            return matches(card, franchiseOf: franchiseOf)
        }
    }

    /// The set and franchise choices worth offering for a list: only values its cards
    /// actually have. Sets follow `setOrder` (release order); franchises are alphabetical.
    static func options(
        for cards: [LorcanaCard],
        setOrder: [String],
        franchiseOf: (LorcanaCard) -> String?
    ) -> (sets: [String], franchises: [String]) {
        let presentSets = Set(cards.map(\.setName))
        let sets = setOrder.filter(presentSets.contains)
            + presentSets.subtracting(setOrder).sorted()
        let franchises = Set(cards.compactMap(franchiseOf))
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        return (sets, franchises)
    }
}
