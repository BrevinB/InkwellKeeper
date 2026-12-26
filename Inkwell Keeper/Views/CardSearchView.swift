//
//  CardSearchView.swift
//  Inkwell Keeper
//
//  Created by Brevin Blalock on 3/10/26.
//

import SwiftUI

struct CardSearchView: View {
    @Binding var isPresented: Bool
    @Environment(CollectionManager.self) var collectionManager
    private let dataManager = SetsDataManager.shared
    @State private var searchText = ""
    @State private var allCardGroups: [CardGroup] = []
    @State private var searchResults: [CardGroup] = []
    @State private var searchTask: Task<Void, Never>?
    @State private var selectedCardGroupForAdd: CardGroup?
    @State private var selectedCardGroupForWishlist: CardGroup?
    @State private var alertOfferCard: LorcanaCard?
    @State private var filters = CardListFilter()
    @State private var sortOption: SortOption = .name

    private var displayedCards: [CardGroup] {
        let groups = searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? allCardGroups : searchResults
        guard filters.hasActiveFilters else { return groups }
        // A group (every printing of one card) shows if any printing passes the filters.
        return groups.filter { group in
            group.cards.contains { filters.matches($0, franchiseOf: dataManager.franchise(for:)) }
        }
    }

    private var setOptions: [String] {
        dataManager.sets.filter { dataManager.getLocalCardCount(for: $0.name) > 0 }.map(\.name)
    }

    var body: some View {
        NavigationStack {
            VStack {
                VStack(spacing: 12) {
                    SearchBar(text: $searchText, placeholder: "Search all cards...")
                    FilterBar(
                        filters: $filters,
                        sortOption: $sortOption,
                        setOptions: setOptions,
                        franchiseOptions: dataManager.allFranchises,
                        showsSort: false
                    )
                }
                .padding()
                    .onChange(of: searchText) { _, newValue in
                        searchTask?.cancel()
                        searchTask = Task {
                            try? await Task.sleep(for: .milliseconds(200))
                            if !Task.isCancelled {
                                await MainActor.run {
                                    searchCards(query: newValue)
                                }
                            }
                        }
                    }

                if displayedCards.isEmpty && (!searchText.isEmpty || filters.hasActiveFilters) {
                    VStack(spacing: 16) {
                        Image(systemName: "magnifyingglass")
                            .font(.largeTitle)
                            .foregroundStyle(.gray)
                        Text(searchText.isEmpty ? "No cards match these filters" : "No cards found for '\(searchText)'")
                            .foregroundStyle(.gray)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if displayedCards.isEmpty {
                    VStack(spacing: 16) {
                        ProgressView()
                        Text("Loading cards...")
                            .foregroundStyle(.gray)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(displayedCards, id: \.id) { cardGroup in
                        CardGroupSearchRow(cardGroup: cardGroup, onTap: {
                            selectedCardGroupForAdd = cardGroup
                        }, onWishlist: {
                            selectedCardGroupForWishlist = cardGroup
                        })
                        .swipeActions(edge: .trailing) {
                            Button {
                                selectedCardGroupForWishlist = cardGroup
                            } label: {
                                Label("Wishlist", systemImage: "star.fill")
                            }
                            .tint(.yellow)
                        }
                    }
                    .listStyle(PlainListStyle())
                    .scrollContentBackground(.hidden)
                }
            }
            .background(LorcanaBackground())
            .navigationTitle("Search All Cards")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        isPresented = false
                    }
                }
            }
        }
        .onAppear {
            loadAllCards()
        }
        .onDisappear {
            searchTask?.cancel()
        }
        .sheet(item: $selectedCardGroupForAdd) { cardGroup in
            AddCardGroupModal(
                cardGroup: cardGroup,
                isPresented: Binding(
                    get: { selectedCardGroupForAdd != nil },
                    set: { if !$0 { selectedCardGroupForAdd = nil } }
                ),
                onAdd: { selectedCard, quantity in
                    for _ in 0..<quantity {
                        collectionManager.addCard(selectedCard)
                    }
                    selectedCardGroupForAdd = nil
                },
                isWishlist: false,
                onAddToWishlist: { selectedCard, quantity in
                    for _ in 0..<quantity {
                        collectionManager.addToWishlist(selectedCard)
                    }
                    if alertOfferCard == nil {
                        alertOfferCard = PriceAlertService.shared.wishlistOfferCandidate(selectedCard)
                    }
                    selectedCardGroupForAdd = nil
                }
            )
            .environment(collectionManager)
        }
        .sheet(item: $selectedCardGroupForWishlist) { cardGroup in
            AddCardGroupModal(
                cardGroup: cardGroup,
                isPresented: Binding(
                    get: { selectedCardGroupForWishlist != nil },
                    set: { if !$0 { selectedCardGroupForWishlist = nil } }
                ),
                onAdd: { selectedCard, quantity in
                    for _ in 0..<quantity {
                        collectionManager.addToWishlist(selectedCard)
                    }
                    if alertOfferCard == nil {
                        alertOfferCard = PriceAlertService.shared.wishlistOfferCandidate(selectedCard)
                    }
                    selectedCardGroupForWishlist = nil
                },
                isWishlist: true
            )
            .environment(collectionManager)
        }
        .priceAlertOffer(for: $alertOfferCard)
    }

    private func loadAllCards() {
        if allCardGroups.isEmpty {
            allCardGroups = dataManager.getAllCardGroups()
        }
    }

    private func searchCards(query: String) {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            searchResults = []
            return
        }

        let results = dataManager.searchCardGroups(query: query)

        if self.searchText.trimmingCharacters(in: .whitespacesAndNewlines) == query {
            self.searchResults = results
        }
    }
}
