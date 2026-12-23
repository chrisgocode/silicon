// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SiliconGame",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "SiliconGame", targets: ["SiliconGame"])],
    targets: [
        // Built from engine/rust by scripts/build-engine-apple.sh.
        .binaryTarget(name: "SiliconEngine", path: "SiliconEngine.xcframework"),
        .target(name: "SiliconGame", dependencies: ["SiliconEngine"], resources: [.copy("Resources/foundation.1.json"), .copy("Resources/machines.1.json"), .copy("Resources/machines.2.json"), .copy("Resources/PrivacyInfo.xcprivacy")]),
        .testTarget(name: "SiliconGameTests", dependencies: ["SiliconGame"], exclude: ["Fixtures"])
    ]
)
