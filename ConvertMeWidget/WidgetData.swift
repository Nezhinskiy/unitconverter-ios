//
//  WidgetData.swift
//  ConvertMeWidget
//
//  Copyright (c) 2014+ Dmitry Brant
//

import ConvertMeKit
import Foundation

enum WidgetData {
    /// The built-in units together with the custom units that the user defined in the app.
    static func catalog() -> UnitCatalog {
        .current(customUnits: .load(from: SharedStorage.defaults))
    }

    static func category(for entity: CategoryEntity?, in catalog: UnitCatalog) -> UnitCategory {
        if let entity, catalog.categories.indices.contains(entity.id) {
            return catalog[entity.id]
        }
        return catalog.category(named: UnitCatalog.defaultCategoryName) ?? catalog[0]
    }

    /// Resolves the widget's configuration to a pair of units, falling back to defaults for any
    /// units that aren't chosen, no longer exist, or belong to a different category.
    static func conversion(for configuration: ConversionWidgetIntent, in catalog: UnitCatalog)
        -> (category: UnitCategory, from: ConversionUnit, to: ConversionUnit) {
        let category = category(for: configuration.category, in: catalog)
        func unit(_ entity: UnitEntity?, defaultID: Int, defaultPosition: Int) -> ConversionUnit {
            if let entity, entity.categoryIndex == category.index, let unit = category.unit(withID: entity.unitID) {
                return unit
            }
            if category.primaryName == UnitCatalog.defaultCategoryName, let unit = category.unit(withID: defaultID) {
                return unit
            }
            return category.units[min(defaultPosition, category.units.count - 1)]
        }
        return (category,
                unit(configuration.fromUnit, defaultID: UnitCatalog.defaultFromUnitID, defaultPosition: 0),
                unit(configuration.toUnit, defaultID: UnitCatalog.defaultToUnitID, defaultPosition: 1))
    }
}

/// The value shown in a widget, which the user changes with its buttons.
struct WidgetState: Codable {
    var value: Double = 1
    /// The unit that the value is in, which is one of the two configured units.
    var fromUnitID: Int
}

/// Stores the state of widgets, keyed by the pair of units that they convert between, since
/// WidgetKit doesn't identify individual widgets.
enum WidgetStateStore {
    static func key(categoryIndex: Int, unitIDs: (Int, Int)) -> String {
        "widget.\(categoryIndex).\(min(unitIDs.0, unitIDs.1)).\(max(unitIDs.0, unitIDs.1))"
    }

    static func state(forKey key: String) -> WidgetState? {
        guard let data = SharedStorage.defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetState.self, from: data)
    }

    static func save(_ state: WidgetState, forKey key: String) {
        if let data = try? JSONEncoder().encode(state) {
            SharedStorage.defaults.set(data, forKey: key)
        }
    }
}
