//
//  StorageManager.swift
//  Inkwell Keeper
//
//  Owns the collector's physical storage: binders, troves, boxes and bins, and which
//  copies of each card live where.
//
//  Invariant: for any card, the copies stored across all containers never exceed the
//  copies owned. Copies that aren't stored anywhere are "Unsorted" — that is derived,
//  never persisted.
//

import Foundation
import SwiftData
import SwiftUI
import CoreData

@MainActor
@Observable
final class StorageManager {
    /// Containers a free user may create; Pro removes the limit.
    static let freeContainerLimit = 3

    private var modelContext: ModelContext?

    @ObservationIgnored private var remoteChangeObserver: NSObjectProtocol?
    @ObservationIgnored private var remoteChangeReloadTask: Task<Void, Never>?

    /// For each set, which printing each card number is (Normal for #1–204, Epic /
    /// Enchanted / Iconic after that). Injectable for tests; defaults to the catalog.
    @ObservationIgnored var catalogPrintings: (String) -> [Int: CardVariant] = SetChecklistLayout.catalogPrintings(for:)
    @ObservationIgnored private var printingsCache: [String: [Int: CardVariant]] = [:]

    /// All containers, in the collector's shelf order.
    private(set) var containers: [StorageContainer] = []

    /// Identity key → every stored row for that card, across all containers.
    private var itemsByIdentity: [String: [StoredCard]] = [:]

    /// Total copies stored anywhere, keyed by identity. Drives filters and tile badges.
    private(set) var storedQuantityByIdentity: [String: Int] = [:]

    // MARK: - Setup

    func setModelContext(_ context: ModelContext) {
        modelContext = context
        mergeDuplicateStoredCards()
        loadContainers()
        reconcileAll()
        startObservingRemoteChanges()
    }

    deinit {
        if let remoteChangeObserver {
            NotificationCenter.default.removeObserver(remoteChangeObserver)
        }
        remoteChangeReloadTask?.cancel()
    }

    func loadContainers() {
        guard let context = modelContext else { return }
        let descriptor = FetchDescriptor<StorageContainer>(
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdDate)]
        )
        containers = (try? context.fetch(descriptor)) ?? []
        rebuildIndex()
    }

    private func rebuildIndex() {
        var byIdentity: [String: [StoredCard]] = [:]
        var quantities: [String: Int] = [:]
        for container in containers {
            for item in container.items ?? [] {
                byIdentity[item.identityKey, default: []].append(item)
                quantities[item.identityKey, default: 0] += item.quantity
            }
        }
        itemsByIdentity = byIdentity
        storedQuantityByIdentity = quantities
    }

    private func save() {
        guard let context = modelContext else { return }
        try? context.save()
        rebuildIndex()
    }

    /// Same debounce as `CollectionManager`: CloudKit posts bursts of remote-change
    /// notifications while one import lands, so coalesce them into a single reload.
    private func startObservingRemoteChanges() {
        guard remoteChangeObserver == nil else { return }
        remoteChangeObserver = NotificationCenter.default.addObserver(
            forName: .NSPersistentStoreRemoteChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.scheduleRemoteChangeReload()
            }
        }
    }

    private func scheduleRemoteChangeReload() {
        remoteChangeReloadTask?.cancel()
        remoteChangeReloadTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard let self, !Task.isCancelled else { return }
            self.loadContainers()
        }
    }

    // MARK: - Containers

    /// Deck boxes holding a built deck don't count: building decks is never paywalled.
    func canCreateContainer(isSubscribed: Bool) -> Bool {
        isSubscribed || containers.filter { $0.linkedDeckId == nil }.count < Self.freeContainerLimit
    }

    @discardableResult
    func createContainer(
        name: String,
        kind: StorageKind,
        configure: (StorageContainer) -> Void = { _ in }
    ) -> StorageContainer? {
        guard let context = modelContext else { return nil }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let container = StorageContainer(
            name: trimmed.isEmpty ? kind.displayName : trimmed,
            kind: kind,
            sortOrder: (containers.map(\.sortOrder).max() ?? -1) + 1
        )
        configure(container)
        context.insert(container)
        containers.append(container)
        save()
        Analytics.send(.storageContainerCreated(kind: kind.rawValue))
        return container
    }

    func rename(_ container: StorageContainer, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        container.name = trimmed
        save()
    }

    /// Saves edits made directly to a container's properties (settings sheet).
    func containerDidChange(_ container: StorageContainer) {
        if container.kind.usesSlots {
            // Shrinking a binder must not strand cards in pockets that no longer exist.
            relocateOutOfRangeItems(in: container)
        }
        save()
    }

    /// Deletes the container. Its cards are not removed from the collection — with no
    /// stored rows left they simply show as Unsorted again.
    func delete(_ container: StorageContainer) {
        guard let context = modelContext else { return }
        context.delete(container)
        containers.removeAll { $0.id == container.id }
        save()
    }

    func moveContainers(from source: IndexSet, to destination: Int) {
        containers.move(fromOffsets: source, toOffset: destination)
        for (index, container) in containers.enumerated() {
            container.sortOrder = index
        }
        save()
    }

    // MARK: - Queries

    func storedQuantity(for card: LorcanaCard) -> Int {
        storedQuantityByIdentity[CollectionManager.identityKey(for: card)] ?? 0
    }

    func unsortedQuantity(for card: LorcanaCard) -> Int {
        max(0, ownedQuantity(for: card) - storedQuantity(for: card))
    }

    /// Every container holding this card, in shelf order, with binder pockets resolved.
    func locations(for card: LorcanaCard) -> [StorageAllocation] {
        let items = itemsByIdentity[CollectionManager.identityKey(for: card)] ?? []
        guard !items.isEmpty else { return [] }

        return containers.compactMap { container in
            let held = items.filter { $0.container?.id == container.id }
            guard !held.isEmpty else { return nil }
            let layout = container.binderLayout
            // Stacked copies share a pocket; list it once.
            let pockets = Set(held.compactMap(\.slotIndex)).sorted().map { slot in
                let position = layout.position(of: slot)
                return StorageAllocation.BinderPocket(page: position.page + 1, pocket: position.pocket + 1)
            }
            return StorageAllocation(
                containerId: container.id,
                containerName: container.name,
                kind: container.kind,
                quantity: held.reduce(0) { $0 + $1.quantity },
                pockets: pockets
            )
        }
    }

    /// Identity keys stored in one container — used by the Collection location filter.
    func identityKeys(in container: StorageContainer) -> Set<String> {
        Set((container.items ?? []).map(\.identityKey))
    }

    /// Market value of a container, from the prices snapshotted when cards were stored.
    func value(of container: StorageContainer) -> Double {
        (container.items ?? []).reduce(0) { $0 + ($1.price ?? 0) * Double($1.quantity) }
    }

    /// Owned copies of every card, keyed by identity, from a single fetch. Nil if the
    /// fetch fails, so callers can tell "unknown" from "owns nothing".
    func ownedQuantitiesByIdentity() -> [String: Int]? {
        guard let context = modelContext else { return nil }
        let descriptor = FetchDescriptor<CollectedCard>(predicate: #Predicate { $0.isWishlisted == false })
        guard let rows = try? context.fetch(descriptor) else { return nil }
        var owned: [String: Int] = [:]
        for row in rows {
            owned[Self.identityKey(for: row), default: 0] += row.quantity
        }
        return owned
    }

    /// Unsorted copies of every card that has any, keyed by identity. One fetch, so the
    /// Collection "Unsorted" filter doesn't query per card.
    func unsortedQuantitiesByIdentity() -> [String: Int] {
        var unsorted: [String: Int] = [:]
        for (key, owned) in ownedQuantitiesByIdentity() ?? [:] {
            let remaining = owned - (storedQuantityByIdentity[key] ?? 0)
            if remaining > 0 { unsorted[key] = remaining }
        }
        return unsorted
    }

    /// Copies of this card the collector owns (every non-wishlist row for its identity).
    func ownedQuantity(for card: LorcanaCard) -> Int {
        guard let context = modelContext else { return 0 }
        let variant = card.variant.rawValue
        let descriptor: FetchDescriptor<CollectedCard>
        if let uniqueId = card.uniqueId, !uniqueId.isEmpty {
            descriptor = FetchDescriptor(predicate: #Predicate<CollectedCard> {
                $0.uniqueId == uniqueId && $0.variant == variant && $0.isWishlisted == false
            })
        } else {
            let name = card.name
            let setName = card.setName
            descriptor = FetchDescriptor(predicate: #Predicate<CollectedCard> {
                $0.name == name && $0.setName == setName && $0.variant == variant && $0.isWishlisted == false
            })
        }
        let rows = (try? context.fetch(descriptor)) ?? []
        return rows.reduce(0) { $0 + $1.quantity }
    }

    // MARK: - Storing cards

    // MARK: - Room

    /// Copies that still fit: free pockets in a binder (from `start` on, not counting
    /// pockets kept empty), remaining capacity in a box.
    /// Nil means the container has no limit (a box without a capacity set).
    func freeSpace(in container: StorageContainer, startingAt start: Int? = nil) -> Int? {
        if container.kind.usesSlots {
            let unavailable = occupiedSlots(in: container).union(heldSlots(in: container))
            let total = container.binderLayout.totalSlots
            return (min(max(0, start ?? 0), total)..<total).count { !unavailable.contains($0) }
        }
        guard let capacity = container.capacity else { return nil }
        return max(0, capacity - container.cardCount)
    }

    /// A full container accepts nothing more until cards come out (or it's made bigger).
    func isFull(_ container: StorageContainer) -> Bool {
        freeSpace(in: container) == 0
    }

    /// Puts up to `quantity` copies into the container, capped by how many are still
    /// unsorted and by the room left in the container. Returns how many were stored.
    @discardableResult
    func store(
        _ card: LorcanaCard,
        quantity: Int = 1,
        in container: StorageContainer,
        source: String = "detail",
        startingAt start: Int? = nil
    ) -> Int {
        let stored = insert(card, quantity: min(quantity, unsortedQuantity(for: card)), into: container, startingAt: start)
        guard stored > 0 else { return 0 }
        save()
        Analytics.send(.storageCardsStored(count: stored, kind: container.kind.rawValue, source: source))
        return stored
    }

    /// Puts cards away even when the collector has no unsorted copies of them: copies
    /// beyond what's unsorted are added to the collection first. Only copies that will
    /// actually fit are added, so a full binder never leaves stray copies in Unsorted.
    /// In a binder, pockets are filled from `start` on.
    /// Returns how many copies were stored and how many were added to the collection.
    @discardableResult
    func storeAddingToCollection(
        _ picks: [(card: LorcanaCard, quantity: Int)],
        in container: StorageContainer,
        collection: CollectionManager,
        startingAt start: Int? = nil
    ) -> (stored: Int, added: Int) {
        var room = freeSpace(in: container, startingAt: start)
        var claimedPockets: Set<Int> = []
        var plan: [(card: LorcanaCard, quantity: Int)] = []
        var added = 0

        for pick in picks {
            guard canAccept(pick.card, in: container) else { continue }
            // The pocket kept for this card isn't part of the free room.
            let kept = heldPocket(for: pick.card, in: container).map { claimedPockets.insert($0).inserted ? 1 : 0 } ?? 0
            var take = min(pick.quantity, room.map { $0 + kept } ?? pick.quantity)
            if let pocket = setPocket(for: pick.card, in: container) {
                // A checklist pocket holds one card, and two picks can't share it.
                guard claimedPockets.insert(pocket).inserted else { continue }
                take = min(take, 1)
            }
            guard take > 0 else { continue }
            let missing = max(0, take - unsortedQuantity(for: pick.card))
            if missing > 0 {
                collection.addCard(pick.card, quantity: missing, bulkImport: true, source: "storage")
                added += missing
            }
            room = room.map { $0 - max(0, take - kept) }
            plan.append((pick.card, take))
        }

        if added > 0 {
            collection.finalizeBulkImport()
        }
        let stored = plan.reduce(0) { $0 + store($1.card, quantity: $1.quantity, in: container, source: "catalog", startingAt: start) }
        return (stored, added)
    }

    /// Inserts without the owned-quantity check or a save; callers must validate that.
    /// Room is enforced here, so no path can overfill a binder or box.
    private func insert(
        _ card: LorcanaCard,
        quantity requested: Int,
        into container: StorageContainer,
        startingAt start: Int? = nil
    ) -> Int {
        guard let context = modelContext, requested > 0, accepts(card, in: container) else { return 0 }

        if container.kind.usesSlots {
            var occupied = occupiedSlots(in: container)
            var stored = 0
            for _ in 0..<requested {
                guard let slot = preferredSlot(for: card, in: container, occupied: occupied, startingAt: start) else { break }
                putInPocket(card, slot: slot, binder: container, context: context)
                occupied.insert(slot)
                stored += 1
            }
            return stored
        }

        let quantity = min(requested, freeSpace(in: container) ?? requested)
        guard quantity > 0 else { return 0 }
        let key = CollectionManager.identityKey(for: card)
        if let existing = (container.items ?? []).first(where: {
            $0.identityKey == key && $0.originContainerId == nil && $0.originSlot == nil
        }) {
            existing.quantity += quantity
            existing.price = card.price ?? existing.price
        } else {
            let item = StoredCard(from: card, quantity: quantity)
            context.insert(item)
            item.container = container
        }
        return quantity
    }

    /// Takes copies of a card out of a container (they become Unsorted).
    func unstore(_ card: LorcanaCard, quantity: Int = 1, from container: StorageContainer) {
        let key = CollectionManager.identityKey(for: card)
        let held = (container.items ?? [])
            .filter { $0.identityKey == key }
            .sorted { ($0.slotIndex ?? 0) > ($1.slotIndex ?? 0) }
        removeCopies(quantity, from: held)
        save()
    }

    /// Moves copies from one container to another without passing through Unsorted.
    func move(_ card: LorcanaCard, quantity: Int = 1, from source: StorageContainer, to destination: StorageContainer) {
        guard source.id != destination.id else { return }
        let key = CollectionManager.identityKey(for: card)
        let held = (source.items ?? []).filter { $0.identityKey == key }
        let available = held.reduce(0) { $0 + $1.quantity }
        let toMove = min(quantity, available)
        guard toMove > 0 else { return }

        let moved = insert(card, quantity: toMove, into: destination)
        removeCopies(moved, from: held.sorted { ($0.slotIndex ?? 0) > ($1.slotIndex ?? 0) })
        save()
    }

    /// What a bulk move did.
    struct BulkMoveResult: Equatable {
        /// Copies that reached the destination.
        var moved = 0
        /// Copies that didn't fit (or don't belong there) and stayed where they were.
        var leftBehind = 0
    }

    /// Moves every copy in `items` to `destination`, or back to Unsorted when it's
    /// nil, saving once. Each card goes where the destination would put it (a free
    /// pocket, or its numbered pocket in a set binder); anything that doesn't fit
    /// stays exactly where it was.
    @discardableResult
    func moveItems(_ items: [StoredCard], to destination: StorageContainer?) -> BulkMoveResult {
        var result = BulkMoveResult()
        // Binder pockets first-to-last, so they arrive in the same order.
        var ordered = items.sorted { ($0.slotIndex ?? 0) < ($1.slotIndex ?? 0) }
            .filter { $0.container?.id != destination?.id }

        // A stacked pocket moving into another binder stays together in one pocket.
        if let destination, destination.kind.usesSlots {
            let stacks = Dictionary(grouping: ordered.filter { $0.slotIndex != nil }) {
                "\($0.container?.id.uuidString ?? "")|\($0.slotIndex ?? 0)"
            }
            for stack in stacks.values where stack.count > 1 {
                guard insertStack(stack.map(\.toLorcanaCard), into: destination) else { continue }
                removeCopies(stack.count, from: stack)
                result.moved += stack.count
                let ids = Set(stack.map(\.id))
                ordered.removeAll { ids.contains($0.id) }
            }
        }

        for item in ordered {
            let copies = item.quantity
            let moved = destination.map { insert(item.toLorcanaCard, quantity: copies, into: $0) } ?? copies
            removeCopies(moved, from: [item])
            result.moved += moved
            result.leftBehind += copies - moved
        }
        guard result.moved > 0 else { return result }
        save()
        if let destination {
            Analytics.send(.storageCardsStored(count: result.moved, kind: destination.kind.rawValue, source: "bulkMove"))
        }
        return result
    }

    /// Removes one row entirely (e.g. "Remove from pocket").
    func remove(_ item: StoredCard) {
        guard let context = modelContext else { return }
        item.container?.items?.removeAll { $0.id == item.id }
        context.delete(item)
        save()
    }

    private func removeCopies(_ count: Int, from rows: [StoredCard]) {
        guard let context = modelContext else { return }
        var remaining = count
        for row in rows where remaining > 0 {
            if row.quantity > remaining {
                row.quantity -= remaining
                remaining = 0
            } else {
                remaining -= row.quantity
                row.container?.items?.removeAll { $0.id == row.id }
                context.delete(row)
            }
        }
    }

    // MARK: - Binder pockets

    func occupiedSlots(in binder: StorageContainer) -> Set<Int> {
        Set((binder.items ?? []).compactMap(\.slotIndex))
    }

    /// The card shown on top of a pocket (its first normal copy, if any).
    func item(atSlot slot: Int, in binder: StorageContainer) -> StoredCard? {
        items(atSlot: slot, in: binder).first
    }

    /// Every copy in one pocket, normal copies first, then by when they went in.
    func items(atSlot slot: Int, in binder: StorageContainer) -> [StoredCard] {
        Self.stackOrder((binder.items ?? []).filter { $0.slotIndex == slot })
    }

    /// Display order for a pocket's stack: normal copies on top, then oldest first.
    static func stackOrder(_ rows: [StoredCard]) -> [StoredCard] {
        rows.sorted {
            let lhsNormal = $0.cardVariant == .normal
            let rhsNormal = $1.cardVariant == .normal
            if lhsNormal != rhsNormal { return lhsNormal }
            return $0.dateStored < $1.dateStored
        }
    }

    /// Set binders reserve pocket (number − 1) for each card of their set; everything
    /// else takes the first free pocket.
    private func preferredSlot(
        for card: LorcanaCard,
        in binder: StorageContainer,
        occupied: Set<Int>,
        startingAt start: Int? = nil
    ) -> Int? {
        if binder.linkedSetName != nil {
            // Checklist binders: a card goes in its own numbered pocket or not at all.
            guard let slot = setPocket(for: card, in: binder), !occupied.contains(slot) else { return nil }
            return slot
        }
        if let kept = heldPocket(for: card, in: binder), !occupied.contains(kept) { return kept }
        return binder.binderLayout.firstEmptySlot(
            occupied: occupied.union(heldSlots(in: binder)),
            startingAt: start ?? 0
        )
    }

    /// Puts one copy in a pocket, which stops being kept empty. Doesn't save.
    @discardableResult
    private func putInPocket(
        _ card: LorcanaCard,
        slot: Int,
        binder: StorageContainer,
        context: ModelContext
    ) -> StoredCard {
        let item = StoredCard(from: card, quantity: 1, slotIndex: slot)
        context.insert(item)
        item.container = binder
        releaseHeldPocket(slot, in: binder)
        return item
    }

    // MARK: - Set checklist binders

    /// The numbered pocket a card belongs in, for a set checklist binder. Nil when the
    /// binder isn't a set binder, the card is from another set, or has no pocket.
    func setPocket(for card: LorcanaCard, in binder: StorageContainer) -> Int? {
        guard let setName = binder.linkedSetName,
              card.setName == setName,
              let number = card.cardNumber,
              // The pocket must be for this printing: collections saved by older versions
              // can hold an Enchanted copy under its base card's number, which would
              // otherwise take the normal card's pocket.
              let slot = checklistLayout(for: binder)?.slot(forNumber: number, variant: card.variant),
              binder.binderLayout.contains(slot: slot) else { return nil }
        return slot
    }

    /// Pocket assignments for a set binder (nil for other containers).
    func checklistLayout(for binder: StorageContainer) -> SetChecklistLayout? {
        guard let setName = binder.linkedSetName else { return nil }
        return SetChecklistLayout(printings: printings(for: setName), hasFoilPockets: binder.hasFoilPockets)
    }

    /// The "missing card" ghost for every pocket of a set binder, keyed by slot. Foil
    /// pockets in a master set show the foil printing.
    func checklistGhosts(for binder: StorageContainer) -> [Int: LorcanaCard] {
        guard let setName = binder.linkedSetName, let layout = checklistLayout(for: binder) else { return [:] }
        var cardsByNumber: [Int: LorcanaCard] = [:]
        for card in SetsDataManager.shared.getCardsForSet(setName) {
            if let number = card.cardNumber, cardsByNumber[number] == nil {
                cardsByNumber[number] = card
            }
        }
        var ghosts: [Int: LorcanaCard] = [:]
        for slot in 0..<min(layout.pocketCount, binder.binderLayout.totalSlots) {
            guard let pocket = layout.pocket(atSlot: slot), let card = cardsByNumber[pocket.number] else { continue }
            ghosts[slot] = pocket.isFoilPocket ? card.withVariant(.foil) : card
        }
        return ghosts
    }

    // MARK: - Foil upgrades

    /// In a one-per-card checklist, the normal copy sitting in the pocket this foil
    /// could replace. Nil when there's nothing to upgrade (or it's a master set, where
    /// the foil has its own pocket).
    func upgradeTarget(for card: LorcanaCard, in binder: StorageContainer) -> StoredCard? {
        guard card.variant == .foil,
              !binder.hasFoilPockets,
              let slot = setPocket(for: card, in: binder),
              // A stacked pocket is edited from the pocket sheet instead.
              items(atSlot: slot, in: binder).count == 1,
              let occupant = item(atSlot: slot, in: binder),
              occupant.cardVariant == .normal,
              unsortedQuantity(for: card) > 0 else { return nil }
        return occupant
    }

    /// Swaps a foil into the pocket its normal copy holds; the normal goes to Unsorted.
    /// Only ever done when the collector asks — auto-fill and scans never swap.
    @discardableResult
    func upgradeToFoil(_ card: LorcanaCard, in binder: StorageContainer) -> Bool {
        guard let context = modelContext,
              let occupant = upgradeTarget(for: card, in: binder),
              let slot = occupant.slotIndex else { return false }
        binder.items?.removeAll { $0.id == occupant.id }
        context.delete(occupant)
        let foil = StoredCard(from: card, quantity: 1, slotIndex: slot)
        context.insert(foil)
        foil.container = binder
        save()
        Analytics.send(.storageCardsStored(count: 1, kind: binder.kind.rawValue, source: "foilUpgrade"))
        return true
    }

    private func printings(for setName: String) -> [Int: CardVariant] {
        if let cached = printingsCache[setName], !cached.isEmpty { return cached }
        let printings = catalogPrintings(setName)
        printingsCache[setName] = printings
        return printings
    }

    /// Whether a card is allowed in this container at all. Set checklist binders only
    /// take cards from their set; everything else takes anything.
    func accepts(_ card: LorcanaCard, in container: StorageContainer) -> Bool {
        container.linkedSetName == nil || setPocket(for: card, in: container) != nil
    }

    /// Whether at least one copy of this card could go in right now: allowed, room left,
    /// and — for set binders — its numbered pocket still empty.
    func canAccept(_ card: LorcanaCard, in container: StorageContainer) -> Bool {
        guard accepts(card, in: container),
              !isFull(container) || heldPocket(for: card, in: container) != nil else { return false }
        if container.linkedSetName != nil, let slot = setPocket(for: card, in: container) {
            return item(atSlot: slot, in: container) == nil
        }
        return true
    }

    /// Why a card can't go in a container, for disabled rows. Nil when it can.
    func refusal(for card: LorcanaCard, in container: StorageContainer) -> String? {
        if !accepts(card, in: container) {
            return String(localized: "Only \(container.linkedSetName ?? "") cards")
        }
        if isFull(container), heldPocket(for: card, in: container) == nil { return String(localized: "Full") }
        if !canAccept(card, in: container) {
            if upgradeTarget(for: card, in: container) != nil {
                return String(localized: "Pocket #\(card.cardNumber ?? 0) has the normal copy")
            }
            return String(localized: "Pocket #\(card.cardNumber ?? 0) is taken")
        }
        return nil
    }

    /// Stores one copy in a specific pocket. Fails if the pocket is taken or no copy is unsorted.
    @discardableResult
    func place(_ card: LorcanaCard, atSlot slot: Int, in binder: StorageContainer) -> Bool {
        guard let context = modelContext,
              binder.binderLayout.contains(slot: slot),
              item(atSlot: slot, in: binder) == nil,
              binder.linkedSetName == nil || setPocket(for: card, in: binder) == slot,
              unsortedQuantity(for: card) > 0 else { return false }
        putInPocket(card, slot: slot, binder: binder, context: context)
        save()
        Analytics.send(.storageCardsStored(count: 1, kind: binder.kind.rawValue, source: "pocket"))
        return true
    }

    /// Fills one pocket from the catalog, adding a copy to the collection first when
    /// none is unsorted. Nothing is added unless the card can go in this pocket.
    @discardableResult
    func placeAddingToCollection(
        _ card: LorcanaCard,
        atSlot slot: Int,
        in binder: StorageContainer,
        collection: CollectionManager
    ) -> Bool {
        guard binder.binderLayout.contains(slot: slot),
              item(atSlot: slot, in: binder) == nil,
              binder.linkedSetName == nil || setPocket(for: card, in: binder) == slot else { return false }
        if unsortedQuantity(for: card) == 0 {
            collection.addCard(card, source: "storage")
        }
        return place(card, atSlot: slot, in: binder)
    }

    /// Moves a pocket's cards (the whole stack) to another pocket, swapping if that
    /// pocket is occupied.
    func moveItem(_ item: StoredCard, toSlot slot: Int) {
        guard let binder = item.container, binder.binderLayout.contains(slot: slot),
              let origin = item.slotIndex, origin != slot else { return }
        let moving = items(atSlot: origin, in: binder)
        for occupant in items(atSlot: slot, in: binder) {
            occupant.slotIndex = origin
        }
        for copy in moving {
            copy.slotIndex = slot
        }
        releaseHeldPocket(slot, in: binder)
        save()
    }

    /// Closes every gap so cards sit in consecutive pockets, preserving order.
    func compact(_ binder: StorageContainer) {
        let items = binder.items ?? []
        // One entry per pocket, so a stack doesn't count as several pockets.
        let map = BinderLayout.compactionMap(
            occupied: Array(Set(items.compactMap(\.slotIndex))),
            held: heldSlots(in: binder)
        )
        for item in items {
            if let slot = item.slotIndex, let newSlot = map[slot] {
                item.slotIndex = newSlot
            }
        }
        save()
    }

    /// Works out what auto-fill would put in `binder` from the unsorted copies of `cards`.
    func autoFillPlan(
        for binder: StorageContainer,
        with cards: [LorcanaCard],
        order: BinderSortOrder,
        setOrder: [String: Int],
        options: AutoFillOptions = AutoFillOptions()
    ) -> AutoFillPlan {
        let unsorted = unsortedQuantitiesByIdentity()
        var seen: Set<String> = []
        let available = cards.filter { card in
            let key = CollectionManager.identityKey(for: card)
            return (unsorted[key] ?? 0) > 0 && seen.insert(key).inserted
        }
        let sorted = order.sorted(available, setOrder: setOrder)

        if binder.linkedSetName != nil {
            return .checklist(sorted: sorted, occupied: occupiedSlots(in: binder), prefersFoil: options.prefersFoil) {
                setPocket(for: $0, in: binder)
            }
        }
        let sets = Set(sorted.map(\.setName))
        let gapSet = options.leavesGapsForMissing && order == .setNumber && sets.count == 1 ? sets.first : nil
        return .openBinder(
            sorted: sorted,
            copies: unsorted,
            inBinder: (binder.items ?? []).map(\.toLorcanaCard),
            placeholders: binder.placeholders,
            options: options,
            gapSet: gapSet,
            printings: gapSet.map { printings(for: $0) } ?? [:]
        )
    }

    /// Free pockets the plan uses up; a card going to the pocket kept for it needs none.
    func pocketsNeeded(for plan: AutoFillPlan, in binder: StorageContainer) -> Int {
        guard !binder.placeholders.isEmpty else { return plan.steps.count }
        return plan.steps.count - Set(plan.cards.compactMap { heldPocket(for: $0, in: binder) }).count
    }

    /// Fills free pockets with unsorted copies of `cards`, in the chosen order, from
    /// `start` on. Gaps left for missing cards become pockets kept for them.
    /// Returns the cards that were placed, in placement order, for the drop-in animation.
    @discardableResult
    func autoFill(
        _ binder: StorageContainer,
        with cards: [LorcanaCard],
        order: BinderSortOrder,
        setOrder: [String: Int],
        options: AutoFillOptions = AutoFillOptions(),
        startingAt start: Int? = nil
    ) -> [StoredCard] {
        guard let context = modelContext, binder.kind.usesSlots else { return [] }
        let plan = autoFillPlan(for: binder, with: cards, order: order, setOrder: setOrder, options: options)
        var occupied = occupiedSlots(in: binder)
        var placed: [StoredCard] = []
        // Collected here and saved at the end, so each gap doesn't rewrite the binder.
        var gaps: [PocketPlaceholder] = []

        for step in plan.steps {
            switch step {
            case .place(let card):
                guard let slot = preferredSlot(for: card, in: binder, occupied: occupied, startingAt: start) else { continue }
                placed.append(putInPocket(card, slot: slot, binder: binder, context: context))
                occupied.insert(slot)
            case .gap(let setName, let number):
                guard let slot = binder.binderLayout.firstEmptySlot(
                    occupied: occupied.union(heldSlots(in: binder)),
                    startingAt: start ?? 0
                ) else { continue }
                gaps.append(PocketPlaceholder(slot: slot, setName: setName, cardNumber: number))
                occupied.insert(slot)
            }
        }

        guard !placed.isEmpty || !gaps.isEmpty else { return [] }
        if !gaps.isEmpty { binder.placeholders += gaps }
        save()
        Analytics.send(.storageBinderAutoFilled(count: placed.count, order: order.rawValue))
        return placed
    }

    /// Adds sheets to a binder (e.g. when auto-fill runs out of room).
    func addSheets(_ count: Int, to binder: StorageContainer) {
        binder.sheetCount += max(0, count)
        save()
    }

    /// After a binder shrinks, moves cards from pockets that no longer exist into free
    /// pockets (a stack stays together), or back to Unsorted if there's no room.
    private func relocateOutOfRangeItems(in binder: StorageContainer) {
        guard let context = modelContext else { return }
        let layout = binder.binderLayout
        let items = binder.items ?? []
        if binder.placeholders.contains(where: { !layout.contains(slot: $0.slot) }) {
            binder.placeholders.removeAll { !layout.contains(slot: $0.slot) }
        }
        var occupied = Set(items.compactMap(\.slotIndex).filter { layout.contains(slot: $0) })
            .union(heldSlots(in: binder))
        let stranded = Dictionary(grouping: items.filter { $0.slotIndex.map { !layout.contains(slot: $0) } ?? false }) {
            $0.slotIndex ?? 0
        }
        for slot in stranded.keys.sorted() {
            let stack = stranded[slot] ?? []
            // A checklist card has exactly one valid pocket, so it goes back to Unsorted.
            if binder.linkedSetName == nil, let free = layout.firstEmptySlot(occupied: occupied) {
                stack.forEach { $0.slotIndex = free }
                occupied.insert(free)
            } else {
                let ids = Set(stack.map(\.id))
                binder.items?.removeAll { ids.contains($0.id) }
                stack.forEach { context.delete($0) }
            }
        }
    }

    // MARK: - Reconciliation

    /// Called when the owned count of a card changes. If more copies are stored than
    /// owned, trims the most recently stored copies. Returns what was trimmed so the UI
    /// can say where the copies were taken from.
    @discardableResult
    func reconcile(_ card: LorcanaCard, ownedQuantity: Int) -> [StorageAllocation] {
        let key = CollectionManager.identityKey(for: card)
        let before = locations(for: card)
        let excess = (storedQuantityByIdentity[key] ?? 0) - max(0, ownedQuantity)
        guard excess > 0 else { return [] }

        let rows = (itemsByIdentity[key] ?? []).sorted { $0.dateStored > $1.dateStored }
        removeCopies(excess, from: rows)
        save()

        let after = Dictionary(uniqueKeysWithValues: locations(for: card).map { ($0.containerId, $0.quantity) })
        return before.compactMap { allocation in
            let removed = allocation.quantity - (after[allocation.containerId] ?? 0)
            guard removed > 0 else { return nil }
            return StorageAllocation(
                containerId: allocation.containerId,
                containerName: allocation.containerName,
                kind: allocation.kind,
                quantity: removed,
                pockets: []
            )
        }
    }

    /// Trims over-stored cards across the whole collection (launch, after imports).
    ///
    /// Cards with **no** collection row are left alone: after a fresh install CloudKit can
    /// deliver storage rows before the collection rows they belong to, and trimming then
    /// would wipe the collector's storage. Real removals go through `reconcile(_:ownedQuantity:)`.
    func reconcileAll() {
        guard !itemsByIdentity.isEmpty, let owned = ownedQuantitiesByIdentity() else { return }

        var changed = false
        for (key, items) in itemsByIdentity {
            guard let ownedCount = owned[key] else { continue }
            let stored = items.reduce(0) { $0 + $1.quantity }
            if stored > ownedCount {
                removeCopies(stored - ownedCount, from: items.sorted { $0.dateStored > $1.dateStored })
                changed = true
            }
        }
        if changed { save() }
    }

    private static func identityKey(for row: CollectedCard) -> String {
        let variant = row.variant ?? CardVariant.normal.rawValue
        if let uniqueId = row.uniqueId, !uniqueId.isEmpty {
            return "\(uniqueId)|\(variant)"
        }
        return "\(row.name)|\(row.setName)|\(variant)"
    }

    // MARK: - Sync duplicates

    /// Two devices storing the same card while offline can leave duplicate rows once
    /// CloudKit merges them. In boxes, duplicates of one card fold into the larger count
    /// (matching `DeckManager.mergeDuplicateDeckCards`). In binders, copies of the same
    /// card may share a pocket (a stack), but when two different cards claim one pocket
    /// the earliest keeps it and the later card's copies move to a free pocket together.
    func mergeDuplicateStoredCards() {
        guard let context = modelContext,
              let allContainers = try? context.fetch(FetchDescriptor<StorageContainer>()) else { return }

        var didChange = false
        for container in allContainers {
            let items = container.items ?? []
            guard items.count > 1 else { continue }

            if container.kind.usesSlots {
                let layout = container.binderLayout
                var stackBySlot: [Int: String] = [:]
                // Where each displaced stack went, so its other copies follow it.
                var relocated: [String: Int] = [:]
                var allOccupied = Set(items.compactMap(\.slotIndex)).union(heldSlots(in: container))
                for item in items.sorted(by: { $0.dateStored < $1.dateStored }) {
                    guard let slot = item.slotIndex else { continue }
                    let key = item.stackKey
                    guard let owner = stackBySlot[slot] else {
                        stackBySlot[slot] = key
                        continue
                    }
                    guard owner != key else { continue }
                    didChange = true
                    let displaced = "\(slot)|\(key)"
                    if let target = relocated[displaced] ?? layout.firstEmptySlot(occupied: allOccupied) {
                        item.slotIndex = target
                        relocated[displaced] = target
                        stackBySlot[target] = key
                        allOccupied.insert(target)
                    } else {
                        container.items?.removeAll { $0.id == item.id }
                        context.delete(item)
                    }
                }
            } else {
                let groups = Dictionary(grouping: items) { item in
                    "\(item.identityKey)|\(item.originContainerId?.uuidString ?? "")|\(item.originSlot.map(String.init) ?? "")"
                }
                for (_, rows) in groups where rows.count > 1 {
                    let sorted = rows.sorted { $0.dateStored < $1.dateStored }
                    let survivor = sorted[0]
                    for duplicate in sorted.dropFirst() {
                        survivor.quantity = max(survivor.quantity, duplicate.quantity)
                        container.items?.removeAll { $0.id == duplicate.id }
                        context.delete(duplicate)
                        didChange = true
                    }
                }
            }
        }

        if didChange {
            try? context.save()
        }
    }

    // MARK: - Reset

    /// Used by Settings → Delete All Data.
    func deleteAll() {
        guard let context = modelContext else { return }
        for container in (try? context.fetch(FetchDescriptor<StorageContainer>())) ?? [] {
            context.delete(container)
        }
        containers = []
        save()
    }
}

// MARK: - Pockets kept empty

extension StorageManager {
    /// Pockets that automatic placement must leave alone.
    func heldSlots(in binder: StorageContainer) -> Set<Int> {
        guard binder.kind.usesSlots, binder.linkedSetName == nil else { return [] }
        return Set(binder.placeholders.map(\.slot))
    }

    /// The pocket being kept for exactly this card, if any.
    func heldPocket(for card: LorcanaCard, in binder: StorageContainer) -> Int? {
        guard binder.kind.usesSlots, binder.linkedSetName == nil else { return nil }
        return binder.placeholders.first { $0.isFor(card) }?.slot
    }

    /// The card each kept pocket is waiting for, to show as a ghost, keyed by slot.
    func awaitedCards(in binder: StorageContainer) -> [Int: LorcanaCard] {
        guard binder.linkedSetName == nil else { return [:] }
        var awaited: [Int: LorcanaCard] = [:]
        for (setName, placeholders) in Dictionary(grouping: binder.placeholders, by: \.setName) {
            guard let setName else { continue }
            let cards = SetsDataManager.shared.getCardsForSet(setName)
            for placeholder in placeholders {
                awaited[placeholder.slot] = cards.first(where: placeholder.isFor)
            }
        }
        return awaited
    }

    /// Keeps an empty pocket empty, or frees it up again.
    func toggleHeldPocket(_ slot: Int, in binder: StorageContainer) {
        guard binder.linkedSetName == nil,
              binder.binderLayout.contains(slot: slot),
              item(atSlot: slot, in: binder) == nil else { return }
        if heldSlots(in: binder).contains(slot) {
            releaseHeldPocket(slot, in: binder)
        } else {
            binder.placeholders.append(PocketPlaceholder(slot: slot))
        }
        save()
    }

    private func releaseHeldPocket(_ slot: Int, in binder: StorageContainer) {
        guard binder.placeholders.contains(where: { $0.slot == slot }) else { return }
        binder.placeholders.removeAll { $0.slot == slot }
    }
}

// MARK: - Pocket stacks

/// A binder pocket can hold several copies of one card — e.g. "3 normal, 1 foil" —
/// for collectors who don't give each copy its own pocket. Auto-fill, scans and Put
/// Away still take empty pockets; stacking is only ever done from the pocket itself.
extension StorageManager {
    /// Cards with the same key may share a pocket: normal and foil copies of one card
    /// stack together; any other printing only stacks with itself.
    nonisolated static func stackKey(for card: LorcanaCard) -> String {
        let base = card.uniqueId.flatMap { $0.isEmpty ? nil : $0 } ?? "\(card.name)|\(card.setName)"
        switch card.variant {
        case .normal, .foil: return "\(base)|standard"
        default: return "\(base)|\(card.variant.rawValue)"
        }
    }

    /// The printings of `card` that may go in this pocket: normal and foil for a
    /// standard card (unless a set binder gives the foil its own pocket), otherwise
    /// just the card's own printing.
    func stackPrintings(of card: LorcanaCard, atSlot slot: Int, in binder: StorageContainer) -> [LorcanaCard] {
        let candidates: [LorcanaCard] = switch card.variant {
        case .normal, .foil: [card.withVariant(.normal), card.withVariant(.foil)]
        default: [card]
        }
        return candidates.filter { binder.linkedSetName == nil || setPocket(for: $0, in: binder) == slot }
    }

    /// Copies of exactly this printing in one pocket.
    func stackCount(of card: LorcanaCard, atSlot slot: Int, in binder: StorageContainer) -> Int {
        let key = CollectionManager.identityKey(for: card)
        return items(atSlot: slot, in: binder).filter { $0.identityKey == key }.count
    }

    /// Sets how many copies of one printing sit in a pocket. Copies come from (and go
    /// back to) Unsorted, so the count can't exceed what's in the pocket plus what's
    /// unsorted. A pocket holding a different card is left alone. Returns the new count.
    @discardableResult
    func setStackCount(_ count: Int, of card: LorcanaCard, atSlot slot: Int, in binder: StorageContainer) -> Int {
        let current = stackCount(of: card, atSlot: slot, in: binder)
        guard let context = modelContext,
              binder.kind.usesSlots,
              binder.binderLayout.contains(slot: slot),
              stackPrintings(of: card, atSlot: slot, in: binder).contains(where: { $0.variant == card.variant }),
              items(atSlot: slot, in: binder).allSatisfy({ $0.stackKey == Self.stackKey(for: card) }) else { return current }

        let target = min(max(0, count), current + unsortedQuantity(for: card))
        guard target != current else { return current }

        if target > current {
            for _ in current..<target {
                putInPocket(card, slot: slot, binder: binder, context: context)
            }
        } else {
            let key = CollectionManager.identityKey(for: card)
            let newestFirst = items(atSlot: slot, in: binder)
                .filter { $0.identityKey == key }
                .sorted { $0.dateStored > $1.dateStored }
            removeCopies(current - target, from: newestFirst)
        }
        save()
        if target > current {
            Analytics.send(.storageCardsStored(count: target - current, kind: binder.kind.rawValue, source: "pocketStack"))
        }
        return target
    }

    /// Takes every copy out of one pocket (they become Unsorted).
    func emptyPocket(atSlot slot: Int, in binder: StorageContainer) {
        let stack = items(atSlot: slot, in: binder)
        guard !stack.isEmpty else { return }
        removeCopies(stack.count, from: stack)
        save()
    }

    /// The card each occupied pocket holds, keyed by slot.
    func stackKeysBySlot(in binder: StorageContainer) -> [Int: String] {
        var keys: [Int: String] = [:]
        for item in binder.items ?? [] {
            if let slot = item.slotIndex, keys[slot] == nil {
                keys[slot] = item.stackKey
            }
        }
        return keys
    }

    /// Puts a whole stack (one row per copy, all the same card) into a single empty
    /// pocket. All or nothing: false when no one pocket can take every copy, and then
    /// nothing is inserted. Doesn't save.
    func insertStack(_ cards: [LorcanaCard], into binder: StorageContainer) -> Bool {
        guard let context = modelContext, binder.kind.usesSlots, let first = cards.first else { return false }
        let occupied = occupiedSlots(in: binder)
        let slot: Int?
        if binder.linkedSetName != nil {
            slot = setPocket(for: first, in: binder).flatMap { pocket in
                !occupied.contains(pocket) && cards.allSatisfy { setPocket(for: $0, in: binder) == pocket } ? pocket : nil
            }
        } else {
            // Together in the pocket kept for this card, else the first free one.
            slot = preferredSlot(for: first, in: binder, occupied: occupied)
        }
        guard let slot else { return false }
        for card in cards {
            putInPocket(card, slot: slot, binder: binder, context: context)
        }
        return true
    }
}

// MARK: - Built decks

/// A deck is "built" when a deck box is linked to it. Its cards physically move into
/// that box, so storage stays the single source of truth for where every copy is.
extension StorageManager {
    func deckBox(for deckId: UUID) -> StorageContainer? {
        containers.first { $0.linkedDeckId == deckId }
    }

    func isBuilt(_ deck: Deck) -> Bool {
        deckBox(for: deck.id) != nil
    }

    /// Deck boxes not holding a deck, which a new build can use.
    var availableDeckBoxes: [StorageContainer] {
        containers.filter { $0.kind == .deckBox && $0.linkedDeckId == nil }
    }

    /// Name of the deck a box holds, for labels.
    func deckName(for deckId: UUID) -> String? {
        guard let context = modelContext else { return nil }
        var descriptor = FetchDescriptor<Deck>(predicate: #Predicate { $0.id == deckId })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first?.name
    }

    /// Makes a new deck box for a deck, bypassing the free limit.
    @discardableResult
    func createDeckBox(for deck: Deck) -> StorageContainer? {
        let color = deck.deckInkColors.first.flatMap { StorageCoverColor(rawValue: $0.rawValue.lowercased()) } ?? .midnight
        return createContainer(name: deck.name, kind: .deckBox) { box in
            box.coverColor = color
            box.linkedDeckId = deck.id
            box.capacity = max(box.capacity ?? 0, deck.totalCards)
        }
    }

    func link(_ box: StorageContainer, to deck: Deck) {
        box.linkedDeckId = deck.id
        if let capacity = box.capacity, capacity < deck.totalCards {
            box.capacity = deck.totalCards
        }
        save()
    }

    /// Stops a box holding a deck without moving any cards (used when a deck is deleted).
    func unlinkDeck(_ deckId: UUID) {
        for box in containers where box.linkedDeckId == deckId {
            box.linkedDeckId = nil
        }
        save()
    }

    /// How much of the deck is in its box — cheap enough to show on every render
    /// (unlike `pullPlan`, it doesn't look anywhere but the box).
    func deckProgress(_ deck: Deck, in box: StorageContainer) -> (inBox: Int, total: Int) {
        var boxRemaining: [String: Int] = [:]
        for item in box.items ?? [] {
            boxRemaining[item.identityKey, default: 0] += item.quantity
        }
        var inBox = 0
        var total = 0
        for deckCard in deck.cards ?? [] {
            var need = deckCard.quantity
            total += need
            for candidate in Self.interchangeableVariants(of: deckCard.toLorcanaCard) where need > 0 {
                let key = CollectionManager.identityKey(for: candidate)
                let have = min(need, boxRemaining[key] ?? 0)
                boxRemaining[key, default: 0] -= have
                need -= have
                inBox += have
            }
        }
        return (inBox, total)
    }

    // MARK: Planning

    /// Where to find every copy the deck still needs. Prefers Unsorted, then binders and
    /// boxes in shelf order, and never takes cards out of another built deck's box.
    /// A normal card in the deck can be filled by a foil of the same card and vice versa.
    func pullPlan(for deck: Deck, into box: StorageContainer) -> DeckPullPlan {
        var plan = DeckPullPlan()
        let sources = containers.filter { $0.linkedDeckId == nil && $0.id != box.id }
        let unsorted = unsortedQuantitiesByIdentity()

        var boxRemaining: [String: Int] = [:]
        for item in box.items ?? [] {
            boxRemaining[item.identityKey, default: 0] += item.quantity
        }
        var unsortedRemaining = unsorted
        var takenItems: Set<UUID> = []
        var takenFromBoxRows: [UUID: Int] = [:]

        for deckCard in (deck.cards ?? []).sorted(by: { ($0.cost, $0.name) < ($1.cost, $1.name) }) {
            let wanted = deckCard.toLorcanaCard
            var need = deckCard.quantity
            plan.total += need
            let candidates = Self.interchangeableVariants(of: wanted)

            // Already in the box.
            for candidate in candidates where need > 0 {
                let key = CollectionManager.identityKey(for: candidate)
                let have = min(need, boxRemaining[key] ?? 0)
                boxRemaining[key, default: 0] -= have
                need -= have
                plan.inBox += have
            }

            // Unsorted copies.
            for candidate in candidates where need > 0 {
                let key = CollectionManager.identityKey(for: candidate)
                let take = min(need, unsortedRemaining[key] ?? 0)
                guard take > 0 else { continue }
                unsortedRemaining[key, default: 0] -= take
                need -= take
                plan.pulls.append(.init(
                    card: candidate, sourceId: nil, sourceName: String(localized: "Unsorted"),
                    sourceKind: nil, quantity: take, slots: [], pockets: []
                ))
            }

            // Binders and boxes.
            for container in sources where need > 0 {
                for candidate in candidates where need > 0 {
                    let key = CollectionManager.identityKey(for: candidate)
                    let rows = (container.items ?? []).filter { $0.identityKey == key }
                    if container.kind.usesSlots {
                        let free = rows.filter { !takenItems.contains($0.id) }
                            .sorted { ($0.slotIndex ?? 0) < ($1.slotIndex ?? 0) }
                            .prefix(need)
                        guard !free.isEmpty else { continue }
                        free.forEach { takenItems.insert($0.id) }
                        let slots = free.compactMap(\.slotIndex)
                        let layout = container.binderLayout
                        need -= free.count
                        plan.pulls.append(.init(
                            card: candidate, sourceId: container.id, sourceName: container.name,
                            sourceKind: container.kind, quantity: free.count, slots: slots,
                            // Copies from one stacked pocket share a pocket label.
                            pockets: Array(Set(slots)).sorted().map {
                                let position = layout.position(of: $0)
                                return .init(page: position.page + 1, pocket: position.pocket + 1)
                            }
                        ))
                    } else {
                        var take = 0
                        for row in rows where need > take {
                            let left = row.quantity - (takenFromBoxRows[row.id] ?? 0)
                            let used = min(left, need - take)
                            takenFromBoxRows[row.id, default: 0] += used
                            take += used
                        }
                        guard take > 0 else { continue }
                        need -= take
                        plan.pulls.append(.init(
                            card: candidate, sourceId: container.id, sourceName: container.name,
                            sourceKind: container.kind, quantity: take, slots: [], pockets: []
                        ))
                    }
                }
            }

            if need > 0 {
                plan.missing.append(.init(card: wanted, quantity: need))
            }
        }
        return plan
    }

    /// Normal and foil copies of a card are interchangeable in a deck; other printings aren't.
    static func interchangeableVariants(of card: LorcanaCard) -> [LorcanaCard] {
        switch card.variant {
        case .normal: [card, card.withVariant(.foil)]
        case .foil: [card, card.withVariant(.normal)]
        default: [card]
        }
    }

    // MARK: Pulling

    /// Moves one planned pull into the deck box, remembering where each copy came from.
    /// Returns how many copies moved (fewer if the box filled up or things changed).
    @discardableResult
    func pull(_ pull: DeckPullPlan.Pull, into box: StorageContainer) -> Int {
        guard let context = modelContext else { return 0 }
        var room = freeSpace(in: box) ?? .max
        var moved = 0

        func addToBox(_ copies: Int, origin: UUID?, slot: Int?) {
            let key = CollectionManager.identityKey(for: pull.card)
            if let existing = (box.items ?? []).first(where: {
                $0.identityKey == key && $0.originContainerId == origin && $0.originSlot == slot
            }) {
                existing.quantity += copies
            } else {
                let item = StoredCard(from: pull.card, quantity: copies)
                item.originContainerId = origin
                item.originSlot = slot
                context.insert(item)
                item.container = box
            }
        }

        if let sourceId = pull.sourceId {
            guard let source = containers.first(where: { $0.id == sourceId }) else { return 0 }
            let key = CollectionManager.identityKey(for: pull.card)
            let rows = (source.items ?? []).filter { $0.identityKey == key }
            if source.kind.usesSlots {
                for row in rows where pull.slots.contains(row.slotIndex ?? -1) && room > 0 && moved < pull.quantity {
                    addToBox(1, origin: source.id, slot: row.slotIndex)
                    source.items?.removeAll { $0.id == row.id }
                    context.delete(row)
                    moved += 1
                    room -= 1
                }
            } else {
                let wanted = min(pull.quantity, room)
                let available = rows.reduce(0) { $0 + $1.quantity }
                moved = min(wanted, available)
                guard moved > 0 else { return 0 }
                removeCopies(moved, from: rows)
                addToBox(moved, origin: source.id, slot: nil)
            }
        } else {
            moved = min(pull.quantity, room, unsortedQuantity(for: pull.card))
            guard moved > 0 else { return 0 }
            addToBox(moved, origin: nil, slot: nil)
        }

        save()
        return moved
    }

    /// Pulls everything in the plan. Returns copies moved.
    @discardableResult
    func pullAll(_ plan: DeckPullPlan, into box: StorageContainer) -> Int {
        plan.pulls.reduce(0) { $0 + pull($1, into: box) }
    }

    // MARK: Taking apart

    /// Empties a deck box and turns its deck back into an idea. With `returnToOrigins`,
    /// each copy goes back to the pocket or box it was pulled from when there's room;
    /// everything else becomes Unsorted.
    @discardableResult
    func takeApart(_ box: StorageContainer, returnToOrigins: Bool) -> (returned: Int, unsorted: Int) {
        guard let context = modelContext else { return (0, 0) }
        var returned = 0
        var unsorted = 0

        for item in box.items ?? [] {
            var copies = item.quantity
            if returnToOrigins,
               let originId = item.originContainerId,
               let origin = containers.first(where: { $0.id == originId }),
               origin.id != box.id {
                let card = item.toLorcanaCard
                if origin.kind.usesSlots {
                    var stackBySlot = stackKeysBySlot(in: origin)
                    let key = Self.stackKey(for: card)
                    while copies > 0 {
                        // The original pocket takes it back if it's empty or holds the
                        // rest of the same card's stack.
                        let preferred = item.originSlot.flatMap { slot in
                            origin.binderLayout.contains(slot: slot) && (stackBySlot[slot] ?? key) == key ? slot : nil
                        }
                        // Checklist binders only take a card back into its own pocket.
                        let fallback = origin.linkedSetName == nil
                            ? origin.binderLayout.firstEmptySlot(occupied: Set(stackBySlot.keys).union(heldSlots(in: origin)))
                            : nil
                        guard let slot = preferred ?? fallback else { break }
                        putInPocket(card, slot: slot, binder: origin, context: context)
                        stackBySlot[slot] = key
                        copies -= 1
                        returned += 1
                    }
                } else {
                    let placed = insert(card, quantity: copies, into: origin)
                    copies -= placed
                    returned += placed
                }
            }
            unsorted += copies
            box.items?.removeAll { $0.id == item.id }
            context.delete(item)
        }

        box.linkedDeckId = nil
        save()
        return (returned, unsorted)
    }
}

// MARK: - Backup

extension StorageManager {
    /// What a restore put back.
    struct RestoreSummary: Equatable {
        var containers = 0
        var cards = 0
    }

    /// Every binder and box with its contents, for the JSON backup.
    func backupContainers() -> [InkwellBackup.Container] {
        containers.map(InkwellBackup.Container.init)
    }

    /// Recreates binders and boxes from a backup, after its cards have been imported.
    ///
    /// - Containers already here (same id — e.g. restoring onto the device that made
    ///   the backup) are left alone rather than duplicated.
    /// - Cards go back in their exact pockets, but never more copies than are owned;
    ///   anything the collection doesn't have stays out.
    /// - A deck box only re-links to its deck if that deck still exists.
    @discardableResult
    func restore(_ backup: [InkwellBackup.Container], deckExists: (UUID) -> Bool) -> RestoreSummary {
        guard let context = modelContext else { return RestoreSummary() }
        let existingIds = Set(containers.map(\.id))
        var room = ownedQuantitiesByIdentity() ?? [:]
        for (key, stored) in storedQuantityByIdentity {
            room[key, default: 0] -= stored
        }

        var summary = RestoreSummary()
        let toRestore = backup.filter { !existingIds.contains($0.id) }.sorted { $0.sortOrder < $1.sortOrder }
        for (offset, saved) in toRestore.enumerated() {
            let container = StorageContainer(name: saved.name, kind: StorageKind(rawValue: saved.kind) ?? .other)
            container.id = saved.id
            container.coverStyle = saved.coverStyle
            container.colorName = saved.colorName
            container.sortOrder = containers.count + offset
            container.notes = saved.notes
            container.pocketsPerPage = saved.pocketsPerPage
            container.sheetCount = saved.sheetCount
            container.isDoubleSided = saved.isDoubleSided
            container.capacity = saved.capacity
            container.linkedSetName = saved.linkedSetName
            container.hasFoilPockets = saved.hasFoilPockets
            container.linkedDeckId = saved.linkedDeckId.flatMap { deckExists($0) ? $0 : nil }
            context.insert(container)
            summary.containers += 1

            let totalSlots = container.binderLayout.totalSlots
            var stackBySlot: [Int: String] = [:]
            for item in saved.items {
                let card = item.card
                let key = CollectionManager.identityKey(for: card)
                let copies = min(item.quantity, room[key, default: 0])
                guard copies > 0 else { continue }
                if container.kind.usesSlots {
                    // A pocket that no longer exists, or holds a different card, can't be refilled.
                    let stack = Self.stackKey(for: card)
                    guard let slot = item.slotIndex, slot < totalSlots, (stackBySlot[slot] ?? stack) == stack else { continue }
                    stackBySlot[slot] = stack
                }
                let row = StoredCard(from: card, quantity: copies, slotIndex: container.kind.usesSlots ? item.slotIndex : nil)
                row.originContainerId = item.originContainerId
                row.originSlot = item.originSlot
                row.container = container
                context.insert(row)
                room[key, default: 0] -= copies
                summary.cards += copies
            }
            container.placeholders = (saved.placeholders ?? []).filter {
                container.binderLayout.contains(slot: $0.slot) && stackBySlot[$0.slot] == nil
            }
        }

        guard summary.containers > 0 else { return summary }
        try? context.save()
        loadContainers()
        return summary
    }
}
