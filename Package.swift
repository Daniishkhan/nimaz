// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "Nimaz",
    platforms: [
        .macOS(.v26),
    ],
    products: [
        .library(name: "NimazCore", targets: ["NimazCore"]),
        .executable(name: "NimazApp", targets: ["NimazApp"]),
    ],
    dependencies: [
        .package(url: "https://github.com/batoulapps/adhan-swift.git", exact: "1.5.0"),
    ],
    targets: [
        .target(
            name: "NimazCore",
            dependencies: [
                .product(name: "Adhan", package: "adhan-swift"),
            ]
        ),
        .executableTarget(
            name: "NimazApp",
            dependencies: ["NimazCore"]
        ),
        .testTarget(
            name: "NimazCoreTests",
            dependencies: ["NimazCore"]
        ),
        .testTarget(
            name: "NimazAppTests",
            dependencies: ["NimazApp"]
        ),
    ]
)
