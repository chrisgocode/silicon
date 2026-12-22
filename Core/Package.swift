// swift-tools-version: 6.2
import PackageDescription
let package = Package(
    name: "SiliconCore",
    platforms: [.iOS(.v17), .macOS(.v15)],
    products: [.library(name: "SiliconCore", targets: ["SiliconCore"])],
    targets: [
        .target(name: "SiliconCore"),
        .testTarget(name: "SiliconCoreTests", dependencies: ["SiliconCore"])
    ]
)
