import Foundation
import Testing

@testable import ViperCore

// Fixed known-good responses from a Viper V4 Pro. Independent of request encoding.
private func packet(_ prefix: [UInt8], _ checksum: UInt8) -> [UInt8] {
    prefix + [UInt8](repeating: 0, count: 88 - prefix.count) + [checksum, 0]
}

enum ViperFixture {
    static let level = packet([2, 31, 0, 0, 0, 2, 7, 128, 0, 100], 0xE1)
    static let unplugged = packet([2, 31, 0, 0, 0, 2, 7, 132, 0, 0], 0x81)
    static let plugged = packet([2, 31, 0, 0, 0, 2, 7, 132, 0, 1], 0x80)
}

private func viper(_ link: Connection, _ channel: ScriptedChannel) throws -> Battery {
    let candidate = try #require(
        MouseCatalog.candidates.first {
            $0.identity == MouseProfile.viperV4Pro.identity && $0.endpoint.connection == link
        })
    return try candidate.read(using: channel)
}

@Test func queryFrames() {
    #expect(RazerQuery.level.request(transaction: 31) == packet([0, 31, 0, 0, 0, 2, 7, 128], 0x85))
    #expect(RazerQuery.charging.request(transaction: 31) == packet([0, 31, 0, 0, 0, 2, 7, 132], 0x81))
}

@Test func wiredCharging() throws {
    let channel = ScriptedChannel([ViperFixture.level, ViperFixture.plugged])
    let sample = try viper(.wired, channel)
    #expect(sample.charging == true)
    #expect(sample.percent == 39)
    #expect(channel.calls.map(\.size) == [90, 90])
    #expect(channel.calls.map(\.delayMS) == [60, 60])
    #expect(channel.calls.map(\.reportID) == [0, 0])
}

@Test func wirelessBusyOnceThenReady() throws {
    var busy = ViperFixture.level
    busy[0] = 1
    let channel = ScriptedChannel([busy, ViperFixture.level, ViperFixture.unplugged])
    let sample = try viper(.wireless, channel)
    #expect(channel.calls.map { $0.query?[7] } == [128, 128, 132])
    #expect(sample.charging == false)
    #expect(sample.link == "HyperSpeed")
}

@Test func busyIsBounded() {
    var busy = ViperFixture.level
    busy[0] = 1
    let channel = ScriptedChannel([busy, busy, ViperFixture.level])
    #expect(throws: ReadError.busy) { try viper(.wireless, channel) }
    #expect(channel.calls.count == 2)
}

@Test func sleepingMouseCannotBecomeZeroPercent() {
    var timeout = ViperFixture.level
    timeout[0] = 4
    #expect(throws: ReadError.linkDown) { try viper(.wireless, ScriptedChannel([timeout])) }
}

@Test func partialResponseKeepsLevelWithoutGuessingChargingState() throws {
    let sample = try viper(.wired, ScriptedChannel([ViperFixture.level]))
    #expect(sample.rawLevel == 100)
    #expect(sample.charging == nil)
    let json = try #require(
        JSONSerialization.jsonObject(with: JSONEncoder().encode(sample)) as? [String: Any])
    #expect(json["charging"] is NSNull)
    #expect(json["percent"] as? Int == 39)
    #expect(json["connection"] as? String == "wired")
}

@Test func rejectWrongCommandEvenWithValidChecksum() {
    #expect(throws: ReadError.invalidReply) {
        try RazerQuery.level.decode(ViperFixture.plugged, transaction: 31)
    }
}

@Test(arguments: [0, 1, 2, 5, 6, 7, 9, 40, 88])
func rejectCorruptFrames(index: Int) {
    var bytes = ViperFixture.level
    bytes[index] ^= 0x40
    #expect(throws: ReadError.invalidReply) { try RazerQuery.level.decode(bytes, transaction: 31) }
}

@Test(arguments: [0, 1, 8, 89, 91, 128])
func rejectMalformedLength(size: Int) {
    #expect(throws: ReadError.invalidReply) {
        try RazerQuery.level.decode([UInt8](repeating: 0, count: size), transaction: 31)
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
