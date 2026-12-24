// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "TokenMeter",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "TokenMeter", targets: ["TokenMeter"])
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1"),
        .package(url: "https://github.com/facebook/zstd", exact: "1.6.0")
    ],
    targets: [
        .executableTarget(
            name: "TokenMeter",
            dependencies: [
                .product(name: "Sparkle", package: "Sparkle"),
                .product(name: "libzstd", package: "zstd")
            ],
            path: "Sources/TokenMeter",
            linkerSettings: [
                .linkedLibrary("sqlite3"),
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])
            ]
        )
    ]
)
