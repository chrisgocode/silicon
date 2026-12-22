// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SiliconGame",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "SiliconGame", targets: ["SiliconGame"])],
    targets: [
        .target(name: "SiliconGame"),
        .testTarget(name: "SiliconGameTests", dependencies: ["SiliconGame"], exclude: ["Fixtures"])
    ]
)
