//
//  AutoFillOptions.swift
//  Inkwell Keeper
//
//  Which copies auto-fill uses and whether it leaves room for missing cards.
//

import Foundation

struct AutoFillOptions: Equatable, Sendable {
    /// One copy per card, counting normal and foil as the same card.
    var oneOfEach = false
    /// When only one printing of a card goes in, use the foil if there is one.
    var prefersFoil = false
    /// Keep an empty pocket for every missing number (one set, in number order only).
    var leavesGapsForMissing = false
}
