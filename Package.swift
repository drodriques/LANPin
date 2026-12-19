// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LANPin",
    platforms: [.macOS(.v14)],
    products: [.library(name: "LANPinCore", targets: ["LANPinCore"])],
    targets: [
        .target(name: "LANPinCore"),
        .testTarget(name: "LANPinCoreTests", dependencies: ["LANPinCore"])
    ]
)
