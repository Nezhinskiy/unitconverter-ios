//
//  ValueFormatter.swift
//  ConvertMeKit
//
//  Copyright (c) 2014+ Dmitry Brant
//

import Foundation

/// Formats converted values for display.
///
/// Values are shown with up to 7 decimal places. Very large and very small values are shown in
/// scientific notation, with up to 7 decimal places in the mantissa.
public enum ValueFormatter {
    static let fractionDigits = 7
    static let scientificUpperThreshold = 1e6
    static let scientificLowerThreshold = 1e-6

    /// The parts of a formatted value.
    public struct Components: Equatable, Sendable {
        /// The value, or the mantissa if `exponent` isn't nil.
        public var significand: String
        /// The power of ten that the significand is multiplied by, in scientific notation.
        public var exponent: Int?
    }

    public static func components(_ value: Double, locale: Locale = .current) -> Components {
        guard value.isFinite else {
            return Components(significand: value.isNaN ? "NaN" : (value < 0 ? "−∞" : "∞"))
        }
        // Avoid showing "-0".
        let value = value == 0 ? 0 : value
        let magnitude = abs(value)
        guard magnitude > scientificUpperThreshold || (magnitude < scientificLowerThreshold && magnitude > 0) else {
            return Components(significand: decimalString(value, locale: locale))
        }
        var exponent = Int(log10(magnitude).rounded(.down))
        var mantissa = rounded(scale(value, byPowerOfTen: -exponent))
        // Correct for rounding errors in the logarithm or for the rounding of the mantissa.
        if abs(mantissa) >= 10 {
            exponent += 1
            mantissa = rounded(scale(value, byPowerOfTen: -exponent))
        } else if abs(mantissa) < 1 {
            exponent -= 1
            mantissa = rounded(scale(value, byPowerOfTen: -exponent))
        }
        return Components(significand: decimalString(mantissa, locale: locale), exponent: exponent)
    }

    /// The value formatted for display, e.g. `1234.5` or `1.2345679 × 10⁷`, with a proper minus
    /// sign for negative values.
    public static func displayString(_ value: Double, locale: Locale = .current) -> String {
        let parts = components(value, locale: locale)
        let significand = parts.significand.replacingOccurrences(of: "-", with: "−")
        guard let exponent = parts.exponent else {
            return significand
        }
        return "\(significand) × 10\(superscript(exponent))"
    }

    /// The value formatted as plain text, suitable for copying, e.g. `1234.5` or `1.2345679E7`.
    public static func plainString(_ value: Double, locale: Locale = .current) -> String {
        let parts = components(value, locale: locale)
        guard let exponent = parts.exponent else {
            return parts.significand
        }
        return "\(parts.significand)E\(exponent)"
    }

    /// Formats a value that the user will edit as text, e.g. a multiplier, using as many digits as
    /// needed to represent it, but without exposing binary rounding errors (0.3048 rather than
    /// 0.30479999999999996).
    public static func editableString(_ value: Double, locale: Locale = .current) -> String {
        var text = String(format: "%.15g", locale: nil, value)
        if text.contains("e") {
            text = text.replacingOccurrences(of: "e+", with: "e")
        }
        return text.replacingOccurrences(of: ".", with: locale.decimalSeparator ?? ".")
    }

    /// Parses a number typed by the user, accepting both "." and the locale's decimal separator.
    public static func parse(_ text: String, locale: Locale = .current) -> Double? {
        var normalized = text.trimmingCharacters(in: .whitespaces)
        if let separator = locale.decimalSeparator, separator != "." {
            normalized = normalized.replacingOccurrences(of: separator, with: ".")
        }
        normalized = normalized.replacingOccurrences(of: "−", with: "-")
        guard let value = Double(normalized), value.isFinite else {
            return nil
        }
        return value
    }

    static func decimalString(_ value: Double, locale: Locale) -> String {
        value.formatted(.number
            .locale(locale)
            .grouping(.never)
            .precision(.fractionLength(0...fractionDigits))
            .rounded(rule: .toNearestOrEven))
    }

    private static func rounded(_ value: Double) -> Double {
        let factor = pow(10, Double(fractionDigits))
        return (value * factor).rounded(.toNearestOrEven) / factor
    }

    /// Multiplies the value by 10^power, in two steps, so that the power of ten doesn't overflow
    /// or underflow for values near the limits of `Double`.
    private static func scale(_ value: Double, byPowerOfTen power: Int) -> Double {
        let half = power / 2
        return value * pow(10, Double(half)) * pow(10, Double(power - half))
    }

    private static let superscriptDigits: [Character: Character] = [
        "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴",
        "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹", "-": "⁻",
    ]

    static func superscript(_ number: Int) -> String {
        String(String(number).map { superscriptDigits[$0] ?? $0 })
    }
}

/// Exact decimal arithmetic for values that the user increments repeatedly, so that binary
/// rounding errors don't accumulate (1.4 + 0.1 gives 1.5, rather than 1.5000000000000002).
public enum DecimalMath {
    public static func add(_ a: Double, _ b: Double) -> Double {
        guard let x = Decimal(string: String(a), locale: Locale(identifier: "en_US_POSIX")),
              let y = Decimal(string: String(b), locale: Locale(identifier: "en_US_POSIX")) else {
            return a + b
        }
        let sum = x + y
        return Double(sum.description) ?? a + b
    }
}
