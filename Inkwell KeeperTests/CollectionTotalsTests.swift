//
//  CollectionTotalsTests.swift
//  Inkwell KeeperTests
//
//  The totals in Settings and the Collection header count every copy and match Stats.
//

import Testing
import Foundation
import SwiftData
@testable import Inkwell_Keeper

@MainActor
struct CollectionTotalsTests {
    private let context: ModelContext
    private let manager = CollectionManager()

    init() throws {
        let container = try ModelContainer(
            for: CollectedCard.self, StorageContainer.self, StoredCard.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = ModelContext(container)
        manager.setModelContext(context)
        insert(number: 1, price: 2, quantity: 4)
        insert(number: 2, price: 10, quantity: 1)
        insert(number: 3, price: nil, quantity: 3)
        try context.save()
    }

    private func insert(number: Int, price: Double?, quantity: Int) {
        context.insert(CollectedCard(
            cardId: "T-\(number)", name: "Card \(number)", cost: 1, type: "Character",
            rarity: .common, setName: "Test", imageUrl: "", price: price, quantity: quantity,
            variant: .normal, uniqueId: "T-\(number)", cardNumber: number
        ))
    }

    @Test func everyCopyIsCountedAndPriced() {
        let totals = manager.getCollectionStats()
        #expect(totals.cardCount == 8)
        #expect(totals.uniqueCount == 3)
        #expect(totals.totalValue == 18)
    }

    @Test(.enabled(if: PricingService.preferredCurrency == "USD"))
    func totalsMatchStatsWithLivePrices() throws {
        let row = try #require(try context.fetch(FetchDescriptor<CollectedCard>()).first { $0.cardId == "T-1" })
        manager.livePrices = [row.toLorcanaCard.variantAwareId: 3]
        let stats = StatsViewModel()
        stats.refresh(context: context, livePrices: manager.livePrices)

        let totals = manager.getCollectionStats()
        #expect(totals.totalValue == 22)
        #expect(totals.totalValue == stats.snapshot.totalValue)
        #expect(totals.cardCount == stats.snapshot.totalCards)
        #expect(totals.uniqueCount == stats.snapshot.uniqueCards)
    }
}
