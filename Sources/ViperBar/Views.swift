import ServiceManagement
import SwiftUI
import ViperCore

extension Battery {
    var status: String {
        if percent == 100 { return "Full" }
        switch charging {
        case .some(true): return "Charging"
        case .some(false): return "On battery"
        case nil: return "Charge state unknown"
        }
    }

    var symbol: String {
        if charging == true && percent < 100 { return "bolt.fill" }
        return connection == .wired ? "cable.connector" : "antenna.radiowaves.left.and.right"
    }
}

/// No animation or relative-time subscriptions. The monitor only publishes
/// while reading and the menu builds this view only when opened.
struct BatteryHeader: View {
    static let size = CGSize(width: 286, height: 137)
    @ObservedObject var monitor: Monitor
    @ObservedObject var preferences: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(
                    nsImage: monitor.glyph.image(
                        shell: preferences.shell, grips: preferences.grips, scale: 1.15)
                )
                .accessibilityHidden(true)
                Text(monitor.modelName).lineLimit(1).minimumScaleFactor(0.8).font(.headline)
                Spacer()
                if case .success(let reading) = monitor.result {
                    Label(reading.link, systemImage: reading.symbol)
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            switch monitor.result {
            case .success(let reading):
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(reading.percent)%")
                        .font(.system(size: 30, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text(reading.status).font(.callout).foregroundStyle(.secondary)
                }
                GeometryReader { proxy in
                    Capsule().fill(.quaternary)
                        .overlay(alignment: .leading) {
                            Capsule().fill(
                                reading.percent <= 20 && reading.charging == false
                                    ? Color.orange : Color.green
                            )
                            .frame(width: proxy.size.width * Double(reading.percent) / 100)
                        }
                }
                .frame(height: 6)
                .accessibilityHidden(true)
            case .failure(let error):
                Label(
                    error == .disconnected ? "Disconnected" : "No battery reading",
                    systemImage: "computermouse"
                )
                .font(.title3.weight(.medium))
                Text(error.description).foregroundStyle(.secondary).fixedSize(
                    horizontal: false, vertical: true)
            case nil:
                Text("Checking connection…").foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if !monitor.observing {
                Text("USB events unavailable. Refresh manually.").foregroundStyle(.secondary)
            } else if monitor.refreshing {
                Text("Refreshing…").foregroundStyle(.secondary)
            } else if let date = monitor.lastCheck {
                Text("Last checked at \(date.formatted(date: .omitted, time: .standard))")
                    .foregroundStyle(.secondary).font(.callout)
            }
        }
        .padding(.horizontal, 17)
        .padding(.vertical, 10)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }
}

struct SettingsView: View {
    static let size = CGSize(width: 472, height: 632)

    @ObservedObject var preferences: Preferences
    @ObservedObject var monitor: Monitor
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(
                    nsImage: monitor.glyph.image(shell: preferences.shell, grips: preferences.grips, scale: 3)
                )
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(monitor.modelName).lineLimit(1).minimumScaleFactor(0.8).font(.title3.bold())
                    switch monitor.result {
                    case .success(let reading):
                        Text("\(reading.percent)% · \(reading.status) · \(reading.link)")
                            .monospacedDigit().foregroundStyle(.secondary)
                    case .failure(let failure):
                        Text(failure.description).foregroundStyle(.secondary)
                    case nil:
                        Text("Checking connection…").foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button {
                    monitor.refresh()
                } label: {
                    Image(systemName: "arrow.clockwise").frame(width: 20, height: 20)
                }
                .buttonStyle(.borderless)
                .disabled(monitor.refreshing)
                .accessibilityLabel("Refresh now")
                .help("Refresh now (⌘R)")
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
            Divider()
            options
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }

    private var options: some View {
        Form {
            Section("General") {
                HStack {
                    Text("Mouse color")
                    Spacer()
                    Picker("Mouse color", selection: $preferences.shell) {
                        ForEach(ShellColor.allCases, id: \.self) { color in
                            Text(color.rawValue).tag(color)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 182)
                }
                Toggle("Show grip tapes", isOn: $preferences.grips)
                Picker("Menu bar", selection: $preferences.menuBarStyle) {
                    Text("Mouse").tag(MenuBarStyle.mouse)
                    Text("Mouse + %").tag(MenuBarStyle.both)
                    Text("Percent").tag(MenuBarStyle.percentage)
                }
                .pickerStyle(.segmented)
                .help("The mouse icon always appears when a reading is unavailable.")
                Toggle(
                    "Open at login",
                    isOn: $preferences.opensAtLogin)
                if preferences.loginStatus == .requiresApproval {
                    Button("Allow in Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                }
            }
            Section {
                Picker("Check battery every", selection: $preferences.pace) {
                    ForEach(RefreshPolicy.Pace.allCases, id: \.self) { pace in
                        Text("\(pace.rawValue) minutes").tag(pace)
                    }
                }
            } header: {
                Text("Energy")
            } footer: {
                Text(
                    "Every \(preferences.pace.chargingMinutes) minutes while charging. Low Power Mode doubles both intervals. Checks pause when the display sleeps or USB disconnects."
                )
                .fixedSize(horizontal: false, vertical: true)
            }
            Section {
                Toggle(
                    "Notify me when the battery is low",
                    isOn: $preferences.wantsAlerts
                )
                .disabled(preferences.requesting || preferences.denied)
                if preferences.denied {
                    Button("Open Notification Settings…") {
                        if let url = URL(
                            string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")
                        {
                            openURL(url)
                        }
                    }
                } else {
                    Picker("Alert at", selection: $preferences.threshold) {
                        ForEach(Preferences.thresholds, id: \.self) { value in
                            Text("\(value)%").tag(value)
                        }
                    }.disabled(!preferences.alertsEnabled)
                }
            } header: {
                Text("Notifications")
            } footer: {
                Text("One alert per low battery cycle. Charging resets the alert.")
            }
        }
        .formStyle(.grouped)
        .onAppear { preferences.syncPermissions() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) {
            _ in
            preferences.syncPermissions()
        }
        .alert(
            "ViperBar",
            isPresented: $preferences.hasError
        ) {
            Button("OK") { preferences.errorMessage = nil }
        } message: {
            Text(preferences.errorMessage ?? "")
        }
    }
}
