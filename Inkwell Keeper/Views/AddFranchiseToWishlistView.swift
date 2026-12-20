//
//  AddFranchiseToWishlistView.swift
//  Inkwell Keeper
//
//  "Add a Franchise…" from the Wishlist: pick a franchise (e.g. Frozen) and add every card
//  from it in one go. The live count comes from FranchiseWishlistPlanner, the same code that
//  picks the cards on confirm.
//

import SwiftUI

struct AddFranchiseToWishlistView: View {
    @Environment(CollectionManager.self) private var collectionManager
    @Environment(\.dismiss) private var dismiss
    private let dataManager = SetsDataManager.shared

    @State private var catalog: [LorcanaCard] = []
    @State private var franchiseCounts: [(franchise: String, count: Int)] = []
    @State private var franchise: String?
    @State private var options = FranchiseWishlistPlanner.Options()

    private var cardsToAdd: [LorcanaCard] {
        guard let franchise else { return [] }
        return FranchiseWishlistPlanner.cardsToAdd(
            franchise: franchise,
            from: catalog,
            options: options,
            lookups: .init(
                franchiseOf: dataManager.franchise(for:),
                isOwned: collectionManager.ownsAnyCopy(of:),
                isWishlisted: collectionManager.isOnWishlist(_:)
            )
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Franchise", selection: $franchise) {
                        Text("Choose…").tag(String?.none)
                        ForEach(franchiseCounts, id: \.franchise) { entry in
                            Text("\(entry.franchise) (\(entry.count))").tag(String?.some(entry.franchise))
                        }
                    }
                    .pickerStyle(.navigationLink)
                } footer: {
                    Text("Counts are regular cards. Cards from sets that haven't released yet are left out while their spoilers are hidden.")
                }

                Section("Options") {
                    Toggle("Skip cards I own", isOn: $options.skipOwned)
                    Toggle("Include Enchanted, Epic, Iconic & Promo", isOn: $options.includeSpecialPrintings)
                }

                if franchise != nil {
                    Section {
                        AddFranchiseSummary(count: cardsToAdd.count, sample: cardsToAdd.prefix(5).map(\.name))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(LorcanaBackground())
            .navigationTitle("Add a Franchise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add \(cardsToAdd.count)", action: addCards)
                        .disabled(cardsToAdd.isEmpty)
                }
            }
        }
        .onAppear(perform: loadCatalog)
    }

    private func loadCatalog() {
        guard catalog.isEmpty else { return }
        catalog = SpoilerSettings.shared
            .visibleCards(dataManager.getAllCards())
            .map(dataManager.getCardWithCachedPrice)
        franchiseCounts = FranchiseWishlistPlanner.franchiseCounts(in: catalog, franchiseOf: dataManager.franchise(for:))
    }

    private func addCards() {
        guard let franchise else { return }
        let cards = cardsToAdd
        if collectionManager.addToWishlist(cards) {
            Analytics.send(.wishlistFranchiseAdded(
                franchise: franchise,
                count: cards.count,
                includeSpecial: options.includeSpecialPrintings,
                skipOwned: options.skipOwned
            ))
        }
        dismiss()
    }
}
