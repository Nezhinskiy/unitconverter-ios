//
//  ConverterView.swift
//  ConvertMe
//
//  Copyright (c) 2014+ Dmitry Brant
//

import ConvertMeKit
import SwiftUI

/// The main screen: the units of the current category, with the number pad for entering a value.
struct ConverterView: View {
    @Environment(ConverterModel.self) private var model
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var isEditingUnits = false
    @State private var presentedSheet: Sheet?
    @State private var copyCount = 0
    @State private var isShowingCopiedToast = false
    @FocusState private var isKeyboardFocused: Bool

    enum Sheet: String, Identifiable {
        case categories, customUnits, about
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(model.categoryName)
                .navigationBarTitleDisplayMode(.inline)
                .toolbarTitleMenu { categoryMenu }
                .toolbar { toolbarContent }
                .overlay(alignment: .top) { copiedToast }
        }
        .sheet(item: $presentedSheet) { sheet in
            Group {
                switch sheet {
                case .categories: CategoriesView()
                case .customUnits: CustomUnitsView()
                case .about: AboutView()
                }
            }
            .environment(model)
        }
        .focusable(!isEditingUnits)
        .focused($isKeyboardFocused)
        .focusEffectDisabled()
        .onKeyPress(phases: .down, action: handleKeyPress)
        .onAppear { isKeyboardFocused = true }
        .task(id: copyCount) { await showCopiedToast() }
    }

    // MARK: - Layout

    @ViewBuilder
    private var content: some View {
        if isEditingUnits {
            UnitVisibilityList()
        } else if verticalSizeClass == .compact {
            // In landscape on iPhone, the number pad goes beside the list, as in the Android version.
            HStack(spacing: 0) {
                unitList
                NumberPad(keyHeight: 48, onKey: { model.press($0) })
                    .padding(12)
                    .frame(width: 320)
                    .frame(maxHeight: .infinity)
                    .background(.bar, ignoresSafeAreaEdges: [.bottom, .trailing])
            }
        } else {
            unitList
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    NumberPad(keyHeight: horizontalSizeClass == .regular ? 60 : 52, onKey: { model.press($0) })
                        .frame(maxWidth: 560)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity)
                        .background(.bar, ignoresSafeAreaEdges: .bottom)
                }
        }
    }

    private var unitList: some View {
        UnitList(
            onCopy: copyToClipboard,
            onShowHiddenUnits: { withAnimation { isEditingUnits = true } }
        )
    }

    // MARK: - Menus and toolbar

    @ViewBuilder
    private var categoryMenu: some View {
        Picker("Category", selection: Binding(get: { model.categoryName }, set: { model.selectCategory(named: $0) })) {
            ForEach(model.visibleCategoryNames, id: \.self) { name in
                Label(name, systemImage: model.catalog.category(named: name)?.symbolName ?? "square.grid.2x2")
                    .tag(name)
            }
        }
        Section {
            Button("Customize Categories…", systemImage: "slider.horizontal.3") {
                presentedSheet = .categories
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if isEditingUnits {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    withAnimation { isEditingUnits = false }
                }
            }
            ToolbarItem(placement: .bottomBar) {
                Button("Custom Units", systemImage: "ruler") {
                    presentedSheet = .customUnits
                }
                .labelStyle(.titleAndIcon)
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Menu("More", systemImage: "ellipsis") {
                    Button("Show/Hide Units", systemImage: "checklist") {
                        withAnimation { isEditingUnits = true }
                    }
                    Button("Customize Categories…", systemImage: "slider.horizontal.3") {
                        presentedSheet = .categories
                    }
                    Button("Custom Units…", systemImage: "ruler") {
                        presentedSheet = .customUnits
                    }
                    Divider()
                    Button("About Convert Units", systemImage: "info.circle") {
                        presentedSheet = .about
                    }
                }
            }
        }
    }

    // MARK: - Copying

    private func copyToClipboard(_ text: String) {
        UIPasteboard.general.string = text
        copyCount += 1
    }

    @ViewBuilder
    private var copiedToast: some View {
        if isShowingCopiedToast {
            Label("Copied to Clipboard", systemImage: "checkmark.circle.fill")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: .capsule)
                .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
                .accessibilityHidden(true)
        }
    }

    private func showCopiedToast() async {
        guard copyCount > 0 else { return }
        AccessibilityNotification.Announcement("Copied to clipboard").post()
        withAnimation(.snappy) { isShowingCopiedToast = true }
        do {
            try await Task.sleep(for: .seconds(2))
        } catch {
            return // Another copy restarted the timer.
        }
        withAnimation(.smooth) { isShowingCopiedToast = false }
    }

    // MARK: - Hardware keyboard

    private func handleKeyPress(_ press: KeyPress) -> KeyPress.Result {
        guard !isEditingUnits, presentedSheet == nil,
              press.modifiers.isDisjoint(with: [.command, .control, .option]) else {
            return .ignored
        }
        switch press.key {
        case .delete:
            model.press(.deleteBackward)
            return .handled
        case .escape, .clear, .deleteForward:
            model.press(.clear)
            return .handled
        default:
            break
        }
        switch press.characters {
        case let digit where digit.count == 1 && digit.first!.isASCII && digit.first!.isWholeNumber:
            model.press(.digit(digit.first!.wholeNumberValue!))
        case ".", ",", Locale.current.decimalSeparator ?? ".":
            model.press(.decimalPoint)
        case "-", "_":
            model.press(.negate)
        default:
            return .ignored
        }
        return .handled
    }
}

#Preview {
    ConverterView()
        .environment(ConverterModel(defaults: UserDefaults(suiteName: "preview")!))
}
