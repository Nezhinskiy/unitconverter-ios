//
//  ConversionWidgetIntents.swift
//  ConvertMeWidget
//
//  Copyright (c) 2014+ Dmitry Brant
//

import AppIntents
import ConvertMeKit
import WidgetKit

// MARK: - Configuration

/// The configuration of a conversion widget: what to convert, and how much the + and − buttons
/// change the value by.
struct ConversionWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Conversion"
    static let description = IntentDescription("Choose the units to convert between.")

    @Parameter(title: "Category")
    var category: CategoryEntity?

    @Parameter(title: "Convert From")
    var fromUnit: UnitEntity?

    @Parameter(title: "Convert To")
    var toUnit: UnitEntity?

    @Parameter(title: "Increment", default: 1.0)
    var increment: Double

    init() {}

    static var parameterSummary: some ParameterSummary {
        Summary("Convert \(\.$category) from \(\.$fromUnit) to \(\.$toUnit), in steps of \(\.$increment)")
    }
}

struct CategoryEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Category"
    static let defaultQuery = CategoryQuery()

    let id: Int
    let name: String
    let symbolName: String

    init(_ category: UnitCategory) {
        id = category.index
        name = category.displayName
        symbolName = category.symbolName
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(systemName: symbolName))
    }
}

struct CategoryQuery: EntityQuery {
    func entities(for identifiers: [Int]) async throws -> [CategoryEntity] {
        let catalog = WidgetData.catalog()
        return identifiers
            .filter { catalog.categories.indices.contains($0) }
            .map { CategoryEntity(catalog[$0]) }
    }

    func suggestedEntities() async throws -> [CategoryEntity] {
        WidgetData.catalog().categories
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
            .map(CategoryEntity.init)
    }

    func defaultResult() async -> CategoryEntity? {
        WidgetData.catalog().category(named: UnitCatalog.defaultCategoryName).map(CategoryEntity.init)
    }
}

struct UnitEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Unit"
    static let defaultQuery = UnitQuery()

    /// The category index and unit ID, e.g. "5:10".
    let id: String
    let categoryIndex: Int
    let unitID: Int
    let name: String

    init(category: UnitCategory, unit: ConversionUnit) {
        id = "\(category.index):\(unit.id)"
        categoryIndex = category.index
        unitID = unit.id
        name = unit.name
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

struct UnitQuery: EntityQuery {
    /// The units offered are those of the category chosen in the widget's configuration.
    @IntentParameterDependency<ConversionWidgetIntent>(\.$category)
    var configuration

    func entities(for identifiers: [String]) async throws -> [UnitEntity] {
        let catalog = WidgetData.catalog()
        return identifiers.compactMap { identifier in
            let parts = identifier.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2, catalog.categories.indices.contains(parts[0]),
                  let unit = catalog[parts[0]].unit(withID: parts[1]) else {
                return nil
            }
            return UnitEntity(category: catalog[parts[0]], unit: unit)
        }
    }

    func suggestedEntities() async throws -> [UnitEntity] {
        let catalog = WidgetData.catalog()
        let category = WidgetData.category(for: configuration?.category, in: catalog)
        return category.units.map { UnitEntity(category: category, unit: $0) }
    }
}

// MARK: - Widget buttons

/// Adds the increment to the widget's value (or subtracts it).
struct AdjustValueIntent: AppIntent {
    static let title: LocalizedStringResource = "Adjust Value"
    static let isDiscoverable = false

    @Parameter(title: "Conversion")
    var conversionKey: String

    @Parameter(title: "Unit")
    var unitID: Int

    @Parameter(title: "Amount")
    var amount: Double

    init() {}

    init(conversionKey: String, unitID: Int, amount: Double) {
        self.conversionKey = conversionKey
        self.unitID = unitID
        self.amount = amount
    }

    func perform() async throws -> some IntentResult {
        var state = WidgetStateStore.state(forKey: conversionKey) ?? WidgetState(fromUnitID: unitID)
        state.value = DecimalMath.add(state.value, amount)
        WidgetStateStore.save(state, forKey: conversionKey)
        return .result()
    }
}

/// Swaps the units that the widget converts between, keeping the value.
struct SwapUnitsIntent: AppIntent {
    static let title: LocalizedStringResource = "Swap Units"
    static let isDiscoverable = false

    @Parameter(title: "Conversion")
    var conversionKey: String

    @Parameter(title: "New Source Unit")
    var newFromUnitID: Int

    init() {}

    init(conversionKey: String, newFromUnitID: Int) {
        self.conversionKey = conversionKey
        self.newFromUnitID = newFromUnitID
    }

    func perform() async throws -> some IntentResult {
        var state = WidgetStateStore.state(forKey: conversionKey) ?? WidgetState(fromUnitID: newFromUnitID)
        state.fromUnitID = newFromUnitID
        WidgetStateStore.save(state, forKey: conversionKey)
        return .result()
    }
}
