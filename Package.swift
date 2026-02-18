// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DiskVisualizer",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "DiskVisualizer", targets: ["DiskVisualizerApp"])
    ],
    targets: [
        .executableTarget(
            name: "DiskVisualizerApp",
            path: "Sources/DiskVisualizerApp"
        )
    ]
)
