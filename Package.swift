// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Moonletters",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "MoonlettersCore"),
        .executableTarget(name: "Moonletters", dependencies: ["MoonlettersCore"]),
        .testTarget(name: "MoonlettersTests", dependencies: ["MoonlettersCore"]),
    ]
)
