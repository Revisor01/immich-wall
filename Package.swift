// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ImmichWall",
    platforms: [.macOS(.v15), .tvOS(.v18)],
    products: [.library(name: "ImmichWallKern", targets: ["ImmichWallKern"])],
    targets: [
        .target(name: "ImmichWallKern"),
        .executableTarget(name: "ImmichWall", dependencies: ["ImmichWallKern"]),
        .testTarget(name: "ImmichWallKernTests", dependencies: ["ImmichWallKern"]),
    ]
)
