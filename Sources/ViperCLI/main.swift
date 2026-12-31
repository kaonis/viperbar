import ViperCore

// The static Linux build only needs the JSON encoder. Avoid linking the full Foundation runtime.
#if canImport(Musl)
    import FoundationEssentials
    import Musl
#elseif os(Windows)
    import FoundationEssentials
    import ucrt
#else
    import Foundation
#endif

func fail(_ message: String, code: Int32) -> Never {
    #if canImport(Musl)
        let bytes = Array((message + "\n").utf8)
        _ = write(STDERR_FILENO, bytes, bytes.count)
    #elseif os(Windows)
        let bytes = Array((message + "\n").utf8)
        _ = _write(2, bytes, UInt32(bytes.count))
    #else
        FileHandle.standardError.write(Data((message + "\n").utf8))
    #endif
    exit(code)
}

private func commandArguments() -> [String] {
    let argv = CommandLine.arguments
    #if canImport(Musl)
        // Swift can return an empty argv when /proc/self/maps is restricted.
        // Keep --help and bad options from falling through to a hardware read.
        if argv.isEmpty {
            let path = URL(fileURLWithPath: "/proc/self/cmdline")
            guard let raw = try? String(contentsOf: path, encoding: .utf8),
                raw.first != "\0", raw.last == "\0"
            else {
                fail("viper-battery: Cannot read the command line. Check access to /proc.", code: 64)
            }
            return raw.dropLast().split(separator: "\0", omittingEmptySubsequences: false)
                .dropFirst().map(String.init)
        }
    #endif
    return Array(argv.dropFirst())
}

let arguments = commandArguments()
let usage = """
    Usage: viper-battery [--json | --help | --version]
    Read the battery level of a supported mouse over USB or its wireless receiver.
    """

switch arguments {
case ["--version"]:
    print("viper-battery \(ViperVersion.current)")
    exit(0)
case ["--help"], ["-h"]:
    print(usage)
    exit(0)
case [], ["--json"]: break
default: fail(usage, code: 64)
}

switch MouseDevice.read() {
case .success(let reading):
    if arguments == ["--json"] {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        print(String(decoding: try encoder.encode(reading), as: UTF8.self))
    } else {
        let status =
            switch reading.charging {
            case .some(true): "Charging"
            case .some(false): "Not charging"
            case .none: "Charge status unknown"
            }
        print(
            "\(reading.model.brand) \(reading.model.name)  \(reading.percent)%  (\(reading.rawLevel)/255)  \(status)  ·  \(reading.connection.rawValue)"
        )
    }
case .failure(let failure):
    fail("viper-battery: \(failure)", code: failure == .disconnected ? 2 : 1)
}
