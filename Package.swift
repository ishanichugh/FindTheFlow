// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "HamiltonianPuzzle",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "PuzzleCore", targets: ["PuzzleCore"]),
        .executable(name: "PuzzleGen", targets: ["PuzzleGen"]),
    ],
    targets: [
        .target(
            name: "PuzzleCore",
            path: "Sources/PuzzleCore"
        ),
        .executableTarget(
            name: "PuzzleGen",
            dependencies: ["PuzzleCore"],
            path: "Sources/PuzzleGen"
        ),
        .testTarget(
            name: "PuzzleCoreTests",
            dependencies: ["PuzzleCore"],
            path: "Tests/PuzzleCoreTests"
        ),
    ]
)
