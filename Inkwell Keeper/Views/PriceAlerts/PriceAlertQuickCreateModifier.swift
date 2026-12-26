//
//  PriceAlertQuickCreateModifier.swift
//  Inkwell Keeper
//
//  Runs a one-tap drop alert when `isRequested` flips on, and handles what can
//  come of it: the paywall at the free limit, a nudge when notifications are
//  off, or the full editor when there's no price to aim from.
//

import SwiftData
import SwiftUI

struct PriceAlertQuickCreateModifier: ViewModifier {
    let card: LorcanaCard
    let source: String
    @Binding var isRequested: Bool
    let openEditor: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @State private var showingPaywall = false
    @State private var showingNotificationsOff = false
    @State private var createdCount = 0

    func body(content: Content) -> some View {
        content
            .onChange(of: isRequested) { _, requested in
                guard requested else { return }
                Task {
                    await create()
                    isRequested = false
                }
            }
            .sensoryFeedback(.success, trigger: createdCount)
            .sheet(isPresented: $showingPaywall) {
                RulesPaywallView(source: "priceAlerts")
            }
            .alert("Notifications Are Off", isPresented: $showingNotificationsOff) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                }
                Button("Not Now", role: .cancel) {}
            } message: {
                Text("Your alert is saved, but you won't hear about it until notifications are allowed for Inkwell Keeper.")
            }
    }

    private func create() async {
        switch await PriceAlertQuickCreator.createDropAlert(for: card, source: source, in: modelContext) {
        case .created:
            createdCount += 1
        case .createdWithNotificationsOff:
            createdCount += 1
            showingNotificationsOff = true
        case .needsPro:
            showingPaywall = true
        case .noPrice:
            openEditor()
        }
    }
}

extension View {
    /// Creates a one-tap "drops 10%" alert on `card` whenever `isRequested` is set.
    func priceAlertQuickCreate(
        card: LorcanaCard,
        source: String,
        isRequested: Binding<Bool>,
        openEditor: @escaping () -> Void
    ) -> some View {
        modifier(PriceAlertQuickCreateModifier(card: card, source: source, isRequested: isRequested, openEditor: openEditor))
    }
}
