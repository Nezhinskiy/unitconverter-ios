# unitconverter-ios

Unit conversion app for iOS and iPadOS: a port of [unitconverter-android](../unitconverter-android),
with the same units and features.

## Features

- Pick a category of units from the menu in the navigation bar. The categories shown in the menu can
  be customized.
- Tap on a specific unit to apply the current value to that unit. The other units in the category will
  adjust their values.
- Use the number pad (or a hardware keyboard) to modify the current value.
- Touch and hold a unit to copy its value, or the whole conversion, to the clipboard.
- Show or hide individual units, and define your own custom units based on existing ones.
- A home screen widget converts between two units of your choice, with buttons for changing the
  value and swapping the units.

## Project structure

| Path | Contents |
| --- | --- |
| `ConvertMe/` | The app (SwiftUI). |
| `ConvertMeWidget/` | The widget extension (WidgetKit, App Intents). |
| `Packages/ConvertMeKit/` | Local Swift package with the unit definitions (`units.txt`, shared with the Android app), conversion and formatting logic, and the app's model, plus its unit tests. |
| `ConvertMeUITests/` | UI tests. |
| `Config/` | Entitlements. The app and widget share data through the App Group `group.com.defianttech.convertme`. |
| `art/` | Source artwork for the app icon, and `make_icons.py`, which renders the icons with Inkscape. |

Requires Xcode 26 or later; the app runs on iOS 17 and later. To run on a device, choose your
development team in the Signing & Capabilities settings of both the `ConvertMe` and
`ConvertMeWidgetExtension` targets.

## Tests

Run all tests (unit tests of `ConvertMeKit` and UI tests) from Xcode with ⌘U, or:

    xcodebuild test -project ConvertMe.xcodeproj -scheme ConvertMe -destination 'platform=iOS Simulator,name=iPhone 17 Pro'

The unit tests can also be run on the Mac with `swift test` in `Packages/ConvertMeKit`.

## License

    Copyright 2014+ Dmitry Brant
    See LICENSE file in the repository.
