// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "TimeCop",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .library(
            name: "TimeCopCore",
            targets: ["TimeCopCore"]
        ),
        .executable(
            name: "TimeCop",
            targets: ["TimeCop"]
        )
    ],
    targets: [
        .target(
            name: "TimeCopCore",
            path: "Sources/TimeCopCore",
            resources: [
                .process("Resources")
            ]
        ),
        .executableTarget(
            name: "TimeCop",
            dependencies: ["TimeCopCore"],
            path: "Sources/TimeCopApp"
        ),
        .testTarget(
            name: "TimeCopTests",
            dependencies: ["TimeCopCore"],
            path: "Tests/TimeCopTests"
        )
    ],
    swiftLanguageModes: [.v5]
)
