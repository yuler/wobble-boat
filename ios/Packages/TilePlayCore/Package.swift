// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TilePlayCore",
    platforms: [
        .iOS(.v17),
        .watchOS(.v10),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "TilePlayCore",
            targets: ["TilePlayCore"]
        )
    ],
    targets: [
        .target(
            name: "TilePlayCore",
            path: "Sources/TilePlayCore"
        ),
        .testTarget(
            name: "TilePlayCoreTests",
            dependencies: ["TilePlayCore"],
            path: "Tests/TilePlayCoreTests"
        )
    ]
)
