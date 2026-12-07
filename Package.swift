// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "MDE",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "MDE", targets: ["MDE"])
    ],
    targets: [
        .executableTarget(
            name: "MDE",
            path: "Sources/MDE"
        ),
        .testTarget(
            name: "MDETests",
            dependencies: ["MDE"],
            path: "Tests/MDETests"
        )
    ]
)
