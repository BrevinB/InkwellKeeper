//
//  PriceAlertToolbarButton.swift
//  Inkwell Keeper
//
//  A bell in a card screen's toolbar, so a price alert is one tap away
//  without scrolling. Fills in once the card has an alert.
//

import SwiftData
import SwiftUI
import TipKit

struct PriceAlertToolbarButton: View {
    let card: LorcanaCard

    @Query private var alerts: [PriceAlert]
    @State private var editing: PriceAlertEditTarget?
    @State private var quickRequested = false

    init(card: LorcanaCard) {
        self.card = card
        let cardId = card.id
        _alerts = Query(filter: #Predicate<PriceAlert> { $0.cardId == cardId }, sort: \.createdAt)
    }

    var body: some View {
        let target = PriceAlertEditTarget.forCard(card, alerts: alerts, source: "toolbar")
        Button(
            target.alert == nil ? "Set Price Alert" : "Edit Price Alert",
            systemImage: target.alert.map { $0.isTriggered ? "bell.badge.fill" : "bell.fill" } ?? "bell"
        ) {
            editing = target
        }
        .popoverTip(PriceAlertBellTip(), arrowEdge: .top) { action in
            if action.id == PriceAlertBellTip.quickDropActionId, target.alert == nil {
                quickRequested = true
            }
        }
        .priceAlertQuickCreate(card: card, source: "tipQuick", isRequested: $quickRequested) {
            editing = PriceAlertEditTarget.forCard(card, alerts: alerts, source: "toolbar")
        }
        .sheet(item: $editing) { target in
            PriceAlertEditorView(card: target.card, alert: target.alert, source: target.source)
        }
    }
}
