//
//  AboutView.swift
//  ConvertMe
//
//  Copyright (c) 2014+ Dmitry Brant
//

import ConvertMeKit
import SwiftUI

struct AboutView: View {
    @Environment(ConverterModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private var unitCount: Int {
        model.catalog.categories.reduce(0) { $0 + $1.units.count }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Image(.aboutIcon)
                        .resizable()
                        .frame(width: 112, height: 112)
                        .clipShape(.rect(cornerRadius: 25, style: .continuous))
                        .shadow(color: .black.opacity(0.2), radius: 10, y: 4)
                        .accessibilityHidden(true)

                    VStack(spacing: 4) {
                        Text(verbatim: "ConvertMe")
                            .font(.largeTitle.bold())
                        Text("Version \(version)")
                            .foregroundStyle(.secondary)
                    }

                    Text("An easy-to-use unit conversion utility.")
                        .font(.title3)

                    Text("\(unitCount) units in \(model.catalog.categories.count) categories")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Text(verbatim: "Copyright © 2014+ Defiant Technologies, LLC.\nCreated by Dmitry Brant.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
