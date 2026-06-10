// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "StandaloneProgram",
    platforms: [.macOS(.v12)],
    dependencies: [
        .package(path: "../.."),
    ],
    targets: [
        .executableTarget(
            name: "StandaloneProgram",
            dependencies: [
                .product(name: "AgenticSwift", package: "AgenticSwift"),
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)
