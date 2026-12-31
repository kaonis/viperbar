import AppKit
import SwiftUI
import UserNotifications
import ViperCore

private final class AccessoryWindow: NSWindow {
    override func cancelOperation(_ sender: Any?) { performClose(sender) }
}

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate,
    UNUserNotificationCenterDelegate
{
    private let preferences = Preferences()
    private lazy var monitor = Monitor(preferences)
    private lazy var item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let header = NSMenuItem()
    private var toggle = MenuToggle()
    private var settingsWindow: NSWindow?
    private var aboutWindow: NSWindow?
    private var displayed: Status?

    private struct Status: Equatable {
        let label: String
        let title: String
        let glyph: ViperGlyph?
        let shell: ShellColor
        let grips: Bool
    }

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if Bundle.main.bundleIdentifier != nil {
            UNUserNotificationCenter.current().delegate = self
        }
        installMainMenu()
        menu.addItem(header)
        menu.addItem(.separator())
        add("Refresh Now", to: menu, action: #selector(refresh), key: "r", icon: "arrow.clockwise")
        add("Settings…", to: menu, action: #selector(showSettings), key: ",", icon: "gearshape")
        menu.addItem(.separator())
        add("About ViperBar", to: menu, action: #selector(about), icon: "info.circle")
        add("ViperBar on GitHub", to: menu, action: #selector(project), icon: "arrow.up.right.square")
        menu.addItem(.separator())
        add("Quit ViperBar", to: menu, action: #selector(quit), key: "q", icon: "power")
        item.button?.target = self
        item.button?.action = #selector(toggleMenu)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        preferences.onDisplayChange = { [weak self] in self?.updateStatus() }
        monitor.onChange = { [weak self] in self?.updateStatus() }
        monitor.start()
        if CommandLine.arguments.contains("--settings") { showSettings() }
        if CommandLine.arguments.contains("--about") { about() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSettings()
        return true
    }

    // Accessory apps do not get the usual application/window key equivalents
    // for free. Supply them while Settings or the About panel has focus.
    private func installMainMenu() {
        let bar = NSMenu()
        let application = NSMenu(title: "ViperBar")
        bar.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = application
        add("About ViperBar", to: application, action: #selector(about), icon: "info.circle")
        add("Settings…", to: application, action: #selector(showSettings), key: ",", icon: "gearshape")
        add("Quit ViperBar", to: application, action: #selector(quit), key: "q", icon: "power")
        let window = NSMenu(title: "Window")
        bar.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = window
        add("Close", to: window, action: #selector(closeWindow), key: "w", icon: "xmark")
        add("Minimize", to: window, action: #selector(minimizeWindow), key: "m", icon: "minus")
        add("Refresh Now", to: window, action: #selector(refresh), key: "r", icon: "arrow.clockwise")
        NSApp.mainMenu = bar
    }

    private func add(_ title: String, to menu: NSMenu, action: Selector, key: String = "", icon: String) {
        let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        entry.target = self
        entry.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil)
    }

    @objc private func toggleMenu() {
        guard let button = item.button, let window = button.window else { return }
        switch toggle.click(at: ProcessInfo.processInfo.systemUptime) {
        case .ignore: return
        case .close:
            menu.cancelTracking()
            return
        case .open: break
        }

        // All dismissal paths (selection, another click, Escape) finish the
        // same tracking loop. No global input monitor or polling is needed.
        button.highlight(true)
        defer {
            toggle.dismissed(at: ProcessInfo.processInfo.systemUptime)
            button.highlight(false)
            header.view = nil
        }
        let view = NSHostingView(rootView: BatteryHeader(monitor: monitor, preferences: preferences))
        view.frame = NSRect(origin: .zero, size: BatteryHeader.size)
        header.view = view
        let frame = window.convertToScreen(button.convert(button.bounds, to: nil))
        let point = NSPoint(x: frame.midX - menu.size.width / 2, y: frame.minY - 2)
        menu.popUp(positioning: nil, at: point, in: nil)
    }

    private func updateStatus() {
        guard let button = item.button else { return }
        var label = "ViperBar — Checking connection"
        var percent: Int?
        switch monitor.result {
        case .success(let battery):
            label = "\(battery.model.name) · \(battery.percent)% · \(battery.status) · \(battery.link)"
            percent = battery.percent
        case .failure(let failure):
            label = "ViperBar — \(failure.description)"
        case nil: break
        }
        let style = preferences.menuBarStyle.presentation(percent: percent)
        let status = Status(
            label: label, title: style.title, glyph: style.mouse ? monitor.glyph : nil,
            shell: preferences.shell, grips: preferences.grips)
        guard displayed != status else { return }
        displayed = status
        button.image = status.glyph?.image(shell: status.shell, grips: status.grips)
        button.imagePosition = !style.mouse ? .noImage : (style.title.isEmpty ? .imageOnly : .imageLeading)
        button.font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        button.title = style.title
        button.toolTip = label
        button.setAccessibilityLabel(label)
    }

    private var activeWindow: NSWindow? {
        if let key = NSApp.keyWindow, key.styleMask.contains(.closable) { return key }
        return aboutWindow ?? settingsWindow
    }

    @objc private func closeWindow() { activeWindow?.close() }
    @objc private func minimizeWindow() { activeWindow?.miniaturize(nil) }
    @objc private func refresh() { monitor.refresh() }

    @objc private func showSettings() {
        if settingsWindow == nil {
            settingsWindow = makeWindow(
                title: "ViperBar Settings", name: "ViperBarSettings",
                content: SettingsView(preferences: preferences, monitor: monitor))
        }
        show(settingsWindow)
    }

    @objc private func about() {
        if aboutWindow == nil {
            aboutWindow = makeWindow(title: "About ViperBar", name: "ViperBarAbout", content: AboutView())
        }
        show(aboutWindow)
    }

    private func show(_ window: NSWindow?) {
        guard let window else { return }
        NSApp.activate(ignoringOtherApps: true)
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow(title: String, name: String, content: some View) -> NSWindow {
        let controller = NSHostingController(rootView: content)
        let window = AccessoryWindow(contentViewController: controller)
        // ARC owns this window. AppKit's legacy release-on-close would
        // over-release the hosting window when the autorelease pool drains.
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.title = title
        window.setContentSize(controller.view.fittingSize)
        window.center()
        window.setFrameAutosaveName(name)
        return window
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === settingsWindow { settingsWindow = nil }
        if window === aboutWindow { aboutWindow = nil }
    }

    @objc private func project() {
        if let url = URL(string: ProjectLink.repository.rawValue) { NSWorkspace.shared.open(url) }
    }

    @objc private func quit() { NSApp.terminate(nil) }

    func applicationWillTerminate(_ notification: Notification) { monitor.stop() }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions { [.banner, .list] }
}
