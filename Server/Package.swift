// swift-tools-version: 6.2
import PackageDescription
let package = Package(
    name: "SiliconServer",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(path: "../Core"),
        .package(url: "https://github.com/hummingbird-project/hummingbird.git", from: "2.15.0"),
        .package(url: "https://github.com/vapor/postgres-nio.git", from: "1.25.0")
    ],
    targets: [.executableTarget(name: "SiliconServer", dependencies: [
        .product(name: "SiliconCore", package: "Core"),
        .product(name: "Hummingbird", package: "hummingbird"),
        .product(name: "PostgresNIO", package: "postgres-nio")
    ])]
)
