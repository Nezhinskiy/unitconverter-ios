//
//  CustomUnitsView.swift
//  ConvertMe
//
//  Copyright (c) 2022+ Dmitry Brant
//

import ConvertMeKit
import SwiftUI

/// Lists the user's custom units, and lets them add, edit and delete them.
struct CustomUnitsView: View {
    @Environment(ConverterModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var editorTarget: EditorTarget?
    @State private var unitPendingDeletion: CustomUnit?
    @State private var deletionError: CustomUnitError?

    enum EditorTarget: Identifiable {
        case new
        case edit(CustomUnit)

        var id: Int {
            switch self {
            case .new: -1
            case .edit(let unit): unit.id
            }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(model.customUnits.units) { unit in
                    Button {
                        editorTarget = .edit(unit)
                    } label: {
                        CustomUnitRow(unit: unit)
                    }
                    .tint(.primary)
                    .swipeActions(allowsFullSwipe: false) {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            requestDeletion(of: unit)
                        }
                        Button("Edit", systemImage: "pencil") {
                            editorTarget = .edit(unit)
                        }
                    }
                    .contextMenu {
                        Button("Edit", systemImage: "pencil") {
                            editorTarget = .edit(unit)
                        }
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            requestDeletion(of: unit)
                        }
                    }
                }
            }
            .overlay {
                if model.customUnits.units.isEmpty {
                    ContentUnavailableView {
                        Label("No Custom Units", systemImage: "ruler")
                    } description: {
                        Text("Define your own units, based on any existing unit.")
                    } actions: {
                        Button("Add Unit") { editorTarget = .new }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle("Custom Units")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Add Unit", systemImage: "plus") { editorTarget = .new }
                }
            }
            .sheet(item: $editorTarget) { target in
                editor(for: target)
                    .environment(model)
            }
            .confirmationDialog(
                unitPendingDeletion.map { "Delete “\($0.name)”?" } ?? "",
                isPresented: Binding(get: { unitPendingDeletion != nil }, set: { if !$0 { unitPendingDeletion = nil } }),
                titleVisibility: .visible,
                presenting: unitPendingDeletion
            ) { unit in
                Button("Delete Unit", role: .destructive) {
                    delete(unit)
                }
            } message: { unit in
                Text("Are you sure you want to delete “\(unit.name)”?")
            }
            .alert(
                "Unable to Delete Unit",
                isPresented: Binding(get: { deletionError != nil }, set: { if !$0 { deletionError = nil } }),
                presenting: deletionError
            ) { _ in
                Button("OK") {}
            } message: { error in
                Text(error.localizedDescription)
            }
        }
    }

    private func editor(for target: EditorTarget) -> CustomUnitEditor {
        switch target {
        case .new:
            let category = model.category
            return CustomUnitEditor(unit: nil, categoryIndex: category.index,
                                    baseUnitID: category.baseUnit?.id ?? category.units[0].id)
        case .edit(let unit):
            return CustomUnitEditor(unit: unit, categoryIndex: unit.categoryIndex, baseUnitID: unit.baseUnitID)
        }
    }

    private func requestDeletion(of unit: CustomUnit) {
        let dependents = model.customUnits.directDependents(of: unit.id)
        if dependents.isEmpty {
            unitPendingDeletion = unit
        } else {
            deletionError = .hasDependents(unitName: unit.name, dependentNames: dependents.map(\.name))
        }
    }

    private func delete(_ unit: CustomUnit) {
        do {
            try withAnimation {
                try model.deleteCustomUnit(id: unit.id)
            }
        } catch let error as CustomUnitError {
            deletionError = error
        } catch {
            assertionFailure("Unexpected error: \(error)")
        }
    }
}

private struct CustomUnitRow: View {
    @Environment(ConverterModel.self) private var model
    let unit: CustomUnit

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(unit.name)
                .font(.headline)
            if let base = model.baseUnit(of: unit) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "1 \(unit.name) = \(ValueFormatter.displayString(unit.baseUnitsPerUnit)) \(base.unit.name)")
                    Text(verbatim: "1 \(base.unit.name) = \(ValueFormatter.displayString(unit.multiplier)) \(unit.name)")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                Label(base.category.displayName, systemImage: base.category.symbolName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
