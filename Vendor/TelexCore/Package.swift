// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TelexCore",
    platforms: [.macOS(.v14)],
    products: [.library(name: "TelexCore", targets: ["TelexCore"])],
    targets: [
        .target(name: "TelexCore"),
        .testTarget(
            name: "TelexCoreTests",
            dependencies: ["TelexCore"],
            resources: [.copy("Resources/telex_test_suite.csv"), .copy("Resources/spelling_error_cases.tsv")]
        ),
    ]
)
