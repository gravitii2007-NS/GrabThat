// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "GrabThat",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "GrabThat",
            path: "Sources/GrabThat"
        )
    ]
)
