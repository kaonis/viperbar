import AppKit
import SwiftUI
import Testing

@testable import ViperBar
@testable import ViperCore

@Test func keepLegacyMenuBarSetting() {
    #expect(MenuBarStyle(saved: nil, legacyPercent: true) == .both)
    #expect(MenuBarStyle(saved: nil, legacyPercent: false) == .mouse)
    #expect(MenuBarStyle(saved: "invalid", legacyPercent: true) == .both)
    #expect(MenuBarStyle(saved: "percentage", legacyPercent: false) == .percentage)
}

@Test func theMenuBarNeverGoesBlank() {
    for style in MenuBarStyle.allCases {
        let empty = style.presentation(percent: nil)
        #expect(empty.mouse && empty.title.isEmpty)
    }
    let both = MenuBarStyle.both.presentation(percent: 100)
    #expect(both.mouse && both.title == " 100%")
    let number = MenuBarStyle.percentage.presentation(percent: 0)
    #expect(!number.mouse && number.title == "0%")
    let mouse = MenuBarStyle.mouse.presentation(percent: 32)
    #expect(mouse.mouse && mouse.title.isEmpty)
}

@Test func supportButtonsOpenTheProjectAccounts() throws {
    #expect(ProjectLink.sponsors.rawValue == "https://github.com/sponsors/kaonis")
    #expect(ProjectLink.coffee.rawValue == "https://ko-fi.com/harrykaonis")
    for link in ProjectLink.allCases {
        let url = try #require(URL(string: link.rawValue))
        #expect(url.scheme == "https")
        #expect(url.query == nil && url.user == nil)
    }
}

@MainActor
@Test func aboutFitsWithoutAConnectedMouse() {
    _ = NSApplication.shared
    let panel = NSHostingView(rootView: AboutView(source: URL(fileURLWithPath: "/ViperBar-source.zip")))
    let size = panel.fittingSize
    #expect(size.width == 432)
    #expect((280...500).contains(size.height))
}

@MainActor
@Test func displayChangesKeepTheCachedReadingAndTimer() async throws {
    let name = "com.kaonis.ViperBar.Tests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    defaults.set(false, forKey: "showPercent")
    let preferences = Preferences(defaults: defaults)
    #expect(preferences.menuBarStyle == .mouse)
    let sample = Battery(
        connection: .wired, rawLevel: 117, charging: true, model: MouseProfile.viperV4Pro.identity,
        link: "USB")
    let monitor = Monitor(preferences) { .success(sample) }
    defer { monitor.stop() }
    monitor.refresh()
    try await monitor.waitForReading()
    let scheduled = try #require(monitor.nextCheck)
    #expect(scheduled.timeIntervalSinceNow > 170)
    preferences.menuBarStyle = .percentage
    #expect(Preferences(defaults: defaults).menuBarStyle == .percentage)
    #expect(monitor.nextCheck == scheduled)
    #expect(monitor.result == .success(sample))
    monitor.stop()
    #expect(monitor.nextCheck == nil)
}

@MainActor
@Test func disconnectedMouseLeavesNoTimer() async throws {
    let monitor = Monitor(Preferences()) { .failure(.disconnected) }
    defer { monitor.stop() }
    monitor.refresh()
    try await monitor.waitForReading()
    #expect(monitor.result == .failure(.disconnected))
    #expect(monitor.nextCheck == nil)
}

extension Monitor {
    func waitForReading() async throws {
        for _ in 0..<200 where refreshing { try await Task.sleep(for: .milliseconds(5)) }
        try #require(!refreshing)
    }
}
