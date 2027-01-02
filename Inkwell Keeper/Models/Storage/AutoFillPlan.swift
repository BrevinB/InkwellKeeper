//
//  AutoFillPlan.swift
//  Inkwell Keeper
//
//  What auto-fill will do, in pocket order. Pure, so the choices can be tested and
//  previewed before anything moves.
//

import Foundation

struct AutoFillPlan {
    enum Step {
        case place(LorcanaCard)
        case gap(setName: String, number: Int)
    }

    var steps: [Step] = []

    /// The cards that go in, in order.
    var cards: [LorcanaCard] {
        steps.compactMap { if case .place(let card) = $0 { card } else { nil } }
    }

    /// The missing card numbers that get an empty pocket, in order.
    var gapNumbers: [Int] {
        steps.compactMap { if case .gap(_, let number) = $0 { number } else { nil } }
    }

    /// - Parameters:
    ///   - sorted: candidate cards in the chosen order, one entry per printing.
    ///   - copies: unsorted copies by identity key.
    ///   - inBinder: cards the binder already holds.
    ///   - gapSet: the set to leave gaps for, or nil for none.
    ///   - printings: every number in `gapSet` and its catalog printing.
    @MainActor
    static func openBinder(
        sorted: [LorcanaCard],
        copies: [String: Int],
        inBinder: [LorcanaCard],
        placeholders: [PocketPlaceholder],
        options: AutoFillOptions,
        gapSet: String? = nil,
        printings: [Int: CardVariant] = [:]
    ) -> Self {
        let cards: [LorcanaCard]
        if options.oneOfEach {
            cards = onePerGroup(sorted, prefersFoil: options.prefersFoil, excluding: Set(inBinder.map(cardKey)), by: cardKey)
        } else {
            cards = sorted.flatMap { card in
                Array(repeating: card, count: max(0, copies[CollectionManager.identityKey(for: card)] ?? 0))
            }
        }
        guard options.leavesGapsForMissing, let gapSet else {
            return Self(steps: cards.map(Step.place))
        }

        let present = Set((cards + inBinder).filter { $0.setName == gapSet }.compactMap(\.cardNumber))
        let waiting = Set(placeholders.filter { $0.setName == gapSet }.compactMap(\.cardNumber))
        // The whole main set gets pockets; the Enchanteds and Epics after it only as far
        // as the collector has got, so a normal set doesn't end in pages of blanks.
        let lastMain = printings.filter { $0.value == .normal }.keys.max() ?? 0
        let last = max(lastMain, present.max() ?? 0)
        // Counting 1...lastMain keeps pockets lined up even where the catalog has no card
        // for a number (Into the Inklands #4 is the unnumbered 4a–4e puppies).
        let missing = Set(printings.keys).union(1..<(lastMain + 1))
            .filter { $0 <= last && !present.contains($0) && !waiting.contains($0) }
            .sorted()

        var steps: [Step] = []
        var remaining = missing[...]
        for card in cards {
            while let number = remaining.first, number < card.cardNumber ?? .max {
                steps.append(.gap(setName: gapSet, number: number))
                remaining.removeFirst()
            }
            steps.append(.place(card))
        }
        steps += remaining.map { .gap(setName: gapSet, number: $0) }
        return Self(steps: steps)
    }

    /// Checklist binders: one printing for each numbered pocket that is still free.
    static func checklist(
        sorted: [LorcanaCard],
        occupied: Set<Int>,
        prefersFoil: Bool,
        pocket: (LorcanaCard) -> Int?
    ) -> Self {
        let cards = onePerGroup(sorted, prefersFoil: prefersFoil, excluding: occupied, by: pocket)
        return Self(steps: cards.map(Step.place))
    }

    /// Picks one card for each key, keeping the order in which keys first appear.
    /// Cards without a key are dropped.
    private static func onePerGroup<Key: Hashable>(
        _ cards: [LorcanaCard],
        prefersFoil: Bool,
        excluding held: Set<Key>,
        by key: (LorcanaCard) -> Key?
    ) -> [LorcanaCard] {
        var order: [Key] = []
        var groups: [Key: [LorcanaCard]] = [:]
        for card in cards {
            guard let key = key(card), !held.contains(key) else { continue }
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(card)
        }
        return order.compactMap { key in
            let printings = groups[key] ?? []
            return printings.first { ($0.variant == .foil) == prefersFoil } ?? printings.first
        }
    }

    /// Normal and foil copies of a card share a key; every other printing has its own number.
    private static func cardKey(_ card: LorcanaCard) -> String {
        "\(card.setName)|\(card.cardNumber.map(String.init) ?? card.name)"
    }
}
