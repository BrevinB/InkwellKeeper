//
//  PriceAlertQuickCreator.swift
//  Inkwell Keeper
//
//  One-tap "tell me if it drops 10%" alerts. Most people who open the full
//  editor leave without saving, so the common case skips it: the suggested
//  drop target, saved straight away.
//

import Foundation
import SwiftData
import TipKit

@MainActor
enum PriceAlertQuickCreator {
    enum Outcome: Equatable {
        case created
        /// Saved, but notifications are off, so it can't be delivered yet.
        case createdWithNotificationsOff
        /// A free user is at the alert limit.
        case needsPro
        /// No market price to base a target on; the editor should open instead.
        case noPrice
    }

    static func createDropAlert(for card: LorcanaCard, source: String, in context: ModelContext) async -> Outcome {
        let model = PriceAlertEditorModel(card: card, source: source)
        await model.loadPriceHistory()
        guard model.currentPrice != nil, model.isValid else { return .noPrice }
        model.useQuickTarget()

        let armedCount = (try? context.fetchCount(
            FetchDescriptor<PriceAlert>(predicate: #Predicate { $0.triggeredAt == nil })
        )) ?? 0
        let outcome = model.save(in: context, armedCount: armedCount, isSubscribed: SubscriptionManager.shared.isSubscribed)
        guard outcome == .saved else { return .needsPro }

        PriceAlertBellTip().invalidate(reason: .actionPerformed)
        let service = PriceAlertService.shared
        let allowed = await service.requestAuthorization()
        service.scheduleSync()
        return allowed ? .created : .createdWithNotificationsOff
    }
}
