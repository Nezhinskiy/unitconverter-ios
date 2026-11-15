//
//  ConversionWidget.swift
//  ConvertMeWidget
//
//  Copyright (c) 2014+ Dmitry Brant
//

import AppIntents
import ConvertMeKit
import SwiftUI
import WidgetKit

@main
struct ConvertMeWidgetBundle: WidgetBundle {
    var body: some Widget {
        ConversionWidget()
    }
}

/// A widget that converts a value between two units, with buttons for changing the value and
/// swapping the units.
struct ConversionWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "ConversionWidget", intent: ConversionWidgetIntent.self,
                               provider: ConversionProvider()) { entry in
            ConversionWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [Color(red: 0.33, green: 0.58, blue: 1), Color(red: 0.2, green: 0.42, blue: 0.96)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                }
        }
        .configurationDisplayName("Convert Units")
        .description("Converts a value between two units. Tap + or − to change the value, or swap the units.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct ConversionEntry: TimelineEntry {
    let date: Date
    let categoryName: String
    let symbolName: String
    let fromUnit: ConversionUnit
    let toUnit: ConversionUnit
    let value: Double
    let increment: Double
    let conversionKey: String

    var convertedValue: Double { toUnit.convert(value, from: fromUnit) }
}

struct ConversionProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ConversionEntry {
        entry(for: ConversionWidgetIntent())
    }

    func snapshot(for configuration: ConversionWidgetIntent, in context: Context) async -> ConversionEntry {
        entry(for: configuration)
    }

    func timeline(for configuration: ConversionWidgetIntent, in context: Context) async -> Timeline<ConversionEntry> {
        // The entry only changes when the user taps a button or changes custom units in the app,
        // which reload the timeline.
        Timeline(entries: [entry(for: configuration)], policy: .never)
    }

    private func entry(for configuration: ConversionWidgetIntent) -> ConversionEntry {
        let catalog = WidgetData.catalog()
        let conversion = WidgetData.conversion(for: configuration, in: catalog)
        let key = WidgetStateStore.key(categoryIndex: conversion.category.index,
                                       unitIDs: (conversion.from.id, conversion.to.id))
        let state = WidgetStateStore.state(forKey: key)
        let isSwapped = state?.fromUnitID == conversion.to.id && conversion.to.id != conversion.from.id
        return ConversionEntry(
            date: .now,
            categoryName: conversion.category.displayName,
            symbolName: conversion.category.symbolName,
            fromUnit: isSwapped ? conversion.to : conversion.from,
            toUnit: isSwapped ? conversion.from : conversion.to,
            value: state?.value ?? 1,
            increment: configuration.increment.isFinite && configuration.increment != 0 ? configuration.increment : 1,
            conversionKey: key)
    }
}

struct ConversionWidgetView: View {
    let entry: ConversionEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if family == .systemMedium {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        header
                        Spacer(minLength: 0)
                        values
                    }
                    Spacer(minLength: 0)
                    VStack(spacing: 8) {
                        increaseButton
                        swapButton
                        decreaseButton
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    values
                    Spacer(minLength: 0)
                    HStack {
                        decreaseButton
                        Spacer(minLength: 4)
                        swapButton
                        Spacer(minLength: 4)
                        increaseButton
                    }
                }
            }
        }
        .foregroundStyle(.white)
    }

    private var header: some View {
        Label(entry.categoryName, systemImage: entry.symbolName)
            .font(.caption.weight(.semibold))
            .textCase(.uppercase)
            .opacity(0.8)
            .lineLimit(1)
    }

    private var values: some View {
        VStack(alignment: .leading, spacing: 6) {
            valueBlock(value: entry.value, unit: entry.fromUnit)
            valueBlock(value: entry.convertedValue, unit: entry.toUnit)
                .opacity(0.9)
        }
    }

    private func valueBlock(value: Double, unit: ConversionUnit) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(ValueFormatter.displayString(value))
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText(value: value))
                .widgetAccentable()
                .invalidatableContent()
            Text(unit.name)
                .font(.caption)
                .opacity(0.85)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private var increaseButton: some View {
        Button(intent: AdjustValueIntent(conversionKey: entry.conversionKey, unitID: entry.fromUnit.id,
                                         amount: entry.increment)) {
            Image(systemName: "plus")
                .accessibilityLabel(Text("Increase by \(ValueFormatter.displayString(entry.increment))"))
        }
        .buttonStyle(WidgetButtonStyle())
    }

    private var decreaseButton: some View {
        Button(intent: AdjustValueIntent(conversionKey: entry.conversionKey, unitID: entry.fromUnit.id,
                                         amount: -entry.increment)) {
            Image(systemName: "minus")
                .accessibilityLabel(Text("Decrease by \(ValueFormatter.displayString(entry.increment))"))
        }
        .buttonStyle(WidgetButtonStyle())
    }

    private var swapButton: some View {
        Button(intent: SwapUnitsIntent(conversionKey: entry.conversionKey, newFromUnitID: entry.toUnit.id)) {
            Image(systemName: "arrow.up.arrow.down")
                .accessibilityLabel(Text("Swap units"))
        }
        .buttonStyle(WidgetButtonStyle())
    }
}

private struct WidgetButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.bold))
            .frame(width: 40, height: 30)
            .background(.white.opacity(configuration.isPressed ? 0.35 : 0.22), in: .capsule)
            .widgetAccentable()
    }
}

#Preview(as: .systemSmall) {
    ConversionWidget()
} timeline: {
    let catalog = UnitCatalog.builtIn
    let distance = catalog.category(named: "Distance")!
    ConversionEntry(date: .now, categoryName: distance.displayName, symbolName: distance.symbolName,
                    fromUnit: distance.unit(withID: 10)!, toUnit: distance.unit(withID: 2)!,
                    value: 1, increment: 1, conversionKey: "preview")
}
