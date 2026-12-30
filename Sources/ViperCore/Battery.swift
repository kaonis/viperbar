public enum Connection: String, Sendable, Codable {
    case wired, wireless
}

public struct Battery: Equatable, Sendable, Encodable {
    public let model: MouseIdentity
    public let link: String
    public let connection: Connection
    public let rawLevel: UInt8
    public let charging: Bool?

    public var percent: Int { (Int(rawLevel) * 100 + 127) / 255 }

    init(connection: Connection, rawLevel: UInt8, charging: Bool?, model: MouseIdentity, link: String) {
        self.model = model
        self.link = link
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
    case permissionDenied
    case busy
    case invalidReply
    case linkDown

    public var description: String {
        switch self {
        case .disconnected: "Connect the mouse or its receiver."
        case .unavailable: "USB unavailable. Check the connection and try again."
        case .permissionDenied: "USB access denied. Check device permissions for the active user."
        case .busy: "The mouse is busy. Try again shortly."
        case .invalidReply: "Unexpected battery response. Try refreshing."
        case .linkDown: "Wake the mouse, then refresh."
        }
    }
}
