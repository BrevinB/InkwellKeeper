//
//  CardInksTests.swift
//  Inkwell KeeperTests
//
//  Dual-ink cards are stored as "Ruby-Sapphire". These guard the deck builder, collection and
//  wishlist filters against dropping them (user report, Nov 2026: dual-ink cards couldn't be
//  found when building a deck).
//

import Testing
@testable import Inkwell_Keeper

struct CardInksTests {

    @Test("Dual-ink strings split into both inks, whatever the separator")
    func parsesDualInk() {
        #expect(CardInks.inks(of: "Ruby-Sapphire") == [.ruby, .sapphire])
        #expect(CardInks.inks(of: "Amber, Steel") == [.amber, .steel])
        #expect(CardInks.inks(of: "emerald") == [.emerald])
        #expect(CardInks.inks(of: nil).isEmpty)
        #expect(CardInks.inks(of: "").isEmpty)
    }

    @Test("A single-ink filter shows dual-ink cards of that ink")
    func filterMatchesEitherInk() {
        #expect(CardInks.matches("Ruby-Sapphire", ink: .ruby))
        #expect(CardInks.matches("Ruby-Sapphire", ink: .sapphire))
        #expect(!CardInks.matches("Ruby-Sapphire", ink: .steel))
        #expect(CardInks.matches("Ruby", ink: .ruby))
    }

    @Test("A dual-ink card fits a deck only when the deck plays both inks")
    func deckFit() {
        #expect(CardInks.fits("Ruby-Sapphire", deckInks: [.ruby, .sapphire]))
        #expect(!CardInks.fits("Ruby-Sapphire", deckInks: [.ruby, .steel]))
        #expect(!CardInks.fits("Ruby-Sapphire", deckInks: [.ruby]))
        #expect(CardInks.fits("Ruby", deckInks: [.ruby, .steel]))
        #expect(!CardInks.fits("Amber", deckInks: [.ruby, .steel]))
    }

    @Test("Inkless cards fit any deck")
    func inklessFits() {
        #expect(CardInks.fits(nil, deckInks: [.ruby, .steel]))
        #expect(CardInks.fits("", deckInks: [.amber]))
    }
}
