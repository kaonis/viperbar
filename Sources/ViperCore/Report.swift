import Foundation

// Viper V4 Pro HID feature reports. Keep the protocol surface restricted to
// these two queries. A receiver can stay attached while the mouse is off.
enum Query: UInt8 {
    case level = 0x80
    case charging = 0x84

    static let size = 90

    var request: [UInt8] {
        var bytes = [UInt8](repeating: 0, count: Self.size)
        bytes[1] = 0x1F
        bytes[5] = 2
        bytes[6] = 7
        bytes[7] = rawValue
        bytes[88] = bytes[2..<88].reduce(0, ^)
        return bytes
    }

    func decode(_ reply: [UInt8]) throws(ReadError) -> UInt8 {
        guard reply.count == Self.size, reply[1] == 0x1F,
            reply[2...4].allSatisfy({ $0 == 0 }),
            reply[6] == 7, reply[7] == rawValue,
            reply[88] == reply[2..<88].reduce(0, ^)
        else { throw .invalidReply }
        switch reply[0] {
        case 1: throw .busy
        case 4: throw .linkDown
        case 2 where reply[5] == 2: return reply[9]
        default: throw .invalidReply
        }
    }
}

struct BatteryReader {
    let exchange: (Query) throws(ReadError) -> [UInt8]

    private func read(_ query: Query) throws(ReadError) -> UInt8 {
        do {
            return try query.decode(exchange(query))
        } catch .busy {
            // One bounded retry. Each exchange already waits for the receiver.
            return try query.decode(exchange(query))
        }
    }

    func sample(_ connection: Connection) throws(ReadError) -> Battery {
        let level = try read(.level)
        let charging: Bool?
        switch try? read(.charging) {
        case 0: charging = false
        case 1: charging = true
        default: charging = nil
        }
        return Battery(connection: connection, rawLevel: level, charging: charging)
    }
}
