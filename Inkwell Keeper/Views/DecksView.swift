//
//  DecksView.swift
//  Inkwell Keeper
//
//  Main deck list view
//

import SwiftUI
import SwiftData

struct DecksView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(CollectionManager.self) var collectionManager
    @State private var deckManager = DeckManager()
    @State private var showingStarterDecks = false
    @State private var showingAIDeckBuilder = false
    @State private var showingImportDeck = false
    @State private var showingCreateDeck = false
    @State private var newlyCreatedDeck: Deck?
    @State private var path: [Deck] = []
    /// One-time explainer that decks are ideas until built into a deck box.
    @AppStorage("hasSeenDeckIdeasNotice") private var hasSeenDeckIdeasNotice = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                LorcanaBackground()

                if deckManager.decks.isEmpty {
                    EmptyDecksView(onCreateDeck: { showingCreateDeck = true })
                        .environment(deckManager)
                        .environment(collectionManager)
                } else {
                    ScrollView {
                        if !hasSeenDeckIdeasNotice {
                            DeckIdeasNotice {
                                withAnimation(.snappy) { hasSeenDeckIdeasNotice = true }
                            }
                            .padding([.horizontal, .top])
                            .transition(.move(edge: .top).combined(with: .opacity))
                        }
                        LazyVGrid(columns: [GridItem(horizontalSizeClass == .compact || dynamicTypeSize.isAccessibilitySize ? .flexible() : .adaptive(minimum: 340), spacing: 16)], spacing: 16) {
                            ForEach(deckManager.decks) { deck in
                                DeckRow(deck: deck)
                                    .environment(collectionManager)
                                    .environment(deckManager)
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("Decks")
            .navigationDestination(for: Deck.self) { deck in
                DeckWorkspaceView(deck: deck)
                    .environment(collectionManager)
                    .environment(deckManager)
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { showingStarterDecks = true }) {
                        HStack(spacing: 4) {
                            Image(systemName: "square.stack.3d.down.right")
                            Text("Starter")
                        }
                        .font(.caption)
                        .foregroundStyle(.lorcanaGold)
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 16) {
                        Button(action: { showingImportDeck = true }) {
                            Image(systemName: "square.and.arrow.down")
                                .foregroundStyle(.lorcanaGold)
                        }
                        .accessibilityLabel("Import deck")
                        .keyboardShortcut("i", modifiers: [.command, .shift])

                        Button(action: { showingAIDeckBuilder = true }) {
                            Image(systemName: "sparkles")
                                .foregroundStyle(.lorcanaGold)
                        }
                        .accessibilityLabel("AI deck builder")

                        Button(action: { showingCreateDeck = true }) {
                            Image(systemName: "plus")
                                .foregroundStyle(.lorcanaGold)
                        }
                        .accessibilityLabel("Create deck")
                        .keyboardShortcut("n", modifiers: .command)
                    }
                }
            }
        }
        .onAppear {
            deckManager.loadDecks(context: modelContext)
            #if DEBUG && targetEnvironment(simulator)
            Task {
                if ScreenshotRig.playsAIBuild, !showingAIDeckBuilder {
                    try? await Task.sleep(for: .seconds(1.2))
                    showingAIDeckBuilder = true
                } else if path.isEmpty, let deck = ScreenshotRig.freshBuildDeck(deckManager: deckManager) {
                    try? await Task.sleep(for: .seconds(1))
                    path = [deck]
                } else if path.isEmpty, let deck = await ScreenshotRig.demoAIDeck(deckManager: deckManager) {
                    path = [deck]
                }
            }
            #endif
        }
        .sheet(isPresented: $showingStarterDecks) {
            StarterDecksView()
                .environment(deckManager)
                .environment(collectionManager)
        }
        .sheet(isPresented: $showingAIDeckBuilder) {
            AIDeckBuilderView()
                .environment(deckManager)
                .presentationSizing(.page)
        }
        .sheet(isPresented: $showingImportDeck) {
            ImportDeckView()
                .environment(deckManager)
        }
        .sheet(isPresented: $showingCreateDeck, onDismiss: pushCreatedDeck) {
            NewDeckSheet(onCreated: { newlyCreatedDeck = $0 })
                .environment(deckManager)
        }
    }

    /// After the create sheet dismisses, push into the new deck's workspace (already filtered to chosen inks).
    private func pushCreatedDeck() {
        guard let deck = newlyCreatedDeck else { return }
        newlyCreatedDeck = nil
        path.append(deck)
    }
}

// MARK: - Empty State
struct EmptyDecksView: View {
    let onCreateDeck: () -> Void
    @State private var showingStarterDecks = false
    @State private var showingAIDeckBuilder = false
    @Environment(DeckManager.self) var deckManager
    @Environment(CollectionManager.self) var collectionManager

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "rectangle.stack.fill")
                .font(.system(size: 72))
                .foregroundStyle(.lorcanaGold.opacity(0.5))

            VStack(spacing: 8) {
                Text("Build Your First Deck")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)

                Text("Create competitive decks and track\nwhich cards you need to complete them")
                    .font(.subheadline)
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 12) {
                Button(action: onCreateDeck) {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                        Text("Create Deck")
                    }
                    .font(.headline)
                    .foregroundStyle(.lorcanaDark)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
                    .background(Color.lorcanaGold)
                    .clipShape(.rect(cornerRadius: 10))
                }

                Button(action: { showingAIDeckBuilder = true }) {
                    HStack {
                        Image(systemName: "sparkles")
                        Text("AI Deck Builder")
                    }
                    .font(.headline)
                    .foregroundStyle(.lorcanaDark)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
                    .background(
                        LinearGradient(
                            colors: [Color.lorcanaGold, Color.lorcanaGold.opacity(0.8)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(.rect(cornerRadius: 10))
                }

                Button(action: { showingStarterDecks = true }) {
                    HStack {
                        Image(systemName: "square.stack.3d.down.right.fill")
                        Text("Import Starter Deck")
                    }
                    .font(.headline)
                    .foregroundStyle(.lorcanaGold)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.lorcanaGold, lineWidth: 2)
                    )
                }
            }
            .padding(.horizontal)
        }
        .padding()
        .sheet(isPresented: $showingStarterDecks) {
            StarterDecksView()
                .environment(deckManager)
                .environment(collectionManager)
        }
        .sheet(isPresented: $showingAIDeckBuilder) {
            AIDeckBuilderView()
                .environment(deckManager)
        }
    }
}

// MARK: - Deck Row
struct DeckRow: View {
    let deck: Deck
    @Environment(CollectionManager.self) var collectionManager
    @Environment(DeckManager.self) var deckManager
    @Environment(StorageManager.self) private var storageManager

    var statistics: DeckStatistics {
        deckManager.calculateStatistics(for: deck, collectionManager: collectionManager)
    }

    var validation: DeckValidation {
        deckManager.validateDeck(deck)
    }

    var body: some View {
        NavigationLink(value: deck) {
            VStack(alignment: .leading, spacing: 12) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(deck.name)
                            .font(.headline)
                            .foregroundStyle(.white)

                        HStack(spacing: 6) {
                            Text(deck.deckFormat.rawValue)
                                .font(.caption)
                                .foregroundStyle(.gray)
                            if let box = storageManager.deckBox(for: deck.id) {
                                Label("Built", systemImage: "shippingbox.fill")
                                    .font(.caption2)
                                    .bold()
                                    .foregroundStyle(Color.lorcanaDark)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(box.coverColor.highlight))
                                    .accessibilityLabel("Built, in \(box.name)")
                            }
                        }
                    }

                    Spacer()

                    // Validation indicator
                    if !validation.isValid {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .accessibilityLabel("Invalid deck")
                    } else if !validation.warnings.isEmpty {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(.yellow)
                            .accessibilityLabel("Deck has warnings")
                    } else {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .accessibilityLabel("Valid deck")
                    }
                }

                // Ink colors
                if !deck.deckInkColors.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(deck.deckInkColors, id: \.self) { color in
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(color.color)
                                    .frame(width: 12, height: 12)
                                Text(color.rawValue)
                                    .font(.caption2)
                                    .foregroundStyle(.white)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(color.color.opacity(0.2))
                            )
                        }

                        if let archetype = deck.deckArchetype {
                            HStack(spacing: 4) {
                                Image(systemName: archetype.systemImage)
                                    .font(.caption2)
                                Text(archetype.rawValue)
                                    .font(.caption2)
                            }
                            .foregroundStyle(.lorcanaGold)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color.lorcanaGold.opacity(0.2))
                            )
                        }
                    }
                }

                Divider()
                    .background(Color.gray.opacity(0.3))

                // Statistics
                HStack(spacing: 20) {
                    // Card count
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Cards")
                            .font(.caption2)
                            .foregroundStyle(.gray)
                        Text("\(statistics.totalCards)")
                            .font(.headline)
                            .foregroundStyle(statistics.totalCards >= 60 ? .white : .orange)
                    }

                    // Completion
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Complete")
                            .font(.caption2)
                            .foregroundStyle(.gray)
                        Text("\(Int(statistics.completionPercentage))%")
                            .font(.headline)
                            .foregroundStyle(statistics.completionPercentage == 100 ? .green : .lorcanaGold)
                    }

                    // Missing cards
                    if statistics.missingCards > 0 {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Missing")
                                .font(.caption2)
                                .foregroundStyle(.gray)
                            Text("\(statistics.missingCards)")
                                .font(.headline)
                                .foregroundStyle(.orange)
                        }
                    }

                    Spacer()

                    // Cost to complete
                    if statistics.costToComplete > 0 {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Cost")
                                .font(.caption2)
                                .foregroundStyle(.gray)
                            Text(PricingService.formatPrice(statistics.costToComplete))
                                .font(.headline)
                                .foregroundStyle(.lorcanaGold)
                        }
                    }
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.lorcanaDark.opacity(0.8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(
                                validation.isValid ? Color.lorcanaGold.opacity(0.3) : Color.orange.opacity(0.5),
                                lineWidth: validation.isValid ? 1 : 2
                            )
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Edit Deck View
struct EditDeckView: View {
    let deck: Deck
    @Environment(\.dismiss) private var dismiss
    @Environment(DeckManager.self) var deckManager

    @State private var deckName: String
    @State private var deckDescription: String
    @State private var selectedFormat: DeckFormat
    @State private var selectedColors: Set<InkColor>
    @State private var selectedArchetype: DeckArchetype?
    @State private var selectedLeader: String?

    init(deck: Deck) {
        self.deck = deck
        _deckName = State(initialValue: deck.name)
        _deckDescription = State(initialValue: deck.deckDescription)
        _selectedFormat = State(initialValue: deck.deckFormat)
        _selectedColors = State(initialValue: Set(deck.deckInkColors))
        _selectedArchetype = State(initialValue: deck.deckArchetype)
        _selectedLeader = State(initialValue: deck.coconutLeader)
    }

    var canSave: Bool {
        !deckName.isEmpty && selectedColors.count <= selectedFormat.maxInkColors
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Basic Info")) {
                    TextField("Deck Name", text: $deckName)
                    TextField("Description (optional)", text: $deckDescription)
                }

                Section(header: Text("Format")) {
                    Picker("Format", selection: $selectedFormat) {
                        ForEach(DeckFormat.allCases, id: \.self) { format in
                            VStack(alignment: .leading) {
                                Text(format.rawValue)
                                Text(format.description)
                                    .font(.caption)
                                    .foregroundStyle(.gray)
                            }
                            .tag(format)
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: selectedFormat) { _, newFormat in
                        while selectedColors.count > newFormat.maxInkColors {
                            if let extra = selectedColors.first {
                                selectedColors.remove(extra)
                            }
                        }
                    }

                    Text("Min \(selectedFormat.minimumCards) cards, max \(selectedFormat.maxInkColors) ink colors")
                        .font(.caption)
                        .foregroundStyle(.gray)
                }

                if selectedFormat == .coconut {
                    Section(header: Text("Coconut Leader"),
                            footer: Text("Singleton deck — only your leader's associated cards may run 4 copies, and one deck ink must match your leader.")) {
                        CoconutLeaderPicker(selection: $selectedLeader)
                            .onChange(of: selectedLeader) { _, newLeader in
                                if let leader = newLeader.flatMap({ CoconutLeaders.leader(named: $0) }),
                                   !selectedColors.contains(leader.ink) {
                                    if selectedColors.count >= selectedFormat.maxInkColors,
                                       let extra = selectedColors.first {
                                        selectedColors.remove(extra)
                                    }
                                    selectedColors.insert(leader.ink)
                                }
                            }
                    }
                }

                Section(header: Text("Ink Colors (max \(selectedFormat.maxInkColors))"),
                        footer: Text("Optional — auto-detected from the cards you add.")) {
                    ForEach(InkColor.allCases, id: \.self) { color in
                        Button {
                            if selectedColors.contains(color) {
                                selectedColors.remove(color)
                            } else if selectedColors.count < selectedFormat.maxInkColors {
                                selectedColors.insert(color)
                            }
                        } label: {
                            HStack {
                                Circle()
                                    .fill(color.color)
                                    .frame(width: 20, height: 20)

                                Text(color.rawValue)
                                    .foregroundStyle(.white)

                                Spacer()

                                if selectedColors.contains(color) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.lorcanaGold)
                                }
                            }
                        }
                    }
                }

                Section(header: Text("Archetype (optional)")) {
                    Picker("Archetype", selection: $selectedArchetype) {
                        Text("None").tag(nil as DeckArchetype?)
                        ForEach(DeckArchetype.allCases, id: \.self) { archetype in
                            HStack {
                                Image(systemName: archetype.systemImage)
                                Text(archetype.rawValue)
                            }
                            .tag(archetype as DeckArchetype?)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }
            .navigationTitle("Edit Deck")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") { saveDeck() }
                        .disabled(!canSave)
                        .foregroundStyle(canSave ? Color.lorcanaGold : .gray)
                }
            }
        }
    }

    private func saveDeck() {
        deck.name = deckName
        deck.deckDescription = deckDescription
        deck.deckFormat = selectedFormat
        deck.deckInkColors = Array(selectedColors)
        deck.deckArchetype = selectedArchetype
        deck.coconutLeader = selectedFormat == .coconut ? selectedLeader : nil
        deck.lastModified = Date()
        dismiss()
    }
}

// MARK: - Deck Overview (deck stats + card list; shown in the workspace slide-up)
struct DeckOverview: View {
    let deck: Deck
    @Environment(CollectionManager.self) var collectionManager
    @Environment(DeckManager.self) var deckManager

    var statistics: DeckStatistics {
        deckManager.calculateStatistics(for: deck, collectionManager: collectionManager)
    }

    var validation: DeckValidation {
        deckManager.validateDeck(deck)
    }

    var missingCards: [(card: DeckCard, needed: Int)] {
        deckManager.getMissingCards(for: deck, collectionManager: collectionManager)
    }

    var cardsByCost: [(cost: Int, cards: [DeckCard])] {
        let grouped = Dictionary(grouping: deck.cards ?? []) { $0.cost }
        return grouped.map { (cost: $0.key, cards: $0.value.sorted { $0.name < $1.name }) }
            .sorted { $0.cost < $1.cost }
    }

    var body: some View {
        ScrollView {
            if (deck.cards ?? []).isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "rectangle.stack.badge.plus")
                        .font(.largeTitle)
                        .foregroundStyle(.lorcanaGold.opacity(0.6))
                    Text("No cards yet")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("Add cards from the browser to start building.")
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 60)
                .padding()
            } else {
                VStack(spacing: 16) {
                    DeckStatisticsCard(statistics: statistics, validation: validation, deck: deck)

                    if !validation.errors.isEmpty || !validation.warnings.isEmpty {
                        ValidationCard(validation: validation)
                    }

                    if !missingCards.isEmpty {
                        MissingCardsCard(
                            missingCards: missingCards,
                            costToComplete: statistics.costToComplete
                        )
                    }

                    CostCurveCard(costDistribution: statistics.costDistribution)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Cards (\(statistics.totalCards))")
                            .font(.headline)
                            .foregroundStyle(.lorcanaGold)
                            .padding(.horizontal)

                        ForEach(cardsByCost, id: \.cost) { section in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("Cost \(section.cost)")
                                        .font(.subheadline)
                                        .fontWeight(.semibold)
                                        .foregroundStyle(.gray)

                                    Text("(\(section.cards.reduce(0) { $0 + $1.quantity }) cards)")
                                        .font(.caption)
                                        .foregroundStyle(.gray)
                                }
                                .padding(.horizontal)

                                ForEach(section.cards, id: \.cardId) { card in
                                    DeckCardRow(
                                        card: card,
                                        deck: deck,
                                        ownedQuantity: {
                                            let byId = collectionManager.getCollectedQuantity(for: card.cardId)
                                            if byId > 0 {
                                                return byId
                                            }
                                            if card.cardVariant == .normal {
                                                return collectionManager.getCollectedQuantityAnyVariant(card.name, setName: card.setName)
                                            }
                                            return collectionManager.getCollectedQuantityByName(
                                                card.name,
                                                setName: card.setName,
                                                variant: card.cardVariant
                                            )
                                        }()
                                    )
                                    .environment(deckManager)
                                }
                            }
                        }
                    }
                    .padding(.vertical)
                }
                .padding()
            }
        }
        .background(LorcanaBackground())
    }
}

// MARK: - Deck Summary Bar (live progress shown atop the workspace)
struct DeckSummaryBar: View {
    let count: Int
    let inkColors: [InkColor]
    let costDistribution: [Int: Int]
    let isValid: Bool
    let hasCards: Bool
    /// The deck's Coconut leader, shown as a tappable crown chip when set.
    var coconutLeader: CoconutLeader?
    let onTap: () -> Void

    @State private var showingLeader = false

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Text("\(count)/60")
                    .font(.headline)
                    .bold()
                    .foregroundStyle(count >= 60 ? .green : .lorcanaGold)

                if let leader = coconutLeader {
                    Button {
                        showingLeader = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "crown.fill")
                                .font(.system(size: 9))
                            Text(leader.name.components(separatedBy: " – ").first ?? leader.name)
                                .font(.caption2)
                                .lineLimit(1)
                        }
                        .foregroundStyle(.lorcanaGold)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.lorcanaGold.opacity(0.15), in: Capsule())
                    }
                    .accessibilityLabel("Coconut leader \(leader.name). Tap for details.")
                }

                if !inkColors.isEmpty {
                    HStack(spacing: 3) {
                        ForEach(inkColors, id: \.self) { ink in
                            Circle()
                                .fill(ink.color)
                                .frame(width: 10, height: 10)
                        }
                    }
                }

                if hasCards {
                    CurveSparkline(costDistribution: costDistribution)
                }

                Spacer()

                if hasCards {
                    Image(systemName: isValid ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(isValid ? .green : .orange)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(Color.lorcanaDark.opacity(0.85))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(count) of 60 cards. Tap to view deck.")
        .sheet(isPresented: $showingLeader) {
            if let leader = coconutLeader {
                CoconutLeaderDetailSheet(leader: leader)
            }
        }
    }
}

// MARK: - Cost Curve Sparkline
struct CurveSparkline: View {
    let costDistribution: [Int: Int]

    private var maxCount: Int {
        max(costDistribution.values.max() ?? 1, 1)
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(0..<8, id: \.self) { cost in
                let value = costDistribution[cost] ?? 0
                Capsule()
                    .fill(value > 0 ? Color.lorcanaGold : Color.gray.opacity(0.3))
                    .frame(width: 3, height: max(CGFloat(value) / CGFloat(maxCount) * 18, 2))
            }
        }
        .frame(height: 18)
    }
}

// MARK: - Statistics Card
struct DeckStatisticsCard: View {
    let statistics: DeckStatistics
    let validation: DeckValidation
    let deck: Deck

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(deck.deckFormat.rawValue)
                        .font(.caption)
                        .foregroundStyle(.gray)

                    HStack(spacing: 6) {
                        ForEach(deck.deckInkColors, id: \.self) { color in
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(color.color)
                                    .frame(width: 10, height: 10)
                                Text(color.rawValue)
                                    .font(.caption2)
                            }
                        }
                    }
                    .foregroundStyle(.white)
                }

                Spacer()

                if validation.isValid {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                        Text("Valid")
                    }
                    .font(.caption)
                    .foregroundStyle(.green)
                } else {
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.triangle.fill")
                        Text("Invalid")
                    }
                    .font(.caption)
                    .foregroundStyle(.orange)
                }
            }

            Divider()

            // Stats Grid
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 16) {
                StatItem(label: "Cards", value: "\(statistics.totalCards)", color: statistics.totalCards >= 60 ? .white : .orange)
                StatItem(label: "Unique", value: "\(statistics.uniqueCards)", color: .white)
                StatItem(label: "Avg Cost", value: String(format: "%.1f", statistics.averageCost), color: .white)
                StatItem(label: "Inkable", value: "\(Int(statistics.inkableRatio * 100))%", color: statistics.inkableRatio >= AIDeckRules.minimumInkableRatio ? .white : .orange)
                StatItem(label: "Complete", value: "\(Int(statistics.completionPercentage))%", color: statistics.completionPercentage == 100 ? .green : .lorcanaGold)
                StatItem(label: "Value", value: PricingService.formatPrice(statistics.totalValue), color: .lorcanaGold)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.lorcanaDark.opacity(0.8))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.lorcanaGold.opacity(0.3), lineWidth: 1)
                )
        )
    }
}

struct StatItem: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3)
                .fontWeight(.bold)
                .foregroundStyle(color)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.gray)
        }
    }
}

// MARK: - Validation Card
struct ValidationCard: View {
    let validation: DeckValidation

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !validation.errors.isEmpty {
                Label("Errors", systemImage: "exclamationmark.triangle.fill")
                    .font(.headline)
                    .foregroundStyle(.red)

                ForEach(validation.errors, id: \.self) { error in
                    Text("• \(error)")
                        .font(.caption)
                        .foregroundStyle(.red.opacity(0.9))
                }
            }

            if !validation.warnings.isEmpty {
                if !validation.errors.isEmpty {
                    Divider()
                }

                Label("Warnings", systemImage: "exclamationmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(.orange)

                ForEach(validation.warnings, id: \.self) { warning in
                    Text("• \(warning)")
                        .font(.caption)
                        .foregroundStyle(.orange.opacity(0.9))
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.red.opacity(0.1))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.orange, lineWidth: 1)
                )
        )
    }
}

// MARK: - Missing Cards Card
struct MissingCardsCard: View {
    let missingCards: [(card: DeckCard, needed: Int)]
    let costToComplete: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Missing Cards", systemImage: "cart")
                    .font(.headline)
                    .foregroundStyle(.lorcanaGold)

                Spacer()

                Text(PricingService.formatPrice(costToComplete))
                    .font(.headline)
                    .foregroundStyle(.lorcanaGold)
            }

            ForEach(Array(missingCards.prefix(5)), id: \.card.cardId) { item in
                HStack {
                    Text("\(item.needed)x \(item.card.name)")
                        .font(.caption)
                        .foregroundStyle(.white)

                    Spacer()

                    if let price = item.card.price {
                        Text(PricingService.formatPrice(price * Double(item.needed)))
                            .font(.caption)
                            .foregroundStyle(.gray)
                    }
                }
            }

            if missingCards.count > 5 {
                Text("+ \(missingCards.count - 5) more cards")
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
                        .stroke(Color.lorcanaGold.opacity(0.3), lineWidth: 1)
                )
        )
    }
}

// MARK: - Cost Curve Card
struct CostCurveCard: View {
    let costDistribution: [Int: Int]

    var maxCount: Int {
        costDistribution.values.max() ?? 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Cost Curve")
                .font(.headline)
                .foregroundStyle(.lorcanaGold)

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(0..<10) { cost in
                    let count = costDistribution[cost] ?? 0
                    let height = maxCount > 0 ? CGFloat(count) / CGFloat(maxCount) * 80 : 0

                    VStack(spacing: 4) {
                        Text("\(count)")
                            .font(.caption2)
                            .foregroundStyle(count > 0 ? .white : .clear)

                        RoundedRectangle(cornerRadius: 4)
                            .fill(count > 0 ? Color.lorcanaGold : Color.gray.opacity(0.3))
                            .frame(height: max(height, 4))

                        Text("\(cost)")
                            .font(.caption2)
                            .foregroundStyle(.gray)
                    }
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.lorcanaDark.opacity(0.8))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.lorcanaGold.opacity(0.3), lineWidth: 1)
                )
        )
    }
}

// MARK: - Deck Card Row
struct DeckCardRow: View {
    let card: DeckCard
    let deck: Deck
    let ownedQuantity: Int
    @Environment(DeckManager.self) var deckManager
    @State private var showingDetail = false

    var isComplete: Bool {
        ownedQuantity >= card.quantity
    }

    private var atMax: Bool { deck.totalQuantity(ofCardNamed: card.name) >= deck.maxCopies(ofCardNamed: card.name) }

    private func addOne() {
        guard !atMax else { return }
        deckManager.updateCardQuantity(card, in: deck, quantity: card.quantity + 1)
    }

    private func removeOne() {
        if card.quantity <= 1 {
            deckManager.removeCard(card, from: deck)
        } else {
            deckManager.updateCardQuantity(card, in: deck, quantity: card.quantity - 1)
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            // Tap the image/info to open the full card detail
            Button(action: { showingDetail = true }) {
                HStack(spacing: 12) {
                    AsyncImage(url: card.bestImageUrl()) { image in
                        image
                            .resizable()
                            .scaledToFit()
                    } placeholder: {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.gray.opacity(0.3))
                    }
                    .frame(width: 40, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 6))

                    VStack(alignment: .leading, spacing: 4) {
                        Text(card.name)
                            .font(.subheadline)
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        HStack(spacing: 6) {
                            RarityBadge(rarity: card.cardRarity)

                            if card.cardVariant == .foil {
                                Label("Foil", systemImage: "sparkles")
                                    .font(.caption2)
                                    .bold()
                                    .foregroundStyle(.lorcanaDark)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Color.lorcanaGold))
                            }

                            if let inkColor = card.cardInkColor {
                                HStack(spacing: 2) {
                                    Circle()
                                        .fill(inkColor.color)
                                        .frame(width: 8, height: 8)
                                    Text(inkColor.rawValue)
                                        .font(.caption2)
                                        .foregroundStyle(.gray)
                                }
                            }

                            if card.inkwell {
                                Image(systemName: "drop.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.blue)
                            }
                        }

                        HStack(spacing: 6) {
                            Image(systemName: isComplete ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                                .font(.caption2)
                                .foregroundStyle(isComplete ? .green : .orange)
                            Text("\(ownedQuantity)/\(card.quantity) owned")
                                .font(.caption2)
                                .foregroundStyle(isComplete ? .green : .orange)

                            if let price = card.price {
                                Text("· \(PricingService.formatPrice(price))")
                                    .font(.caption2)
                                    .foregroundStyle(.gray)
                            }
                        }
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            // Inline quantity stepper
            HStack(spacing: 12) {
                Button(action: removeOne) {
                    Image(systemName: "minus.circle.fill")
                        .foregroundStyle(.red)
                }
                .accessibilityLabel("Remove one \(card.name)")

                Text("\(card.quantity)")
                    .font(.subheadline)
                    .bold()
                    .foregroundStyle(.white)
                    .frame(minWidth: 18)

                Button(action: addOne) {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(atMax ? .gray : .green)
                }
                .disabled(atMax)
                .accessibilityLabel("Add one \(card.name)")
            }
            .font(.title3)
        }
        .padding(.vertical, 8)
        .padding(.horizontal)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.lorcanaDark.opacity(0.6))
        )
        .sensoryFeedback(.impact, trigger: card.quantity)
        .sheet(isPresented: $showingDetail) {
            DeckCardDetailView(card: card, deck: deck, ownedQuantity: ownedQuantity)
                .environment(deckManager)
        }
    }
}

// MARK: - Deck Card Detail
struct DeckCardDetailView: View {
    let card: DeckCard
    let deck: Deck
    let ownedQuantity: Int
    @Environment(\.dismiss) private var dismiss
    @Environment(DeckManager.self) var deckManager
    @State private var showingRemoveConfirm = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                AsyncImage(url: card.bestImageUrl()) { image in
                    image
                        .resizable()
                        .scaledToFit()
                } placeholder: {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.gray.opacity(0.3))
                }
                .frame(maxWidth: 300)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                if card.cardVariant == .foil {
                    Label("Foil", systemImage: "sparkles")
                        .font(.caption)
                        .bold()
                        .foregroundStyle(.lorcanaDark)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.lorcanaGold))
                }

                VStack(spacing: 12) {
                    HStack {
                        Text("Quantity:")
                            .foregroundStyle(.gray)
                        Spacer()
                        HStack(spacing: 12) {
                            Button(action: {
                                deckManager.updateCardQuantity(card, in: deck, quantity: card.quantity - 1)
                            }) {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(.red)
                            }
                            .accessibilityLabel("Decrease quantity")

                            Text("\(card.quantity)")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(width: 40)

                            Button(action: {
                                deckManager.updateCardQuantity(card, in: deck, quantity: card.quantity + 1)
                            }) {
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(.green)
                            }
                            .disabled(deck.totalQuantity(ofCardNamed: card.name) >= deck.maxCopies(ofCardNamed: card.name))
                            .accessibilityLabel("Increase quantity")
                        }
                    }

                    HStack {
                        Text("You own:")
                            .foregroundStyle(.gray)
                        Spacer()
                        Text("\(ownedQuantity)")
                            .foregroundStyle(ownedQuantity >= card.quantity ? .green : .orange)
                    }

                    if ownedQuantity < card.quantity {
                        HStack {
                            Text("Need:")
                                .foregroundStyle(.gray)
                            Spacer()
                            Text("\(card.quantity - ownedQuantity) more")
                                .foregroundStyle(.orange)
                        }
                    }
                }
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.lorcanaDark.opacity(0.8))
                )

                AskAIRulesButton(card: card.toLorcanaCard, source: "deckDetail")

                Button(role: .destructive, action: {
                    showingRemoveConfirm = true
                }) {
                    Label("Remove from Deck", systemImage: "trash")
                        .foregroundStyle(.white)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.red)
                        .clipShape(.rect(cornerRadius: 10))
                }

                Spacer()
            }
            .padding()
            .background(LorcanaBackground())
            .navigationTitle(card.name)
            .navigationBarTitleDisplayMode(.inline)
            .sensoryFeedback(.selection, trigger: card.quantity)
            .confirmationDialog(
                "Remove \(card.name) from this deck?",
                isPresented: $showingRemoveConfirm,
                titleVisibility: .visible
            ) {
                Button("Remove", role: .destructive) {
                    deckManager.removeCard(card, from: deck)
                    dismiss()
                }
                Button("Cancel", role: .cancel) { }
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Export Deck View

/// How a deck list is rendered for export. Standard is the community `4 Elsa - Snow Queen`
/// format understood by Dreamborn and friends; Detailed is our annotated, human-first layout.
enum DeckExportStyle: String, CaseIterable {
    case standard = "Standard"
    case detailed = "Detailed"
}

struct ExportDeckView: View {
    let standardText: String
    let detailedText: String
    let deckName: String
    @Environment(\.dismiss) private var dismiss
    @State private var didCopy = false
    @State private var style: DeckExportStyle = .standard

    private var deckText: String {
        style == .standard ? standardText : detailedText
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Picker("Export Style", selection: $style) {
                    ForEach(DeckExportStyle.allCases, id: \.self) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: style) {
                    didCopy = false
                }

                if style == .standard {
                    Text("Pastes directly into Dreamborn, inkdecks, and other deck sites.")
                        .font(.caption)
                        .foregroundStyle(.gray)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                ScrollView {
                    Text(deckText)
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.white)
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.lorcanaDark.opacity(0.8))
                        )
                }

                Button(action: {
                    UIPasteboard.general.string = deckText
                    withAnimation { didCopy = true }
                }) {
                    Label(didCopy ? "Copied!" : "Copy to Clipboard",
                          systemImage: didCopy ? "checkmark" : "doc.on.clipboard")
                        .foregroundStyle(.lorcanaDark)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.lorcanaGold)
                        .clipShape(.rect(cornerRadius: 10))
                }
                .sensoryFeedback(.success, trigger: didCopy)
            }
            .padding()
            .background(LorcanaBackground())
            .navigationTitle("Export Deck")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - New Deck Sheet (pick inks first; the workspace browser then filters to them)
struct NewDeckSheet: View {
    var onCreated: (Deck) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(DeckManager.self) var deckManager

    @State private var name = ""
    @State private var format: DeckFormat = .casual
    @State private var colors: Set<InkColor> = []
    @State private var coconutLeader: String?

    private var maxInks: Int { format.maxInkColors }

    var body: some View {
        NavigationStack {
            ZStack {
                LorcanaBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        // Name
                        VStack(alignment: .leading, spacing: 8) {
                            Text("DECK NAME")
                                .font(.caption)
                                .foregroundStyle(.lorcanaGold)
                            TextField("New Deck", text: $name)
                                .textFieldStyle(.plain)
                                .foregroundStyle(.white)
                                .padding()
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color.lorcanaDark.opacity(0.8))
                                )
                        }

                        // Format
                        VStack(alignment: .leading, spacing: 8) {
                            Text("FORMAT")
                                .font(.caption)
                                .foregroundStyle(.lorcanaGold)
                            Picker("Format", selection: $format) {
                                ForEach([DeckFormat.casual, .coreConstructed, .infinityConstructed, .coconut], id: \.self) { fmt in
                                    Text(fmt.shortName).tag(fmt)
                                }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: format) { _, newFormat in
                                while colors.count > newFormat.maxInkColors {
                                    if let extra = colors.first { colors.remove(extra) }
                                }
                            }

                            if format == .coconut {
                                Text(DeckFormat.coconut.description)
                                    .font(.caption2)
                                    .foregroundStyle(.gray)
                            }
                        }

                        // Coconut leader
                        if format == .coconut {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("LEADER")
                                    .font(.caption)
                                    .foregroundStyle(.lorcanaGold)
                                CoconutLeaderPicker(selection: $coconutLeader)
                                    .onChange(of: coconutLeader) { _, newLeader in
                                        // The deck must include the leader's ink
                                        if let leader = newLeader.flatMap({ CoconutLeaders.leader(named: $0) }),
                                           !colors.contains(leader.ink) {
                                            if colors.count >= format.maxInkColors, let extra = colors.first {
                                                colors.remove(extra)
                                            }
                                            colors.insert(leader.ink)
                                        }
                                    }
                            }
                        }

                        // Ink colors
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("INK COLORS")
                                    .font(.caption)
                                    .foregroundStyle(.lorcanaGold)
                                Spacer()
                                Text("\(colors.count)/\(maxInks)")
                                    .font(.caption2)
                                    .foregroundStyle(.gray)
                            }
                            Text("The card browser will filter to just these colors.")
                                .font(.caption2)
                                .foregroundStyle(.gray)

                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                                ForEach(InkColor.allCases, id: \.self) { ink in
                                    inkButton(ink)
                                }
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("New Deck")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(.lorcanaGold)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Start Building") { create() }
                        .bold()
                        .foregroundStyle(.lorcanaGold)
                }
            }
        }
    }

    private func inkButton(_ ink: InkColor) -> some View {
        let selected = colors.contains(ink)
        return Button {
            if selected {
                colors.remove(ink)
            } else if colors.count < maxInks {
                colors.insert(ink)
            }
        } label: {
            HStack(spacing: 10) {
                Circle()
                    .fill(ink.color)
                    .frame(width: 24, height: 24)
                Text(ink.rawValue)
                    .foregroundStyle(.white)
                Spacer()
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.lorcanaGold)
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(selected ? ink.color.opacity(0.25) : Color.lorcanaDark.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(selected ? ink.color : .clear, lineWidth: 2)
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(!selected && colors.count >= maxInks)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func create() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let deck = deckManager.createDeck(
            name: trimmed.isEmpty ? "New Deck" : trimmed,
            description: "",
            format: format,
            inkColors: Array(colors).sorted { $0.rawValue < $1.rawValue },
            archetype: nil,
            coconutLeader: format == .coconut ? coconutLeader : nil
        )
        onCreated(deck)
        dismiss()
    }
}

// MARK: - Deck Workspace (unified build + view screen)
enum WorkspaceMode: Hashable {
    case add
    case deck
}

struct DeckWorkspaceView: View {
    let deck: Deck
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(DeckManager.self) var deckManager
    @Environment(CollectionManager.self) var collectionManager
    @Environment(StorageManager.self) private var storageManager

    @State private var mode: WorkspaceMode
    @State private var showingBuild = false
    @State private var showingTakeApart = false

    init(deck: Deck) {
        self.deck = deck
        // New/empty decks open on the browser; decks with cards open on the deck view
        _mode = State(initialValue: (deck.cards ?? []).isEmpty ? .add : .deck)
    }

    // Workspace chrome
    @State private var showingExport = false
    @State private var showingDeleteConfirm = false
    @State private var showingEditDeck = false
    @State private var showingAICompleter = false
    @State private var showingAIStrategy = false
    @State private var showingShareSheet = false
    @State private var showingShareImage = false
    @State private var pendingImageShare = false
    @State private var showingOpeningHand = false
    @State private var showingRename = false
    @State private var renameText = ""
    @State private var shareCode = ""

    private var gridHelper: AdaptiveGridHelper {
        AdaptiveGridHelper(horizontalSizeClass: horizontalSizeClass)
    }

    var statistics: DeckStatistics {
        deckManager.calculateStatistics(for: deck, collectionManager: collectionManager)
    }

    var validation: DeckValidation {
        deckManager.validateDeck(deck)
    }

    private var deckCardCount: Int {
        (deck.cards ?? []).reduce(0) { $0 + $1.quantity }
    }

    /// Snapshots the deck into the value type the share template consumes, featuring the
    /// highest-impact cards (rarest, then most expensive) first.
    private func makeDeckShareData() -> DeckShareData {
        let headline = (deck.cards ?? [])
            .sorted { lhs, rhs in
                if lhs.cardRarity.sortOrder != rhs.cardRarity.sortOrder {
                    return lhs.cardRarity.sortOrder > rhs.cardRarity.sortOrder
                }
                return lhs.cost > rhs.cost
            }
            .prefix(4)
            .map { DeckShareData.HeadlineCard(id: $0.cardId, name: $0.name, rarity: $0.cardRarity) }

        return DeckShareData(
            name: deck.name,
            formatName: deck.deckFormat.rawValue,
            totalCards: deck.totalCards,
            inkColors: deck.deckInkColors,
            costDistribution: statistics.costDistribution,
            headlineCards: Array(headline)
        )
    }

    /// Resolves artwork URLs for just the headline cards, keyed by card id for preloading.
    private func deckHeadlineImageURLs(for data: DeckShareData) -> [String: URL] {
        let cardsById = Dictionary(
            (deck.cards ?? []).map { ($0.cardId, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var urls: [String: URL] = [:]
        for headline in data.headlineCards {
            if let card = cardsById[headline.id], let url = card.bestImageUrl() {
                urls[headline.id] = url
            }
        }
        return urls
    }

    var body: some View {
        VStack(spacing: 0) {
            // Live summary bar
            DeckSummaryBar(
                count: deckCardCount,
                inkColors: deck.deckInkColors,
                costDistribution: statistics.costDistribution,
                isValid: validation.isValid,
                hasCards: deckCardCount > 0,
                coconutLeader: deck.coconutLeaderInfo,
                onTap: { withAnimation { mode = .deck } }
            )

            let deckBox = storageManager.deckBox(for: deck.id)
            let progress = deckBox.map { storageManager.deckProgress(deck, in: $0) }
            DeckBuildStatusBar(
                box: deckBox,
                inBox: progress?.inBox ?? 0,
                total: progress?.total ?? deckCardCount,
                onBuild: { showingBuild = true }
            )

            GeometryReader { geometry in
                let showsBothPanes = geometry.size.width >= 900 && !dynamicTypeSize.isAccessibilitySize

                VStack(spacing: 0) {
                    if !showsBothPanes {
                        // Compact windows keep the mode toggle; wide windows show both workspaces.
                        Picker("View", selection: $mode.animation()) {
                            Text("Add Cards").tag(WorkspaceMode.add)
                            Text("Deck (\(deckCardCount))").tag(WorkspaceMode.deck)
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.2))
                    }

                    HStack(spacing: 0) {
                        if showsBothPanes || mode == .add {
                            BuilderBrowser(deck: deck, gridHelper: gridHelper)
                                .environment(deckManager)
                                .environment(collectionManager)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        if showsBothPanes {
                            Divider().overlay(Color.lorcanaGold.opacity(0.25))
                        }
                        if showsBothPanes || mode == .deck {
                            DeckOverview(deck: deck)
                                .environment(deckManager)
                                .environment(collectionManager)
                                .frame(width: showsBothPanes ? min(420, geometry.size.width * 0.4) : nil)
                                .frame(maxWidth: showsBothPanes ? nil : .infinity, maxHeight: .infinity)
                        }
                    }
                }
            }
        }
        .background(LorcanaBackground())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Button(action: { renameText = deck.name; showingRename = true }) {
                    HStack(spacing: 6) {
                        Text(deck.name)
                            .font(.headline)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .minimumScaleFactor(0.7)
                        Image(systemName: "pencil")
                            .font(.caption)
                            .foregroundStyle(.lorcanaGold)
                    }
                    .frame(maxWidth: 220)
                }
                .accessibilityLabel("Deck name \(deck.name). Tap to rename.")
            }

            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button(action: { showingAICompleter = true }) {
                        Label("AI Complete Deck", systemImage: "sparkles")
                    }
                    Button(action: { showingAIStrategy = true }) {
                        Label("AI Strategy Guide", systemImage: "brain.head.profile")
                    }
                    Button(action: { showingEditDeck = true }) {
                        Label("Edit Deck Info", systemImage: "pencil")
                    }
                    Button(action: { showingExport = true }) {
                        Label("Export Deck List", systemImage: "square.and.arrow.up")
                    }
                    Button(action: {
                        if let code = deckManager.generateShareCode(for: deck) {
                            shareCode = code
                            showingShareSheet = true
                        }
                    }) {
                        Label("Share Deck", systemImage: "paperplane")
                    }
                    Button(action: { showingOpeningHand = true }) {
                        Label("Draw Opening Hand", systemImage: "hand.draw")
                    }
                    Button(action: {
                        _ = deckManager.duplicateDeck(deck)
                    }) {
                        Label("Duplicate Deck", systemImage: "doc.on.doc")
                    }

                    Divider()

                    if storageManager.isBuilt(deck) {
                        Button(action: { showingBuild = true }) {
                            Label("Pull Cards", systemImage: "tray.and.arrow.down")
                        }
                        Button(action: { showingTakeApart = true }) {
                            Label("Take Deck Apart", systemImage: "rectangle.stack.badge.minus")
                        }
                    } else {
                        Button(action: { showingBuild = true }) {
                            Label("Build This Deck", systemImage: "shippingbox")
                        }
                        .disabled(deckCardCount == 0)
                    }

                    Divider()

                    Button(role: .destructive, action: { showingDeleteConfirm = true }) {
                        Label("Delete Deck", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(.lorcanaGold)
                }
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .task {
            // Filming rig: fill the deck in on screen, a card at a time.
            guard ScreenshotRig.playsDeckBuild, deck.name == ScreenshotRig.demoBuildDeckName,
                  (deck.cards ?? []).isEmpty else { return }
            try? await Task.sleep(for: .seconds(1.5))
            withAnimation(.snappy) { mode = .deck }
            try? await Task.sleep(for: .seconds(0.6))
            let entries = ScreenshotRig.buildDeckCards()
            print("IWK-RIG: building deck from \(entries.count) cards")
            for entry in entries {
                withAnimation(.snappy) {
                    deckManager.addCard(entry.card, to: deck, quantity: entry.copies)
                }
                try? await Task.sleep(for: .milliseconds(450))
            }
        }
        #endif
        .onDisappear {
            // Only auto-detect inks when the user didn't choose them at creation
            if deck.deckInkColors.isEmpty {
                deckManager.updateDeckColorsFromCards(deck)
            }
        }
        .sheet(isPresented: $showingAICompleter) {
            AIDeckCompleterView(deck: deck)
                .environment(deckManager)
                .environment(collectionManager)
        }
        .sheet(isPresented: $showingAIStrategy) {
            AIDeckStrategyView(deck: deck)
        }
        .sheet(isPresented: $showingExport) {
            ExportDeckView(
                standardText: deckManager.exportCommunityDeckList(deck),
                detailedText: deckManager.exportDeckList(deck),
                deckName: deck.name
            )
        }
        .sheet(isPresented: $showingShareSheet, onDismiss: {
            // Presenting the image flow from inside the share sheet would stack sheets;
            // instead it flags the hand-off and we present once this sheet is fully gone.
            if pendingImageShare {
                pendingImageShare = false
                showingShareImage = true
            }
        }) {
            if let shareURL = AppLinks.deckShareLink(code: shareCode) {
                DeckShareSheet(
                    deckName: deck.name,
                    shareURL: shareURL,
                    deckListText: deckManager.exportCommunityDeckList(deck),
                    onShareImage: { pendingImageShare = true }
                )
            }
        }
        .sheet(isPresented: $showingShareImage) {
            let data = makeDeckShareData()
            ShareCardPresenter(
                analyticsType: "deck",
                qrPayload: AppLinks.deckQRPayload(code: deckManager.generateShareCode(for: deck) ?? ""),
                fileName: "InkwellKeeper-\(deck.name)",
                preloadURLs: deckHeadlineImageURLs(for: data)
            ) { images in
                DeckShareCardView(deck: data, images: images)
            }
        }
        .sheet(isPresented: $showingEditDeck) {
            EditDeckView(deck: deck)
                .environment(deckManager)
        }
        .sheet(isPresented: $showingOpeningHand) {
            OpeningHandView(deck: deck)
        }
        .sheet(isPresented: $showingBuild) {
            BuildDeckSheet(deck: deck)
        }
        .confirmationDialog("Take \(deck.name) apart?", isPresented: $showingTakeApart, titleVisibility: .visible) {
            Button("Put Cards Back Where They Came From") { takeApart(returnToOrigins: true) }
            Button("Move All to Unsorted") { takeApart(returnToOrigins: false) }
        } message: {
            Text("The deck stays as an idea. Cards go back to their binder pockets and boxes when there's room; the rest go to Unsorted.")
        }
        .alert("Rename Deck", isPresented: $showingRename) {
            TextField("Deck name", text: $renameText)
            Button("Save") {
                let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    deck.name = trimmed
                    deck.lastModified = Date()
                }
            }
            Button("Cancel", role: .cancel) { }
        }
        .alert("Delete Deck?", isPresented: $showingDeleteConfirm) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                // A built deck's cards stay in its box, which just stops holding a deck.
                storageManager.unlinkDeck(deck.id)
                deckManager.deleteDeck(deck)
                dismiss()
            }
        } message: {
            if storageManager.isBuilt(deck) {
                Text("Are you sure you want to delete \"\(deck.name)\"? Its cards stay in the deck box. This action cannot be undone.")
            } else {
                Text("Are you sure you want to delete \"\(deck.name)\"? This action cannot be undone.")
            }
        }
    }

    private func takeApart(returnToOrigins: Bool) {
        guard let box = storageManager.deckBox(for: deck.id) else { return }
        withAnimation(.snappy) {
            storageManager.takeApart(box, returnToOrigins: returnToOrigins)
        }
        Analytics.send(.deckTakenApart(returnedToOrigins: returnToOrigins))
    }

}

// MARK: - Builder Browser (search + filters + card grid with inline add)
/// Owns its own search/filter state and the card list so that typing or filtering only re-renders
/// the browser — not the parent workspace, which recomputes deck statistics/validation on each pass.
struct BuilderBrowser: View {
    let deck: Deck
    let gridHelper: AdaptiveGridHelper
    @Environment(DeckManager.self) var deckManager
    @Environment(CollectionManager.self) var collectionManager
    private let dataManager = SetsDataManager.shared

    @State private var searchText = ""
    @State private var showOwnedOnly = false
    @State private var selectedInkColor: InkColor?
    @State private var selectedCost: Int?
    @State private var availableCards: [LorcanaCard] = []

    var filteredCards: [LorcanaCard] {
        var cards = availableCards

        // The catalog only has a single "Normal" row per card — split in a synthetic Foil row
        // wherever the player owns a foil copy, so it's selectable (and shows up under "Owned
        // Only") independently of whether they also own the Normal printing.
        cards = cards.flatMap { card -> [LorcanaCard] in
            guard card.variant == .normal,
                  collectionManager.isCardCollectedByName(card.name, setName: card.setName, variant: .foil) else {
                return [card]
            }
            return [card, card.withVariant(.foil)]
        }

        // Filter by deck ink colors FIRST (most restrictive). Dual-ink cards show when the
        // deck plays both of their inks.
        if !deck.deckInkColors.isEmpty {
            let deckInks = Set(deck.deckInkColors)
            cards = cards.filter { CardInks.fits($0.inkColor, deckInks: deckInks) }
        }

        // Filter by search text
        if !searchText.isEmpty {
            cards = cards.filter { card in
                card.name.localizedCaseInsensitiveContains(searchText) ||
                card.type.localizedCaseInsensitiveContains(searchText)
            }
        }

        // Filter by owned/all. Rows are already split by variant above, so each row's own
        // variant is the one to check — a Foil row only exists here when it's owned.
        if showOwnedOnly {
            cards = cards.filter { card in
                if collectionManager.isCardCollected(card.id) {
                    return true
                }
                return collectionManager.isCardCollectedByName(
                    card.name,
                    setName: card.setName,
                    variant: card.variant
                )
            }
        }

        // Filter by ink color (manual selection)
        if let inkColor = selectedInkColor {
            cards = cards.filter { CardInks.matches($0.inkColor, ink: inkColor) }
        }

        // Filter by cost
        if let cost = selectedCost {
            cards = cards.filter { $0.cost == cost }
        }

        return cards.sorted { $0.name < $1.name }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Search bar
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.gray)

                TextField("Search cards...", text: $searchText)
                    .foregroundStyle(.white)
                    .autocorrectionDisabled()

                if !searchText.isEmpty {
                    Button(action: { searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.gray)
                    }
                    .accessibilityLabel("Clear search")
                }
            }
            .padding()
            .background(Color.lorcanaDark.opacity(0.6))

            // Owned/All toggle
            HStack {
                Text("Show:")
                    .font(.caption)
                    .foregroundStyle(.gray)

                Button(action: { showOwnedOnly = false }) {
                    Text("All Cards")
                        .font(.subheadline)
                        .fontWeight(showOwnedOnly ? .regular : .bold)
                        .foregroundStyle(showOwnedOnly ? .gray : .lorcanaGold)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(showOwnedOnly ? Color.clear : Color.lorcanaGold.opacity(0.2))
                        )
                }
                .accessibilityAddTraits(showOwnedOnly ? [] : .isSelected)

                Button(action: { showOwnedOnly = true }) {
                    Text("Owned Only")
                        .font(.subheadline)
                        .fontWeight(showOwnedOnly ? .bold : .regular)
                        .foregroundStyle(showOwnedOnly ? .lorcanaGold : .gray)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(showOwnedOnly ? Color.lorcanaGold.opacity(0.2) : Color.clear)
                        )
                }
                .accessibilityAddTraits(showOwnedOnly ? .isSelected : [])

                Spacer()
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color.black.opacity(0.2))

            // Filters
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    Menu {
                        Button("All Colors") { selectedInkColor = nil }
                        Divider()
                        ForEach(deck.deckInkColors.isEmpty ? InkColor.allCases : deck.deckInkColors, id: \.self) { color in
                            Button(action: {
                                selectedInkColor = (selectedInkColor == color) ? nil : color
                            }) {
                                HStack {
                                    Circle()
                                        .fill(color.color)
                                        .frame(width: 12, height: 12)
                                    Text(color.rawValue)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            if let color = selectedInkColor {
                                Circle()
                                    .fill(color.color)
                                    .frame(width: 12, height: 12)
                                Text(color.rawValue)
                            } else {
                                Image(systemName: "paintpalette")
                                Text("Color")
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(selectedInkColor != nil ? Color.lorcanaGold.opacity(0.2) : Color.lorcanaDark.opacity(0.6))
                        )
                    }

                    Menu {
                        Button("All Costs") { selectedCost = nil }
                        Divider()
                        ForEach(0..<10) { cost in
                            Button("\(cost)") {
                                selectedCost = (selectedCost == cost) ? nil : cost
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "circle.hexagongrid")
                            Text(selectedCost != nil ? "\(selectedCost!)" : "Cost")
                        }
                        .font(.caption)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(selectedCost != nil ? Color.lorcanaGold.opacity(0.2) : Color.lorcanaDark.opacity(0.6))
                        )
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .background(Color.black.opacity(0.3))

            // Results count
            HStack {
                Text("\(filteredCards.count) cards")
                    .font(.caption)
                    .foregroundStyle(.gray)
                Spacer()
            }
            .padding(.horizontal)
            .padding(.vertical, 4)

            // Cards grid
            if filteredCards.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "magnifyingglass")
                        .font(.largeTitle)
                        .foregroundStyle(.gray)
                    Text("No cards found")
                        .foregroundStyle(.gray)
                    if showOwnedOnly {
                        Text("Try showing all cards")
                            .font(.caption)
                            .foregroundStyle(.gray)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let deckCardsByCardId = deckCardLookup
                let deckQuantityByName = deckQuantityByName
                ScrollView {
                    LazyVGrid(columns: gridHelper.deckGridColumns(), spacing: gridHelper.gridSpacing) {
                        ForEach(filteredCards) { card in
                            BuilderCardView(
                                card: card,
                                deck: deck,
                                inDeck: deckCardsByCardId[card.id],
                                totalInDeckForName: deckQuantityByName[card.name] ?? 0,
                                ownedQuantity: showOwnedOnly ? ownedQuantity(for: card) : nil
                            )
                            .environment(deckManager)
                        }
                    }
                    .padding(gridHelper.viewPadding)
                }
            }
        }
        .onAppear { loadAllCards() }
        .onChange(of: dataManager.isDataLoaded) { _, isLoaded in
            if isLoaded { loadAllCards() }
        }
    }

    /// cardId → DeckCard, built once per render so each grid cell is an O(1) lookup
    /// instead of an O(deck size) scan.
    private var deckCardLookup: [String: DeckCard] {
        Dictionary((deck.cards ?? []).map { ($0.cardId, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Owned quantity for this exact row's variant — used to cap adding while "Owned Only" is on,
    /// so the picker never lets you add more copies of a printing than you actually have.
    private func ownedQuantity(for card: LorcanaCard) -> Int {
        let byId = collectionManager.getCollectedQuantity(for: card.id)
        if byId > 0 {
            return byId
        }
        return collectionManager.getCollectedQuantityByName(card.name, setName: card.setName, variant: card.variant)
    }

    /// Card name → total quantity in the deck across all of that name's variants (Normal, Foil, ...).
    /// The copy limit applies per name, not per variant row, so this is what each row's "at max"
    /// check needs — a Foil row must count copies already added as Normal, and vice versa.
    private var deckQuantityByName: [String: Int] {
        var totals: [String: Int] = [:]
        for deckCard in deck.cards ?? [] {
            totals[deckCard.name, default: 0] += deckCard.quantity
        }
        return totals
    }

    private func loadAllCards() {
        guard dataManager.isDataLoaded else {
            availableCards = []
            return
        }

        var allCards: [LorcanaCard] = []
        for set in dataManager.sets {
            allCards.append(contentsOf: dataManager.getCardsForSet(set.name))
        }

        // Unreleased sets stay out of the builder grid while their spoilers are shielded.
        availableCards = SpoilerSettings.shared.visibleCards(allCards).map { dataManager.getCardWithCachedPrice($0) }
    }
}

// MARK: - Builder Card View
struct BuilderCardView: View {
    let card: LorcanaCard
    let deck: Deck
    let inDeck: DeckCard?
    /// Copies of this card name already in the deck across every variant — a Foil row must
    /// respect copies already added as Normal (and vice versa), since the limit is per name.
    let totalInDeckForName: Int
    /// How many of this exact printing the player owns, or nil when "Owned Only" isn't active
    /// (in which case ownership doesn't cap adding — only the format's copy limit does).
    let ownedQuantity: Int?
    @Environment(DeckManager.self) var deckManager

    var quantityInDeck: Int {
        inDeck?.quantity ?? 0
    }

    private var maxCopies: Int { deck.maxCopies(ofCardNamed: card.name) }
    private var atOwnedCap: Bool {
        guard let ownedQuantity else { return false }
        return quantityInDeck >= ownedQuantity
    }
    private var atMax: Bool { totalInDeckForName >= maxCopies || atOwnedCap }

    private func addOne() {
        guard !atMax else { return }
        deckManager.addCard(card, to: deck, quantity: 1)
    }

    private func removeOne() {
        guard let inDeck else { return }
        if quantityInDeck <= 1 {
            deckManager.removeCard(inDeck, from: deck)
        } else {
            deckManager.updateCardQuantity(inDeck, in: deck, quantity: quantityInDeck - 1)
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            // Tap the image to add one copy
            Button(action: addOne) {
                ZStack {
                    AsyncImage(url: card.bestImageUrl()) { image in
                        image
                            .resizable()
                            .scaledToFit()
                    } placeholder: {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.gray.opacity(0.3))
                            .aspectRatio(0.7, contentMode: .fit)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(quantityInDeck > 0 ? Color.lorcanaGold : card.rarity.color,
                                    lineWidth: quantityInDeck > 0 ? 2 : 1)
                    )

                    // In-deck quantity badge
                    if quantityInDeck > 0 {
                        VStack {
                            HStack {
                                Spacer()
                                ZStack {
                                    Circle()
                                        .fill(Color.lorcanaGold)
                                        .frame(width: 28, height: 28)
                                    Text("\(quantityInDeck)")
                                        .font(.caption)
                                        .bold()
                                        .foregroundStyle(.lorcanaDark)
                                }
                            }
                            Spacer()
                        }
                        .padding(4)
                    }

                    // Foil badge — distinguishes this row from the Normal printing of the same name
                    if card.variant == .foil {
                        VStack {
                            Spacer()
                            HStack {
                                Label("Foil", systemImage: "sparkles")
                                    .font(.caption2)
                                    .bold()
                                    .foregroundStyle(.lorcanaDark)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(Color.lorcanaGold))
                                Spacer()
                            }
                        }
                        .padding(4)
                    }
                }
                .opacity(atMax ? 0.55 : 1.0)
            }
            .buttonStyle(.plain)
            .disabled(atMax)
            .accessibilityLabel(card.variant == .foil ? "\(card.name), Foil" : card.name)
            .accessibilityValue(quantityInDeck > 0 ? "\(quantityInDeck) in deck" : "Not in deck")
            .accessibilityHint(atOwnedCap ? "You don't own any more copies" : (atMax ? "At maximum copies" : "Add one copy"))

            Text(card.name)
                .font(.caption2)
                .foregroundStyle(.white)
                .lineLimit(2)
                .multilineTextAlignment(.center)

            // Inline stepper appears once the card is in the deck
            if quantityInDeck > 0 {
                HStack(spacing: 14) {
                    Button(action: removeOne) {
                        Image(systemName: "minus.circle.fill")
                            .foregroundStyle(.red)
                    }
                    .accessibilityLabel("Remove one \(card.name)")

                    Text("\(quantityInDeck)")
                        .font(.subheadline)
                        .bold()
                        .foregroundStyle(.white)
                        .frame(minWidth: 20)

                    Button(action: addOne) {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(atMax ? .gray : .green)
                    }
                    .disabled(atMax)
                    .accessibilityLabel("Add one \(card.name)")
                }
                .font(.title3)
            }
        }
        .sensoryFeedback(.impact, trigger: quantityInDeck)
    }
}

// MARK: - Import Deck View
struct ImportDeckView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(DeckManager.self) var deckManager
    @State private var pastedText = ""
    @State private var deckName = ""
    @State private var importError = false
    @State private var importSuccess = false
    @State private var importedDeckName = ""
    @State private var unmatchedSummary = ""

    /// Share codes and deck links are self-describing; anything else is treated as a text deck list.
    private var isShareCode: Bool {
        DeckManager.extractShareCode(from: pastedText) != nil
    }

    private var isTextList: Bool {
        !pastedText.isEmpty && !isShareCode
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                VStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.down.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(.lorcanaGold)

                    Text("Import a Deck")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)

                    Text("Paste a deck link or share code from Ink Well Keeper, or a text deck list from Dreamborn or anywhere else — one card per line, like \"4 Elsa - Snow Queen\".")
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                }
                .padding(.top)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Deck Link, Code, or Card List")
                        .font(.caption)
                        .foregroundStyle(.gray)

                    TextEditor(text: $pastedText)
                        .font(.system(.caption2, design: .monospaced))
                        .frame(minHeight: 120)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.lorcanaDark.opacity(0.8))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.lorcanaGold.opacity(0.3), lineWidth: 1)
                                )
                        )
                }

                if isTextList {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Deck Name")
                            .font(.caption)
                            .foregroundStyle(.gray)

                        TextField("Imported Deck", text: $deckName)
                            .textFieldStyle(.plain)
                            .foregroundStyle(.white)
                            .padding()
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.lorcanaDark.opacity(0.8))
                            )
                    }
                }

                if pastedText.isEmpty,
                   let clipboardString = UIPasteboard.general.string,
                   DeckManager.extractShareCode(from: clipboardString) != nil
                       || DeckListTextCodec.looksLikeDeckList(clipboardString) {
                    Button(action: {
                        pastedText = clipboardString
                    }) {
                        Label("Paste from Clipboard", systemImage: "doc.on.clipboard")
                            .font(.subheadline)
                            .foregroundStyle(.lorcanaGold)
                    }
                }

                Button(action: importDeck) {
                    Text("Import Deck")
                        .fontWeight(.semibold)
                        .foregroundStyle(.lorcanaDark)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(pastedText.isEmpty ? Color.gray : Color.lorcanaGold)
                        .clipShape(.rect(cornerRadius: 10))
                }
                .disabled(pastedText.isEmpty)

                Spacer()
            }
            .padding()
            .background(LorcanaBackground())
            .navigationTitle("Import Deck")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .alert("Import Failed", isPresented: $importError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(isShareCode
                     ? "The deck link or code is invalid. Make sure you copied the whole thing — codes start with \"IWK2:\" or \"IWK:\"."
                     : "No cards were recognized. Each line should look like \"4 Elsa - Snow Queen\".")
            }
            .alert("Deck Imported!", isPresented: $importSuccess) {
                Button("OK") {
                    dismiss()
                }
            } message: {
                Text(unmatchedSummary.isEmpty
                     ? "\"\(importedDeckName)\" has been added to your decks."
                     : "\"\(importedDeckName)\" has been added to your decks.\n\nCouldn't find:\n\(unmatchedSummary)")
            }
        }
    }

    private func importDeck() {
        if isShareCode {
            if let deck = deckManager.importDeck(from: pastedText) {
                importedDeckName = deck.name
                unmatchedSummary = ""
                importSuccess = true
            } else {
                importError = true
            }
            return
        }

        let name = deckName.trimmingCharacters(in: .whitespaces)
        if let result = deckManager.importDeck(fromText: pastedText, name: name.isEmpty ? "Imported Deck" : name) {
            importedDeckName = result.deck.name
            unmatchedSummary = Self.summarizeUnmatched(result.unmatched)
            importSuccess = true
        } else {
            importError = true
        }
    }

    /// Caps the unmatched-lines list so the alert stays readable for badly mangled pastes.
    private static func summarizeUnmatched(_ unmatched: [DeckListTextCodec.UnmatchedLine]) -> String {
        guard !unmatched.isEmpty else { return "" }
        let shown = unmatched.prefix(6).map { "• \($0.text)" }
        let remainder = unmatched.count - shown.count
        return shown.joined(separator: "\n") + (remainder > 0 ? "\n…and \(remainder) more" : "")
    }
}
