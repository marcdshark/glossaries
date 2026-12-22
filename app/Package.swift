// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Glossaries",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "GlossariesCore"),
        .executableTarget(name: "Glossaries", dependencies: ["GlossariesCore"]),
        .testTarget(name: "GlossariesCoreTests", dependencies: ["GlossariesCore"]),
    ]
)
