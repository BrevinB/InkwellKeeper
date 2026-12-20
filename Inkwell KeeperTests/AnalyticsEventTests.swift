//
//  AnalyticsEventTests.swift
//  Inkwell KeeperTests
//
//  Guards the analytics taxonomy against TelemetryDeck reserved parameter keys.
//  Keys like "type" collide with top-level signal fields and are silently
//  dropped at ingestion, losing the data without any error.
//

import Testing
@testable import Inkwell_Keeper

struct AnalyticsEventTests {
    /// Top-level TelemetryDeck signal fields; payload keys with these names are dropped.
    private static let reservedKeys: Set<String> = ["type", "appID", "clientUser", "sessionID"]

    /// One representative instance of every event case, so new parameters are covered
    /// as long as new cases are added here alongside `Analytics.Event`.
    private static let allEvents: [Analytics.Event] = [
        .screenViewed(name: "Collection"),
        .collectionCardAdded(rarity: "Rare", set: "TFC", foil: true, source: "scan"),
        .collectionCardRemoved,
        .collectionQuantityChanged,
        .wishlistAdded,
        .wishlistRemoved,
        .wishlistFranchiseAdded(franchise: "Frozen", count: 42, includeSpecial: false, skipOwned: true),
        .scanStarted(mode: "multi"),
        .scanCardRecognized,
        .scanMultiConfirmed(count: 12),
        .scanFailed(reason: "noMatch"),
        .scanCorrected(from: "Elsa - Snow Queen [Promo Set 1]", to: "Elsa - Snow Queen [The First Chapter]"),
        .deckCreated(format: "Coconut (Beta)"),
        .deckDeleted,
        .deckCardAdded,
        .deckCardRemoved,
        .deckImported(format: "Casual"),
        .starterDeckImported(name: "Amber & Amethyst"),
        .aiDeckGenerated(ink: "Ruby"),
        .aiRulesQuestionAsked,
        .rulesAssistantOpened(source: "collectionDetail"),
        .rulesAnswerRated(helpful: true),
        .aiDeckRated(mode: "build", helpful: false, reason: "brokeRules", format: "Core Constructed", ruleIssues: 1, retry: false),
        .paywallShown(source: "scanLimit"),
        .subscriptionPurchased(product: "pro.monthly"),
        .tipPurchased(product: "tip.small"),
        .importCompleted(source: "dreamborn", count: 60),
        .exportCompleted(format: "csv"),
        .shareCardPresented(type: "cardFlex"),
        .shareRendered(type: "cardFlex", milliseconds: 420),
        .shareRenderFailed(type: "cardFlex"),
        .shareActionTapped(type: "cardFlex", action: "save"),
        .shareCompleted(type: "cardFlex", method: "shareSheet"),
        .shareDismissed(type: "cardFlex", stage: "preview"),
        .tradeConfirmed(yourCards: 3, theirCards: 2),
        .deckSharePresented,
        .deckShareCompleted(method: "copyLink"),
        .deepLinkOpened(type: "card"),
        .storageContainerCreated(kind: "binder"),
        .storageCardsStored(count: 4, kind: "trove", source: "detail"),
        .storageBinderAutoFilled(count: 120, order: "setNumber"),
        .deckBuildStarted(newBox: true),
        .deckCardsPulled(count: 12, all: false),
        .deckTakenApart(returnedToOrigins: true),
        .onboardingStarted,
        .onboardingCompleted,
        .loreCounterGameStarted(players: 4, mode: "Coconut"),
        .priceAlertCreated(direction: "below", foil: true, source: "toolbar", method: "drag"),
        .priceAlertEditorOpened(source: "wishlistOffer", existing: false),
        .priceAlertEditorAbandoned(source: "toolbar", editedTarget: false, hadPrice: true, seconds: 12),
        .priceAlertPermissionAnswered(granted: true),
        .priceAlertTestSent(result: "sent"),
        .priceAlertOfferShown,
        .priceAlertOfferDismissed,
        .collectionAlertThresholdChanged(percent: 20),
        .storagePocketStacked(copies: 4, printings: 2),
        .storagePocketOpened,
        .chartRangeChanged(scope: "card", range: "1M"),
        .chartScrubbed(scope: "collection"),
        .priceAlertDeleted,
        .priceAlertRearmed,
        .priceAlertLimitHit,
        .collectionAlertToggled(kind: "moves", enabled: true),
        .priceAlertOpened(kind: "price-targets")
    ]

    @Test("No event uses a TelemetryDeck reserved parameter key")
    func noReservedParameterKeys() {
        for event in Self.allEvents {
            let clashes = Set(event.parameters.keys).intersection(Self.reservedKeys)
            #expect(clashes.isEmpty, "\(event.signalName) uses reserved key(s): \(clashes)")
        }
    }

    @Test("Share and deep-link events carry their segmentation parameter")
    func shareAndDeepLinkParametersSurvive() {
        #expect(Analytics.Event.shareCardPresented(type: "haul").parameters["shareType"] == "haul")
        #expect(Analytics.Event.shareCompleted(type: "haul", method: "copy").parameters["shareType"] == "haul")
        #expect(Analytics.Event.deckShareCompleted(method: "link").parameters["method"] == "link")
        #expect(Analytics.Event.deepLinkOpened(type: "deck").parameters["linkType"] == "deck")
    }

    /// The share funnel is only readable if every step keeps the same discriminator and each
    /// step carries the field that tells the drop-off points apart.
    @Test("Share funnel steps carry the parameters that make the funnel readable")
    func shareFunnelParametersSurvive() {
        #expect(Analytics.Event.shareRendered(type: "haul", milliseconds: 1500).parameters["renderMilliseconds"] == "1500")
        #expect(Analytics.Event.shareActionTapped(type: "haul", action: "save").parameters["action"] == "save")
        #expect(Analytics.Event.shareCompleted(type: "haul", method: "save").parameters["method"] == "save")
        #expect(Analytics.Event.shareDismissed(type: "haul", stage: "preparing").parameters["stage"] == "preparing")

        let steps: [Analytics.Event] = [
            .shareCardPresented(type: "haul"),
            .shareRendered(type: "haul", milliseconds: 10),
            .shareActionTapped(type: "haul", action: "share"),
            .shareCompleted(type: "haul", method: "shareSheet"),
            .shareDismissed(type: "haul", stage: "preview")
        ]
        for step in steps {
            #expect(step.parameters["shareType"] == "haul", "\(step.signalName) lost its shareType")
        }
    }

    @Test("Price alert funnel events carry where they came from")
    func priceAlertFunnelParametersSurvive() {
        let created = Analytics.Event.priceAlertCreated(direction: "above", foil: false, source: "callout", method: "preset")
        #expect(created.parameters["source"] == "callout")
        #expect(created.parameters["method"] == "preset")
        #expect(Analytics.Event.priceAlertEditorOpened(source: "chart", existing: true).parameters["source"] == "chart")
        #expect(Analytics.Event.chartRangeChanged(scope: "card", range: "All").parameters["chartScope"] == "card")
    }

    @Test("Collection adds carry a source")
    func collectionAddCarriesSource() {
        let event = Analytics.Event.collectionCardAdded(rarity: "Common", set: "AotV", foil: false, source: "import")
        #expect(event.parameters["source"] == "import")
    }

    @Test("Scan accuracy events carry their segmentation parameters")
    func scanAccuracyParametersSurvive() {
        #expect(Analytics.Event.scanFailed(reason: "noText").parameters["reason"] == "noText")
        let corrected = Analytics.Event.scanCorrected(from: "A [Set1]", to: "B [Set2]")
        #expect(corrected.parameters["guessedCard"] == "A [Set1]")
        #expect(corrected.parameters["correctedCard"] == "B [Set2]")
    }
}
