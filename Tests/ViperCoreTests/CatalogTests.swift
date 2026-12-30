import Testing

@testable import ViperCore

/// Scripted replies make protocol tests independent of IOKit and live hardware.
final class ScriptedChannel: FeatureChannel {
    struct Call: Equatable {
        let reportID: UInt8
        let query: [UInt8]?
        let size: Int
        let delayMS: UInt16
    }
    private var replies: [[UInt8]]
    private(set) var calls: [Call] = []

    init(_ replies: [[UInt8]]) { self.replies = replies }

    func exchange(reportID: UInt8, query: [UInt8]?, responseSize: Int, delayMS: UInt16)
        throws(ReadError) -> [UInt8]
    {
        calls.append(Call(reportID: reportID, query: query, size: responseSize, delayMS: delayMS))
        guard !replies.isEmpty else { throw .unavailable }
        return replies.removeFirst()
    }
}

extension Battery {
    init(connection: Connection, rawLevel: UInt8, charging: Bool?) {
        self.init(
            connection: connection, rawLevel: rawLevel, charging: charging,
            model: MouseProfile.viperV4Pro.identity, link: "Fixture")
    }
}

@Test func noMissingOrAmbiguousRegistrations() {
    let profiles = MouseCatalog.profiles
    #expect(Set(profiles.map(\.identity.id)).count == profiles.count)
    let endpoints = profiles.flatMap(\.endpoints)
    #expect(Set(endpoints.map(\.id)).count == endpoints.count)
    #expect(MouseCatalog.candidates.count == endpoints.count)
    for profile in profiles {
        #expect(!profile.identity.name.isEmpty)
        #expect(!profile.identity.brand.isEmpty)
        #expect(!profile.identity.id.isEmpty)
        #expect(!profile.endpoints.isEmpty)
        for endpoint in profile.endpoints {
            #expect(endpoint.vendor != 0)
            #expect(endpoint.product != 0)
            #expect(!endpoint.label.isEmpty)
        }
    }
}

@Test func sharedReceiverIDsAreSkipped() {
    let duplicates = MouseCatalog.orderedCandidates(in: [.viperV4Pro, .viperV4Pro])
    #expect(duplicates.isEmpty)
}

// A test-only protocol, deliberately different from a Razer feature report.
private struct Meter: BatteryDriver {
    func read(using channel: any FeatureChannel) throws(ReadError) -> BatteryValue {
        let response = try channel.exchange(reportID: 9, query: nil, responseSize: 1, delayMS: 0)
        guard response.count == 1, let value = response.first else { throw .invalidReply }
        return BatteryValue(level: value, charging: nil)
    }
}

private let example = MouseProfile(
    identity: MouseIdentity(id: "fixture.mouse", brand: "Fixture", name: "Test mouse"),
    endpoints: [
        USBEndpoint(
            vendor: 0xFFFF, product: 1, connection: .wireless, label: "Radio",
            interface: 6, driver: Meter())
    ])

@Test func independentDriverAndWiredPriority() throws {
    let candidates = MouseCatalog.orderedCandidates(in: [example, .viperV4Pro])
    #expect(candidates.map(\.endpoint.connection) == [.wired, .wireless, .wireless])
    let testMouse = try #require(candidates.first { $0.identity == example.identity })
    let channel = ScriptedChannel([[204]])
    let reading = try testMouse.read(using: channel)
    #expect(reading.model.name == "Test mouse")
    #expect(reading.link == "Radio")
    #expect(reading.percent == 80)
    #expect(reading.charging == nil)
    #expect(testMouse.endpoint.interface == 6)
    #expect(channel.calls == [.init(reportID: 9, query: nil, size: 1, delayMS: 0)])
    #expect(!MouseCatalog.candidates.contains { $0.identity == example.identity })
}

@Test func alternateTransactionIsUsedAndValidated() throws {
    let driver = RazerBattery(transaction: 0x3F)
    var level = RazerQuery.level.request(transaction: 0x3F)
    level[0] = 2
    level[9] = 255
    level[88] ^= 255
    let channel = ScriptedChannel([level])
    let reading = try driver.read(using: channel)
    #expect(reading.level == 255)
    #expect(channel.calls.first?.query?[1] == 0x3F)
    #expect(throws: ReadError.invalidReply) { try RazerQuery.level.decode(level, transaction: 0x1F) }
}

@Test func viperTransportIsUnchanged() {
    let endpoints = MouseProfile.viperV4Pro.endpoints
    #expect(endpoints.map(\.vendor) == [0x1532, 0x1532])
    #expect(endpoints.map(\.product) == [0xE5, 0xE6])
    #expect(endpoints.map(\.interface) == [3, 3])
}
