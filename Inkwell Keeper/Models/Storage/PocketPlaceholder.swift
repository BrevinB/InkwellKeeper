//
//  PocketPlaceholder.swift
//  Inkwell Keeper
//
//  A binder pocket kept empty on purpose. Automatic placement (bulk add, auto-fill,
//  scans, moves) skips it; only the card it's waiting for, or a card the collector puts
//  there by hand, may fill it.
//

import Foundation

struct PocketPlaceholder: Codable, Hashable, Sendable {
    var slot: Int
    /// The card this pocket is waiting for; both nil when it's simply kept empty.
    var setName: String?
    var cardNumber: Int?

    func isFor(_ card: LorcanaCard) -> Bool {
        cardNumber != nil && cardNumber == card.cardNumber && setName == card.setName
    }
}
