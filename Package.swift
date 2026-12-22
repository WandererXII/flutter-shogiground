// swift-tools-version: 5.9
import PackageDescription

/// Swift Package exposing Shogiground board textures and piece images as an
/// Xcode asset catalog, so iOS/macOS targets (e.g. WidgetKit extensions) can
/// consume the same assets that the Flutter side uses — without a copy script.
///
/// Usage in Package.swift:
///   .package(url: "https://github.com/WandererXII/flutter-shogiground", branch: "main")
///
/// Load assets in Swift:
///   Image("board_kaya1", bundle: ShogigroundAssets.bundle)
///   Image("piece_standard_ryoko_1kanji_up_pawn", bundle: ShogigroundAssets.bundle)
let package = Package(
    name: "ShogigroundAssets",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
    ],
    products: [
        .library(name: "ShogigroundAssets", targets: ["ShogigroundAssets"]),
    ],
    targets: [
        .target(
            name: "ShogigroundAssets",
            path: "swift/Sources/ShogigroundAssets",
            resources: [
                .process("Assets.xcassets"),
            ]
        ),
    ]
)
