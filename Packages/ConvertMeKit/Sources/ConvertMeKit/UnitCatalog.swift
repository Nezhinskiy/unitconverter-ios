//
//  UnitCatalog.swift
//  ConvertMeKit
//
//  Copyright (c) 2014+ Dmitry Brant
//

import Foundation

/// A single unit of measurement within a category.
///
/// A value `x` in the category's base unit corresponds to `x * multiplier + offset` in this unit.
public struct ConversionUnit: Identifiable, Hashable, Sendable {
    /// Identifies the unit within its category. Built-in units have small IDs; custom units have
    /// IDs starting at ``CustomUnit/firstID``.
    public let id: Int
    public let name: String
    public let multiplier: Double
    public let offset: Double

    public init(id: Int, name: String, multiplier: Double, offset: Double) {
        self.id = id
        self.name = name
        self.multiplier = multiplier
        self.offset = offset
    }

    public var isCustom: Bool { id >= CustomUnit.firstID }

    /// Converts a value expressed in `source` units to this unit.
    public func convert(_ value: Double, from source: ConversionUnit) -> Double {
        (value - source.offset) / source.multiplier * multiplier + offset
    }
}

/// A category of mutually convertible units, such as distance or temperature.
public struct UnitCategory: Identifiable, Hashable, Sendable {
    /// The position of the category in the units file, which identifies it.
    public let index: Int
    /// The names by which the category is known, e.g. "Distance" and "Length". The first one is
    /// the primary name.
    public let names: [String]
    public internal(set) var units: [ConversionUnit]

    public init(index: Int, names: [String], units: [ConversionUnit]) {
        self.index = index
        self.names = names
        self.units = units
    }

    public var id: Int { index }
    public var primaryName: String { names[0] }

    /// All names of the category, joined for display, e.g. "Distance / Length".
    public var displayName: String { names.joined(separator: " / ") }

    public func unit(withID id: Int) -> ConversionUnit? {
        units.first { $0.id == id }
    }

    /// The unit that the others are defined relative to (i.e. whose multiplier is 1), if any.
    public var baseUnit: ConversionUnit? {
        units.first { $0.multiplier == 1 && $0.offset == 0 } ?? units.first { $0.multiplier == 1 }
    }
}

/// The complete set of unit categories, including any custom units.
public struct UnitCatalog: Sendable {
    public let categories: [UnitCategory]

    /// The names of all categories, including alternate names, sorted alphabetically.
    public let allCategoryNames: [String]

    public init(categories: [UnitCategory]) {
        self.categories = categories
        self.allCategoryNames = categories.flatMap(\.names).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// The built-in units, loaded from the bundled units file.
    public static let builtIn: UnitCatalog = {
        guard let url = Bundle.module.url(forResource: "units", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            assertionFailure("Missing units.txt resource")
            return UnitCatalog(categories: [])
        }
        do {
            return UnitCatalog(categories: try parse(text))
        } catch {
            assertionFailure("Invalid units.txt: \(error)")
            return UnitCatalog(categories: [])
        }
    }()

    /// The built-in units together with the custom units in the given library.
    public static func current(customUnits: CustomUnitLibrary) -> UnitCatalog {
        builtIn.adding(customUnits)
    }

    public subscript(index: Int) -> UnitCategory { categories[index] }

    /// Returns the category that has the given name (primary or alternate).
    public func category(named name: String) -> UnitCategory? {
        categories.first { $0.names.contains(name) }
    }

    // MARK: - Parsing

    public struct ParseError: Error, CustomStringConvertible {
        public let line: Int
        public let text: String
        public var description: String { "Invalid unit definition on line \(line): \(text)" }
    }

    /// Parses unit definitions in the format of `units.txt`:
    ///
    ///     # comment
    ///     == Category name, alternate name
    ///     id, unit name, multiplier, offset
    public static func parse(_ text: String) throws -> [UnitCategory] {
        var categories: [UnitCategory] = []
        for (lineIndex, rawLine) in text.components(separatedBy: .newlines).enumerated() {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") {
                continue
            }
            if line.hasPrefix("==") {
                let names = splitFields(String(line.dropFirst(2)))
                categories.append(UnitCategory(index: categories.count, names: names, units: []))
                continue
            }
            let fields = splitFields(line)
            guard fields.count >= 4, !categories.isEmpty,
                  let id = Int(fields[0]),
                  let multiplier = Double(fields[2]),
                  let offset = Double(fields[3]) else {
                throw ParseError(line: lineIndex + 1, text: line)
            }
            categories[categories.count - 1].units.append(
                ConversionUnit(id: id, name: fields[1], multiplier: multiplier, offset: offset))
        }
        return categories
    }

    private static func splitFields(_ string: String) -> [String] {
        string.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    // MARK: - Custom units

    /// Returns a copy of this catalog with the given custom units appended to their categories.
    ///
    /// Custom units may be based on other custom units, so they are resolved in passes until
    /// no more can be added. Units whose base unit can't be found are skipped.
    public func adding(_ library: CustomUnitLibrary) -> UnitCatalog {
        var categories = self.categories
        var pending = library.units.filter { categories.indices.contains($0.categoryIndex) }
        var madeProgress = true
        while madeProgress && !pending.isEmpty {
            madeProgress = false
            pending.removeAll { custom in
                guard let base = categories[custom.categoryIndex].unit(withID: custom.baseUnitID) else {
                    return false
                }
                categories[custom.categoryIndex].units.append(ConversionUnit(
                    id: custom.id, name: custom.name,
                    multiplier: base.multiplier * custom.multiplier, offset: custom.offset))
                madeProgress = true
                return true
            }
        }
        return UnitCatalog(categories: categories)
    }
}

extension UnitCatalog {
    /// The category shown when the app is first launched.
    public static let defaultCategoryName = "Distance"
    /// The unit converted from by default: inch.
    public static let defaultFromUnitID = 10
    /// The unit converted to by default (in the widget): centimeter.
    public static let defaultToUnitID = 2
}
