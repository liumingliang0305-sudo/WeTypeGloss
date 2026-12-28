// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "WeTypeGloss",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(name: "WeTypeGloss", resources: [.process("Resources")]),
        .testTarget(name: "WeTypeGlossTests", dependencies: ["WeTypeGloss"]),
    ]
)
