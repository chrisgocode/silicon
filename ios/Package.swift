// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SiliconGame",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "SiliconGame", targets: ["SiliconGame"])],
    targets: [
        // Built from engine/rust by scripts/build-engine-apple.sh.
        .binaryTarget(name: "SiliconEngine", path: "SiliconEngine.xcframework"),
        .target(name: "SiliconGame", dependencies: ["SiliconEngine"], resources: [.copy("Resources/Arcade"), .copy("Resources/foundation.1.json"), .copy("Resources/machines.1.json"), .copy("Resources/machines.2.json"), .copy("Resources/machines.3.json"), .copy("Resources/machines.4.json"), .copy("Resources/networks.1.json"), .copy("Resources/networks.2.json"), .copy("Resources/awakening.1.json"), .copy("Resources/expansion.1.json"), .copy("Resources/infinite.1.json"), .copy("Resources/infinite.2.json"), .copy("Resources/infinite.3.json"), .copy("Resources/tree.1.json"), .copy("Resources/tree.2.json"), .copy("Resources/perks.1.json"), .copy("Resources/perks.2.json"), .copy("Resources/daily.1.json"), .copy("Resources/season.1.json"), .copy("Resources/season.2.json"), .copy("Resources/PrivacyInfo.xcprivacy")]),
        .testTarget(name: "SiliconGameTests", dependencies: ["SiliconGame"], exclude: ["Fixtures"])
    ]
)
#if os(Linux)
// Only for scripts/test-app.sh. Linux has no xcframeworks and lacks a few Apple modules, so ios/Linux stands in for them. Xcode never sees this part.
package.dependencies = [.package(url: "https://github.com/apple/swift-crypto.git", exact: "3.15.1")]
package.targets.removeAll { $0.name == "SiliconEngine" }
package.targets += [
    .systemLibrary(name: "SiliconEngine", path: "Linux/SiliconEngine"),
    .systemLibrary(name: "SQLite3", path: "Linux/SQLite3"),
    .target(name: "os", path: "Linux/os"),
    .target(name: "CryptoKit", dependencies: [.product(name: "Crypto", package: "swift-crypto")], path: "Linux/CryptoKit")
]
for target in package.targets where target.name.hasPrefix("SiliconGame") { target.dependencies += ["SQLite3", "os", "CryptoKit"] }
package.targets.first { $0.name == "SiliconGame" }?.linkerSettings = [.unsafeFlags(["-L\(Context.packageDirectory)/.engine-linux"])]
// The test engine counts second by second, so the tests run optimized. The app code keeps its debug build.
package.targets.first { $0.name == "SiliconGameTests" }?.swiftSettings = [.unsafeFlags(["-O"])]
#endif
