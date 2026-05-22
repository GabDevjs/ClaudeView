// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "claudeview",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "claudeview",
            path: "Sources/claudeview"
        )
    ]
)
