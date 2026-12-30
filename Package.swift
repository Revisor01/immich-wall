// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ImmichWall",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "ImmichWallKern", swiftSettings: [.swiftLanguageMode(.v5)]),
        .executableTarget(name: "ImmichWall", dependencies: ["ImmichWallKern"], swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "ImmichWallKernTests", dependencies: ["ImmichWallKern"], swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
