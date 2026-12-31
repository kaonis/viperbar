import AppKit
import ViperCore

@MainActor
final class Monitor: NSObject, ObservableObject {
    @Published private(set) var result: Result<Battery, ReadError>?
    @Published private(set) var lastCheck: Date?
    @Published private(set) var refreshing = false
    private(set) var observing = false
    var onChange: (() -> Void)?
    var modelName: String {
        if case .success(let reading) = result { return reading.model.name }
        return "ViperBar"
    }

    var glyph: ViperGlyph {
        switch result {
        case .success(let reading): ViperGlyph(reading)
        case .failure: .offline
        case nil: .checking
        }
    }
    private let preferences: Preferences
    private var observer: USBObserver?
    private var timer: Timer?
    var nextCheck: Date? { timer?.isValid == true ? timer?.fireDate : nil }
    private let read: @Sendable () -> Result<Battery, ReadError>
    private var gate = ReadGate()
    private var failures = 0
    private var pauses: Set<Pause> = []
    private enum Pause { case sleep, display, session }

    init(
        _ preferences: Preferences,
        read: @escaping @Sendable () -> Result<Battery, ReadError> = MouseDevice.read
    ) {
        self.preferences = preferences
        self.read = read
    }

    func start() {
        observer = USBObserver { [weak self] in self?.deviceChanged() }
        observing = observer != nil
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [
            NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification,
            NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification,
            NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification,
        ] {
            workspace.addObserver(self, selector: #selector(workspaceChanged), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(reschedule), name: .NSProcessInfoPowerStateDidChange, object: nil)
        preferences.onScheduleChange = { [weak self] in self?.reschedule() }
        preferences.onAlertChange = { [weak self] in
            if let self, case .success(let reading) = self.result {
                self.preferences.considerAlert(reading)
            }
        }
        refresh()
    }

    func stop() {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NotificationCenter.default.removeObserver(self)
        timer?.invalidate()
        gate.invalidate()
        observer?.stop()
        observer = nil
    }

    @objc private func workspaceChanged(_ note: Notification) {
        let wasPaused = !pauses.isEmpty
        switch note.name {
        case NSWorkspace.willSleepNotification: pauses.insert(.sleep)
        case NSWorkspace.didWakeNotification: pauses.remove(.sleep)
        case NSWorkspace.screensDidSleepNotification: pauses.insert(.display)
        case NSWorkspace.screensDidWakeNotification: pauses.remove(.display)
        case NSWorkspace.sessionDidResignActiveNotification: pauses.insert(.session)
        case NSWorkspace.sessionDidBecomeActiveNotification: pauses.remove(.session)
        default: return
        }
        guard wasPaused != !pauses.isEmpty else { return }
        gate.invalidate()
        timer?.invalidate()
        if pauses.isEmpty { schedule(in: 1) }
    }

    private func deviceChanged() {
        gate.invalidate()
        failures = 0
        result = nil
        lastCheck = nil
        onChange?()
        // Receiver and cable may disappear and reappear during one USB switch.
        schedule(in: 1)
    }

    private func schedule(in seconds: TimeInterval) {
        timer?.invalidate()
        guard pauses.isEmpty else { return }
        let next = Timer(
            timeInterval: seconds, target: self, selector: #selector(refresh),
            userInfo: nil, repeats: false)
        next.tolerance = seconds * 0.15
        RunLoop.main.add(next, forMode: .common)
        timer = next
    }

    @objc private func reschedule() {
        guard !gate.active, let result else { return }
        timer?.invalidate()
        if let seconds = preferences.policy.delay(after: result, failures: failures) {
            let elapsed = max(0, -(lastCheck?.timeIntervalSinceNow ?? 0))
            schedule(in: max(1, seconds - elapsed))
        }
    }

    @objc func refresh() {
        guard pauses.isEmpty, gate.begin() else { return }
        timer?.invalidate()
        refreshing = true
        onChange?()
        Task {
            let reading = await Task.detached(priority: .utility, operation: read).value
            refreshing = false
            switch gate.finish() {
            case .discard: return
            case .retry: refresh()
            case .publish:
                result = reading
                lastCheck = Date()
                switch reading {
                case .success(let battery):
                    failures = 0
                    preferences.considerAlert(battery)
                case .failure: failures += 1
                }
                reschedule()
                onChange?()
            }
        }
    }
}
