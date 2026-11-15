//
//  CustomUnitEditor.swift
//  ConvertMe
//
//  Copyright (c) 2022+ Dmitry Brant
//

import ConvertMeKit
import SwiftUI

/// A form for adding a new custom unit, or editing an existing one.
struct CustomUnitEditor: View {
    @Environment(ConverterModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    /// The unit being edited, or nil if a new unit is being added.
    let unit: CustomUnit?

    @State private var name: String
    @State private var categoryIndex: Int
    @State private var baseUnitID: Int
    @State private var multiplierText: String
    @State private var isShowingNiceTry = false
    @State private var saveError: CustomUnitError?
    @FocusState private var focusedField: Field?

    private enum Field {
        case name, multiplier
    }

    init(unit: CustomUnit?, categoryIndex: Int, baseUnitID: Int) {
        self.unit = unit
        _name = State(initialValue: unit?.name ?? "")
        _categoryIndex = State(initialValue: categoryIndex)
        _baseUnitID = State(initialValue: baseUnitID)
        _multiplierText = State(initialValue: unit.map { ValueFormatter.editableString($0.baseUnitsPerUnit) } ?? "1")
    }

    private var isEditing: Bool { unit != nil }

    private var category: UnitCategory { model.catalog[categoryIndex] }

    private var sortedCategories: [UnitCategory] {
        model.catalog.categories.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    /// The units that the custom unit can be based on. A unit can't be based on itself or on
    /// the units that depend on it.
    private var baseUnitChoices: [ConversionUnit] {
        let excluded = unit.map { model.customUnits.idsDepending(on: $0.id) } ?? []
        return category.units.filter { !excluded.contains($0.id) }
    }

    private var baseUnit: ConversionUnit? {
        baseUnitChoices.first { $0.id == baseUnitID }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var multiplier: Double? {
        ValueFormatter.parse(multiplierText).flatMap { $0 == 0 ? nil : $0 }
    }

    private var canSave: Bool {
        !trimmedName.isEmpty && multiplier != nil && baseUnit != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Name of unit", text: $name)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .focused($focusedField, equals: .name)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .multiplier }
                }

                Section {
                    Picker(selection: $categoryIndex) {
                        ForEach(sortedCategories) { category in
                            Label(category.displayName, systemImage: category.symbolName)
                                .tag(category.index)
                        }
                    } label: {
                        Text("Category")
                    }
                    .disabled(isEditing)

                    Picker("Base Unit", selection: $baseUnitID) {
                        ForEach(baseUnitChoices) { unit in
                            Text(unit.name).tag(unit.id)
                        }
                    }
                } footer: {
                    if isEditing {
                        Text("The category of an existing unit can’t be changed.")
                    }
                }
                .pickerStyle(.navigationLink)

                Section {
                    HStack {
                        TextField("Multiplier", text: $multiplierText)
                            .keyboardType(.decimalPad)
                            .monospacedDigit()
                            .focused($focusedField, equals: .multiplier)
                        Button("Inverse", systemImage: "arrow.left.arrow.right", action: invertMultiplier)
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                            .help("Inverse")
                    }
                } header: {
                    Text("Multiplier")
                } footer: {
                    if !multiplierText.isEmpty && multiplier == nil {
                        Text("Enter a nonzero number.")
                            .foregroundStyle(.red)
                    } else if let baseUnit {
                        Text("The number of \(baseUnit.name) in one \(trimmedName.isEmpty ? String(localized: "new unit") : trimmedName).")
                    }
                }

                if let baseUnit, let multiplier, !trimmedName.isEmpty {
                    Section("Preview") {
                        Text(verbatim: "1 \(trimmedName) = \(ValueFormatter.displayString(multiplier)) \(baseUnit.name)")
                        Text(verbatim: "1 \(baseUnit.name) = \(ValueFormatter.displayString(1 / multiplier)) \(trimmedName)")
                    }
                    .monospacedDigit()
                }
            }
            .navigationTitle(isEditing ? "Edit Unit" : "New Unit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "Save" : "Add", action: save)
                        .disabled(!canSave)
                }
            }
            .onChange(of: categoryIndex) {
                baseUnitID = category.baseUnit?.id ?? category.units[0].id
            }
            .onAppear {
                if !isEditing {
                    focusedField = .name
                }
            }
            .alert("Nice try!", isPresented: $isShowingNiceTry) {
                Button("OK") {}
            } message: {
                Text("Zero doesn’t have an inverse.")
            }
            .alert(
                "Unable to Save Unit",
                isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } }),
                presenting: saveError
            ) { _ in
                Button("OK") {}
            } message: { error in
                Text(error.localizedDescription)
            }
        }
    }

    private func invertMultiplier() {
        guard let value = ValueFormatter.parse(multiplierText) else { return }
        if value == 0 {
            isShowingNiceTry = true
        } else {
            multiplierText = ValueFormatter.editableString(1 / value)
        }
    }

    private func save() {
        guard let multiplier, let baseUnit else { return }
        do {
            if let unit {
                try model.updateCustomUnit(id: unit.id, name: trimmedName, baseUnitID: baseUnit.id,
                                           baseUnitsPerUnit: multiplier)
            } else {
                try model.addCustomUnit(name: trimmedName, categoryIndex: categoryIndex, baseUnitID: baseUnit.id,
                                        baseUnitsPerUnit: multiplier)
            }
            dismiss()
        } catch let error as CustomUnitError {
            saveError = error
        } catch {
            assertionFailure("Unexpected error: \(error)")
        }
    }
}
