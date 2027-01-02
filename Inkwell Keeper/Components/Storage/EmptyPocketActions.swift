//
//  EmptyPocketActions.swift
//  Inkwell Keeper
//
//  What else an empty pocket can do besides take one card: start a bulk add or
//  auto-fill, or be kept empty so automatic placement skips it.
//

import SwiftUI

struct EmptyPocketActions: View {
    let isHeld: Bool
    /// The missing card a kept pocket is waiting for, if any.
    let awaitedCard: LorcanaCard?
    let onAddFromHere: () -> Void
    let onAutoFillFromHere: () -> Void
    let onToggleHeld: () -> Void

    var body: some View {
        VStack(alignment: .leading) {
            if isHeld {
                if let awaitedCard {
                    Text("Kept for \(awaitedCard.name), #\(awaitedCard.cardNumber ?? 0)")
                } else {
                    Text("This pocket is kept empty, so adding cards in bulk skips it.")
                }
            } else {
                HStack {
                    Button(action: onAddFromHere) {
                        Text("Add Several from Here")
                            .frame(maxWidth: .infinity)
                    }
                    Button(action: onAutoFillFromHere) {
                        Text("Auto-Fill from Here")
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            Button(action: onToggleHeld) {
                Label(isHeld ? "Stop Keeping Empty" : "Keep This Pocket Empty", systemImage: isHeld ? "bookmark.slash" : "bookmark")
                    .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.bordered)
        .font(.subheadline)
        .foregroundStyle(.lorcanaGold)
    }
}

#Preview {
    VStack {
        EmptyPocketActions(isHeld: false, awaitedCard: nil, onAddFromHere: {}, onAutoFillFromHere: {}, onToggleHeld: {})
        EmptyPocketActions(isHeld: true, awaitedCard: nil, onAddFromHere: {}, onAutoFillFromHere: {}, onToggleHeld: {})
    }
    .padding()
    .background(Color.lorcanaDark)
}
