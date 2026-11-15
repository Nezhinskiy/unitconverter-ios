//
//  ConverterModel.swift
//  ConvertMeKit
//
//  Copyright (c) 2014+ Dmitry Brant
//

import Foundation
import Observation

/// The state of the converter: the current category, the unit being converted from, the value
/// being entered, and the user's preferences about which categories and units are shown.
@MainActor
@Observable
public final class ConverterModel {
    public private(set) var catalog: UnitCatalog
    public private(set) var customUnits: CustomUnitLibrary

    /// The name of the current category, as chosen by the user (which may be an alternate name,
    /// e.g. "Length" instead of "Distance").
    public private(set) var categoryName: String

    /// The number being entered on the number pad, in the selected unit.
    public private(set) var entry: NumberEntry

    /// Names of categories that the user has chosen not to show in the category menu.
    public private(set) var hiddenCategoryNames: Set<String>

    /// The selected unit of each category, keyed by the category's primary name.
    private var selectedUnitIDs: [String: Int]

    /// Units that the user has chosen to hide, as keys from `visibilityKey(for:)`.
    private var hiddenUnitKeys: Set<String>

    @ObservationIgnored private let defaults: UserDefaults

    public init(defaults: UserDefaults = SharedStorage.defaults) {
        self.defaults = defaults
        let library = CustomUnitLibrary.load(from: defaults)
        customUnits = library
        catalog = .current(customUnits: library)
        categoryName = defaults.string(forKey: Keys.category) ?? UnitCatalog.defaultCategoryName
        entry = NumberEntry(defaults.string(forKey: Keys.value) ?? "1")
        hiddenCategoryNames = Set(defaults.stringArray(forKey: Keys.hiddenCategories) ?? [])
        hiddenUnitKeys = Set(defaults.stringArray(forKey: Keys.hiddenUnits) ?? [])
        selectedUnitIDs = defaults.dictionary(forKey: Keys.selectedUnits) as? [String: Int]
            ?? [UnitCatalog.defaultCategoryName: UnitCatalog.defaultFromUnitID]
        validateCategory()
    }

    // MARK: - Categories

    public var category: UnitCategory {
        catalog.category(named: categoryName) ?? catalog.categories[0]
    }

    /// All category names, including alternate names, sorted alphabetically.
    public var allCategoryNames: [String] { catalog.allCategoryNames }

    /// The category names that are shown in the category menu.
    public var visibleCategoryNames: [String] {
        let visible = allCategoryNames.filter { !hiddenCategoryNames.contains($0) }
        return visible.isEmpty ? allCategoryNames : visible
    }

    public func selectCategory(named name: String) {
        guard catalog.category(named: name) != nil else { return }
        categoryName = name
        save()
    }

    /// Shows only the given categories in the category menu. At least one must be given.
    public func setVisibleCategoryNames(_ names: Set<String>) {
        guard !names.isEmpty else { return }
        hiddenCategoryNames = Set(allCategoryNames).subtracting(names)
        validateCategory()
        save()
    }

    // MARK: - Units

    /// The unit being converted from.
    public var selectedUnit: ConversionUnit {
        let category = self.category
        return selectedUnitIDs[category.primaryName].flatMap(category.unit(withID:))
            ?? category.baseUnit ?? category.units[0]
    }

    /// Converts from the given unit, keeping the current value.
    public func selectUnit(_ unit: ConversionUnit) {
        selectedUnitIDs[category.primaryName] = unit.id
        save()
    }

    /// The units of the current category that aren't hidden.
    public var visibleUnits: [ConversionUnit] {
        category.units.filter(isUnitVisible)
    }

    public func isUnitVisible(_ unit: ConversionUnit) -> Bool {
        !hiddenUnitKeys.contains(visibilityKey(for: unit))
    }

    public func setUnit(_ unit: ConversionUnit, visible: Bool) {
        if visible {
            hiddenUnitKeys.remove(visibilityKey(for: unit))
        } else {
            hiddenUnitKeys.insert(visibilityKey(for: unit))
        }
        save()
    }

    /// The IDs of the visible units in the current category.
    public var visibleUnitIDs: Set<Int> {
        get { Set(visibleUnits.map(\.id)) }
        set {
            for unit in category.units {
                let key = visibilityKey(for: unit)
                if newValue.contains(unit.id) {
                    hiddenUnitKeys.remove(key)
                } else {
                    hiddenUnitKeys.insert(key)
                }
            }
            save()
        }
    }

    private func visibilityKey(for unit: ConversionUnit, in category: UnitCategory? = nil) -> String {
        "\((category ?? self.category).primaryName)/\(unit.id)"
    }

    // MARK: - Values

    public func press(_ key: NumberEntry.Key) {
        entry.press(key)
        save()
    }

    /// The current value, expressed in the given unit of the current category.
    public func value(in unit: ConversionUnit) -> Double {
        let source = selectedUnit
        return unit.id == source.id ? entry.value : unit.convert(entry.value, from: source)
    }

    /// The value in the given unit, as text for the clipboard.
    public func copyableValue(in unit: ConversionUnit) -> String {
        ValueFormatter.plainString(value(in: unit))
    }

    /// The conversion from the selected unit to the given unit, as text for the clipboard, e.g.
    /// "1 inch (in) = 2.54 centimeter (cm)".
    public func copyableConversion(to unit: ConversionUnit) -> String {
        let source = selectedUnit
        return "\(ValueFormatter.plainString(entry.value)) \(source.name) = \(copyableValue(in: unit)) \(unit.name)"
    }

    // MARK: - Custom units

    /// The category that the custom unit belongs to, and the unit that it's based on.
    public func baseUnit(of custom: CustomUnit) -> (category: UnitCategory, unit: ConversionUnit)? {
        guard catalog.categories.indices.contains(custom.categoryIndex) else { return nil }
        let category = catalog[custom.categoryIndex]
        return category.unit(withID: custom.baseUnitID).map { (category, $0) }
    }

    public func addCustomUnit(name: String, categoryIndex: Int, baseUnitID: Int, baseUnitsPerUnit: Double) throws {
        guard let baseUnit = baseUnit(categoryIndex: categoryIndex, unitID: baseUnitID) else {
            throw CustomUnitError.unknownBaseUnit
        }
        var library = customUnits
        try library.add(name: name, categoryIndex: categoryIndex, baseUnit: baseUnit, baseUnitsPerUnit: baseUnitsPerUnit)
        updateCustomUnits(library)
    }

    public func updateCustomUnit(id: Int, name: String, baseUnitID: Int, baseUnitsPerUnit: Double) throws {
        guard let custom = customUnits.unit(withID: id),
              let baseUnit = baseUnit(categoryIndex: custom.categoryIndex, unitID: baseUnitID) else {
            throw CustomUnitError.unknownBaseUnit
        }
        var library = customUnits
        try library.update(id: id, name: name, baseUnit: baseUnit, baseUnitsPerUnit: baseUnitsPerUnit)
        updateCustomUnits(library)
    }

    public func deleteCustomUnit(id: Int) throws {
        guard let custom = customUnits.unit(withID: id) else {
            throw CustomUnitError.notFound
        }
        var library = customUnits
        try library.delete(id: id)
        if catalog.categories.indices.contains(custom.categoryIndex),
           let unit = catalog[custom.categoryIndex].unit(withID: id) {
            hiddenUnitKeys.remove(visibilityKey(for: unit, in: catalog[custom.categoryIndex]))
        }
        updateCustomUnits(library)
    }

    private func baseUnit(categoryIndex: Int, unitID: Int) -> ConversionUnit? {
        guard catalog.categories.indices.contains(categoryIndex) else { return nil }
        return catalog[categoryIndex].unit(withID: unitID)
    }

    private func updateCustomUnits(_ library: CustomUnitLibrary) {
        customUnits = library
        catalog = .current(customUnits: library)
        library.save(to: defaults)
        validateCategory()
        save()
    }

    // MARK: - Persistence

    private enum Keys {
        static let category = "currentCategory"
        static let value = "currentValue"
        static let selectedUnits = "selectedUnits"
        static let hiddenCategories = "hiddenCategories"
        static let hiddenUnits = "hiddenUnits"
    }

    /// Makes sure that the current category exists and is visible in the category menu,
    /// switching to another name of the same category, or to another category, if necessary.
    private func validateCategory() {
        guard !catalog.categories.isEmpty else { return }
        if catalog.category(named: categoryName) == nil {
            categoryName = catalog.category(named: UnitCatalog.defaultCategoryName) != nil
                ? UnitCatalog.defaultCategoryName : allCategoryNames[0]
        }
        let visible = visibleCategoryNames
        if !visible.contains(categoryName) {
            categoryName = category.names.first(where: visible.contains) ?? visible[0]
        }
    }

    private func save() {
        defaults.set(categoryName, forKey: Keys.category)
        defaults.set(entry.text, forKey: Keys.value)
        defaults.set(selectedUnitIDs, forKey: Keys.selectedUnits)
        defaults.set(hiddenCategoryNames.sorted(), forKey: Keys.hiddenCategories)
        defaults.set(hiddenUnitKeys.sorted(), forKey: Keys.hiddenUnits)
    }
}
