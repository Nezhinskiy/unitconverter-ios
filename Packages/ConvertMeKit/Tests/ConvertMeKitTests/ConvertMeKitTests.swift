//
//  ConvertMeKitTests.swift
//  ConvertMeKitTests
//
//  Copyright (c) 2014+ Dmitry Brant
//

import Foundation
import Testing
@testable import ConvertMeKit

private let posix = Locale(identifier: "en_US_POSIX")

@Suite("Unit catalog")
struct UnitCatalogTests {
    let catalog = UnitCatalog.builtIn

    @Test func loadsAllCategories() {
        #expect(catalog.categories.count == 21)
        #expect(catalog.categories.map(\.primaryName).first == "Acceleration")
        #expect(catalog.categories.map(\.primaryName).last == "Volume")
        #expect(catalog.categories.allSatisfy { !$0.units.isEmpty })
        // Every unit ID is unique within its category.
        #expect(catalog.categories.allSatisfy { Set($0.units.map(\.id)).count == $0.units.count })
    }

    @Test func alternateNames() throws {
        let distance = try #require(catalog.category(named: "Length"))
        #expect(distance.primaryName == "Distance")
        #expect(distance.index == 5)
        #expect(catalog.category(named: "Weight")?.primaryName == "Mass")
        #expect(catalog.allCategoryNames.contains("Length"))
        #expect(catalog.allCategoryNames == catalog.allCategoryNames.sorted { $0.localizedStandardCompare($1) == .orderedAscending })
    }

    @Test func defaults() throws {
        let distance = try #require(catalog.category(named: UnitCatalog.defaultCategoryName))
        #expect(distance.unit(withID: UnitCatalog.defaultFromUnitID)?.name == "inch (in)")
        #expect(distance.unit(withID: UnitCatalog.defaultToUnitID)?.name == "centimeter (cm)")
    }

    @Test func convertsInchesToCentimeters() throws {
        let distance = catalog[5]
        let inch = try #require(distance.unit(withID: 10))
        let centimeter = try #require(distance.unit(withID: 2))
        #expect(abs(centimeter.convert(42, from: inch) - 106.68) < 1e-9)
        #expect(abs(inch.convert(2.54, from: centimeter) - 1) < 1e-12)
    }

    @Test(arguments: [
        ("celsius (°C)", 100.0, "fahrenheit (°F)", 212.0),
        ("fahrenheit (°F)", -40.0, "celsius (°C)", -40.0),
        ("celsius (°C)", 0.0, "kelvin (K)", 273.15),
        ("kelvin (K)", 0.0, "rankine (°Ra)", 0.0),
    ])
    func convertsTemperatures(from: String, value: Double, to: String, expected: Double) throws {
        let temperature = try #require(catalog.category(named: "Temperature"))
        let source = try #require(temperature.units.first { $0.name == from })
        let target = try #require(temperature.units.first { $0.name == to })
        #expect(abs(target.convert(value, from: source) - expected) < 1e-9)
    }

    @Test func parsingRejectsMalformedLines() {
        #expect(throws: UnitCatalog.ParseError.self) {
            try UnitCatalog.parse("== Things\n0, thing, notanumber, 0.0")
        }
        #expect(throws: UnitCatalog.ParseError.self) {
            try UnitCatalog.parse("0, unit without category, 1.0, 0.0")
        }
    }

    @Test func parsesCommentsAndAlternateNames() throws {
        let categories = try UnitCatalog.parse("""
            # comment
            == First , Second

            0, a, 1.0, 0.0
            1, b, 2.5e+1, -3
            """)
        #expect(categories.count == 1)
        #expect(categories[0].names == ["First", "Second"])
        #expect(categories[0].units[1] == ConversionUnit(id: 1, name: "b", multiplier: 25, offset: -3))
    }
}

@Suite("Value formatting")
struct ValueFormatterTests {
    // Expected values match the output of java.text.DecimalFormat with the patterns
    // "#.#######" and "#.#######E0", as used by the Android version.
    @Test(arguments: [
        (12345678.9, "1.2345679E7"),
        (1e7, "1E7"),
        (9.99999999e7, "1E8"),
        (1.23e-7, "1.23E-7"),
        (-4.5e-9, "-4.5E-9"),
        (1e22, "1E22"),
        (0.5, "0.5"),
        (0.000001234, "0.0000012"),
        (2.54, "2.54"),
        (106.68, "106.68"),
        (-0.0, "0"),
        (0, "0"),
        (123456.789123456, "123456.7891235"),
        (1e6, "1000000"),
        (-1e300, "-1E300"),
        (5e-324, "4.9406565E-324"), // (Java gives "4.9E-324", from the shortest representation)
    ])
    func plainString(value: Double, expected: String) {
        #expect(ValueFormatter.plainString(value, locale: posix) == expected)
    }

    @Test func displayStringUsesSuperscriptExponent() {
        #expect(ValueFormatter.displayString(12345678.9, locale: posix) == "1.2345679 × 10⁷")
        #expect(ValueFormatter.displayString(-1.5e-12, locale: posix) == "−1.5 × 10⁻¹²")
        #expect(ValueFormatter.displayString(42, locale: posix) == "42")
    }

    @Test func usesLocaleDecimalSeparator() {
        let german = Locale(identifier: "de_DE")
        #expect(ValueFormatter.plainString(1234.5, locale: german) == "1234,5")
        #expect(ValueFormatter.displayString(1.5e9, locale: german) == "1,5 × 10⁹")
    }

    @Test func editableAndParse() {
        #expect(ValueFormatter.editableString(1 / (1 / 0.3048), locale: posix) == "0.3048")
        #expect(ValueFormatter.editableString(2.5, locale: Locale(identifier: "de_DE")) == "2,5")
        #expect(ValueFormatter.parse("2,5", locale: Locale(identifier: "de_DE")) == 2.5)
        #expect(ValueFormatter.parse("2.5", locale: Locale(identifier: "de_DE")) == 2.5)
        #expect(ValueFormatter.parse("abc", locale: posix) == nil)
        #expect(ValueFormatter.parse("1e999", locale: posix) == nil)
    }

    @Test func decimalAddition() {
        #expect(DecimalMath.add(1.4, 0.1) == 1.5)
        #expect(DecimalMath.add(0.1, 0.2) == 0.3)
        #expect(DecimalMath.add(1e-7, 1e-7) == 2e-7)
        #expect(DecimalMath.add(5, -10) == -5)
    }
}

@Suite("Number entry")
struct NumberEntryTests {
    private func type(_ keys: [NumberEntry.Key], from start: String = "0") -> NumberEntry {
        var entry = NumberEntry(start)
        keys.forEach { entry.press($0) }
        return entry
    }

    @Test func typesDigitsAndDecimalPoint() {
        let entry = type([.digit(1), .digit(2), .decimalPoint, .digit(5), .decimalPoint, .digit(0)])
        #expect(entry.text == "12.50")
        #expect(entry.value == 12.5)
    }

    @Test func replacesLeadingZero() {
        #expect(type([.digit(0), .digit(7)]).text == "7")
        #expect(type([.negate, .digit(3)]).text == "-3")
        #expect(type([.decimalPoint, .digit(3)]).text == "0.3")
    }

    @Test func negates() {
        #expect(type([.negate], from: "5").text == "-5")
        #expect(type([.negate, .negate], from: "5").text == "5")
    }

    @Test func deletesAndClears() {
        #expect(type([.deleteBackward], from: "123").text == "12")
        #expect(type([.deleteBackward], from: "5").text == "0")
        #expect(type([.deleteBackward], from: "-5").text == "0")
        #expect(type([.clear], from: "-5.25").text == "0")
    }

    @Test func limitsLength() {
        let entry = type(Array(repeating: .digit(9), count: 40), from: "1")
        #expect(entry.text.count == NumberEntry.maxDigits)
    }

    @Test func rejectsInvalidInitialText() {
        #expect(NumberEntry("abc").text == "0")
        #expect(NumberEntry("").text == "0")
        #expect(NumberEntry("-1.5").text == "-1.5")
    }

    @Test func displayText() {
        #expect(NumberEntry("-1.5").displayText(locale: Locale(identifier: "de_DE")) == "−1,5")
    }
}

@Suite("Custom units")
struct CustomUnitTests {
    let distance = UnitCatalog.builtIn[5]
    var meter: ConversionUnit { distance.units.first { $0.name == "meter (m)" }! }

    @Test func addsUnitsRelativeToBase() throws {
        var library = CustomUnitLibrary()
        let smoot = try library.add(name: " smoot ", categoryIndex: 5, baseUnit: meter, baseUnitsPerUnit: 1.7018)
        #expect(smoot.id == CustomUnit.firstID)
        #expect(smoot.name == "smoot")

        let catalog = UnitCatalog.builtIn.adding(library)
        let unit = try #require(catalog[5].unit(withID: smoot.id))
        #expect(abs(meter.convert(1, from: unit) - 1.7018) < 1e-12)
    }

    @Test func resolvesUnitsBasedOnOtherCustomUnits() throws {
        var library = CustomUnitLibrary()
        let a = try library.add(name: "a", categoryIndex: 5, baseUnit: meter, baseUnitsPerUnit: 2)
        let catalogA = UnitCatalog.builtIn.adding(library)
        let b = try library.add(name: "b", categoryIndex: 5, baseUnit: try #require(catalogA[5].unit(withID: a.id)), baseUnitsPerUnit: 3)
        #expect(b.id == a.id + 1)
        // Rebase "a" onto... itself would form a cycle.
        #expect(library.idsDepending(on: a.id) == [a.id, b.id])

        let catalog = UnitCatalog.builtIn.adding(library)
        let unitB = try #require(catalog[5].unit(withID: b.id))
        #expect(abs(meter.convert(1, from: unitB) - 6) < 1e-12)
    }

    @Test func refusesToDeleteUnitsWithDependents() throws {
        var library = CustomUnitLibrary()
        let a = try library.add(name: "a", categoryIndex: 5, baseUnit: meter, baseUnitsPerUnit: 2)
        let unitA = try #require(UnitCatalog.builtIn.adding(library)[5].unit(withID: a.id))
        let b = try library.add(name: "b", categoryIndex: 5, baseUnit: unitA, baseUnitsPerUnit: 3)
        #expect(throws: CustomUnitError.hasDependents(unitName: "a", dependentNames: ["b"])) {
            try library.delete(id: a.id)
        }
        try library.delete(id: b.id)
        try library.delete(id: a.id)
        #expect(library.units.isEmpty)
    }

    @Test func validatesInput() {
        var library = CustomUnitLibrary()
        #expect(throws: CustomUnitError.invalidName) {
            try library.add(name: "  ", categoryIndex: 5, baseUnit: meter, baseUnitsPerUnit: 2)
        }
        #expect(throws: CustomUnitError.invalidMultiplier) {
            try library.add(name: "x", categoryIndex: 5, baseUnit: meter, baseUnitsPerUnit: 0)
        }
    }

    @Test func roundTripsThroughJSON() throws {
        var library = CustomUnitLibrary()
        try library.add(name: "smoot", categoryIndex: 5, baseUnit: meter, baseUnitsPerUnit: 1.7018)
        let data = try JSONEncoder().encode(library)
        let json = try #require(String(data: data, encoding: .utf8))
        #expect(json.contains("\"categoryId\":5"))
        #expect(try JSONDecoder().decode(CustomUnitLibrary.self, from: data) == library)
    }
}

@MainActor
@Suite("Converter model")
struct ConverterModelTests {
    let defaults: UserDefaults

    init() {
        let suite = "ConvertMeKitTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    @Test func startsWithDefaults() {
        let model = ConverterModel(defaults: defaults)
        #expect(model.categoryName == "Distance")
        #expect(model.selectedUnit.name == "inch (in)")
        #expect(model.entry.text == "1")
        let centimeter = model.category.unit(withID: 2)!
        #expect(abs(model.value(in: centimeter) - 2.54) < 1e-12)
        #expect(model.copyableConversion(to: centimeter) == "1 inch (in) = 2.54 centimeter (cm)")
    }

    @Test func persistsState() {
        let model = ConverterModel(defaults: defaults)
        model.selectCategory(named: "Temperature")
        let fahrenheit = model.category.units.first { $0.name == "fahrenheit (°F)" }!
        model.selectUnit(fahrenheit)
        model.press(.clear)
        model.press(.digit(5))
        model.setUnit(model.category.units[0], visible: false)

        let restored = ConverterModel(defaults: defaults)
        #expect(restored.categoryName == "Temperature")
        #expect(restored.selectedUnit == fahrenheit)
        #expect(restored.entry.text == "5")
        #expect(!restored.isUnitVisible(restored.category.units[0]))
        #expect(restored.visibleUnits.count == restored.category.units.count - 1)
    }

    @Test func remembersSelectedUnitPerCategory() {
        let model = ConverterModel(defaults: defaults)
        model.selectCategory(named: "Time")
        let time = model.selectedUnit
        model.selectCategory(named: "Length")
        #expect(model.selectedUnit.name == "inch (in)")
        model.selectCategory(named: "Time")
        #expect(model.selectedUnit == time)
    }

    @Test func hidingCategories() {
        let model = ConverterModel(defaults: defaults)
        model.setVisibleCategoryNames(["Length", "Time"])
        #expect(model.visibleCategoryNames == ["Length", "Time"])
        // "Distance" is hidden, but its alternate name "Length" is visible.
        #expect(model.categoryName == "Length")

        model.setVisibleCategoryNames(["Time"])
        #expect(model.categoryName == "Time")

        // At least one category must remain visible.
        model.setVisibleCategoryNames([])
        #expect(model.visibleCategoryNames == ["Time"])
    }

    @Test func managesCustomUnits() throws {
        let model = ConverterModel(defaults: defaults)
        let meter = model.category.units.first { $0.name == "meter (m)" }!
        try model.addCustomUnit(name: "smoot", categoryIndex: 5, baseUnitID: meter.id, baseUnitsPerUnit: 1.7018)
        let smoot = try #require(model.category.units.last)
        #expect(smoot.name == "smoot")
        model.selectUnit(smoot)

        try model.updateCustomUnit(id: smoot.id, name: "Smoot", baseUnitID: meter.id, baseUnitsPerUnit: 1.70)
        #expect(model.category.unit(withID: smoot.id)?.name == "Smoot")
        #expect(ConverterModel(defaults: defaults).customUnits.units.count == 1)

        try model.deleteCustomUnit(id: smoot.id)
        #expect(model.category.unit(withID: smoot.id) == nil)
        // The selection falls back to another unit.
        #expect(model.category.unit(withID: model.selectedUnit.id) != nil)
    }
}
