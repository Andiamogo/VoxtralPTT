// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "mlx-stt-proto",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/Blaizzy/mlx-audio-swift.git", branch: "main"),
    ],
    targets: [
        .executableTarget(
            name: "mlx-stt-proto",
            dependencies: [
                .product(name: "MLXAudioSTT", package: "mlx-audio-swift"),
                .product(name: "MLXAudioCore", package: "mlx-audio-swift"),
            ],
            path: "Sources"
        ),
    ]
)
