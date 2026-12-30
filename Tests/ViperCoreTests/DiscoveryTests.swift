import Testing

@testable import ViperCore

private final class TestBus: USBDiscovery {
    let devices: [Connection: [Result<ScriptedChannel, ReadError>]]
    var failedScan: Connection?
    var scans: [Connection] = []
    var opens: [Connection] = []

    init(_ devices: [Connection: [Result<ScriptedChannel, ReadError>]]) {
        self.devices = devices
    }

    func devices(for endpoint: USBEndpoint) throws(ReadError) -> [Result<ScriptedChannel, ReadError>] {
        guard MouseProfile.viperV4Pro.endpoints.contains(where: { $0.id == endpoint.id }) else { return [] }
        scans.append(endpoint.connection)
        if endpoint.connection == failedScan { throw .unavailable }
        return devices[endpoint.connection] ?? []
    }

    func open(_ device: Result<ScriptedChannel, ReadError>, for endpoint: USBEndpoint)
        throws(ReadError) -> any FeatureChannel
    {
        opens.append(endpoint.connection)
        return try device.get()
    }
}

private func ready() -> Result<ScriptedChannel, ReadError> {
    .success(ScriptedChannel([ViperFixture.level]))
}

@Test func noDevicesDoNotOpenChannels() {
    let bus = TestBus([:])
    #expect(MouseDevice.read(using: bus) == .failure(.disconnected))
    #expect(bus.opens.isEmpty)
}

@Test func cableWinsWithoutOpeningReceiver() throws {
    let bus = TestBus([.wired: [ready()], .wireless: [ready()]])
    let sample = try MouseDevice.read(using: bus).get()
    #expect(sample.connection == .wired)
    #expect(sample.percent == 39)
    #expect(sample.charging == nil)
    #expect(bus.scans == [.wired])
    #expect(bus.opens == [.wired])
}

@Test func anUnusableCableFallsBackToTheReceiver() throws {
    let bus = TestBus([
        .wired: [.failure(.permissionDenied), .success(ScriptedChannel([[0]]))],
        .wireless: [ready()],
    ])
    let sample = try MouseDevice.read(using: bus).get()
    #expect(sample.connection == .wireless)
    #expect(bus.opens == [.wired, .wired, .wireless])
}

@Test func scanFailureDoesNotHideAWorkingReceiver() throws {
    let bus = TestBus([.wireless: [ready()]])
    bus.failedScan = .wired
    let sample = try MouseDevice.read(using: bus).get()
    #expect(sample.connection == .wireless)
    #expect(bus.opens == [.wireless])
}

@Test func aFailedOpenIsDistinctFromMissingHardware() {
    let bus = TestBus([.wired: [.failure(.permissionDenied)]])
    #expect(MouseDevice.read(using: bus) == .failure(.permissionDenied))
}
