import AppKit
import ServiceManagement
import UserNotifications
import ViperCore

enum MenuBarStyle: String, CaseIterable {
    case mouse, both, percentage

    init(saved: String?, legacyPercent: Bool) {
        self = saved.flatMap(Self.init(rawValue:)) ?? (legacyPercent ? .both : .mouse)
    }

    func presentation(percent: Int?) -> (mouse: Bool, title: String) {
        guard let percent, self != .mouse else { return (true, "") }
        return (self == .both, (self == .both ? " " : "") + "\(percent)%")
    }
}

@MainActor
final class Preferences: ObservableObject {
    private let defaults: UserDefaults
    var onDisplayChange: (() -> Void)?
    var onScheduleChange: (() -> Void)?
    var onAlertChange: (() -> Void)?

    @Published var shell: ShellColor {
        didSet {
            defaults.set(shell.rawValue, forKey: "shell")
            onDisplayChange?()
        }
    }
    @Published var grips: Bool {
        didSet {
            defaults.set(grips, forKey: "grips")
            onDisplayChange?()
        }
    }
    @Published var menuBarStyle: MenuBarStyle {
        didSet {
            defaults.set(menuBarStyle.rawValue, forKey: "menuBarStyle")
            onDisplayChange?()
        }
    }
    @Published var pace: RefreshPolicy.Pace {
        didSet {
            defaults.set(pace.rawValue, forKey: "pace")
            onScheduleChange?()
        }
    }
    @Published var threshold: Int {
        didSet {
            defaults.set(threshold, forKey: "threshold")
            onAlertChange?()
        }
    }
    @Published private(set) var alertsEnabled: Bool {
        didSet {
            defaults.set(alertsEnabled, forKey: "alerts")
            onAlertChange?()
        }
    }
    @Published private(set) var requesting = false
    @Published private(set) var denied = false
    @Published private(set) var loginStatus = SMAppService.mainApp.status
    @Published var errorMessage: String?

    private var latches: Set<String>
    static let thresholds = [10, 15, 20, 25, 30]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: ["showPercent": true, "threshold": 20])
        shell = ShellColor(rawValue: defaults.string(forKey: "shell") ?? "") ?? .black
        grips = defaults.bool(forKey: "grips")
        menuBarStyle = MenuBarStyle(
            saved: defaults.string(forKey: "menuBarStyle"),
            legacyPercent: defaults.bool(forKey: "showPercent"))
        pace = RefreshPolicy.Pace(rawValue: defaults.integer(forKey: "pace")) ?? .relaxed
        let saved = defaults.integer(forKey: "threshold")
        threshold = Self.thresholds.contains(saved) ? saved : 20
        alertsEnabled = defaults.bool(forKey: "alerts")
        latches = Set(defaults.stringArray(forKey: "latchedModels") ?? [])
    }

    var policy: RefreshPolicy {
        RefreshPolicy(pace: pace, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled)
    }

    // Older SDKs do not mark UNNotificationSettings as Sendable. Only pass
    // the permission bit back to the main actor.
    private nonisolated static func notificationsDenied() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .denied
    }

    func syncPermissions() {
        loginStatus = SMAppService.mainApp.status
        guard Bundle.main.bundleIdentifier != nil else { return }
        Task {
            denied = await Self.notificationsDenied()
            if denied && alertsEnabled { alertsEnabled = false }
        }
    }

    var opensAtLogin: Bool {
        get { [.enabled, .requiresApproval].contains(loginStatus) }
        set { changeLogin(newValue) }
    }

    var wantsAlerts: Bool {
        get { alertsEnabled }
        set { changeAlerts(newValue) }
    }

    var hasError: Bool {
        get { errorMessage != nil }
        set { if !newValue { errorMessage = nil } }
    }

    private func changeLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch { errorMessage = error.localizedDescription }
        loginStatus = SMAppService.mainApp.status
    }

    private func changeAlerts(_ enabled: Bool) {
        guard enabled else {
            alertsEnabled = false
            latches.removeAll()
            defaults.removeObject(forKey: "latchedModels")
            return
        }
        guard Bundle.main.bundleIdentifier != nil else {
            errorMessage = "Open ViperBar.app to enable notifications."
            return
        }
        requesting = true
        Task {
            defer { requesting = false }
            do {
                let allowed = try await UNUserNotificationCenter.current()
                    .requestAuthorization(options: [.alert])
                denied = !allowed
                alertsEnabled = allowed
            } catch { errorMessage = error.localizedDescription }
        }
    }

    func considerAlert(_ reading: Battery) {
        guard alertsEnabled, Bundle.main.bundleIdentifier != nil else { return }
        let model = reading.model.id
        let wasLatched = latches.contains(model)
        var gate = AlertGate(latched: wasLatched)
        let notify = gate.shouldNotify(reading, threshold: threshold)
        if gate.latched != wasLatched {
            if gate.latched { latches.insert(model) } else { latches.remove(model) }
            defaults.set(latches.sorted(), forKey: "latchedModels")
        }
        guard notify else { return }

        let content = UNMutableNotificationContent()
        content.title = "\(reading.model.name) · \(reading.percent)% remaining"
        content.body = "Connect the USB cable to charge your mouse."
        let request = UNNotificationRequest(identifier: "viper.low.\(model)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { [weak self] error in
            if error != nil {
                Task { @MainActor in
                    self?.latches.remove(model)
                    self?.defaults.set(self?.latches.sorted(), forKey: "latchedModels")
                    self?.syncPermissions()
                }
            }
        }
    }
}
