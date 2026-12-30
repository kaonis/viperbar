import Foundation
import Testing

@testable import ViperCore

/// Simulates an OS feature API, including its extra report-ID byte.
private final class FakeHID: HIDDevice {
    var writes: [[UInt8]] = []
    var reads: [[UInt8]] = []
    var replies: [[UInt8]]
    var setCount: Int?
    var getCount: Int?

    init(_ replies: [[UInt8]] = []) { self.replies = replies }

    func setFeature(_ report: [UInt8]) -> Int {
        writes.append(report)
        return setCount ?? report.count
    }

    func getFeature(_ report: inout [UInt8]) throws(ReadError) -> Int {
        reads.append(report)
        guard !replies.isEmpty else { throw .unavailable }
        report = replies.removeFirst()
        return getCount ?? report.count
    }
}

@Test func unnumberedUSBReportsCarryAnExtraByte() throws {
    let device = FakeHID([[0] + ViperFixture.level, [0] + ViperFixture.unplugged])
    let candidate = try #require(
        MouseCatalog.candidates.first { $0.endpoint.vendor == 0x1532 && $0.endpoint.product == 0x00E6 })
    let reading = try candidate.read(using: HIDFeatureChannel(device: device))
    #expect(
        device.writes == [
            [0] + RazerQuery.level.request(transaction: 31),
            [0] + RazerQuery.charging.request(transaction: 31),
        ])
    #expect(device.reads == Array(repeating: Array(repeating: 0, count: 91), count: 2))
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let output = String(decoding: try encoder.encode(reading), as: UTF8.self)
    #expect(output == #"{"charging":false,"connection":"wireless","percent":39,"rawLevel":100}"#)
}

@Test func getOnlyAndNumberedFeatures() throws {
    let device = FakeHID([[9, 204]])
    let channel = HIDFeatureChannel(device: device)
    let value = try channel.exchange(reportID: 9, query: nil, responseSize: 1, delayMS: 0)
    #expect(value == [204])
    #expect(device.writes.isEmpty)
    #expect(device.reads == [[9, 0]])
}

@Test func invalidChargingFrameKeepsTheVerifiedLevel() throws {
    let device = FakeHID([[0] + ViperFixture.level, [1] + ViperFixture.plugged])
    let driver = RazerBattery(transaction: 0x1F)
    let value = try driver.read(using: HIDFeatureChannel(device: device))
    #expect(value == BatteryValue(level: 100, charging: nil))
    #expect(device.reads.count == 2)
}

@Test func shortWriteStopsBeforeReading() {
    let device = FakeHID()
    device.setCount = 1
    #expect(throws: ReadError.invalidReply) {
        try HIDFeatureChannel(device: device).exchange(reportID: 2, query: [15], responseSize: 1, delayMS: 0)
    }
    #expect(device.writes == [[2, 15]])
    #expect(device.reads.isEmpty)
}

@Test(arguments: [[UInt8](), [0], [1, 42], [0, 42, 0]])
func unexpectedReportIDOrLengthFails(_ reply: [UInt8]) {
    let device = FakeHID([reply])
    #expect(throws: ReadError.invalidReply) {
        try HIDFeatureChannel(device: device).exchange(reportID: 0, query: nil, responseSize: 1, delayMS: 0)
    }
}

@Test func shortReadNeverUsesPadding() {
    let device = FakeHID([[0, 0]])
    device.getCount = 1
    #expect(throws: ReadError.invalidReply) {
        try HIDFeatureChannel(device: device).exchange(reportID: 0, query: nil, responseSize: 1, delayMS: 0)
    }
}

@Test func invalidLengthsAndDelaysCannotReachHardware() {
    let device = FakeHID()
    let channel = HIDFeatureChannel(device: device)
    for (request, response, delay) in [(0, 0, 0), (1, -1, 1), (1025, 1, 0), (1, 1025, 0), (1, 90, 501)] {
        #expect(throws: ReadError.invalidReply) {
            try channel.exchange(
                reportID: 0, query: Array(repeating: 0, count: request),
                responseSize: response, delayMS: UInt16(delay))
        }
    }
    #expect(device.reads.isEmpty && device.writes.isEmpty)
}
