import AppKit
import SwiftUI
import UserNotifications
import ViperCore

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, UNUserNotificationCenterDelegate {
    private let preferences = Preferences()
    private lazy var monitor = Monitor(preferences)
    private lazy var item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let header = NSMenuItem()
    private weak var settingsWindow: NSWindow?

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
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(header)
        menu.addItem(.separator())
        add("Refresh Now", to: menu, action: #selector(refresh), key: "r", icon: "arrow.clockwise")
        add("Settings…", to: menu, action: #selector(showSettings), key: ",", icon: "gearshape")
        menu.addItem(.separator())
        add("About ViperBar", to: menu, action: #selector(about), icon: "info.circle")
        add("ViperBar on GitHub", to: menu, action: #selector(project), icon: "arrow.up.right.square")
        menu.addItem(.separator())
        add("Quit ViperBar", to: menu, action: #selector(quit), key: "q", icon: "power")
        item.menu = menu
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
        window.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        window.addItem(
            withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        add("Refresh Now", to: window, action: #selector(refresh), key: "r", icon: "arrow.clockwise")
        NSApp.mainMenu = bar
    }

    private func add(_ title: String, to menu: NSMenu, action: Selector, key: String = "", icon: String) {
        let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        entry.target = self
        entry.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let view = NSHostingView(rootView: BatteryHeader(monitor: monitor))
        view.frame = NSRect(origin: .zero, size: BatteryHeader.size)
        header.view = view
    }

    func menuDidClose(_ menu: NSMenu) { header.view = nil }

    private func updateStatus() {
        guard let button = item.button else { return }
        var label = "ViperBar — Checking connection"
        var title = ""
        var glyph = ViperGlyph.checking
        switch monitor.result {
        case .success(let battery):
            label = "Viper V4 Pro · \(battery.percent)% · \(battery.status) · \(battery.link)"
            glyph = ViperGlyph(battery)
            if preferences.showPercent { title = " \(battery.percent)%" }
        case .failure(let failure):
            glyph = .offline
            label = "ViperBar — \(failure.description)"
        case nil: break
        }
        button.image = glyph.image
        button.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        button.font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        button.title = title
        button.toolTip = label
        button.setAccessibilityLabel(label)
    }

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
        window.isReleasedWhenClosed = true
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.title = "ViperBar Settings"
        window.setContentSize(SettingsView.size)
        window.center()
        window.setFrameAutosaveName("ViperBarSettings")
        window.makeKeyAndOrderFront(nil)
        settingsWindow = window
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
