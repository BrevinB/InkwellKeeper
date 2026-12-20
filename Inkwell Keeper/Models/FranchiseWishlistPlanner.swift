//
//  FranchiseWishlistPlanner.swift
//  Inkwell Keeper
//
//  Works out which catalog cards "Add a franchise to Wishlist" would add. Pure, so the
//  sheet's live count and the final add can't disagree, and it's unit-testable.
//

import Foundation

enum FranchiseWishlistPlanner {

    struct Options: Equatable {
        /// Also add Enchanted, Epic, Iconic and Promo printings, not just the regular card.
        var includeSpecialPrintings = false
        /// Leave out cards already in the collection (any copy of that printing).
        var skipOwned = true
    }

    /// Every franchise with how many regular cards it has, most cards first, for the picker.
    static func franchiseCounts(
        in catalog: [LorcanaCard],
        franchiseOf: (LorcanaCard) -> String?
    ) -> [(franchise: String, count: Int)] {
        var counts: [String: Int] = [:]
        for card in catalog where card.variant == .normal {
            if let franchise = franchiseOf(card) { counts[franchise, default: 0] += 1 }
        }
        return counts
            .map { (franchise: $0.key, count: $0.value) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.franchise < $1.franchise }
    }

    /// What the planner needs to know about each card, from the catalog and the collection.
    struct Lookups {
        let franchiseOf: (LorcanaCard) -> String?
        let isOwned: (LorcanaCard) -> Bool
        let isWishlisted: (LorcanaCard) -> Bool
    }

    /// The cards to add, in catalog order, never including one already on the wishlist.
    static func cardsToAdd(
        franchise: String,
        from catalog: [LorcanaCard],
        options: Options,
        lookups: Lookups
    ) -> [LorcanaCard] {
        var seen = Set<String>()
        return catalog.filter { card in
            guard lookups.franchiseOf(card) == franchise else { return false }
            guard options.includeSpecialPrintings || card.variant == .normal else { return false }
            if options.skipOwned && lookups.isOwned(card) { return false }
            if lookups.isWishlisted(card) { return false }
            return seen.insert(card.id).inserted
        }
    }
}
