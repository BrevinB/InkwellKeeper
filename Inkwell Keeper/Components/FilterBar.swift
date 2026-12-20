//
//  FilterBar.swift
//  Inkwell Keeper
//
//  Created by Brevin Blalock on 9/1/25.
//

import SwiftUI

struct FilterBar: View {
    @Binding var filters: CardListFilter
    @Binding var sortOption: SortOption
    /// Sets and franchises to offer (only those present in the list being filtered).
    var setOptions: [String] = []
    var franchiseOptions: [String] = []
    /// Card Search has no meaningful sort, so it hides the menu.
    var showsSort = true

    @State private var isExpanded = false

    var body: some View {
        VStack(spacing: 8) {
            // Collapsed header row - always visible
            HStack(spacing: 12) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .font(.body)

                        Text("Filters")
                            .font(.subheadline)

                        if filters.hasActiveFilters {
                            Text("\(filters.activeCount)")
                                .font(.caption2)
                                .bold()
                                .foregroundStyle(.black)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Color.lorcanaGold))
                        }

                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.caption)
                    }
                    .foregroundStyle(filters.hasActiveFilters ? .lorcanaGold : .gray)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.lorcanaDark.opacity(0.6))
                    )
                }
                // Keep its natural width so "Filters" never wraps onto two lines.
                .fixedSize()

                Spacer()

                if showsSort {
                    Menu {
                        ForEach(SortOption.allCases, id: \.self) { option in
                            Button {
                                sortOption = option
                            } label: {
                                HStack {
                                    Text(option.displayName)
                                    if sortOption == option {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.arrow.down")
                            Text(sortOption.displayName)
                                .font(.caption)
                        }
                        .foregroundStyle(.lorcanaGold)
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.lorcanaDark.opacity(0.6))
                        )
                    }
                    .fixedSize()
                }
            }

            // Active filter pills (when collapsed), on their own row so they never
            // squeeze the Filters and Sort buttons on narrow phones
            if !isExpanded && filters.hasActiveFilters {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        if filters.type != .all {
                            activeFilterPill(filters.type.displayName, color: .blue) { filters.type = .all }
                        }
                        if filters.ink != .all {
                            activeFilterPill(filters.ink.displayName, color: filters.ink.color) { filters.ink = .all }
                        }
                        if filters.variant != .all {
                            activeFilterPill(filters.variant.displayName, color: variantColor(filters.variant)) {
                                filters.variant = .all
                            }
                        }
                        if let rarity = filters.rarity {
                            activeFilterPill(rarity.displayName, color: rarity.color) { filters.rarity = nil }
                        }
                        if let setName = filters.setName {
                            activeFilterPill(setName, color: .teal) { filters.setName = nil }
                        }
                        if let franchise = filters.franchise {
                            activeFilterPill(franchise, color: .pink) { filters.franchise = nil }
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if isExpanded {
                VStack(spacing: 8) {
                    filterRow(label: "Type") {
                        ForEach(CardFilter.allCases, id: \.self) { filter in
                            FilterChip(title: filter.displayName, isSelected: filters.type == filter) {
                                filters.type = filter
                            }
                        }
                    }

                    filterRow(label: "Color") {
                        ForEach(InkColorFilter.allCases, id: \.self) { color in
                            ColorFilterChip(inkColor: color, isSelected: filters.ink == color) {
                                filters.ink = color
                            }
                        }
                    }

                    filterRow(label: "Variant") {
                        ForEach(VariantFilter.allCases, id: \.self) { variant in
                            VariantFilterChip(variant: variant, isSelected: filters.variant == variant) {
                                filters.variant = variant
                            }
                        }
                    }

                    filterRow(label: "Rarity") {
                        FilterChip(title: "All", isSelected: filters.rarity == nil) {
                            filters.rarity = nil
                        }
                        ForEach(CardRarity.allCases, id: \.self) { rarity in
                            FilterChip(title: rarity.displayName, isSelected: filters.rarity == rarity) {
                                filters.rarity = rarity
                            }
                        }
                    }

                    filterRow(label: "Set") {
                        FilterMenuChip(title: "Set", options: setOptions, selection: $filters.setName)
                    }

                    filterRow(label: "Franchise") {
                        FilterMenuChip(title: "Franchise", options: franchiseOptions, selection: $filters.franchise)
                    }

                    if filters.hasActiveFilters {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { filters.clear() }
                        } label: {
                            HStack {
                                Image(systemName: "xmark.circle")
                                Text("Clear All Filters")
                            }
                            .font(.caption)
                            .foregroundStyle(.red.opacity(0.8))
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(.top, 4)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    // MARK: - Helper Views

    private func filterRow<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text("\(label):")
                .font(.caption)
                .foregroundStyle(.gray)
                .frame(minWidth: 68, alignment: .leading)

            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    content()
                }
                .padding(.horizontal, 4)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func activeFilterPill(_ text: String, color: Color, onRemove: @escaping () -> Void) -> some View {
        HStack(spacing: 4) {
            Text(text)
                .font(.caption)
                .fontWeight(.medium)
                .lineLimit(1)

            Button("Remove \(text) filter", systemImage: "xmark.circle.fill", action: onRemove)
                .labelStyle(.iconOnly)
                .font(.caption)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(color.opacity(0.2))
                .overlay(
                    Capsule()
                        .stroke(color.opacity(0.5), lineWidth: 1)
                )
        )
    }

    private func variantColor(_ variant: VariantFilter) -> Color {
        switch variant {
        case .all: return .gray
        case .normal: return .white
        case .foil: return .lorcanaGold
        case .enchanted: return .purple
        case .promo: return .orange
        case .special: return .cyan
        }
    }
}

struct ColorFilterChip: View {
    let inkColor: InkColorFilter
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: inkColor.icon)
                    .font(.caption)

                if inkColor != .all {
                    Text(inkColor.displayName)
                        .font(.caption)
                        .fontWeight(.medium)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(isSelected ? inkColor.color.opacity(0.3) : Color.lorcanaDark.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(isSelected ? inkColor.color : Color.clear, lineWidth: 2)
                    )
            )
            .foregroundStyle(isSelected ? inkColor.color : .gray)
        }
        .buttonStyle(.plain)
    }
}

struct VariantFilterChip: View {
    let variant: VariantFilter
    let isSelected: Bool
    let action: () -> Void

    private var chipColor: Color {
        switch variant {
        case .all: return .gray
        case .normal: return .white
        case .foil: return .lorcanaGold
        case .enchanted: return .purple
        case .promo: return .orange
        case .special: return .cyan
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: variant.icon)
                    .font(.caption)

                if variant != .all {
                    Text(variant.displayName)
                        .font(.caption)
                        .fontWeight(.medium)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(isSelected ? chipColor.opacity(0.3) : Color.lorcanaDark.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(isSelected ? chipColor : Color.clear, lineWidth: 2)
                    )
            )
            .foregroundStyle(isSelected ? chipColor : .gray)
        }
        .buttonStyle(.plain)
    }
}

/// Three active filters on the narrowest iPhone — where "Filters" used to wrap to "Fi / lt".
#Preview("Active filters, narrow") {
    @Previewable @State var filters = CardListFilter(
        type: .character, ink: .amethyst, variant: .enchanted, franchise: "Frozen"
    )
    @Previewable @State var sort = SortOption.recentlyAdded
    FilterBar(
        filters: $filters,
        sortOption: $sort,
        setOptions: ["The First Chapter", "Hyperia City"],
        franchiseOptions: ["Frozen", "Moana"]
    )
    .padding(.horizontal)
    .frame(width: 320)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(LorcanaBackground())
}
