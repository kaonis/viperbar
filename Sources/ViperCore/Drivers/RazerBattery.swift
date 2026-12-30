import Foundation

// Viper V4 Pro HID feature reports. Keep the protocol surface restricted to
// these two queries. A receiver can stay attached while the mouse is off.
enum RazerQuery: UInt8 {
    case level = 0x80
    case charging = 0x84

    static let size = 90

    func request(transaction: UInt8) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: Self.size)
        bytes[1] = transaction
        bytes[5] = 2
        bytes[6] = 7
        bytes[7] = rawValue
        bytes[88] = bytes[2..<88].reduce(0, ^)
        return bytes
    }

    func decode(_ reply: [UInt8], transaction: UInt8) throws(ReadError) -> UInt8 {
        guard reply.count == Self.size, reply[1] == transaction,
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

struct RazerBattery: BatteryDriver {
    let transaction: UInt8

    func read(using channel: any FeatureChannel) throws(ReadError) -> BatteryValue {
        func send(_ query: RazerQuery) throws(ReadError) -> UInt8 {
            let reply = try channel.exchange(
                reportID: 0, query: query.request(transaction: transaction),
                responseSize: RazerQuery.size, delayMS: 60)
            return try query.decode(reply, transaction: transaction)
        }

        func read(_ query: RazerQuery) throws(ReadError) -> UInt8 {
            do {
                return try send(query)
            } catch .busy {
                // One bounded retry. Each exchange already waits for the receiver.
                return try send(query)
            }
        }

        let level = try read(.level)
        let charging: Bool?
        switch try? read(.charging) {
        case 0: charging = false
        case 1: charging = true
        default: charging = nil
        }
        return BatteryValue(level: level, charging: charging)
    }
}
