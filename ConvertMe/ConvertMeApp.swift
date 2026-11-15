//
//  ConvertMeApp.swift
//  ConvertMe
//
//  Copyright (c) 2014+ Dmitry Brant
//

import ConvertMeKit
import SwiftUI
import WidgetKit

@main
struct ConvertMeApp: App {
    @State private var model: ConverterModel

    init() {
        #if DEBUG
        // UI tests start from a clean slate.
        if ProcessInfo.processInfo.arguments.contains("--reset-state") {
            SharedStorage.defaults.removePersistentDomain(forName: SharedStorage.appGroupID)
        }
        #endif
        _model = State(initialValue: ConverterModel())
    }

    var body: some Scene {
        WindowGroup {
            ConverterView()
                .environment(model)
                .onChange(of: model.customUnits) {
                    // Widgets can convert to and from custom units too.
                    WidgetCenter.shared.reloadAllTimelines()
                }
        }
    }
}
