//
//  StartPocketPicker.swift
//  Inkwell Keeper
//
//  Chooses the pocket a bulk add or auto-fill starts from. Nil means the first empty one.
//

import SwiftUI

struct StartPocketPicker: View {
    let layout: BinderLayout
    @Binding var start: Int?

    var body: some View {
        Picker("Start at", selection: page) {
            Text("First empty pocket").tag(Int?.none)
            ForEach(0..<layout.pageCount, id: \.self) { page in
                Text("Page \(page + 1)").tag(Optional(page))
            }
        }
        if start != nil {
            Picker("Pocket", selection: pocket) {
                ForEach(0..<layout.pocketsPerPage, id: \.self) { pocket in
                    Text("Pocket \(pocket + 1)").tag(pocket)
                }
            }
        }
    }

    private var page: Binding<Int?> {
        Binding {
            start.map { layout.position(of: $0).page }
        } set: { page in
            start = page.map { layout.slot(page: $0, pocket: 0) }
        }
    }

    private var pocket: Binding<Int> {
        Binding {
            start.map { layout.position(of: $0).pocket } ?? 0
        } set: { pocket in
            guard let start else { return }
            self.start = layout.slot(page: layout.position(of: start).page, pocket: pocket)
        }
    }
}
