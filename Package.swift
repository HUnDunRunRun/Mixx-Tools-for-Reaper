// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ReaperPrep",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "ReaperPrep", targets: ["ReaperPrepApp"])],
    targets: [
        .executableTarget(
            name: "ReaperPrepApp",
            path: "Sources/ReaperPrepApp",
            resources: [.copy("Resources/reaper_bridge.lua"), .copy("Resources/AppIcon.png")]
        )
    ]
)
