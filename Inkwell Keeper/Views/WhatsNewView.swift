//
//  WhatsNewView.swift
//  Inkwell Keeper
//
//  View to display changelog and new features
//

import SwiftUI

struct WhatsNewView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var currentVersion: String = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    headerSection

                    // Version history
                    ForEach(changelogEntries, id: \.version) { entry in
                        changelogSection(for: entry)
                    }
                }
            }
            .background(LorcanaBackground())
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            currentVersion = WhatsNewManager.shared.currentVersion
            WhatsNewManager.shared.markVersionAsSeen()
        }
    }

    // MARK: - View Components

    private var headerSection: some View {
        VStack(spacing: 16) {
            Image(systemName: "sparkles")
                .font(.system(size: 60))
                .foregroundStyle(.lorcanaGold)

            Text("What's New in Ink Well Keeper")
                .font(.title)
                .fontWeight(.bold)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            Text("Version \(currentVersion)")
                .font(.subheadline)
                .foregroundStyle(.gray)
        }
        .padding()
        .frame(maxWidth: .infinity)

    }

    private func changelogSection(for entry: ChangelogEntry) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            // Version header
            HStack {
                Text("Version \(entry.version)")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)

                if entry.version == currentVersion {
                    Text("LATEST")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(.lorcanaGold)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color.lorcanaGold.opacity(0.2))
                        )
                }

                Spacer()
            }

            Text(entry.date)
                .font(.subheadline)
                .foregroundStyle(.gray)

            // Features
            if !entry.features.isEmpty {
                featureGroup(title: "✨ New Features", items: entry.features, color: .green)
            }

            // Improvements
            if !entry.improvements.isEmpty {
                featureGroup(title: "🔧 Improvements", items: entry.improvements, color: .blue)
            }

            // Bug Fixes
            if !entry.bugFixes.isEmpty {
                featureGroup(title: "🐛 Bug Fixes", items: entry.bugFixes, color: .orange)
            }

            // In Progress
            if !entry.inProgress.isEmpty {
                featureGroup(title: "🚧 In Progress", items: entry.inProgress, color: .yellow)
            }
        }
        .padding()
    }

    private func featureGroup(title: String, items: [String], color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(color)
                .padding(.top, 8)

            ForEach(items, id: \.self) { item in
                HStack(alignment: .top, spacing: 8) {
                    Text("•")
                        .foregroundStyle(color)
                        .fontWeight(.bold)

                    Text(item)
                        .font(.body)
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

// MARK: - Changelog Data

struct ChangelogEntry {
    let version: String
    let date: String
    let features: [String]
    let improvements: [String]
    let bugFixes: [String]
    let inProgress: [String]
}

// Add new versions at the top of this array
private let changelogEntries: [ChangelogEntry] = [
    ChangelogEntry(
        version: "3.6.2",
        date: "January 2027",
        features: [
            "Choose the pocket where bulk adds and auto-fill start in a binder",
            "Keep pockets empty on purpose: bulk adds and auto-fill skip them",
            "Auto-fill with just one of each card, foils first if you like",
            "Auto-fill can leave empty pockets for the cards you're missing, and each one goes to its own pocket when you add it"
        ],
        improvements: [
            "Settings now shows how many unique cards you own",
            "Stats opens faster by reusing recent price history"
        ],
        bugFixes: [
            "Total cards and total value in Settings, and the value in the Collection menu, now count every copy you own"
        ],
        inProgress: []
    ),
    ChangelogEntry(
        version: "3.6.1",
        date: "December 2026",
        features: [
            "One-tap price alerts: tap −10% next to any card's price to hear when it gets cheaper, no setup needed",
            "New promo cards from Promo Set PD1",
            "Promo Set RPH: the 7 Hyperia City launch promos",
            "Into the Inkdark, Cosmic Quest, and EPCOT Festival of the Arts 2027 now appear in Sets as Coming Soon",
            "Filter your Collection, Wishlist and card search by franchise, set and rarity",
            "Add a whole franchise to your Wishlist at once: tap + and choose Add a Franchise"
        ],
        improvements: [
            "The \"Want to know when it gets cheaper?\" offer now shows up less often, and only for cards worth watching"
        ],
        bugFixes: [
            "Dual-ink cards now show up when building a deck, and in Collection and Wishlist ink filters",
            "The Songs filter now finds songs, and there's a new Locations filter",
            "Price alert charts on high-value cards no longer cut off the target price or dates"
        ],
        inProgress: []
    ),
    ChangelogEntry(
        version: "3.6.0",
        date: "November 2026",
        features: [
            "Price alerts: tap the bell on any card to hear when it drops to a price you'd buy at or rises to one you'd sell at. Set your target with quick picks or by dragging it across the price chart",
            "Pro: get a heads-up when cards you own make a big move, plus a Sunday summary of how your collection's value changed that week",
            "All-new foil: a rainbow sheen, highlight, and glitter that catch the light as you tilt your phone, however you're holding it",
            "Stack several copies in one binder pocket, like three normals and a foil, and set how many of each are in it",
            "Price and collection value charts: zoom from 1 week to all time, drag across the line to see any day's value, and spot the high and low at a glance",
            "Illumineer's Quest: Deep Trouble, Palace Heist, and The Great Hunny Rescue are here to collect"
        ],
        improvements: [
            "Charts now show where the value started and say what happened, like when it peaked and how far it's moved since",
            "Smoother, more battery-friendly card effects"
        ],
        bugFixes: [
            "The owned count when adding Enchanted, Epic, Iconic, and Promo cards now only counts that printing",
            "Opening a card from a shared link no longer closes the app"
        ],
        inProgress: []
    ),
    ChangelogEntry(
        version: "3.5.1",
        date: "October 2026",
        features: [
            "Hyperia City is complete: all 18 Epics and 18 Enchanteds are in, ready to scan and collect on release day"
        ],
        improvements: [
            "Corrected card text on a couple of Hyperia City cards"
        ],
        bugFixes: [],
        inProgress: ["Price alerts"]
    ),
    ChangelogEntry(
        version: "3.5.0",
        date: "October 2026",
        features: [
            "Storage is here! Track where every card lives — binders, troves, deck boxes, storage boxes, and bulk bins — right from the Collection tab",
            "Binders you flip through page by page, with 4, 9, or 12-pocket pages, single or double-sided, and drag-to-rearrange",
            "Set checklist binders show the cards you're still missing in their numbered pockets, with an optional master set layout for foils (Pro)",
            "Bookshelf: every binder and box on a wooden bookcase — tap one to pull it off the shelf and open it",
            "Share My Bookshelf as an image",
            "Build a deck into a deck box: a pull list shows where each card is, and taking it apart puts every card back in its pocket",
            "Select several cards and move them to another binder, box, or back to Unsorted in one go",
            "Scan new cards straight into a binder or box (Pro)",
            "Starlight and Holofoil cover finishes, plus unlimited binders and boxes (Pro)"
        ],
        improvements: [
            "Card details now show exactly where every copy is stored",
            "Decks are now ideas until you build them, so a deck no longer holds on to your cards — build it into a deck box when you're ready",
            "Export has a new Location column, and JSON backups now include your binders and boxes",
            "Use any JSON backup from Inkwell Keeper to restore your collection, binders, and boxes from Import"
        ],
        bugFixes: [
            "JSON backups can now actually be restored — Import didn't recognize them before",
            "Fixed the Filters button squishing onto two lines on smaller iPhones"
        ],
        inProgress: ["Price alerts"]
    ),
    ChangelogEntry(
        version: "3.4.1",
        date: "September 2026",
        features: [
            "AI decks now follow your format's rules: 60 cards, max 4 copies (reprints included), only your inks and legal sets, with a banner showing the result (Pro)",
            "Rate AI decks, completions, swaps, and strategy guides, then try again using your feedback (Pro)",
            "Save share cards straight to Photos, or copy them to paste into Discord",
            "Hyperia City cards slowly coming in, hidden by default to avoid spoilers"
        ],
        improvements: [
            "Dual-ink cards now appear in AI decks that play both of their inks",
            "AI decks have more inkable cards and a better cost curve",
            "Core Constructed updated for the current rotation (Fabled through Attack of the Vine!)"
        ],
        bugFixes: [
            "Older printings of cards reprinted in a legal set are no longer marked illegal in Core decks",
            "Improve Deck no longer shows an unused \"Add to Deck\" button"
        ],
        inProgress: ["Price alerts", "Storage tracking: Binders, Troves, Bins, etc"]
    ),
    ChangelogEntry(
        version: "3.4.0",
        date: "September 2026",
        features: [
            "Collection Value: track what your collection is worth over time",
            "Biggest Movers: see which of your cards gained and lost the most each week",
            "Highs & Lows: spot cards at the top or bottom of their price range",
            "Foil Premium: compare what your foils are worth against everything else",
            "Cost vs Value: record what you paid and track your gain or loss",
            "Trade Calculator: value both sides of a trade, scan cards straight in, and share the result"
        ],
        improvements: [
            "Stats is now a main tab, one tap from anywhere",
            "Export now includes purchase price, total value, and gain/loss",
            "Clearer, more readable share cards"
        ],
        bugFixes: [
            "Fixed card prices that were being matched to the wrong card",
            "Fixed the subscription options being hidden behind the tab bar"
        ],
        inProgress: ["Price alerts", "Storage tracking: Binders, Troves, Bins, etc"]
    ),
    ChangelogEntry(version: "3.3.4", date: "September 2026", features: [], improvements: ["Significant improvements for iPad users"], bugFixes: [], inProgress: ["Better AI Features", "Storage tracking: Binders, Troves, Bins, etc"]),
    ChangelogEntry(version: "3.3.3", date: "September 2026", features: ["Added the ability to add foil cards to decks instead of just regular cards"], improvements: [], bugFixes: [], inProgress: ["Better AI Deck Building"]),
    ChangelogEntry(version: "3.3.2", date: "August 2026", features: ["Added filter based off card price"], improvements: ["Improved Scanning"], bugFixes: [], inProgress: []),
    ChangelogEntry(
        version: "3.3.1",
        date: "August 2026",
        features: [
            "Pre-release promos added — the new PD1 promo series (Attack of the Vine pre-release and event cards) is in the card database with images, plus Buzz Lightyear - Space Ranger in Promo Set 3"
        ],
        improvements: [
            "Promo cards now show real market prices — Promo Sets 1–3, PD1, D23, Challenge, and event promos"
        ],
        bugFixes: [
            "Fixed the Rules Assistant answering every question with an error"
        ],
        inProgress: []),
    ChangelogEntry(
        version: "3.3.0",
        date: "August 2026",
        features: [
            "Format Coconut is here! Build singleton decks around any of the 18 beta leaders — with official leader card art, deck validation, and leaders that travel in shared deck links",
            "Coconut games in the Lore Counter — pick your leader per player, play to 25 lore, and tap your leader anytime to re-read its ability",
            "Draw Opening Hand — deal a sample 7 from any deck, set cards aside for the alteration, and feel your curve before you sleeve up",
            "AI deck improvements — full decks now get suggested swaps (cut this, add that) you can toggle and apply with one tap (Pro)"
        ],
        improvements: [
            "AI upgraded to newer models that know the modern Lorcana card pool — smarter deck suggestions and rulings",
            "The AI Rules Assistant knows Format Coconut's rules",
            "Deck AI is faster and more reliable — no more freeze when results arrive, and clear error messages with retry when something goes wrong",
            "Text deck lists now carry your Coconut leader, and pasting one back recreates the deck"
        ],
        bugFixes: [
            "Coconut games no longer celebrate a win at 20 lore — the target is correctly 25",
            "Opening the AI Strategy Guide no longer clears your deck builder results"
        ],
        inProgress: []),
    ChangelogEntry(
        version: "3.2.0",
        date: "August 2026",
        features: [
            "Share decks as links — friends open them right in the app, or view the full deck in any web browser, no app needed",
            "Import decks by pasting a deck list from Dreamborn, Discord, or anywhere (\"4 Elsa - Snow Queen\" style) — and export yours the same way",
            "Ask About This Card on every card — instant AI answers on rulings, interactions, and strategy (Pro)",
            "Free Keyword Glossary — every Lorcana keyword explained, works offline, in the Rules tab",
            "Share AI rulings as images — settle rules debates in your group chat",
            "Attach cards to rules questions straight from your collection, and tap any card in the chat to view it full size",
            "Price trend charts now have a beautiful share card"
        ],
        improvements: [
            "Rules Assistant fully updated to the July 2026 Comprehensive Rules — Attack of the Vine keywords, all six Shift variants, dual-ink cards, and current formats. Rules now update automatically between app releases",
            "Redesigned rules chat — answers read like a rules reference, questions remember which cards they were about, and smart follow-up suggestions keep the conversation going",
            "One streamlined deck share menu — link, image, and text list in one place",
            "Multi-scan review adds your whole stack in one quick save",
            "AI deck builder now tells you when something goes wrong and lets you retry"
        ],
        bugFixes: [
            "Ask About This Card now works every time, not just the first",
            "Rules answers stream in smoothly without the screen jumping",
            "Long shared rulings no longer get cut off in the image",
            "Failed rules questions no longer count against your daily limit",
            "Completing an already-full deck now explains itself instead of silently failing"
        ],
        inProgress: []),
    ChangelogEntry(
        version: "3.1.0",
        date: "July 2026",
        features: [
            "Import your collection straight from the official Disney Lorcana app — just paste your backup link",
            "Collectr CSV import, plus support for LorcanaExporter files",
            "Price history charts on every card — see how values trend over time",
            "See both Market and TCGplayer Low prices for every card",
            "Filter sets by ink color, rarity, variant, and price — and sort by price or rarity",
            "Card text now shows real Lorcana symbols instead of {E} and {S} codes"
        ],
        improvements: [
            "Bulk imports now finish in seconds instead of minutes",
            "Enchanted, Epic, and Iconic printings import correctly from Dreamborn files",
            "Every set's card images are now bundled for faster, offline browsing",
            "Adding cards is clearer — quantity starts at zero and shows what you already own"
        ],
        bugFixes: [
            "Foil cards now show their real foil market price",
            "Attack of the Vine Epic, Enchanted, and Iconic rarities corrected",
            "Epic cards no longer display as Common rarity",
            "Rapid scanning now shows the correct price for each card",
            "Swipe-dismissing the scan review after adding no longer leaves cards pending",
            "Fixed cards occasionally not rendering in the collection grid until scrolled"
        ],
        inProgress: []),
    ChangelogEntry(
        version: "3.0.0",
        date: "June 2026",
        features: ["Added Set 13 Attack of the Vine!", "Added a share feature to share your pulls with your friends and community!", "Added iCloud sync so you can view your collection on all your devices."],
        improvements: [
            "Improved scanning speed and quality.", "Improved pricing accuracy", "Improved Deck view"
        ],
        bugFixes: ["bugfix with sets not showing the right cards"],
        inProgress: []),
    ChangelogEntry(
        version: "2.3.1",
        date: "June 2026",
        features: [],
        improvements: [
            "Sets View now allows you to search by card number, ex: Set 11 type 105 and it pulls up Donald Duck - Nephew Fred"
        ],
        bugFixes: ["Toolbar buttons were not showing up on iPad"],
        inProgress: ["Coming Soon: iCloud sync between devices"]),
    ChangelogEntry(
        version: "2.3.0",
        date: "May 2026",
        features: [
            "Reworked Stats tab — rarity donut, ink-color and cost-curve charts, card type breakdown, inkable ratio, top 10 most valuable cards, value by set, plus set completion and recent additions",
            "About Pricing sheet (Stats tab and Settings → Legal) explains where prices come from and why some cards may not have data"
        ],
        improvements: [
            "Pricing is now exclusively live Cardmarket data — no more estimated values when market data isn't available",
            "Cards without market data display \"—\" instead of a fabricated price",
            "Refresh Prices button added to the Stats tab",
            "Top valuable cards now show a variant badge so Normal, Foil, and Enchanted versions are easy to tell apart"
        ],
        bugFixes: [
            "Fixed Bulk Add corrupting Enchanted/Epic/Iconic/Promo cards — each card now keeps its actual variant instead of being forced to Normal",
            "Fixed Missing filter and set-completion percentage disagreeing after Bulk Add",
            "One-time repair migrates any collections affected by the previous Bulk Add bug, merging duplicate rows automatically"
        ],
        inProgress: [
            "Cardmarket pricing coverage continues to improve — report missing cards from Settings → Report an Issue"
        ]
    ),
    ChangelogEntry(
        version: "2.2.1",
        date: "May 2026",
        features: [],
        improvements: [],
        bugFixes: [
            "Fixed scanned card photos being automatically saved to the collection — photos are now only attached when you explicitly add one",
            "Fixed What's New popup reappearing on every launch when dismissed by swipe"
        ],
        inProgress: []
    ),
    ChangelogEntry(
        version: "2.2.0",
        date: "May 2026",
        features: [
            "Wilds Unknown - Added support for the new Wilds Unknown set with all 242 cards",
            "Lorcana Challenge Year 3 - Added the 14-card Lorcana Challenge Year 3 promo set"
        ],
        improvements: [
            "Updated Promo Set 1 with the Mickey Mouse - True Friend international variant",
            "Added the four new Dalmatian Puppy alternate-art variants to Into the Inklands",
            "Sets are now consistently ordered by set number across the app, with promos and special sets grouped at the end",
            "Cards within a set now always display in collector-number order"
        ],
        bugFixes: [],
        inProgress: []
    ),
    ChangelogEntry(
        version: "2.1.0",
        date: "April 2026",
        features: [
            "New Sets - Added Promo Set 3 and EPCOT Festival of the Arts cards",
            "Edit Deck Info - You can now edit deck name, format, ink colors, and archetype after creation",
            "Streamlined Import - Importing from Dreamborn now processes and adds cards in a single step with live stats",
            "Card Photos - Attach photos of your physical cards to any card in your collection"
        ],
        improvements: [
            "Major performance improvements - Scrolling, filtering, and searching are significantly faster with large collections",
            "Dreamborn CSV import completely rewritten to match current export format with proper foil detection",
            "Updated all card data to latest from LorCast API",
            "AI deck completion now correctly fills to 60 cards instead of going over",
            "Corrected set ordering across the app (Fabled is now Set 9)"
        ],
        bugFixes: [
            "Fixed foil cards from Dreamborn imports being added as normal variants",
            "Fixed set progress calculations being slow with large collections",
            "Fixed background animation causing unnecessary CPU usage",
            "Fixed card images reloading every time you scrolled"
        ],
        inProgress: []
    ),
    ChangelogEntry(
        version: "2.0.0",
        date: "March 2026",
        features: ["More accurate pricing coming from TCGTrader", "Added CardMarket", "AI Deck Building (Pro Feature)", "Improved Set Tracking", "Improved Scanning: New mode as Multi Scan", "Added Search for all cards without going to scanning tab"],
        improvements: ["Your collection now shows which cards belong to which deck and how many 'available' cards you have", "You can now add cards to wishlist easier"],
        bugFixes: ["Previously cards that are reprinted appeard as the same card with a tag showing which set they belonged to, now they act as separate cards", "Scanning didn't grab cards with different rarity, now it should"],
        inProgress: ["Pricing isn't perfect, thats being improved", "AI Deck Building and AI Rules is a constant effort to improve quality of responses ", "Continuing to improve app performance"]
    ),
    ChangelogEntry(
        version: "1.4.0",
        date: "February 2026",
        features: [
            "Lore Counter - Track lore for two players with a built-in game counter, includes quick access to official rules",
            "Rules Assistant - AI-powered rules assistant that can answer questions about Lorcana rules and card interactions",
            "Multi-Card References - Attach up to 4 cards at once to ask the Rules Assistant about card interactions",
            "Interactive Foil Effect - Foil cards now feature a holographic tilt effect using your device's motion sensors"
        ],
        improvements: [
            "Updated Winterspell set with all released cards",
            "Improved Play tab UI with lore counter and rules access",
            "Enhanced LLM rules logic with comprehensive game rules coverage",
            "Card text is now used as the authoritative source for rules questions"
        ],
        bugFixes: [],
        inProgress: []
    ),
    ChangelogEntry(
        version: "1.3.0",
        date: "January 2026",
        features: [
            "Winterspell Set - Added support for the new Winterspell set with 175 cards (more coming as they're revealed)",
            "6 New Starter Decks - Added starter decks for Azurite Sea, Archazia's Island, and Reign of Jafar",
            "Automated Updates - Card data now automatically checked weekly for new cards and sets"
        ],
        improvements: [
            "All card data synced with latest from LorCast API",
            "Added Dalmatian Puppy variant cards (4a-4e) to Into the Inklands",
            "Added Mickey Mouse international promo variants (Japanese & Chinese)",
            "Updated set card counts to match official totals"
        ],
        bugFixes: [],
        inProgress: []
    ),
    ChangelogEntry(
        version: "1.2.0",
        date: "January 2026",
        features: [
            "Dynamic Export Fields - Choose exactly which fields to include in your export from 19 available options including card number, rarity, ink color, stats, price, and more",
            "Multiple Export Formats - Export to Custom CSV, Dreamborn Bulk Add, Dreamborn Collection, Lorcana HQ, or JSON Backup",
            "Variant Filtering - Filter your collection by Normal, Foil, Enchanted, Promo, or Special variants to easily track your master set progress",
            "Multi-Variant Adding - Add both Normal and Foil copies of a card at the same time instead of searching twice",
            "Collapsible Filter Bar - Filters now collapse to save screen space, with active filters shown as removable pills"
        ],
        improvements: [
            "Export now includes card collector numbers",
            "Quick export presets (Basic, Standard, Full) for fast field selection",
            "Filter bar shows count of active filters",
            "Clear All Filters button to quickly reset filters",
            "Sort option always visible even when filters collapsed",
            "Export formats show file type badges (.csv, .json)"
        ],
        bugFixes: [],
        inProgress: []
    ),
    ChangelogEntry(
        version: "1.1.0",
        date: "November 2025",
        features: [
            "DISCLAIMER: A big overhaul happened to get all the missing cards into the app, if you notice any issues with your cards they may have to be re-added. We apologize for the inconvenience",
            "Enhanced character normalization for imports - Better handling of special characters like apostrophes and ellipsis",
            "Improved image loading for newly added cards"
        ],
        improvements: [
            "Fixed set count display for reprinted cards",
            "Promo variants now correctly treated as separate cards",
            "Better matching of cards across different sets",
            "More reliable image caching and display",
            "Added enchanted, epic and iconic images",
            "Pricing has been inaccurate, until I can get TCGPlayer API access I've temporarily removed the pricing. There are still links that take you to TCGPlayer and eBay"
        ],
        bugFixes: [
            "Fixed incorrect set counts showing for collections",
            "Fixed Promo cards incorrectly matching with Normal variants",
            "Resolved import failures for cards with special characters"
        ],
        inProgress: []
    ),
    ChangelogEntry(
        version: "1.0.0",
        date: "October 2025",
        features: [
            "Track your Lorcana card collection",
            "Create and manage wishlists",
            "Scan cards using your camera",
            "Import collections from CSV files",
            "Import collection from Dreamborn",
            "Export your collection data",
            "View card prices and market data",
            "Filter and sort your collection",
            "Track collection progress by set"
        ],
        improvements: [],
        bugFixes: [],
        inProgress: []
    )
]

// MARK: - What's New Manager

class WhatsNewManager {
    static let shared = WhatsNewManager()

    private let lastSeenVersionKey = "LastSeenWhatsNewVersion"

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }

    var shouldShowWhatsNew: Bool {
        let lastSeenVersion = UserDefaults.standard.string(forKey: lastSeenVersionKey)
        return lastSeenVersion != currentVersion
    }

    func markVersionAsSeen() {
        UserDefaults.standard.set(currentVersion, forKey: lastSeenVersionKey)
    }

    private init() {}
}

#Preview {
    WhatsNewView()
}
