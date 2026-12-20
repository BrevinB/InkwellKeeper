//
//  FranchiseWishlistPlannerTests.swift
//  Inkwell KeeperTests
//
//  "Add a Franchise…" on the Wishlist (user request, Dec 2026).
//

import Testing
@testable import Inkwell_Keeper

struct FranchiseWishlistPlannerTests {

    private func card(_ id: String, franchise: String, variant: CardVariant = .normal) -> LorcanaCard {
        LorcanaCard(
            id: id, name: id, cost: 1, type: "Character", rarity: .common, setName: "Set",
            imageUrl: "", variant: variant, franchise: franchise
        )
    }

    private var catalog: [LorcanaCard] {
        [
            card("elsa", franchise: "Frozen"),
            card("elsa-enchanted", franchise: "Frozen", variant: .enchanted),
            card("anna", franchise: "Frozen"),
            card("olaf-promo", franchise: "Frozen", variant: .promo),
            card("moana", franchise: "Moana")
        ]
    }

    private func plan(
        _ options: FranchiseWishlistPlanner.Options,
        owned: Set<String> = [],
        wishlisted: Set<String> = []
    ) -> [String] {
        FranchiseWishlistPlanner.cardsToAdd(
            franchise: "Frozen",
            from: catalog,
            options: options,
            lookups: .init(
                franchiseOf: { $0.franchise },
                isOwned: { owned.contains($0.id) },
                isWishlisted: { wishlisted.contains($0.id) }
            )
        ).map(\.id)
    }

    @Test("Regular printings only by default")
    func regularOnly() {
        #expect(plan(.init(includeSpecialPrintings: false, skipOwned: false)) == ["elsa", "anna"])
    }

    @Test("Special printings when asked")
    func includeSpecial() {
        #expect(plan(.init(includeSpecialPrintings: true, skipOwned: false)) == ["elsa", "elsa-enchanted", "anna", "olaf-promo"])
    }

    @Test("Skips owned cards only when the option is on")
    func skipOwned() {
        #expect(plan(.init(includeSpecialPrintings: false, skipOwned: true), owned: ["elsa"]) == ["anna"])
        #expect(plan(.init(includeSpecialPrintings: false, skipOwned: false), owned: ["elsa"]) == ["elsa", "anna"])
    }

    @Test("Never re-adds a card already on the wishlist")
    func skipsWishlisted() {
        #expect(plan(.init(includeSpecialPrintings: false, skipOwned: false), wishlisted: ["anna"]) == ["elsa"])
    }

    @Test("Picker counts regular cards, biggest franchise first")
    func franchiseCounts() {
        let counts = FranchiseWishlistPlanner.franchiseCounts(in: catalog, franchiseOf: { $0.franchise })
        #expect(counts.map(\.franchise) == ["Frozen", "Moana"])
        #expect(counts.map(\.count) == [2, 1])
    }
}
