// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ViperBar",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "ViperBar", targets: ["ViperBar"]),
        .executable(name: "viper-battery", targets: ["ViperCLI"]),
    ],
    targets: [
        .target(name: "USBTransport", linkerSettings: [.linkedFramework("IOKit")]),
        .target(name: "ViperCore", dependencies: ["USBTransport"]),
        .executableTarget(name: "ViperBar", dependencies: ["ViperCore"]),
        .executableTarget(name: "ViperCLI", dependencies: ["ViperCore"]),
        .testTarget(name: "ViperCoreTests", dependencies: ["ViperCore"]),
    ]
)
