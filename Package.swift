// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VoxtralPTT",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/Blaizzy/mlx-audio-swift.git", branch: "main"),
    ],
    targets: [
        .target(
            name: "VoxtralPTTCore",
            dependencies: [
                .product(name: "MLXAudioSTT", package: "mlx-audio-swift"),
                .product(name: "MLXAudioCore", package: "mlx-audio-swift"),
            ],
            path: "Sources/VoxtralPTTCore",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "VoxtralPTT",
            dependencies: ["VoxtralPTTCore"],
            path: "Sources/VoxtralPTT",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "VoxtralPTTTests",
            dependencies: ["VoxtralPTTCore"],
            path: "Tests/VoxtralPTTTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
