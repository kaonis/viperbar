import Foundation

/// All durations are in seconds. Use one non-repeating timer and recompute
/// after each reading. Nothing needs to wake a sleeping Mac.
public struct RefreshPolicy: Sendable {
    public enum Pace: Int, CaseIterable, Sendable {
        case regular = 5
        case relaxed = 10
        case saver = 30

        public var chargingMinutes: Int { min(5, max(2, rawValue / 3)) }
    }

    public let pace: Pace
    public let lowPower: Bool

    public init(pace: Pace, lowPower: Bool) {
        self.pace = pace
        self.lowPower = lowPower
    }

    public func delay(after result: Result<Battery, ReadError>, failures: Int) -> TimeInterval? {
        let minutes: Int
        switch result {
        case .failure(.disconnected):
            return nil
        case .failure:
            // A sleeping mouse may leave a perfectly healthy receiver attached.
            minutes =
                switch failures {
                case ...1: 1
                case 2: 5
                case 3: 15
                default: 30
                }
        case .success(let reading):
            if reading.charging == true && reading.percent < 100 {
                minutes = pace.chargingMinutes
            } else {
                minutes = pace.rawValue
            }
        }
        return TimeInterval(min(60, minutes * (lowPower ? 2 : 1)) * 60)
    }
}

/// Hysteresis keeps a fluctuating level from producing repeated notifications.
/// The latch can be persisted across launches and survives USB switch events.
public struct AlertGate: Sendable {
    public private(set) var latched: Bool

    public init(latched: Bool = false) { self.latched = latched }

    public mutating func shouldNotify(_ battery: Battery, threshold: Int) -> Bool {
        if battery.charging == true || battery.percent >= threshold + 5 {
            latched = false
        }
        guard !latched, battery.charging == false, battery.percent <= threshold else {
            return false
        }
        latched = true
        return true
    }
}

/// Prevent obsolete reads from winning a race with unplug, sleep or wake.
/// Multiple refresh events during a read collapse to a single follow-up.
public struct ReadGate: Sendable {
    public enum Finish: Equatable, Sendable { case publish, retry, discard }
    public private(set) var active = false
    private var outdated = false
    private var pending = false

    public init() {}

    public mutating func invalidate() {
        outdated = true
        pending = false
    }

    public mutating func begin() -> Bool {
        if active {
            pending = outdated
            return false
        }
        active = true
        outdated = false
        pending = false
        return true
    }

    public mutating func finish() -> Finish {
        active = false
        if pending { return .retry }
        return outdated ? .discard : .publish
    }
}
