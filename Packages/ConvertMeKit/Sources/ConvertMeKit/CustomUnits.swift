//
//  CustomUnits.swift
//  ConvertMeKit
//
//  Copyright (c) 2020+ Dmitry Brant
//

import Foundation

/// A unit defined by the user, relative to another unit in the same category.
public struct CustomUnit: Codable, Identifiable, Hashable, Sendable {
    /// Custom unit IDs start here, so that they never collide with built-in unit IDs.
    public static let firstID = 10_000

    public let id: Int
    public let categoryIndex: Int
    public var baseUnitID: Int
    public var offset: Double
    /// The number of these units in one base unit.
    public var multiplier: Double
    public var name: String

    public init(id: Int, categoryIndex: Int, baseUnitID: Int, offset: Double, multiplier: Double, name: String) {
        self.id = id
        self.categoryIndex = categoryIndex
        self.baseUnitID = baseUnitID
        self.offset = offset
        self.multiplier = multiplier
        self.name = name
    }

    /// The number of base units in one of these units, which is how the user defines the unit.
    public var baseUnitsPerUnit: Double { 1 / multiplier }

    private enum CodingKeys: String, CodingKey {
        case id, offset, multiplier, name
        case categoryIndex = "categoryId"
        case baseUnitID = "baseUnitId"
    }
}

public enum CustomUnitError: LocalizedError, Equatable {
    case invalidName
    case invalidMultiplier
    case unknownBaseUnit
    case notFound
    /// The unit can't be deleted, because other custom units are based on it.
    case hasDependents(unitName: String, dependentNames: [String])

    public var errorDescription: String? {
        switch self {
        case .invalidName:
            String(localized: "The name of the unit must not be empty.", bundle: .module)
        case .invalidMultiplier:
            String(localized: "The multiplier must be a nonzero number.", bundle: .module)
        case .unknownBaseUnit:
            String(localized: "The base unit doesn’t exist.", bundle: .module)
        case .notFound:
            String(localized: "The unit doesn’t exist.", bundle: .module)
        case let .hasDependents(unitName, dependentNames):
            String(localized: "“\(unitName)” can’t be deleted because other units depend on it (\(dependentNames.formatted())).", bundle: .module)
        }
    }
}

/// The user's custom units, as persisted.
public struct CustomUnitLibrary: Codable, Equatable, Sendable {
    public var version = 1
    public private(set) var units: [CustomUnit] = []

    public init(units: [CustomUnit] = []) {
        self.units = units
    }

    public func unit(withID id: Int) -> CustomUnit? {
        units.first { $0.id == id }
    }

    /// Custom units that are based directly on the given unit.
    public func directDependents(of id: Int) -> [CustomUnit] {
        units.filter { $0.baseUnitID == id }
    }

    /// The IDs of the given unit and all custom units that are based on it, directly or indirectly.
    /// None of these can be used as the base of the given unit, since that would form a cycle.
    public func idsDepending(on id: Int) -> Set<Int> {
        var result: Set<Int> = [id]
        var queue = [id]
        while let next = queue.popLast() {
            for dependent in directDependents(of: next) where result.insert(dependent.id).inserted {
                queue.append(dependent.id)
            }
        }
        return result
    }

    /// Adds a unit equal to `baseUnitsPerUnit` of the given base unit.
    @discardableResult
    public mutating func add(name: String, categoryIndex: Int, baseUnit: ConversionUnit,
                             baseUnitsPerUnit: Double) throws -> CustomUnit {
        let name = try Self.validate(name: name, baseUnitsPerUnit: baseUnitsPerUnit)
        let id = max(CustomUnit.firstID, (units.map(\.id).max() ?? 0) + 1)
        let unit = CustomUnit(id: id, categoryIndex: categoryIndex, baseUnitID: baseUnit.id,
                              offset: baseUnit.offset, multiplier: 1 / baseUnitsPerUnit, name: name)
        units.append(unit)
        return unit
    }

    public mutating func update(id: Int, name: String, baseUnit: ConversionUnit, baseUnitsPerUnit: Double) throws {
        let name = try Self.validate(name: name, baseUnitsPerUnit: baseUnitsPerUnit)
        guard let index = units.firstIndex(where: { $0.id == id }) else {
            throw CustomUnitError.notFound
        }
        guard !idsDepending(on: id).contains(baseUnit.id) else {
            throw CustomUnitError.unknownBaseUnit
        }
        units[index].name = name
        units[index].baseUnitID = baseUnit.id
        units[index].offset = baseUnit.offset
        units[index].multiplier = 1 / baseUnitsPerUnit
    }

    public mutating func delete(id: Int) throws {
        guard let unit = unit(withID: id) else {
            throw CustomUnitError.notFound
        }
        let dependents = directDependents(of: id)
        guard dependents.isEmpty else {
            throw CustomUnitError.hasDependents(unitName: unit.name, dependentNames: dependents.map(\.name))
        }
        units.removeAll { $0.id == id }
    }

    private static func validate(name: String, baseUnitsPerUnit: Double) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw CustomUnitError.invalidName
        }
        guard baseUnitsPerUnit != 0, baseUnitsPerUnit.isFinite else {
            throw CustomUnitError.invalidMultiplier
        }
        return trimmed
    }
}
