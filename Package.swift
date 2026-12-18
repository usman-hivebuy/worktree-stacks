// swift-tools-version:5.9
// For editing in Xcode (open Package.swift). Build the app bundle with ./build.sh.
import PackageDescription

let package = Package(
    name: "WorktreeStacks",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "WorktreeStacks", path: "Sources/WorktreeStacks")
    ]
)
