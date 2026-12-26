//
//  SetsDataManager.swift
//  Inkwell Keeper
//
//  Created by Brevin Blalock on 9/14/25.
//

import Foundation
import SwiftUI

struct LorcanaSet: Identifiable, Codable {
    let id: String
    let name: String
    let setCode: String
    let setNumber: String?
    let releaseDate: String?
    let cardCount: Int
    let description: String
    let isReleased: Bool
    
    var releaseDateFormatted: String {
        guard let releaseDate = releaseDate else { return "TBA" }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        guard let date = formatter.date(from: releaseDate) else { return releaseDate }
        
        let displayFormatter = DateFormatter()
        displayFormatter.dateStyle = .medium
        return displayFormatter.string(from: date)
    }

    /// Whether this set hasn't reached its release day yet (see `ReleaseSchedule`).
    func isUpcoming(asOf now: Date = .now) -> Bool {
        ReleaseSchedule.isUpcoming(releaseDate: releaseDate, isReleased: isReleased, asOf: now)
    }

    /// Announced but not yet dated (e.g. "Q2 2027"), so the UI says "Coming Soon" instead of a date.
    var hasAnnouncedDate: Bool {
        ReleaseSchedule.releaseDay(from: releaseDate) != nil
    }
}

struct SetsData: Codable {
    let version: String
    let lastUpdated: String
    let sets: [LorcanaSet]
}

struct SetCardData: Codable {
    let setName: String
    let setCode: String
    let cardCount: Int
    let cards: [LorcanaCard]
}

@MainActor
@Observable
class SetsDataManager {
    static let shared = SetsDataManager()
    
    private(set) var sets: [LorcanaSet] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var isDataLoaded = false

    private var setCards: [String: [LorcanaCard]] = [:]
    private let priceCache = PriceCache.shared

    /// Pre-built flat array of all cards for search (built once when data loads)
    private var cachedAllCards: [LorcanaCard] = []
    /// Pre-normalized search text keyed by card ID for O(1) lookup
    private var normalizedSearchIndex: [String: String] = [:]
    /// Franchise ("Frozen") by catalog card id, and by card name as a fallback for stored
    /// collection/wishlist rows whose id doesn't match the catalog.
    private var franchiseById: [String: String] = [:]
    private var franchiseByName: [String: String] = [:]
    
    private init() {
        loadLocalData()
    }
    
    // MARK: - Data Loading
    
    private func loadLocalData() {
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                try await loadSetsMetadata()
                try await loadAllSetCards()
                
                await MainActor.run {
                    self.buildSearchIndex()
                    self.isLoading = false
                    self.isDataLoaded = true
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                }
            }
        }
    }
    
    private func loadSetsMetadata() async throws {
        guard let url = Bundle.main.url(forResource: "sets", withExtension: "json") else {
            throw DataError.fileNotFound("sets.json")
        }
        
        let data = try Data(contentsOf: url)
        let setsData = try JSONDecoder().decode(SetsData.self, from: data)
        
        await MainActor.run {
            self.sets = setsData.sets.sorted { lhs, rhs in
                let lNum = Int(lhs.setNumber ?? "") ?? Int.max
                let rNum = Int(rhs.setNumber ?? "") ?? Int.max
                if lNum != rNum { return lNum < rNum }
                return (lhs.releaseDate ?? "") < (rhs.releaseDate ?? "")
            }
        }
    }
    
    private func loadAllSetCards() async throws {
        // Map set IDs to their JSON filenames
        let setFilenames: [String: String] = [
            "the_first_chapter": "the_first_chapter.json",
            "rise_of_the_floodborn": "rise_of_the_floodborn.json",
            "into_the_inklands": "into_the_inklands.json",
            "ursulas_return": "ursulas_return.json",
            "shimmering_skies": "shimmering_skies.json",
            "azurite_sea": "azurite_sea.json",
            "archazias_island": "archazias_island.json",
            "reign_of_jafar": "reign_of_jafar.json",
            "fabled": "fabled.json",
            "whispers_in_the_well": "whispers_in_the_well.json",
            "winterspell": "winterspell.json",
            "promo_set_1": "promo_set_1.json",
            "promo_set_2": "promo_set_2.json",
            "promo_set_3": "promo_set_3.json",
            "d23_collection": "d23_collection.json",
            "challenge_promo": "challenge_promo.json",
            "epcot_festival_of_the_arts": "epcot_festival_of_the_arts.json",
            "lorcana_challenge_year_3": "lorcana_challenge_year_3.json",
            "wilds_unknown": "wilds_unknown.json",
            "promo_set_pd1": "promo_set_pd1.json",
            "hyperia_city": "hyperia_city.json",
            "promo_set_4": "promo_set_4.json",
            "curators_collection_heroines_edition": "curators_collection_heroines_edition.json",
            "illumineers_quest_deep_trouble": "illumineers_quest_deep_trouble.json",
            "illumineers_quest_palace_heist": "illumineers_quest_palace_heist.json",
            "illumineers_quest_the_great_hunny_rescue": "illumineers_quest_the_great_hunny_rescue.json",
            "promo_set_rph": "promo_set_rph.json",
            "into_the_inkdark": "into_the_inkdark.json",
            "cosmic_quest": "cosmic_quest.json",
            "attack_of_the_vine": "attack_of_the_vine.json"
        ]

        for (setId, filename) in setFilenames {
            do {
                let cards = try await loadSetCards(filename: filename)
                if let set = sets.first(where: { $0.id == setId }) {
                    setCards[set.name] = cards
                }
            } catch {
                // Continue loading other sets even if one fails
            }
        }

        // Prefetch images for better performance
        let allCards = setCards.values.flatMap { $0 }
        ImageCache.shared.prefetchImages(for: Array(allCards.prefix(50)))  // Prefetch first 50 for quick start
    }
    
    private func loadSetCards(filename: String) async throws -> [LorcanaCard] {
        guard let url = Bundle.main.url(forResource: filename.replacingOccurrences(of: ".json", with: ""), withExtension: "json") else {
            throw DataError.fileNotFound(filename)
        }
        
        let data = try Data(contentsOf: url)
        let setData = try JSONDecoder().decode(SetCardData.self, from: data)
        return setData.cards
    }
    
    // MARK: - Public Interface
    
    func getAllSets() -> [LorcanaSet] {
        return sets
    }
    
    func getCardsForSet(_ setName: String) -> [LorcanaCard] {
        return setCards[setName] ?? []
    }
    
    func getSet(byName name: String) -> LorcanaSet? {
        return sets.first { $0.name == name }
    }
    
    func getSet(byCode code: String) -> LorcanaSet? {
        return sets.first { $0.setCode == code }
    }
    
    /// Names of sets whose release day hasn't arrived. Their cards aren't tournament-legal and
    /// are hidden as spoilers until then.
    func upcomingSetNames(asOf now: Date = .now) -> Set<String> {
        Set(sets.filter { $0.isUpcoming(asOf: now) }.map(\.name))
    }

    func hasLocalCards(for setName: String) -> Bool {
        return setCards[setName] != nil
    }
    
    func getLocalCardCount(for setName: String) -> Int {
        return setCards[setName]?.count ?? 0
    }
    
    // MARK: - Future Update Methods
    
    func refreshPricesInBackground() {
        Task {
            await priceCache.refreshPricesForCollectedCards()
        }
    }
    
    func getCardWithCachedPrice(_ card: LorcanaCard) -> LorcanaCard {
        var updatedCard = card
        if let cachedPrice = priceCache.getPrice(for: card.id) {
            updatedCard = LorcanaCard(
                id: card.id,
                name: card.name,
                cost: card.cost,
                type: card.type,
                rarity: card.rarity,
                setName: card.setName,
                cardText: card.cardText,
                imageUrl: card.imageUrl,
                price: cachedPrice,
                variant: card.variant,
                cardNumber: card.cardNumber,
                uniqueId: card.uniqueId,
                inkwell: card.inkwell,
                strength: card.strength,
                willpower: card.willpower,
                lore: card.lore,
                franchise: card.franchise,
                inkColor: card.inkColor
            )
        }
        return updatedCard
    }
    
    // MARK: - Search Functionality

    /// Search for cards and group reprints together
    func searchCardGroups(query: String) -> [CardGroup] {
        let cards = searchCards(query: query)
        return groupCards(cards)
    }

    func getAllCardGroups() -> [CardGroup] {
        guard isDataLoaded else { return [] }
        let allCards = getAllCards()
        return groupCards(allCards)
    }

    /// Group cards by name + set, keeping each set's version separate
    private func groupCards(_ cards: [LorcanaCard]) -> [CardGroup] {
        var grouped: [String: [LorcanaCard]] = [:]

        for card in cards {
            // Special variants are distinct cards (different art/rarity), so group them separately
            let isSpecial = card.variant == .enchanted || card.variant == .promo ||
                            card.variant == .epic || card.variant == .iconic
            let groupKey: String
            if isSpecial {
                groupKey = "\(card.name)_\(card.variant.rawValue)_\(card.uniqueId ?? card.setName)"
            } else {
                // Group by name + set so reprints from different sets are separate entries
                groupKey = "\(card.name)_\(card.setName)"
            }
            grouped[groupKey, default: []].append(card)
        }

        return grouped.map { key, cards in
            let displayName = cards[0].name
            let isSpecial = cards[0].variant == .enchanted || cards[0].variant == .promo ||
                            cards[0].variant == .epic || cards[0].variant == .iconic
            let suffix = isSpecial ? " (\(cards[0].variant.displayName))" : ""
            return CardGroup(
                id: key.replacingOccurrences(of: " ", with: "_"),
                name: displayName + suffix,
                cards: cards.sorted { ($0.setName, $0.uniqueId ?? "") > ($1.setName, $1.uniqueId ?? "") }
            )
        }.sorted { $0.name < $1.name }
    }

    /// Build pre-normalized search index for fast lookups.
    ///
    /// Iterates sets in their sorted order (main sets by number, then promo sets) —
    /// NOT dictionary order, which reshuffles every launch and made every
    /// `.first(where:)` tie-break downstream (scanner matching, search-result ties)
    /// resolve differently run to run.
    private func buildSearchIndex() {
        cachedAllCards = []
        normalizedSearchIndex = [:]
        franchiseById = [:]
        franchiseByName = [:]
        for set in sets {
            guard let cards = setCards[set.name] else { continue }
            for card in cards {
                if let franchise = card.franchise, !franchise.isEmpty {
                    franchiseById[card.id] = franchise
                    if franchiseByName[card.name] == nil { franchiseByName[card.name] = franchise }
                }
                let pricedCard = getCardWithCachedPrice(card)
                cachedAllCards.append(pricedCard)
                // Combine all searchable fields into one normalized string
                let combined = [card.name, card.cardText, card.type, card.setName]
                    .map { normalizeSearchText($0) }
                    .joined(separator: " ")
                normalizedSearchIndex[card.id] = combined
            }
        }
    }

    /// The card's franchise ("Frozen"), looked up from the catalog. Collection and wishlist
    /// rows don't store it, so this is the one place filters should read it from.
    func franchise(for card: LorcanaCard) -> String? {
        if let franchise = card.franchise, !franchise.isEmpty { return franchise }
        return franchiseById[card.id] ?? franchiseByName[card.name]
    }

    /// Every franchise in the catalog, sorted, for pickers.
    var allFranchises: [String] {
        Set(franchiseById.values).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    func searchCards(query: String) -> [LorcanaCard] {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return []
        }

        guard isDataLoaded else { return [] }

        let normalizedQuery = normalizeSearchText(query)

        // Use pre-built index instead of normalizing per card per search
        let filteredCards = cachedAllCards.filter { card in
            guard let indexed = normalizedSearchIndex[card.id] else { return false }
            return indexed.contains(normalizedQuery) ||
                   isExactMatch(query: normalizedQuery, cardName: normalizeSearchText(card.name))
        }

        // Sort results: exact matches first, then by name
        return filteredCards.sorted { card1, card2 in
            let name1 = normalizeSearchText(card1.name)
            let name2 = normalizeSearchText(card2.name)

            let exact1 = isExactMatch(query: normalizedQuery, cardName: name1)
            let exact2 = isExactMatch(query: normalizedQuery, cardName: name2)

            if exact1 && !exact2 { return true }
            if !exact1 && exact2 { return false }

            return name1 < name2
        }
    }
    
    private func normalizeSearchText(_ text: String) -> String {
        text.lowercased()
            .replacing("'", with: "")
            .replacing("-", with: " ")
            .replacing("  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private func isExactMatch(query: String, cardName: String) -> Bool {
        let queryWords = query.components(separatedBy: " ").filter { !$0.isEmpty }
        let nameWords = cardName.components(separatedBy: " ").filter { !$0.isEmpty }
        
        // Check if all query words appear in the card name
        return queryWords.allSatisfy { queryWord in
            nameWords.contains { nameWord in
                nameWord.hasPrefix(queryWord) || nameWord.contains(queryWord)
            }
        }
    }
    
    func getAllCards() -> [LorcanaCard] {
        // Same deterministic set order as buildSearchIndex, so `.first(where:)`
        // tie-breaks in the scanner resolve identically on every launch.
        var allCards: [LorcanaCard] = []
        for set in sets {
            if let cards = setCards[set.name] {
                allCards.append(contentsOf: cards)
            }
        }
        return allCards.map { getCardWithCachedPrice($0) }
    }

    /// Get all set names that a card (by name) appears in
    func getSetsForCard(cardName: String) -> [String] {
        var sets: Set<String> = []
        for cards in setCards.values where cards.contains(where: { $0.name == cardName }) {
            if let setName = cards.first?.setName {
                sets.insert(setName)
            }
        }
        return Array(sets).sorted()
    }

    /// Check if a card name appears in multiple sets (is a reprint)
    func isReprint(cardName: String) -> Bool {
        return getSetsForCard(cardName: cardName).count > 1
    }
}

// MARK: - Price Caching System

@MainActor
@Observable
class PriceCache {
    static let shared = PriceCache()
    
    private(set) var isRefreshing = false
    private(set) var lastRefresh: Date?

    private let priceService = PricingService.shared
    private let userDefaults = UserDefaults.standard
    private let pricePrefix = "price_"
    private let timestampPrefix = "price_timestamp_"
    private let maxAge: TimeInterval = 24 * 60 * 60 // 24 hours
    
    private init() {
        loadLastRefreshDate()
    }
    
    func getPrice(for cardId: String) -> Double? {
        let priceKey = pricePrefix + cardId
        let timestampKey = timestampPrefix + cardId
        
        guard userDefaults.object(forKey: priceKey) != nil else { return nil }
        
        let price = userDefaults.double(forKey: priceKey)
        let timestamp = userDefaults.object(forKey: timestampKey) as? Date ?? Date.distantPast
        
        // Check if price is too old
        if Date().timeIntervalSince(timestamp) > maxAge {
            return nil
        }
        
        return price > 0 ? price : nil
    }
    
    func setPrice(_ price: Double, for cardId: String) {
        let priceKey = pricePrefix + cardId
        let timestampKey = timestampPrefix + cardId
        
        userDefaults.set(price, forKey: priceKey)
        userDefaults.set(Date(), forKey: timestampKey)
    }
    
    func refreshPricesForCollectedCards() async {
        await MainActor.run {
            isRefreshing = true
        }
        
        // This would iterate through collected cards and update prices
        // Implementation depends on accessing CollectionManager
        
        await MainActor.run {
            self.isRefreshing = false
            self.lastRefresh = Date()
            self.saveLastRefreshDate()
        }
    }
    
    private func loadLastRefreshDate() {
        lastRefresh = userDefaults.object(forKey: "lastPriceRefresh") as? Date
    }
    
    private func saveLastRefreshDate() {
        if let lastRefresh = lastRefresh {
            userDefaults.set(lastRefresh, forKey: "lastPriceRefresh")
        }
    }
}

// MARK: - Error Types

enum DataError: LocalizedError {
    case fileNotFound(String)
    case invalidData(String)
    case decodingError(String)
    
    var errorDescription: String? {
        switch self {
        case .fileNotFound(let filename):
            return "File not found: \(filename)"
        case .invalidData(let message):
            return "Invalid data: \(message)"
        case .decodingError(let message):
            return "Decoding error: \(message)"
        }
    }
}
