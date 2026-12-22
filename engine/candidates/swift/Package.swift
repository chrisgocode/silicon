// swift-tools-version: 6.2
import PackageDescription
let package = Package(name: "engine", targets: [
  .executableTarget(name: "engine", swiftSettings: [.unsafeFlags(["-Ounchecked"].filter { _ in Context.environment["UNCHECKED"] != nil })], linkerSettings: [.unsafeFlags(["-Xclang-linker","-mexec-model=reactor","-Xlinker","--strip-all"])]),
])
