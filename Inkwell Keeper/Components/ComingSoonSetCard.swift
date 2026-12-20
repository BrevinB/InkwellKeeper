//
//  ComingSoonSetCard.swift
//  Inkwell Keeper
//
//  Sets-tab tile for an announced set with no cards revealed yet. There's nothing to browse, so
//  it isn't tappable — it just shows the set and when it's coming. Once the card sync pulls in
//  the first reveals, the set switches to the regular (spoiler-shielded) tile on its own.
//

import SwiftUI

struct ComingSoonSetCard: View {
    let set: LorcanaSet

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(set.name)
                    .font(.headline)
                    .bold()
                    .foregroundStyle(.white)
                    .lineLimit(2)

                UpcomingSetBadge(set: set)

                Text("Card reveals haven't started yet")
                    .font(.subheadline)
                    .foregroundStyle(.gray)
            }

            Spacer()

            VStack(spacing: 4) {
                Image(systemName: "sparkles")
                    .font(.title2)
                    .foregroundStyle(.lorcanaGold)
                Text("Coming Soon")
                    .font(.caption)
                    .foregroundStyle(.gray)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.lorcanaDark.opacity(0.8))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.lorcanaGold.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                )
        )
        .accessibilityElement(children: .combine)
    }
}
