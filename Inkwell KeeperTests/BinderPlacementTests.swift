//
//  BinderPlacementTests.swift
//  Inkwell KeeperTests
//
//  Where bulk adds and auto-fill put cards: from a chosen pocket, around pockets kept
//  empty on purpose, one of each card, and with gaps left for missing numbers.
//

import Testing
import Foundation
import SwiftData
@testable import Inkwell_Keeper

@MainActor
struct BinderPlacementTests {
    private let context: ModelContext
    private let manager = StorageManager()

    init() throws {
        let container = try ModelContainer(
            for: CollectedCard.self, StorageContainer.self, StoredCard.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = ModelContext(container)
        manager.setModelContext(context)
    }

    @discardableResult
    private func own(_ quantity: Int = 1, number: Int, variant: CardVariant = .normal) throws -> LorcanaCard {
        let row = CollectedCard(
            cardId: "T-\(number)-\(variant.rawValue)",
            name: "Card \(number)",
            cost: 1,
            type: "Character",
            rarity: .common,
            setName: "Test",
            imageUrl: "",
            price: 1,
            quantity: quantity,
            variant: variant,
            uniqueId: "T-\(number)",
            cardNumber: number
        )
        context.insert(row)
        try context.save()
        return row.toLorcanaCard
    }

    /// One double-sided sheet: 18 pockets.
    private func binder() throws -> StorageContainer {
        try #require(manager.createContainer(name: "Binder", kind: .binder) { $0.sheetCount = 1 })
    }

    private func numbersBySlot(_ binder: StorageContainer) -> [Int: Int] {
        var numbers: [Int: Int] = [:]
        for item in binder.items ?? [] {
            if let slot = item.slotIndex { numbers[slot] = item.cardNumber }
        }
        return numbers
    }

    @Test func storingStartsAtTheChosenPocketAndSkipsKeptOnes() throws {
        let binder = try binder()
        manager.toggleHeldPocket(10, in: binder)
        for number in 1...3 {
            manager.store(try own(number: number), in: binder, startingAt: 9)
        }
        #expect(numbersBySlot(binder) == [9: 1, 11: 2, 12: 3])
        #expect(manager.freeSpace(in: binder, startingAt: 9) == 5)
    }

    @Test func keptPocketsAreNotFreeSpaceButTakeACardByHand() throws {
        let binder = try binder()
        for slot in 0..<18 { manager.toggleHeldPocket(slot, in: binder) }
        let card = try own(number: 1)

        #expect(manager.isFull(binder))
        #expect(manager.store(card, in: binder) == 0)
        #expect(manager.place(card, atSlot: 4, in: binder))
        #expect(!manager.heldSlots(in: binder).contains(4))
    }

    @Test func aPocketKeptForACardTakesThatCardEvenWhenOtherwiseFull() throws {
        let binder = try binder()
        binder.placeholders = (0..<18).map { PocketPlaceholder(slot: $0, setName: "Test", cardNumber: $0 + 1) }
        let foil = try own(2, number: 7, variant: .foil)
        let stranger = try own(number: 40)

        #expect(manager.canAccept(foil, in: binder))
        #expect(!manager.canAccept(stranger, in: binder))
        #expect(manager.store(foil, quantity: 2, in: binder) == 1)
        #expect(numbersBySlot(binder) == [6: 7])
        #expect(binder.placeholders.count == 17)
    }

    @Test func closingGapsKeepsKeptPockets() throws {
        let binder = try binder()
        let card = try own(2, number: 1)
        manager.place(card, atSlot: 3, in: binder)
        manager.place(card, atSlot: 5, in: binder)
        manager.toggleHeldPocket(1, in: binder)
        manager.compact(binder)
        #expect(manager.occupiedSlots(in: binder) == [0, 2])
    }

    @Test func movingACardOntoAKeptPocketReleasesIt() throws {
        let binder = try binder()
        manager.store(try own(number: 1), in: binder)
        manager.toggleHeldPocket(5, in: binder)
        let item = try #require(manager.item(atSlot: 0, in: binder))
        manager.moveItem(item, toSlot: 5)
        #expect(manager.occupiedSlots(in: binder) == [5])
        #expect(binder.placeholders.isEmpty)
    }

    @Test func oneOfEachPrefersTheFoilAndSkipsCardsAlreadyInTheBinder() throws {
        let binder = try binder()
        let first = try own(3, number: 1)
        let cards = [
            first,
            try own(3, number: 2),
            try own(number: 2, variant: .foil),
            try own(number: 3, variant: .foil)
        ]
        manager.store(first, in: binder)

        let placed = manager.autoFill(
            binder,
            with: cards,
            order: .setNumber,
            setOrder: [:],
            options: AutoFillOptions(oneOfEach: true, prefersFoil: true)
        )

        #expect(placed.map(\.cardNumber) == [2, 3])
        #expect(placed.allSatisfy { $0.cardVariant == .foil })
    }

    @Test func missingNumbersBecomeKeptPocketsThatTheirCardLaterFills() throws {
        let binder = try binder()
        // 1–6 are the main set (the catalog lacks #3); 7–9 are Enchanteds nobody has yet.
        manager.catalogPrintings = { _ in
            [1: .normal, 2: .normal, 4: .normal, 5: .normal, 6: .normal, 7: .enchanted, 8: .enchanted, 9: .enchanted]
        }
        manager.autoFill(
            binder,
            with: [try own(number: 2), try own(number: 5)],
            order: .setNumber,
            setOrder: [:],
            options: AutoFillOptions(oneOfEach: true, leavesGapsForMissing: true),
            startingAt: 9
        )
        #expect(numbersBySlot(binder) == [10: 2, 13: 5])
        #expect(manager.heldSlots(in: binder) == [9, 11, 12, 14])

        manager.store(try own(number: 30), in: binder)
        manager.store(try own(number: 4), in: binder)
        #expect(numbersBySlot(binder) == [10: 2, 13: 5, 0: 30, 12: 4])
    }

    @Test func checklistAutoFillCanPreferFoils() throws {
        manager.catalogPrintings = { _ in [1: .normal, 2: .normal] }
        let binder = try binder()
        binder.linkedSetName = "Test"
        let cards = [try own(number: 1), try own(number: 1, variant: .foil), try own(number: 2)]
        let placed = manager.autoFill(
            binder, with: cards, order: .setNumber, setOrder: [:], options: AutoFillOptions(prefersFoil: true)
        )
        #expect(placed.map(\.cardVariant) == [.foil, .normal])
    }

    @Test func backupsCarryKeptPocketsAndOldBackupsStillDecode() throws {
        let binder = try binder()
        manager.toggleHeldPocket(3, in: binder)
        let backup = manager.backupContainers()
        manager.delete(binder)
        manager.restore(backup) { _ in false }
        #expect(manager.heldSlots(in: try #require(manager.containers.first)) == [3])

        // Same keys Android writes, with nil fields left out.
        let json = Data(#"[{"slot":3},{"slot":4,"setName":"Test","cardNumber":1}]"#.utf8)
        #expect(try JSONDecoder().decode([PocketPlaceholder].self, from: json).count == 2)
        var encoded = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(backup)) as? [[String: Any]])
        encoded[0]["placeholders"] = nil
        let old = try JSONDecoder().decode([InkwellBackup.Container].self, from: JSONSerialization.data(withJSONObject: encoded))
        #expect(old.first?.placeholders == nil)
    }
}
