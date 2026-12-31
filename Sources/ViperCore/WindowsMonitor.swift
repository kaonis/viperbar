#if os(Windows)
    /// Owned by the tray message loop. USB completion is delivered on that loop.
    package struct WindowsMonitor {
        package enum Action: Equatable {
            case none, read
            case timer(Int?)
        }

        package private(set) var result: Result<Battery, ReadError>?
        package private(set) var lastCheck: UInt64 = 0
        package var policy = RefreshPolicy(pace: .relaxed, lowPower: false)
        private var gate = ReadGate()
        private var pauses: Set<Int32> = []
        private var failures = 0
        private var settling = false

        package init() {}

        package mutating func deviceChanged() -> Action {
            gate.invalidate()
            result = nil
            failures = 0
            settling = true
            return .timer(pauses.isEmpty ? 1000 : nil)
        }

        package mutating func pause(_ source: Int32, active: Bool) -> Action {
            let running = pauses.isEmpty
            if active { pauses.insert(source) } else { pauses.remove(source) }
            guard running != pauses.isEmpty else { return .none }
            return deviceChanged()
        }

        package mutating func refresh(timer: Bool = false) -> Action {
            guard pauses.isEmpty, timer || !settling else { return .none }
            settling = false
            return gate.begin() ? .read : .none
        }

        package mutating func finish(_ reading: Result<Battery, ReadError>, now: UInt64) -> Action {
            switch gate.finish() {
            case .discard: return .none
            case .retry: return refresh()
            case .publish:
                result = reading
                lastCheck = now
                if case .failure = reading { failures += 1 } else { failures = 0 }
                return schedule(now: now)
            }
        }

        package func schedule(now: UInt64) -> Action {
            guard pauses.isEmpty, !gate.active, let result else { return .none }
            guard let seconds = policy.delay(after: result, failures: failures) else { return .timer(nil) }
            let elapsed = now >= lastCheck ? now - lastCheck : 0
            return .timer(max(1000, Int(seconds * 1000) - Int(elapsed)))
        }
    }
#endif
