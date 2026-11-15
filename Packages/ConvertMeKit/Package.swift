// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ConvertMeKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ConvertMeKit", targets: ["ConvertMeKit"]),
    ],
    targets: [
        .target(
            name: "ConvertMeKit",
            resources: [.copy("Resources/units.txt")]
        ),
        .testTarget(
            name: "ConvertMeKitTests",
            dependencies: ["ConvertMeKit"]
        ),
    ]
)
