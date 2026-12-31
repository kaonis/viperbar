import SwiftUI
import ViperCore

struct AboutView: View {
    @Environment(\.openURL) private var openURL
    var source = Bundle.main.url(forResource: "ViperBar-source", withExtension: "zip")

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 5) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable().frame(width: 84, height: 84)
                    .accessibilityHidden(true)
                Text("ViperBar").font(.system(size: 26, weight: .bold, design: .rounded))
                Text("Version \(ViperVersion.current) · GPL-3.0-only")
                    .font(.callout).foregroundStyle(.secondary)
            }
            VStack(spacing: 12) {
                VStack(spacing: 4) {
                    Text("Support ViperBar").font(.headline)
                    Text("A coffee helps me test more mice and receivers.")
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                HStack(spacing: 10) {
                    support("GitHub Sponsors", icon: "heart.fill", color: .pink, link: .sponsors)
                    support("Ko-fi", icon: "cup.and.saucer.fill", color: .teal, link: .coffee)
                }
            }
            .padding(16)
            .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 13))
            HStack(spacing: 16) {
                link("GitHub", .repository)
                link("Report an issue", .issues)
                link("Privacy", .privacy)
                if let source {
                    Button("Source & license") {
                        NSWorkspace.shared.activateFileViewerSelecting([source])
                    }
                    .help("Show the bundled source, LICENSE and NOTICE in Finder")
                }
            }
            .buttonStyle(.link)
            .font(.callout)
            Text("© 2026 kaonis · Independent of Razer")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 22)
        .frame(width: 432)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func link(_ title: String, _ link: ProjectLink) -> some View {
        Button(title) { open(link) }.help(link.rawValue)
    }

    private func support(_ title: String, icon: String, color: Color, link: ProjectLink) -> some View {
        Button {
            open(link)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).foregroundStyle(color).accessibilityHidden(true)
                Text(title).fontWeight(.medium)
                Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
        }
        .controlSize(.large)
        .help(link.rawValue)
        .accessibilityHint("Opens \(title) in your browser")
    }

    private func open(_ link: ProjectLink) {
        if let url = URL(string: link.rawValue) { openURL(url) }
    }
}
