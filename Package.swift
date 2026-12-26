// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TelexKey",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "Vendor/TelexCore")],
    targets: [
        .target(name: "TelexKeyKit", dependencies: [.product(name: "TelexCore", package: "TelexCore")]),
        .executableTarget(name: "TelexKey", dependencies: ["TelexKeyKit"]),
        .testTarget(name: "TelexKeyKitTests", dependencies: ["TelexKeyKit"]),
    ],
    swiftLanguageModes: [.v5]
)
