//
//  UnitList.swift
//  ConvertMe
//
//  Copyright (c) 2014+ Dmitry Brant
//

import ConvertMeKit
import SwiftUI

/// The visible units of the current category, with the current value converted to each one.
/// Tapping a unit converts from that unit instead.
struct UnitList: View {
    @Environment(ConverterModel.self) private var model
    var onCopy: (String) -> Void
    var onShowHiddenUnits: () -> Void

    var body: some View {
        let units = model.visibleUnits
        let selectedUnit = model.selectedUnit
        ScrollViewReader { proxy in
            List(units) { unit in
                let isSelected = unit.id == selectedUnit.id
                Button {
                    model.selectUnit(unit)
                } label: {
                    UnitRow(name: unit.name, value: valueText(for: unit, isSelected: isSelected), isSelected: isSelected)
                }
                .listRowBackground(isSelected ? Color.accentColor.opacity(0.14) : nil)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityHint(isSelected ? "" : String(localized: "Converts from this unit"))
                .contextMenu {
                    Button("Copy Value", systemImage: "doc.on.doc") {
                        onCopy(model.copyableValue(in: unit))
                    }
                    Button("Copy Conversion", systemImage: "equal.square") {
                        onCopy(model.copyableConversion(to: unit))
                    }
                    if !isSelected {
                        Button("Convert from This Unit", systemImage: "arrow.right.circle") {
                            model.selectUnit(unit)
                        }
                    }
                }
            }
            .listStyle(.plain)
            // Rebuild the list when the category changes, rather than animating between unrelated units.
            .id(model.category.index)
            .onAppear {
                proxy.scrollTo(selectedUnit.id, anchor: .center)
            }
            .overlay {
                if units.isEmpty {
                    ContentUnavailableView {
                        Label("No Units Shown", systemImage: "eye.slash")
                    } description: {
                        Text("All units in this category are hidden.")
                    } actions: {
                        Button("Show/Hide Units", action: onShowHiddenUnits)
                    }
                }
            }
        }
    }

    private func valueText(for unit: ConversionUnit, isSelected: Bool) -> String {
        if isSelected {
            // Show the number exactly as typed, e.g. with a trailing decimal point.
            return model.entry.displayText()
        }
        return ValueFormatter.displayString(model.value(in: unit))
    }
}

struct UnitRow: View {
    let name: String
    let value: String
    let isSelected: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(name)
                .fontWeight(.medium)
                .foregroundStyle(isSelected ? Color.accentColor : .primary)
            Spacer(minLength: 0)
            Text(value)
                .monospacedDigit()
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundStyle(isSelected ? Color.accentColor : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .layoutPriority(1)
                .contentTransition(.numericText())
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// The units of the current category, with check marks for choosing which ones are shown.
struct UnitVisibilityList: View {
    @Environment(ConverterModel.self) private var model

    var body: some View {
        @Bindable var model = model
        List(selection: $model.visibleUnitIDs) {
            Section {
                ForEach(model.category.units) { unit in
                    Text(unit.name)
                        .tag(unit.id)
                }
            } header: {
                Text("Choose the units to show")
            }
        }
        .environment(\.editMode, .constant(.active))
    }
}

#Preview("Unit row") {
    List {
        UnitRow(name: "inch (in)", value: "1", isSelected: true)
        UnitRow(name: "centimeter (cm)", value: "2.54", isSelected: false)
        UnitRow(name: "light year (ly)", value: "2.6847819 × 10⁻¹⁸", isSelected: false)
    }
    .listStyle(.plain)
}
