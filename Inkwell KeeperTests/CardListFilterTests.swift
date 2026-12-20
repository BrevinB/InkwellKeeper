//
//  CardListFilterTests.swift
//  Inkwell KeeperTests
//
//  The shared filter behind Collection, Wishlist and Card Search: type (songs are stored as
//  "Action - Song"), ink (dual-ink aware), set, rarity and franchise.
//

import Testing
@testable import Inkwell_Keeper

struct CardListFilterTests {

    private func card(
        _ name: String,
        type: String = "Character",
        rarity: CardRarity = .common,
        set: String = "The First Chapter",
        ink: String = "Amber",
        franchise: String? = nil,
        text: String = ""
    ) -> LorcanaCard {
        LorcanaCard(
            id: name, name: name, cost: 1, type: type, rarity: rarity, setName: set,
            cardText: text, imageUrl: "", franchise: franchise, inkColor: ink
        )
    }

    /// Franchises keyed by card name, standing in for SetsDataManager's catalog lookup.
    private let franchises = ["Elsa - Snow Queen": "Frozen", "Let It Go": "Frozen", "Moana - Of Motunui": "Moana"]
    private var franchiseOf: (LorcanaCard) -> String? { { franchises[$0.name] } }

    @Test("Songs match both Songs and Actions; Locations have their own filter")
    func typeFilter() {
        #expect(CardFilter.song.matches("Action - Song"))
        #expect(CardFilter.action.matches("Action - Song"))
        #expect(CardFilter.action.matches("Action"))
        #expect(!CardFilter.song.matches("Action"))
        #expect(CardFilter.location.matches("Location"))
        #expect(!CardFilter.character.matches("Location"))
    }

    @Test("Franchise comes from the lookup, so stored rows without one still filter")
    func franchiseFilter() {
        let cards = [card("Elsa - Snow Queen"), card("Moana - Of Motunui"), card("Let It Go", type: "Action - Song")]
        let filter = CardListFilter(franchise: "Frozen")
        #expect(filter.apply(to: cards, franchiseOf: franchiseOf).map(\.name) == ["Elsa - Snow Queen", "Let It Go"])
    }

    @Test("Set, rarity, ink and type combine")
    func combinedFilters() {
        let cards = [
            card("A", rarity: .rare, ink: "Ruby-Sapphire"),
            card("B", rarity: .rare, set: "Hyperia City", ink: "Ruby"),
            card("C", rarity: .common, ink: "Ruby"),
            card("D", type: "Item", rarity: .rare, ink: "Ruby")
        ]
        let filter = CardListFilter(type: .character, ink: .ruby, setName: "The First Chapter", rarity: .rare)
        #expect(filter.apply(to: cards, franchiseOf: franchiseOf).map(\.name) == ["A"])
        #expect(filter.activeCount == 4)
    }

    @Test("Search text matches name or rules text, alongside filters")
    func searchText() {
        let cards = [card("Elsa - Snow Queen", text: "Freeze"), card("Moana - Of Motunui", text: "Ready")]
        #expect(CardListFilter().apply(to: cards, searchText: "freeze", franchiseOf: franchiseOf).map(\.name) == ["Elsa - Snow Queen"])
        #expect(CardListFilter(franchise: "Moana").apply(to: cards, searchText: "freeze", franchiseOf: franchiseOf).isEmpty)
    }

    @Test("Options list only what the cards have, sets in release order")
    func options() {
        let cards = [card("Elsa - Snow Queen", set: "Hyperia City"), card("Moana - Of Motunui"), card("Unknown")]
        let options = CardListFilter.options(
            for: cards,
            setOrder: ["The First Chapter", "Rise of the Floodborn", "Hyperia City"],
            franchiseOf: franchiseOf
        )
        #expect(options.sets == ["The First Chapter", "Hyperia City"])
        #expect(options.franchises == ["Frozen", "Moana"])
    }

    @Test("Clearing resets every filter")
    func clear() {
        var filter = CardListFilter(type: .song, ink: .amber, variant: .foil, setName: "X", rarity: .rare, franchise: "Frozen")
        #expect(filter.activeCount == 6)
        filter.clear()
        #expect(!filter.hasActiveFilters)
    }
}
