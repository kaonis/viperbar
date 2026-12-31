import Testing

@testable import ViperCore

@Test func registeredEndpointsMatchTheCatalog() {
    var seen: [USBEndpoint.ID: UInt8] = [:]
    MouseDevice.forEachEndpoint { vendor, product, interface in
        seen[.init(vendor: vendor, product: product)] = interface
    }
    #expect(seen.count == MouseCatalog.candidates.count)
    for candidate in MouseCatalog.candidates {
        #expect(seen[candidate.endpoint.id] == candidate.endpoint.interface)
    }
}

@Test func changesToAnIdleTrayDoNotStartPolling() {
    var monitor = TrayMonitor()
    #expect(monitor.refresh() == .read)
    #expect(monitor.finish(.failure(.disconnected), now: 1) == .timer(nil))
    for pace in RefreshPolicy.Pace.allCases {
        monitor.policy = RefreshPolicy(pace: pace, lowPower: true)
        #expect(monitor.schedule(now: 900_000) == .timer(nil))
    }
    #expect(monitor.pause(3, active: true) == .timer(nil))
    #expect(monitor.deviceChanged() == .timer(nil))
    #expect(monitor.refresh() == .none)
    #expect(monitor.pause(3, active: false) == .timer(1000))
    #expect(monitor.refresh(timer: true) == .read)
    let battery = Battery(connection: .wireless, rawLevel: 240, charging: false)
    #expect(monitor.finish(.success(battery), now: 100) == .timer(3_600_000))
    #expect(monitor.schedule(now: .max) == .timer(1000))
}

@Test func switchSettlesOnlyOnceAndDropsStaleRead() {
    var monitor = TrayMonitor()
    #expect(monitor.refresh() == .read)
    #expect(monitor.deviceChanged() == .timer(1000))
    #expect(monitor.deviceChanged() == .timer(1000))
    #expect(monitor.refresh() == .none)
    #expect(monitor.refresh(timer: true) == .none)
    #expect(monitor.finish(.failure(.unavailable), now: 1) == .read)
    #expect(monitor.result == nil)
    #expect(monitor.finish(.failure(.disconnected), now: 2) == .timer(nil))
    #expect(monitor.schedule(now: 300) == .timer(nil))
    #expect(monitor.deviceChanged() == .timer(1000))
    #expect(monitor.refresh(timer: true) == .read)
}

@Test func lockAndDisplayPauseSurviveWakeAndUnplug() {
    var monitor = TrayMonitor()
    #expect(monitor.refresh() == .read)
    #expect(monitor.pause(1, active: true) == .timer(nil))
    #expect(monitor.pause(2, active: true) == .none)
    #expect(monitor.deviceChanged() == .timer(nil))
    #expect(monitor.finish(.failure(.unavailable), now: 1000) == .none)
    #expect(monitor.result == nil)
    #expect(monitor.pause(1, active: false) == .none)
    #expect(monitor.refresh(timer: true) == .none)
    #expect(monitor.pause(2, active: false) == .timer(1000))
    #expect(monitor.refresh(timer: true) == .read)
    #expect(monitor.finish(.failure(.linkDown), now: 1000) == .timer(60000))
    #expect(monitor.refresh() == .read)
    #expect(monitor.finish(.failure(.busy), now: 2000) == .timer(300000))
}

@Test func rescheduleFromLastCheckAndPreserveCache() {
    var monitor = TrayMonitor()
    let battery = Battery(connection: .wired, rawLevel: 100, charging: true)
    #expect(monitor.refresh() == .read)
    #expect(monitor.finish(.success(battery), now: 5000) == .timer(180000))
    monitor.policy = RefreshPolicy(pace: .relaxed, lowPower: true)
    #expect(monitor.schedule(now: 15000) == .timer(350000))
    #expect(monitor.result == .success(battery))
    #expect(monitor.lastCheck == 5000)
    #expect(monitor.refresh() == .read)
    #expect(monitor.refresh() == .none)
    #expect(monitor.result == .success(battery))
    #expect(monitor.deviceChanged() == .timer(1000))
    #expect(monitor.result == nil)
    #expect(monitor.finish(.success(battery), now: 16000) == .none)
}
