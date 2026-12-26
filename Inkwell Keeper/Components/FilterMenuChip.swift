//
//  FilterMenuChip.swift
//  Inkwell Keeper
//
//  A filter chip that opens a menu, for filters with too many values for a row of chips
//  (sets, franchises). Shows "All" or the chosen value.
//

import SwiftUI

struct FilterMenuChip: View {
    let title: String
    let options: [String]
    @Binding var selection: String?

    var body: some View {
        Menu {
            Button {
                selection = nil
            } label: {
                if selection == nil {
                    Label("All", systemImage: "checkmark")
                } else {
                    Text("All")
                }
            }
            Divider()
            ForEach(options, id: \.self) { option in
                Button {
                    selection = option
                } label: {
                    if selection == option {
                        Label(option, systemImage: "checkmark")
                    } else {
                        Text(option)
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(selection ?? "All")
                    .font(.caption)
                    .fontWeight(.medium)
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(selection != nil ? Color.lorcanaGold.opacity(0.3) : Color.lorcanaDark.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(selection != nil ? Color.lorcanaGold : Color.clear, lineWidth: 2)
                    )
            )
            .foregroundStyle(selection != nil ? .lorcanaGold : .gray)
        }
        .disabled(options.isEmpty)
        .accessibilityLabel("\(title): \(selection ?? "All")")
    }
}
