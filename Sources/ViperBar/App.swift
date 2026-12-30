import AppKit
import SwiftUI
import UserNotifications
import ViperCore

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
        var title = ""
        switch monitor.result {
        case .success(let battery):
            label = "\(battery.model.name) · \(battery.percent)% · \(battery.status) · \(battery.link)"
            if preferences.showPercent { title = " \(battery.percent)%" }
        case .failure(let failure):
            label = "ViperBar — \(failure.description)"
        case nil: break
        }
        button.image = monitor.glyph.image(shell: preferences.shell, grips: preferences.grips)
        button.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        button.font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        button.title = title
        button.toolTip = label
        button.setAccessibilityLabel(label)
    }

    private var activeWindow: NSWindow? {
        if let key = NSApp.keyWindow, key.styleMask.contains(.closable) { return key }
        return settingsWindow
    }

    @objc private func closeWindow() { activeWindow?.close() }
    @objc private func minimizeWindow() { activeWindow?.miniaturize(nil) }
    @objc private func refresh() { monitor.refresh() }

    @objc private func showSettings() {
        NSApp.activate(ignoringOtherApps: true)
        if let settingsWindow {
            if settingsWindow.isMiniaturized { settingsWindow.deminiaturize(nil) }
            settingsWindow.makeKeyAndOrderFront(nil)
            return
        }
        let window = NSWindow(
            contentViewController:
                NSHostingController(rootView: SettingsView(preferences: preferences, monitor: monitor)))
        // ARC owns this window. AppKit's legacy release-on-close would
        // over-release the hosting window when the autorelease pool drains.
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.title = "ViperBar Settings"
        window.setContentSize(SettingsView.size)
        window.center()
        window.setFrameAutosaveName("ViperBarSettings")
        window.makeKeyAndOrderFront(nil)
        settingsWindow = window
    }

    func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === settingsWindow { settingsWindow = nil }
    }

    @objc private func about() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc private func project() {
        if let url = URL(string: "https://github.com/kaonis/viperbar") { NSWorkspace.shared.open(url) }
    }

    @objc private func quit() { NSApp.terminate(nil) }

    func applicationWillTerminate(_ notification: Notification) { monitor.stop() }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions { [.banner, .list] }
}
