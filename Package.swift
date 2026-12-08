// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "GridLauncher",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "GridCore", path: "Sources/GridCore"),
        .executableTarget(name: "GridLauncher", dependencies: ["GridCore"], path: "Sources/GridLauncher"),
        .testTarget(name: "GridLauncherTests", dependencies: ["GridCore"], path: "Tests/GridLauncherTests"),
    ]
)
