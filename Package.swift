// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Macmoji",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "MacmojiCore", path: "Sources/MacmojiCore"),
        .target(name: "MacmojiUI", dependencies: ["MacmojiCore"], path: "Sources/MacmojiUI"),
        .executableTarget(name: "Macmoji", dependencies: ["MacmojiCore", "MacmojiUI"], path: "Sources/Macmoji"),
        .executableTarget(name: "MacmojiPanelCheck", dependencies: ["MacmojiCore", "MacmojiUI"], path: "Sources/MacmojiPanelCheck"),
        .executableTarget(name: "MacmojiVerify", dependencies: ["MacmojiCore"], path: "Sources/MacmojiVerify")
    ]
)
