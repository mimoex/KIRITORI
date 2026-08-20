// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "KIRITORI",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "KIRITORI", targets: ["KIRITORI"])
    ],
    targets: [
        .executableTarget(
            name: "KIRITORI",
            path: "Sources/KIRITORI"
        ),
        .testTarget(
            name: "KIRITORITests",
            dependencies: ["KIRITORI"]
        )
    ]
)
