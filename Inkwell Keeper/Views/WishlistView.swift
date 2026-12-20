//
//  WishlistView.swift
//  Inkwell Keeper
//
//  Created by Brevin Blalock on 9/1/25.
//

import SwiftUI

struct WishlistView: View {
    @Environment(CollectionManager.self) var collectionManager
    @State private var showingAddToWishlist = false
    @State private var showingAddFranchise = false
    @State private var searchText = ""
    @State private var filters = CardListFilter()
    @State private var setOptions: [String] = []
    @State private var franchiseOptions: [String] = []
    @State private var sortOption: SortOption = .recentlyAdded
    @State private var filteredCards: [LorcanaCard] = []

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(spacing: 12) {
                    SearchBar(text: $searchText)
                    FilterBar(
                        filters: $filters,
                        sortOption: $sortOption,
                        setOptions: setOptions,
                        franchiseOptions: franchiseOptions
                    )
                }
                .padding(.horizontal)
                .background(Color.lorcanaDark.opacity(0.3))

                if filteredCards.isEmpty {
                    EmptyWishlistView()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(filteredCards) { card in
                                WishlistCardRow(card: card)
                                    .environment(collectionManager)
                            }
                        }
                        .padding()
                    }
                }
            }
            .background(LorcanaBackground())
            .navigationTitle("Wishlist")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button("Add Card", systemImage: "rectangle.portrait.badge.plus") {
                            showingAddToWishlist = true
                        }
                        Button("Add a Franchise…", systemImage: "square.stack.3d.up") {
                            showingAddFranchise = true
                        }
                    } label: {
                        Label("Add to Wishlist", systemImage: "plus")
                            .foregroundStyle(.lorcanaGold)
                    }
                }
            }
        }
        .onAppear { recomputeFilteredCards() }
        .onChange(of: searchText) { recomputeFilteredCards() }
        .onChange(of: filters) { recomputeFilteredCards() }
        .onChange(of: sortOption) { recomputeFilteredCards() }
        .onChange(of: collectionManager.wishlistCards.count) { recomputeFilteredCards() }
        .sheet(isPresented: $showingAddToWishlist) {
            AddToWishlistView(isPresented: $showingAddToWishlist)
                .environment(collectionManager)
        }
        .sheet(isPresented: $showingAddFranchise) {
            AddFranchiseToWishlistView()
                .environment(collectionManager)
        }
    }

    private func recomputeFilteredCards() {
        var cards = collectionManager.wishlistCards

        let dataManager = SetsDataManager.shared
        let options = CardListFilter.options(
            for: cards,
            setOrder: dataManager.sets.map(\.name),
            franchiseOf: dataManager.franchise(for:)
        )
        setOptions = options.sets
        franchiseOptions = options.franchises
        cards = filters.apply(to: cards, searchText: searchText, franchiseOf: dataManager.franchise(for:))

        switch sortOption {
        case .recentlyAdded:
            cards.sort { card1, card2 in
                guard let date1 = card1.dateAdded, let date2 = card2.dateAdded else {
                    return card1.dateAdded != nil
                }
                return date1 > date2
            }
        case .name:
            cards.sort { $0.name < $1.name }
        case .cost:
            cards.sort { $0.cost < $1.cost }
        case .rarity:
            cards.sort { $0.rarity.sortOrder < $1.rarity.sortOrder }
        case .set:
            cards.sort { $0.setName < $1.setName }
        case .price:
            cards.sort { $0.price ?? 0 > $1.price ?? 0}
        }

        filteredCards = cards
    }
}
