// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WobbleBoatCore",
    platforms: [
        .iOS(.v17),
        .watchOS(.v10),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "WobbleBoatCore",
            targets: ["WobbleBoatCore"]
        )
    ],
    targets: [
        .target(
            name: "WobbleBoatCore",
            path: "Sources/WobbleBoatCore"
        ),
        .testTarget(
            name: "WobbleBoatCoreTests",
            dependencies: ["WobbleBoatCore"],
            path: "Tests/WobbleBoatCoreTests"
        )
    ]
)
