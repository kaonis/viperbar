import ViperCore

#if os(Linux)
    import Glibc
    import LinuxShell
#else
    import WindowsShell
    import ucrt
#endif

private final class Pending {
    var reading: Result<Battery, ReadError> = .failure(.unavailable)
}

private final class Controller {
    private var monitor = TrayMonitor()
    private var menu = MenuToggle()
    private var alerts = AlertGate()
    private var pending: Pending?

    func event(_ kind: Int32, _ value: Int32, _ options: TrayOptions) -> Int32 {
        monitor.policy = RefreshPolicy(
            pace: .init(rawValue: Int(options.pace)) ?? .relaxed, lowPower: options.lowPower != 0)
        let action: TrayMonitor.Action
        switch Int(kind) {
        case TrayStart:
            alerts = AlertGate(latched: options.latched != 0)
            action = monitor.refresh()
        case TrayRefresh, TrayTimer:
            action = monitor.refresh(timer: kind == TrayTimer)
        case TrayDevice:
            action = monitor.deviceChanged()
        case TraySleep, TrayDisplay, TrayLock, TraySession:
            action = monitor.pause(kind, active: value != 0)
        case TraySettings:
            considerAlert(options)
            action = monitor.schedule(now: options.now)
        case TrayComplete:
            guard let sample = pending else { return 0 }
            pending = nil
            action = monitor.finish(sample.reading, now: options.now)
            if let result = monitor.result {
                switch result {
                case .success(let battery):
                    tray_show(
                        Int32(battery.percent), battery.connection == .wired ? 1 : 0,
                        battery.charging.map { $0 ? 1 : 0 } ?? -1, battery.model.name, 1)
                    considerAlert(options)
                case .failure(let error):
                    tray_show(-1, 0, -1, error.description, 1)
                }
            }
        case TrayClick:
            switch menu.click(at: Double(options.now) / 1000) {
            case .open: return 1
            case .close: return -1
            case .ignore: return 0
            }
        case TrayDismiss:
            menu.dismissed(at: Double(options.now) / 1000)
            return 0
        default: return 0
        }

        switch action {
        case .none: break
        case .timer(let delay):
            if monitor.result == nil { tray_show(-1, 0, -1, "Waiting for the mouse...", 0) }
            tray_timer(Int32(delay ?? 0))
        case .read:
            tray_timer(0)
            let sample = Pending()
            pending = sample
            // The shell joins this worker before sending TrayComplete and on exit.
            if tray_read(
                { pointer in
                    let sample = Unmanaged<Pending>.fromOpaque(pointer!).takeUnretainedValue()
                    sample.reading = MouseDevice.read()
                }, Unmanaged.passUnretained(sample).toOpaque()) == 0
            {
                return event(Int32(TrayComplete), 0, options)
            }
        }
        return 0
    }

    private func considerAlert(_ options: TrayOptions) {
        guard case .success(let battery) = monitor.result else { return }
        let notify = options.alerts != 0 && alerts.shouldNotify(battery, threshold: Int(options.threshold))
        if options.alerts == 0 { alerts = AlertGate() }
        tray_alert(alerts.latched ? 1 : 0, notify ? 1 : 0)
    }
}

#if os(Linux)
    let arguments = Array(CommandLine.arguments.dropFirst())
    let usage = "Usage: ViperBar [--settings | --about | --version | --help]"
    switch arguments {
    case ["--version"]:
        print("ViperBar \(ViperVersion.current)")
        exit(0)
    case ["--help"], ["-h"]:
        print(usage)
        exit(0)
    case [], ["--settings"], ["--about"]:
        tray_launch_mode(arguments.first ?? "")
    default:
        let error = usage + "\n"
        _ = error.withCString { write(STDERR_FILENO, $0, error.utf8.count) }
        exit(64)
    }
    MouseDevice.forEachEndpoint { tray_endpoint($0, $1, $2) }
    tray_links(
        ProjectLink.repository.rawValue, ProjectLink.sponsors.rawValue, ProjectLink.coffee.rawValue,
        ProjectLink.issues.rawValue, ProjectLink.privacy.rawValue)
#endif

private let controller = Controller()
let status = tray_run(
    ViperVersion.current,
    { pointer, kind, value, options in
        Unmanaged<Controller>.fromOpaque(pointer!).takeUnretainedValue().event(kind, value, options)
    }, Unmanaged.passUnretained(controller).toOpaque())
exit(status)
