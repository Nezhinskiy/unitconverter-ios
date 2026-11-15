//
//  CategoriesView.swift
//  ConvertMe
//
//  Copyright (c) 2014+ Dmitry Brant
//

import ConvertMeKit
import SwiftUI

/// Lets the user choose which categories are shown in the category menu.
struct CategoriesView: View {
    @Environment(ConverterModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var selection: Set<String> = []

    var body: some View {
        NavigationStack {
            List(selection: $selection) {
                Section {
                    ForEach(model.allCategoryNames, id: \.self) { name in
                        Label(name, systemImage: model.catalog.category(named: name)?.symbolName ?? "square.grid.2x2")
                            .tag(name)
                    }
                } footer: {
                    if selection.isEmpty {
                        Text("Select at least one category.")
                            .foregroundStyle(.red)
                    } else {
                        Text("The selected categories are shown in the category menu.")
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Categories")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        model.setVisibleCategoryNames(selection)
                        dismiss()
                    }
                    .disabled(selection.isEmpty)
                }
                ToolbarItem(placement: .bottomBar) {
                    if selection.count == model.allCategoryNames.count {
                        Button("Deselect All") { selection = [] }
                    } else {
                        Button("Select All") { selection = Set(model.allCategoryNames) }
                    }
                }
            }
            .onAppear {
                selection = Set(model.visibleCategoryNames)
            }
        }
    }
}
