import Foundation
import Testing

@testable import ViperCore

// Fixed known-good responses from a Viper V4 Pro. Independent of request encoding.
private func packet(_ prefix: [UInt8], _ checksum: UInt8) -> [UInt8] {
    prefix + [UInt8](repeating: 0, count: 88 - prefix.count) + [checksum, 0]
}

private let level = packet([2, 31, 0, 0, 0, 2, 7, 128, 0, 100], 0xE1)
private let unplugged = packet([2, 31, 0, 0, 0, 2, 7, 132, 0, 0], 0x81)
private let plugged = packet([2, 31, 0, 0, 0, 2, 7, 132, 0, 1], 0x80)

@Test func queryFrames() {
    #expect(Query.level.request == packet([0, 31, 0, 0, 0, 2, 7, 128], 0x85))
    #expect(Query.charging.request == packet([0, 31, 0, 0, 0, 2, 7, 132], 0x81))
}

@Test func wiredCharging() throws {
    let reader = BatteryReader { $0 == .level ? level : plugged }
    let sample = try reader.sample(.wired)
    #expect(sample.charging == true)
    #expect(sample.percent == 39)
    #expect(sample.connection.productID == 229)
}

@Test func wirelessBusyOnceThenReady() throws {
    var queries = [Query]()
    let reader = BatteryReader { query in
        queries.append(query)
        if queries.count == 1 {
            var busy = level
            busy[0] = 1
            return busy
        }
        return query == .level ? level : unplugged
    }
    let sample = try reader.sample(.wireless)
    #expect(queries == [.level, .level, .charging])
    #expect(sample.charging == false)
    #expect(sample.connection.productID == 230)
}

@Test func busyIsBounded() {
    var calls = 0
    let reader = BatteryReader { _ in
        calls += 1
        var busy = level
        busy[0] = 1
        return busy
    }
    #expect(throws: ReadError.busy) { try reader.sample(.wireless) }
    #expect(calls == 2)
}

@Test func sleepingMouseCannotBecomeZeroPercent() {
    let reader = BatteryReader { _ in
        var timeout = level
        timeout[0] = 4
        return timeout
    }
    #expect(throws: ReadError.linkDown) { try reader.sample(.wireless) }
}

@Test func partialResponseKeepsLevelWithoutGuessingChargingState() throws {
    let reader = BatteryReader { query throws(ReadError) in
        guard query == .level else { throw .unavailable }
        return level
    }
    let sample = try reader.sample(.wired)
    #expect(sample.rawLevel == 100)
    #expect(sample.charging == nil)
    let json = try #require(
        JSONSerialization.jsonObject(with: JSONEncoder().encode(sample)) as? [String: Any])
    #expect(json["charging"] is NSNull)
    #expect(json["percent"] as? Int == 39)
    #expect(json["connection"] as? String == "wired")
}

@Test func rejectWrongCommandEvenWithValidChecksum() {
    #expect(throws: ReadError.invalidReply) { try Query.level.decode(plugged) }
}

@Test(arguments: [0, 1, 2, 5, 6, 7, 9, 40, 88])
func rejectCorruptFrames(index: Int) {
    var bytes = level
    bytes[index] ^= 0x40
    #expect(throws: ReadError.invalidReply) { try Query.level.decode(bytes) }
}

@Test(arguments: [0, 1, 8, 89, 91, 128])
func rejectMalformedLength(size: Int) {
    #expect(throws: ReadError.invalidReply) {
        try Query.level.decode([UInt8](repeating: 0, count: size))
    }
}

@Test func roundedReadingCoversFullRange() {
    let levels = (0...255).map {
        Battery(connection: .wired, rawLevel: UInt8($0), charging: true).percent
    }
    #expect(levels == levels.sorted())
    #expect(Set(levels) == Set(0...100))
    #expect(levels[87] == 34)
    #expect(levels[100] == 39)
}
