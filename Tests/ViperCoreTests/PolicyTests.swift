import Testing

@testable import ViperCore

private let sample = Battery(connection: .wireless, rawLevel: 51, charging: false)
private let charging = Battery(connection: .wired, rawLevel: 51, charging: true)
private let policy = RefreshPolicy(pace: .relaxed, lowPower: false)

@Test func unplugNeverSchedulesRecheck() {
    for pace in RefreshPolicy.Pace.allCases {
        for lowPower in [true, false] {
            let rule = RefreshPolicy(pace: pace, lowPower: lowPower)
            #expect(rule.delay(after: .failure(.disconnected), failures: 1) == nil)
        }
    }
}

@Test func defaultCadenceAndFullCharge() {
    #expect(policy.delay(after: .success(sample), failures: 0) == 600)
    #expect(policy.delay(after: .success(charging), failures: 0) == 180)
    let full = Battery(connection: .wired, rawLevel: 255, charging: true)
    #expect(policy.delay(after: .success(full), failures: 0) == 600)
}

@Test func settingsAndLowPower() {
    let saver = RefreshPolicy(pace: .saver, lowPower: true)
    #expect(saver.delay(after: .success(sample), failures: 0) == 3600)
    #expect(saver.delay(after: .success(charging), failures: 0) == 600)
    let regular = RefreshPolicy(pace: .regular, lowPower: false)
    #expect(regular.delay(after: .success(charging), failures: 0) == 120)
}

@Test func failedReadsBackOff() {
    let times = (1...6).map { policy.delay(after: .failure(.linkDown), failures: $0) }
    #expect(times == [60, 300, 900, 1800, 1800, 1800])
}

@Test func chargingRearmsOnce() {
    var gate = AlertGate()
    #expect(gate.shouldNotify(sample, threshold: 20) == true)
    #expect(gate.shouldNotify(sample, threshold: 20) == false)
    #expect(gate.shouldNotify(charging, threshold: 20) == false)
    #expect(gate.shouldNotify(sample, threshold: 20) == true)
}

@Test func unknownPowerDoesNotAlert() {
    var gate = AlertGate()
    let unknown = Battery(connection: .wired, rawLevel: 12, charging: nil)
    #expect(gate.shouldNotify(unknown, threshold: 20) == false)
    #expect(!gate.latched)
}

@Test func persistentLatchAndThresholdHysteresis() {
    var gate = AlertGate(latched: true)
    let near = Battery(connection: .wireless, rawLevel: 60, charging: false)
    #expect(gate.shouldNotify(near, threshold: 20) == false)
    #expect(gate.shouldNotify(sample, threshold: 20) == false)
    let recovered = Battery(connection: .wireless, rawLevel: 64, charging: false)
    #expect(gate.shouldNotify(recovered, threshold: 20) == false)
    #expect(gate.shouldNotify(sample, threshold: 20) == true)
}

@Test func duplicateManualReadsAreCoalesced() {
    var gate = ReadGate()
    #expect(gate.begin() == true)
    #expect(gate.begin() == false)
    #expect(gate.finish() == .publish)
    #expect(!gate.active)
}

@Test func switchDuringReadQueuesOneReplacement() {
    var gate = ReadGate()
    #expect(gate.begin() == true)
    gate.invalidate()
    #expect(gate.begin() == false)
    #expect(gate.begin() == false)
    #expect(gate.finish() == .retry)
    #expect(gate.begin() == true)
    #expect(gate.finish() == .publish)
}

@Test func sleepCancelsQueuedReplacement() {
    var gate = ReadGate()
    #expect(gate.begin() == true)
    gate.invalidate()
    #expect(gate.begin() == false)
    gate.invalidate()
    #expect(gate.finish() == .discard)
    #expect(gate.begin() == true)
    #expect(gate.finish() == .publish)
}
