//
//  ConvertMeUITests.swift
//  ConvertMeUITests
//
//  Copyright (c) 2014+ Dmitry Brant
//

import XCTest

final class ConvertMeUITests: XCTestCase {
    @MainActor private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Launches the app with its default settings.
    @MainActor
    private func launch() {
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
        app.launchArguments = ["--reset-state"]
        app.launch()
    }

    @MainActor
    func testConvertingValues() throws {
        launch()
        // Defaults to converting 1 inch.
        XCTAssertTrue(app.navigationBars["Distance"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["meter (m), 0.0254"].exists)
        XCTAssertTrue(app.buttons["light year (ly), 2.6847821 × 10⁻¹⁸"].exists)
        attachScreenshot("Main screen")

        typeOnNumberPad("Clear", "4", "2")
        XCTAssertTrue(app.buttons["meter (m), 1.0668"].waitForExistence(timeout: 2))

        typeOnNumberPad("Decimal point", "5", "Change sign")
        XCTAssertTrue(app.buttons["inch (in), −42.5"].exists)
        XCTAssertTrue(app.buttons["meter (m), −1.0795"].exists)

        typeOnNumberPad("Delete", "Delete")
        XCTAssertTrue(app.buttons["inch (in), −42"].exists)
        typeOnNumberPad("Change sign")

        // Tapping a unit converts the current value from that unit instead.
        app.buttons["meter (m), 1.0668"].tap()
        XCTAssertTrue(app.buttons["inch (in), 1653.5433071"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["meter (m), 42"].isSelected)
        attachScreenshot("Converting from meters")
    }

    @MainActor
    func testChoosingCategory() throws {
        launch()
        openCategoryMenu()
        attachScreenshot("Category menu")
        menuItem("Energy").tap()
        XCTAssertTrue(app.navigationBars["Energy"].waitForExistence(timeout: 2))

        // Hide most categories, which removes them from the menu.
        openMoreMenu()
        app.buttons["Customize Categories…"].tap()
        XCTAssertTrue(app.navigationBars["Categories"].waitForExistence(timeout: 2))
        app.buttons["Deselect All"].tap()
        XCTAssertFalse(app.buttons["Done"].isEnabled)
        for name in ["Length", "Temperature", "Time"] {
            let cell = app.cells.staticTexts[name]
            for _ in 0..<5 where !cell.isHittable {
                app.collectionViews.firstMatch.swipeUp()
            }
            cell.tap()
        }
        attachScreenshot("Customize categories")
        app.buttons["Done"].tap()

        // The current category was hidden, so the first visible one is selected.
        XCTAssertTrue(app.navigationBars["Length"].waitForExistence(timeout: 2))
        openCategoryMenu()
        XCTAssertTrue(menuItem("Time").waitForExistence(timeout: 2))
        XCTAssertFalse(menuItem("Area").exists)
        menuItem("Temperature").tap()
        XCTAssertTrue(app.navigationBars["Temperature"].waitForExistence(timeout: 2))

        typeOnNumberPad("Clear", "1", "0", "0")
        XCTAssertTrue(app.buttons["fahrenheit (°F), 212"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["kelvin (K), 373.15"].exists)
        attachScreenshot("Temperature")
    }

    @MainActor
    func testShowingAndHidingUnits() throws {
        launch()
        openMoreMenu()
        app.buttons["Show/Hide Units"].tap()
        let foot = app.cells.staticTexts["foot (ft)"]
        XCTAssertTrue(foot.waitForExistence(timeout: 2))
        foot.tap()
        attachScreenshot("Show or hide units")
        app.navigationBars.buttons["Done"].tap()

        XCTAssertTrue(app.buttons["inch (in), 1"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["foot (ft), 0.0833333"].exists)
    }

    @MainActor
    func testCopyingValues() throws {
        launch()
        let meter = app.buttons["meter (m), 0.0254"]
        XCTAssertTrue(meter.waitForExistence(timeout: 5))
        meter.press(forDuration: 1)
        XCTAssertTrue(app.buttons["Copy Conversion"].waitForExistence(timeout: 2))
        attachScreenshot("Context menu")
        app.buttons["Copy Conversion"].tap()
        // The confirmation isn't an accessibility element (VoiceOver announces it instead).
        attachScreenshot("Copied")
        XCTAssertFalse(app.buttons["Copy Conversion"].exists)
    }

    @MainActor
    func testCustomUnits() throws {
        launch()
        openMoreMenu()
        app.buttons["Custom Units…"].tap()
        XCTAssertTrue(app.staticTexts["No Custom Units"].waitForExistence(timeout: 2))
        attachScreenshot("No custom units")

        app.buttons["Add Unit"].firstMatch.tap()
        let name = app.textFields["Name of unit"]
        XCTAssertTrue(name.waitForExistence(timeout: 2))
        name.typeText("smoot")
        let multiplier = app.textFields["Multiplier"]
        multiplier.tap()
        multiplier.press(forDuration: 1.2)
        if app.menuItems["Select All"].waitForExistence(timeout: 1) {
            app.menuItems["Select All"].tap()
        }
        multiplier.typeText("1.7018")
        XCTAssertTrue(app.staticTexts["1 smoot = 1.7018 meter (m)"].waitForExistence(timeout: 2))
        attachScreenshot("New custom unit")
        app.buttons["Add"].tap()

        XCTAssertTrue(app.staticTexts["smoot"].waitForExistence(timeout: 2))
        attachScreenshot("Custom units")
        app.buttons["Done"].tap()

        // The new unit is converted to, like any other. It's at the end of the list.
        let smoot = app.buttons["smoot, 0.0149254"]
        for _ in 0..<5 where !smoot.exists {
            app.collectionViews.firstMatch.swipeUp()
        }
        XCTAssertTrue(smoot.exists)
    }

    @MainActor
    func testAbout() throws {
        launch()
        openMoreMenu()
        app.buttons["About Convert Units"].tap()
        XCTAssertTrue(app.staticTexts["An easy-to-use unit conversion utility."].waitForExistence(timeout: 2))
        attachScreenshot("About")
    }

    @MainActor
    func testLandscapeLayout() throws {
        launch()
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.buttons["Clear"].waitForExistence(timeout: 2))
        Thread.sleep(forTimeInterval: 1) // Let the rotation finish.
        attachScreenshot("Landscape")
        XCUIDevice.shared.orientation = .portrait
    }

    // MARK: - Helpers

    @MainActor
    private func typeOnNumberPad(_ keys: String...) {
        for key in keys {
            app.buttons[key].tap()
        }
    }

    @MainActor
    private func openCategoryMenu() {
        let title = app.navigationBars.firstMatch.buttons.firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
    }


    @MainActor
    private func menuItem(_ label: String) -> XCUIElement {
        let item = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
        _ = item.waitForExistence(timeout: 3)
        return item
    }

    @MainActor
    private func openMoreMenu() {
        let more = app.navigationBars.buttons["More"]
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        more.tap()
    }

    @MainActor
    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
