// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ViperBar",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "viper-battery", targets: ["ViperCLI"])
    ],
    targets: [
        .target(
            name: "USBTransport",
            linkerSettings: [.linkedFramework("IOKit", .when(platforms: [.macOS]))]),
        .target(name: "ViperCore", dependencies: ["USBTransport"]),
        .executableTarget(name: "ViperCLI", dependencies: ["ViperCore"]),
        .testTarget(name: "ViperCoreTests", dependencies: ["ViperCore"]),
    ]
)

// Only macOS hosts build the AppKit application. Cross-build the CLI with --product viper-battery.
#if os(macOS)
    package.products.append(.executable(name: "ViperBar", targets: ["ViperBar"]))
    package.targets.append(.executableTarget(name: "ViperBar", dependencies: ["ViperCore"]))
#endif
