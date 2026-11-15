//
//  Storage.swift
//  ConvertMeKit
//
//  Copyright (c) 2014+ Dmitry Brant
//

import Foundation

/// Storage that's shared between the app and its widget.
public enum SharedStorage {
    /// The App Group that the app and the widget extension both belong to.
    public static let appGroupID = "group.com.defianttech.convertme"

    /// The user defaults of the App Group, or the standard user defaults if the App Group isn't
    /// available (e.g. in unit tests).
    public static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }
}

extension CustomUnitLibrary {
    static let defaultsKey = "customUnits"

    public static func load(from defaults: UserDefaults) -> CustomUnitLibrary {
        guard let data = defaults.data(forKey: defaultsKey) else {
            return CustomUnitLibrary()
        }
        do {
            return try JSONDecoder().decode(CustomUnitLibrary.self, from: data)
        } catch {
            assertionFailure("Unable to decode custom units: \(error)")
            return CustomUnitLibrary()
        }
    }

    public func save(to defaults: UserDefaults) {
        do {
            defaults.set(try JSONEncoder().encode(self), forKey: Self.defaultsKey)
        } catch {
            assertionFailure("Unable to encode custom units: \(error)")
        }
    }
}
