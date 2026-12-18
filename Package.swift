// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Limits",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Limits", targets: ["Limits"])],
    targets: [
        .target(name: "LimitsCore"),
        .executableTarget(name: "Limits", dependencies: ["LimitsCore"]),
        .testTarget(name: "LimitsCoreTests", dependencies: ["LimitsCore"]),
        .testTarget(name: "LimitsUITests", dependencies: ["Limits", "LimitsCore"])
    ]
)
