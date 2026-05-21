// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "FTMSKit",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
    ],
    products: [
        .library(name: "FTMSKit", targets: ["FTMSKit"]),
    ],
    targets: [
        .target(
            name: "FTMSKit",
            path: "Sources/FTMSKit"
        ),
        .testTarget(
            name: "FTMSKitTests",
            dependencies: ["FTMSKit"],
            path: "Tests/FTMSKitTests"
        ),
    ]
)
