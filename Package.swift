// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Pomi",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "PomiCore"),
        .executableTarget(name: "Pomi", dependencies: ["PomiCore"], swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "PomiCoreTests", dependencies: ["PomiCore"]),
    ]
)
