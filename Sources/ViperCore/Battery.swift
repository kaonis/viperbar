import Foundation

public enum Connection: String, Sendable, Codable, CaseIterable {
    case wired, wireless

    public var productID: Int {
        self == .wired ? 0x00E5 : 0x00E6
    }
}

public struct Battery: Equatable, Sendable, Encodable {
    public let connection: Connection
    public let rawLevel: UInt8
    public let charging: Bool?

    public var percent: Int { (Int(rawLevel) * 100 + 127) / 255 }

    public init(connection: Connection, rawLevel: UInt8, charging: Bool?) {
        self.connection = connection
        self.rawLevel = rawLevel
        self.charging = charging
    }

    private enum CodingKeys: String, CodingKey { case connection, percent, rawLevel, charging }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(connection, forKey: .connection)
        try container.encode(percent, forKey: .percent)
        try container.encode(rawLevel, forKey: .rawLevel)
        try container.encode(charging, forKey: .charging)
    }
}

public enum ReadError: Error, Sendable, Equatable, CustomStringConvertible {
    case disconnected
    case unavailable
    case busy
    case invalidReply
    case linkDown

    public var description: String {
        switch self {
        case .disconnected: "Connect the mouse or its receiver."
        case .unavailable: "USB unavailable. Check the connection and try again."
        case .busy: "The mouse is busy. Try again shortly."
        case .invalidReply: "Unexpected battery response. Try refreshing."
        case .linkDown: "Wake the mouse, then refresh."
        }
    }
}
