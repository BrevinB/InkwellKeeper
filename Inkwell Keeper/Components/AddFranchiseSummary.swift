//
//  AddFranchiseSummary.swift
//  Inkwell Keeper
//
//  The "Adds 42 cards" line in AddFranchiseToWishlistView, with a few example names.
//

import SwiftUI

struct AddFranchiseSummary: View {
    let count: Int
    let sample: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if count == 0 {
                Text("Nothing to add — you already own or wishlisted every card that matches.")
                    .foregroundStyle(.secondary)
            } else {
                Text("Adds ^[\(count) card](inflect: true) to your wishlist")
                    .font(.headline)
                if !sample.isEmpty {
                    Text(sample.joined(separator: ", ") + (count > sample.count ? ", …" : ""))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
    }
}
