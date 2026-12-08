// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "HiveLauncher",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "GridCore", path: "Sources/GridCore"),
        .executableTarget(name: "HiveLauncher", dependencies: ["GridCore"], path: "Sources/HiveLauncher"),
        .testTarget(name: "HiveLauncherTests", dependencies: ["GridCore"], path: "Tests/HiveLauncherTests"),
    ]
)
