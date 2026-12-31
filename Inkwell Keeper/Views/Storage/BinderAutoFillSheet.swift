//
//  BinderAutoFillSheet.swift
//  Inkwell Keeper
//
//  Fill a binder's free pockets with unsorted cards in a chosen order.
//

import SwiftUI

struct BinderAutoFillSheet: View {
    let container: StorageContainer
    /// Called with the first pocket that will be filled, so the binder can turn to it.
    let onFilled: (Int?) -> Void

    @Environment(StorageManager.self) private var storageManager
    @Environment(CollectionManager.self) private var collectionManager
    @Environment(\.dismiss) private var dismiss

    @State private var order: BinderSortOrder = .setNumber
    @State private var setFilter: String?
    @State private var options = AutoFillOptions()
    /// Where filling starts; nil for the first empty pocket.
    @State private var startSlot: Int?
    /// Off by default: filling never makes the binder bigger unless asked to.
    @State private var growToFit = false
    @State private var availableSets: [String] = []
    @State private var plan = AutoFillPlan()

    init(container: StorageContainer, startSlot: Int? = nil, onFilled: @escaping (Int?) -> Void) {
        self.container = container
        self.onFilled = onFilled
        _startSlot = State(initialValue: startSlot)
    }

    /// Everything the plan depends on; it's worked out again when any of these change.
    private struct PlanInputs: Equatable {
        var order: BinderSortOrder
        var set: String?
        var options: AutoFillOptions
    }

    /// Set checklist binders are locked to their set.
    private var lockedSet: String? { container.linkedSetName }

    private var sourceCards: [LorcanaCard] {
        let set = lockedSet ?? setFilter
        return collectionManager.collectedCards.filter { set == nil || $0.setName == set }
    }

    /// Gaps only make sense for one set in number order.
    private var canLeaveGaps: Bool { setFilter != nil && order == .setNumber }

    private var effectiveOptions: AutoFillOptions {
        var options = options
        options.leavesGapsForMissing = options.leavesGapsForMissing && canLeaveGaps
        return options
    }

    private var freePockets: Int { storageManager.freeSpace(in: container, startingAt: startSlot) ?? 0 }
    private var pocketsNeeded: Int { storageManager.pocketsNeeded(for: plan, in: container) }

    var body: some View {
        NavigationStack {
            Form {
                if let lockedSet {
                    Section {
                        LabeledContent("From", value: lockedSet)
                        if !container.hasFoilPockets {
                            Toggle("Use the foil when I have one", isOn: $options.prefersFoil)
                        }
                        LabeledContent("Cards to place", value: "\(plan.cards.count)")
                    } header: {
                        Text("Cards")
                    } footer: {
                        Text("This is a \(lockedSet) checklist, so each card goes in its own numbered pocket. Extra copies and cards from other sets stay unsorted.")
                    }
                } else {
                    Section("Cards") {
                        Picker("From", selection: $setFilter) {
                            Text("All unsorted cards").tag(String?.none)
                            ForEach(availableSets, id: \.self) { name in
                                Text(name).tag(Optional(name))
                            }
                        }
                        Toggle("One of each card", isOn: $options.oneOfEach)
                        if options.oneOfEach {
                            Toggle("Use the foil when I have one", isOn: $options.prefersFoil)
                        }
                    }

                    Section("Order") {
                        Picker("Arrange by", selection: $order) {
                            ForEach(BinderSortOrder.allCases) { order in
                                Label(order.displayName, systemImage: order.systemImage).tag(order)
                            }
                        }
                        StartPocketPicker(layout: container.binderLayout, start: $startSlot)
                    }

                    Section {
                        Toggle("Leave pockets for missing cards", isOn: $options.leavesGapsForMissing)
                            .disabled(!canLeaveGaps)
                    } footer: {
                        if canLeaveGaps {
                            Text("Each missing card's pocket stays empty until you add that card.")
                        } else {
                            Text("To use this, choose one set above and arrange by Set & Number.")
                        }
                    }

                    Section {
                        LabeledContent("Cards to place", value: "\(plan.cards.count)")
                        if !plan.gapNumbers.isEmpty {
                            LabeledContent("Pockets for missing cards", value: "\(plan.gapNumbers.count)")
                        }
                        LabeledContent(startSlot == nil ? "Free pockets" : "Free pockets from there", value: "\(freePockets)")
                        if pocketsNeeded > freePockets {
                            Toggle("Add sheets so everything fits", isOn: $growToFit)
                        }
                    } footer: {
                        if pocketsNeeded > freePockets && !growToFit {
                            Text("This needs ^[\(pocketsNeeded - freePockets) more pocket](inflect: true). Cards that don't fit stay unsorted.")
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(LorcanaBackground())
            .navigationTitle("Auto-Fill")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fill", action: fill)
                        .bold()
                        .disabled(plan.cards.isEmpty || (lockedSet == nil && pocketsNeeded > 0 && freePockets == 0 && !growToFit))
                }
            }
            .onAppear(perform: loadSets)
            .onChange(of: PlanInputs(order: order, set: setFilter, options: effectiveOptions), initial: true) {
                plan = storageManager.autoFillPlan(
                    for: container,
                    with: sourceCards,
                    order: order,
                    setOrder: BinderSortOrder.catalogSetOrder(),
                    options: effectiveOptions
                )
            }
            .onChange(of: options.oneOfEach) { _, oneOfEach in
                options.prefersFoil = oneOfEach
            }
        }
        .tint(.lorcanaGold)
    }

    private func loadSets() {
        let unsorted = storageManager.unsortedQuantitiesByIdentity()
        let names = Set(collectionManager.collectedCards
            .filter { (unsorted[CollectionManager.identityKey(for: $0)] ?? 0) > 0 }
            .map(\.setName))
        let setOrder = BinderSortOrder.catalogSetOrder()
        availableSets = names.sorted { (setOrder[$0] ?? .max, $0) < (setOrder[$1] ?? .max, $1) }
    }

    private func fill() {
        if lockedSet == nil, growToFit, pocketsNeeded > freePockets {
            storageManager.addSheets(container.binderLayout.sheetsNeeded(for: pocketsNeeded - freePockets), to: container)
        }
        let cards = sourceCards
        let order = order
        let options = effectiveOptions
        let start = startSlot
        let occupied = storageManager.occupiedSlots(in: container).union(storageManager.heldSlots(in: container))
        let firstFree = lockedSet == nil
            ? container.binderLayout.firstEmptySlot(occupied: occupied, startingAt: start ?? 0)
            : plan.cards.compactMap { storageManager.setPocket(for: $0, in: container) }.min()

        // Turn to the first free pocket while the sheet slides away, then drop the
        // cards in so the cascade happens in view.
        onFilled(firstFree)
        dismiss()
        Task { [storageManager, container] in
            try? await Task.sleep(for: .milliseconds(450))
            storageManager.autoFill(
                container,
                with: cards,
                order: order,
                setOrder: BinderSortOrder.catalogSetOrder(),
                options: options,
                startingAt: start
            )
        }
    }
}
