import Foundation
import ViperCore

func fail(_ message: String, code: Int32) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(code)
}

let arguments = Array(CommandLine.arguments.dropFirst())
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
