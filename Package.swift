// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "GlassCommander",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GlassCommanderKit", targets: ["GlassCommanderKit"]),
        .executable(name: "GlassCommander", targets: ["GlassCommander"])
    ],
    targets: [
        .target(name: "GlassCommanderKit"),
        .executableTarget(name: "GlassCommander", dependencies: ["GlassCommanderKit"])
    ]
)
