// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NetworkModes",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "NetworkModes", targets: ["NetworkModes"]),
        .executable(name: "network-modes", targets: ["NetworkModesCLI"]),
        .library(name: "NetworkModesCore", targets: ["NetworkModesCore"]),
    ],
    targets: [
        .target(name: "NetworkModesCore"),
        .executableTarget(name: "NetworkModes", dependencies: ["NetworkModesCore"]),
        .executableTarget(name: "NetworkModesCLI", dependencies: ["NetworkModesCore"]),
        .testTarget(name: "NetworkModesCoreTests", dependencies: ["NetworkModesCore"]),
    ]
)
