// swift-tools-version: 6.0
import PackageDescription

let core = Target.target(name: "ViperCore", dependencies: ["USBTransport"])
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
        core,
        .executableTarget(name: "ViperCLI", dependencies: ["ViperCore"]),
        .testTarget(name: "ViperCoreTests", dependencies: ["ViperCore"]),
    ]
)

// Only macOS hosts build the AppKit application. Cross-build the CLI with --product viper-battery.
#if os(macOS)
    package.products.append(.executable(name: "ViperBar", targets: ["ViperBar"]))
    package.targets.append(.executableTarget(name: "ViperBar", dependencies: ["ViperCore"]))
    package.targets.append(.testTarget(name: "MacAppTests", dependencies: ["ViperBar", "ViperCore"]))
#elseif os(Linux)
    // Keep headless builds and the musl CLI free of desktop dependencies.
    // build-linux-tray.sh builds the Qt archive in a separate CMake directory.
    if let shell = Context.environment["VIPERBAR_LINUX_SHELL"] {
        package.targets.append(.systemLibrary(name: "LinuxShell", path: "Sources/LinuxShell/API"))
        package.products.append(.executable(name: "ViperBar", targets: ["ViperTray"]))
        package.targets.append(
            .executableTarget(
                name: "ViperTray", dependencies: ["ViperCore", "LinuxShell"],
                linkerSettings: [
                    .unsafeFlags(["-Xlinker", shell]),
                    .linkedLibrary("Qt6Widgets"), .linkedLibrary("Qt6Gui"), .linkedLibrary("Qt6DBus"),
                    .linkedLibrary("Qt6Core"), .linkedLibrary("udev"), .linkedLibrary("stdc++"),
                ]))
    }
#elseif os(Windows)
    func windowsLibraries(_ names: String...) -> [LinkerSetting] {
        names.map { .linkedLibrary($0, .when(platforms: [.windows])) }
    }

    core.dependencies.append(.target(name: "WindowsHID", condition: .when(platforms: [.windows])))
    package.targets.append(
        .target(name: "WindowsHID", linkerSettings: windowsLibraries("hid", "setupapi", "cfgmgr32")))
    package.targets.append(
        .target(
            name: "WindowsShell",
            linkerSettings: windowsLibraries(
                "hid", "shell32", "user32", "gdi32", "gdiplus", "dwmapi", "comctl32", "advapi32", "wtsapi32",
                "uuid")))
    package.products.append(.executable(name: "ViperBar", targets: ["ViperTray"]))
    package.targets.append(
        .executableTarget(
            name: "ViperTray", dependencies: ["ViperCore", "WindowsShell"],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "/SUBSYSTEM:WINDOWS", "-Xlinker", "/ENTRY:mainCRTStartup"])
            ]))
#endif
