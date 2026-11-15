//
//  NumberEntry.swift
//  ConvertMeKit
//
//  Copyright (c) 2014+ Dmitry Brant
//

import Foundation

/// A number being typed on the number pad.
public struct NumberEntry: Equatable, Sendable {
    public enum Key: Hashable, Sendable {
        case digit(Int)
        case decimalPoint
        case negate
        case deleteBackward
        case clear
    }

    /// The longest number that can be entered, beyond which digits can't be represented anyway.
    static let maxDigits = 20

    /// The number as typed, always using "." as the decimal separator.
    public private(set) var text: String

    public init(_ text: String = "0") {
        self.text = Self.isValid(text) ? text : "0"
    }

    /// The numeric value of the entry; incomplete numbers such as "-" count as zero.
    public var value: Double {
        Double(text) ?? 0
    }

    /// The number as typed, using the locale's decimal separator.
    public func displayText(locale: Locale = .current) -> String {
        text
            .replacingOccurrences(of: ".", with: locale.decimalSeparator ?? ".")
            .replacingOccurrences(of: "-", with: "−")
    }

    public mutating func press(_ key: Key) {
        switch key {
        case .digit(let digit):
            guard (0...9).contains(digit), text.filter(\.isNumber).count < Self.maxDigits else { return }
            switch text {
            case "0": text = "\(digit)"
            case "-0": text = "-\(digit)"
            default: text += "\(digit)"
            }
        case .decimalPoint:
            if !text.contains(".") {
                text += "."
            }
        case .negate:
            if text.hasPrefix("-") {
                text.removeFirst()
            } else {
                text = "-" + text
            }
        case .deleteBackward:
            text.removeLast()
            if text.isEmpty || text == "-" {
                text = "0"
            }
        case .clear:
            text = "0"
        }
    }

    private static func isValid(_ text: String) -> Bool {
        !text.isEmpty && text.range(of: #"^-?\d+(\.\d*)?$"#, options: .regularExpression) != nil
    }
}
