// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DoOnceCompanion",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "DoOnce", targets: ["DoOnce"])],
    targets: [
        .target(name: "DoOnceCore"),
        .executableTarget(name: "DoOnce", dependencies: ["DoOnceCore"]),
        .testTarget(name: "DoOnceCoreTests", dependencies: ["DoOnceCore"])
    ]
)
