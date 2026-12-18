// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ReaperPrep",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "ReaperPrep", targets: ["ReaperPrepApp"])],
    dependencies: [
        .package(url: "https://github.com/1998code/SwiftGlass.git", exact: "26.0.1")
    ],
    targets: [
        .executableTarget(
            name: "ReaperPrepApp",
            dependencies: [
                .product(name: "SwiftGlass", package: "SwiftGlass")
            ],
            path: "Sources/ReaperPrepApp",
            resources: [
                .copy("Resources/reaper_bridge.lua"),
                .copy("Resources/AppIcon.png"),
                .copy("Resources/ThirdPartyNotices.txt")
            ]
        )
    ]
)
