// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Macmoji",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Macmoji", path: "Sources/Macmoji")
    ]
)
