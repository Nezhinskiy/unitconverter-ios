//
//  CategorySymbols.swift
//  ConvertMeKit
//
//  Copyright (c) 2014+ Dmitry Brant
//

extension UnitCategory {
    /// The name of an SF Symbol that represents the category.
    public var symbolName: String {
        Self.symbolNames[primaryName] ?? "square.grid.2x2"
    }

    private static let symbolNames: [String: String] = [
        "Acceleration": "gauge.with.dots.needle.67percent",
        "Angle": "angle",
        "Area": "square.dashed",
        "Data": "externaldrive",
        "Density": "cube",
        "Distance": "ruler",
        "Energy": "bolt",
        "Flow": "water.waves",
        "Force": "arrow.right.to.line",
        "Light": "lightbulb",
        "Mass": "scalemass",
        "Power": "powerplug",
        "Pressure": "barometer",
        "Radiation dose": "rays",
        "Radioactivity": "atom",
        "SI prefixes": "textformat.123",
        "Speed": "speedometer",
        "Temperature": "thermometer.medium",
        "Time": "clock",
        "Torque": "arrow.clockwise",
        "Volume": "flask",
    ]
}
