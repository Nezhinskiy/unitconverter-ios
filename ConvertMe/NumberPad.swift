//
//  NumberPad.swift
//  ConvertMe
//
//  Copyright (c) 2014+ Dmitry Brant
//

import ConvertMeKit
import SwiftUI

/// The keys for entering a number: digits, decimal point and sign in a 3×4 grid, with tall
/// delete and clear keys beside them.
struct NumberPad: View {
    var keyHeight: CGFloat = 52
    var spacing: CGFloat = 8
    let onKey: (NumberEntry.Key) -> Void

    @State private var pressCount = 0

    private static let columns: [[NumberEntry.Key]] = [
        [.digit(1), .digit(4), .digit(7), .negate],
        [.digit(2), .digit(5), .digit(8), .digit(0)],
        [.digit(3), .digit(6), .digit(9), .decimalPoint],
    ]

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(Self.columns.indices, id: \.self) { column in
                VStack(spacing: spacing) {
                    ForEach(Self.columns[column], id: \.self) { key in
                        keyButton(key, height: keyHeight)
                    }
                }
            }
            VStack(spacing: spacing) {
                keyButton(.deleteBackward, height: keyHeight * 2 + spacing)
                    .buttonRepeatBehavior(.enabled)
                keyButton(.clear, height: keyHeight * 2 + spacing)
            }
        }
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: pressCount)
    }

    private func keyButton(_ key: NumberEntry.Key, height: CGFloat) -> some View {
        Button {
            pressCount += 1
            onKey(key)
        } label: {
            key.label
        }
        .buttonStyle(NumberPadKeyStyle(isAction: key.isAction))
        .frame(height: height)
        .accessibilityLabel(key.accessibilityLabel)
    }
}

private extension NumberEntry.Key {
    /// Whether this key edits the number as a whole, rather than typing a character.
    var isAction: Bool {
        switch self {
        case .deleteBackward, .clear: true
        default: false
        }
    }

    @ViewBuilder
    var label: some View {
        switch self {
        case .digit(let digit):
            Text(verbatim: "\(digit)")
        case .decimalPoint:
            Text(verbatim: Locale.current.decimalSeparator ?? ".")
        case .negate:
            Image(systemName: "plus.forwardslash.minus")
        case .deleteBackward:
            Image(systemName: "delete.left")
        case .clear:
            Text(verbatim: "C")
        }
    }

    var accessibilityLabel: Text {
        switch self {
        case .digit(let digit): Text(verbatim: "\(digit)")
        case .decimalPoint: Text("Decimal point")
        case .negate: Text("Change sign")
        case .deleteBackward: Text("Delete")
        case .clear: Text("Clear")
        }
    }
}

struct NumberPadKeyStyle: ButtonStyle {
    var isAction: Bool

    private static let keyColor = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(white: 0.3, alpha: 1) : .white
    })

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title2.weight(isAction ? .semibold : .regular))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(isAction ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isAction ? Color.accentColor : Self.keyColor)
                    .shadow(color: .black.opacity(0.2), radius: 0, x: 0, y: 1)
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(.black.opacity(configuration.isPressed ? 0.18 : 0))
                    }
            }
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(.rect)
    }
}

#Preview {
    NumberPad { _ in }
        .padding()
        .background(.bar)
}
