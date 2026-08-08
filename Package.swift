// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "ClipboardHistoryApp",
    platforms: [.macOS(.v12)],
    targets: [
        .executableTarget(
            name: "ClipboardHistoryApp",
            path: "Sources/ClipboardHistoryApp"
        )
    ]
)
